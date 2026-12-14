import A from "../../A";
import http from "github.com/kaitk/goose-http@v0.5.10";

namespace W2Http;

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

// SetResponseCookie matches net/http.Cookie's value and path sanitization for
// W2's response-cookie fields. goose-http only accepts strict cookie-octets,
// while net/http preserves spaces and commas by quoting the value.
fn SetResponseCookie(
    out:       http::Reply,
    name:      const u8[:],
    value:     const u8[:],
    max_age:   i64,
    path:      const u8[:],
    secure:    bool,
    http_only: bool,
    same_site: const u8[:],
) -> bool {
    if !w2_cookie_name_is_token(name) { return false; }
    if same_site != "" && same_site != "Strict" && same_site != "Lax" && same_site != "None" { return false; }

    var header_value: u8[>..] = [];
    header_value.append(name);
    header_value.push('=');
    let quoted = find(value, " ") >= 0 || find(value, ",") >= 0;
    if quoted { header_value.push('"'); }
    for byte in value {
        if w2_cookie_value_byte(byte) { header_value.push(byte); }
    }
    if quoted { header_value.push('"'); }

    // W2 uses -1 for an unspecified lifetime and zero for immediate expiry.
    if max_age != -1 {
        header_value.append("; Max-Age=");
        format(header_value, max(max_age, 0));
    }
    if path.len > 0 {
        header_value.append("; Path=");
        for byte in path {
            if byte >= ' ' && byte < 0x7f && byte != ';' { header_value.push(byte); }
        }
    }
    if secure { header_value.append("; Secure"); }
    if http_only { header_value.append("; HttpOnly"); }
    if same_site.len > 0 {
        header_value.append("; SameSite=");
        header_value.append(same_site);
    }

    // The name and serialized attributes are fixed/token-checked and value/path
    // bytes are sanitized above, so this contains no response-splitting bytes.
    out.buf.append("Set-Cookie: ");
    out.buf.append(header_value);
    out.buf.append("\r\n");
    return true;
}

fn w2_cookie_name_is_token(name: const u8[:]) -> bool {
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

// RequestBasicAuth returns decoded Basic credentials, or empty strings and
// false when the request does not contain a valid Basic authorization field.
fn RequestBasicAuth(req: const http::Request&) -> u8[>..], u8[>..], bool {
    var decoded: u8[>..] = [];
    let username, password, ok = http::basic_auth(req, decoded);
    if !ok { return [], [], false; }
    return str(username), str(password), true;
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
