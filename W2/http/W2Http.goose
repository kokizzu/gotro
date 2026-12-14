import A from "../../A";
import http from "github.com/kaitk/goose-http@v0.5.10";

namespace W2Http;

// HeaderField borrows one key/value entry from a Go net/http.Header map; keep
// the referenced strings alive until WriteResponseHeaderSubset returns.
// Use HasValue=false for keys whose value slice is nil or empty.
struct HeaderField {
    Name:     const u8[:],
    Value:    const u8[:],
    HasValue: bool,
}

// RequestHeaderValues returns every matching request-header value in wire
// order, case-insensitively. The returned strings are owned by the list.
fn RequestHeaderValues(req: const http::Request&, name: const u8[:]) -> A::StringList {
    var values = A::NewStringList();
    http::each_field(req) { field_name, field_value =>
        if http::same_name(field_name, name) { A::StringListPush(values, field_value); }
    };
    return values;
}

// RequestCookieValues returns every matching request-cookie value in header
// order. Cookie names are case-sensitive, and the returned strings are owned.
fn RequestCookieValues(req: const http::Request&, name: const u8[:]) -> A::StringList {
    var values = A::NewStringList();
    http::each_cookie(req) { cookie_name, cookie_value =>
        if cookie_name == name { A::StringListPush(values, cookie_value); }
    };
    return values;
}

// RequestCookieValue returns the first matching request-cookie value, like
// net/http.Request.Cookie. The boolean distinguishes a missing cookie from an
// explicitly empty value.
fn RequestCookieValue(req: const http::Request&, name: const u8[:]) -> u8[>..], bool {
    let values = RequestCookieValues(req, name);
    if A::StringListLen(values) == 0 { return [], false; }
    return str(A::StringListAt(values, 0)), true;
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
// net/http.Header.Write value sanitization.
fn WriteResponseHeader(out: http::Reply, name: const u8[:], value: const u8[:]) {
    var fields: HeaderField[1] = [HeaderField { Name: name, Value: value, HasValue: true }];
    var exclude = A::NewStringList();
    WriteResponseHeaderSubset(out, fields, exclude);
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

// WriteRequestHead serializes a prepared HTTP/1.1 request head. The caller
// supplies Request.RequestURI and Request.Host; body framing and proxy mode
// remain the responsibility of the client transport.
fn WriteRequestHead(
    out:        u8[>..]&,
    method:     const u8[:],
    target:     const u8[:],
    host:       const u8[:],
    user_agent: const u8[:],
    fields:     const HeaderField[:],
) {
    out.append(if method.len == 0 { "GET" } else { method });
    out.push(' ');
    out.append(target);
    out.append(" HTTP/1.1\r\nHost: ");
    out.append(host);
    out.append("\r\nUser-Agent: ");
    w2_append_sanitized_header_value(out, if user_agent.len == 0 { "Go-http-client/1.1" } else { user_agent });
    out.append("\r\n");

    var exclude = A::NewStringList();
    A::StringListPush(exclude, "Host");
    A::StringListPush(exclude, "User-Agent");
    A::StringListPush(exclude, "Content-Length");
    A::StringListPush(exclude, "Transfer-Encoding");
    A::StringListPush(exclude, "Trailer");
    w2_write_header_subset(out, fields, exclude);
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
