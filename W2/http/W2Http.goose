import A from "../../A";
import S from "../../S";
import X from "../../X";
import http from "github.com/kaitk/goose-http@v0.5.10";

namespace W2Http;

let W2_URL_AUTHORITY_END = byte_set("/?#");
let W2_URL_REFERENCE_SUFFIX = byte_set("?#");
const W2_HTTP_DEFAULT_MAX_COOKIES: i64 = 3000;

// CookieNumWithinMax applies net/http's default cookie limit and its
// GODEBUG=httpcookiemaxnum override. A value of zero means unlimited.
fn CookieNumWithinMax(cookie_count: i64) -> bool {
    let max_cookies = CookieMaxNum();
    return max_cookies == 0 || cookie_count <= max_cookies;
}

// CookieMaxNum returns net/http's effective cookie limit for the current
// GODEBUG environment value. Zero means unlimited.
fn CookieMaxNum() -> i64 {
    var godebug: u8[>..] = [];
    env("GODEBUG", godebug);
    return w2_http_cookie_max_from_godebug(godebug);
}

fn w2_http_cookie_max_from_godebug(godebug: const u8[:]) -> i64 {
    let settings = S::Split(godebug, ",");
    var value: u8[>..] = [];
    var found = false;
    for setting in settings {
        let equals = find(setting, "=");
        if equals < 0 || setting[..equals] != "httpcookiemaxnum" { continue; }
        let raw_value = setting[equals + 1..];
        let pattern = find(raw_value, "#");
        value.clear();
        value.append(if pattern >= 0 { raw_value[..pattern] } else { raw_value });
        found = true;
    }
    if !found || value.len == 0 { return W2_HTTP_DEFAULT_MAX_COOKIES; }
    let parsed, valid = w2_http_parse_cookie_max(value);
    return if valid { parsed } else { W2_HTTP_DEFAULT_MAX_COOKIES };
}

fn w2_http_parse_cookie_max(value: const u8[:]) -> i64, bool {
    if value.len == 0 { return 0, false; }
    let negative = value[0] == '-';
    let has_sign = negative || value[0] == '+';
    let start = if has_sign { 1 } else { 0 };
    if start == value.len { return 0, false; }
    let limit: u64 = if negative { 9223372036854775808 } else { 9223372036854775807 };
    var magnitude: u64 = 0;
    for index in start..value.len {
        let byte = value[index];
        if byte < '0' || byte > '9' { return 0, false; }
        let digit = (byte - '0') as u64;
        if magnitude > (limit - digit) / 10 { return 0, false; }
        magnitude = magnitude * 10 + digit;
    }
    if negative {
        if magnitude == limit { return -9223372036854775807 - 1, true; }
        return -(magnitude as! i64), true;
    }
    return magnitude as! i64, true;
}

// Gotro request headers can retain LF-only lines accepted by net/http, so
// these accessors handle LF and CRLF without changing the stored wire bytes.
fn w2_http_request_field_at(
    fields: const u8[:],
    pos:    i64,
) -> const u8[:], const u8[:], i64 {
    let line_offset = find(fields[pos..], "\n");
    if line_offset < 0 { return fields[..0], fields[..0], fields.len; }
    let line_lf = pos + line_offset;
    let line_end = if line_lf > pos && fields[line_lf - 1] == '\r' { line_lf - 1 } else { line_lf };
    let line = fields[pos..line_end];
    let colon = find(line, ":");
    if colon < 0 { return fields[..0], fields[..0], line_lf + 1; }
    var value_start = colon + 1;
    var value_end = line.len;
    while value_start < value_end && (line[value_start] == ' ' || line[value_start] == '\t') {
        value_start++;
    }
    while value_end > value_start && (line[value_end - 1] == ' ' || line[value_end - 1] == '\t') {
        value_end--;
    }
    return line[..colon], line[value_start..value_end], line_lf + 1;
}

// Unfold continuations like fasthttp's MIME header scanner. Joined values are
// appended to caller-owned storage; ordinary fields still borrow wire bytes.
fn w2_http_request_field_at_unfolded(
    fields:        const u8[:],
    pos:           i64,
    value_storage: u8[>..]&,
) -> const u8[:], const u8[:], i64, bool {
    let name, value, next = w2_http_request_field_at(fields, pos);
    if name.len == 0 || next <= pos { return name, value, next, false; }
    var continuation = next;
    let value_start = value_storage.len;
    var found_continuation = false;
    while continuation < fields.len && (fields[continuation] == ' ' || fields[continuation] == '\t') {
        let line_offset = find(fields[continuation..], "\n");
        if line_offset < 0 { break; }
        let line_lf = continuation + line_offset;
        let line_end = if line_lf > continuation && fields[line_lf - 1] == '\r' { line_lf - 1 } else { line_lf };
        let line = fields[continuation..line_end];
        var trim_start = 0;
        var trim_end = line.len;
        while trim_start < trim_end && (line[trim_start] == ' ' || line[trim_start] == '\t') { trim_start++; }
        while trim_end > trim_start && (line[trim_end - 1] == ' ' || line[trim_end - 1] == '\t') { trim_end--; }
        if !found_continuation {
            value_storage.append(value);
            found_continuation = true;
        }
        value_storage.push(' ');
        value_storage.append(line[trim_start..trim_end]);
        continuation = line_lf + 1;
    }
    if !found_continuation { return name, value, next, false; }
    var value_end = value_storage.len;
    while value_end > value_start &&
        (value_storage[value_end - 1] == ' ' || value_storage[value_end - 1] == '\t') {
        value_end--;
    }
    return name, value_storage[value_start..value_end], continuation, true;
}

// RequestHeaderFirst returns an owned copy of the first matching value so
// obsolete folded lines can be unfolded without changing req.fields.
fn RequestHeaderFirst(req: const http::Request&, name: const u8[:]) -> u8[>..], bool {
    if w2_http_request_header_removed_by_framing(req, name) { return [], false; }
    var value_storage: u8[>..] = [];
    var pos = 0;
    while pos < req.fields.len {
        let field_name, field_value, next, _ =
            w2_http_request_field_at_unfolded(req.fields, pos, value_storage);
        if http::same_name(field_name, name) {
            let owned_value: u8[>..] = str(field_value);
            return owned_value, true;
        }
        if next <= pos { break; }
        pos = next;
    }
    return [], false;
}

fn w2_http_request_header_first_raw(req: const http::Request&, name: const u8[:]) -> const u8[:], bool {
    if w2_http_request_header_removed_by_framing(req, name) { return req.fields[..0], false; }
    var pos = 0;
    while pos < req.fields.len {
        let field_name, field_value, next = w2_http_request_field_at(req.fields, pos);
        if http::same_name(field_name, name) { return field_value, true; }
        if next <= pos { break; }
        pos = next;
    }
    return req.fields[..0], false;
}

// RequestAuthority returns an absolute-form target's nonempty host without
// userinfo, otherwise CONNECT authority form or the Host field.
fn RequestAuthority(req: const http::Request&) -> const u8[:] {
    if req.method == "CONNECT" && find(req.target, "/") < 0 &&
        find(req.target, "?") < 0 && find(req.target, "#") < 0 {
        return req.target;
    }
    let target = req.target;
    if target.len > 0 && target[0] != '/' && target != "*" {
        let scheme_end = find(target, ":");
        if scheme_end >= 0 && target.len - scheme_end >= 3 &&
            target[scheme_end + 1..scheme_end + 3] == "//" {
            let absolute_authority = target[scheme_end + 3..];
            var authority_end = 0;
            while authority_end < absolute_authority.len && absolute_authority[authority_end] != '/' &&
                absolute_authority[authority_end] != '?' { authority_end++; }
            var authority_start = 0;
            for index in authority_end {
                if absolute_authority[index] == '@' { authority_start = index + 1; }
            }
            if authority_start < authority_end {
                return absolute_authority[authority_start..authority_end];
            }
        }
    }
    let host, has_host = w2_http_request_header_first_raw(req, "Host");
    return if has_host { host } else { req.target[..0] };
}

// RequestHeaders lowercases names and keeps the last value for ordinary
// duplicates. Special fields follow fasthttp's replacement rules, including
// removing an earlier value when a later Host, Content-Type, User-Agent, or
// Trailer field is empty. Trailer names are canonicalized, with the last
// Trailer field replacing earlier values. Cookie fields are parsed and
// combined like W.Context.Headers. Raw Transfer-Encoding fields are omitted
// because fasthttp consumes them; chunked requests expose a synthesized value
// while Content-Length remains omitted. Empty requests other than GET and HEAD
// expose fasthttp's synthesized Content-Length of zero. Non-persistent
// requests expose the synthesized Connection: close value.
fn RequestHeaders(
    req:         const http::Request&,
    key_storage: u8[>..]&,
) -> dictionary<const u8[:], const u8[:]> {
    var headers = dictionary<const u8[:], const u8[:]> {};
    var cookie_header: u8[>..] = [];
    var cookie_count = 0;
    var has_content_length = false;
    var transfer_encoding_count = 0;
    var identity_transfer_encoding = false;
    var connection_close = false;
    var connection_value: u8[>..] = [];
    var has_connection_value = false;
    var pos = 0;
    while pos < req.fields.len {
        let name, value, next, _ = w2_http_request_field_at_unfolded(req.fields, pos, key_storage);
        if http::same_name(name, "Content-Length") { has_content_length = true; }
        if http::same_name(name, "Transfer-Encoding") {
            transfer_encoding_count++;
            identity_transfer_encoding = transfer_encoding_count == 1 && http::same_name(value, "identity");
        }
        if name.len > 0 && !http::same_name(name, "Transfer-Encoding") &&
            !w2_http_request_header_removed_by_framing(req, name) {
            if http::same_name(name, "Cookie") {
                w2_http_append_cookie_field(value, cookie_header, cookie_count);
            } else if http::same_name(name, "Connection") {
                if value == "close" {
                    connection_close = true;
                } else {
                    connection_close = false;
                    // fasthttp's HTTP/1.0 keep-alive inference peeks the
                    // first retained Connection field, while the snapshot
                    // itself still uses the last field value.
                    if !has_connection_value {
                        connection_value.append(value);
                        has_connection_value = true;
                    }
                    headers.insert("connection", value);
                }
            } else if http::same_name(name, "Trailer") {
                let trailer_start = key_storage.len;
                let trailer_count = w2_http_append_canonical_trailer_value(value, key_storage);
                if trailer_count > 0 {
                    headers.insert("trailer", key_storage[trailer_start..key_storage.len]);
                } else {
                    headers.remove("trailer");
                }
            } else {
                let normalized = S::ToLower(name);
                if w2_http_request_header_empty_special_is_omitted(name, value) {
                    if !http::same_name(name, "Content-Length") { headers.remove(normalized); }
                } else {
                    let key_start = key_storage.len;
                    for byte in normalized { key_storage.push(byte); }
                    headers.insert(key_storage[key_start..key_storage.len], value);
                }
            }
        }
        if next <= pos { break; }
        pos = next;
    }
    if cookie_count > 0 {
        let value_start = key_storage.len;
        for byte in cookie_header { key_storage.push(byte); }
        headers.insert("cookie", key_storage[value_start..key_storage.len]);
    }
    if req.chunked {
        headers.insert("transfer-encoding", "chunked");
    } else if req.method.len > 0 && !has_content_length && req.body == 0 && req.method != "GET" && req.method != "HEAD" {
        if transfer_encoding_count == 0 || (transfer_encoding_count == 1 && identity_transfer_encoding) {
            headers.insert("content-length", "0");
        }
    }
    if req.minor == 0 && !connection_close {
        connection_close = !has_connection_value ||
            !w2_http_fasthttp_has_header_value(connection_value, "keep-alive");
    }
    if connection_close { headers.insert("connection", "close"); }
    return headers;
}

fn w2_http_fasthttp_has_header_value(values: const u8[:], value: const u8[:]) -> bool {
    var position = 0;
    while position <= values.len {
        let comma = find(values[position..], ",");
        let end = if comma < 0 { values.len } else { position + comma };
        var start = position;
        var trimmed_end = end;
        while start < trimmed_end && values[start] == ' ' { start++; }
        while trimmed_end > start && values[trimmed_end - 1] == ' ' { trimmed_end--; }
        if http::same_name(values[start..trimmed_end], value) { return true; }
        if comma < 0 { break; }
        position = end + 1;
    }
    return false;
}

fn w2_http_request_header_empty_special_is_omitted(name: const u8[:], value: const u8[:]) -> bool {
    if value.len != 0 { return false; }
    return http::same_name(name, "Host") || http::same_name(name, "Content-Length") ||
        http::same_name(name, "Content-Type") || http::same_name(name, "User-Agent") ||
        http::same_name(name, "Trailer");
}

fn w2_http_append_canonical_trailer_value(value: const u8[:], output: u8[>..]&) -> i64 {
    var count = 0;
    var position = 0;
    while position <= value.len {
        let comma = find(value[position..], ",");
        let end = if comma < 0 { value.len } else { position + comma };
        let raw_name = value[position..end];
        var name_start = 0;
        var name_end = raw_name.len;
        while name_start < name_end && (raw_name[name_start] == ' ' || raw_name[name_start] == '\t') {
            name_start++;
        }
        while name_end > name_start && (raw_name[name_end - 1] == ' ' || raw_name[name_end - 1] == '\t') {
            name_end--;
        }
        let name = raw_name[name_start..name_end];
        if name.len > 0 {
            if count > 0 { output.append(", "); }
            var capitalize = true;
            for byte in name {
                if byte == '-' {
                    output.push(byte);
                    capitalize = true;
                    continue;
                }
                if capitalize && byte >= 'a' && byte <= 'z' { output.push(byte - 'a' + 'A'); }
                else if !capitalize && byte >= 'A' && byte <= 'Z' { output.push(byte - 'A' + 'a'); }
                else { output.push(byte); }
                capitalize = false;
            }
            count++;
        }
        if comma < 0 { break; }
        position = end + 1;
    }
    return count;
}

fn w2_http_cookie_trim_spaces(value: const u8[:]) -> const u8[:] {
    var start = 0;
    var end = value.len;
    while start < end && value[start] == ' ' { start++; }
    while end > start && value[end - 1] == ' ' { end--; }
    return value[start..end];
}

fn w2_http_cookie_value_valid(value: const u8[:]) -> bool {
    for byte in value {
        if byte == '"' || byte == ';' || byte == '\\' { return false; }
    }
    return true;
}

fn w2_http_append_cookie_pair(
    key:          const u8[:],
    raw_value:    const u8[:],
    output:       u8[>..]&,
    cookie_count: i64&,
) {
    let normalized_key = w2_http_cookie_trim_spaces(key);
    var value = w2_http_cookie_trim_spaces(raw_value);
    if value.len >= 2 && value[0] == '"' && value[value.len - 1] == '"' {
        value = value[1..value.len - 1];
    }
    if (normalized_key.len == 0 && value.len == 0) || !w2_http_cookie_value_valid(value) { return; }
    if cookie_count > 0 { output.append("; "); }
    if normalized_key.len > 0 {
        output.append(normalized_key);
        output.push('=');
    }
    output.append(value);
    cookie_count++;
}

fn w2_http_append_cookie_field(field: const u8[:], output: u8[>..]&, cookie_count: i64&) {
    var start = 0;
    while start < field.len {
        let separator = find(field[start..], ";");
        let end = if separator < 0 { field.len } else { start + separator };
        let pair = field[start..end];
        let equals = find(pair, "=");
        if equals < 0 {
            w2_http_append_cookie_pair("", pair, output, cookie_count);
        } else {
            w2_http_append_cookie_pair(pair[..equals], pair[equals + 1..], output, cookie_count);
        }
        if end == field.len { break; }
        start = end + 1;
        if start < field.len && field[start] == ' ' { start++; }
    }
}

// HeaderField holds borrowed field-name and value bytes. Keep the referenced
// bytes alive while the fields are in use. Use HasValue=false for keys whose
// value slice is nil or empty.
struct HeaderField {
    Name:     const u8[:],
    Value:    const u8[:],
    HasValue: bool,
}

// RequestHeaderValues returns every visible parsed request-header value in
// wire order, case-insensitively, unfolding obsolete continuations with one
// space. It omits Transfer-Encoding on HTTP/1.0 and
// chunked requests, and Content-Length on chunked requests, as net/http does.
// The raw wire bytes remain available in the request's fields slice.
fn RequestHeaderValues(req: const http::Request&, name: const u8[:]) -> A::StringList {
    var values = A::NewStringList();
    var value_storage: u8[>..] = [];
    var pos = 0;
    while pos < req.fields.len {
        let field_name, field_value, next, _ =
            w2_http_request_field_at_unfolded(req.fields, pos, value_storage);
        if http::same_name(field_name, name) && !w2_http_request_header_removed_by_framing(req, field_name) {
            A::StringListPush(values, field_value);
        }
        if next <= pos { break; }
        pos = next;
    }
    return values;
}

// RequestHeaderClone returns an owned X::Any map whose canonical header names
// map to ordered string arrays, matching net/http.Request.Header.Clone.
fn RequestHeaderClone(req: const http::Request&) -> X::Any {
    var names = A::NewStringList();
    var key_storage: u8[>..] = [];
    var pos = 0;
    while pos < req.fields.len {
        let name, _, next, _ = w2_http_request_field_at_unfolded(req.fields, pos, key_storage);
        if name.len > 0 && !http::same_name(name, "Host") && !http::same_name(name, "Transfer-Encoding") &&
            !(req.chunked && http::same_name(name, "Trailer")) {
            let canonical = w2_http_canonical_header_key(name);
            if !A::StringListContains(names, canonical) { A::StringListPush(names, canonical); }
        }
        if next <= pos { break; }
        pos = next;
    }

    var map_builder = X::AnyMapBegin();
    for name_index in A::StringListLen(names) {
        let name = A::StringListAt(names, name_index);
        var values_builder = X::AnyArrayBegin();
        var value_storage: u8[>..] = [];
        var field_pos = 0;
        while field_pos < req.fields.len {
            let field_name, field_value, next, _ =
                w2_http_request_field_at_unfolded(req.fields, field_pos, value_storage);
            if field_name.len > 0 && !http::same_name(field_name, "Host") &&
                !http::same_name(field_name, "Transfer-Encoding") &&
                !(req.chunked && http::same_name(field_name, "Trailer")) &&
                w2_http_canonical_header_key(field_name) == name {
                var item = X::AnyString(field_value);
                if !X::AnyArrayAppend(values_builder, item) { return X::AnyInvalid(); }
            }
            if next <= field_pos { break; }
            field_pos = next;
        }
        var values = X::AnyArrayFinish(values_builder);
        if !X::AnyMapAppendString(map_builder, name, values) { return X::AnyInvalid(); }
    }
    return X::AnyMapFinish(map_builder);
}

fn w2_http_canonical_header_key(name: const u8[:]) -> u8[>..] {
    var canonical: u8[>..] = [];
    var upper_next = true;
    for byte in name {
        if upper_next && byte >= 'a' && byte <= 'z' { canonical.push(byte - 32); }
        else if !upper_next && byte >= 'A' && byte <= 'Z' { canonical.push(byte + 32); }
        else { canonical.push(byte); }
        upper_next = byte == '-';
    }
    return canonical;
}

fn w2_http_request_header_removed_by_framing(req: const http::Request&, name: const u8[:]) -> bool {
    if http::same_name(name, "Transfer-Encoding") && (req.minor == 0 || req.chunked) { return true; }
    return req.chunked && http::same_name(name, "Content-Length");
}

// RequestHeaderHasToken checks the first value returned by net/http.Header.Get
// for a case-insensitive token bounded by comma, space, or tab.
fn RequestHeaderHasToken(req: const http::Request&, name: const u8[:], token: const u8[:]) -> bool {
    let values = RequestHeaderValues(req, name);
    if A::StringListLen(values) == 0 { return false; }
    return w2_http_header_has_token(A::StringListAt(values, 0), token);
}

fn w2_http_header_has_token(value: const u8[:], token: const u8[:]) -> bool {
    if token.len == 0 || token.len > value.len { return false; }
    var start = 0;
    while start + token.len <= value.len {
        let end = start + token.len;
        let start_boundary = start == 0 || w2_http_header_token_boundary(value[start - 1]);
        let end_boundary = end == value.len || w2_http_header_token_boundary(value[end]);
        if start_boundary && end_boundary {
            var equal = true;
            for offset in token.len {
                if w2_http_ascii_lower(value[start + offset]) != w2_http_ascii_lower(token[offset]) {
                    equal = false;
                    break;
                }
            }
            if equal { return true; }
        }
        start++;
    }
    return false;
}

fn w2_http_header_token_boundary(byte: u8) -> bool {
    return byte == ' ' || byte == ',' || byte == '\t';
}

fn w2_http_ascii_lower(byte: u8) -> u8 {
    if byte >= 'A' && byte <= 'Z' { return byte + 32; }
    return byte;
}

// RequestCookiesNamed returns name/value/quoted triples in header order, like
// net/http.Request.CookiesNamed. A blank name matches no cookies.
fn RequestCookiesNamed(req: const http::Request&, name: const u8[:]) -> A::StringList {
    return w2_request_cookies(req, name, false);
}

// RequestCookies returns all valid request cookies as name/value/quoted
// triples in header order, like net/http.Request.Cookies.
fn RequestCookies(req: const http::Request&) -> A::StringList {
    return w2_request_cookies(req, "", true);
}

fn w2_request_cookies(req: const http::Request&, name: const u8[:], include_all: bool) -> A::StringList {
    var cookies = A::NewStringList();
    if !CookieNumWithinMax(w2_request_cookie_count(req)) { return cookies; }
    let cookie_fields = RequestHeaderValues(req, "Cookie");
    for field_index in A::StringListLen(cookie_fields) {
        let field = A::StringListAt(cookie_fields, field_index);
        let pairs = S::Split(field, ";");
        for pair_value in pairs {
            let pair = w2_cookie_trim_ows(pair_value);
            let equals = find(pair, "=");
            if equals < 0 { continue; }
            let cookie_name = w2_cookie_trim_ows(pair[..equals]);
            if !w2_http_token_is_valid(cookie_name) || (!include_all && cookie_name != name) { continue; }
            let cookie_value, quoted, value_valid = w2_parse_cookie_value(w2_cookie_trim_ows(pair[equals + 1..]), true);
            if !value_valid { continue; }
            A::StringListPush(cookies, cookie_name);
            A::StringListPush(cookies, cookie_value);
            A::StringListPush(cookies, if quoted { "true" } else { "false" });
        }
    }
    return cookies;
}

// RequestCookieValues returns the matching values in header order. Cookie
// names are case-sensitive, and the returned strings are owned.
fn RequestCookieValues(req: const http::Request&, name: const u8[:]) -> A::StringList {
    var values = A::NewStringList();
    if name.len == 0 { return values; }
    let cookies = RequestCookiesNamed(req, name);
    let cookie_count = A::StringListLen(cookies) / 3;
    for cookie_index in cookie_count {
        A::StringListPush(values, A::StringListAt(cookies, cookie_index * 3 + 1));
    }
    return values;
}

// Go's net/http readCookies rejects the entire request-cookie set when the
// semicolon count plus one across Cookie fields exceeds its default limit.
fn w2_request_cookie_count(req: const http::Request&) -> i64 {
    var count = 0;
    let cookie_fields = RequestHeaderValues(req, "Cookie");
    for field_index in A::StringListLen(cookie_fields) {
        let value = A::StringListAt(cookie_fields, field_index);
        count++;
        for byte in value { if byte == ';' { count++; } }
    }
    return count;
}

// RequestCookieValue returns the first matching request-cookie value, like
// net/http.Request.Cookie. The boolean distinguishes a missing cookie from an
// explicitly empty value.
fn RequestCookieValue(req: const http::Request&, name: const u8[:]) -> u8[>..], bool {
    let values = RequestCookieValues(req, name);
    if A::StringListLen(values) == 0 { return [], false; }
    return str(A::StringListAt(values, 0)), true;
}

// ResponseLocation resolves a nonempty Location value against request_url,
// returning an owned URL string and 0. Error 1 means no Location was sent;
// error 2 means request_url is not an absolute hierarchical URL.
fn ResponseLocation(location: const u8[:], request_url: const u8[:]) -> u8[>..], i64 {
    if location.len == 0 { return [], 1; }
    if w2_url_reference_has_scheme(location) || request_url.len == 0 { return str(location), 0; }

    let scheme_end = find(request_url, "://");
    guard scheme_end > 0 && w2_url_scheme_is_valid(request_url[..scheme_end]) else { return [], 2; }
    let authority_start = scheme_end + 3;
    let rest = request_url[authority_start..];
    var authority_end = find_any(rest, W2_URL_AUTHORITY_END);
    if authority_end < 0 { authority_end = rest.len; }
    guard authority_end > 0 else { return [], 2; }
    let origin = request_url[..authority_start + authority_end];
    if starts_with(location, "//") { return str(request_url[..scheme_end + 1], location), 0; }

    if location[0] == '#' {
        let fragment = find(rest[authority_end..], "#");
        let base_without_fragment = if fragment < 0 { rest[authority_end..] }
            else { rest[authority_end..authority_end + fragment] };
        return str(origin, base_without_fragment, location), 0;
    }

    var base_suffix = rest[authority_end..];
    let base_fragment = find(base_suffix, "#");
    if base_fragment >= 0 { base_suffix = base_suffix[..base_fragment]; }
    let base_query = find(base_suffix, "?");
    let base_path = if base_query < 0 { base_suffix } else { base_suffix[..base_query] };

    if location[0] == '?' { return str(origin, base_path, location), 0; }

    let location_suffix_at = find_any(location, W2_URL_REFERENCE_SUFFIX);
    let location_path = if location_suffix_at < 0 { location } else { location[..location_suffix_at] };
    let location_suffix = if location_suffix_at < 0 { "" } else { location[location_suffix_at..] };
    if location[0] == '/' {
        return str(origin, w2_remove_url_dot_segments(location_path), location_suffix), 0;
    }

    var slash = -1;
    for index in base_path.len {
        if base_path[index] == '/' { slash = index; }
    }
    let directory: const u8[:] = if base_path.len == 0 { "/" }
        else if slash < 0 { "/" } else { base_path[..slash + 1] };
    let joined = str(directory, location_path);
    return str(origin, w2_remove_url_dot_segments(joined), location_suffix), 0;
}

fn w2_url_reference_has_scheme(value: const u8[:]) -> bool {
    let colon = find(value, ":");
    return colon > 0 && w2_url_scheme_is_valid(value[..colon]);
}

fn w2_url_scheme_is_valid(value: const u8[:]) -> bool {
    if value.len == 0 { return false; }
    let first = value[0];
    if !(first >= 'A' && first <= 'Z' || first >= 'a' && first <= 'z') { return false; }
    var index = 1;
    while index < value.len {
        let byte = value[index];
        if !(byte >= 'A' && byte <= 'Z' || byte >= 'a' && byte <= 'z' || byte >= '0' && byte <= '9'
             || byte == '+' || byte == '-' || byte == '.') { return false; }
        index++;
    }
    return true;
}

fn w2_remove_url_dot_segments(path: const u8[:]) -> u8[>..] {
    let absolute = path.len > 0 && path[0] == '/';
    var starts: i64[>..] = [];
    var ends:   i64[>..] = [];
    var trailing_slash = path.len > 0 && path[path.len - 1] == '/';
    var start = if absolute { 1 } else { 0 };
    while start <= path.len {
        let slash = find(path[start..], "/");
        let end = if slash < 0 { path.len } else { start + slash };
        let segment = path[start..end];
        let last = end == path.len;
        if segment == "." {
            if last { trailing_slash = true; }
        } else if segment == ".." {
            if starts.len > 0 {
                starts.resize(starts.len - 1, 0);
                ends.resize(ends.len - 1, 0);
            }
            if last { trailing_slash = true; }
        } else if segment.len > 0 {
            starts.push(start);
            ends.push(end);
        } else if !last {
            starts.push(start);
            ends.push(end);
        }
        if last { break; }
        start = end + 1;
    }

    var result: u8[>..] = [];
    if absolute { result.push('/'); }
    for index in starts.len {
        if index > 0 { result.push('/'); }
        result.append(path[starts[index]..ends[index]]);
    }
    if trailing_slash && result.len > 0 && result[result.len - 1] != '/' { result.push('/'); }
    if absolute && result.len == 0 { result.push('/'); }
    return result;
}

// ByteRange is a half-open byte interval in the selected representation.
struct ByteRange {
    Start:  i64,
    Length: i64,
}

// ParseByteRanges parses the byte-range form used by net/http.ServeContent.
// Over-limit headers are ignored, matching Go's default 200-range limit.
fn ParseByteRanges(value: const u8[:], size: i64) -> ByteRange[>..], bool {
    var ranges: ByteRange[>..] = [];
    if value.len == 0 { return ranges, true; }
    if size < 0 || !starts_with(value, "bytes=") { return ranges, false; }

    let spec = value[6..];
    var count = 1;
    for byte in spec { if byte == ',' { count++; } }
    if count > 200 { return ranges, true; }

    var no_overlap = false;
    var start = 0;
    while start <= spec.len {
        let comma = find(spec[start..], ",");
        let end = if comma < 0 { spec.len } else { start + comma };
        let part = w2_http_trim_range(spec[start..end]);
        if part.len > 0 {
            let dash = find(part, "-");
            if dash < 0 { return [], false; }
            let first = w2_http_trim_range(part[..dash]);
            let last = w2_http_trim_range(part[dash + 1..]);
            if first.len == 0 {
                if last.len == 0 || last[0] == '-' { return [], false; }
                let suffix, ok = w2_http_parse_range_integer(last);
                if !ok || suffix < 0 { return [], false; }
                let bounded_suffix = if suffix > size { size } else { suffix };
                let range_start = size - bounded_suffix;
                ranges.push(ByteRange { Start: range_start, Length: size - range_start });
            } else {
                let range_start, start_ok = w2_http_parse_range_integer(first);
                if !start_ok || range_start < 0 { return [], false; }
                if range_start >= size {
                    no_overlap = true;
                } else if last.len == 0 {
                    ranges.push(ByteRange { Start: range_start, Length: size - range_start });
                } else {
                    let range_end, end_ok = w2_http_parse_range_integer(last);
                    if !end_ok || range_start > range_end { return [], false; }
                    let bounded_end = if range_end >= size { size - 1 } else { range_end };
                    ranges.push(ByteRange { Start: range_start, Length: bounded_end - range_start + 1 });
                }
            }
        }
        if comma < 0 { break; }
        start = end + 1;
    }
    if no_overlap && ranges.len == 0 { return ranges, false; }
    return ranges, true;
}

fn w2_http_trim_range(value: const u8[:]) -> const u8[:] {
    var first = 0;
    var last = value.len;
    while first < last && (value[first] == ' ' || value[first] == '\t' || value[first] == '\r' || value[first] == '\n') {
        first++;
    }
    while last > first && (value[last - 1] == ' ' || value[last - 1] == '\t' || value[last - 1] == '\r' || value[last - 1] == '\n') {
        last--;
    }
    return value[first..last];
}

fn w2_http_parse_range_integer(value: const u8[:]) -> i64, bool {
    if value.len == 0 { return 0, false; }
    if value[0] == '-' {
        for index in 1..value.len { if value[index] != '0' { return 0, false; } }
        return 0, value.len > 1;
    }
    var index = if value[0] == '+' { 1 } else { 0 };
    if index == value.len { return 0, false; }
    var number: i64 = 0;
    while index < value.len {
        let byte = value[index];
        if byte < '0' || byte > '9' { return 0, false; }
        let digit = (byte - '0') as! i64;
        if number > (9223372036854775807 - digit) / 10 { return 0, false; }
        number = number * 10 + digit;
        index++;
    }
    return number, true;
}

// ParseHTTPVersion accepts the one-digit HTTP/X.Y form used by net/http.
// Unsupported or malformed versions return zero values and false.
fn ParseHTTPVersion(value: const u8[:]) -> i64, i64, bool {
    if value.len != 8 || value[..5] != "HTTP/" || value[6] != '.' { return 0, 0, false; }
    let major, major_ok = w2_http_parse_digits(value[5..6]);
    let minor, minor_ok = w2_http_parse_digits(value[7..8]);
    if !major_ok || !minor_ok { return 0, 0, false; }
    return major, minor, true;
}

// DetectContentType mirrors net/http.DetectContentType, examining at most the
// first 512 bytes and returning the MIME sniff result without allocating.
fn DetectContentType(input: const u8[:]) -> const u8[:] {
    let data = if input.len > 512 { input[..512] } else { input };
    var first_non_ws = 0;
    while first_non_ws < data.len && w2_http_sniff_is_whitespace(data[first_non_ws]) {
        first_non_ws++;
    }

    if w2_http_sniff_html(data, first_non_ws, "<!DOCTYPE HTML") ||
        w2_http_sniff_html(data, first_non_ws, "<HTML") ||
        w2_http_sniff_html(data, first_non_ws, "<HEAD") ||
        w2_http_sniff_html(data, first_non_ws, "<SCRIPT") ||
        w2_http_sniff_html(data, first_non_ws, "<IFRAME") ||
        w2_http_sniff_html(data, first_non_ws, "<H1") ||
        w2_http_sniff_html(data, first_non_ws, "<DIV") ||
        w2_http_sniff_html(data, first_non_ws, "<FONT") ||
        w2_http_sniff_html(data, first_non_ws, "<TABLE") ||
        w2_http_sniff_html(data, first_non_ws, "<A") ||
        w2_http_sniff_html(data, first_non_ws, "<STYLE") ||
        w2_http_sniff_html(data, first_non_ws, "<TITLE") ||
        w2_http_sniff_html(data, first_non_ws, "<B") ||
        w2_http_sniff_html(data, first_non_ws, "<BODY") ||
        w2_http_sniff_html(data, first_non_ws, "<BR") ||
        w2_http_sniff_html(data, first_non_ws, "<P") ||
        w2_http_sniff_html(data, first_non_ws, "<!--") {
        return "text/html; charset=utf-8";
    }
    if w2_http_sniff_masked(data, first_non_ws, "<?xml", "\xff\xff\xff\xff\xff") {
        return "text/xml; charset=utf-8";
    }
    if w2_http_sniff_prefix(data, 0, "%PDF-") { return "application/pdf"; }
    if w2_http_sniff_prefix(data, 0, "%!PS-Adobe-") { return "application/postscript"; }

    if w2_http_sniff_masked(data, 0, "\xfe\xff\x00\x00", "\xff\xff\x00\x00") {
        return "text/plain; charset=utf-16be";
    }
    if w2_http_sniff_masked(data, 0, "\xff\xfe\x00\x00", "\xff\xff\x00\x00") {
        return "text/plain; charset=utf-16le";
    }
    if w2_http_sniff_masked(data, 0, "\xef\xbb\xbf\x00", "\xff\xff\xff\x00") {
        return "text/plain; charset=utf-8";
    }

    if w2_http_sniff_prefix(data, 0, "\x00\x00\x01\x00") ||
        w2_http_sniff_prefix(data, 0, "\x00\x00\x02\x00") { return "image/x-icon"; }
    if w2_http_sniff_prefix(data, 0, "BM") { return "image/bmp"; }
    if w2_http_sniff_prefix(data, 0, "GIF87a") || w2_http_sniff_prefix(data, 0, "GIF89a") {
        return "image/gif";
    }
    if w2_http_sniff_masked(
        data,
        0,
        "RIFF\x00\x00\x00\x00WEBPVP",
        "\xff\xff\xff\xff\x00\x00\x00\x00\xff\xff\xff\xff\xff\xff",
    ) { return "image/webp"; }
    if w2_http_sniff_prefix(data, 0, "\x89PNG\x0d\x0a\x1a\x0a") { return "image/png"; }
    if w2_http_sniff_prefix(data, 0, "\xff\xd8\xff") { return "image/jpeg"; }

    if w2_http_sniff_masked(
        data,
        0,
        "FORM\x00\x00\x00\x00AIFF",
        "\xff\xff\xff\xff\x00\x00\x00\x00\xff\xff\xff\xff",
    ) { return "audio/aiff"; }
    if w2_http_sniff_prefix(data, 0, "ID3") { return "audio/mpeg"; }
    if w2_http_sniff_prefix(data, 0, "OggS\x00") { return "application/ogg"; }
    if w2_http_sniff_prefix(data, 0, "MThd\x00\x00\x00\x06") { return "audio/midi"; }
    if w2_http_sniff_masked(
        data,
        0,
        "RIFF\x00\x00\x00\x00AVI ",
        "\xff\xff\xff\xff\x00\x00\x00\x00\xff\xff\xff\xff",
    ) { return "video/avi"; }
    if w2_http_sniff_masked(
        data,
        0,
        "RIFF\x00\x00\x00\x00WAVE",
        "\xff\xff\xff\xff\x00\x00\x00\x00\xff\xff\xff\xff",
    ) { return "audio/wave"; }
    if w2_http_sniff_mp4(data) { return "video/mp4"; }
    if w2_http_sniff_prefix(data, 0, "\x1a\x45\xdf\xa3") { return "video/webm"; }

    if w2_http_sniff_ms_font_object(data) { return "application/vnd.ms-fontobject"; }
    if w2_http_sniff_prefix(data, 0, "\x00\x01\x00\x00") { return "font/ttf"; }
    if w2_http_sniff_prefix(data, 0, "OTTO") { return "font/otf"; }
    if w2_http_sniff_prefix(data, 0, "ttcf") { return "font/collection"; }
    if w2_http_sniff_prefix(data, 0, "wOFF") { return "font/woff"; }
    if w2_http_sniff_prefix(data, 0, "wOF2") { return "font/woff2"; }

    if w2_http_sniff_prefix(data, 0, "\x1f\x8b\x08") { return "application/x-gzip"; }
    if w2_http_sniff_prefix(data, 0, "PK\x03\x04") { return "application/zip"; }
    if w2_http_sniff_prefix(data, 0, "Rar!\x1a\x07\x00") ||
        w2_http_sniff_prefix(data, 0, "Rar!\x1a\x07\x01\x00") {
        return "application/x-rar-compressed";
    }
    if w2_http_sniff_prefix(data, 0, "\x00asm") { return "application/wasm"; }

    if w2_http_sniff_is_text(data, first_non_ws) { return "text/plain; charset=utf-8"; }
    return "application/octet-stream";
}

fn w2_http_sniff_is_whitespace(byte: u8) -> bool {
    return byte == '\t' || byte == '\n' || byte == '\x0c' || byte == '\r' || byte == ' ';
}

fn w2_http_sniff_prefix(data: const u8[:], offset: i64, signature: const u8[:]) -> bool {
    if offset < 0 || offset + signature.len > data.len { return false; }
    return data[offset..offset + signature.len] == signature;
}

fn w2_http_sniff_masked(
    data:    const u8[:],
    offset:  i64,
    pattern: const u8[:],
    mask:    const u8[:],
) -> bool {
    if pattern.len != mask.len || offset < 0 || offset + pattern.len > data.len { return false; }
    for index in pattern.len {
        if data[offset + index] & mask[index] != pattern[index] { return false; }
    }
    return true;
}

fn w2_http_sniff_html(data: const u8[:], offset: i64, signature: const u8[:]) -> bool {
    if offset < 0 || offset + signature.len >= data.len { return false; }
    for index in signature.len {
        let expected = signature[index];
        var actual = data[offset + index];
        if expected >= 'A' && expected <= 'Z' { actual &= 0xdf; }
        if actual != expected { return false; }
    }
    let terminator = data[offset + signature.len];
    return terminator == ' ' || terminator == '>';
}

fn w2_http_sniff_mp4(data: const u8[:]) -> bool {
    if data.len < 12 || data[4..8] != "ftyp" { return false; }
    let box_size = (data[0] as! i64) * 16777216 + (data[1] as! i64) * 65536 + (data[2] as! i64) * 256 + data[3];
    if box_size > data.len || box_size % 4 != 0 { return false; }
    var offset = 8;
    while offset < box_size {
        if offset != 12 && data[offset..offset + 3] == "mp4" { return true; }
        offset += 4;
    }
    return false;
}

fn w2_http_sniff_ms_font_object(data: const u8[:]) -> bool {
    if data.len < 36 || data[34..36] != "LP" { return false; }
    for index in 34 { if data[index] != 0 { return false; } }
    return true;
}

fn w2_http_sniff_is_text(data: const u8[:], offset: i64) -> bool {
    for byte in data[offset..] {
        if byte <= 0x08 || byte == 0x0b || (byte >= 0x0e && byte <= 0x1a) || (byte >= 0x1c && byte <= 0x1f) {
            return false;
        }
    }
    return true;
}

// ParseHTTPTime accepts Go net/http's RFC1123, RFC850, and ANSI C HTTP date
// layouts. A false flag means the value is not a supported HTTP date.
fn ParseHTTPTime(value: const u8[:]) -> i64, bool {
    var year_text: u8[>..] = [];
    var month:     i64     = 0;
    var day:       i64     = 0;
    var hour:      i64     = 0;
    var minute:    i64     = 0;
    var second:    i64     = 0;
    if value.len == 29 {
        if value[3] != ',' || value[4] != ' ' || value[7] != ' ' || value[11] != ' ' || value[16] != ' '
            || value[19] != ':' || value[22] != ':' || value[25] != ' ' || !w2_http_short_weekday(value[..3])
            || !w2_http_zone_is_valid(value[26..29]) { return 0, false; }
        let parsed_day, day_ok = w2_http_parse_digits(value[5..7]);
        if !day_ok { return 0, false; }
        day = parsed_day;
        month = w2_http_month_number(value[8..11]);
        year_text.append(value[12..16]);
        let parsed_hour, parsed_minute, parsed_second, clock_ok = w2_http_parse_clock(value[17..25]);
        if !clock_ok { return 0, false; }
        hour = parsed_hour;
        minute = parsed_minute;
        second = parsed_second;
        if month == 0 { return 0, false; }
    } else if value.len == 30 {
        if value[6] != ',' || value[7] != ' ' || value[10] != '-' || value[14] != '-'
            || value[17] != ' ' || value[20] != ':' || value[23] != ':' || value[26] != ' '
            || !w2_http_long_weekday(value[..6]) || !w2_http_zone_is_valid(value[27..30]) { return 0, false; }
        let parsed_day, day_ok = w2_http_parse_digits(value[8..10]);
        if !day_ok { return 0, false; }
        day = parsed_day;
        month = w2_http_month_number(value[11..14]);
        let short_year, year_ok = w2_http_parse_digits(value[15..17]);
        if !year_ok { return 0, false; }
        year_text.append(if short_year >= 69 { "19" } else { "20" });
        year_text.append(value[15..17]);
        let parsed_hour, parsed_minute, parsed_second, clock_ok = w2_http_parse_clock(value[18..26]);
        if !clock_ok { return 0, false; }
        hour = parsed_hour;
        minute = parsed_minute;
        second = parsed_second;
        if month == 0 { return 0, false; }
    } else if value.len == 24 {
        if value[3] != ' ' || value[7] != ' ' || value[10] != ' ' || value[13] != ':' || value[16] != ':'
            || value[19] != ' ' || !w2_http_short_weekday(value[..3]) { return 0, false; }
        month = w2_http_month_number(value[4..7]);
        if value[8] == ' ' {
            let parsed_day, day_ok = w2_http_parse_digits(value[9..10]);
            if !day_ok { return 0, false; }
            day = parsed_day;
        } else {
            let parsed_day, day_ok = w2_http_parse_digits(value[8..10]);
            if !day_ok { return 0, false; }
            day = parsed_day;
        }
        year_text.append(value[20..24]);
        let parsed_hour, parsed_minute, parsed_second, clock_ok = w2_http_parse_clock(value[11..19]);
        if !clock_ok { return 0, false; }
        hour = parsed_hour;
        minute = parsed_minute;
        second = parsed_second;
        if month == 0 { return 0, false; }
    } else {
        return 0, false;
    }

    if year_text.len != 4 || hour < 0 || hour > 23 || minute < 0 || minute > 59 || second < 0 || second > 59 {
        return 0, false;
    }
    let year, year_ok = w2_http_parse_digits(year_text);
    if !year_ok { return 0, false; }
    let midnight, date_ok = w2_http_date_to_epoch(year, month, day);
    if !date_ok { return 0, false; }
    return midnight + hour * 3600 + minute * 60 + second, true;
}

fn w2_http_parse_digits(value: const u8[:]) -> i64, bool {
    if value.len == 0 { return 0, false; }
    var result = 0;
    for byte in value {
        if byte < '0' || byte > '9' { return 0, false; }
        result = result * 10 + (byte - '0');
    }
    return result, true;
}

fn w2_http_date_to_epoch(year: i64, month: i64, day: i64) -> i64, bool {
    if month < 1 || month > 12 || day < 1 { return 0, false; }
    var days_in_month: i64 = 31;
    if month == 2 {
        days_in_month = if year % 400 == 0 || year % 4 == 0 && year % 100 != 0 { 29 } else { 28 };
    } else if month == 4 || month == 6 || month == 9 || month == 11 {
        days_in_month = 30;
    }
    if day > days_in_month { return 0, false; }

    var adjusted_year = year;
    if month <= 2 { adjusted_year--; }
    var era = adjusted_year / 400;
    if adjusted_year < 0 && adjusted_year % 400 != 0 { era--; }
    let year_of_era = adjusted_year - era * 400;
    let adjusted_month = if month > 2 { month - 3 } else { month + 9 };
    let day_of_year = (153 * adjusted_month + 2) / 5 + day - 1;
    let day_of_era = year_of_era * 365 + year_of_era / 4 - year_of_era / 100 + day_of_year;
    let days = era * 146097 + day_of_era - 719468;
    return days * 86400, true;
}

fn w2_http_parse_clock(value: const u8[:]) -> i64, i64, i64, bool {
    if value.len != 8 || value[2] != ':' || value[5] != ':' { return 0, 0, 0, false; }
    let hour, hour_ok = w2_http_parse_digits(value[0..2]);
    let minute, minute_ok = w2_http_parse_digits(value[3..5]);
    let second, second_ok = w2_http_parse_digits(value[6..8]);
    return hour, minute, second, hour_ok && minute_ok && second_ok;
}

fn w2_http_month_number(value: const u8[:]) -> i64 {
    if value == "Jan" { return 1; }
    if value == "Feb" { return 2; }
    if value == "Mar" { return 3; }
    if value == "Apr" { return 4; }
    if value == "May" { return 5; }
    if value == "Jun" { return 6; }
    if value == "Jul" { return 7; }
    if value == "Aug" { return 8; }
    if value == "Sep" { return 9; }
    if value == "Oct" { return 10; }
    if value == "Nov" { return 11; }
    if value == "Dec" { return 12; }
    return 0;
}

fn w2_http_short_weekday(value: const u8[:]) -> bool {
    return value == "Mon" || value == "Tue" || value == "Wed" || value == "Thu" || value == "Fri"
        || value == "Sat" || value == "Sun";
}

fn w2_http_long_weekday(value: const u8[:]) -> bool {
    return value == "Monday" || value == "Tuesday" || value == "Wednesday" || value == "Thursday"
        || value == "Friday" || value == "Saturday" || value == "Sunday";
}

fn w2_http_zone_is_valid(value: const u8[:]) -> bool {
    return value == "GMT";
}

// StartResponse writes an HTTP/1.x status line using Go net/http reason
// phrases, then the common fields and connection policy used by goose-http.
fn StartResponse(out: http::Reply, status: i32) {
    out.stream.status = status;
    out.stream.bodyless = status < 200 || status == 204 || status == 304;
    out.buf.append(if out.minor == 0 { "HTTP/1.0 " } else { "HTTP/1.1 " });
    append_w2_status_code(out.buf, status);
    let text = W2StatusText(status);
    if text.len > 0 {
        out.buf.push(' ');
        out.buf.append(text);
    } else {
        out.buf.append(" status code ");
        format(out.buf, status);
    }
    out.buf.append("\r\n");
    out.buf.append(out.common);
    if !out.keep_alive { out.buf.append("Connection: close\r\n"); }
    else if out.minor == 0 { out.buf.append("Connection: keep-alive\r\n"); }
}

// WriteResponseHeader writes one validated W2 response field using
// net/http.Header.Write value sanitization. Empty Transfer-Encoding is ignored;
// an exact identity value is deferred to FinishResponse's buffered raw-body path.
fn WriteResponseHeader(out: http::Reply, name: const u8[:], value: const u8[:]) {
    if w2_http_header_name_equal(name, "Transfer-Encoding") {
        if out.head || out.stream.bodyless || w2_http_response_body_disallowed(out.buf) {
            out.stream.bodyless = true;
            return;
        }
        if value.len == 0 { return; }
        if value == "identity" {
            // Keep a one-shot marker in the unused buffered-response framing
            // state so FinishResponse can omit this field and still suppress
            // automatic sniffing while writing the raw body.
            out.stream.framing = http::Framing.Raw;
            return;
        }
    }
    var fields: HeaderField[1] = [HeaderField { Name: name, Value: value, HasValue: true }];
    var exclude = A::NewStringList();
    WriteResponseHeaderSubset(out, fields, exclude);
}

// FinishResponse applies net/http.ResponseWriter's default Content-Type sniff
// to a nonempty body when the caller has not already written that header and
// Content-Encoding and Transfer-Encoding are empty. For ordinary replies it
// delegates framing, bodyless-status handling, and HEAD suppression to
// goose-http. An empty body gets Content-Length: 0 unless the response is
// bodyless, HEAD, has an explicit Content-Length, or has Transfer-Encoding.
// With a nonempty Transfer-Encoding, it suppresses the derived Content-Length,
// appends Transfer-Encoding: chunked unless the caller already supplied exactly
// that value, and frames the buffered body as one chunk. An exact identity value
// is omitted and sent as a raw body; an explicit Content-Length is retained, and
// the default Content-Type sniff is suppressed. HEAD and statuses that forbid
// bodies suppress Transfer-Encoding and the body. Pass content_type_set=true for
// an explicitly present Content-Type, including an empty value. Write
// Content-Encoding and Transfer-Encoding before calling this function. Empty
// bodies are not sniffed.
fn FinishResponse(out: http::Reply, body: const u8[:], content_type_set: bool) {
    let transfer_encoding_set = w2_http_response_header_value_nonempty(out.buf, "Transfer-Encoding");
    let identity_transfer_encoding = out.stream.framing == http::Framing.Raw;
    let body_disallowed = out.head || out.stream.bodyless || w2_http_response_body_disallowed(out.buf);
    if !content_type_set && !w2_http_response_header_value_nonempty(out.buf, "Content-Encoding")
        && !transfer_encoding_set && !identity_transfer_encoding && !body_disallowed && body.len > 0 {
        WriteResponseHeader(out, "Content-Type", DetectContentType(body));
    }
    if body.len == 0 && !body_disallowed && !transfer_encoding_set
        && !w2_http_response_header_present(out.buf, "Content-Length") {
        WriteResponseHeader(out, "Content-Length", "0");
    }
    if transfer_encoding_set && !body_disallowed {
        // goose-http derives Content-Length from the buffered body without
        // considering headers written through http::field. Finish as bodyless
        // to suppress that derived length, then write HTTP/1.1 chunk framing.
        if !w2_http_response_header_value_equals(out.buf, "Transfer-Encoding", "chunked") {
            WriteResponseHeader(out, "Transfer-Encoding", "chunked");
        }
        out.stream.bodyless = true;
        http::finish(out, http::NO_TYPE, "");
        out.stream.bodyless = false;
        if body.len > 0 {
            w2_append_chunk_size(out.buf, body.len);
            out.buf.append(body);
            out.buf.append("\r\n");
        }
        out.buf.append("0\r\n\r\n");
        return;
    }
    if identity_transfer_encoding && !body_disallowed {
        if !w2_http_response_header_present(out.buf, "Content-Length") { out.keep_alive = false; }
        out.stream.bodyless = true;
        http::finish(out, http::NO_TYPE, "");
        out.stream.bodyless = false;
        out.stream.framing = http::Framing.Close;
        out.buf.append(body);
        return;
    }
    http::finish(out, http::NO_TYPE, body);
}

// FinishResponseWithoutContentLength mirrors a net/http handler that disables
// the automatic Content-Length header. For HTTP/1.1 it uses chunked framing;
// for HTTP/1.0 it closes the connection after a raw body. It still sniffs a
// Content-Type when appropriate. HEAD and bodyless statuses keep their body
// suppressed and do not gain a Content-Length. Call this when no explicit
// Content-Length was written.
fn FinishResponseWithoutContentLength(out: http::Reply, body: const u8[:], content_type_set: bool) {
    let transfer_encoding_set = w2_http_response_header_value_nonempty(out.buf, "Transfer-Encoding");
    let identity_transfer_encoding = out.stream.framing == http::Framing.Raw;
    let bodyless_status = out.stream.bodyless || w2_http_response_body_disallowed(out.buf);
    if bodyless_status {
        out.stream.bodyless = true;
        http::finish(out, http::NO_TYPE, "");
        out.stream.bodyless = false;
        return;
    }
    if !content_type_set && !w2_http_response_header_value_nonempty(out.buf, "Content-Encoding")
        && !transfer_encoding_set && !identity_transfer_encoding && body.len > 0 {
        WriteResponseHeader(out, "Content-Type", DetectContentType(body));
    }
    if transfer_encoding_set || identity_transfer_encoding {
        FinishResponse(out, body, true);
        return;
    }
    if out.head {
        out.stream.bodyless = true;
        http::finish(out, http::NO_TYPE, "");
        out.stream.bodyless = false;
        return;
    }
    if out.minor > 0 {
        WriteResponseHeader(out, "Transfer-Encoding", "chunked");
        FinishResponse(out, body, true);
        return;
    }
    if out.keep_alive {
        WriteResponseHeader(out, "Connection", "close");
        out.keep_alive = false;
    }
    out.stream.bodyless = true;
    http::finish(out, http::NO_TYPE, "");
    out.stream.bodyless = false;
    out.stream.framing = http::Framing.Close;
    out.buf.append(body);
}

fn w2_http_response_body_disallowed(response: const u8[:]) -> bool {
    let status_end = find(response, "\r\n");
    if status_end < 0 { return false; }
    let status_separator = find(response[..status_end], " ");
    if status_separator < 0 || status_separator + 4 > status_end { return false; }
    let status = S::AsI(response[status_separator + 1..status_separator + 4]);
    return status < 200 || status == 204 || status == 304;
}

fn w2_http_response_header_value_equals(
    response:    const u8[:],
    header_name: const u8[:],
    expected:    const u8[:],
) -> bool {
    let terminator = find(response, "\r\n\r\n");
    let header_end = if terminator < 0 { response.len } else { terminator };
    let status_end = find(response[..header_end], "\r\n");
    if status_end < 0 { return false; }
    var line_start = status_end + 2;
    while line_start < header_end {
        let remaining = response[line_start..header_end];
        let line_end = find(remaining, "\r\n");
        let line = if line_end < 0 { remaining } else { remaining[..line_end] };
        if line.len == 0 { return false; }
        let colon = find(line, ":");
        if colon > 0 && w2_http_header_name_equal(line[..colon], header_name) {
            var value = line[colon + 1..];
            if value.len > 0 && value[0] == ' ' { value = value[1..]; }
            return value == expected;
        }
        if line_end < 0 { break; }
        line_start += line_end + 2;
    }
    return false;
}

fn w2_http_response_header_value_nonempty(response: const u8[:], header_name: const u8[:]) -> bool {
    let terminator = find(response, "\r\n\r\n");
    let header_end = if terminator < 0 { response.len } else { terminator };
    let status_end = find(response[..header_end], "\r\n");
    if status_end < 0 { return false; }
    var line_start = status_end + 2;
    while line_start < header_end {
        let remaining = response[line_start..header_end];
        let line_end = find(remaining, "\r\n");
        let line = if line_end < 0 { remaining } else { remaining[..line_end] };
        if line.len == 0 { return false; }
        let colon = find(line, ":");
        if colon > 0 && w2_http_header_name_equal(line[..colon], header_name) {
            var value = line[colon + 1..];
            if value.len > 0 && value[0] == ' ' { value = value[1..]; }
            return value.len > 0;
        }
        if line_end < 0 { break; }
        line_start += line_end + 2;
    }
    return false;
}

fn w2_http_response_header_present(response: const u8[:], header_name: const u8[:]) -> bool {
    let terminator = find(response, "\r\n\r\n");
    let header_end = if terminator < 0 { response.len } else { terminator };
    let status_end = find(response[..header_end], "\r\n");
    if status_end < 0 { return false; }
    var line_start = status_end + 2;
    while line_start < header_end {
        let remaining = response[line_start..header_end];
        let line_end = find(remaining, "\r\n");
        let line = if line_end < 0 { remaining } else { remaining[..line_end] };
        let colon = find(line, ":");
        if colon > 0 && w2_http_header_name_equal(line[..colon], header_name) { return true; }
        if line_end < 0 { break; }
        line_start += line_end + 2;
    }
    return false;
}

// WriteResponseHeaderSubset matches net/http.Header.WriteSubset. Keys are
// sorted bytewise, exclusions match the original key exactly, repeated values
// stay in input order, and invalid field names are silently skipped.
fn WriteResponseHeaderSubset(
    out:     http::Reply,
    fields:  const HeaderField[:],
    exclude: A::StringList&,
) {
    w2_write_header_subset(out.buf, fields, exclude);
}

// WriteRedirectResponse follows net/http.Redirect for the relative URL
// cleanup, Location escaping, content-type default, and GET-only HTML body.
// request_path is Request.URL.EscapedPath; has_content_type reflects whether
// the caller already set Content-Type before redirecting.
fn WriteRedirectResponse(
    out:              http::Reply,
    method:           const u8[:],
    request_path:     const u8[:],
    target:           const u8[:],
    status:           i32,
    has_content_type: bool,
) -> i32 {
    let redirect_target = w2_http_redirect_target(request_path, target);
    StartResponse(out, status);
    WriteResponseHeader(out, "Location", w2_http_hex_escape_non_ascii(redirect_target));

    var body: u8[>..] = [];
    if !has_content_type && (method == "GET" || method == "HEAD") {
        WriteResponseHeader(out, "Content-Type", "text/html; charset=utf-8");
    }
    if !has_content_type && method == "GET" {
        body = str(
            "<a href=\"",
            w2_http_html_escape(redirect_target),
            "\">",
            W2StatusText(status),
            "</a>.\n\n",
        );
    }
    http::finish(out, http::NO_TYPE, body);
    return status;
}

// WriteErrorResponse follows net/http.Error for an HTTP response assembled by
// W2/http. fields are the caller's existing response-header entries; out.common
// remains reserved for server-wide headers. Content-Length is dropped, the
// content type and nosniff policy are replaced, other headers are preserved,
// and message is terminated with one newline.
fn WriteErrorResponse(
    out:     http::Reply,
    fields:  const HeaderField[:],
    message: const u8[:],
    status:  i32,
) -> i32 {
    StartResponse(out, status);

    var error_fields: HeaderField[>..] = [];
    for field in fields {
        if w2_http_header_name_equal(field.Name, "Content-Length")
            || w2_http_header_name_equal(field.Name, "Content-Type")
            || w2_http_header_name_equal(field.Name, "X-Content-Type-Options") {
            continue;
        }
        error_fields.push(field);
    }
    error_fields.push(HeaderField { Name: "Content-Type", Value: "text/plain; charset=utf-8", HasValue: true });
    error_fields.push(HeaderField { Name: "X-Content-Type-Options", Value: "nosniff", HasValue: true });
    var exclude = A::NewStringList();
    WriteResponseHeaderSubset(out, error_fields, exclude);

    let body = str(message, "\n");
    http::finish(out, http::NO_TYPE, body);
    return status;
}

fn w2_http_header_name_equal(left: const u8[:], right: const u8[:]) -> bool {
    if left.len != right.len { return false; }
    for index in left.len {
        if w2_http_ascii_lower(left[index]) != w2_http_ascii_lower(right[index]) { return false; }
    }
    return true;
}

fn w2_http_redirect_target(request_path: const u8[:], target: const u8[:]) -> u8[>..] {
    if !w2_http_redirect_url_is_valid(target) { return str(target); }
    if w2_url_reference_has_scheme(target) || w2_http_is_scheme_relative(target) {
        return str(target);
    }

    var joined: u8[>..] = [];
    if target.len > 0 && target[0] == '/' {
        joined.append(target);
    } else {
        var old_path: u8[>..] = [];
        if request_path.len == 0 { old_path.push('/'); }
        else { old_path.append(request_path); }
        var last_slash = -1;
        for index in old_path.len { if old_path[index] == '/' { last_slash = index; } }
        if last_slash >= 0 { joined.append(old_path[..last_slash + 1]); }
        joined.append(target);
    }

    let query = find(joined, "?");
    let path = if query < 0 { joined } else { joined[..query] };
    let trailing_slash = path.len > 0 && path[path.len - 1] == '/';
    var clean = w2_http_clean_redirect_path(path);
    if trailing_slash && clean.len > 0 && clean[clean.len - 1] != '/' { clean.push('/'); }
    if query >= 0 { clean.append(joined[query..]); }
    return clean;
}

fn w2_http_clean_redirect_path(path: const u8[:]) -> u8[>..] {
    var starts: i64[>..] = [];
    var ends:   i64[>..] = [];
    let absolute = path.len > 0 && path[0] == '/';
    var start = if absolute { 1 } else { 0 };
    while start <= path.len {
        let slash = find(path[start..], "/");
        let end = if slash < 0 { path.len } else { start + slash };
        let segment = path[start..end];
        let last = end == path.len;
        if segment == ".." {
            if starts.len > 0 && path[starts[starts.len - 1]..ends[ends.len - 1]] != ".." {
                starts.resize(starts.len - 1, 0);
                ends.resize(ends.len - 1, 0);
            } else if !absolute {
                starts.push(start);
                ends.push(end);
            }
        } else if segment.len > 0 && segment != "." {
            starts.push(start);
            ends.push(end);
        }
        if last { break; }
        start = end + 1;
    }

    var result: u8[>..] = [];
    if absolute { result.push('/'); }
    for index in starts.len {
        if result.len > 0 && result[result.len - 1] != '/' { result.push('/'); }
        result.append(path[starts[index]..ends[index]]);
    }
    if result.len == 0 { result.append(if absolute { "/" } else { "." }); }
    return result;
}

fn w2_http_redirect_url_is_valid(value: const u8[:]) -> bool {
    var index = 0;
    while index < value.len {
        let byte = value[index];
        if byte < 0x20 || byte == 0x7f { return false; }
        if byte == '%' {
            if index + 2 >= value.len || !w2_http_is_hex(value[index + 1]) || !w2_http_is_hex(value[index + 2]) {
                return false;
            }
            index += 2;
        }
        index++;
    }
    return true;
}

fn w2_http_is_scheme_relative(value: const u8[:]) -> bool {
    if value.len < 3 || value[..2] != "//" { return false; }
    for byte in value[2..] {
        if byte == '/' || byte == '?' || byte == '#' { return false; }
        return true;
    }
    return false;
}

fn w2_http_is_hex(byte: u8) -> bool {
    return byte >= '0' && byte <= '9' || byte >= 'a' && byte <= 'f' || byte >= 'A' && byte <= 'F';
}

fn w2_http_hex_escape_non_ascii(value: const u8[:]) -> u8[>..] {
    let hex = "0123456789abcdef";
    var result: u8[>..] = [];
    for byte in value {
        if byte < 0x80 { result.push(byte); }
        else {
            result.push('%');
            result.push(hex[(byte >> 4) as! i64]);
            result.push(hex[(byte & 0x0f) as! i64]);
        }
    }
    return result;
}

fn w2_http_html_escape(value: const u8[:]) -> u8[>..] {
    var result: u8[>..] = [];
    for byte in value {
        if byte == '&' { result.append("&amp;"); }
        else if byte == '<' { result.append("&lt;"); }
        else if byte == '>' { result.append("&gt;"); }
        else if byte == '"' { result.append("&#34;"); }
        else if byte == '\'' { result.append("&#39;"); }
        else { result.push(byte); }
    }
    return result;
}

// WriteRequestHead serializes a prepared HTTP/1.1 request head. The caller
// supplies Request.RequestURI, Request.Host, and its IDNA-normalized host;
// invalid Host bytes are written as an empty field and IPv6 zones are removed.
// Body framing and proxy mode remain the responsibility of the client transport.
fn WriteRequestHead(
    out:        u8[>..]&,
    method:     const u8[:],
    target:     const u8[:],
    host:       const u8[:],
    user_agent: const u8[:],
    fields:     const HeaderField[:],
) {
    w2_write_request_head(out, method, target, host, user_agent, fields, 0, false, false, false);
}

// WriteRequest writes a complete buffered HTTP/1.1 request. A nonempty body
// gets a derived Content-Length unless chunked is true. Empty POST, PUT, and
// PATCH requests get Content-Length: 0; other empty requests omit framing.
// Chunked bodies use one data chunk and the final zero chunk. Caller-supplied
// Host, User-Agent, Content-Length, Transfer-Encoding, and Trailer fields are
// ignored, like Request.Write's managed fields. This slice-based helper does
// not stream readers, emit trailers, or report destination write errors.
fn WriteRequest(
    out:        u8[>..]&,
    method:     const u8[:],
    target:     const u8[:],
    host:       const u8[:],
    user_agent: const u8[:],
    fields:     const HeaderField[:],
    body:       const u8[:],
    chunked:    bool,
) {
    WriteRequestWithClose(out, method, target, host, user_agent, fields, body, chunked, false);
}

// WriteRequestWithClose adds Request.Close's Connection: close field in Go's
// request-wire order while preserving the buffered body and framing behavior.
fn WriteRequestWithClose(
    out:              u8[>..]&,
    method:           const u8[:],
    target:           const u8[:],
    host:             const u8[:],
    user_agent:       const u8[:],
    fields:           const HeaderField[:],
    body:             const u8[:],
    chunked:          bool,
    close_connection: bool,
) {
    let request_method = if method.len == 0 { "GET" } else { method };
    let write_length = !chunked && (body.len > 0 || request_method == "POST" || request_method == "PUT" || request_method == "PATCH");
    w2_write_request_head(out, request_method, target, host, user_agent, fields, body.len, write_length, chunked, close_connection);
    if chunked {
        if body.len > 0 {
            w2_append_chunk_size(out, body.len);
            out.append(body);
            out.append("\r\n");
        }
        out.append("0\r\n\r\n");
    } else {
        out.append(body);
    }
}

// WriteProxyRequest writes a request in proxy form from prepared URL parts.
// When scheme is present it uses scheme://host plus target, including for
// CONNECT; a scheme-less CONNECT uses authority form only when the URL path is
// empty. The caller supplies an already-derived request target, host, and
// authority-form decision; URL parsing, opaque URLs, proxy connections, and
// transport errors are outside this helper. It returns false for an invalid
// Host value, matching Request.WriteProxy's error-before-write behavior.
fn WriteProxyRequest(
    out:            u8[>..]&,
    method:         const u8[:],
    scheme:         const u8[:],
    target:         const u8[:],
    host:           const u8[:],
    user_agent:     const u8[:],
    fields:         const HeaderField[:],
    body:           const u8[:],
    chunked:        bool,
    authority_form: bool,
) -> bool {
    return WriteProxyRequestWithClose(
        out, method, scheme, target, host, user_agent, fields, body, chunked, authority_form, false,
    );
}

// WriteProxyRequestWithClose is WriteProxyRequest with Request.Close's
// Connection: close field placed before the transfer-framing fields.
fn WriteProxyRequestWithClose(
    out:              u8[>..]&,
    method:           const u8[:],
    scheme:           const u8[:],
    target:           const u8[:],
    host:             const u8[:],
    user_agent:       const u8[:],
    fields:           const HeaderField[:],
    body:             const u8[:],
    chunked:          bool,
    authority_form:   bool,
    close_connection: bool,
) -> bool {
    if !ValidRequestHost(host) { return false; }
    let request_host = w2_clean_request_host(host);
    let proxy_target: u8[>..] = if scheme.len > 0 { str(scheme, "://", request_host, target) }
        else if method == "CONNECT" && authority_form { str(request_host) }
        else { str(target) };
    WriteRequestWithClose(out, method, proxy_target, request_host, user_agent, fields, body, chunked, close_connection);
    return true;
}

fn w2_write_request_head(
    out:                  u8[>..]&,
    method:               const u8[:],
    target:               const u8[:],
    host:                 const u8[:],
    user_agent:           const u8[:],
    fields:               const HeaderField[:],
    content_length:       i64,
    write_content_length: bool,
    chunked:              bool,
    close_connection:     bool,
) {
    let request_host = w2_clean_request_host(host);
    out.append(if method.len == 0 { "GET" } else { method });
    out.push(' ');
    out.append(target);
    out.append(" HTTP/1.1\r\nHost: ");
    out.append(request_host);
    out.append("\r\nUser-Agent: ");
    w2_append_sanitized_header_value(out, if user_agent.len == 0 { "Go-http-client/1.1" } else { user_agent });
    out.append("\r\n");

    if close_connection { out.append("Connection: close\r\n"); }

    if chunked {
        out.append("Transfer-Encoding: chunked\r\n");
    } else if write_content_length {
        format(out, "Content-Length: ", content_length, "\r\n");
    }

    var exclude = A::NewStringList();
    A::StringListPush(exclude, "Host");
    A::StringListPush(exclude, "User-Agent");
    A::StringListPush(exclude, "Content-Length");
    A::StringListPush(exclude, "Transfer-Encoding");
    A::StringListPush(exclude, "Trailer");
    w2_write_header_subset(out, fields, exclude);
    out.append("\r\n");
}

// ValidRequestHost matches net/http's Host-field byte check, including
// non-ASCII obs-text bytes. Invalid direct-request hosts become an empty Host
// field; proxy callers return false.
fn ValidRequestHost(host: const u8[:]) -> bool {
    for byte in host {
        if byte >= 128 { continue; }
        if (byte >= '0' && byte <= '9') || (byte >= 'a' && byte <= 'z') || (byte >= 'A' && byte <= 'Z') {
            continue;
        }
        if byte == '!' || byte == '$' || byte == '%' || byte == '&' || byte == '(' || byte == ')' ||
            byte == '*' || byte == '+' || byte == ',' || byte == '-' || byte == '.' || byte == ':' ||
            byte == ';' || byte == '=' || byte == '[' || byte == 39 || byte == ']' || byte == '_' || byte == '~' {
            continue;
        }
        return false;
    }
    return true;
}

// Go removes RFC 6874 zone identifiers from bracketed IPv6 hosts before
// writing Host and proxy absolute-form targets. IDNA conversion stays with
// the caller that prepares host values.
fn w2_clean_request_host(host: const u8[:]) -> u8[>..] {
    if !ValidRequestHost(host) { return []; }
    if host.len == 0 || host[0] != '[' { return str(host); }
    var closing_bracket = -1;
    for index in host.len {
        if host[index] == ']' { closing_bracket = index; }
    }
    if closing_bracket < 0 { return str(host); }
    var zone = -1;
    for index in closing_bracket {
        if host[index] == '%' { zone = index; }
    }
    if zone < 0 { return str(host); }
    return str(host[..zone], host[closing_bracket..]);
}

fn w2_append_chunk_size(out: u8[>..]&, size: i64) {
    let hex = "0123456789abcdef";
    var reversed: u8[16] = [0; 16];
    var value = size;
    var count = 0;
    if value == 0 {
        out.push('0');
    } else {
        while value > 0 {
            reversed[count] = hex[value % 16];
            count++;
            value /= 16;
        }
        while count > 0 {
            count--;
            out.push(reversed[count]);
        }
    }
    out.append("\r\n");
}

fn w2_write_header_subset(
    out:     u8[>..]&,
    fields:  const HeaderField[:],
    exclude: A::StringList&,
) {
    var ordered: HeaderField[>..] = [];
    for field in fields { ordered.push(field); }

    var index = 1;
    while index < ordered.len {
        let current = ordered[index];
        var previous = index;
        while previous > 0 {
            if !w2_header_name_greater(ordered[previous - 1].Name, current.Name) { break; }
            ordered[previous] = ordered[previous - 1];
            previous--;
        }
        ordered[previous] = current;
        index++;
    }

    for field in ordered {
        if !field.HasValue || A::StringListContains(exclude, field.Name) || !w2_http_token_is_valid(field.Name) {
            continue;
        }
        out.append(field.Name);
        out.append(": ");
        w2_append_sanitized_header_value(out, field.Value);
        out.append("\r\n");
    }
}

fn w2_append_sanitized_header_value(out: u8[>..]&, value: const u8[:]) {
    var sanitized: u8[>..] = [];
    for byte in value {
        if byte == '\r' || byte == '\n' { sanitized.push(' '); }
        else { sanitized.push(byte); }
    }
    var start = 0;
    var end = sanitized.len;
    while start < end && w2_header_ascii_space(sanitized[start]) { start++; }
    while end > start && w2_header_ascii_space(sanitized[end - 1]) { end--; }
    out.append(sanitized[start..end]);
}

fn w2_header_name_greater(left: const u8[:], right: const u8[:]) -> bool {
    let common_length = min(left.len, right.len);
    for index in common_length {
        if left[index] != right[index] { return left[index] > right[index]; }
    }
    return left.len > right.len;
}

fn w2_header_ascii_space(byte: u8) -> bool {
    return byte == ' ' || byte == '\t';
}

fn append_w2_status_code(out: u8[>..]&, status: i32) {
    if status >= 0 && status < 10 { out.append("00"); }
    else if status >= 0 && status < 100 { out.push('0'); }
    format(out, status);
}

fn W2StatusText(status: i32) -> const u8[:] {
    match status {
        100 => "Continue",
        101 => "Switching Protocols",
        102 => "Processing",
        103 => "Early Hints",
        200 => "OK",
        201 => "Created",
        202 => "Accepted",
        203 => "Non-Authoritative Information",
        204 => "No Content",
        205 => "Reset Content",
        206 => "Partial Content",
        207 => "Multi-Status",
        208 => "Already Reported",
        226 => "IM Used",
        300 => "Multiple Choices",
        301 => "Moved Permanently",
        302 => "Found",
        303 => "See Other",
        304 => "Not Modified",
        305 => "Use Proxy",
        307 => "Temporary Redirect",
        308 => "Permanent Redirect",
        400 => "Bad Request",
        401 => "Unauthorized",
        402 => "Payment Required",
        403 => "Forbidden",
        404 => "Not Found",
        405 => "Method Not Allowed",
        406 => "Not Acceptable",
        407 => "Proxy Authentication Required",
        408 => "Request Timeout",
        409 => "Conflict",
        410 => "Gone",
        411 => "Length Required",
        412 => "Precondition Failed",
        413 => "Request Entity Too Large",
        414 => "Request URI Too Long",
        415 => "Unsupported Media Type",
        416 => "Requested Range Not Satisfiable",
        417 => "Expectation Failed",
        418 => "I'm a teapot",
        421 => "Misdirected Request",
        422 => "Unprocessable Entity",
        423 => "Locked",
        424 => "Failed Dependency",
        425 => "Too Early",
        426 => "Upgrade Required",
        428 => "Precondition Required",
        429 => "Too Many Requests",
        431 => "Request Header Fields Too Large",
        451 => "Unavailable For Legal Reasons",
        500 => "Internal Server Error",
        501 => "Not Implemented",
        502 => "Bad Gateway",
        503 => "Service Unavailable",
        504 => "Gateway Timeout",
        505 => "HTTP Version Not Supported",
        506 => "Variant Also Negotiates",
        507 => "Insufficient Storage",
        508 => "Loop Detected",
        510 => "Not Extended",
        511 => "Network Authentication Required",
        _ => "",
    }
}

// SetResponseCookie follows net/http.Cookie.String for the cookie fields used
// by W2. goose-http only accepts strict cookie-octets, while net/http preserves
// spaces and commas by quoting the value.
fn SetResponseCookie(
    out:         http::Reply,
    name:        const u8[:],
    value:       const u8[:],
    max_age:     i64,
    path:        const u8[:],
    secure:      bool,
    http_only:   bool,
    same_site:   const u8[:],
    domain:      const u8[:],
    expires:     const u8[:],
    partitioned: bool,
) -> bool {
    if !w2_http_token_is_valid(name) { return false; }

    var header_value: u8[>..] = [];
    header_value.append(name);
    header_value.push('=');
    let quoted = find(value, " ") >= 0 || find(value, ",") >= 0;
    if quoted { header_value.push('"'); }
    for byte in value {
        if w2_cookie_value_byte(byte) { header_value.push(byte); }
    }
    if quoted { header_value.push('"'); }

    if path.len > 0 {
        header_value.append("; Path=");
        for byte in path {
            if byte >= ' ' && byte < 0x7f && byte != ';' { header_value.push(byte); }
        }
    }
    if domain.len > 0 && w2_cookie_domain_is_valid(domain) {
        header_value.append("; Domain=");
        if domain[0] == '.' { header_value.append(domain[1..]); }
        else { header_value.append(domain); }
    }
    if w2_cookie_expires_is_valid(expires) {
        header_value.append("; Expires=");
        header_value.append(expires);
    }
    // W2 uses -1 for an unspecified lifetime and zero for immediate expiry.
    if max_age != -1 {
        header_value.append("; Max-Age=");
        format(header_value, max(max_age, 0));
    }
    if http_only { header_value.append("; HttpOnly"); }
    if secure { header_value.append("; Secure"); }
    if same_site == "Strict" || same_site == "Lax" || same_site == "None" {
        header_value.append("; SameSite=");
        header_value.append(same_site);
    }
    if partitioned { header_value.append("; Partitioned"); }

    // The name and serialized attributes are fixed/token-checked and value/path
    // bytes are sanitized above, so this contains no response-splitting bytes.
    out.buf.append("Set-Cookie: ");
    out.buf.append(header_value);
    out.buf.append("\r\n");
    return true;
}

fn w2_cookie_domain_is_valid(domain: const u8[:]) -> bool {
    if domain.len == 0 || domain.len > 255 { return false; }
    let first = if domain[0] == '.' { 1 } else { 0 };
    if first == domain.len { return false; }

    var last = '.';
    var part_length = 0;
    var has_letter = false;
    for index in first..domain.len {
        let byte = domain[index];
        let alpha = byte >= 'a' && byte <= 'z' || byte >= 'A' && byte <= 'Z';
        if alpha {
            has_letter = true;
            part_length++;
        } else if byte >= '0' && byte <= '9' {
            part_length++;
        } else if byte == '-' {
            if last == '.' { return false; }
            part_length++;
        } else if byte == '.' {
            if last == '.' || last == '-' || part_length == 0 || part_length > 63 { return false; }
            part_length = 0;
        } else {
            return false;
        }
        last = byte;
    }
    if last == '-' || part_length > 63 { return false; }
    if has_letter { return true; }
    return w2_cookie_domain_is_ipv4(domain);
}

fn w2_cookie_domain_is_ipv4(domain: const u8[:]) -> bool {
    var part = 0;
    var digits = 0;
    var value = 0;
    for byte in domain {
        if byte >= '0' && byte <= '9' {
            digits++;
            if digits > 3 { return false; }
            value = value * 10 + byte - 48;
            if value > 255 { return false; }
        } else if byte == '.' {
            if digits == 0 || part >= 3 { return false; }
            part++;
            digits = 0;
            value = 0;
        } else {
            return false;
        }
    }
    return part == 3 && digits > 0;
}

fn w2_cookie_expires_is_valid(expires: const u8[:]) -> bool {
    if expires.len != 29 || expires[3] != ',' || expires[4] != ' ' || expires[7] != ' ' ||
        expires[11] != ' ' || expires[16] != ' ' || expires[19] != ':' || expires[22] != ':' ||
        expires[25] != ' ' || expires[26..29] != "GMT" || !w2_cookie_weekday_is_valid(expires[0..3]) ||
        !w2_cookie_month_is_valid(expires[8..11]) {
        return false;
    }
    let day = w2_cookie_date_number(expires[5..7]);
    let year = w2_cookie_date_number(expires[12..16]);
    let hour = w2_cookie_date_number(expires[17..19]);
    let minute = w2_cookie_date_number(expires[20..22]);
    let second = w2_cookie_date_number(expires[23..25]);
    return day >= 1 && day <= 31 && year >= 1601 && hour >= 0 && hour <= 23 &&
        minute >= 0 && minute <= 59 && second >= 0 && second <= 59;
}

fn w2_cookie_date_number(value: const u8[:]) -> i64 {
    var result = 0;
    if value.len == 0 { return -1; }
    for byte in value {
        if byte < '0' || byte > '9' { return -1; }
        result = result * 10 + byte - 48;
    }
    return result;
}

fn w2_cookie_weekday_is_valid(value: const u8[:]) -> bool {
    return value == "Mon" || value == "Tue" || value == "Wed" || value == "Thu" ||
        value == "Fri" || value == "Sat" || value == "Sun";
}

fn w2_cookie_month_is_valid(value: const u8[:]) -> bool {
    return value == "Jan" || value == "Feb" || value == "Mar" || value == "Apr" ||
        value == "May" || value == "Jun" || value == "Jul" || value == "Aug" ||
        value == "Sep" || value == "Oct" || value == "Nov" || value == "Dec";
}

fn w2_http_token_is_valid(name: const u8[:]) -> bool {
    if name.len == 0 { return false; }
    for byte in name {
        let alphanumeric = byte >= '0' && byte <= '9' || byte >= 'A' && byte <= 'Z' || byte >= 'a' && byte <= 'z';
        let punctuation = byte == '!' || byte == '#' || byte == '$' || byte == '%' || byte == '&' || byte == 39 ||
            byte == '*' || byte == '+' || byte == '-' || byte == '.' || byte == '^' || byte == '_' || byte == '`' ||
            byte == '|' || byte == '~';
        if !alphanumeric && !punctuation { return false; }
    }
    return true;
}

fn w2_cookie_value_byte(byte: u8) -> bool {
    return byte >= ' ' && byte < 0x7f && byte != '"' && byte != ';' && byte != '\\';
}

// ParseCookie mirrors net/http.ParseCookie. It returns name, value, and quoted
// triples in an A::StringList. Error codes are 1 blank, 2 missing '=', 3
// invalid name, 4 invalid value, and 5 more than 3000 cookie pairs.
fn ParseCookie(line: const u8[:]) -> A::StringList, i64 {
    var cookies = A::NewStringList();
    var pair_count = 1;
    for byte in line { if byte == ';' { pair_count++; } }
    if !CookieNumWithinMax(pair_count) { return cookies, 5; }

    let parts = S::Split(w2_cookie_trim_ows(line), ";");
    if parts.len == 1 && parts[0].len == 0 { return cookies, 1; }
    for part_value in parts {
        let part = w2_cookie_trim_ows(part_value);
        let equals = find(part, "=");
        if equals < 0 { return A::NewStringList(), 2; }
        let name = part[..equals];
        if !w2_http_token_is_valid(name) { return A::NewStringList(), 3; }
        let value, quoted, value_ok = w2_parse_cookie_value(part[equals + 1..], true);
        if !value_ok { return A::NewStringList(), 4; }
        A::StringListPush(cookies, name);
        A::StringListPush(cookies, value);
        A::StringListPush(cookies, if quoted { "true" } else { "false" });
    }
    return cookies, 0;
}

// ParsedSetCookie mirrors the fields net/http exposes after parsing one
// Set-Cookie response field. ExpiresUTC is empty for an absent or invalid date.
struct ParsedSetCookie {
    NameAt:        i64,
    ValueAt:       i64,
    Quoted:        bool,
    PathAt:        i64,
    DomainAt:      i64,
    MaxAge:        i64,
    Secure:        bool,
    HttpOnly:      bool,
    SameSite:      i64,
    Partitioned:   bool,
    RawExpiresAt:  i64,
    ExpiresUTCAt:  i64,
    RawAt:         i64,
    UnparsedAt:    i64,
    UnparsedCount: i64,
    Strings:       A::StringList,
}

// ParseSetCookie follows net/http.ParseSetCookie for the common RFC 6265
// cookie fields. Error codes are 1 blank, 2 missing '=', 3 invalid name, and
// 4 invalid value; zero means success.
fn ParseSetCookie(line: const u8[:]) -> ParsedSetCookie, i64 {
    var cookie = ParsedSetCookie {
        NameAt:       -1, ValueAt: -1, PathAt: -1, DomainAt: -1, RawExpiresAt: -1,
        ExpiresUTCAt: -1, RawAt: -1, UnparsedAt: -1, Strings: A::NewStringList(), ..
    };
    cookie.RawAt = w2_parsed_cookie_store(cookie, line);
    var unparsed = A::NewStringList();
    let trimmed = w2_cookie_trim_ows(line);
    let parts = S::Split(trimmed, ";");
    if parts.len == 1 && parts[0].len == 0 { return cookie, 1; }

    let first = w2_cookie_trim_ows(parts[0]);
    let equals = find(first, "=");
    if equals < 0 { return cookie, 2; }
    let name = w2_cookie_trim_ows(first[..equals]);
    if !w2_http_token_is_valid(name) { return cookie, 3; }
    let value, quoted, value_ok = w2_parse_cookie_value(first[equals + 1..], true);
    if !value_ok { return cookie, 4; }
    cookie.NameAt = w2_parsed_cookie_store(cookie, name);
    cookie.ValueAt = w2_parsed_cookie_store(cookie, value);
    cookie.Quoted = quoted;

    for part_index in 1..parts.len {
        let part = w2_cookie_trim_ows(parts[part_index]);
        if part.len == 0 { continue; }
        let attr_equals = find(part, "=");
        let attr:      const u8[:] = if attr_equals < 0 { part } else { part[..attr_equals] };
        let raw_value: const u8[:] = if attr_equals < 0 { "" } else { part[attr_equals + 1..] };
        let lower_attr, attr_is_ascii = w2_cookie_ascii_lower(attr);
        if !attr_is_ascii { continue; }
        let attr_value, _, attr_value_ok = w2_parse_cookie_value(raw_value, false);
        if !attr_value_ok {
            A::StringListPush(unparsed, part);
            cookie.UnparsedCount++;
            continue;
        }

        if lower_attr == "samesite" {
            let lower_value, value_is_ascii = w2_cookie_ascii_lower(attr_value);
            if !value_is_ascii { cookie.SameSite = 1; continue; }
            if lower_value == "lax" { cookie.SameSite = 2; }
            else if lower_value == "strict" { cookie.SameSite = 3; }
            else if lower_value == "none" { cookie.SameSite = 4; }
            else { cookie.SameSite = 1; }
            continue;
        }
        if lower_attr == "secure" { cookie.Secure = true; continue; }
        if lower_attr == "httponly" { cookie.HttpOnly = true; continue; }
        if lower_attr == "domain" { cookie.DomainAt = w2_parsed_cookie_store(cookie, attr_value); continue; }
        if lower_attr == "path" { cookie.PathAt = w2_parsed_cookie_store(cookie, attr_value); continue; }
        if lower_attr == "partitioned" { cookie.Partitioned = true; continue; }
        if lower_attr == "max-age" {
            let seconds, seconds_ok = S::AsI(attr_value);
            if !seconds_ok || attr_value.len == 0 || (seconds != 0 && attr_value[0] == '0') {
                A::StringListPush(unparsed, part);
                cookie.UnparsedCount++;
                continue;
            }
            cookie.MaxAge = if seconds <= 0 { -1 } else { seconds };
            continue;
        }
        if lower_attr == "expires" {
            cookie.RawExpiresAt = w2_parsed_cookie_store(cookie, attr_value);
            let expires = w2_cookie_parse_expires(attr_value);
            if expires.len == 0 {
                A::StringListPush(unparsed, part);
                cookie.UnparsedCount++;
            } else {
                cookie.ExpiresUTCAt = w2_parsed_cookie_store(cookie, expires);
            }
            continue;
        }
        A::StringListPush(unparsed, part);
        cookie.UnparsedCount++;
    }
    if cookie.UnparsedCount > 0 {
        var packed: u8[>..] = [];
        for unparsed_index in cookie.UnparsedCount {
            let attr = A::StringListAt(unparsed, unparsed_index);
            format_uleb(packed, attr.len);
            packed.append(attr);
        }
        cookie.UnparsedAt = w2_parsed_cookie_store(cookie, packed);
    }
    return cookie, 0;
}

fn w2_parsed_cookie_store(cookie: ParsedSetCookie&, value: const u8[:]) -> i64 {
    let index = A::StringListLen(cookie.Strings);
    A::StringListPush(cookie.Strings, value);
    return index;
}

fn w2_parsed_cookie_text(cookie: ParsedSetCookie&, index: i64) -> u8[>..] {
    if index < 0 { return []; }
    return str(A::StringListAt(cookie.Strings, index));
}

fn ParsedSetCookieName(cookie: ParsedSetCookie&) -> u8[>..] { return w2_parsed_cookie_text(cookie, cookie.NameAt); }
fn ParsedSetCookieValue(cookie: ParsedSetCookie&) -> u8[>..] { return w2_parsed_cookie_text(cookie, cookie.ValueAt); }
fn ParsedSetCookiePath(cookie: ParsedSetCookie&) -> u8[>..] { return w2_parsed_cookie_text(cookie, cookie.PathAt); }
fn ParsedSetCookieDomain(cookie: ParsedSetCookie&) -> u8[>..] { return w2_parsed_cookie_text(cookie, cookie.DomainAt); }
fn ParsedSetCookieRawExpires(cookie: ParsedSetCookie&) -> u8[>..] { return w2_parsed_cookie_text(cookie, cookie.RawExpiresAt); }
fn ParsedSetCookieExpiresUTC(cookie: ParsedSetCookie&) -> u8[>..] { return w2_parsed_cookie_text(cookie, cookie.ExpiresUTCAt); }
fn ParsedSetCookieRaw(cookie: ParsedSetCookie&) -> u8[>..] { return w2_parsed_cookie_text(cookie, cookie.RawAt); }

fn ParsedSetCookieUnparsedLen(cookie: ParsedSetCookie&) -> i64 { return cookie.UnparsedCount; }

fn ParsedSetCookieUnparsedAt(cookie: ParsedSetCookie&, index: i64) -> u8[:] {
    assert(index >= 0 && index < cookie.UnparsedCount && cookie.UnparsedAt >= 0);
    let packed = A::StringListAt(cookie.Strings, cookie.UnparsedAt);
    var offset = 0;
    for current in index {
        let length, header = parse_uleb(packed[offset..]);
        offset += header + length;
    }
    let length, header = parse_uleb(packed[offset..]);
    return packed[offset + header..offset + header + length];
}

// ResponseCookieLines mirrors the filtering and order of net/http.Response.Cookies
// while returning original field lines; call ParseSetCookie for parsed fields.
// More than the configured cookie limit yields an empty result.
fn ResponseCookieLines(headers: const u8[:][>..]) -> A::StringList {
    var cookies = A::NewStringList();
    if !CookieNumWithinMax(headers.len) { return cookies; }
    for header in headers {
        let _, error_code = ParseSetCookie(header);
        if error_code == 0 { A::StringListPush(cookies, header); }
    }
    return cookies;
}

fn w2_cookie_trim_ows(value: const u8[:]) -> const u8[:] {
    var start = 0;
    var end = value.len;
    while start < end && (value[start] == ' ' || value[start] == '\t') { start++; }
    while end > start && (value[end - 1] == ' ' || value[end - 1] == '\t') { end--; }
    return value[start..end];
}

fn w2_parse_cookie_value(raw: const u8[:], allow_quotes: bool) -> u8[>..], bool, bool {
    var value = raw;
    var quoted = false;
    if allow_quotes && value.len > 1 && value[0] == '"' && value[value.len - 1] == '"' {
        value = value[1..value.len - 1];
        quoted = true;
    }
    for byte in value { if !w2_cookie_value_byte(byte) { return [], quoted, false; } }
    return str(value), quoted, true;
}

fn w2_cookie_ascii_lower(value: const u8[:]) -> u8[>..], bool {
    var result: u8[>..] = [];
    for byte in value {
        if byte >= 0x80 { return [], false; }
        if byte >= 'A' && byte <= 'Z' { result.push(byte + ('a' - 'A')); }
        else { result.push(byte); }
    }
    return result, true;
}

fn w2_cookie_parse_expires(value: const u8[:]) -> u8[>..] {
    if value.len != 29 || value[3] != ',' || value[4] != ' ' ||
        (value[7] != ' ' && value[7] != '-') || value[11] != value[7] || value[16] != ' ' ||
        value[19] != ':' || value[22] != ':' || value[25] != ' ' ||
        !w2_cookie_weekday_is_valid(value[0..3]) {
        return [];
    }
    for byte in value[26..29] {
        if !(byte >= 'A' && byte <= 'Z' || byte >= 'a' && byte <= 'z') { return []; }
    }
    let month = w2_cookie_month_number(value[8..11]);
    let day = w2_cookie_date_number(value[5..7]);
    let year = w2_cookie_date_number(value[12..16]);
    let hour = w2_cookie_date_number(value[17..19]);
    let minute = w2_cookie_date_number(value[20..22]);
    let second = w2_cookie_date_number(value[23..25]);
    if month == 0 || year < 0 || day < 1 || day > w2_cookie_days_in_month(month, year) ||
        hour < 0 || hour > 23 || minute < 0 || minute > 59 || second < 0 || second > 59 {
        return [];
    }
    var result: u8[>..] = [];
    format_int(result, year, 10, 4, '0');
    result.push('-');
    format_int(result, month, 10, 2, '0');
    result.push('-');
    format_int(result, day, 10, 2, '0');
    result.push(' ');
    format_int(result, hour, 10, 2, '0');
    result.push(':');
    format_int(result, minute, 10, 2, '0');
    result.push(':');
    format_int(result, second, 10, 2, '0');
    return result;
}

fn w2_cookie_month_number(value: const u8[:]) -> i64 {
    if value == "Jan" { return 1; }
    if value == "Feb" { return 2; }
    if value == "Mar" { return 3; }
    if value == "Apr" { return 4; }
    if value == "May" { return 5; }
    if value == "Jun" { return 6; }
    if value == "Jul" { return 7; }
    if value == "Aug" { return 8; }
    if value == "Sep" { return 9; }
    if value == "Oct" { return 10; }
    if value == "Nov" { return 11; }
    if value == "Dec" { return 12; }
    return 0;
}

fn w2_cookie_days_in_month(month: i64, year: i64) -> i64 {
    if month == 2 {
        if year % 400 == 0 || year % 4 == 0 && year % 100 != 0 { return 29; }
        return 28;
    }
    if month == 4 || month == 6 || month == 9 || month == 11 { return 30; }
    return 31;
}

// CookieValid mirrors the field checks from net/http.Cookie.Valid.
fn CookieValid(
    is_nil:       bool,
    name:         const u8[:],
    value:        const u8[:],
    path:         const u8[:],
    domain:       const u8[:],
    has_expires:  bool,
    expires_year: i64,
    secure:       bool,
    partitioned:  bool,
) -> bool {
    if is_nil || !w2_http_token_is_valid(name) { return false; }
    if has_expires && expires_year < 1601 { return false; }
    for byte in value { if !w2_cookie_value_byte(byte) { return false; } }
    for byte in path { if byte < ' ' || byte >= 0x7f || byte == ';' { return false; } }
    if domain.len > 0 && !w2_cookie_domain_is_valid(domain) { return false; }
    if partitioned && !secure { return false; }
    return true;
}

// RequestBasicAuth returns decoded Basic credentials, or empty strings and
// false when the request does not contain a valid Basic authorization field.
fn RequestBasicAuth(req: const http::Request&) -> u8[>..], u8[>..], bool {
    var decoded: u8[>..] = [];
    let username, password, ok = http::basic_auth(req, decoded);
    if !ok { return [], [], false; }
    return str(username), str(password), true;
}

// BasicAuthHeaderValue matches Request.SetBasicAuth's Authorization value.
// It returns the value so callers can put it in their request header map.
fn BasicAuthHeaderValue(username: const u8[:], password: const u8[:]) -> u8[>..] {
    var credentials: u8[>..] = [];
    credentials.append(username);
    credentials.push(':');
    credentials.append(password);
    var value: u8[>..] = [];
    value.append("Basic ");
    w2_base64_std_encode(credentials, value);
    return value;
}

// AddCookieHeaderValue matches Request.AddCookie for one cookie, given the
// current Cookie header value (the first value returned by Header.Get).
fn AddCookieHeaderValue(
    existing: const u8[:], name: const u8[:], value: const u8[:], quoted: bool,
) -> u8[>..] {
    var cookie: u8[>..] = [];
    for byte in name {
        if byte == '\r' || byte == '\n' { cookie.push('-'); }
        else { cookie.push(byte); }
    }
    cookie.push('=');

    var sanitized: u8[>..] = [];
    for byte in value { if w2_cookie_value_byte(byte) { sanitized.push(byte); } }
    let quote_value = quoted || find(sanitized, " ") >= 0 || find(sanitized, ",") >= 0;
    if quote_value { cookie.push('"'); }
    cookie.append(sanitized);
    if quote_value { cookie.push('"'); }

    var result: u8[>..] = [];
    if existing.len > 0 {
        result.append(existing);
        result.append("; ");
    }
    result.append(cookie);
    return result;
}

fn w2_base64_std_encode(input: const u8[:], out: u8[>..]&) {
    let alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    var index = 0;
    while index + 3 <= input.len {
        let first = input[index] as! i64;
        let second = input[index + 1] as! i64;
        let third = input[index + 2] as! i64;
        out.push(alphabet[first >> 2]);
        out.push(alphabet[((first & 3) << 4) | (second >> 4)]);
        out.push(alphabet[((second & 15) << 2) | (third >> 6)]);
        out.push(alphabet[third & 63]);
        index += 3;
    }
    let remaining = input.len - index;
    if remaining == 1 {
        let first = input[index] as! i64;
        out.push(alphabet[first >> 2]);
        out.push(alphabet[(first & 3) << 4]);
        out.append("==");
    } else if remaining == 2 {
        let first = input[index] as! i64;
        let second = input[index + 1] as! i64;
        out.push(alphabet[first >> 2]);
        out.push(alphabet[((first & 3) << 4) | (second >> 4)]);
        out.push(alphabet[(second & 15) << 2]);
        out.push('=');
    }
}

// Args is a Goose-owned mutable query-argument collection. Keys and values
// retain insertion order; HasValue distinguishes `key` from `key=`.
struct ArgsEntry {
    key_start:    i64,
    key_length:   i64,
    value_start:  i64,
    value_length: i64,
    has_value:    bool,
}

// ArgsWriterResult carries the byte count and error flag returned by one
// synchronous writer callback.
struct ArgsWriterResult {
    written:   i64  = 0,
    has_error: bool = false,
}

root struct Args {
    entries: ArgsEntry[>..] = [],
    data:    u8[>..]        = [],
}

fn ArgsInit(args: Args&) {
    args.entries = [];
    args.data = [];
}

fn ArgsReset(args: Args&) {
    args.entries = [];
    args.data = [];
}

fn ArgsLen(args: Args&) -> i64 {
    return args.entries.len;
}

fn ArgsKeyAt(args: Args&, index: i64) -> u8[:] {
    assert(index >= 0 && index < ArgsLen(args));
    let entry = args.entries[index];
    return args.data[entry.key_start..entry.key_start + entry.key_length];
}

fn ArgsValueAt(args: Args&, index: i64) -> u8[:] {
    assert(index >= 0 && index < ArgsLen(args));
    let entry = args.entries[index];
    return args.data[entry.value_start..entry.value_start + entry.value_length];
}

fn ArgsHasValueAt(args: Args&, index: i64) -> bool {
    assert(index >= 0 && index < ArgsLen(args));
    return args.entries[index].has_value;
}

// ArgsAll yields each borrowed key/value pair in insertion order. It returns
// false when the callback stops early. Do not retain the byte views or mutate
// args while iterating, matching fasthttp Args.All's lifetime rules.
fn ArgsAll<F: fn(const u8[:], const u8[:]) -> bool>(args: Args&) -> bool {
    for index in ArgsLen(args) {
        if !F(ArgsKeyAt(args, index), ArgsValueAt(args, index)) { return false; }
    }
    return true;
}

// ArgsVisitAll calls callback for every borrowed key/value pair in insertion
// order. Do not retain the byte views or mutate args while iterating.
fn ArgsVisitAll<F: fn(const u8[:], const u8[:])>(args: Args&) {
    for index in ArgsLen(args) {
        F(ArgsKeyAt(args, index), ArgsValueAt(args, index));
    }
}

// ArgsSort orders arguments by key and then value using compare. A compare
// result of -1 means less and 0 means equal, matching fasthttp.Args.Sort.
// Equal entries retain their original order.
fn ArgsSort<F: fn(const u8[:], const u8[:]) -> i64>(args: Args&) {
    if ArgsLen(args) < 2 { return; }
    var order: i64[>..] = [];
    for index in ArgsLen(args) { order.push(index); }
    sort(order) { left, right =>
        let key_order = F(ArgsKeyAt(args, left), ArgsKeyAt(args, right));
        if key_order == -1 { true }
        else if key_order != 0 { false }
        else {
            let value_order = F(ArgsValueAt(args, left), ArgsValueAt(args, right));
            if value_order == -1 { true }
            else if value_order == 0 { left < right }
            else { false }
        }
    };
    w2_http_args_reorder_entries(args, order);
}

// ArgsSortKeys orders arguments by key only using compare. Equal keys retain
// their original order, matching fasthttp.Args.SortKeys.
fn ArgsSortKeys<F: fn(const u8[:], const u8[:]) -> i64>(args: Args&) {
    if ArgsLen(args) < 2 { return; }
    var order: i64[>..] = [];
    for index in ArgsLen(args) { order.push(index); }
    sort(order) { left, right =>
        let key_order = F(ArgsKeyAt(args, left), ArgsKeyAt(args, right));
        if key_order == -1 { true }
        else if key_order == 0 { left < right }
        else { false }
    };
    w2_http_args_reorder_entries(args, order);
}

fn w2_http_args_reorder_entries(args: Args&, order: i64[:]) {
    var sorted: ArgsEntry[>..] = [];
    for index in order.len { sorted.push(args.entries[order[index]]); }
    args.entries = copy(sorted);
}

fn ArgsParse(args: Args&, source: const u8[:]) {
    ArgsReset(args);
    var start = 0;
    while start < source.len {
        let remaining = source[start..];
        let separator = find(remaining, "&");
        let end = if separator < 0 { source.len } else { start + separator };
        let pair = source[start..end];
        if pair.len > 0 {
            let equals = find(pair, "=");
            let has_value = equals >= 0;
            let raw_key = if has_value { pair[..equals] } else { pair };
            let raw_value = if has_value { pair[equals + 1..] } else { pair[..0] };
            let key = w2_http_form_arg_decode(raw_key);
            let value = w2_http_form_arg_decode(raw_value);
            if key.len > 0 || value.len > 0 {
                w2_http_args_push(args, key, value, has_value);
            }
        }
        if separator < 0 { break; }
        start = end + 1;
    }
}

fn ArgsCopyTo(source: Args&, destination: Args&) {
    var copied = Args { .. };
    ArgsInit(copied);
    for index in ArgsLen(source) {
        w2_http_args_push(
            copied,
            ArgsKeyAt(source, index),
            ArgsValueAt(source, index),
            ArgsHasValueAt(source, index),
        );
    }
    destination.entries = copy(copied.entries);
    destination.data = copy(copied.data);
}

fn ArgsPeekEntry(args: Args&, name: const u8[:]) -> u8[>..], bool, bool {
    for index in ArgsLen(args) {
        if ArgsKeyAt(args, index) == name {
            return str(ArgsValueAt(args, index)), ArgsHasValueAt(args, index), true;
        }
    }
    return [], false, false;
}

fn ArgsPeek(args: Args&, name: const u8[:]) -> u8[>..], bool {
    let value, _, found = ArgsPeekEntry(args, name);
    return value, found;
}

fn ArgsPeekMulti(args: Args&, name: const u8[:]) -> A::StringList {
    var values = A::NewStringList();
    for index in ArgsLen(args) {
        if ArgsKeyAt(args, index) == name {
            A::StringListPush(values, ArgsValueAt(args, index));
        }
    }
    return values;
}

// ArgsGetInt mirrors Go's W.QueryParams.GetInt over the first value.
fn ArgsGetInt(args: Args&, name: const u8[:]) -> i64 {
    let value, _ = ArgsPeek(args, name);
    return X::ToI(value);
}

// ArgsGetFloat mirrors Go's W.QueryParams.GetFloat over the first value.
fn ArgsGetFloat(args: Args&, name: const u8[:]) -> f64 {
    let value, _ = ArgsPeek(args, name);
    return X::ToF(value);
}

// ArgsGetStr mirrors Go's W.QueryParams.GetStr over the first value.
fn ArgsGetStr(args: Args&, name: const u8[:]) -> u8[>..] {
    let value, _ = ArgsPeek(args, name);
    return X::ToS(value);
}

fn ArgsGetBool(args: Args&, name: const u8[:]) -> bool {
    let value, _ = ArgsPeek(args, name);
    return ParseFasthttpBoolArg(value);
}

fn ArgsGetUint(args: Args&, name: const u8[:]) -> i64, bool {
    let value, _ = ArgsPeek(args, name);
    return ParseFasthttpUintArg(value);
}

fn ArgsGetUintOrZero(args: Args&, name: const u8[:]) -> i64 {
    let value, ok = ArgsGetUint(args, name);
    if !ok { return 0; }
    return value;
}

fn ArgsGetUfloat(args: Args&, name: const u8[:]) -> f64, bool {
    let value, _ = ArgsPeek(args, name);
    return ParseFasthttpUfloatArg(value);
}

fn ArgsGetUfloatOrZero(args: Args&, name: const u8[:]) -> f64 {
    let value, ok = ArgsGetUfloat(args, name);
    if !ok { return 0.0; }
    return value;
}

fn ArgsHas(args: Args&, name: const u8[:]) -> bool {
    for index in ArgsLen(args) {
        if ArgsKeyAt(args, index) == name { return true; }
    }
    return false;
}

fn ArgsAdd(args: Args&, key: const u8[:], value: const u8[:]) {
    w2_http_args_push(args, key, value, true);
}

fn ArgsAddNoValue(args: Args&, key: const u8[:]) {
    w2_http_args_push(args, key, [], false);
}

fn ArgsSet(args: Args&, key: const u8[:], value: const u8[:]) {
    w2_http_args_set(args, key, value, true);
}

fn ArgsSetNoValue(args: Args&, key: const u8[:]) {
    w2_http_args_set(args, key, [], false);
}

fn ArgsSetUint(args: Args&, key: const u8[:], value: i64) {
    assert(value >= 0);
    ArgsSet(args, key, I::ToS(value));
}

fn ArgsDel(args: Args&, key: const u8[:]) {
    var retained = Args { .. };
    ArgsInit(retained);
    for index in ArgsLen(args) {
        if ArgsKeyAt(args, index) != key {
            w2_http_args_push(
                retained,
                ArgsKeyAt(args, index),
                ArgsValueAt(args, index),
                ArgsHasValueAt(args, index),
            );
        }
    }
    args.entries = copy(retained.entries);
    args.data = copy(retained.data);
}

// ArgsAppendBytes appends the fasthttp-compatible query representation to an
// existing caller-owned output buffer without inserting an extra separator.
fn ArgsAppendBytes(args: Args&, output: u8[>..]&) {
    for index in ArgsLen(args) {
        if index > 0 { output.push('&'); }
        w2_http_args_append_quoted(output, ArgsKeyAt(args, index));
        if ArgsHasValueAt(args, index) {
            output.push('=');
            w2_http_args_append_quoted(output, ArgsValueAt(args, index));
        }
    }
}

// ArgsWriteTo serializes the query once and invokes writer exactly once with
// borrowed bytes. The callback returns the count and error flag from its sink;
// copy the bytes if they need to outlive the callback.
fn ArgsWriteTo<F: fn(const u8[:]) -> ArgsWriterResult>(args: Args&) -> i64, bool {
    var query: u8[>..] = [];
    ArgsAppendBytes(args, query);
    let result = F(query);
    return result.written, result.has_error;
}

// ArgsQueryString returns the fasthttp-compatible serialized arguments.
fn ArgsQueryString(args: Args&) -> u8[>..] {
    return ArgsString(args);
}

fn ArgsString(args: Args&) -> u8[>..] {
    var result: u8[>..] = [];
    ArgsAppendBytes(args, result);
    return result;
}

fn w2_http_args_push(args: Args&, key: const u8[:], value: const u8[:], has_value: bool) {
    let key_start = args.data.len;
    args.data.append(key);
    let value_start = args.data.len;
    args.data.append(value);
    args.entries.push(ArgsEntry {
        key_start:    key_start,
        key_length:   key.len,
        value_start:  value_start,
        value_length: value.len,
        has_value:    has_value,
    });
}

fn w2_http_args_set(args: Args&, key: const u8[:], value: const u8[:], has_value: bool) {
    var target = -1;
    for index in ArgsLen(args) {
        if ArgsKeyAt(args, index) == key {
            target = index;
            break;
        }
    }
    if target < 0 {
        w2_http_args_push(args, key, value, has_value);
        return;
    }

    var replaced = Args { .. };
    ArgsInit(replaced);
    for index in ArgsLen(args) {
        if index == target {
            w2_http_args_push(replaced, key, value, has_value);
        } else {
            w2_http_args_push(
                replaced,
                ArgsKeyAt(args, index),
                ArgsValueAt(args, index),
                ArgsHasValueAt(args, index),
            );
        }
    }
    args.entries = copy(replaced.entries);
    args.data = copy(replaced.data);
}

fn w2_http_args_append_quoted(output: u8[>..]&, value: const u8[:]) {
    let hex = "0123456789ABCDEF";
    for byte in value {
        if (byte >= 'a' && byte <= 'z') || (byte >= 'A' && byte <= 'Z') ||
            (byte >= '0' && byte <= '9') || byte == '-' || byte == '_' || byte == '.' || byte == '~' {
            output.push(byte);
        } else if byte == ' ' {
            output.push('+');
        } else {
            output.push('%');
            output.push(hex[(byte >> 4) as! i64]);
            output.push(hex[(byte & 15) as! i64]);
        }
    }
}

// RequestQueryArgs parses the request target's query using fasthttp Args
// semantics, including permissive malformed escapes and no-value entries.
fn RequestQueryArgs(req: const http::Request&, args: Args&) {
    ArgsInit(args);
    let query_at = find(req.target, "?");
    if query_at < 0 { return; }
    var query = req.target[query_at + 1..];
    let fragment_at = find(query, "#");
    if fragment_at >= 0 { query = query[..fragment_at]; }
    ArgsParse(args, query);
}

// RequestPostArgs parses only URL-encoded body arguments, independent of
// method, and never falls back to the query string.
fn RequestPostArgs(req: const http::Request&, body: const u8[:], args: Args&) {
    ArgsInit(args);
    if http::has_type(req, "application/x-www-form-urlencoded") { ArgsParse(args, body); }
}

// RequestQueryValues returns all values for name in query order, percent-
// decoded with '+' treated as a space, like net/url.Values.
fn RequestQueryValues(req: const http::Request&, name: const u8[:]) -> A::StringList {
    var values = A::NewStringList();
    http::each_query(req.target) { raw_name, raw_value =>
        var decoded_name: u8[>..] = [];
        if find(raw_name, ";") < 0 && find(raw_value, ";") < 0 && http::decode(raw_name, decoded_name, true) && decoded_name == name {
            var decoded_value: u8[>..] = [];
            if http::decode(raw_value, decoded_value, true) { A::StringListPush(values, decoded_value); }
        }
    };
    return values;
}

// RequestPostFormValue returns the first value from the request body only.
// URL-encoded bodies are read for POST, PUT, and PATCH, matching net/http.
// Multipart text fields follow goose-http's multipart parser; file parts are
// skipped. The caller supplies the already-read body.
fn RequestPostFormValue(
    req: const http::Request&, body: const u8[:], name: const u8[:],
) -> u8[>..], bool {
    if http::has_type(req, "application/x-www-form-urlencoded") && request_method_parses_urlencoded_form(req) {
        return request_urlencoded_form_value(body, name);
    }
    if http::has_type(req, "multipart/form-data") { return request_multipart_text_value(req, body, name); }
    return [], false;
}

// RequestPostFields snapshots URL-encoded or multipart text fields into an
// owned X::Any map, matching W.Posts.FromContext. URL-encoded duplicates use
// their last value; multipart duplicates use their first text value. File
// parts are skipped. A malformed multipart body returns an empty map and
// false; other content types produce an empty map and true.
fn RequestPostFields(req: const http::Request&, body: const u8[:]) -> X::Any, bool {
    if http::has_type(req, "application/x-www-form-urlencoded") {
        var fields = w2_http_empty_string_any_map();
        var updated = true;
        http::each_form(body) { raw_name, raw_value =>
            let name = w2_http_form_arg_decode(raw_name);
            let text = w2_http_form_arg_decode(raw_value);
            let item = X::AnyString(text);
            if !X::AnyMapSetString(fields, name, item) { updated = false; }
        };
        if !updated {
            fields = w2_http_empty_string_any_map();
            return fields, false;
        }
        return fields, true;
    }
    if http::has_type(req, "multipart/form-data") {
        return w2_http_multipart_text_fields(req, body);
    }
    return w2_http_empty_string_any_map(), true;
}

// RequestParseForm matches the buffered net/http.Request.ParseForm contract
// for query strings and application/x-www-form-urlencoded bodies. The first
// result contains body values followed by query values; the second contains
// body values only. Malformed pairs are skipped while valid pairs are kept,
// and false reports that at least one pair could not be parsed. Multipart
// parsing remains a separate RequestPostFields/RequestFormValue operation.
// The caller owns body size and MIME syntax validation: this adapter accepts
// an already-buffered body and http::has_type does not return MIME parse errors.
fn RequestParseForm(req: const http::Request&, body: const u8[:]) -> X::Any, X::Any, bool {
    var form = w2_http_empty_string_any_map();
    var post_form = w2_http_empty_string_any_map();
    var valid = true;

    if http::has_type(req, "application/x-www-form-urlencoded") && request_method_parses_urlencoded_form(req) {
        http::each_form(body) { raw_name, raw_value =>
            let pair_valid = w2_http_parse_form_pair(post_form, raw_name, raw_value);
            if !pair_valid { valid = false; }
            else if !w2_http_parse_form_pair(form, raw_name, raw_value) { valid = false; }
        };
    }

    http::each_query(req.target) { raw_name, raw_value =>
        if !w2_http_parse_form_pair(form, raw_name, raw_value) { valid = false; }
    };
    return form, post_form, valid;
}

fn w2_http_parse_form_pair(fields: X::Any&, raw_name: const u8[:], raw_value: const u8[:]) -> bool {
    if find(raw_name, ";") >= 0 || find(raw_value, ";") >= 0 {
        return false;
    }
    var name:  u8[>..] = [];
    var value: u8[>..] = [];
    if !http::decode(raw_name, name, true) || !http::decode(raw_value, value, true) {
        return false;
    }
    return w2_http_form_append_value(fields, name, value);
}

fn w2_http_form_append_value(fields: X::Any&, name: const u8[:], value: const u8[:]) -> bool {
    var values: X::AnyArray = X::AnyArray { .. };
    let existing, found = X::AnyMapGetString(fields, name);
    if found && !X::ToArr(existing, values) { return false; }
    let text = X::AnyString(value);
    if !X::AnyArrayPush(values, text) { return false; }
    let encoded, encoded_valid = X::AnyArrayToMsgpChecked(values);
    if !encoded_valid { return false; }
    let array, array_valid = X::AnyFromMsgp(encoded);
    if !array_valid || X::AnyKind(array) != X::AnyKindArray { return false; }
    return X::AnyMapSetString(fields, name, array);
}

fn w2_http_empty_string_any_map() -> X::Any {
    let builder = X::AnyMapBegin();
    return X::AnyMapFinish(builder);
}

fn w2_http_form_arg_decode(raw: const u8[:]) -> u8[>..] {
    var decoded: u8[>..] = [];
    var index = 0;
    while index < raw.len {
        let byte = raw[index];
        if byte == '+' {
            decoded.push(' ');
            index++;
        } else if byte == '%' && index + 2 < raw.len {
            let high = w2_http_form_hex_value(raw[index + 1]);
            let low = w2_http_form_hex_value(raw[index + 2]);
            if high >= 0 && low >= 0 {
                decoded.push(((high << 4) | low) as! u8);
                index += 3;
            } else {
                decoded.push(byte);
                index++;
            }
        } else {
            decoded.push(byte);
            index++;
        }
    }
    return decoded;
}

fn w2_http_form_hex_value(byte: u8) -> i64 {
    if byte >= '0' && byte <= '9' { return byte - '0'; }
    if byte >= 'a' && byte <= 'f' { return byte - 'a' + 10; }
    if byte >= 'A' && byte <= 'F' { return byte - 'A' + 10; }
    return -1;
}

fn w2_http_multipart_text_fields(req: const http::Request&, body: const u8[:]) -> X::Any, bool {
    var fields = w2_http_empty_string_any_map();
    var parts = http::Multipart { .. };
    if !http::start_multipart(req, parts) { return fields, false; }

    var field_name:  u8[>..] = [];
    var field_value: u8[>..] = [];
    var reading_text = false;
    var fields_valid = true;
    let body_valid = http::each_part(parts, body) { part =>
        match part {
            Head head => {
                field_name.clear();
                field_value.clear();
                reading_text = false;
                let name, filename, disposition_valid = http::disposition(head.fields);
                if !disposition_valid {
                    http::fail_multipart(parts);
                } else if filename.len == 0 {
                    field_name.append(name);
                    reading_text = true;
                }
            },
            Data data => { if reading_text { field_value.append(data.bytes); } },
            End => {
                if reading_text {
                    let _, already_found = X::AnyMapGetString(fields, field_name);
                    if !already_found {
                        let item = X::AnyString(field_value);
                        if !X::AnyMapSetString(fields, field_name, item) { fields_valid = false; }
                    }
                }
                reading_text = false;
            },
        }
    };
    if !body_valid || !http::multipart_done(parts) || !fields_valid {
        fields = w2_http_empty_string_any_map();
        return fields, false;
    }
    return fields, true;
}

// RequestFormValue follows net/http.Request.FormValue precedence: a
// URL-encoded POST/PUT/PATCH body, then query values, then multipart text
// fields. It returns true when the key is present, including an empty value.
fn RequestFormValue(
    req: const http::Request&, body: const u8[:], name: const u8[:],
) -> u8[>..], bool {
    if http::has_type(req, "application/x-www-form-urlencoded") && request_method_parses_urlencoded_form(req) {
        let value, found = request_urlencoded_form_value(body, name);
        if found { return value, true; }
    }

    let query_values = RequestQueryValues(req, name);
    if A::StringListLen(query_values) > 0 { return str(A::StringListAt(query_values, 0)), true; }

    if http::has_type(req, "multipart/form-data") { return request_multipart_text_value(req, body, name); }
    return [], false;
}

// RequestPostArg matches fasthttp.Request.PostArgs().Peek: it reads only an
// URL-encoded body, is method-independent, returns the first duplicate, and
// preserves malformed percent escapes as literal text.
fn RequestPostArg(req: const http::Request&, body: const u8[:], name: const u8[:]) -> u8[>..], bool {
    let values = RequestPostArgValues(req, body, name);
    if A::StringListLen(values) == 0 { return [], false; }
    return str(A::StringListAt(values, 0)), true;
}

// RequestPostArgValues matches fasthttp.Args.PeekMulti for URL-encoded bodies,
// preserving duplicate values and their source order without query fallback.
fn RequestPostArgValues(req: const http::Request&, body: const u8[:], name: const u8[:]) -> A::StringList {
    var values = A::NewStringList();
    if !http::has_type(req, "application/x-www-form-urlencoded") { return values; }
    http::each_form(body) { raw_name, raw_value =>
        if w2_http_form_arg_decode(raw_name) == name {
            A::StringListPush(values, w2_http_form_arg_decode(raw_value));
        }
    };
    return values;
}

// RequestPostArgBool matches fasthttp.Args.GetBool using the first decoded
// URL-encoded body argument; missing and unrecognized values are false.
fn RequestPostArgBool(req: const http::Request&, body: const u8[:], name: const u8[:]) -> bool {
    let value, _ = RequestPostArg(req, body, name);
    return ParseFasthttpBoolArg(value);
}

// RequestPostArgUint matches fasthttp.Args.GetUint for the first decoded body
// argument and returns -1,false for an invalid value.
fn RequestPostArgUint(req: const http::Request&, body: const u8[:], name: const u8[:]) -> i64, bool {
    let value, _ = RequestPostArg(req, body, name);
    return ParseFasthttpUintArg(value);
}

// RequestPostArgUintOrZero matches fasthttp.Args.GetUintOrZero.
fn RequestPostArgUintOrZero(req: const http::Request&, body: const u8[:], name: const u8[:]) -> i64 {
    let value, ok = RequestPostArgUint(req, body, name);
    if !ok { return 0; }
    return value;
}

// RequestPostArgUfloat matches fasthttp.Args.GetUfloat for the first decoded
// body argument and returns -1,false for an invalid value.
fn RequestPostArgUfloat(req: const http::Request&, body: const u8[:], name: const u8[:]) -> f64, bool {
    let value, _ = RequestPostArg(req, body, name);
    return ParseFasthttpUfloatArg(value);
}

// RequestPostArgUfloatOrZero matches fasthttp.Args.GetUfloatOrZero.
fn RequestPostArgUfloatOrZero(req: const http::Request&, body: const u8[:], name: const u8[:]) -> f64 {
    let value, ok = RequestPostArgUfloat(req, body, name);
    if !ok { return 0.0; }
    return value;
}

// ParseFasthttpBoolArg matches Args.GetBool's exact accepted true spellings.
fn ParseFasthttpBoolArg(value: const u8[:]) -> bool {
    return value == "1" || value == "t" || value == "T" || value == "true" || value == "TRUE" ||
        value == "True" || value == "y" || value == "yes" || value == "Y" || value == "YES" || value == "Yes";
}

// ParseFasthttpUintArg matches fasthttp's nonnegative decimal parser.
fn ParseFasthttpUintArg(value: const u8[:]) -> i64, bool {
    if value.len == 0 { return -1, false; }
    var parsed: i64 = 0;
    for byte in value {
        if byte < '0' || byte > '9' { return -1, false; }
        let digit = (byte - '0') as i64;
        if parsed > (9223372036854775807 - digit) / 10 { return -1, false; }
        parsed = parsed * 10 + digit;
    }
    return parsed, true;
}

// ParseFasthttpUfloatArg matches fasthttp.ParseUfloat and its negative-value
// rejection. Goose returns a status flag instead of a Go error.
fn ParseFasthttpUfloatArg(value: const u8[:]) -> f64, bool {
    if value.len == 0 { return -1.0, false; }
    let parsed, ok = S::AsF(value);
    if !ok || parsed < 0.0 { return -1.0, false; }
    return parsed, true;
}

fn request_method_parses_urlencoded_form(req: const http::Request&) -> bool {
    return req.method == "POST" || req.method == "PUT" || req.method == "PATCH";
}

fn request_urlencoded_form_value(body: const u8[:], name: const u8[:]) -> u8[>..], bool {
    var value: u8[>..] = [];
    var found = false;
    http::each_form(body) { raw_name, raw_value =>
        // net/url rejects an unescaped semicolon in either side of a pair.
        if !found && find(raw_name, ";") < 0 && find(raw_value, ";") < 0 {
            var decoded_name: u8[>..] = [];
            if http::decode(raw_name, decoded_name, true) && decoded_name == name {
                var decoded_value: u8[>..] = [];
                if http::decode(raw_value, decoded_value, true) {
                    value.append(decoded_value);
                    found = true;
                }
            }
        }
    };
    return value, found;
}

fn request_multipart_text_value(
    req: const http::Request&, body: const u8[:], name: const u8[:],
) -> u8[>..], bool {
    var value: u8[>..] = [];
    var parts = http::Multipart { .. };
    if !http::start_multipart(req, parts) { return value, false; }

    var found = false;
    var reading_value = false;
    var value_complete = false;
    let body_ok = http::each_part(parts, body) { part =>
        match part {
            Head head => {
                reading_value = false;
                let part_name, filename, ok = http::disposition(head.fields);
                if !ok {
                    http::fail_multipart(parts);
                } else if !found && part_name == name && filename.len == 0 {
                    found = true;
                    reading_value = true;
                }
            },
            Data data => { if reading_value { value.append(data.bytes); } },
            End => {
                if reading_value { value_complete = true; }
                reading_value = false;
            },
        }
    };

    // Keep a fully ended matching field if a later part is malformed, as
    // net/http does for this case. Discard values whose own part never ended.
    if (!body_ok || !http::multipart_done(parts)) && !value_complete {
        value.clear();
        found = false;
    }
    return value, found;
}
