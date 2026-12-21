import std;
import S from "../../../S";
import T from "../../../T";
import W2Http from "..";
import W2HttpClient from "../client";

namespace W2HttpCookieJar;

let COOKIEJAR_URL_AUTHORITY_END = byte_set("/?#");
let COOKIEJAR_URL_SUFFIX = byte_set("?#");

// CookieJar is a worker-local in-memory jar. With no configured rules it
// matches Go's nil-PSL bucketing. SetPublicSuffixRules installs an owned,
// caller-supplied Public Suffix List rule set for domain validation and keys.
root struct CookieJar {
    Data:              u8[>..]   = [],
    NameAt:            i64[>..]  = [],
    NameLen:           i64[>..]  = [],
    ValueAt:           i64[>..]  = [],
    ValueLen:          i64[>..]  = [],
    DomainAt:          i64[>..]  = [],
    DomainLen:         i64[>..]  = [],
    BucketAt:          i64[>..]  = [],
    BucketLen:         i64[>..]  = [],
    PathAt:            i64[>..]  = [],
    PathLen:           i64[>..]  = [],
    ExpiresAt:         i64[>..]  = [],
    CreationOrder:     i64[>..]  = [],
    Persistent:        bool[>..] = [],
    HostOnly:          bool[>..] = [],
    Secure:            bool[>..] = [],
    Quoted:            bool[>..] = [],
    PublicSuffixRules: u8[>..]   = [],
    NextSequence:      i64       = 0,
    GarbageBytes:      i64       = 0,
}

// SetPublicSuffixRules normalizes and copies ASCII PSL rules into an empty jar.
// Rules use the standard exact, wildcard, and exception forms (for example
// "co.uk", "*.ck", and "!www.ck"). Empty rules restore Go's nil-PSL policy.
// Rules are stored in the jar, so automatic redirects use the same policy.
// The policy cannot change while entries exist; call Reset first.
fn SetPublicSuffixRules(jar: CookieJar&, rules: const u8[:][>..]&) -> bool {
    if jar.NameAt.len > 0 { return false; }
    var encoded_rules: u8[>..] = [];
    for rule in rules {
        let normalized, valid = w2_cookiejar_normalize_public_suffix_rule(rule);
        if !valid { return false; }
        encoded_rules.append(normalized);
        encoded_rules.push('\n');
    }
    jar.PublicSuffixRules = copy(encoded_rules);
    return true;
}

// Reset clears cookies and their stable-order counter while retaining the
// configured public-suffix policy.
fn Reset(jar: CookieJar&) {
    jar.Data.resize(0, 0);
    jar.NameAt.resize(0, 0);
    jar.NameLen.resize(0, 0);
    jar.ValueAt.resize(0, 0);
    jar.ValueLen.resize(0, 0);
    jar.DomainAt.resize(0, 0);
    jar.DomainLen.resize(0, 0);
    jar.BucketAt.resize(0, 0);
    jar.BucketLen.resize(0, 0);
    jar.PathAt.resize(0, 0);
    jar.PathLen.resize(0, 0);
    jar.ExpiresAt.resize(0, 0);
    jar.CreationOrder.resize(0, 0);
    jar.Persistent.resize(0, false);
    jar.HostOnly.resize(0, false);
    jar.Secure.resize(0, false);
    jar.Quoted.resize(0, false);
    jar.NextSequence = 0;
    jar.GarbageBytes = 0;
}

// SetCookies stores valid Set-Cookie response fields for an HTTP or HTTPS URL.
fn SetCookies(jar: CookieJar&, url: const u8[:], set_cookie_lines: const u8[:][>..]&) {
    SetCookiesAt(jar, url, set_cookie_lines, T::UnixNano() / 1000000000);
}

// SetCookiesAt is the deterministic-clock form used for reproducible expiry
// checks. now is Unix time in whole seconds.
fn SetCookiesAt(
    jar: CookieJar&, url: const u8[:], set_cookie_lines: const u8[:][>..]&, now: i64,
) {
    let scheme, host, request_path, url_ok = w2_cookiejar_parse_url(url);
    if !url_ok || !w2_cookiejar_http_scheme(scheme) { return; }
    w2_cookiejar_prune(jar, now);
    let bucket = w2_cookiejar_key(host, jar.PublicSuffixRules);
    let default_path = w2_cookiejar_default_path(request_path);
    for line in set_cookie_lines {
        let cookie, parse_error = W2Http::ParseSetCookie(line);
        if parse_error != 0 { continue; }
        let name = W2Http::ParsedSetCookieName(cookie);
        let value = W2Http::ParsedSetCookieValue(cookie);
        if name.len == 0 { continue; }

        let domain_attribute = W2Http::ParsedSetCookieDomain(cookie);
        let domain, host_only, domain_ok = w2_cookiejar_domain(
            host, domain_attribute, jar.PublicSuffixRules,
        );
        if !domain_ok { continue; }
        let path_attribute = W2Http::ParsedSetCookiePath(cookie);
        var cookie_path: u8[>..] = [];
        if path_attribute.len == 0 || path_attribute[0] != '/' { cookie_path = copy(default_path); }
        else { cookie_path = copy(path_attribute); }

        let max_age = cookie.MaxAge;
        if max_age < 0 {
            let old = w2_cookiejar_find(jar, name, domain, cookie_path, bucket);
            if old >= 0 { w2_cookiejar_remove(jar, old); }
            continue;
        }
        var expires_at: i64 = 0;
        var persistent = false;
        if max_age > 0 {
            let max_i64 = 0x7FFFFFFFFFFFFFFF as! i64;
            expires_at = if now > max_i64 - max_age { max_i64 } else { now + max_age };
            persistent = true;
        } else {
            let expires_text = W2Http::ParsedSetCookieExpiresUTC(cookie);
            if expires_text.len > 0 {
                let parsed_expires_at, expires_ok = w2_cookiejar_parse_expiry(expires_text);
                if expires_ok {
                    if parsed_expires_at <= now {
                        let old = w2_cookiejar_find(jar, name, domain, cookie_path, bucket);
                        if old >= 0 { w2_cookiejar_remove(jar, old); }
                        continue;
                    }
                    expires_at = parsed_expires_at;
                    persistent = true;
                }
            }
        }

        let old = w2_cookiejar_find(jar, name, domain, cookie_path, bucket);
        var creation_order = jar.NextSequence;
        if old >= 0 {
            creation_order = jar.CreationOrder[old];
            w2_cookiejar_remove(jar, old);
        } else {
            jar.NextSequence++;
        }
        w2_cookiejar_append(
            jar, name, value, domain, bucket, cookie_path, expires_at, creation_order,
            persistent, host_only, cookie.Secure, cookie.Quoted,
        );
    }
}

// Cookies appends borrowed name/value/quoted triples for a URL. The slices
// remain valid until the next mutation of jar. Pass them to
// W2HttpClient::DoWithCookieJar from the request callback and do not retain
// them across a later SetCookies or Reset call.
fn Cookies(jar: const CookieJar&, url: const u8[:], out: const u8[:][>..]&) {
    CookiesAt(jar, url, out, T::UnixNano() / 1000000000);
}

// CookiesAt is the deterministic-clock form used for reproducible expiry
// checks. now is Unix time in whole seconds. Expired entries are skipped here
// and removed on the next SetCookies call. Its name/value slices borrow from
// jar.Data and remain valid until the next jar mutation.
fn CookiesAt(jar: const CookieJar&, url: const u8[:], out: const u8[:][>..]&, now: i64) {
    out.resize(0, "");
    let scheme, host, request_path, url_ok = w2_cookiejar_parse_url(url);
    if !url_ok || !w2_cookiejar_http_scheme(scheme) { return; }
    let bucket = w2_cookiejar_key(host, jar.PublicSuffixRules);

    var selected: i64[>..] = [];
    for index in jar.NameAt.len {
        if w2_cookiejar_should_send(
            jar, index, scheme, host, bucket, request_path, now,
        ) { selected.push(index); }
    }

    var sort_index = 1;
    while sort_index < selected.len {
        let key = selected[sort_index];
        let key_path_len = jar.PathLen[key];
        let key_creation = jar.CreationOrder[key];
        var insert_at = sort_index;
        while insert_at > 0 {
            let previous = selected[insert_at - 1];
            let previous_path_len = jar.PathLen[previous];
            let previous_creation = jar.CreationOrder[previous];
            let key_before = key_path_len > previous_path_len ||
                (key_path_len == previous_path_len && key_creation < previous_creation);
            if !key_before { break; }
            selected[insert_at] = previous;
            insert_at--;
        }
        selected[insert_at] = key;
        sort_index++;
    }

    for selected_index in selected {
        out.push(jar.Data[jar.NameAt[selected_index]..jar.NameAt[selected_index] + jar.NameLen[selected_index]]);
        out.push(jar.Data[jar.ValueAt[selected_index]..jar.ValueAt[selected_index] + jar.ValueLen[selected_index]]);
        out.push(if jar.Quoted[selected_index] { "true" } else { "false" });
    }
}

fn w2_cookiejar_prune(jar: CookieJar&, now: i64) {
    var index = 0;
    while index < jar.NameAt.len {
        if jar.Persistent[index] && jar.ExpiresAt[index] <= now {
            w2_cookiejar_remove(jar, index);
            continue;
        }
        index++;
    }
    if jar.GarbageBytes > 0 { w2_cookiejar_compact(jar); }
}

fn w2_cookiejar_should_send(
    jar:          const CookieJar&, index: i64, scheme: const u8[:], host: const u8[:], bucket: const u8[:],
    request_path: const u8[:], now: i64,
) -> bool {
    if jar.Persistent[index] && jar.ExpiresAt[index] <= now { return false; }
    let domain = jar.Data[jar.DomainAt[index]..jar.DomainAt[index] + jar.DomainLen[index]];
    let entry_bucket = jar.Data[jar.BucketAt[index]..jar.BucketAt[index] + jar.BucketLen[index]];
    let path = jar.Data[jar.PathAt[index]..jar.PathAt[index] + jar.PathLen[index]];
    if entry_bucket != bucket { return false; }
    if jar.HostOnly[index] {
        if domain != host { return false; }
    } else if domain != host && !w2_cookiejar_has_dot_suffix(host, domain) {
        return false;
    }
    if !w2_cookiejar_path_match(request_path, path) { return false; }
    if jar.Secure[index] && scheme != "https" && !w2_cookiejar_secure_local(domain) { return false; }
    return true;
}

fn w2_cookiejar_find(
    jar: CookieJar&, name: const u8[:], domain: const u8[:], path: const u8[:], bucket: const u8[:],
) -> i64 {
    for index in jar.NameAt.len {
        let entry_name = jar.Data[jar.NameAt[index]..jar.NameAt[index] + jar.NameLen[index]];
        let entry_domain = jar.Data[jar.DomainAt[index]..jar.DomainAt[index] + jar.DomainLen[index]];
        let entry_bucket = jar.Data[jar.BucketAt[index]..jar.BucketAt[index] + jar.BucketLen[index]];
        let entry_path = jar.Data[jar.PathAt[index]..jar.PathAt[index] + jar.PathLen[index]];
        if entry_name == name && entry_domain == domain && entry_path == path && entry_bucket == bucket { return index; }
    }
    return -1;
}

fn w2_cookiejar_append(
    jar:        CookieJar&, name: const u8[:], value: const u8[:], domain: const u8[:], bucket: const u8[:],
    path:       const u8[:],
    expires_at: i64, creation_order: i64, persistent: bool, host_only: bool, secure: bool, quoted: bool,
) {
    jar.NameAt.push(jar.Data.len);
    jar.NameLen.push(name.len);
    jar.Data.append(name);
    jar.ValueAt.push(jar.Data.len);
    jar.ValueLen.push(value.len);
    jar.Data.append(value);
    jar.DomainAt.push(jar.Data.len);
    jar.DomainLen.push(domain.len);
    jar.Data.append(domain);
    jar.BucketAt.push(jar.Data.len);
    jar.BucketLen.push(bucket.len);
    jar.Data.append(bucket);
    jar.PathAt.push(jar.Data.len);
    jar.PathLen.push(path.len);
    jar.Data.append(path);
    jar.ExpiresAt.push(expires_at);
    jar.CreationOrder.push(creation_order);
    jar.Persistent.push(persistent);
    jar.HostOnly.push(host_only);
    jar.Secure.push(secure);
    jar.Quoted.push(quoted);
}

fn w2_cookiejar_remove(jar: CookieJar&, index: i64) {
    w2_cookiejar_remove_metadata(jar, index);
    w2_cookiejar_compact(jar);
}

fn w2_cookiejar_remove_metadata(jar: CookieJar&, index: i64) {
    jar.GarbageBytes += jar.NameLen[index] + jar.ValueLen[index] + jar.DomainLen[index] +
        jar.BucketLen[index] + jar.PathLen[index];
    var current = index;
    while current + 1 < jar.NameAt.len {
        jar.NameAt[current] = jar.NameAt[current + 1];
        jar.NameLen[current] = jar.NameLen[current + 1];
        jar.ValueAt[current] = jar.ValueAt[current + 1];
        jar.ValueLen[current] = jar.ValueLen[current + 1];
        jar.DomainAt[current] = jar.DomainAt[current + 1];
        jar.DomainLen[current] = jar.DomainLen[current + 1];
        jar.BucketAt[current] = jar.BucketAt[current + 1];
        jar.BucketLen[current] = jar.BucketLen[current + 1];
        jar.PathAt[current] = jar.PathAt[current + 1];
        jar.PathLen[current] = jar.PathLen[current + 1];
        jar.ExpiresAt[current] = jar.ExpiresAt[current + 1];
        jar.CreationOrder[current] = jar.CreationOrder[current + 1];
        jar.Persistent[current] = jar.Persistent[current + 1];
        jar.HostOnly[current] = jar.HostOnly[current + 1];
        jar.Secure[current] = jar.Secure[current + 1];
        jar.Quoted[current] = jar.Quoted[current + 1];
        current++;
    }
    let length = jar.NameAt.len - 1;
    jar.NameAt.resize(length, 0);
    jar.NameLen.resize(length, 0);
    jar.ValueAt.resize(length, 0);
    jar.ValueLen.resize(length, 0);
    jar.DomainAt.resize(length, 0);
    jar.DomainLen.resize(length, 0);
    jar.BucketAt.resize(length, 0);
    jar.BucketLen.resize(length, 0);
    jar.PathAt.resize(length, 0);
    jar.PathLen.resize(length, 0);
    jar.ExpiresAt.resize(length, 0);
    jar.CreationOrder.resize(length, 0);
    jar.Persistent.resize(length, false);
    jar.HostOnly.resize(length, false);
    jar.Secure.resize(length, false);
    jar.Quoted.resize(length, false);
}

fn w2_cookiejar_compact(jar: CookieJar&) {
    var data: u8[>..] = [];
    for index in jar.NameAt.len {
        let name = jar.Data[jar.NameAt[index]..jar.NameAt[index] + jar.NameLen[index]];
        let value = jar.Data[jar.ValueAt[index]..jar.ValueAt[index] + jar.ValueLen[index]];
        let domain = jar.Data[jar.DomainAt[index]..jar.DomainAt[index] + jar.DomainLen[index]];
        let bucket = jar.Data[jar.BucketAt[index]..jar.BucketAt[index] + jar.BucketLen[index]];
        let path = jar.Data[jar.PathAt[index]..jar.PathAt[index] + jar.PathLen[index]];
        jar.NameAt[index] = data.len;
        data.append(name);
        jar.ValueAt[index] = data.len;
        data.append(value);
        jar.DomainAt[index] = data.len;
        data.append(domain);
        jar.BucketAt[index] = data.len;
        data.append(bucket);
        jar.PathAt[index] = data.len;
        data.append(path);
    }
    jar.Data = copy(data);
    jar.GarbageBytes = 0;
}

// ParseSetCookie stores a validated Expires attribute in this fixed UTC form.
fn w2_cookiejar_parse_expiry(value: const u8[:]) -> i64, bool {
    if value.len != 19 || value[4] != '-' || value[7] != '-' || value[10] != ' ' ||
        value[13] != ':' || value[16] != ':' { return 0, false; }
    let year, year_ok = w2_cookiejar_parse_digits(value[..4]);
    let month, month_ok = w2_cookiejar_parse_digits(value[5..7]);
    let day, day_ok = w2_cookiejar_parse_digits(value[8..10]);
    let hour, hour_ok = w2_cookiejar_parse_digits(value[11..13]);
    let minute, minute_ok = w2_cookiejar_parse_digits(value[14..16]);
    let second, second_ok = w2_cookiejar_parse_digits(value[17..19]);
    if !year_ok || !month_ok || !day_ok || !hour_ok || !minute_ok || !second_ok ||
        month < 1 || month > 12 || day < 1 || day > w2_cookiejar_days_in_month(month, year) ||
        hour > 23 || minute > 59 || second > 59 { return 0, false; }

    var adjusted_year = year;
    if month <= 2 { adjusted_year--; }
    let era = adjusted_year / 400;
    let year_of_era = adjusted_year - era * 400;
    var adjusted_month = month;
    if month > 2 { adjusted_month -= 3; } else { adjusted_month += 9; }
    let day_of_year = (153 * adjusted_month + 2) / 5 + day - 1;
    let day_of_era = year_of_era * 365 + year_of_era / 4 - year_of_era / 100 + day_of_year;
    let days = era * 146097 + day_of_era - 719468;
    return days * 86400 + hour * 3600 + minute * 60 + second, true;
}

fn w2_cookiejar_parse_digits(value: const u8[:]) -> i64, bool {
    var result = 0;
    if value.len == 0 { return 0, false; }
    for byte in value {
        if byte < '0' || byte > '9' { return 0, false; }
        result = result * 10 + byte - '0';
    }
    return result, true;
}

fn w2_cookiejar_days_in_month(month: i64, year: i64) -> i64 {
    if month == 2 {
        if year % 400 == 0 || year % 4 == 0 && year % 100 != 0 { return 29; }
        return 28;
    }
    if month == 4 || month == 6 || month == 9 || month == 11 { return 30; }
    return 31;
}

fn w2_cookiejar_default_path(path: const u8[:]) -> u8[>..] {
    if path.len == 0 || path[0] != '/' { return str("/"); }
    var last_slash = -1;
    for index in path.len { if path[index] == '/' { last_slash = index; } }
    if last_slash <= 0 { return str("/"); }
    return str(path[..last_slash]);
}

fn w2_cookiejar_path_match(request_path: const u8[:], cookie_path: const u8[:]) -> bool {
    if request_path == cookie_path { return true; }
    if !starts_with(request_path, cookie_path) { return false; }
    if cookie_path.len == 0 { return false; }
    if cookie_path[cookie_path.len - 1] == '/' { return true; }
    return request_path.len > cookie_path.len && request_path[cookie_path.len] == '/';
}

fn w2_cookiejar_domain(
    host: const u8[:], attribute: const u8[:], public_suffix_rules: const u8[:],
) -> u8[>..], bool, bool {
    if attribute.len == 0 { return str(host), true, true; }
    if w2_cookiejar_is_ip(host) {
        // net/http's Cookie parser rejects IPv6 literals in Domain attributes.
        // A host-only cookie still works because it arrives with no attribute.
        if find(host, ":") >= 0 { return [], false, false; }
        if host != attribute { return [], false, false; }
        return str(host), true, true;
    }
    var domain = attribute;
    if domain[0] == '.' { domain = domain[1..]; }
    if domain.len == 0 || domain[0] == '.' || domain[domain.len - 1] == '.' { return [], false, false; }
    var canonical: u8[>..] = [];
    for byte in domain {
        if byte >= 0x80 { return [], false, false; }
        canonical.push(w2_cookiejar_ascii_lower(byte));
    }
    if public_suffix_rules.len > 0 {
        let public_suffix = w2_cookiejar_public_suffix(canonical, public_suffix_rules);
        if public_suffix.len > 0 && !w2_cookiejar_has_dot_suffix(canonical, public_suffix) {
            if host == canonical { return str(host), true, true; }
            return [], false, false;
        }
    }
    if host != canonical && !w2_cookiejar_has_dot_suffix(host, canonical) { return [], false, false; }
    return canonical, false, true;
}

fn w2_cookiejar_has_dot_suffix(host: const u8[:], domain: const u8[:]) -> bool {
    if host.len <= domain.len { return false; }
    let suffix_start = host.len - domain.len;
    return host[suffix_start - 1] == '.' && host[suffix_start..] == domain;
}

fn w2_cookiejar_is_ip(host: const u8[:]) -> bool {
    if find(host, ":") >= 0 || find(host, "%") >= 0 { return true; }
    var parts = S::Split(host, ".");
    if parts.len != 4 { return false; }
    for part in parts {
        if part.len == 0 || (part.len > 1 && part[0] == '0') { return false; }
        let octet, ok = S::AsI(part);
        if !ok || octet < 0 || octet > 255 { return false; }
    }
    return true;
}

fn w2_cookiejar_key(host: const u8[:], public_suffix_rules: const u8[:]) -> u8[>..] {
    if w2_cookiejar_is_ip(host) { return str(host); }
    if public_suffix_rules.len > 0 {
        let suffix = w2_cookiejar_public_suffix(host, public_suffix_rules);
        if suffix == host { return str(host); }
        let suffix_start = host.len - suffix.len;
        if suffix_start <= 0 || host[suffix_start - 1] != '.' { return str(host); }
        var previous_dot = -1;
        for index in suffix_start - 1 { if host[index] == '.' { previous_dot = index; } }
        return str(host[previous_dot + 1..]);
    }
    var last_dot = -1;
    for index in host.len { if host[index] == '.' { last_dot = index; } }
    if last_dot <= 0 { return str(host); }
    var previous_dot = -1;
    for index in last_dot { if host[index] == '.' { previous_dot = index; } }
    return str(host[previous_dot + 1..]);
}

fn w2_cookiejar_normalize_public_suffix_rule(rule: const u8[:]) -> u8[>..], bool {
    var start:  i64     = 0;
    var prefix: u8[>..] = [];
    if starts_with(rule, "*.") { prefix = "*."; start = 2; }
    else if starts_with(rule, "!") { prefix = "!"; start = 1; }
    let domain = rule[start..];
    if domain.len == 0 || domain.len > 253 || domain[0] == '.' || domain[domain.len - 1] == '.' {
        return [], false;
    }
    if prefix == "!" && find(domain, ".") < 0 { return [], false; }

    var label_start: i64 = 0;
    for index in domain.len + 1 {
        if index == domain.len || domain[index] == '.' {
            if index == label_start || index - label_start > 63 { return [], false; }
            if domain[label_start] == '-' || domain[index - 1] == '-' { return [], false; }
            label_start = index + 1;
        } else {
            let byte = domain[index];
            if !((byte >= 'a' && byte <= 'z') || (byte >= 'A' && byte <= 'Z') ||
                (byte >= '0' && byte <= '9') || byte == '-') { return [], false; }
        }
    }

    var normalized: u8[>..] = str(prefix);
    for byte in domain { normalized.push(w2_cookiejar_ascii_lower(byte)); }
    return normalized, true;
}

fn w2_cookiejar_public_suffix(
    host: const u8[:], rules: const u8[:],
) -> u8[>..] {
    var last_dot: i64 = -1;
    for index in host.len { if host[index] == '.' { last_dot = index; } }
    var best:        u8[>..] = str(host[last_dot + 1..]);
    var best_labels: i64     = 1;

    var exception_labels: i64 = 0;
    var rule_start:       i64 = 0;
    while rule_start < rules.len {
        var rule_end = rule_start;
        while rule_end < rules.len && rules[rule_end] != '\n' { rule_end++; }
        let rule = rules[rule_start..rule_end];
        rule_start = rule_end + 1;
        if !starts_with(rule, "!") { continue; }
        let exception = rule[1..];
        if host != exception && !w2_cookiejar_has_dot_suffix(host, exception) { continue; }
        var exception_dot = -1;
        for index in exception.len {
            if exception[index] == '.' { exception_dot = index; break; }
        }
        if exception_dot >= 0 {
            let labels = w2_cookiejar_label_count(exception);
            if labels > exception_labels {
                best = str(exception[exception_dot + 1..]);
                exception_labels = labels;
            }
        }
    }

    if exception_labels == 0 {
        rule_start = 0;
        while rule_start < rules.len {
            var rule_end = rule_start;
            while rule_end < rules.len && rules[rule_end] != '\n' { rule_end++; }
            let rule = rules[rule_start..rule_end];
            rule_start = rule_end + 1;
            if starts_with(rule, "!") { continue; }
            if starts_with(rule, "*.") {
                let base = rule[2..];
                if !w2_cookiejar_has_dot_suffix(host, base) { continue; }
                let separator = host.len - base.len - 1;
                var candidate_start = separator;
                while candidate_start > 0 && host[candidate_start - 1] != '.' { candidate_start--; }
                let candidate = host[candidate_start..];
                let candidate_labels = w2_cookiejar_label_count(candidate);
                if candidate_labels > best_labels {
                    best = str(candidate);
                    best_labels = candidate_labels;
                }
                continue;
            }
            if host != rule && !w2_cookiejar_has_dot_suffix(host, rule) { continue; }
            let labels = w2_cookiejar_label_count(rule);
            if labels > best_labels { best = str(rule); best_labels = labels; }
        }
    }
    return best;
}

fn w2_cookiejar_label_count(domain: const u8[:]) -> i64 {
    var count: i64 = 1;
    for byte in domain { if byte == '.' { count++; } }
    return count;
}

fn w2_cookiejar_secure_local(domain: const u8[:]) -> bool {
    if w2_cookiejar_is_localhost(domain) { return true; }
    if domain == "::1" || domain == "0:0:0:0:0:0:0:1" { return true; }
    if !w2_cookiejar_is_ip(domain) { return false; }
    let first_dot = find(domain, ".");
    if first_dot < 0 { return false; }
    let first, ok = S::AsI(domain[..first_dot]);
    return ok && first == 127;
}

fn w2_cookiejar_is_localhost(domain: const u8[:]) -> bool {
    var end = domain.len;
    if end > 0 && domain[end - 1] == '.' { end--; }
    var last_dot = -1;
    for index in end { if domain[index] == '.' { last_dot = index; } }
    return w2_cookiejar_ascii_equal_fold(domain[last_dot + 1..end], "localhost");
}

fn w2_cookiejar_ascii_equal_fold(left: const u8[:], right: const u8[:]) -> bool {
    if left.len != right.len { return false; }
    for index in left.len {
        if w2_cookiejar_ascii_lower(left[index]) != w2_cookiejar_ascii_lower(right[index]) { return false; }
    }
    return true;
}

fn w2_cookiejar_ascii_lower(byte: u8) -> u8 {
    if byte >= 'A' && byte <= 'Z' { return byte + 32; }
    return byte;
}

fn w2_cookiejar_http_scheme(scheme: const u8[:]) -> bool {
    return scheme == "http" || scheme == "https";
}

fn w2_cookiejar_parse_url(raw: const u8[:]) -> u8[>..], u8[>..], u8[>..], bool {
    let scheme_end = find(raw, "://");
    if scheme_end <= 0 { return [], [], [], false; }
    var scheme: u8[>..] = [];
    var host:   u8[>..] = [];
    var path:   u8[>..] = [];
    for byte in raw[..scheme_end] { scheme.push(w2_cookiejar_ascii_lower(byte)); }
    let remainder = raw[scheme_end + 3..];
    var authority_end = find_any(remainder, COOKIEJAR_URL_AUTHORITY_END);
    if authority_end < 0 { authority_end = remainder.len; }
    var authority = remainder[..authority_end];
    var userinfo_end = -1;
    for index in authority.len { if authority[index] == '@' { userinfo_end = index; } }
    if userinfo_end >= 0 { authority = authority[userinfo_end + 1..]; }
    if authority.len == 0 && authority_end != 0 { return [], [], [], false; }

    var raw_host_start = 0;
    var raw_host_end = 0;
    if authority.len > 0 && authority[0] == '[' {
        let bracket_end = find(authority, "]");
        if bracket_end <= 1 { return [], [], [], false; }
        raw_host_start = 1;
        raw_host_end = bracket_end;
        let port = authority[bracket_end + 1..];
        if port.len > 0 && port[0] != ':' { return [], [], [], false; }
    } else {
        let colon = find(authority, ":");
        if colon >= 0 {
            if find(authority[colon + 1..], ":") >= 0 { return [], [], [], false; }
            raw_host_end = colon;
        } else {
            raw_host_end = authority.len;
        }
    }
    let raw_host = authority[raw_host_start..raw_host_end];
    if raw_host.len == 0 && authority.len > 0 { return [], [], [], false; }
    var canonical_host = str(raw_host);
    if canonical_host.len > 0 && canonical_host[canonical_host.len - 1] == '.' {
        canonical_host.resize(canonical_host.len - 1, 0);
    }
    var all_dots = true;
    for byte in canonical_host { if byte != '.' { all_dots = false; break; } }
    if all_dots {
        // Go's cookiejar canonicalHost trims one trailing dot and preserves
        // the remaining empty/all-dot host values for its jar key.
        for byte in canonical_host { host.push(w2_cookiejar_ascii_lower(byte)); }
    } else if find(canonical_host, ":") >= 0 || find(canonical_host, "%") >= 0 {
        for byte in canonical_host { host.push(w2_cookiejar_ascii_lower(byte)); }
    } else {
        let ascii_host, host_ok = W2HttpClient::IDNALookupToASCII(canonical_host);
        if !host_ok { return [], [], [], false; }
        host.append(ascii_host);
    }

    path.push('/');
    if authority_end < remainder.len && remainder[authority_end] == '/' {
        let suffix = remainder[authority_end..];
        var path_end = find_any(suffix, COOKIEJAR_URL_SUFFIX);
        if path_end < 0 { path_end = suffix.len; }
        let raw_path = suffix[..path_end];
        var decoded_path: u8[>..] = [];
        if !w2_cookiejar_decode_path(raw_path, decoded_path) { return [], [], [], false; }
        path = copy(decoded_path);
    }
    return scheme, host, path, true;
}

fn w2_cookiejar_decode_path(raw: const u8[:], out: u8[>..]&) -> bool {
    var index = 0;
    while index < raw.len {
        if raw[index] != '%' {
            out.push(raw[index]);
            index++;
            continue;
        }
        if index + 2 >= raw.len { return false; }
        let high = w2_cookiejar_hex(raw[index + 1]);
        let low = w2_cookiejar_hex(raw[index + 2]);
        if high < 0 || low < 0 { return false; }
        out.push(((high << 4) | low) as! u8);
        index += 3;
    }
    return true;
}

fn w2_cookiejar_hex(byte: u8) -> i64 {
    if byte >= '0' && byte <= '9' { return byte - '0'; }
    if byte >= 'a' && byte <= 'f' { return byte - 'a' + 10; }
    if byte >= 'A' && byte <= 'F' { return byte - 'A' + 10; }
    return -1;
}
