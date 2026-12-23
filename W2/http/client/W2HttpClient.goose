import http from "github.com/kaitk/goose-http@v0.5.10";
import http.client;
import tls from "github.com/kaitk/goose-tls@v0.0.6";
import S from "../../../S";
import W2Http from "..";
import W2HttpCookieJar from "../cookiejar";
import W2HttpGzip from "../gzip";
import IDNAUnicode from "./idnaunicode";

namespace W2HttpClient;

let MaxRedirects = 10;
let DefaultMaxResponseHeaderBytes = 10 * 1024 * 1024;
let DefaultExpectContinueTimeout = 1000;

// The TLS connection to an HTTPS proxy stays beneath the tunneled origin TLS
// connection. Session.c owns the inner connection; this keeps the outer one.
struct ProxyTLSLayer {
    outer:  tls::Conn,
    active: bool = false,
}

// ProxyFromEnvironmentValues applies the HTTP_PROXY, HTTPS_PROXY, and NO_PROXY
// selection rules to explicit environment values. Empty uppercase values fall
// back to the lowercase value. A nonempty request_method triggers Go's CGI
// HTTP_PROXY protection for HTTP requests.
fn ProxyFromEnvironmentValues(
    request_url:       const u8[:],
    http_proxy_upper:  const u8[:],
    http_proxy_lower:  const u8[:],
    https_proxy_upper: const u8[:],
    https_proxy_lower: const u8[:],
    no_proxy_upper:    const u8[:],
    no_proxy_lower:    const u8[:],
    request_method:    const u8[:],
) -> u8[>..], http::Error {
    var normalized_request_url: u8[>..] = [];
    var ignored_request_auth:   u8[>..] = [];
    if !w2_http_client_prepare_url_userinfo(request_url, normalized_request_url, ignored_request_auth) {
        return [], w2_http_client_policy_error("proxy request URL");
    }
    let target, target_ok = http::parse_url(normalized_request_url);
    if !target_ok { return [], w2_http_client_policy_error("proxy request URL"); }

    let http_proxy = w2_http_client_preferred_environment_value(http_proxy_upper, http_proxy_lower);
    let https_proxy = w2_http_client_preferred_environment_value(https_proxy_upper, https_proxy_lower);
    let raw_proxy = if target.secure { https_proxy } else { http_proxy };
    if raw_proxy.len == 0 { return [], w2_http_client_no_error(); }

    var proxy_url: u8[>..] = [];
    if !w2_http_client_normalize_environment_proxy(raw_proxy, proxy_url) {
        // Like httpproxy.Config.init, an invalid proxy URL is ignored.
        return [], w2_http_client_no_error();
    }
    if !target.secure && request_method.len > 0 {
        return [], w2_http_client_policy_error("CGI HTTP_PROXY refused");
    }

    let no_proxy = w2_http_client_preferred_environment_value(no_proxy_upper, no_proxy_lower);
    if w2_http_client_proxy_environment_bypass(target.host, target.port, no_proxy) {
        return [], w2_http_client_no_error();
    }
    return proxy_url, w2_http_client_no_error();
}

// ProxyFromEnvironment reads the conventional proxy variables and returns the
// selected URL for inspection. Use DoWithProxyFromEnvironment to send requests
// through that proxy, with selection repeated for each redirect target.
fn ProxyFromEnvironment(request_url: const u8[:]) -> u8[>..], http::Error {
    var http_proxy_upper:  u8[>..] = [];
    var http_proxy_lower:  u8[>..] = [];
    var https_proxy_upper: u8[>..] = [];
    var https_proxy_lower: u8[>..] = [];
    var no_proxy_upper:    u8[>..] = [];
    var no_proxy_lower:    u8[>..] = [];
    var request_method:    u8[>..] = [];
    env("HTTP_PROXY", http_proxy_upper);
    env("http_proxy", http_proxy_lower);
    env("HTTPS_PROXY", https_proxy_upper);
    env("https_proxy", https_proxy_lower);
    env("NO_PROXY", no_proxy_upper);
    env("no_proxy", no_proxy_lower);
    env("REQUEST_METHOD", request_method);
    return ProxyFromEnvironmentValues(
        request_url, http_proxy_upper, http_proxy_lower, https_proxy_upper, https_proxy_lower,
        no_proxy_upper, no_proxy_lower, request_method,
    );
}

// DoWithProxyFromEnvironment uses HTTP_PROXY/HTTPS_PROXY and NO_PROXY (or the
// lowercase forms) and reselects the proxy after each redirect. It supports
// explicit HTTP(S) and no-auth SOCKS5 proxy URLs, including nested TLS for an
// HTTPS target through an HTTPS proxy.
fn DoWithProxyFromEnvironment(
    session:           http::Session&,
    method:            const u8[:],
    url:               const u8[:],
    headers:           const W2Http::HeaderField[:],
    media:             const u8[:],
    body:              const u8[:],
    client_timeout_ms: i64 = 0,
) -> http::ClientResponse, http::Error {
    var http_proxy_upper:  u8[>..] = [];
    var http_proxy_lower:  u8[>..] = [];
    var https_proxy_upper: u8[>..] = [];
    var https_proxy_lower: u8[>..] = [];
    var no_proxy_upper:    u8[>..] = [];
    var no_proxy_lower:    u8[>..] = [];
    var request_method:    u8[>..] = [];
    env("HTTP_PROXY", http_proxy_upper);
    env("http_proxy", http_proxy_lower);
    env("HTTPS_PROXY", https_proxy_upper);
    env("https_proxy", https_proxy_lower);
    env("NO_PROXY", no_proxy_upper);
    env("no_proxy", no_proxy_lower);
    env("REQUEST_METHOD", request_method);
    var ignored_trailers = TrailerList { .. };
    return w2_http_client_do(
        session, method, url, headers, media, body, false, 0, false, DefaultExpectContinueTimeout, false,
        ignored_trailers, [], "", [], true,
        http_proxy_upper, http_proxy_lower, https_proxy_upper, https_proxy_lower,
        no_proxy_upper, no_proxy_lower, request_method, 0, client_timeout_ms,
    ) { event, cookies => FollowRedirect() };
}

// DoWithProxyFromEnvironmentClientTimeout adds one overall deadline to the
// environment-selected proxy request and all redirect hops. The timeout is in
// milliseconds; a nonpositive value disables it. The Session timeout can be
// shorter and still wins.
fn DoWithProxyFromEnvironmentClientTimeout(
    session:           http::Session&,
    method:            const u8[:],
    url:               const u8[:],
    headers:           const W2Http::HeaderField[:],
    media:             const u8[:],
    body:              const u8[:],
    client_timeout_ms: i64,
) -> http::ClientResponse, http::Error {
    var http_proxy_upper:  u8[>..] = [];
    var http_proxy_lower:  u8[>..] = [];
    var https_proxy_upper: u8[>..] = [];
    var https_proxy_lower: u8[>..] = [];
    var no_proxy_upper:    u8[>..] = [];
    var no_proxy_lower:    u8[>..] = [];
    var request_method:    u8[>..] = [];
    env("HTTP_PROXY", http_proxy_upper);
    env("http_proxy", http_proxy_lower);
    env("HTTPS_PROXY", https_proxy_upper);
    env("https_proxy", https_proxy_lower);
    env("NO_PROXY", no_proxy_upper);
    env("no_proxy", no_proxy_lower);
    env("REQUEST_METHOD", request_method);
    var ignored_trailers = TrailerList { .. };
    return w2_http_client_do(
        session, method, url, headers, media, body, false, 0, false, DefaultExpectContinueTimeout, false,
        ignored_trailers, [], "", [], true,
        http_proxy_upper, http_proxy_lower, https_proxy_upper, https_proxy_lower,
        no_proxy_upper, no_proxy_lower, request_method, 0, client_timeout_ms,
    ) { event, cookies => FollowRedirect() };
}

struct ResponseHeaderLimitState {
    SearchFrom:  i64,
    PendingFrom: i64,
    Counted:     i64,
    Complete:    bool,
}

// TrailerField stores offsets into TrailerList.Data so it can live in a
// resizable array without placing a resizable payload in each array element.
struct TrailerField {
    NameAt:  i64,
    NameLen: i64,
}

struct TrailerValue {
    FieldIndex: i64,
    ValueAt:    i64,
    ValueLen:   i64,
}

// TrailerList owns canonical response trailer names and values in one byte
// buffer. Repeated values share one field; declared fields can have no values.
root struct TrailerList {
    Fields:     TrailerField[>..] = [],
    Values:     TrailerValue[>..] = [],
    Data:       u8[>..]           = [],
    FirstField: i64,
    FirstValue: i64,
}

fn TrailerCount(trailers: TrailerList&) -> i64 {
    return trailers.Fields.len - trailers.FirstField;
}

fn TrailerFieldName(trailers: TrailerList&, index: i64) -> u8[:] {
    if index < 0 || index >= TrailerCount(trailers) { return ""; }
    let field = trailers.Fields[trailers.FirstField + index];
    return trailers.Data[field.NameAt..field.NameAt + field.NameLen];
}

fn TrailerFieldValueCount(trailers: TrailerList&, index: i64) -> i64 {
    if index < 0 || index >= TrailerCount(trailers) { return 0; }
    let field_index = trailers.FirstField + index;
    var count = 0;
    for value_index in trailers.Values.len - trailers.FirstValue {
        let value = trailers.Values[trailers.FirstValue + value_index];
        if value.FieldIndex == field_index { count++; }
    }
    return count;
}

fn TrailerFieldValueAt(trailers: TrailerList&, index: i64, value_index: i64) -> u8[:] {
    if index < 0 || index >= TrailerCount(trailers) || value_index < 0 { return ""; }
    let field_index = trailers.FirstField + index;
    var matching_value = 0;
    for current_index in trailers.Values.len - trailers.FirstValue {
        let value = trailers.Values[trailers.FirstValue + current_index];
        if value.FieldIndex != field_index { continue; }
        if matching_value == value_index { return trailers.Data[value.ValueAt..value.ValueAt + value.ValueLen]; }
        matching_value++;
    }
    return "";
}

// TrailerFieldValue returns the first transmitted value for a field, or an
// empty slice when Go's Response.Trailer entry has no value.
fn TrailerFieldValue(trailers: TrailerList&, index: i64) -> u8[:] {
    return TrailerFieldValueAt(trailers, index, 0);
}

fn w2_http_client_clear_trailers(trailers: TrailerList&) {
    trailers.Fields.clear();
    trailers.Values.clear();
    trailers.Data.clear();
    trailers.FirstField = 0;
    trailers.FirstValue = 0;
}

fn w2_http_client_begin_response_trailers(trailers: TrailerList&) {
    trailers.FirstField = trailers.Fields.len;
    trailers.FirstValue = trailers.Values.len;
}

// One callback event in DoWithCookieJar. IsResponse=false asks the callback
// for cookies to send. IsResponse=true supplies valid Set-Cookie field values
// from the response; the callback's cookie output is ignored in that case. URL
// follows Go's effective cookie URL, including a custom Host HeaderField.
struct CookieJarEvent {
    URL:            const u8[:],
    IsResponse:     bool,
    SetCookieLines: const u8[:][>..],
}

root struct OwnedHeaderFields {
    Fields: W2Http::HeaderField[>..] = [],
    Data:   u8[>..]                  = [],
}

enum RedirectAction {
    Follow,
    UseResponse,
    Reject,
}

enum ClientCallbackKind {
    Cookie,
    Redirect,
    Informational,
    ProxyConnectResponse,
}

struct ProxyConnectResponseEvent {
    ProxyURL:        const u8[:],
    TargetAuthority: const u8[:],
    Status:          i64,
    RawHeaders:      const u8[:],
}

struct RedirectEvent {
    FromURL:       const u8[:],
    ToURL:         const u8[:],
    FromMethod:    const u8[:],
    ToMethod:      const u8[:],
    Status:        i64,
    RedirectCount: i64,
    ViaCount:      i64,
}

struct RedirectDecision {
    Action: RedirectAction,
    Error:  const u8[:],
}

struct ClientCallbackEvent {
    Kind:              ClientCallbackKind,
    Redirect:          RedirectEvent,
    InformationalCode: i64,
    ProxyConnect:      ProxyConnectResponseEvent,
    Cookie:            CookieJarEvent,
}

// CookieJarPush appends one cookie to the name/value/quoted triples returned
// from a DoWithCookieJar request event.
fn CookieJarPush(cookies: const u8[:][>..]&, name: const u8[:], value: const u8[:], quoted: bool = false) {
    cookies.push(name);
    cookies.push(value);
    cookies.push(if quoted { "true" } else { "false" });
}

fn w2_http_client_empty_cookies() -> const u8[:][>..] {
    var cookies: const u8[:][>..] = [];
    return cookies;
}

fn w2_http_client_empty_cookie_event() -> CookieJarEvent {
    return CookieJarEvent { URL: "", IsResponse: false, SetCookieLines: w2_http_client_empty_cookies() };
}

fn w2_http_client_empty_redirect_event() -> RedirectEvent {
    return RedirectEvent {
        FromURL: "", ToURL: "", FromMethod: "", ToMethod: "", Status: 0, RedirectCount: 0, ViaCount: 0,
    };
}

fn w2_http_client_empty_proxy_connect_response_event() -> ProxyConnectResponseEvent {
    return ProxyConnectResponseEvent { ProxyURL: "", TargetAuthority: "", Status: 0, RawHeaders: "" };
}

fn w2_http_client_proxy_connect_response_callback_event(
    proxy_url:        const u8[:],
    target_authority: const u8[:],
    status:           i64,
    raw_headers:      const u8[:],
) -> ClientCallbackEvent {
    return ClientCallbackEvent {
        Kind:              ClientCallbackKind.ProxyConnectResponse,
        Redirect:          w2_http_client_empty_redirect_event(),
        InformationalCode: 0,
        ProxyConnect: ProxyConnectResponseEvent {
            ProxyURL: proxy_url, TargetAuthority: target_authority, Status: status, RawHeaders: raw_headers,
        },
        Cookie: w2_http_client_empty_cookie_event(),
    };
}

fn w2_http_client_cookie_callback_event(event: CookieJarEvent) -> ClientCallbackEvent {
    return ClientCallbackEvent {
        Kind:         ClientCallbackKind.Cookie, Redirect: w2_http_client_empty_redirect_event(), InformationalCode: 0,
        ProxyConnect: w2_http_client_empty_proxy_connect_response_event(),
        Cookie:       copy(event),
    };
}

fn w2_http_client_redirect_callback_event(event: RedirectEvent) -> ClientCallbackEvent {
    return ClientCallbackEvent {
        Kind:         ClientCallbackKind.Redirect, Redirect: event, InformationalCode: 0,
        ProxyConnect: w2_http_client_empty_proxy_connect_response_event(),
        Cookie:       w2_http_client_empty_cookie_event(),
    };
}

fn w2_http_client_informational_callback_event(
    code:        i64,
    raw_headers: const u8[:],
) -> ClientCallbackEvent {
    // The informational callback borrows raw header lines in Cookie.URL; the
    // cookie list stays empty so no header slices need to outlive this exchange.
    return ClientCallbackEvent {
        Kind:              ClientCallbackKind.Informational, Redirect: w2_http_client_empty_redirect_event(),
        InformationalCode: code,
        ProxyConnect:      w2_http_client_empty_proxy_connect_response_event(),
        Cookie:            CookieJarEvent { URL: raw_headers, IsResponse: false, SetCookieLines: w2_http_client_empty_cookies() },
    };
}

fn FollowRedirect() -> RedirectDecision {
    return RedirectDecision { Action: RedirectAction.Follow, Error: "" };
}

fn UseLastRedirectResponse() -> RedirectDecision {
    return RedirectDecision { Action: RedirectAction.UseResponse, Error: "" };
}

fn RejectRedirect(error: const u8[:]) -> RedirectDecision {
    return RedirectDecision { Action: RedirectAction.Reject, Error: error };
}

// ReadResponse adapts goose-http's response parser to Go's tolerant HTTP/1.x
// response handling. It normalizes accepted protocol versions, duplicate
// status-line spacing, HTTP/1.0 Transfer-Encoding handling, and chunked Trailer
// declaration handling; closed, truncated fixed-length responses retain their
// available body bytes.
fn ReadResponse(
    raw:      const u8[:],
    closed:   bool,
    head:     bool,
    max_body: i64,
    response: http::ClientResponse&,
) -> i64 {
    if raw == "HTTP/1.1" || raw == "HTTP/2.0" { return http::READ_MALFORMED; }
    if w2_http_response_status_code(raw) == 101 {
        return w2_http_read_switching_protocols(raw, max_body, response);
    }
    var result: i64 = http::INCOMPLETE;
    if !w2_http_response_needs_normalization(raw) {
        result = http::read_response(raw, closed, head, max_body, response);
    } else {
        let normalized = w2_http_normalize_response(raw);
        let normalized_status_code = w2_http_response_status_needs_normalization(raw);
        result = http::read_response(normalized, closed, head, max_body, response);
        if normalized_status_code >= 0 && (result == http::READ_COMPLETE || result == http::READ_AT_CLOSE) {
            response.status = normalized_status_code;
        }
    }
    if result == http::READ_MALFORMED && closed {
        let partial_body = w2_http_short_fixed_response_body(raw, response, head, max_body);
        if partial_body.len > 0 { response.body = copy(partial_body); }
    }
    return result;
}

// ReadResponseWithTrailers reads the same buffered response as ReadResponse
// and returns owned, canonicalized chunked trailer fields separately from the
// initial response headers. The returned TrailerList remains valid after raw
// is released or reused.
fn ReadResponseWithTrailers(
    raw:      const u8[:],
    closed:   bool,
    head:     bool,
    max_body: i64,
    response: http::ClientResponse&,
    trailers: TrailerList&,
) -> i64 {
    w2_http_client_clear_trailers(trailers);
    let result = ReadResponse(raw, closed, head, max_body, response);
    if result != http::READ_COMPLETE && result != http::READ_AT_CLOSE { return result; }
    if !w2_http_client_copy_response_trailers(raw, head, response.status, trailers) {
        w2_http_client_clear_trailers(trailers);
        return http::READ_MALFORMED;
    }
    return result;
}

fn w2_http_client_parse_response_trailers(
    raw:      const u8[:],
    head:     bool,
    status:   i64,
    trailers: TrailerList&,
) -> bool {
    if status == 101 || (status >= 100 && status < 200) {
        return true;
    }

    var message_start = 0;
    var message_header_end = -1;
    loop {
        if message_start >= raw.len { return false; }
        let relative_end = find(raw[message_start..], "\r\n\r\n");
        if relative_end < 0 { return false; }
        message_header_end = message_start + relative_end;
        let code = w2_http_response_status_code(raw[message_start..message_header_end + 4]);
        if code >= 100 && code < 200 && code != 101 {
            message_start = message_header_end + 4;
            continue;
        }
        break;
    }

    let status_line_end = find(raw[message_start..message_header_end + 2], "\r\n");
    if status_line_end < 0 { return false; }
    var line_start = message_start + status_line_end + 2;
    var chunked = false;
    while line_start < message_header_end {
        let relative_end = find(raw[line_start..message_header_end], "\r\n");
        let line_end = if relative_end < 0 { message_header_end } else { line_start + relative_end };
        let line = raw[line_start..line_end];
        let colon = find(line, ":");
        if colon > 0 && w2_http_client_header_name_equal(line[..colon], "Transfer-Encoding") {
            let encodings = line[colon + 1..];
            var token_start = 0;
            while token_start < encodings.len {
                let comma = find(encodings[token_start..], ",");
                let token_end = if comma < 0 { encodings.len } else { token_start + comma };
                let token = w2_http_client_trim_ows(encodings[token_start..token_end]);
                if token.len > 0 { chunked = w2_http_client_ascii_equal_fold(token, "chunked"); }
                if comma < 0 { break; }
                token_start = token_end + 1;
            }
        }
        if relative_end < 0 { break; }
        line_start = line_end + 2;
    }
    if !chunked { return true; }

    line_start = message_start + status_line_end + 2;
    while line_start < message_header_end {
        let relative_end = find(raw[line_start..message_header_end], "\r\n");
        let line_end = if relative_end < 0 { message_header_end } else { line_start + relative_end };
        let line = raw[line_start..line_end];
        let colon = find(line, ":");
        if colon > 0 && w2_http_client_header_name_equal(line[..colon], "Trailer") {
            let declared = line[colon + 1..];
            var token_start = 0;
            while token_start < declared.len {
                let comma = find(declared[token_start..], ",");
                let token_end = if comma < 0 { declared.len } else { token_start + comma };
                let name = w2_http_client_trim_ows(declared[token_start..token_end]);
                if name.len > 0 {
                    if w2_http_client_forbidden_trailer_name(name) { return false; }
                    w2_http_client_ensure_trailer_field(trailers, name);
                }
                if comma < 0 { break; }
                token_start = token_end + 1;
            }
        }
        if relative_end < 0 { break; }
        line_start = line_end + 2;
    }
    if head || status == 204 || status == 304 { return true; }

    var position = message_header_end + 4;
    loop {
        if position >= raw.len { return false; }
        let relative_end = find(raw[position..], "\r\n");
        if relative_end < 0 { return false; }
        let line_end = position + relative_end;
        let size_line = raw[position..line_end];
        let extension = find(size_line, ";");
        let size_text = if extension < 0 { size_line } else { size_line[..extension] };
        let size, size_ok = w2_http_client_parse_chunk_size(size_text);
        if !size_ok { return false; }
        position = line_end + 2;
        if size == 0 {
            loop {
                if position >= raw.len { return false; }
                let trailer_line_end_offset = find(raw[position..], "\r\n");
                if trailer_line_end_offset < 0 { return false; }
                let trailer_line_end = position + trailer_line_end_offset;
                if trailer_line_end == position { return true; }
                let trailer_line = raw[position..trailer_line_end];
                let colon = find(trailer_line, ":");
                if colon <= 0 { return false; }
                w2_http_client_append_trailer_value(
                    trailers, trailer_line[..colon], w2_http_client_trim_ows(trailer_line[colon + 1..]),
                );
                position = trailer_line_end + 2;
            }
        }
        if size > raw.len - position || raw.len - position - size < 2 { return false; }
        position += size;
        if raw[position..position + 2] != "\r\n" { return false; }
        position += 2;
    }
}

fn w2_http_client_copy_response_trailers(
    raw:      const u8[:],
    head:     bool,
    status:   i64,
    trailers: TrailerList&,
) -> bool {
    if !w2_http_client_parse_response_trailers(raw, head, status, trailers) {
        w2_http_client_begin_response_trailers(trailers);
        return false;
    }
    return true;
}

fn w2_http_client_ensure_trailer_field(trailers: TrailerList&, name: const u8[:]) -> i64 {
    let canonical = w2_http_client_canonical_header_name(name);
    for index in TrailerCount(trailers) {
        let field = trailers.Fields[trailers.FirstField + index];
        let existing = trailers.Data[field.NameAt..field.NameAt + field.NameLen];
        if w2_http_client_ascii_equal_fold(existing, canonical) { return trailers.FirstField + index; }
    }
    let name_at = trailers.Data.len;
    trailers.Data.append(canonical);
    trailers.Fields.push(TrailerField { NameAt: name_at, NameLen: canonical.len });
    return trailers.Fields.len - 1;
}

fn w2_http_client_append_trailer_value(trailers: TrailerList&, name: const u8[:], value: const u8[:]) {
    let field_index = w2_http_client_ensure_trailer_field(trailers, name);
    let value_at = trailers.Data.len;
    trailers.Data.append(value);
    trailers.Values.push(TrailerValue { FieldIndex: field_index, ValueAt: value_at, ValueLen: value.len });
}

fn w2_http_client_forbidden_trailer_name(name: const u8[:]) -> bool {
    return w2_http_client_ascii_equal_fold(name, "Transfer-Encoding") ||
        w2_http_client_ascii_equal_fold(name, "Trailer") ||
        w2_http_client_ascii_equal_fold(name, "Content-Length");
}

fn w2_http_client_canonical_header_name(name: const u8[:]) -> u8[>..] {
    var result: u8[>..] = [];
    var capitalize = true;
    for byte in name {
        if byte == '-' {
            result.push(byte);
            capitalize = true;
            continue;
        }
        if capitalize && byte >= 'a' && byte <= 'z' {
            result.push(byte - 'a' + 'A');
        } else if !capitalize && byte >= 'A' && byte <= 'Z' {
            result.push(byte - 'A' + 'a');
        } else {
            result.push(byte);
        }
        capitalize = false;
    }
    return result;
}

fn w2_http_client_parse_chunk_size(value: const u8[:]) -> i64, bool {
    if value.len == 0 { return 0, false; }
    var size: i64 = 0;
    for byte in value {
        var digit = -1;
        if byte >= '0' && byte <= '9' { digit = byte - '0'; }
        else if byte >= 'a' && byte <= 'f' { digit = byte - 'a' + 10; }
        else if byte >= 'A' && byte <= 'F' { digit = byte - 'A' + 10; }
        else { return 0, false; }
        if size > (9223372036854775807 - digit) / 16 { return 0, false; }
        size = size * 16 + digit;
    }
    return size, true;
}

// goose-http skips informational responses while searching for a final one.
// Go treats 101 as terminal, so parse its headers through a synthetic empty
// response and restore the protocol-switch status for the caller.
fn w2_http_read_switching_protocols(
    raw:      const u8[:],
    max_body: i64,
    response: http::ClientResponse&,
) -> i64 {
    let status_end = find(raw, "\r\n");
    let header_end = find(raw, "\r\n\r\n");
    if status_end < 0 || header_end < 0 { return http::INCOMPLETE; }

    var synthetic: u8[>..] = [];
    synthetic.append("HTTP/1.1 200 OK\r\n");
    var line_start = status_end + 2;
    while line_start < header_end {
        let line_length = find(raw[line_start..header_end], "\r\n");
        let line_end = if line_length < 0 { header_end } else { line_start + line_length };
        let line = raw[line_start..line_end];
        let colon = find(line, ":");
        if colon > 0 &&
            !w2_http_client_header_name_equal(line[..colon], "Content-Length") &&
            !w2_http_client_header_name_equal(line[..colon], "Transfer-Encoding") {
            synthetic.append(line);
            synthetic.append("\r\n");
        }
        if line_length < 0 { break; }
        line_start = line_end + 2;
    }
    synthetic.append("Content-Length: 0\r\n\r\n");
    let result = http::read_response(synthetic, false, false, max_body, response);
    if result == http::READ_COMPLETE { response.status = 101; }
    return result;
}

fn w2_http_response_status_code(raw: const u8[:]) -> i64 {
    let status_end = find(raw, "\r\n");
    if status_end < 0 { return -1; }
    let status_line = raw[..status_end];
    let status_start = w2_http_status_code_start(status_line);
    if status_start < 0 || status_start + 3 > status_line.len { return -1; }
    if status_start + 3 < status_line.len && status_line[status_start + 3] != ' ' { return -1; }
    var code: i64 = 0;
    for index in 3 {
        let byte = status_line[status_start + index];
        if byte < '0' || byte > '9' { return -1; }
        code = code * 10 + byte - '0';
    }
    return code;
}

// ResponseHeaderValue returns the view of Response.Header.Get that Go exposes:
// Transfer-Encoding is stored separately, and Content-Length is ignored when
// transfer framing is present. Spaces and percent characters are mapped back
// from the parser-safe representation used for Go's TestInvalidHeaderResponse
// cases.
fn ResponseHeaderValue(response: const http::ClientResponse&, name: const u8[:]) -> const u8[:], bool {
    if w2_http_client_header_name_equal(name, "Transfer-Encoding") { return "", false; }
    if w2_http_client_header_name_equal(name, "Content-Length") {
        let _, has_transfer_encoding = http::header(response, "Transfer-Encoding");
        if has_transfer_encoding { return "", false; }
    }
    let normalized_name = w2_http_response_header_name_for_parser(name);
    return http::header(response, normalized_name);
}

// RedirectBehavior matches net/http's 301/302/303 method conversion and
// 307/308 method/body policy. Unlike Go's reader-backed request body, Do owns
// a buffered byte slice, so a nonempty body can always be replayed.
fn RedirectBehavior(method: const u8[:], status: i64, body_present: bool) -> const u8[:], bool, bool {
    if status == 301 || status == 302 || status == 303 {
        if method != "GET" && method != "HEAD" { return "GET", true, false; }
        return method, true, false;
    }
    if status == 307 || status == 308 { return method, true, true; }
    return method, false, false;
}

// ShouldCopySensitiveHeaders matches Go's host-domain redirect rule: an
// explicit Authorization/Cookie header may follow the same host or a
// subdomain, but not an unrelated host. The comparison ignores ports and
// ASCII case and compares supported Unicode labels after Punycode encoding.
fn ShouldCopySensitiveHeaders(initial_url: const u8[:], destination_url: const u8[:]) -> bool {
    let initial, initial_ok = http::parse_url(initial_url);
    let destination, destination_ok = http::parse_url(destination_url);
    if !initial_ok || !destination_ok { return false; }
    let initial_host = initial.host;
    let destination_host = destination.host;
    if w2_http_client_host_has_non_ascii(initial_host) {
        let ascii_initial_host = w2_http_client_idna_lookup_host(initial_host);
        if w2_http_client_host_has_non_ascii(destination_host) {
            let ascii_destination_host = w2_http_client_idna_lookup_host(destination_host);
            return w2_http_client_host_same_or_subdomain(ascii_initial_host, ascii_destination_host);
        }
        return w2_http_client_host_same_or_subdomain(ascii_initial_host, destination_host);
    }
    if w2_http_client_host_has_non_ascii(destination_host) {
        let ascii_destination_host = w2_http_client_idna_lookup_host(destination_host);
        return w2_http_client_host_same_or_subdomain(initial_host, ascii_destination_host);
    }
    return w2_http_client_host_same_or_subdomain(initial_host, destination_host);
}

fn w2_http_client_host_same_or_subdomain(initial_host: const u8[:], destination_host: const u8[:]) -> bool {
    if w2_http_client_host_exact(initial_host, destination_host) { return true; }
    let no_domain_suffix = byte_set(":%");
    if find_any(initial_host, no_domain_suffix) >= 0 || find_any(destination_host, no_domain_suffix) >= 0 {
        return false;
    }
    if destination_host.len <= initial_host.len { return false; }
    let suffix_start = destination_host.len - initial_host.len;
    if destination_host[suffix_start - 1] != '.' { return false; }
    return w2_http_client_host_exact(destination_host[suffix_start..], initial_host);
}

fn w2_http_client_host_exact(left: const u8[:], right: const u8[:]) -> bool {
    if left.len != right.len { return false; }
    for index in left.len { if left[index] != right[index] { return false; } }
    return true;
}

// RedirectReferer preserves an explicit Referer value, as net/http.Client does
// when copying the original headers. It omits a generated Referer on a secure
// to insecure redirect and strips URL userinfo from generated values.
fn RedirectReferer(
    previous_url:     const u8[:],
    destination_url:  const u8[:],
    explicit_referer: const u8[:],
) -> u8[>..], bool {
    if explicit_referer.len > 0 { return str(explicit_referer), true; }
    if starts_with(previous_url, "https://") && starts_with(destination_url, "http://") { return [], false; }
    let scheme_end = find(previous_url, "://");
    guard scheme_end > 0 else { return [], false; }
    let authority_start = scheme_end + 3;
    let rest = previous_url[authority_start..];
    let url_delimiters = byte_set("/?#");
    var authority_end = find_any(rest, url_delimiters);
    if authority_end < 0 { authority_end = rest.len; }
    var authority = rest[..authority_end];
    let userinfo_end = find(authority, "@");
    if userinfo_end >= 0 { authority = authority[userinfo_end + 1..]; }
    guard authority_start + authority_end <= previous_url.len else { return [], false; }
    return str(previous_url[..authority_start], authority, previous_url[authority_start + authority_end..]), true;
}

fn w2_http_client_location_is_relative(location: const u8[:]) -> bool {
    let colon = find(location, ":");
    if colon < 0 { return true; }
    let delimiters = byte_set("/?#");
    let first_delimiter = find_any(location, delimiters);
    return first_delimiter >= 0 && first_delimiter < colon;
}

fn w2_http_client_cookie_url(url: const u8[:], host: const u8[:], use_host: bool) -> u8[>..] {
    if !use_host || host.len == 0 { return str(url); }
    let scheme_end = find(url, "://");
    if scheme_end < 0 { return str(url); }
    let authority_start = scheme_end + 3;
    let rest = url[authority_start..];
    let delimiters = byte_set("/?#");
    var authority_end = find_any(rest, delimiters);
    if authority_end < 0 { authority_end = rest.len; }
    return str(url[..authority_start], host, rest[authority_end..]);
}

// Do sends one buffered HTTP request and follows Go's default redirect set,
// method/body rules, ten-hop limit, Referer behavior, and sensitive-header
// stripping. It derives Basic Authorization from URL userinfo when no
// non-empty explicit Authorization value is supplied; each redirect derives
// credentials from that destination URL. A 3xx response without Location is
// returned unchanged. A redirect-policy failure returns the last response plus an http::Error whose
// call is "redirect location", "redirect URL", or "redirect limit"; synthetic
// policy errors use code 22. DoWithCookieJar exposes the Jar callbacks; cookie
// storage and matching policy remain caller-owned. A Host HeaderField follows
// Go's separate Request.Host behavior across relative and absolute redirects.
// DoWithRedirectPolicy adds a CheckRedirect-style follow/stop/reject callback.
// It does not expose mutable next-request headers. Request contexts are not
// available in goose-http's blocking client; explicit and environment-selected
// proxy entry points are provided separately. Expect: 100-continue uses the
// default one-second body gate.
fn Do(
    session: http::Session&,
    method:  const u8[:],
    url:     const u8[:],
    headers: const W2Http::HeaderField[:],
    media:   const u8[:],
    body:    const u8[:],
) -> http::ClientResponse, http::Error {
    var ignored_trailers = TrailerList { .. };
    return w2_http_client_do(
        session, method, url, headers, media, body, false, 0, false, DefaultExpectContinueTimeout, false,
        ignored_trailers, [],
    ) { event, cookies => FollowRedirect() };
}

// DoWithTLSClientServerName is Do with an explicit TLS verification name for
// HTTPS targets. The URL host still selects the peer and HTTP Host value;
// server_name is used for TLS SNI and certificate verification on direct HTTPS
// requests. A redirect keeps the same override, matching a fixed
// tls.Config.ServerName. An empty value uses the URL host. Proxy-specific
// entry points still derive their TLS name from the URL host.
fn DoWithTLSClientServerName(
    session:           http::Session&,
    method:            const u8[:],
    url:               const u8[:],
    headers:           const W2Http::HeaderField[:],
    media:             const u8[:],
    body:              const u8[:],
    server_name:       const u8[:],
    client_timeout_ms: i64 = 0,
) -> http::ClientResponse, http::Error {
    var ignored_trailers = TrailerList { .. };
    return w2_http_client_do(
        session, method, url, headers, media, body, false, 0, false, DefaultExpectContinueTimeout, false,
        ignored_trailers, [], "", [], false, "", "", "", "", "", "", "", 0, client_timeout_ms, server_name,
    ) { event, cookies => FollowRedirect() };
}

// DoWithClientTimeout applies one overall timeout budget to a direct HTTP/1
// request, including connection setup, writes, response reads, and redirects.
// Timeout is in milliseconds; a nonpositive value disables the deadline. The
// Session timeout can still be shorter and will then report its own error.
// Use the proxy-specific ClientTimeout variants for tunneled requests.
fn DoWithClientTimeout(
    session:           http::Session&,
    method:            const u8[:],
    url:               const u8[:],
    headers:           const W2Http::HeaderField[:],
    media:             const u8[:],
    body:              const u8[:],
    client_timeout_ms: i64,
) -> http::ClientResponse, http::Error {
    var ignored_trailers = TrailerList { .. };
    return w2_http_client_do(
        session, method, url, headers, media, body, false, 0, false, DefaultExpectContinueTimeout, false,
        ignored_trailers, [], "", [], false, "", "", "", "", "", "", "", 0, client_timeout_ms,
    ) { event, cookies => FollowRedirect() };
}

// DoWithHTTPProxyClientTimeout applies one overall deadline to an explicit
// HTTP proxy request, including CONNECT setup, TLS, response reads, and
// redirects. Timeout is in milliseconds; a nonpositive value disables it. A
// shorter Session timeout still takes precedence.
fn DoWithHTTPProxyClientTimeout(
    session:           http::Session&,
    method:            const u8[:],
    url:               const u8[:],
    proxy_url:         const u8[:],
    headers:           const W2Http::HeaderField[:],
    media:             const u8[:],
    body:              const u8[:],
    client_timeout_ms: i64,
) -> http::ClientResponse, http::Error {
    if proxy_url.len == 0 {
        return http::ClientResponse { .. }, w2_http_client_policy_error("HTTP proxy URL");
    }
    var ignored_trailers = TrailerList { .. };
    return w2_http_client_do(
        session, method, url, headers, media, body, false, 0, false, DefaultExpectContinueTimeout, false,
        ignored_trailers, [], proxy_url, [], false,
        "", "", "", "", "", "", "", 0, client_timeout_ms,
    ) { event, cookies => FollowRedirect() };
}

// DoWithResponseHeaderTimeout applies Go Transport.ResponseHeaderTimeout to
// each HTTP/1 request. Timeout is in milliseconds; a nonpositive value
// disables the header deadline. The caller's Session timeout still bounds
// connect, write, and body-read operations.
fn DoWithResponseHeaderTimeout(
    session:                    http::Session&,
    method:                     const u8[:],
    url:                        const u8[:],
    headers:                    const W2Http::HeaderField[:],
    media:                      const u8[:],
    body:                       const u8[:],
    response_header_timeout_ms: i64,
    client_timeout_ms:          i64 = 0,
) -> http::ClientResponse, http::Error {
    var ignored_trailers = TrailerList { .. };
    return w2_http_client_do(
        session, method, url, headers, media, body, false, 0, false, DefaultExpectContinueTimeout, false,
        ignored_trailers, [], "", [], false, "", "", "", "", "", "", "", response_header_timeout_ms,
        client_timeout_ms,
    ) { event, cookies => FollowRedirect() };
}

// DoWithSOCKS5Proxy sends HTTP/1 requests through a SOCKS5 proxy. It supports
// no-authentication and URL-userinfo username/password authentication, asks
// the proxy to resolve DNS names, and verifies TLS for HTTPS targets with the
// session's TLS context. Each request opens a fresh proxy tunnel; HTTP/2 is
// not supported.
fn DoWithSOCKS5Proxy(
    session:           http::Session&,
    method:            const u8[:],
    url:               const u8[:],
    proxy_url:         const u8[:],
    headers:           const W2Http::HeaderField[:],
    media:             const u8[:],
    body:              const u8[:],
    client_timeout_ms: i64 = 0,
) -> http::ClientResponse, http::Error {
    if !w2_http_client_is_socks5_url(proxy_url) {
        return http::ClientResponse { .. }, w2_http_client_policy_error("SOCKS5 proxy URL");
    }
    var ignored_trailers = TrailerList { .. };
    return w2_http_client_do(
        session, method, url, headers, media, body, false, 0, false, DefaultExpectContinueTimeout, false,
        ignored_trailers, [], proxy_url, [], false, "", "", "", "", "", "", "", 0, client_timeout_ms,
    ) { event, cookies => FollowRedirect() };
}

// DoWithSOCKS5ProxyClientTimeout applies one overall deadline to proxy
// negotiation, the tunneled HTTP/1 request, response reads, and redirects.
// Timeout is in milliseconds; a nonpositive value disables it. A shorter
// Session timeout still takes precedence.
fn DoWithSOCKS5ProxyClientTimeout(
    session:           http::Session&,
    method:            const u8[:],
    url:               const u8[:],
    proxy_url:         const u8[:],
    headers:           const W2Http::HeaderField[:],
    media:             const u8[:],
    body:              const u8[:],
    client_timeout_ms: i64,
) -> http::ClientResponse, http::Error {
    if !w2_http_client_is_socks5_url(proxy_url) {
        return http::ClientResponse { .. }, w2_http_client_policy_error("SOCKS5 proxy URL");
    }
    var ignored_trailers = TrailerList { .. };
    return w2_http_client_do(
        session, method, url, headers, media, body, false, 0, false, DefaultExpectContinueTimeout, false,
        ignored_trailers, [], proxy_url, [], false,
        "", "", "", "", "", "", "", 0, client_timeout_ms,
    ) { event, cookies => FollowRedirect() };
}

// DoWithHTTPProxy sends HTTP targets through HTTP or HTTPS proxies using
// absolute-form request targets, and HTTPS targets through HTTP or HTTPS
// proxies with CONNECT followed by target-verified TLS. For an HTTPS proxy,
// the target TLS is nested inside the proxy TLS. Both certificates use the
// session's TLS context. Proxy-Authorization can be supplied in headers for
// HTTP requests.
fn DoWithHTTPProxy(
    session:           http::Session&,
    method:            const u8[:],
    url:               const u8[:],
    proxy_url:         const u8[:],
    headers:           const W2Http::HeaderField[:],
    media:             const u8[:],
    body:              const u8[:],
    client_timeout_ms: i64 = 0,
) -> http::ClientResponse, http::Error {
    return DoWithHTTPProxyConnectHeaders(session, method, url, proxy_url, [], headers, media, body, client_timeout_ms);
}

// DoWithHTTPProxyMaxResponseHeaderBytes applies the response-header limit to
// both the HTTPS CONNECT response and the tunneled origin response. A zero or
// negative limit uses net/http's 10 MiB default.
fn DoWithHTTPProxyMaxResponseHeaderBytes(
    session:                   http::Session&,
    method:                    const u8[:],
    url:                       const u8[:],
    proxy_url:                 const u8[:],
    headers:                   const W2Http::HeaderField[:],
    media:                     const u8[:],
    body:                      const u8[:],
    max_response_header_bytes: i64,
    client_timeout_ms:         i64 = 0,
) -> http::ClientResponse, http::Error {
    if proxy_url.len == 0 {
        return http::ClientResponse { .. }, w2_http_client_policy_error("HTTP proxy URL");
    }
    var ignored_trailers = TrailerList { .. };
    return w2_http_client_do(
        session, method, url, headers, media, body, false, max_response_header_bytes, false,
        DefaultExpectContinueTimeout, false, ignored_trailers, [], proxy_url, [], false,
        "", "", "", "", "", "", "", 0, client_timeout_ms,
    ) { event, cookies => FollowRedirect() };
}

// DoWithHTTPProxyConnectHeaders adds validated fields to HTTPS CONNECT
// requests, matching Transport.ProxyConnectHeader. The headers are not added
// to the tunneled origin request. HTTP targets continue to use absolute-form
// requests and do not send these CONNECT-only fields.
fn DoWithHTTPProxyConnectHeaders(
    session:           http::Session&,
    method:            const u8[:],
    url:               const u8[:],
    proxy_url:         const u8[:],
    connect_headers:   const W2Http::HeaderField[:],
    headers:           const W2Http::HeaderField[:],
    media:             const u8[:],
    body:              const u8[:],
    client_timeout_ms: i64 = 0,
) -> http::ClientResponse, http::Error {
    if proxy_url.len == 0 {
        return http::ClientResponse { .. }, w2_http_client_policy_error("HTTP proxy URL");
    }
    var ignored_trailers = TrailerList { .. };
    return w2_http_client_do(
        session, method, url, headers, media, body, false, 0, false, DefaultExpectContinueTimeout, false,
        ignored_trailers, [], proxy_url, connect_headers, false,
        "", "", "", "", "", "", "", 0, client_timeout_ms,
    ) { event, cookies => FollowRedirect() };
}

// DoWithHTTPProxyGetConnectHeaders builds HTTPS CONNECT headers from the
// proxy URL and target authority, like Transport.GetProxyConnectHeader. The
// callback overrides connect_headers, receives no request context, and runs
// before dialing. To avoid reusing target-specific headers after redirects,
// this adapter returns the first redirect response without following it.
fn DoWithHTTPProxyGetConnectHeaders<GetHeaders: fn(
    const u8[:], const u8[:], W2Http::HeaderField[>..]&,
) -> bool>(
    session:           http::Session&,
    method:            const u8[:],
    url:               const u8[:],
    proxy_url:         const u8[:],
    connect_headers:   const W2Http::HeaderField[:],
    headers:           const W2Http::HeaderField[:],
    media:             const u8[:],
    body:              const u8[:],
    client_timeout_ms: i64 = 0,
) -> http::ClientResponse, http::Error {
    if proxy_url.len == 0 {
        return http::ClientResponse { .. }, w2_http_client_policy_error("HTTP proxy URL");
    }
    var normalized_target_url: u8[>..] = [];
    var ignored_target_auth:   u8[>..] = [];
    if !w2_http_client_prepare_url_userinfo(url, normalized_target_url, ignored_target_auth) {
        return http::ClientResponse { .. }, w2_http_client_policy_error("url");
    }
    let target, target_ok = http::parse_url(normalized_target_url);
    if !target_ok { return http::ClientResponse { .. }, w2_http_client_policy_error("url"); }
    if !target.secure {
        return DoWithHTTPProxy(session, method, url, proxy_url, headers, media, body, client_timeout_ms);
    }
    var normalized_proxy_url: u8[>..] = [];
    var ignored_proxy_auth:   u8[>..] = [];
    if !w2_http_client_prepare_url_userinfo(proxy_url, normalized_proxy_url, ignored_proxy_auth) {
        return http::ClientResponse { .. }, w2_http_client_policy_error("HTTP proxy URL");
    }
    let proxy, proxy_ok = http::parse_url(normalized_proxy_url);
    if !proxy_ok || proxy.target != "/" {
        return http::ClientResponse { .. }, w2_http_client_policy_error("HTTP proxy URL");
    }
    var dynamic_headers: W2Http::HeaderField[>..] = [];
    let authority = w2_http_client_proxy_connect_authority(target);
    if !GetHeaders(proxy_url, authority, dynamic_headers) {
        return http::ClientResponse { .. }, w2_http_client_policy_error("proxy CONNECT header callback");
    }
    var ignored_trailers = TrailerList { .. };
    return w2_http_client_do(
        session, method, url, headers, media, body, false, 0, true, DefaultExpectContinueTimeout, false,
        ignored_trailers, [], proxy_url, dynamic_headers, false,
        "", "", "", "", "", "", "", 0, client_timeout_ms,
    ) { event, cookies =>
        if event.Kind == ClientCallbackKind.Redirect { UseLastRedirectResponse() } else { FollowRedirect() }
    };
}

// DoWithHTTPProxyOnConnectResponse exposes the parsed status and raw headers
// from every HTTPS CONNECT response before the tunnel status is validated.
// Returning an error closes the proxy connection and aborts the request.
fn DoWithHTTPProxyOnConnectResponse<OnConnectResponse: fn(ProxyConnectResponseEvent) -> http::Error>(
    session:           http::Session&,
    method:            const u8[:],
    url:               const u8[:],
    proxy_url:         const u8[:],
    connect_headers:   const W2Http::HeaderField[:],
    headers:           const W2Http::HeaderField[:],
    media:             const u8[:],
    body:              const u8[:],
    client_timeout_ms: i64 = 0,
) -> http::ClientResponse, http::Error {
    if proxy_url.len == 0 {
        return http::ClientResponse { .. }, w2_http_client_policy_error("HTTP proxy URL");
    }
    var ignored_trailers = TrailerList { .. };
    return w2_http_client_do(
        session, method, url, headers, media, body, false, 0, true, DefaultExpectContinueTimeout, false,
        ignored_trailers, [], proxy_url, connect_headers, false,
        "", "", "", "", "", "", "", 0, client_timeout_ms,
    ) { event, cookies =>
        if event.Kind == ClientCallbackKind.ProxyConnectResponse {
            let callback_error = OnConnectResponse(event.ProxyConnect);
            if callback_error.code != 0 {
                RejectRedirect(
                    if callback_error.call.len > 0 { callback_error.call } else { "proxy CONNECT response callback" },
                )
            } else {
                FollowRedirect()
            }
        } else {
            FollowRedirect()
        }
    };
}

// DoWithTrailers follows Do's default redirect behavior and returns the final
// response's chunked trailer fields in owned storage separate from its headers.
fn DoWithTrailers(
    session:           http::Session&,
    method:            const u8[:],
    url:               const u8[:],
    headers:           const W2Http::HeaderField[:],
    media:             const u8[:],
    body:              const u8[:],
    trailers:          TrailerList&,
    client_timeout_ms: i64 = 0,
) -> http::ClientResponse, http::Error {
    w2_http_client_clear_trailers(trailers);
    return w2_http_client_do(
        session, method, url, headers, media, body, false, 0, false, DefaultExpectContinueTimeout, false,
        trailers, [], "", [], false, "", "", "", "", "", "", "", 0, client_timeout_ms,
    ) { event, cookies => FollowRedirect() };
}

// DoWithRequestTrailers sends a buffered body as one chunked request and emits
// the declared request trailer fields after the terminating chunk. Trailer
// names and values are validated before opening a connection. Values are
// already final because this API does not stream request bodies.
fn DoWithRequestTrailers(
    session:           http::Session&,
    method:            const u8[:],
    url:               const u8[:],
    headers:           const W2Http::HeaderField[:],
    media:             const u8[:],
    body:              const u8[:],
    request_trailers:  const W2Http::HeaderField[:],
    client_timeout_ms: i64 = 0,
) -> http::ClientResponse, http::Error {
    var ignored_trailers = TrailerList { .. };
    return w2_http_client_do(
        session, method, url, headers, media, body, false, 0, false, DefaultExpectContinueTimeout, false,
        ignored_trailers, request_trailers, "", [], false, "", "", "", "", "", "", "", 0,
        client_timeout_ms,
    ) { event, cookies => FollowRedirect() };
}

// DoWithExpectContinueTimeout follows Go's HTTP/1 Expect: 100-continue body
// gate. Timeout is in milliseconds; a nonpositive value sends the body with
// the headers without waiting. A caller-provided Session still bounds each
// connect/send/read operation independently.
fn DoWithExpectContinueTimeout(
    session:                 http::Session&,
    method:                  const u8[:],
    url:                     const u8[:],
    headers:                 const W2Http::HeaderField[:],
    media:                   const u8[:],
    body:                    const u8[:],
    expect_continue_timeout: i64,
    client_timeout_ms:       i64 = 0,
) -> http::ClientResponse, http::Error {
    var ignored_trailers = TrailerList { .. };
    return w2_http_client_do(
        session, method, url, headers, media, body, false, 0, false, expect_continue_timeout, false,
        ignored_trailers, [], "", [], false, "", "", "", "", "", "", "", 0, client_timeout_ms,
    ) { event, cookies => FollowRedirect() };
}

// DoWithMaxResponseHeaderBytes applies Go Transport.MaxResponseHeaderBytes
// semantics to the accumulated HTTP/1 response headers. A nonpositive limit
// uses net/http's 10 MiB default. Interim 1xx headers count toward the limit.
fn DoWithMaxResponseHeaderBytes(
    session:                   http::Session&,
    method:                    const u8[:],
    url:                       const u8[:],
    headers:                   const W2Http::HeaderField[:],
    media:                     const u8[:],
    body:                      const u8[:],
    max_response_header_bytes: i64,
    client_timeout_ms:         i64 = 0,
) -> http::ClientResponse, http::Error {
    var ignored_trailers = TrailerList { .. };
    return w2_http_client_do(
        session, method, url, headers, media, body, false, max_response_header_bytes, false,
        DefaultExpectContinueTimeout, false, ignored_trailers, [], "", [], false,
        "", "", "", "", "", "", "", 0, client_timeout_ms,
    ) { event, cookies => FollowRedirect() };
}

// DoWithRedirectPolicy follows Go Client.CheckRedirect's follow, stop, and
// error outcomes for the default redirectable status codes. The event exposes
// current/next URL and method, status, and request-chain counts. A rejection
// returns the current buffered response with an http::Error; choosing the
// response leaves its body available because goose-http buffers exchanges.
fn DoWithRedirectPolicy<Redirect: fn(RedirectEvent) -> RedirectDecision>(
    session:           http::Session&,
    method:            const u8[:],
    url:               const u8[:],
    headers:           const W2Http::HeaderField[:],
    media:             const u8[:],
    body:              const u8[:],
    client_timeout_ms: i64 = 0,
) -> http::ClientResponse, http::Error {
    var ignored_trailers = TrailerList { .. };
    return w2_http_client_do(
        session, method, url, headers, media, body, false, 0, true, DefaultExpectContinueTimeout, false,
        ignored_trailers, [], "", [], false, "", "", "", "", "", "", "", 0, client_timeout_ms,
    ) { event, cookies =>
        var decision = FollowRedirect();
        if event.Kind == ClientCallbackKind.Redirect { decision = Redirect(event.Redirect); }
        decision
    };
}

// InformationalHeaderValue returns one case-insensitive field value from the
// raw header lines supplied to DoWithGot1xxResponse. Duplicate field lines
// return the first value, matching Go Header.Get.
fn InformationalHeaderValue(raw_headers: const u8[:], name: const u8[:]) -> const u8[:], bool {
    var line_start = 0;
    while line_start < raw_headers.len {
        let relative_end = find(raw_headers[line_start..], "\r\n");
        let line_end = if relative_end < 0 { raw_headers.len } else { line_start + relative_end };
        let line = raw_headers[line_start..line_end];
        let colon = find(line, ":");
        if colon > 0 && w2_http_client_header_name_equal(line[..colon], name) {
            return w2_http_client_trim_ows(line[colon + 1..]), true;
        }
        if relative_end < 0 { break; }
        line_start = line_end + 2;
    }
    return "", false;
}

// ProxyConnectResponseHeaderValue finds a case-insensitive field in a
// ProxyConnectResponseEvent's raw header lines.
fn ProxyConnectResponseHeaderValue(event: ProxyConnectResponseEvent, name: const u8[:]) -> const u8[:], bool {
    return InformationalHeaderValue(event.RawHeaders, name);
}

// DoWithGot1xxResponse invokes the callback for every informational HTTP/1.x
// response except terminal 101. The callback receives the status and raw
// CRLF-separated header lines; use InformationalHeaderValue for case-insensitive
// lookup. A nonzero callback error aborts the exchange. Observed 1xx blocks
// reset the byte limit as Go's Transport does.
fn DoWithGot1xxResponse<Got1xx: fn(i64, const u8[:]) -> http::Error>(
    session:                   http::Session&,
    method:                    const u8[:],
    url:                       const u8[:],
    headers:                   const W2Http::HeaderField[:],
    media:                     const u8[:],
    body:                      const u8[:],
    max_response_header_bytes: i64,
    client_timeout_ms:         i64 = 0,
) -> http::ClientResponse, http::Error {
    var ignored_trailers = TrailerList { .. };
    return w2_http_client_do(
        session, method, url, headers, media, body, false, max_response_header_bytes, false,
        DefaultExpectContinueTimeout, true, ignored_trailers, [], "", [], false,
        "", "", "", "", "", "", "", 0, client_timeout_ms,
    ) { event, cookies =>
        var decision = FollowRedirect();
        if event.Kind == ClientCallbackKind.Informational {
            let callback_error = Got1xx(event.InformationalCode, event.Cookie.URL);
            if callback_error.code != 0 {
                decision = RejectRedirect(
                    if callback_error.call.len > 0 { callback_error.call } else { "informational response callback" },
                );
            }
        }
        decision
    };
}

// CloseIdleConnections closes the currently idle socket held by this session.
// A subsequent Do call opens a fresh connection. The Goose session owns one
// connection rather than Go Transport's pooled set of connections.
fn CloseIdleConnections(session: http::Session&) {
    http::hangup(session);
}

// DoWithCookieJar adds Go net/http Client.Jar callback points to Do's buffered
// client. On request events, append name/value/quoted triples to the callback's
// cookie output for that effective URL. On response events, process the valid
// Set-Cookie lines and leave the output empty. The caller owns cookie storage
// and policy.
fn DoWithCookieJar<Jar: fn(CookieJarEvent, const u8[:][>..]&)>(
    session:           http::Session&,
    method:            const u8[:],
    url:               const u8[:],
    headers:           const W2Http::HeaderField[:],
    media:             const u8[:],
    body:              const u8[:],
    client_timeout_ms: i64 = 0,
) -> http::ClientResponse, http::Error {
    var ignored_trailers = TrailerList { .. };
    return w2_http_client_do(
        session, method, url, headers, media, body, true, 0, false, DefaultExpectContinueTimeout,
        false, ignored_trailers, [], "", [], false,
        "", "", "", "", "", "", "", 0, client_timeout_ms,
    ) { event, cookies =>
        if event.Kind == ClientCallbackKind.Cookie { Jar(event.Cookie, cookies); }
        FollowRedirect()
    };
}

// DoWithOwnedCookieJar applies response cookies to the supplied owned jar
// before following redirects, then selects cookies for each next request. It
// copies request fields into owned storage so the jar can be safely mutated.
fn DoWithOwnedCookieJar(
    session:           http::Session&,
    jar:               W2HttpCookieJar::CookieJar&,
    method:            const u8[:],
    url:               const u8[:],
    headers:           const W2Http::HeaderField[:],
    media:             const u8[:],
    body:              const u8[:],
    client_timeout_ms: i64 = 0,
) -> http::ClientResponse, http::Error {
    var ignored_trailers = TrailerList { .. };
    let owned_method = str(method);
    let owned_url = str(url);
    let owned_media = str(media);
    let owned_body = str(body);
    var owned_headers = OwnedHeaderFields { .. };
    w2_http_client_copy_header_fields(headers, owned_headers);
    var empty_request_trailers: W2Http::HeaderField[>..] = [];
    var empty_proxy_headers:    W2Http::HeaderField[>..] = [];
    return w2_http_client_do_core(
        session, owned_method, owned_url, owned_headers.Fields, owned_media, owned_body, true, 0,
        false, DefaultExpectContinueTimeout, false, ignored_trailers, empty_request_trailers,
        true, jar, "", empty_proxy_headers, false,
        "", "", "", "", "", "", "", 0, client_timeout_ms, "",
    ) { event, cookies => FollowRedirect() };
}

fn w2_http_client_copy_header_fields(source: const W2Http::HeaderField[:], owned: OwnedHeaderFields&) {
    var name_offsets:  i64[>..] = [];
    var name_lengths:  i64[>..] = [];
    var value_offsets: i64[>..] = [];
    var value_lengths: i64[>..] = [];
    for field in source {
        name_offsets.push(owned.Data.len);
        name_lengths.push(field.Name.len);
        owned.Data.append(field.Name);
        owned.Data.push(0);
        value_offsets.push(owned.Data.len);
        value_lengths.push(field.Value.len);
        owned.Data.append(field.Value);
        owned.Data.push(0);
    }
    for index in source.len {
        owned.Fields.push(W2Http::HeaderField {
            Name:     owned.Data[name_offsets[index]..name_offsets[index] + name_lengths[index]],
            Value:    owned.Data[value_offsets[index]..value_offsets[index] + value_lengths[index]],
            HasValue: source[index].HasValue,
        });
    }
}

fn w2_http_client_do<Callback: fn(ClientCallbackEvent, const u8[:][>..]&) -> RedirectDecision>(
    session:                    http::Session&,
    method:                     const u8[:],
    url:                        const u8[:],
    headers:                    const W2Http::HeaderField[:],
    media:                      const u8[:],
    body:                       const u8[:],
    cookie_jar_enabled:         bool,
    max_response_header_bytes:  i64,
    redirect_policy_enabled:    bool,
    expect_continue_timeout:    i64,
    deliver_1xx:                bool,
    trailers:                   TrailerList&,
    request_trailers:           const W2Http::HeaderField[:],
    proxy_url:                  const u8[:]                  = "",
    proxy_connect_headers:      const W2Http::HeaderField[:] = [],
    use_environment_proxy:      bool                         = false,
    http_proxy_upper:           const u8[:]                  = "",
    http_proxy_lower:           const u8[:]                  = "",
    https_proxy_upper:          const u8[:]                  = "",
    https_proxy_lower:          const u8[:]                  = "",
    no_proxy_upper:             const u8[:]                  = "",
    no_proxy_lower:             const u8[:]                  = "",
    request_method_env:         const u8[:]                  = "",
    response_header_timeout_ms: i64                          = 0,
    client_timeout_ms:          i64                          = 0,
    tls_server_name:            const u8[:]                  = "",
) -> http::ClientResponse, http::Error {
    var unused_cookie_jar = W2HttpCookieJar::CookieJar { .. };
    return w2_http_client_do_core(
        session, method, url, headers, media, body, cookie_jar_enabled, max_response_header_bytes,
        redirect_policy_enabled, expect_continue_timeout, deliver_1xx, trailers, request_trailers,
        false, unused_cookie_jar, proxy_url, proxy_connect_headers, use_environment_proxy, http_proxy_upper, http_proxy_lower,
        https_proxy_upper, https_proxy_lower, no_proxy_upper, no_proxy_lower, request_method_env,
        response_header_timeout_ms, client_timeout_ms, tls_server_name,
    ) { event, cookies => Callback(event, cookies) };
}

fn w2_http_client_do_core<Callback: fn(ClientCallbackEvent, const u8[:][>..]&) -> RedirectDecision>(
    session:                    http::Session&,
    method:                     const u8[:],
    url:                        const u8[:],
    headers:                    const W2Http::HeaderField[:],
    media:                      const u8[:],
    body:                       const u8[:],
    cookie_jar_enabled:         bool,
    max_response_header_bytes:  i64,
    redirect_policy_enabled:    bool,
    expect_continue_timeout:    i64,
    deliver_1xx:                bool,
    trailers:                   TrailerList&,
    request_trailers:           const W2Http::HeaderField[:],
    owned_cookie_jar_enabled:   bool,
    owned_cookie_jar:           W2HttpCookieJar::CookieJar&,
    proxy_url:                  const u8[:]                  = "",
    proxy_connect_headers:      const W2Http::HeaderField[:] = [],
    use_environment_proxy:      bool                         = false,
    http_proxy_upper:           const u8[:]                  = "",
    http_proxy_lower:           const u8[:]                  = "",
    https_proxy_upper:          const u8[:]                  = "",
    https_proxy_lower:          const u8[:]                  = "",
    no_proxy_upper:             const u8[:]                  = "",
    no_proxy_lower:             const u8[:]                  = "",
    request_method_env:         const u8[:]                  = "",
    response_header_timeout_ms: i64                          = 0,
    client_timeout_ms:          i64                          = 0,
    tls_server_name:            const u8[:]                  = "",
) -> http::ClientResponse, http::Error {
    var current_url:    u8[>..] = str(url);
    var current_method: u8[>..] = str(if method.len == 0 { "GET" } else { method });
    if !w2_http_client_valid_method(current_method) {
        return http::ClientResponse { .. }, w2_http_client_policy_error("method");
    }
    var include_body = true;
    var redirects = 0;
    var strip_sensitive_headers = false;
    var first_request = true;
    var referer: u8[>..] = [];
    var has_referer = false;
    var client_deadline_ms = 0;
    if client_timeout_ms > 0 { client_deadline_ms = http::net_clock_ms() + client_timeout_ms; }
    let requested_host, has_requested_host = w2_http_client_header(headers, "Host");
    let host_override: const u8[:] = if has_requested_host { requested_host } else { "" };
    var send_host_override = host_override.len > 0;
    var explicit_cookie_pairs: const u8[:][>..] = [];
    if cookie_jar_enabled { explicit_cookie_pairs = w2_http_client_explicit_cookie_pairs(headers); }
    var removed_explicit_cookie_flags: bool[>..] = [];
    for _ in explicit_cookie_pairs.len { removed_explicit_cookie_flags.push(false); }
    var explicit_cookie_override: u8[>..] = [];
    var has_explicit_cookie_override = false;

    loop {
        var normalized_current_url:  u8[>..] = [];
        var generated_authorization: u8[>..] = [];
        let explicit_authorization, has_explicit_authorization = w2_http_client_header(headers, "Authorization");
        if !has_explicit_authorization || explicit_authorization.len == 0 || strip_sensitive_headers {
            if !w2_http_client_prepare_url_userinfo(current_url, normalized_current_url, generated_authorization) {
                return http::ClientResponse { .. }, w2_http_client_policy_error("url");
            }
        }
        let jar_url = w2_http_client_cookie_url(current_url, host_override, send_host_override);
        var jar_cookies: const u8[:][>..] = [];
        if cookie_jar_enabled {
            if owned_cookie_jar_enabled {
                W2HttpCookieJar::Cookies(owned_cookie_jar, jar_url, jar_cookies);
            } else {
                let jar_request = CookieJarEvent {
                    URL: jar_url, IsResponse: false, SetCookieLines: w2_http_client_empty_cookies(),
                };
                let callback_event = w2_http_client_cookie_callback_event(copy(jar_request));
                let ignored_decision = Callback(callback_event, jar_cookies);
            }
        }
        // The jar callback may return borrowed views into its store. The next
        // response callback can mutate that store, so detach cookie values
        // before the request and response callbacks cross that boundary.
        var jar_cookie_storage: u8[>..]  = [];
        var jar_cookie_offsets: i64[>..] = [];
        var jar_cookie_lengths: i64[>..] = [];
        for cookie in jar_cookies {
            jar_cookie_offsets.push(jar_cookie_storage.len);
            jar_cookie_lengths.push(cookie.len);
            jar_cookie_storage.append(cookie);
        }
        var request_jar_cookies: const u8[:][>..] = [];
        for cookie_index in jar_cookie_offsets.len {
            let start = jar_cookie_offsets[cookie_index];
            request_jar_cookies.push(
                jar_cookie_storage[start..start + jar_cookie_lengths[cookie_index]],
            );
        }
        jar_cookies.resize(0, "");
        var active_proxy_url: u8[>..] = str(proxy_url);
        if use_environment_proxy {
            let selected_proxy_url, proxy_error = ProxyFromEnvironmentValues(
                current_url, http_proxy_upper, http_proxy_lower, https_proxy_upper, https_proxy_lower,
                no_proxy_upper, no_proxy_lower, request_method_env,
            );
            if proxy_error.code != 0 { return http::ClientResponse { .. }, proxy_error; }
            active_proxy_url = str(selected_proxy_url);
        }
        let response, request_error = w2_http_client_send(
            session,
            current_method,
            current_url,
            headers,
            generated_authorization,
            media,
            body,
            include_body,
            strip_sensitive_headers,
            request_jar_cookies,
            explicit_cookie_override,
            has_explicit_cookie_override,
            host_override,
            send_host_override,
            !first_request,
            referer,
            has_referer,
            max_response_header_bytes,
            expect_continue_timeout,
            response_header_timeout_ms,
            deliver_1xx,
            trailers,
            request_trailers,
            active_proxy_url,
            proxy_connect_headers,
            client_deadline_ms,
            tls_server_name,
        ) { event, cookies => Callback(event, cookies) };
        if request_error.code != 0 { return response, request_error; }

        if cookie_jar_enabled {
            let response_cookie_lines = ResponseCookieLines(response);
            if response_cookie_lines.len > 0 {
                if owned_cookie_jar_enabled {
                    W2HttpCookieJar::SetCookies(owned_cookie_jar, jar_url, response_cookie_lines);
                } else {
                    let jar_response = CookieJarEvent {
                        URL: jar_url, IsResponse: true, SetCookieLines: copy(response_cookie_lines),
                    };
                    var ignored_cookies: const u8[:][>..] = [];
                    let callback_event = w2_http_client_cookie_callback_event(copy(jar_response));
                    let ignored_decision = Callback(callback_event, ignored_cookies);
                }

                let changed = w2_http_client_remove_explicit_cookie_pairs(
                    explicit_cookie_pairs, removed_explicit_cookie_flags, response_cookie_lines,
                );
                if changed {
                    explicit_cookie_override = w2_http_client_join_explicit_cookie_pairs(
                        explicit_cookie_pairs, removed_explicit_cookie_flags,
                    );
                    has_explicit_cookie_override = true;
                }
            }
        }

        let next_method, follow, replay_body = RedirectBehavior(current_method, response.status, include_body && body.len > 0);
        if !follow { return response, w2_http_client_no_error(); }
        let location, has_location = http::header(response, "Location");
        if !has_location || location.len == 0 { return response, w2_http_client_no_error(); }

        let next_url, location_error = W2Http::ResponseLocation(location, current_url);
        if location_error == 1 { return response, w2_http_client_no_error(); }
        if location_error != 0 { return response, w2_http_client_policy_error("redirect location"); }
        var normalized_next_url: u8[>..] = [];
        var ignored_next_auth:   u8[>..] = [];
        if !w2_http_client_prepare_url_userinfo(next_url, normalized_next_url, ignored_next_auth) {
            return response, w2_http_client_policy_error("redirect URL");
        }
        let _, next_url_ok = http::parse_url(normalized_next_url);
        if !next_url_ok { return response, w2_http_client_policy_error("redirect URL"); }
        if !redirect_policy_enabled && redirects >= MaxRedirects {
            return response, w2_http_client_policy_error("redirect limit");
        }
        if redirect_policy_enabled {
            let redirect_event = RedirectEvent {
                FromURL:       current_url,
                ToURL:         next_url,
                FromMethod:    current_method,
                ToMethod:      next_method,
                Status:        response.status,
                RedirectCount: redirects,
                ViaCount:      redirects + 1,
            };
            var ignored_cookies: const u8[:][>..] = [];
            let decision = Callback(w2_http_client_redirect_callback_event(redirect_event), ignored_cookies);
            if decision.Action == RedirectAction.UseResponse { return response, w2_http_client_no_error(); }
            if decision.Action == RedirectAction.Reject {
                return response, w2_http_client_policy_error(if decision.Error.len > 0 { decision.Error } else { "redirect rejected" });
            }
            if decision.Action != RedirectAction.Follow {
                return response, w2_http_client_policy_error("invalid redirect decision");
            }
        }
        if !ShouldCopySensitiveHeaders(url, next_url) { strip_sensitive_headers = true; }

        redirects++;

        let explicit_referer, _ = w2_http_client_header(headers, "Referer");
        let next_referer, next_has_referer = RedirectReferer(current_url, next_url, explicit_referer);
        if starts_with(current_url, "https://") && starts_with(next_url, "http://") && explicit_referer.len == 0 {
            has_referer = false;
            referer = [];
        } else {
            referer = copy(next_referer);
            has_referer = next_has_referer;
        }

        current_url = str(next_url);
        send_host_override = host_override.len > 0 && w2_http_client_location_is_relative(location);
        let next_method_copy = str(next_method);
        current_method = copy(next_method_copy);
        include_body = include_body && replay_body;
        first_request = false;
    }
    return http::ClientResponse { .. }, w2_http_client_policy_error("unreachable");
}

fn w2_http_client_preferred_environment_value(upper: const u8[:], lower: const u8[:]) -> const u8[:] {
    return if upper.len > 0 { upper } else { lower };
}

fn w2_http_client_normalize_environment_proxy(raw: const u8[:], normalized: u8[>..]&) -> bool {
    normalized = [];
    // Go's httpproxy parser retries this malformed scheme prefix as an http URL.
    if starts_with(raw, "://") {
        normalized.append("http://");
        normalized.append(raw);
        return true;
    }
    if find(raw, "://") < 0 { normalized.append("http://"); }
    normalized.append(raw);

    var url_for_validation: u8[>..] = [];
    if w2_http_client_is_socks5_url(normalized) {
        if !w2_http_client_normalize_socks5_url(normalized, url_for_validation) { return false; }
    } else {
        url_for_validation = str(normalized);
    }
    var validation_url:        u8[>..] = [];
    var ignored_authorization: u8[>..] = [];
    if !w2_http_client_prepare_url_userinfo(url_for_validation, validation_url, ignored_authorization) {
        return false;
    }
    let parsed, valid = http::parse_url(validation_url);
    return valid && parsed.host.len > 0;
}

fn w2_http_client_proxy_environment_bypass(host: const u8[:], port: i64, no_proxy: const u8[:]) -> bool {
    if w2_http_client_host_equal(host, "localhost") || w2_http_client_host_equal(host, "::1") ||
        w2_http_client_ipv4_loopback(host) {
        return true;
    }

    var canonical_host: u8[>..] = str(host);
    if w2_http_client_host_has_non_ascii(host) {
        let ascii_host = w2_http_client_idna_lookup_host(host);
        canonical_host = str(ascii_host);
    }
    var request_port: u8[>..] = [];
    format(request_port, port);

    let entries = S::Split(no_proxy, ",");
    for entry in entries {
        var start = 0;
        var end = entry.len;
        while start < end && (entry[start] == ' ' || entry[start] == '\t') { start++; }
        while end > start && (entry[end - 1] == ' ' || entry[end - 1] == '\t') { end--; }
        if start == end { continue; }
        var pattern = entry[start..end];
        if pattern == "*" { return true; }

        let slash = find(pattern, "/");
        if slash >= 0 {
            let address, address_valid = w2_http_client_parse_ipv4(canonical_host);
            let network, network_valid = w2_http_client_parse_ipv4(pattern[..slash]);
            let prefix_text = pattern[slash + 1..];
            var prefix_valid = prefix_text.len > 0;
            var prefix = 0;
            for byte in prefix_text {
                if byte < '0' || byte > '9' { prefix_valid = false; continue; }
                prefix = prefix * 10 + (byte - '0');
                if prefix > 128 { prefix_valid = false; break; }
            }
            if address_valid && network_valid && prefix_valid && prefix <= 32 {
                if prefix == 0 { return true; }
                if (address >> (32 - prefix)) == (network >> (32 - prefix)) { return true; }
            }
            if prefix_valid && prefix <= 128 &&
                w2_http_client_ipv6_cidr_contains(canonical_host, pattern[..slash], prefix) {
                return true;
            }
            continue;
        }

        var pattern_port: u8[>..] = [];
        if starts_with(pattern, "[") {
            let close = find(pattern, "]");
            if close >= 0 {
                if close + 1 < pattern.len && pattern[close + 1] == ':' {
                    pattern_port.append(pattern[close + 2..]);
                }
                pattern = pattern[1..close];
            }
        } else {
            let colon = find(pattern, ":");
            if colon >= 0 && find(pattern[colon + 1..], ":") < 0 {
                pattern_port.append(pattern[colon + 1..]);
                pattern = pattern[..colon];
            }
        }
        if pattern_port.len > 0 && pattern_port != request_port { continue; }

        if starts_with(pattern, "*.") { pattern = pattern[1..]; }
        if starts_with(pattern, ".") {
            let raw_suffix = pattern[1..];
            var canonical_suffix: u8[>..] = str(".", raw_suffix);
            if w2_http_client_host_has_non_ascii(raw_suffix) {
                let ascii_suffix = w2_http_client_idna_lookup_host(raw_suffix);
                canonical_suffix = str(".", ascii_suffix);
            }
            if canonical_host.len > canonical_suffix.len &&
                w2_http_client_host_equal(canonical_host[canonical_host.len - canonical_suffix.len..], canonical_suffix) {
                return true;
            }
            continue;
        }
        var canonical_pattern: u8[>..] = str(pattern);
        if w2_http_client_host_has_non_ascii(pattern) {
            let ascii_pattern = w2_http_client_idna_lookup_host(pattern);
            canonical_pattern = str(ascii_pattern);
        }
        if w2_http_client_host_equal(canonical_host, canonical_pattern) { return true; }
        let suffix = str(".", canonical_pattern);
        if canonical_host.len > suffix.len &&
            w2_http_client_host_equal(canonical_host[canonical_host.len - suffix.len..], suffix) {
            return true;
        }
    }
    return false;
}

fn w2_http_client_ipv4_loopback(host: const u8[:]) -> bool {
    let address, valid = w2_http_client_parse_ipv4(host);
    return valid && (address >> 24) == 127;
}

fn w2_http_client_parse_ipv4(host: const u8[:]) -> i64, bool {
    let octets = S::Split(host, ".");
    if octets.len != 4 { return 0, false; }
    var address: i64 = 0;
    for index in octets.len {
        let octet = octets[index];
        if octet.len == 0 { return 0, false; }
        if octet.len > 1 && octet[0] == '0' { return 0, false; }
        var value = 0;
        for byte in octet {
            if byte < '0' || byte > '9' { return 0, false; }
            value = value * 10 + (byte - '0');
            if value > 255 { return 0, false; }
        }
        address = (address << 8) | value;
    }
    return address, true;
}

fn w2_http_client_ipv6_cidr_contains(host: const u8[:], network: const u8[:], prefix: i64) -> bool {
    var address_groups: i64[8] = [0; 8];
    var network_groups: i64[8] = [0; 8];
    if !w2_http_client_parse_ipv6(host, address_groups) || !w2_http_client_parse_ipv6(network, network_groups) {
        return false;
    }
    for index in 8 {
        let remaining_bits = prefix - index * 16;
        if remaining_bits >= 16 {
            if address_groups[index] != network_groups[index] { return false; }
            continue;
        }
        if remaining_bits <= 0 { return true; }
        let mask = 65535 - ((1 << (16 - remaining_bits)) - 1);
        return (address_groups[index] & mask) == (network_groups[index] & mask);
    }
    return true;
}

fn w2_http_client_parse_ipv6(host: const u8[:], groups: i64[8]&) -> bool {
    groups = [0; 8];
    if host.len == 0 || find(host, "%") >= 0 { return false; }
    let compression = find(host, "::");
    if compression < 0 {
        let parsed, count, valid = w2_http_client_parse_ipv6_side(host);
        if !valid || count != 8 { return false; }
        for index in 8 { groups[index] = parsed[index]; }
        return true;
    }
    if find(host[compression + 2..], "::") >= 0 { return false; }
    let left, left_count, left_valid = w2_http_client_parse_ipv6_side(host[..compression]);
    let right, right_count, right_valid = w2_http_client_parse_ipv6_side(host[compression + 2..]);
    if !left_valid || !right_valid || left_count + right_count >= 8 { return false; }
    for index in left_count { groups[index] = left[index]; }
    let right_start = 8 - right_count;
    for index in right_count { groups[right_start + index] = right[index]; }
    return true;
}

fn w2_http_client_parse_ipv6_side(side: const u8[:]) -> i64[8], i64, bool {
    var groups: i64[8] = [0; 8];
    if side.len == 0 { return groups, 0, true; }
    let components = S::Split(side, ":");
    var count = 0;
    for component_index in components.len {
        let component = components[component_index];
        if component.len == 0 { return groups, count, false; }
        if find(component, ".") >= 0 {
            if component_index != components.len - 1 || count > 6 { return groups, count, false; }
            let address, valid = w2_http_client_parse_ipv4(component);
            if !valid { return groups, count, false; }
            groups[count] = (address >> 16) & 65535;
            groups[count + 1] = address & 65535;
            count += 2;
            continue;
        }
        if component.len > 4 || count >= 8 { return groups, count, false; }
        var value = 0;
        for byte in component {
            var digit = -1;
            if byte >= '0' && byte <= '9' { digit = byte - '0'; }
            else if byte >= 'a' && byte <= 'f' { digit = byte - 'a' + 10; }
            else if byte >= 'A' && byte <= 'F' { digit = byte - 'A' + 10; }
            if digit < 0 { return groups, count, false; }
            value = value * 16 + digit;
        }
        groups[count] = value;
        count++;
    }
    return groups, count, true;
}

// Go rejects non-token request methods before dialing. Do defaults an empty
// method to GET above, then validates the effective method before goose-http.
fn w2_http_client_valid_method(method: const u8[:]) -> bool {
    if method.len == 0 { return false; }
    for byte in method {
        if (byte >= 'A' && byte <= 'Z') || (byte >= 'a' && byte <= 'z') || (byte >= '0' && byte <= '9') {
            continue;
        }
        // RFC token punctuation: ! # $ % & ' * + - . ^ _ ` | ~
        if byte == 33 || byte == 35 || byte == 36 || byte == 37 || byte == 38 || byte == 39 ||
            byte == 42 || byte == 43 || byte == 45 || byte == 46 || byte == 94 || byte == 95 ||
            byte == 96 || byte == 124 || byte == 126 {
            continue;
        }
        return false;
    }
    return true;
}

fn w2_http_client_send<InfoCallback: fn(ClientCallbackEvent, const u8[:][>..]&) -> RedirectDecision>(
    session:                      http::Session&,
    method:                       const u8[:],
    url:                          const u8[:],
    headers:                      const W2Http::HeaderField[:],
    generated_authorization:      const u8[:],
    media:                        const u8[:],
    body:                         const u8[:],
    include_body:                 bool,
    strip_sensitive_headers:      bool,
    jar_cookies:                  const u8[:][>..]&,
    explicit_cookie_override:     const u8[:],
    has_explicit_cookie_override: bool,
    host_override:                const u8[:],
    send_host_override:           bool,
    replace_referer:              bool,
    referer:                      const u8[:],
    has_referer:                  bool,
    max_response_header_bytes:    i64,
    expect_continue_timeout:      i64,
    response_header_timeout_ms:   i64,
    deliver_1xx:                  bool,
    trailers:                     TrailerList&,
    request_trailers:             const W2Http::HeaderField[:],
    proxy_url:                    const u8[:]                  = "",
    proxy_connect_headers:        const W2Http::HeaderField[:] = [],
    client_deadline_ms:           i64                          = 0,
    tls_server_name:              const u8[:]                  = "",
) -> http::ClientResponse, http::Error {
    let cookie_header, has_cookie_header = w2_http_client_cookie_header(
        headers, jar_cookies, explicit_cookie_override, has_explicit_cookie_override, strip_sensitive_headers,
    );
    var request_lines:   u8[>..] = [];
    var request_payload: u8[>..] = [];
    var request = http::ClientRequest { lines: request_lines, payload: request_payload };
    w2_http_client_fill_request(
        request, method, headers, generated_authorization, media, body, include_body, strip_sensitive_headers, cookie_header,
        has_cookie_header, has_explicit_cookie_override, replace_referer, referer, has_referer,
    );
    var active_request_trailers: W2Http::HeaderField[>..] = [];
    if include_body {
        for field in request_trailers { active_request_trailers.push(field); }
    }
    return w2_http_client_exchange_with_host(
        session, method, url, host_override, send_host_override && host_override.len > 0, request, headers,
        max_response_header_bytes, expect_continue_timeout, response_header_timeout_ms, deliver_1xx, trailers,
        active_request_trailers, proxy_url,
        proxy_connect_headers,
        client_deadline_ms,
        tls_server_name,
    ) { event, cookies => InfoCallback(event, cookies) };
}

fn w2_http_client_fill_request(
    request:                      http::ClientRequest&,
    method:                       const u8[:],
    headers:                      const W2Http::HeaderField[:],
    generated_authorization:      const u8[:],
    media:                        const u8[:],
    body:                         const u8[:],
    include_body:                 bool,
    strip_sensitive_headers:      bool,
    cookie_header:                const u8[:],
    has_cookie_header:            bool,
    has_explicit_cookie_override: bool,
    replace_referer:              bool,
    referer:                      const u8[:],
    has_referer:                  bool,
) {
    let add_gzip = w2_http_client_should_add_gzip(method, headers);
    for field in headers {
        if w2_http_client_header_name_equal(field.Name, "User-Agent") ||
            w2_http_client_header_name_equal(field.Name, "Connection") { continue; }
        if !field.HasValue || w2_http_client_header_name_equal(field.Name, "Host") { continue; }
        if generated_authorization.len > 0 && w2_http_client_header_name_equal(field.Name, "Authorization") { continue; }
        let sensitive = w2_http_client_sensitive_header(field.Name);
        let body_header = w2_http_client_body_header(field.Name);
        if (has_cookie_header || has_explicit_cookie_override) && w2_http_client_header_name_equal(field.Name, "Cookie") { continue; }
        if strip_sensitive_headers && sensitive { continue; }
        if !include_body && body_header { continue; }
        if replace_referer && w2_http_client_header_name_equal(field.Name, "Referer") { continue; }
        if media.len > 0 && w2_http_client_header_name_equal(field.Name, "Content-Type") { continue; }
        http::header(request, field.Name, field.Value);
    }
    if add_gzip { http::header(request, "Accept-Encoding", "gzip"); }
    if has_cookie_header { http::header(request, "Cookie", cookie_header); }
    if replace_referer && has_referer { http::header(request, "Referer", referer); }
    if generated_authorization.len > 0 { http::header(request, "Authorization", generated_authorization); }
    if include_body && (body.len > 0 || media.len > 0) { http::body(request, media, body); }
}

// Match net/http.Transport's automatic compression rule. Only the first
// value returned by Header.Get matters; an empty Accept-Encoding value may be
// replaced with gzip, while HEAD and ranged requests opt out.
fn w2_http_client_should_add_gzip(method: const u8[:], headers: const W2Http::HeaderField[:]) -> bool {
    if method == "HEAD" { return false; }
    var has_accept_encoding_value = false;
    var has_range_value = false;
    var found_accept_encoding = false;
    var found_range = false;
    for field in headers {
        if !found_accept_encoding && w2_http_client_header_name_equal(field.Name, "Accept-Encoding") {
            found_accept_encoding = true;
            has_accept_encoding_value = field.HasValue && field.Value.len > 0;
        }
        if !found_range && w2_http_client_header_name_equal(field.Name, "Range") {
            found_range = true;
            has_range_value = field.HasValue && field.Value.len > 0;
        }
    }
    return !has_accept_encoding_value && !has_range_value && W2HttpGzip::Available();
}

// Replace goose-http's transport-managed User-Agent/Connection fields with
// Go's default User-Agent, empty-value suppression, and explicit close header.
fn w2_http_client_rewrite_transport_headers(
    wire:    const u8[:],
    headers: const W2Http::HeaderField[:],
) -> u8[>..] {
    let header_end = find(wire, "\r\n\r\n");
    guard header_end >= 0 else { return str(wire); }

    var user_agent: u8[>..] = [];
    var has_user_agent_field = false;
    var write_user_agent = true;
    for field in headers {
        if !w2_http_client_header_name_equal(field.Name, "User-Agent") { continue; }
        has_user_agent_field = true;
        write_user_agent = field.HasValue && field.Value.len > 0;
        if write_user_agent { user_agent.append(field.Value); }
        break;
    }
    if !has_user_agent_field { user_agent.append("Go-http-client/1.1"); }

    let connection_value, has_connection_field = w2_http_client_header(headers, "Connection");
    let write_connection = has_connection_field;

    var clean_user_agent: u8[>..] = [];
    if write_user_agent {
        for byte in user_agent {
            if byte == '\r' || byte == '\n' { clean_user_agent.push(' '); }
            else { clean_user_agent.push(byte); }
        }
    }
    var clean_connection: u8[>..] = [];
    if write_connection {
        for byte in connection_value {
            if byte == '\r' || byte == '\n' { clean_connection.push(' '); }
            else { clean_connection.push(byte); }
        }
    }

    let head = wire[..header_end];
    var output: u8[>..] = [];
    var line_start = 0;
    var line_number = 0;
    var wrote_user_agent = false;
    var wrote_connection = false;
    loop {
        let relative_end = find(head[line_start..], "\r\n");
        let line_end = if relative_end < 0 { head.len } else { line_start + relative_end };
        let line = head[line_start..line_end];
        if line_number == 0 {
            output.append(line);
            output.append("\r\n");
        } else {
            let colon = find(line, ":");
            let name: const u8[:] = if colon >= 0 { line[..colon] } else { "" };
            let is_transport_header = w2_http_client_header_name_equal(name, "User-Agent") ||
                w2_http_client_header_name_equal(name, "Connection");
            if !is_transport_header {
                output.append(line);
                output.append("\r\n");
                if write_user_agent && w2_http_client_header_name_equal(name, "Host") {
                    output.append("User-Agent: ");
                    output.append(clean_user_agent);
                    output.append("\r\n");
                    wrote_user_agent = true;
                }
                if write_connection && w2_http_client_header_name_equal(name, "Host") {
                    output.append("Connection: ");
                    output.append(clean_connection);
                    output.append("\r\n");
                    wrote_connection = true;
                }
            }
        }
        if line_end == head.len { break; }
        line_start = line_end + 2;
        line_number++;
    }
    if write_user_agent && !wrote_user_agent {
        output.append("User-Agent: ");
        output.append(clean_user_agent);
        output.append("\r\n");
    }
    if write_connection && !wrote_connection {
        output.append("Connection: ");
        output.append(clean_connection);
        output.append("\r\n");
    }
    output.append("\r\n");
    output.append(wire[header_end + 4..]);
    return output;
}

fn w2_http_client_apply_request_trailers(
    wire:     const u8[:],
    trailers: const W2Http::HeaderField[:],
    output:   u8[>..]&,
) -> bool {
    output.clear();
    if trailers.len == 0 {
        output.append(wire);
        return true;
    }
    for field in trailers {
        if !w2_http_client_valid_trailer_name(field.Name) || w2_http_client_forbidden_trailer_name(field.Name) {
            return false;
        }
        if field.HasValue && !w2_http_client_valid_trailer_value(field.Value) { return false; }
    }

    let header_end = find(wire, "\r\n\r\n");
    if header_end < 0 { return false; }
    let request_line_end = find(wire[..header_end], "\r\n");
    if request_line_end < 0 { return false; }

    var ordered: W2Http::HeaderField[>..] = [];
    for field in trailers { ordered.push(field); }
    var index = 1;
    while index < ordered.len {
        let current = ordered[index];
        var previous = index;
        while previous > 0 {
            if !w2_http_client_trailer_name_greater(ordered[previous - 1].Name, current.Name) { break; }
            ordered[previous] = ordered[previous - 1];
            previous--;
        }
        ordered[previous] = current;
        index++;
    }

    var declaration:   u8[>..] = [];
    var previous_name: u8[>..] = [];
    var has_previous_name = false;
    for field in ordered {
        let canonical = w2_http_client_canonical_header_name(field.Name);
        if has_previous_name && canonical == previous_name { continue; }
        if declaration.len > 0 { declaration.push(','); }
        declaration.append(canonical);
        previous_name = str(canonical);
        has_previous_name = true;
    }

    var prelude: u8[>..] = [];
    var regular: u8[>..] = [];
    var line_start = request_line_end + 2;
    while line_start < header_end {
        let relative_end = find(wire[line_start..header_end], "\r\n");
        let line_end = if relative_end < 0 { header_end } else { line_start + relative_end };
        let line = wire[line_start..line_end];
        let colon = find(line, ":");
        if colon <= 0 { return false; }
        let name = line[..colon];
        if !w2_http_client_forbidden_trailer_name(name) {
            if w2_http_client_header_name_equal(name, "Host") ||
                w2_http_client_header_name_equal(name, "User-Agent") ||
                w2_http_client_header_name_equal(name, "Connection") {
                prelude.append(line);
                prelude.append("\r\n");
            } else {
                regular.append(line);
                regular.append("\r\n");
            }
        }
        if relative_end < 0 { break; }
        line_start = line_end + 2;
    }

    output.append(wire[..request_line_end + 2]);
    output.append(prelude);
    output.append("Transfer-Encoding: chunked\r\nTrailer: ");
    output.append(declaration);
    output.append("\r\n");
    output.append(regular);
    output.append("\r\n");

    let body = wire[header_end + 4..];
    if body.len > 0 {
        w2_http_client_append_chunk_size(output, body.len);
        output.append(body);
        output.append("\r\n");
    }
    output.append("0\r\n");
    for field in ordered {
        if !field.HasValue { continue; }
        output.append(w2_http_client_canonical_header_name(field.Name));
        output.append(": ");
        output.append(field.Value);
        output.append("\r\n");
    }
    output.append("\r\n");
    return true;
}

fn w2_http_client_valid_trailer_name(name: const u8[:]) -> bool {
    if name.len == 0 { return false; }
    for byte in name {
        let alphanumeric = byte >= 'A' && byte <= 'Z' || byte >= 'a' && byte <= 'z' || byte >= '0' && byte <= '9';
        let punctuation = byte == '!' || byte == '#' || byte == '$' || byte == '%' || byte == '&' || byte == 39 ||
            byte == '*' || byte == '+' || byte == '-' || byte == '.' || byte == '^' || byte == '_' || byte == '`' ||
            byte == '|' || byte == '~';
        if !alphanumeric && !punctuation { return false; }
    }
    return true;
}

fn w2_http_client_valid_trailer_value(value: const u8[:]) -> bool {
    for byte in value {
        if byte == 127 || (byte < 32 && byte != 9) { return false; }
    }
    return true;
}

fn w2_http_client_trailer_name_greater(left: const u8[:], right: const u8[:]) -> bool {
    let canonical_left = w2_http_client_canonical_header_name(left);
    let canonical_right = w2_http_client_canonical_header_name(right);
    let common_length = min(canonical_left.len, canonical_right.len);
    for index in common_length {
        if canonical_left[index] != canonical_right[index] { return canonical_left[index] > canonical_right[index]; }
    }
    return canonical_left.len > canonical_right.len;
}

fn w2_http_client_append_chunk_size(out: u8[>..]&, size: i64) {
    let hex = "0123456789abcdef";
    var reversed: u8[>..] = [];
    var remaining = size;
    while remaining > 0 {
        reversed.push(hex[(remaining % 16) as! i64]);
        remaining /= 16;
    }
    while reversed.len > 0 {
        out.push(reversed[reversed.len - 1]);
        reversed.pop();
    }
    out.append("\r\n");
}

// Convert Unicode URL hosts to the two forms Go's transport uses: a
// case-preserving Punycode Host field and a lowercase A-label for resolution
// and the default TLS server name. The exchange stays on goose-http's public
// HTTP/1 socket API.
fn w2_http_client_exchange_with_host<InfoCallback: fn(ClientCallbackEvent, const u8[:][>..]&) -> RedirectDecision>(
    session:                    http::Session&,
    method:                     const u8[:],
    url:                        const u8[:],
    host:                       const u8[:],
    use_host_override:          bool,
    request:                    http::ClientRequest&,
    headers:                    const W2Http::HeaderField[:],
    max_response_header_bytes:  i64,
    expect_continue_timeout:    i64,
    response_header_timeout_ms: i64,
    deliver_1xx:                bool,
    trailers:                   TrailerList&,
    request_trailers:           const W2Http::HeaderField[:],
    proxy_url:                  const u8[:]                  = "",
    proxy_connect_headers:      const W2Http::HeaderField[:] = [],
    client_deadline_ms:         i64                          = 0,
    tls_server_name:            const u8[:]                  = "",
) -> http::ClientResponse, http::Error {
    var response = http::ClientResponse { .. };
    var normalized_target_url: u8[>..] = [];
    var ignored_target_auth:   u8[>..] = [];
    if !w2_http_client_prepare_url_userinfo(url, normalized_target_url, ignored_target_auth) {
        return response, w2_http_client_policy_error("url");
    }
    let parsed_url, url_ok = http::parse_url(normalized_target_url);
    if !url_ok { return response, w2_http_client_policy_error("url"); }
    if !w2_http_client_host_has_non_ascii(parsed_url.host) {
        let ascii_response, ascii_error = w2_http_client_exchange_with_host_ascii(
            session, method, normalized_target_url, host, use_host_override, request, headers,
            max_response_header_bytes, expect_continue_timeout, response_header_timeout_ms, deliver_1xx, trailers,
            request_trailers, proxy_url,
            proxy_connect_headers,
            client_deadline_ms,
            tls_server_name,
        ) { event, cookie_lines => InfoCallback(event, cookie_lines) };
        return ascii_response, ascii_error;
    }

    let request_host, request_host_ok = IDNAPunycodeToASCII(parsed_url.host);
    if !request_host_ok { return response, w2_http_client_policy_error("idna host"); }
    let ascii_host = w2_http_client_idna_lookup_host(parsed_url.host);
    var normalized_url: u8[>..] = [];
    normalized_url.append(if parsed_url.secure { "https://" } else { "http://" });
    normalized_url.append(ascii_host);
    normalized_url.append(parsed_url.authority[parsed_url.host.len..]);
    normalized_url.append(parsed_url.target);
    var request_host_override: u8[>..] = [];
    if use_host_override {
        request_host_override = str(host);
    } else {
        request_host_override.append(request_host);
        request_host_override.append(parsed_url.authority[parsed_url.host.len..]);
    }
    let ascii_response, ascii_error = w2_http_client_exchange_with_host_ascii(
        session, method, normalized_url, request_host_override, true, request, headers,
        max_response_header_bytes, expect_continue_timeout, response_header_timeout_ms, deliver_1xx, trailers,
        request_trailers, proxy_url,
        proxy_connect_headers,
        client_deadline_ms,
        tls_server_name,
    ) { event, cookie_lines => InfoCallback(event, cookie_lines) };
    return ascii_response, ascii_error;
}

// Request.Host without changing the URL peer or TLS name.
fn w2_http_client_exchange_with_host_ascii<InfoCallback: fn(ClientCallbackEvent, const u8[:][>..]&) -> RedirectDecision>(
    session:                    http::Session&,
    method:                     const u8[:],
    url:                        const u8[:],
    host:                       const u8[:],
    use_host_override:          bool,
    request:                    http::ClientRequest&,
    headers:                    const W2Http::HeaderField[:],
    max_response_header_bytes:  i64,
    expect_continue_timeout:    i64,
    response_header_timeout_ms: i64,
    deliver_1xx:                bool,
    trailers:                   TrailerList&,
    request_trailers:           const W2Http::HeaderField[:],
    proxy_url:                  const u8[:]                  = "",
    proxy_connect_headers:      const W2Http::HeaderField[:] = [],
    client_deadline_ms:         i64                          = 0,
    tls_server_name:            const u8[:]                  = "",
) -> http::ClientResponse, http::Error {
    var response = http::ClientResponse { .. };
    w2_http_client_begin_response_trailers(trailers);
    var parsed_url, url_ok = http::parse_url(url);
    if !url_ok { return response, w2_http_client_policy_error("url"); }
    let effective_tls_server_name, tls_name_ok = w2_http_client_tls_server_name(parsed_url, tls_server_name);
    if !tls_name_ok { return response, w2_http_client_policy_error("TLS server name"); }
    var connection_url = parsed_url;
    var normalized_proxy_url:        u8[>..] = [];
    var normalized_socks5_proxy_url: u8[>..] = [];
    var socks5_username:             u8[>..] = [];
    var socks5_password:             u8[>..] = [];
    var socks5_authenticated = false;
    var proxy_authorization:   u8[>..] = [];
    var proxy_absolute_target: u8[>..] = [];
    var socks5_proxy = false;
    var parsed_proxy = http::Url { .. };
    var proxy_connect = false;
    var proxy_connect_authority: u8[>..] = [];
    if proxy_url.len > 0 {
        if w2_http_client_is_socks5_url(proxy_url) {
            if !w2_http_client_prepare_socks5_url(
                proxy_url, normalized_socks5_proxy_url, socks5_username, socks5_password, socks5_authenticated,
            ) {
                return response, w2_http_client_policy_error("SOCKS5 proxy URL");
            }
            let proxy, proxy_ok = http::parse_url(normalized_socks5_proxy_url);
            let invalid_credentials = socks5_authenticated && (socks5_username.len == 0 ||
                socks5_password.len == 0 || socks5_username.len > 255 || socks5_password.len > 255);
            if !proxy_ok || proxy.target != "/" || invalid_credentials {
                return response, w2_http_client_policy_error("SOCKS5 proxy URL");
            }
            parsed_proxy = proxy;
            socks5_proxy = true;
        } else {
            if !w2_http_client_prepare_url_userinfo(proxy_url, normalized_proxy_url, proxy_authorization) {
                return response, w2_http_client_policy_error("HTTP proxy URL");
            }
            let proxy, proxy_ok = http::parse_url(normalized_proxy_url);
            if !proxy_ok || proxy.target != "/" {
                return response, w2_http_client_policy_error("HTTP proxy URL");
            }
            if parsed_url.secure {
                proxy_connect = true;
                proxy_connect_authority = w2_http_client_proxy_connect_authority(parsed_url);
            } else {
                proxy_absolute_target.append("http://");
                proxy_absolute_target.append(parsed_url.authority);
                proxy_absolute_target.append(parsed_url.target);
            }
            connection_url = proxy;
        }
    }
    if request.refused.len > 0 {
        return response, w2_http_client_policy_error(if request.refused == "body" { "body" } else { "header" });
    }
    var sanitized_host: u8[>..] = [];
    if use_host_override {
        sanitized_host = w2_http_client_sanitize_request_host(host);
        parsed_url.authority = sanitized_host;
    }

    var wire: u8[>..] = [];
    http::write_request(wire, method, parsed_url, request);
    let rewritten_wire = w2_http_client_rewrite_transport_headers(wire, headers);
    wire = copy(rewritten_wire);
    if proxy_url.len > 0 && !proxy_connect && !socks5_proxy {
        var proxy_wire: u8[>..] = [];
        if !w2_http_client_proxy_form_request(wire, proxy_absolute_target, proxy_wire) {
            return response, w2_http_client_policy_error("proxy request");
        }
        wire = copy(proxy_wire);
    }
    if request_trailers.len > 0 {
        var trailer_wire: u8[>..] = [];
        if !w2_http_client_apply_request_trailers(wire, request_trailers, trailer_wire) {
            return response, w2_http_client_policy_error("request trailers");
        }
        wire = copy(trailer_wire);
    }
    if proxy_url.len > 0 && !proxy_connect && proxy_authorization.len > 0 {
        var proxy_auth_wire: u8[>..] = [];
        if !w2_http_client_append_proxy_authorization(wire, proxy_authorization, proxy_auth_wire) {
            return response, w2_http_client_policy_error("proxy authorization");
        }
        wire = copy(proxy_auth_wire);
    }
    let request_header_end = find(wire, "\r\n\r\n");
    let request_body_start = request_header_end + 4;
    let has_request_body = request_header_end >= 0 && (request_body_start < wire.len || request_trailers.len > 0);
    let gate_body = has_request_body && expect_continue_timeout > 0 && w2_http_client_expects_continue(headers);
    var raw:    u8[>..]   = [];
    var buffer: u8[16384] = [0; 16384];
    let response_header_limit = if max_response_header_bytes > 0 {
        max_response_header_bytes
    } else {
        DefaultMaxResponseHeaderBytes
    };
    var response_header_limit_state = ResponseHeaderLimitState {
        SearchFrom: 0, PendingFrom: 0, Counted: 0, Complete: false,
    };
    var informational_scan = 0;
    let original_session_timeout = session.ms;
    if w2_http_client_apply_client_deadline(session, client_deadline_ms) {
        return response, w2_http_client_client_timeout_error();
    }
    var proxy_tls_layer = ProxyTLSLayer { .. };
    let open_client_deadline_wins = w2_http_client_client_deadline_wins(
        original_session_timeout, client_deadline_ms,
    );
    let open_error = if socks5_proxy {
        w2_http_client_open_socks5_tunnel(
            session, parsed_proxy, parsed_url, socks5_username, socks5_password, socks5_authenticated,
        )
    } else if proxy_connect {
        w2_http_client_open_proxy_tunnel(
            session, proxy_tls_layer, proxy_url, connection_url, parsed_url, proxy_connect_authority, proxy_connect_headers,
            response_header_limit, proxy_authorization,
        ) { event, cookies => InfoCallback(event, cookies) }
    } else if parsed_url.secure && tls_server_name.len > 0 {
        w2_http_client_open_tls_server_name(session, connection_url, effective_tls_server_name)
    } else {
        http::open(session, connection_url)
    };
    session.ms = original_session_timeout;
    if open_error.code != 0 {
        w2_http_client_hangup(session, proxy_tls_layer);
        if open_error.code == http::ETIMEDOUT && open_client_deadline_wins {
            return response, w2_http_client_client_timeout_error();
        }
        return response, open_error;
    }
    if w2_http_client_apply_client_deadline(session, client_deadline_ms) {
        w2_http_client_hangup(session, proxy_tls_layer);
        return response, w2_http_client_client_timeout_error();
    }
    let write_client_deadline_wins = w2_http_client_client_deadline_wins(
        original_session_timeout, client_deadline_ms,
    );
    var write_error = if gate_body {
        w2_http_client_put(session, proxy_tls_layer, wire[..request_body_start])
    } else {
        w2_http_client_put(session, proxy_tls_layer, wire)
    };
    session.ms = original_session_timeout;
    if write_error.code != 0 {
        w2_http_client_hangup(session, proxy_tls_layer);
        if write_error.code == http::ETIMEDOUT && write_client_deadline_wins {
            return response, w2_http_client_client_timeout_error();
        }
        return response, write_error;
    }
    if gate_body {
        let send_body, next_scan, continue_error = w2_http_client_wait_for_continue(
            session, proxy_tls_layer, raw, headers, response_header_limit, response_header_limit_state, expect_continue_timeout,
            deliver_1xx, client_deadline_ms,
        ) { event, cookies => InfoCallback(event, cookies) };
        informational_scan = next_scan;
        if continue_error.code != 0 {
            w2_http_client_hangup(session, proxy_tls_layer);
            response.status = 0;
            return response, continue_error;
        }
        if send_body {
            if w2_http_client_apply_client_deadline(session, client_deadline_ms) {
                w2_http_client_hangup(session, proxy_tls_layer);
                response.status = 0;
                return response, w2_http_client_client_timeout_error();
            }
            let body_write_client_deadline_wins = w2_http_client_client_deadline_wins(
                original_session_timeout, client_deadline_ms,
            );
            write_error = w2_http_client_put(session, proxy_tls_layer, wire[request_body_start..]);
            session.ms = original_session_timeout;
            if write_error.code != 0 {
                w2_http_client_hangup(session, proxy_tls_layer);
                if write_error.code == http::ETIMEDOUT && body_write_client_deadline_wins {
                    response.status = 0;
                    return response, w2_http_client_client_timeout_error();
                }
                return response, write_error;
            }
        }
    }
    var response_header_deadline = 0;
    var response_header_timeout_active = response_header_timeout_ms > 0;
    if response_header_timeout_active {
        response_header_deadline = http::net_clock_ms() + response_header_timeout_ms;
    }
    loop {
        let original_session_timeout = session.ms;
        var response_header_wait_ms = 0;
        var client_deadline_limited = false;
        if client_deadline_ms > 0 {
            let client_deadline_wait_ms = client_deadline_ms - http::net_clock_ms();
            if client_deadline_wait_ms <= 0 {
                w2_http_client_hangup(session, proxy_tls_layer);
                response.status = 0;
                return response, w2_http_client_client_timeout_error();
            }
            if original_session_timeout < 0 || client_deadline_wait_ms < session.ms {
                session.ms = client_deadline_wait_ms;
                client_deadline_limited = true;
            }
        }
        var response_header_deadline_limited = false;
        if response_header_timeout_active {
            response_header_wait_ms = response_header_deadline - http::net_clock_ms();
            if response_header_wait_ms <= 0 {
                w2_http_client_hangup(session, proxy_tls_layer);
                response.status = 0;
                return response, w2_http_client_response_header_timeout_error();
            }
            if session.ms < 0 || response_header_wait_ms < session.ms {
                session.ms = response_header_wait_ms;
                response_header_deadline_limited = true;
                client_deadline_limited = false;
            }
        }
        let count, read_error = w2_http_client_take(session, proxy_tls_layer, buffer);
        session.ms = original_session_timeout;
        if read_error.code != 0 {
            w2_http_client_hangup(session, proxy_tls_layer);
            response.status = 0;
            if read_error.code == http::ETIMEDOUT && client_deadline_limited {
                return response, w2_http_client_client_timeout_error();
            }
            if response_header_timeout_active && read_error.code == http::ETIMEDOUT &&
                response_header_deadline_limited {
                return response, w2_http_client_response_header_timeout_error();
            }
            return response, read_error;
        }
        if count > 0 { raw.append(buffer[..count]); }
        var response_raw: const u8[:] = raw;
        var response_headers_ready = false;
        if deliver_1xx {
            let next_scan, final_status, _, informational_error = w2_http_client_scan_informational(
                raw, informational_scan, response_header_limit,
            ) { event, cookies => InfoCallback(event, cookies) };
            informational_scan = next_scan;
            if informational_error.code != 0 {
                w2_http_client_hangup(session, proxy_tls_layer);
                response.status = 0;
                return response, informational_error;
            }
            response_headers_ready = final_status >= 200 || final_status == 101;
            response_raw = raw[informational_scan..];
        } else if w2_http_client_response_header_limit_exceeded(
            raw, response_header_limit, response_header_limit_state,
        ) {
            w2_http_client_hangup(session, proxy_tls_layer);
            return response, w2_http_client_policy_error("response headers exceeded");
        } else {
            response_headers_ready = response_header_limit_state.Complete;
        }
        if response_headers_ready { response_header_timeout_active = false; }
        if !response_headers_ready && count > 0 { continue; }
        let read = ReadResponse(response_raw, count == 0, method == "HEAD", session.max_body, response);
        if read == http::READ_COMPLETE || read == http::READ_AT_CLOSE {
            if !w2_http_client_copy_response_trailers(raw, method == "HEAD", response.status, trailers) {
                w2_http_client_hangup(session, proxy_tls_layer);
                response.status = 0;
                return response, w2_http_client_policy_error("response trailers");
            }
            let connection, has_connection = http::header(response, "Connection");
            if proxy_connect || read == http::READ_AT_CLOSE || response.status == 101 ||
                has_connection && w2_http_client_connection_has_close(connection) ||
                w2_http_client_request_connection_closes(headers) {
                w2_http_client_hangup(session, proxy_tls_layer);
            }
            if w2_http_client_should_add_gzip(method, headers) {
                let content_encoding, has_content_encoding = http::header(response, "Content-Encoding");
                if has_content_encoding && w2_http_client_ascii_equal_fold(content_encoding, "gzip") {
                    w2_http_client_remove_gzip_headers(response);
                    var decoded_body: u8[>..] = [];
                    let decode_status = W2HttpGzip::Decode(response.body, session.max_body, decoded_body);
                    if decode_status != 1 {
                        return response, w2_http_client_policy_error(
                            if decode_status == -2 { "gzip output limit" } else { "gzip" },
                        );
                    }
                    response.body.clear();
                    response.body.append(decoded_body);
                }
            }
            return response, w2_http_client_no_error();
        }
        if read != http::INCOMPLETE || count == 0 {
            w2_http_client_hangup(session, proxy_tls_layer);
            response.status = 0;
            return response, w2_http_client_policy_error("response");
        }
    }
}

fn w2_http_client_proxy_connect_authority(target: http::Url) -> u8[>..] {
    var authority: u8[>..] = [];
    if find(target.host, ":") >= 0 {
        authority.append("[");
        authority.append(target.host);
        authority.append("]");
    } else {
        authority.append(target.host);
    }
    format(authority, ":", target.port);
    return authority;
}

fn w2_http_client_hangup(session: http::Session&, layer: ProxyTLSLayer&) {
    if tls::ok(layer.outer) {
        tls::free(layer.outer);
        layer.outer = tls::Conn { .. };
    }
    layer.active = false;
    http::hangup(session);
}

fn w2_http_client_put(
    session: http::Session&,
    layer:   ProxyTLSLayer&,
    bytes:   const u8[:],
) -> http::Error {
    if !layer.active { return http::put(session, bytes); }
    guard tls::write(session.c, bytes) == bytes.len else { return w2_http_client_policy_error("tls"); }
    var inner_wire: u8[16384] = [0; 16384];
    loop {
        let count = tls::drain(session.c, inner_wire);
        if count == 0 { return w2_http_client_no_error(); }
        if count < 0 { return w2_http_client_policy_error("tls"); }
        guard tls::write(layer.outer, inner_wire[..count]) == count else {
            return w2_http_client_policy_error("tls");
        }
        let flush_error = w2_http_client_flush_tls_socket(session, layer.outer);
        if flush_error.code != 0 { return flush_error; }
    }
}

fn w2_http_client_take(
    session: http::Session&,
    layer:   ProxyTLSLayer&,
    buffer:  u8[:],
) -> i64, http::Error {
    if !layer.active { return http::take(session, buffer); }
    var outer_plain: u8[16384] = [0; 16384];
    loop {
        let count = tls::read(session.c, buffer);
        if count > 0 { return count, w2_http_client_no_error(); }
        if count == tls::CLOSED { return 0, w2_http_client_no_error(); }
        if count != tls::WANT_INPUT { return 0, w2_http_client_policy_error("tls"); }
        let outer_count, outer_error = w2_http_client_take_outer(session, layer.outer, outer_plain);
        if outer_error.code != 0 { return 0, outer_error; }
        if outer_count == 0 {
            return 0, http::Error { call: "recv", code: http::ECONNRESET };
        }
        if tls::feed(session.c, outer_plain[..outer_count]) != outer_count {
            return 0, w2_http_client_policy_error("tls");
        }
    }
}

fn w2_http_client_flush_tls_socket(session: http::Session&, conn: tls::Conn) -> http::Error {
    var wire: u8[16384] = [0; 16384];
    loop {
        let count = tls::drain(conn, wire);
        if count == 0 { return w2_http_client_no_error(); }
        if count < 0 { return w2_http_client_policy_error("tls"); }
        let send_error = http::send_all(session.s, wire[..count], session.ms);
        if send_error.code != 0 { return send_error; }
    }
}

fn w2_http_client_take_outer(
    session: http::Session&,
    outer:   tls::Conn,
    buffer:  u8[:],
) -> i64, http::Error {
    var wire: u8[16384] = [0; 16384];
    loop {
        let count = tls::read(outer, buffer);
        let flush_error = w2_http_client_flush_tls_socket(session, outer);
        if flush_error.code != 0 { return 0, flush_error; }
        if count > 0 { return count, w2_http_client_no_error(); }
        if count == tls::CLOSED { return 0, w2_http_client_no_error(); }
        if count != tls::WANT_INPUT { return 0, w2_http_client_policy_error("tls"); }
        let received = http::recv(session.s, wire, session.ms);
        if received <= 0 {
            return 0, http::Error {
                call: "recv", code: if received == 0 { http::ECONNRESET } else { -received },
            };
        }
        if tls::feed(outer, wire[..received]) != received {
            return 0, w2_http_client_policy_error("tls");
        }
    }
}

fn w2_http_client_nested_tls_handshake(
    session:  http::Session&,
    layer:    ProxyTLSLayer&,
    buffered: const u8[:],
) -> http::Error {
    if buffered.len > 0 && tls::feed(session.c, buffered) != buffered.len {
        return w2_http_client_policy_error("tls");
    }
    var outer_plain: u8[16384] = [0; 16384];
    loop {
        let handshake = tls::handshake(session.c);
        var inner_wire: u8[16384] = [0; 16384];
        loop {
            let count = tls::drain(session.c, inner_wire);
            if count == 0 { break; }
            if count < 0 { return w2_http_client_policy_error("tls"); }
            if tls::write(layer.outer, inner_wire[..count]) != count {
                return w2_http_client_policy_error("tls");
            }
            let flush_error = w2_http_client_flush_tls_socket(session, layer.outer);
            if flush_error.code != 0 { return flush_error; }
        }
        if handshake == 0 { return w2_http_client_no_error(); }
        if handshake != tls::WANT_INPUT { return w2_http_client_policy_error("tls"); }
        let count, read_error = w2_http_client_take_outer(session, layer.outer, outer_plain);
        if read_error.code != 0 { return read_error; }
        if count == 0 { return http::Error { call: "recv", code: http::ECONNRESET }; }
        if tls::feed(session.c, outer_plain[..count]) != count {
            return w2_http_client_policy_error("tls");
        }
    }
}

fn w2_http_client_is_socks5_url(url: const u8[:]) -> bool {
    return starts_with(url, "socks5://") || starts_with(url, "socks5h://");
}

fn w2_http_client_normalize_socks5_url(url: const u8[:], normalized: u8[>..]&) -> bool {
    if starts_with(url, "socks5://") {
        normalized.append("http://");
        normalized.append(url[9..]);
    } else if starts_with(url, "socks5h://") {
        normalized.append("http://");
        normalized.append(url[10..]);
    } else {
        return false;
    }
    return true;
}

fn w2_http_client_prepare_socks5_url(
    raw_url:        const u8[:],
    normalized_url: u8[>..]&,
    username:       u8[>..]&,
    password:       u8[>..]&,
    authenticated:  bool&,
) -> bool {
    var normalized_with_userinfo: u8[>..] = [];
    if !w2_http_client_normalize_socks5_url(raw_url, normalized_with_userinfo) { return false; }
    normalized_url = [];
    normalized_url.append(normalized_with_userinfo);
    username = [];
    password = [];
    authenticated = false;

    let scheme_separator = find(normalized_with_userinfo, "://");
    if scheme_separator < 0 { return false; }
    let authority_start = scheme_separator + 3;
    var authority_end = authority_start;
    while authority_end < normalized_with_userinfo.len && normalized_with_userinfo[authority_end] != '/' &&
        normalized_with_userinfo[authority_end] != '?' && normalized_with_userinfo[authority_end] != '#' {
        authority_end++;
    }
    var at = -1;
    for index in authority_end - authority_start {
        if normalized_with_userinfo[authority_start + index] == '@' { at = authority_start + index; }
    }
    if at < 0 { return true; }

    let user_info = normalized_with_userinfo[authority_start..at];
    let password_separator = find(user_info, ":");
    let encoded_username: const u8[:] = if password_separator < 0 { user_info }
    else { user_info[..password_separator] };
    let encoded_password: const u8[:] = if password_separator < 0 { "" }
    else { user_info[password_separator + 1..] };
    if !http::decode(encoded_username, username, false) || !http::decode(encoded_password, password, false) {
        return false;
    }
    authenticated = true;
    normalized_url = [];
    normalized_url.append(normalized_with_userinfo[..authority_start]);
    normalized_url.append(normalized_with_userinfo[at + 1..]);
    return true;
}

fn w2_http_client_tls_server_name(target: http::Url, override: const u8[:]) -> u8[>..], bool {
    if !target.secure || override.len == 0 { return target.host, true; }
    let _, is_literal = http::address(override);
    if is_literal { return override, true; }
    let ascii_name, ok = IDNALookupToASCII(override);
    if !ok { return [], false; }
    return ascii_name, true;
}

// Open the HTTPS peer as a raw socket first, then wrap it with Goose TLS using
// the caller's verification/SNI name. goose-http's normal open derives that
// name from the URL host, so this path keeps the URL peer and TLS identity
// separate while leaving request formatting and response handling unchanged.
fn w2_http_client_open_tls_server_name(
    session:     http::Session&,
    target:      http::Url,
    server_name: const u8[:],
) -> http::Error {
    http::hangup(session);
    var raw_target = target;
    raw_target.secure = false;
    let open_error = http::open(session, raw_target);
    if open_error.code != 0 { return open_error; }
    if !tls::ok(session.ctx) {
        http::hangup(session);
        return w2_http_client_policy_error("tls");
    }
    session.c = tls::connect(session.ctx, server_name);
    if !tls::ok(session.c) {
        http::hangup(session);
        return w2_http_client_policy_error("tls");
    }
    let handshake_error = http::handshake(session);
    if handshake_error.code != 0 {
        http::hangup(session);
        return handshake_error;
    }
    return w2_http_client_no_error();
}

fn w2_http_client_open_socks5_tunnel(
    session:       http::Session&,
    proxy:         http::Url,
    target:        http::Url,
    username:      const u8[:],
    password:      const u8[:],
    authenticated: bool,
) -> http::Error {
    http::hangup(session);
    let socket, connect_error = http::connect(proxy.host, proxy.port, session.ms);
    if connect_error.code != 0 { return connect_error; }
    session.s = socket;

    var greeting:        u8[3] = [5, 1, 0];
    var expected_method: u8    = 0;
    if authenticated {
        expected_method = 2;
        greeting[2] = 2;
    }
    let greeting_error = http::send_all(session.s, greeting, session.ms);
    if greeting_error.code != 0 {
        http::hangup(session);
        return greeting_error;
    }
    var greeting_response: u8[2] = [0; 2];
    if !w2_http_client_socks5_receive_exact(session, greeting_response, 2) ||
        greeting_response[0] != 5 || greeting_response[1] != expected_method {
        http::hangup(session);
        return w2_http_client_policy_error("SOCKS5 greeting");
    }

    if authenticated {
        var auth_request: u8[>..] = [];
        auth_request.push(1);
        auth_request.push(username.len as! u8);
        auth_request.append(username);
        auth_request.push(password.len as! u8);
        auth_request.append(password);
        let auth_send_error = http::send_all(session.s, auth_request, session.ms);
        if auth_send_error.code != 0 {
            http::hangup(session);
            return auth_send_error;
        }
        var auth_response: u8[2] = [0; 2];
        if !w2_http_client_socks5_receive_exact(session, auth_response, 2) ||
            auth_response[0] != 1 || auth_response[1] != 0 {
            http::hangup(session);
            return w2_http_client_policy_error("SOCKS5 authentication");
        }
    }

    var connect_request: u8[>..] = [];
    connect_request.push(5);
    connect_request.push(1);
    connect_request.push(0);
    let address, is_literal = http::address(target.host);
    if is_literal {
        if find(target.host, ":") >= 0 {
            connect_request.push(4);
            connect_request.append(address.ip);
        } else {
            connect_request.push(1);
            connect_request.append(address.ip[12..16]);
        }
    } else {
        if target.host.len == 0 || target.host.len > 255 {
            http::hangup(session);
            return w2_http_client_policy_error("SOCKS5 target host");
        }
        connect_request.push(3);
        connect_request.push(target.host.len as! u8);
        connect_request.append(target.host);
    }
    connect_request.push(((target.port >> 8) & 0xff) as! u8);
    connect_request.push((target.port & 0xff) as! u8);
    let connect_send_error = http::send_all(session.s, connect_request, session.ms);
    if connect_send_error.code != 0 {
        http::hangup(session);
        return connect_send_error;
    }

    var reply: u8[4] = [0; 4];
    if !w2_http_client_socks5_receive_exact(session, reply, 4) ||
        reply[0] != 5 || reply[1] != 0 || reply[2] != 0 {
        http::hangup(session);
        return w2_http_client_policy_error("SOCKS5 CONNECT response");
    }
    var trailing_bytes = 0;
    if reply[3] == 1 {
        trailing_bytes = 6;
    } else if reply[3] == 4 {
        trailing_bytes = 18;
    } else if reply[3] == 3 {
        var domain_length: u8[1] = [0];
        if !w2_http_client_socks5_receive_exact(session, domain_length, 1) {
            http::hangup(session);
            return w2_http_client_policy_error("SOCKS5 CONNECT response");
        }
        trailing_bytes = (domain_length[0] as i64) + 2;
    } else {
        http::hangup(session);
        return w2_http_client_policy_error("SOCKS5 CONNECT response");
    }
    var trailing: u8[257] = [0; 257];
    if !w2_http_client_socks5_receive_exact(session, trailing[..trailing_bytes], trailing_bytes) {
        http::hangup(session);
        return w2_http_client_policy_error("SOCKS5 CONNECT response");
    }

    if target.secure {
        if !tls::ok(session.ctx) {
            http::hangup(session);
            return w2_http_client_policy_error("tls");
        }
        session.c = tls::connect(session.ctx, target.host);
        if !tls::ok(session.c) {
            http::hangup(session);
            return w2_http_client_policy_error("tls");
        }
        let handshake_error = http::handshake(session);
        if handshake_error.code != 0 {
            http::hangup(session);
            return handshake_error;
        }
    }
    // Mark this session as proxy-bound so a later direct http::open cannot
    // mistake the tunneled socket for a direct target connection.
    session.peer = "socks5";
    return w2_http_client_no_error();
}

fn w2_http_client_socks5_receive_exact(session: http::Session&, out: u8[:], size: i64) -> bool {
    var offset = 0;
    while offset < size {
        let count = http::recv(session.s, out[offset..size], session.ms);
        if count <= 0 { return false; }
        offset += count;
    }
    return true;
}

fn w2_http_client_open_proxy_tunnel<InfoCallback: fn(ClientCallbackEvent, const u8[:][>..]&) -> RedirectDecision>(
    session:               http::Session&,
    layer:                 ProxyTLSLayer&,
    proxy_url:             const u8[:],
    proxy:                 http::Url,
    target:                http::Url,
    authority:             const u8[:],
    headers:               const W2Http::HeaderField[:],
    response_header_limit: i64,
    proxy_authorization:   const u8[:],
) -> http::Error {
    var connect_lines:   u8[>..] = [];
    var connect_payload: u8[>..] = [];
    var connect_request = http::ClientRequest { lines: connect_lines, payload: connect_payload };
    var has_user_agent = false;
    for field in headers {
        if field.HasValue && w2_http_client_header_name_equal(field.Name, "User-Agent") {
            has_user_agent = true;
        }
    }
    if has_user_agent {
        for field in headers {
            if field.HasValue && w2_http_client_header_name_equal(field.Name, "User-Agent") {
                http::header(connect_request, field.Name, field.Value);
            }
        }
    } else {
        http::header(connect_request, "User-Agent", "goose-http");
    }
    for field in headers {
        if !field.HasValue || w2_http_client_header_name_equal(field.Name, "User-Agent") ||
            proxy_authorization.len > 0 && w2_http_client_header_name_equal(field.Name, "Proxy-Authorization") {
            continue;
        }
        http::header(connect_request, field.Name, field.Value);
    }
    if proxy_authorization.len > 0 {
        http::header(connect_request, "Proxy-Authorization", proxy_authorization);
    }
    if connect_request.refused.len > 0 { return w2_http_client_policy_error("proxy CONNECT header"); }

    let open_error = http::open(session, proxy);
    if open_error.code != 0 { return open_error; }

    var connect_wire: u8[>..] = [];
    format(connect_wire, "CONNECT ", authority, " HTTP/1.1\r\nHost: ", authority, "\r\n");
    connect_wire.append(connect_request.lines);
    connect_wire.append("\r\n");
    let write_error = http::put(session, connect_wire);
    if write_error.code != 0 {
        http::hangup(session);
        return write_error;
    }

    var raw:    u8[>..]   = [];
    var buffer: u8[16384] = [0; 16384];
    loop {
        let count, read_error = http::take(session, buffer);
        if read_error.code != 0 {
            http::hangup(session);
            return read_error;
        }
        if count == 0 {
            http::hangup(session);
            return w2_http_client_policy_error("proxy CONNECT response");
        }
        if raw.len + count > response_header_limit {
            http::hangup(session);
            return w2_http_client_policy_error("proxy CONNECT response headers exceeded");
        }
        raw.append(buffer[..count]);
        let header_end = find(raw, "\r\n\r\n");
        if header_end < 0 { continue; }
        let response_head = raw[..header_end + 4];
        if !starts_with(response_head, "HTTP/1.0 ") && !starts_with(response_head, "HTTP/1.1 ") {
            http::hangup(session);
            return w2_http_client_policy_error("proxy CONNECT response");
        }
        let status = w2_http_response_status_code(response_head);
        let status_end = find(response_head, "\r\n");
        let response_headers_end = find(response_head, "\r\n\r\n");
        if status < 0 || status_end < 0 || response_headers_end < 0 {
            http::hangup(session);
            return w2_http_client_policy_error("proxy CONNECT response");
        }
        let raw_headers: const u8[:] = if response_headers_end <= status_end + 2 { "" }
        else { response_head[status_end + 2..response_headers_end] };
        var callback_cookies: const u8[:][>..] = [];
        let callback_event = w2_http_client_proxy_connect_response_callback_event(
            proxy_url, authority, status, raw_headers,
        );
        let callback_decision = InfoCallback(callback_event, callback_cookies);
        if callback_decision.Action == RedirectAction.Reject {
            http::hangup(session);
            return w2_http_client_policy_error(
                if callback_decision.Error.len > 0 { callback_decision.Error }
                else { "proxy CONNECT response callback" },
            );
        }
        if callback_decision.Action != RedirectAction.Follow {
            http::hangup(session);
            return w2_http_client_policy_error("invalid proxy CONNECT response callback decision");
        }
        if status != 200 {
            http::hangup(session);
            return w2_http_client_policy_error("proxy CONNECT rejected");
        }

        let buffered_tls = raw[header_end + 4..];
        if proxy.secure {
            if !tls::ok(session.ctx) { return w2_http_client_policy_error("tls"); }
            layer.outer = session.c;
            layer.active = true;
            session.c = tls::Conn { .. };
            let inner = tls::connect(session.ctx, target.host);
            if !tls::ok(inner) { return w2_http_client_policy_error("tls"); }
            session.c = inner;
            let handshake_error = w2_http_client_nested_tls_handshake(session, layer, buffered_tls);
            if handshake_error.code != 0 { return handshake_error; }
        } else {
            if !tls::ok(session.ctx) { return w2_http_client_policy_error("tls"); }
            session.c = tls::connect(session.ctx, target.host);
            if !tls::ok(session.c) { return w2_http_client_policy_error("tls"); }
            if buffered_tls.len > 0 && tls::feed(session.c, buffered_tls) != buffered_tls.len {
                return w2_http_client_policy_error("tls");
            }
            let handshake_error = http::handshake(session);
            if handshake_error.code != 0 { return handshake_error; }
        }
        return w2_http_client_no_error();
    }
}

fn w2_http_client_proxy_form_request(
    wire:            const u8[:],
    absolute_target: const u8[:],
    out:             u8[>..]&,
) -> bool {
    let line_end = find(wire, "\r\n");
    if line_end < 0 { return false; }
    let method_end = find(wire[..line_end], " ");
    if method_end <= 0 { return false; }
    let target_start = method_end + 1;
    let target_end = find(wire[target_start..line_end], " ");
    if target_end < 0 { return false; }
    out.append(wire[..target_start]);
    out.append(absolute_target);
    out.append(wire[target_start + target_end..]);
    return true;
}

// Strip URL userinfo before parsing or sending and return its Basic auth value.
fn w2_http_client_prepare_url_userinfo(
    raw_url: const u8[:], normalized_url: u8[>..]&, authorization: u8[>..]&,
) -> bool {
    normalized_url = [];
    normalized_url.append(raw_url);
    authorization = [];
    let scheme_separator = find(raw_url, "://");
    if scheme_separator < 0 { return true; }
    let authority_start = scheme_separator + 3;
    var authority_end = authority_start;
    while authority_end < raw_url.len && raw_url[authority_end] != '/' &&
        raw_url[authority_end] != '?' && raw_url[authority_end] != '#' {
        authority_end++;
    }
    var at = -1;
    for index in authority_end - authority_start {
        if raw_url[authority_start + index] == '@' { at = authority_start + index; }
    }
    if at < 0 { return true; }

    let user_info = raw_url[authority_start..at];
    let password_separator = find(user_info, ":");
    let encoded_username: const u8[:] = if password_separator < 0 { user_info }
    else { user_info[..password_separator] };
    let encoded_password: const u8[:] = if password_separator < 0 { "" }
    else { user_info[password_separator + 1..] };
    var username: u8[>..] = [];
    var password: u8[>..] = [];
    if !http::decode(encoded_username, username, false) || !http::decode(encoded_password, password, false) {
        return false;
    }
    authorization = W2Http::BasicAuthHeaderValue(username, password);
    normalized_url = [];
    normalized_url.append(raw_url[..authority_start]);
    normalized_url.append(raw_url[at + 1..]);
    return true;
}

fn w2_http_client_append_proxy_authorization(
    wire: const u8[:], proxy_authorization: const u8[:], out: u8[>..]&,
) -> bool {
    let header_end = find(wire, "\r\n\r\n");
    if header_end < 0 { return false; }
    out = [];
    out.append(wire[..header_end]);
    out.append("\r\nProxy-Authorization: ");
    out.append(proxy_authorization);
    out.append("\r\n\r\n");
    out.append(wire[header_end + 4..]);
    return true;
}

// net/http removes these wire-only fields after transparent decoding. Keep all
// other response fields in their original order and spelling.
fn w2_http_client_remove_gzip_headers(response: http::ClientResponse&) {
    var fields: u8[>..] = [];
    var position = 0;
    while position < response.fields.len {
        let relative_end = find(response.fields[position..], "\r\n");
        if relative_end < 0 { break; }
        let end = position + relative_end;
        let line = response.fields[position..end];
        let colon = find(line, ":");
        let remove = colon > 0 && (
            w2_http_client_header_name_equal(line[..colon], "Content-Encoding") ||
            w2_http_client_header_name_equal(line[..colon], "Content-Length")
        );
        if !remove { fields.append(line); fields.append("\r\n"); }
        position = end + 2;
    }
    response.fields.clear();
    response.fields.append(fields);
}

fn w2_http_client_ascii_equal_fold(left: const u8[:], right: const u8[:]) -> bool {
    if left.len != right.len { return false; }
    for index in left.len {
        if w2_http_client_ascii_lower(left[index]) != w2_http_client_ascii_lower(right[index]) { return false; }
    }
    return true;
}

fn w2_http_client_expects_continue(headers: const W2Http::HeaderField[:]) -> bool {
    for field in headers {
        if !field.HasValue || !w2_http_client_header_name_equal(field.Name, "Expect") { continue; }
        var token_start = 0;
        loop {
            let relative_end = find(field.Value[token_start..], ",");
            let token_end = if relative_end < 0 { field.Value.len } else { token_start + relative_end };
            if w2_http_client_header_name_equal(w2_http_client_trim_ows(field.Value[token_start..token_end]), "100-continue") {
                return true;
            }
            if relative_end < 0 { break; }
            token_start = token_end + 1;
        }
    }
    return false;
}

fn w2_http_client_scan_informational<InfoCallback: fn(ClientCallbackEvent, const u8[:][>..]&) -> RedirectDecision>(
    raw:   const u8[:],
    start: i64,
    limit: i64,
) -> i64, i64, bool, http::Error {
    var scan = start;
    var got_continue = false;
    loop {
        let relative_end = find(raw[scan..], "\r\n\r\n");
        if relative_end < 0 {
            if raw.len - scan > limit { return scan, 0, got_continue, w2_http_client_policy_error("response headers exceeded"); }
            return scan, 0, got_continue, w2_http_client_no_error();
        }
        let header_end = scan + relative_end + 4;
        let head = raw[scan..header_end];
        if head.len > limit { return scan, 0, got_continue, w2_http_client_policy_error("response headers exceeded"); }
        let status = w2_http_response_status_code(head);
        if status < 0 { return scan, 0, got_continue, w2_http_client_no_error(); }
        if status < 100 || status >= 200 || status == 101 {
            return scan, status, got_continue, w2_http_client_no_error();
        }
        let status_end = find(head, "\r\n");
        let header_end_offset = find(head, "\r\n\r\n");
        if status_end < 0 || header_end_offset < 0 {
            return scan, 0, got_continue, w2_http_client_policy_error("response");
        }
        let raw_headers = head[status_end + 2..header_end_offset];
        var callback_cookies: const u8[:][>..] = [];
        let callback_event = w2_http_client_informational_callback_event(status, raw_headers);
        let decision = InfoCallback(callback_event, callback_cookies);
        if decision.Action == RedirectAction.Reject {
            return scan, 0, got_continue, w2_http_client_policy_error(
                if decision.Error.len > 0 { decision.Error } else { "informational response callback" },
            );
        }
        if decision.Action != RedirectAction.Follow {
            return scan, 0, got_continue, w2_http_client_policy_error("invalid informational callback decision");
        }
        if status == 100 { got_continue = true; }
        scan = header_end;
    }
}

fn w2_http_client_wait_for_continue<InfoCallback: fn(ClientCallbackEvent, const u8[:][>..]&) -> RedirectDecision>(
    session:                 http::Session&,
    proxy_tls_layer:         ProxyTLSLayer&,
    raw:                     u8[>..]&,
    headers:                 const W2Http::HeaderField[:],
    response_header_limit:   i64,
    response_header_state:   ResponseHeaderLimitState&,
    expect_continue_timeout: i64,
    deliver_1xx:             bool,
    client_deadline_ms:      i64,
) -> bool, i64, http::Error {
    let session_timeout = session.ms;
    let deadline = http::net_clock_ms() + expect_continue_timeout;
    var header_scan = 0;
    var buffer: u8[16384] = [0; 16384];
    loop {
        let remaining = deadline - http::net_clock_ms();
        if remaining <= 0 { return true, header_scan, http::Error { .. }; }
        var wait_ms = if session_timeout < 0 || remaining < session_timeout { remaining } else { session_timeout };
        var client_deadline_limited = false;
        if client_deadline_ms > 0 {
            let client_remaining = client_deadline_ms - http::net_clock_ms();
            if client_remaining <= 0 { return false, header_scan, w2_http_client_client_timeout_error(); }
            if client_remaining < wait_ms {
                wait_ms = client_remaining;
                client_deadline_limited = true;
            }
        }
        session.ms = wait_ms;
        let count, read_error = w2_http_client_take(session, proxy_tls_layer, buffer);
        session.ms = session_timeout;
        if read_error.code != 0 {
            if read_error.code == http::ETIMEDOUT {
                if client_deadline_limited { return false, header_scan, w2_http_client_client_timeout_error(); }
                if session_timeout < 0 || remaining <= session_timeout {
                    return true, header_scan, http::Error { .. };
                }
            }
            return false, header_scan, read_error;
        }
        if count == 0 { return false, header_scan, w2_http_client_policy_error("response"); }
        raw.append(buffer[..count]);
        if deliver_1xx {
            let next_scan, final_status, got_continue, scan_error = w2_http_client_scan_informational(
                raw, header_scan, response_header_limit,
            ) { event, cookies => InfoCallback(event, cookies) };
            header_scan = next_scan;
            if scan_error.code != 0 { return false, header_scan, scan_error; }
            if got_continue { return true, header_scan, w2_http_client_no_error(); }
            if final_status >= 200 || final_status == 101 {
                let close = w2_http_client_response_head_closes(raw[header_scan..]) ||
                    w2_http_client_request_connection_closes(headers);
                return !close, header_scan, w2_http_client_no_error();
            }
        } else {
            if w2_http_client_response_header_limit_exceeded(raw, response_header_limit, response_header_state) {
                return false, header_scan, w2_http_client_policy_error("response headers exceeded");
            }
            loop {
                let relative_end = find(raw[header_scan..], "\r\n\r\n");
                if relative_end < 0 { break; }
                let header_end = header_scan + relative_end + 4;
                let head = raw[header_scan..header_end];
                header_scan = header_end;
                let status = w2_http_response_status_code(head);
                if status < 0 { return false, header_scan, w2_http_client_policy_error("response"); }
                if status == 100 { return true, header_scan, http::Error { .. }; }
                if status >= 100 && status < 200 && status != 101 { continue; }
                if status >= 200 || status == 101 {
                    let close = w2_http_client_response_head_closes(head) ||
                        w2_http_client_request_connection_closes(headers);
                    return !close, header_scan, http::Error { .. };
                }
                return false, header_scan, w2_http_client_policy_error("response");
            }
        }
    }
}

fn w2_http_client_response_head_closes(head: const u8[:]) -> bool {
    let status_end = find(head, "\r\n");
    let header_end = find(head, "\r\n\r\n");
    if status_end < 0 || header_end < 0 { return true; }
    let status_line = head[..status_end];
    var has_keep_alive = false;
    var line_start = status_end + 2;
    while line_start < header_end {
        let relative_end = find(head[line_start..header_end], "\r\n");
        let line_end = if relative_end < 0 { header_end } else { line_start + relative_end };
        let line = head[line_start..line_end];
        let colon = find(line, ":");
        if colon > 0 && w2_http_client_header_name_equal(line[..colon], "Connection") {
            let value = w2_http_client_trim_ows(line[colon + 1..]);
            if w2_http_client_connection_has_close(value) { return true; }
            has_keep_alive = w2_http_client_connection_has_token(value, "keep-alive");
        }
        if relative_end < 0 { break; }
        line_start = line_end + 2;
    }
    return starts_with(status_line, "HTTP/1.0") && !has_keep_alive;
}

fn w2_http_client_response_header_limit_exceeded(
    raw:   const u8[:],
    limit: i64,
    state: ResponseHeaderLimitState&,
) -> bool {
    if state.Complete { return false; }
    loop {
        let relative_end = find(raw[state.SearchFrom..], "\r\n\r\n");
        if relative_end < 0 {
            let pending_bytes = state.Counted + raw.len - state.PendingFrom;
            if pending_bytes > limit { return true; }
            state.SearchFrom = if raw.len > 3 { raw.len - 3 } else { state.PendingFrom };
            if state.SearchFrom < state.PendingFrom { state.SearchFrom = state.PendingFrom; }
            return false;
        }

        let header_end = state.SearchFrom + relative_end + 4;
        state.Counted += header_end - state.PendingFrom;
        if state.Counted > limit { return true; }
        let status = w2_http_response_status_code(raw[state.PendingFrom..header_end]);
        state.PendingFrom = header_end;
        state.SearchFrom = header_end;
        if status < 100 || status >= 200 || status == 101 {
            state.Complete = true;
            return false;
        }
        if state.SearchFrom == raw.len { return false; }
    }
}

fn w2_http_client_header(headers: const W2Http::HeaderField[:], name: const u8[:]) -> const u8[:], bool {
    for field in headers {
        if w2_http_client_header_name_equal(field.Name, name) {
            return if field.HasValue { field.Value } else { "" }, field.HasValue;
        }
    }
    return "", false;
}

fn w2_http_client_request_connection_closes(headers: const W2Http::HeaderField[:]) -> bool {
    for field in headers {
        if w2_http_client_header_name_equal(field.Name, "Connection") && field.HasValue &&
            w2_http_client_connection_has_close(field.Value) { return true; }
    }
    return false;
}

fn w2_http_client_connection_has_close(value: const u8[:]) -> bool {
    return w2_http_client_connection_has_token(value, "close");
}

fn w2_http_client_connection_has_token(value: const u8[:], want: const u8[:]) -> bool {
    var token_start = 0;
    loop {
        let relative_end = find(value[token_start..], ",");
        let token_end = if relative_end < 0 { value.len } else { token_start + relative_end };
        var trimmed_start = token_start;
        var trimmed_end = token_end;
        while trimmed_start < trimmed_end &&
            (value[trimmed_start] == ' ' || value[trimmed_start] == '\t') { trimmed_start++; }
        while trimmed_end > trimmed_start &&
            (value[trimmed_end - 1] == ' ' || value[trimmed_end - 1] == '\t') { trimmed_end--; }
        if w2_http_client_header_name_equal(value[trimmed_start..trimmed_end], want) { return true; }
        if relative_end < 0 { break; }
        token_start = token_end + 1;
    }
    return false;
}

fn w2_http_client_cookie_header(
    headers:                      const W2Http::HeaderField[:],
    jar_cookies:                  const u8[:][>..]&,
    explicit_cookie_override:     const u8[:],
    has_explicit_cookie_override: bool,
    strip_sensitive_headers:      bool,
) -> u8[>..], bool {
    let cookie_count = jar_cookies.len / 3;
    if cookie_count == 0 {
        if has_explicit_cookie_override && !strip_sensitive_headers {
            return str(explicit_cookie_override), true;
        }
        return [], false;
    }

    var result: u8[>..] = [];
    if !strip_sensitive_headers {
        if has_explicit_cookie_override { result = str(explicit_cookie_override); }
        else {
            let existing, _ = w2_http_client_header(headers, "Cookie");
            result = str(existing);
        }
    }
    for cookie_index in cookie_count {
        let offset = cookie_index * 3;
        let next_result = W2Http::AddCookieHeaderValue(
            result,
            jar_cookies[offset],
            jar_cookies[offset + 1],
            jar_cookies[offset + 2] == "true",
        );
        result = copy(next_result);
    }
    return result, true;
}

fn w2_http_client_explicit_cookie_pairs(headers: const W2Http::HeaderField[:]) -> const u8[:][>..] {
    var pairs: const u8[:][>..] = [];
    for field in headers {
        if !field.HasValue || !w2_http_client_header_name_equal(field.Name, "Cookie") { continue; }
        var start = 0;
        for index in field.Value.len {
            if field.Value[index] == ';' {
                w2_http_client_append_explicit_cookie_pair(pairs, field.Value[start..index]);
                start = index + 1;
            }
        }
        w2_http_client_append_explicit_cookie_pair(pairs, field.Value[start..]);
    }
    return pairs;
}

fn w2_http_client_append_explicit_cookie_pair(pairs: const u8[:][>..]&, raw: const u8[:]) {
    let pair = w2_http_client_trim_ows(raw);
    let equals = find(pair, "=");
    if equals <= 0 { return; }
    let name = pair[..equals];
    var value = pair[equals + 1..];
    if value.len >= 2 && value[0] == '"' && value[value.len - 1] == '"' {
        value = value[1..value.len - 1];
    }
    if !W2Http::CookieValid(false, name, value, "", "", false, 0, false, false) { return; }
    pairs.push(pair);
}

fn w2_http_client_trim_ows(value: const u8[:]) -> const u8[:] {
    var start = 0;
    var end = value.len;
    while start < end && (value[start] == ' ' || value[start] == '\t') { start++; }
    while end > start && (value[end - 1] == ' ' || value[end - 1] == '\t') { end--; }
    return value[start..end];
}

fn w2_http_client_remove_explicit_cookie_pairs(
    pairs:                 const u8[:][>..]&,
    removed_flags:         bool[>..]&,
    response_cookie_lines: const u8[:][>..]&,
) -> bool {
    var changed = false;
    for pair_index in pairs.len {
        if removed_flags[pair_index] { continue; }
        let pair = pairs[pair_index];
        let equals = find(pair, "=");
        if equals <= 0 { continue; }
        let name = pair[..equals];
        var remove = false;
        for line in response_cookie_lines {
            let cookie, error_code = W2Http::ParseSetCookie(line);
            if error_code == 0 && W2Http::ParsedSetCookieName(cookie) == name {
                remove = true;
                break;
            }
        }
        if remove {
            removed_flags[pair_index] = true;
            changed = true;
        }
    }
    return changed;
}

fn w2_http_client_cookie_pair_less(left: const u8[:], right: const u8[:]) -> bool {
    let left_equals = find(left, "=");
    let right_equals = find(right, "=");
    if left_equals <= 0 { return false; }
    if right_equals <= 0 { return true; }
    let left_name = left[..left_equals];
    let right_name = right[..right_equals];
    let left_value = w2_http_client_explicit_cookie_value(left, left_equals);
    let right_value = w2_http_client_explicit_cookie_value(right, right_equals);
    let left_length = left_name.len + 1 + left_value.len;
    let right_length = right_name.len + 1 + right_value.len;
    var length = left_length;
    if right_length < length { length = right_length; }
    for index in length {
        let left_byte = if index < left_name.len { left_name[index] }
            else if index == left_name.len { '=' }
            else { left_value[index - left_name.len - 1] };
        let right_byte = if index < right_name.len { right_name[index] }
            else if index == right_name.len { '=' }
            else { right_value[index - right_name.len - 1] };
        if left_byte != right_byte { return left_byte < right_byte; }
    }
    return left_length < right_length;
}

fn w2_http_client_explicit_cookie_value(pair: const u8[:], equals: i64) -> const u8[:] {
    var value = pair[equals + 1..];
    if value.len >= 2 && value[0] == '"' && value[value.len - 1] == '"' {
        value = value[1..value.len - 1];
    }
    return value;
}

fn w2_http_client_join_explicit_cookie_pairs(
    pairs: const u8[:][>..]&, removed_flags: bool[>..]&,
) -> u8[>..] {
    var sorted_pairs: const u8[:][>..] = [];
    for pair_index in pairs.len {
        if !removed_flags[pair_index] { sorted_pairs.push(pairs[pair_index]); }
    }
    sort(sorted_pairs) { left, right => w2_http_client_cookie_pair_less(left, right) };
    var result: u8[>..] = [];
    for pair in sorted_pairs {
        let equals = find(pair, "=");
        if equals <= 0 { continue; }
        if result.len > 0 { result.append("; "); }
        result.append(pair[..equals]);
        result.push('=');
        result.append(w2_http_client_explicit_cookie_value(pair, equals));
    }
    return result;
}

// ResponseCookieLines adapts the response's raw field lines to the same
// validation and GODEBUG-aware cookie limit used by net/http.Response.Cookies.
fn ResponseCookieLines(response: const http::ClientResponse&) -> const u8[:][>..] {
    var values: const u8[:][>..] = [];
    var position = 0;
    var cookie_count = 0;
    let max_cookies = W2Http::CookieMaxNum();
    while position < response.fields.len {
        let line_end = find(response.fields[position..], "\r\n");
        if line_end < 0 { break; }
        let line = response.fields[position..position + line_end];
        let colon = find(line, ":");
        if colon > 0 && w2_http_client_header_name_equal(line[..colon], "Set-Cookie") {
            cookie_count++;
            if max_cookies != 0 && cookie_count > max_cookies { return []; }
            var start = colon + 1;
            while start < line.len && (line[start] == ' ' || line[start] == '\t') { start++; }
            var end = line.len;
            while end > start && (line[end - 1] == ' ' || line[end - 1] == '\t') { end--; }
            let value = line[start..end];
            let _, error_code = W2Http::ParseSetCookie(value);
            if error_code == 0 { values.push(value); }
        }
        position += line_end + 2;
    }
    return values;
}

fn w2_http_client_sensitive_header(name: const u8[:]) -> bool {
    return w2_http_client_header_name_equal(name, "Authorization") ||
        w2_http_client_header_name_equal(name, "Www-Authenticate") ||
        w2_http_client_header_name_equal(name, "Cookie") ||
        w2_http_client_header_name_equal(name, "Cookie2") ||
        w2_http_client_header_name_equal(name, "Proxy-Authorization") ||
        w2_http_client_header_name_equal(name, "Proxy-Authenticate");
}

fn w2_http_client_body_header(name: const u8[:]) -> bool {
    return w2_http_client_header_name_equal(name, "Content-Encoding") ||
        w2_http_client_header_name_equal(name, "Content-Language") ||
        w2_http_client_header_name_equal(name, "Content-Location") ||
        w2_http_client_header_name_equal(name, "Content-Type");
}

fn w2_http_client_host_equal(left: const u8[:], right: const u8[:]) -> bool {
    if left.len != right.len { return false; }
    for index in left.len {
        if w2_http_client_ascii_lower(left[index]) != w2_http_client_ascii_lower(right[index]) { return false; }
    }
    return true;
}

fn w2_http_client_no_error() -> http::Error { return http::Error { call: "", code: 0 }; }

fn w2_http_client_policy_error(call: const u8[:]) -> http::Error {
    return http::Error { call: call, code: 22 };
}

fn w2_http_client_response_header_timeout_error() -> http::Error {
    return http::Error { call: "timeout awaiting response headers", code: http::ETIMEDOUT };
}

fn w2_http_client_client_timeout_error() -> http::Error {
    return http::Error { call: "Client.Timeout exceeded", code: http::ETIMEDOUT };
}

fn w2_http_client_apply_client_deadline(session: http::Session&, deadline_ms: i64) -> bool {
    if deadline_ms <= 0 { return false; }
    let remaining = deadline_ms - http::net_clock_ms();
    if remaining <= 0 { return true; }
    if session.ms < 0 || remaining < session.ms { session.ms = remaining; }
    return false;
}

fn w2_http_client_client_deadline_wins(session_timeout_ms: i64, deadline_ms: i64) -> bool {
    if deadline_ms <= 0 { return false; }
    let remaining = deadline_ms - http::net_clock_ms();
    return remaining > 0 && (session_timeout_ms < 0 || remaining < session_timeout_ms);
}

fn w2_http_response_needs_normalization(raw: const u8[:]) -> bool {
    let status_end = find(raw, "\r\n");
    if status_end < 0 { return false; }
    let status_line = raw[..status_end];
    if starts_with(status_line, "HTTP/1.0  ") || starts_with(status_line, "HTTP/1.1  ") { return true; }
    if w2_http_response_version_needs_normalization(status_line) { return true; }
    if w2_http_response_status_needs_normalization(raw) >= 0 { return true; }
    if w2_http_response_has_chunked_trailer(raw) { return true; }

    var line_start = status_end + 2;
    while line_start + 1 < raw.len {
        if raw[line_start] == '\r' && raw[line_start + 1] == '\n' { return false; }
        let line_length = find(raw[line_start..], "\r\n");
        if line_length < 0 { return false; }
        let line = raw[line_start..line_start + line_length];
        if line.len > 0 && (line[0] == ' ' || line[0] == '\t') { return true; }
        let colon = find(line, ":");
        if colon > 0 {
            let name = line[..colon];
            if w2_http_response_header_name_needs_normalization(name) { return true; }
            if starts_with(status_line, "HTTP/1.0 ") && w2_http_client_header_name_equal(name, "Transfer-Encoding") {
                return true;
            }
        }
        line_start += line_length + 2;
    }
    return false;
}

fn w2_http_response_header_name_needs_normalization(name: const u8[:]) -> bool {
    // A leading space belongs to obsolete continuation syntax, not a field
    // name encoding, so leave that line for the parser to handle.
    if name.len == 0 || name[0] == ' ' { return false; }
    for byte in name {
        if byte == '%' || byte == ' ' { return true; }
    }
    return false;
}

fn w2_http_response_header_name_for_parser(name: const u8[:]) -> u8[>..] {
    if !w2_http_response_header_name_needs_normalization(name) { return str(name); }
    var normalized: u8[>..] = [];
    for byte in name {
        if byte == ' ' { normalized.append("%20"); }
        else if byte == '%' { normalized.append("%25"); }
        else { normalized.push(byte); }
    }
    return normalized;
}

fn w2_http_normalize_response(raw: const u8[:]) -> u8[>..] {
    let status_end = find(raw, "\r\n");
    guard status_end >= 0 else { return str(raw); }
    let status_line = raw[..status_end];
    let double_space = starts_with(status_line, "HTTP/1.0  ") || starts_with(status_line, "HTTP/1.1  ");
    let normalize_version = w2_http_response_version_needs_normalization(status_line);
    let ignore_transfer_encoding = starts_with(status_line, "HTTP/1.0 ");
    let remove_trailer_declaration = w2_http_response_has_chunked_trailer(raw);

    var normalized:        u8[>..] = [];
    var normalized_status: u8[>..] = [];
    if normalize_version {
        normalized_status.append("HTTP/1.1");
        normalized_status.append(status_line[8..]);
    } else if double_space {
        normalized_status.append(status_line[..9]);
        normalized_status.append(status_line[10..]);
    } else {
        normalized_status.append(status_line);
    }
    if w2_http_response_status_needs_normalization(raw) >= 0 {
        let status_start = w2_http_status_code_start(normalized_status);
        normalized.append(normalized_status[..status_start]);
        normalized.append("200");
        normalized.append(normalized_status[status_start + 3..]);
    } else {
        normalized.append(normalized_status);
    }
    normalized.append("\r\n");

    var line_start = status_end + 2;
    var pending_header: u8[>..] = [];
    var has_pending_header = false;
    var skip_pending_header = false;
    loop {
        if line_start + 1 < raw.len && raw[line_start] == '\r' && raw[line_start + 1] == '\n' {
            if has_pending_header && !skip_pending_header {
                normalized.append(pending_header);
                normalized.append("\r\n");
            }
            normalized.append("\r\n");
            let remainder = raw[line_start + 2..];
            if remove_trailer_declaration {
                normalized.append(w2_http_remove_final_chunked_trailer_declaration(remainder));
            } else {
                normalized.append(remainder);
            }
            break;
        }
        let line_length = find(raw[line_start..], "\r\n");
        if line_length < 0 {
            if has_pending_header && !skip_pending_header {
                normalized.append(pending_header);
                normalized.append("\r\n");
            }
            normalized.append(raw[line_start..]);
            break;
        }
        let line = raw[line_start..line_start + line_length];
        if line.len > 0 && (line[0] == ' ' || line[0] == '\t') {
            if has_pending_header && !skip_pending_header {
                pending_header.push(' ');
                pending_header.append(w2_http_client_trim_ows(line));
            } else if !has_pending_header {
                // Preserve an orphan continuation so goose-http rejects it.
                pending_header.append(line);
                has_pending_header = true;
            }
        } else {
            if has_pending_header && !skip_pending_header {
                normalized.append(pending_header);
                normalized.append("\r\n");
            }
            pending_header.clear();
            has_pending_header = true;
            let colon = find(line, ":");
            let skip_transfer_encoding = ignore_transfer_encoding && colon > 0
                && w2_http_client_header_name_equal(line[..colon], "Transfer-Encoding");
            let skip_trailer = remove_trailer_declaration && colon > 0
                && w2_http_client_header_name_equal(line[..colon], "Trailer");
            skip_pending_header = skip_transfer_encoding || skip_trailer;
            if !skip_pending_header {
                if colon > 0 && w2_http_response_header_name_needs_normalization(line[..colon]) {
                    pending_header.append(w2_http_response_header_name_for_parser(line[..colon]));
                    pending_header.append(line[colon..]);
                } else {
                    pending_header.append(line);
                }
            }
        }
        line_start += line_length + 2;
    }
    return normalized;
}

fn w2_http_response_has_chunked_trailer(raw: const u8[:]) -> bool {
    var message_start = 0;
    var status_end = -1;
    var header_end = -1;
    loop {
        if message_start >= raw.len { return false; }
        let relative_header_end = find(raw[message_start..], "\r\n\r\n");
        if relative_header_end < 0 { return false; }
        header_end = message_start + relative_header_end;
        status_end = find(raw[message_start..header_end + 2], "\r\n");
        if status_end < 0 { return false; }
        status_end += message_start;
        let code = w2_http_response_status_code(raw[message_start..header_end + 4]);
        if code >= 100 && code < 200 && code != 101 {
            message_start = header_end + 4;
            continue;
        }
        break;
    }
    if starts_with(raw[message_start..status_end], "HTTP/1.0 ") { return false; }
    var chunked = false;
    var has_trailer = false;
    var line_start = status_end + 2;
    while line_start < header_end {
        let line_length = find(raw[line_start..header_end], "\r\n");
        let line_end = if line_length < 0 { header_end } else { line_start + line_length };
        let line = raw[line_start..line_end];
        let colon = find(line, ":");
        if colon > 0 {
            let name = line[..colon];
            let value = w2_http_client_trim_ows(line[colon + 1..]);
            if w2_http_client_header_name_equal(name, "Transfer-Encoding") {
                chunked = w2_http_client_ascii_equal_fold(value, "chunked");
            } else if w2_http_client_header_name_equal(name, "Trailer") {
                has_trailer = true;
            }
        }
        if line_length < 0 { break; }
        line_start = line_end + 2;
    }
    return chunked && has_trailer;
}

fn w2_http_remove_final_chunked_trailer_declaration(raw: const u8[:]) -> u8[>..] {
    var normalized: u8[>..] = [];
    var message_start = 0;
    loop {
        if message_start >= raw.len { return normalized; }
        let relative_header_end = find(raw[message_start..], "\r\n\r\n");
        if relative_header_end < 0 {
            normalized.append(raw[message_start..]);
            return normalized;
        }
        let header_end = message_start + relative_header_end;
        let relative_status_end = find(raw[message_start..header_end + 2], "\r\n");
        if relative_status_end < 0 {
            normalized.append(raw[message_start..]);
            return normalized;
        }
        let status_end = message_start + relative_status_end;
        let status = w2_http_response_status_code(raw[message_start..header_end + 4]);
        var chunked = false;
        var has_trailer = false;
        var line_start = status_end + 2;
        while line_start < header_end {
            let line_length = find(raw[line_start..header_end], "\r\n");
            let line_end = if line_length < 0 { header_end } else { line_start + line_length };
            let line = raw[line_start..line_end];
            let colon = find(line, ":");
            if colon > 0 {
                let name = line[..colon];
                let value = w2_http_client_trim_ows(line[colon + 1..]);
                if w2_http_client_header_name_equal(name, "Transfer-Encoding") {
                    chunked = w2_http_client_ascii_equal_fold(value, "chunked");
                } else if w2_http_client_header_name_equal(name, "Trailer") {
                    has_trailer = true;
                }
            }
            if line_length < 0 { break; }
            line_start = line_end + 2;
        }
        let is_interim = status >= 100 && status < 200 && status != 101;
        let remove_trailer = !is_interim && status != 101 && chunked && has_trailer;
        normalized.append(raw[message_start..status_end + 2]);
        line_start = status_end + 2;
        while line_start < header_end {
            let line_length = find(raw[line_start..header_end], "\r\n");
            let line_end = if line_length < 0 { header_end } else { line_start + line_length };
            let line = raw[line_start..line_end];
            let colon = find(line, ":");
            if !(remove_trailer && colon > 0 && w2_http_client_header_name_equal(line[..colon], "Trailer")) {
                normalized.append(line);
                normalized.append("\r\n");
            }
            if line_length < 0 { break; }
            line_start = line_end + 2;
        }
        normalized.append("\r\n");
        let after_headers = header_end + 4;
        if is_interim {
            message_start = after_headers;
            continue;
        }
        normalized.append(raw[after_headers..]);
        return normalized;
    }
}

fn w2_http_response_version_needs_normalization(status_line: const u8[:]) -> bool {
    let version_end = find(status_line, " ");
    if version_end != 8 { return false; }
    let version = status_line[..version_end];
    if version == "HTTP/1.0" || version == "HTTP/1.1" { return false; }
    if !starts_with(version, "HTTP/") || version[6] != '.' { return false; }
    if version[5] < '0' || version[5] > '9' || version[7] < '0' || version[7] > '9' { return false; }
    return true;
}

fn w2_http_short_fixed_response_body(
    raw:      const u8[:],
    response: const http::ClientResponse&,
    head:     bool,
    max_body: i64,
) -> u8[>..] {
    if head || response.status < 200 || response.status == 204 || response.status == 304 { return []; }
    let status_end = find(raw, "\r\n");
    let header_end = find(raw, "\r\n\r\n");
    if status_end < 0 || header_end < status_end { return []; }

    var content_length_count = 0;
    var line_start = status_end + 2;
    while line_start < header_end {
        let line_length = find(raw[line_start..header_end], "\r\n");
        let line_end = if line_length < 0 { header_end } else { line_start + line_length };
        let line = raw[line_start..line_end];
        if line.len == 0 || line[0] == ' ' || line[0] == '\t' { return []; }
        let colon = find(line, ":");
        if colon <= 0 { return []; }
        if w2_http_client_header_name_equal(line[..colon], "Transfer-Encoding") { return []; }
        if w2_http_client_header_name_equal(line[..colon], "Content-Length") { content_length_count++; }
        if line_length < 0 { break; }
        line_start = line_end + 2;
    }
    if content_length_count != 1 { return []; }

    let content_length, has_content_length = http::header(response, "Content-Length");
    if !has_content_length { return []; }
    let expected_length = w2_http_parse_limited_content_length(content_length, max_body);
    if expected_length < 0 { return []; }

    let body_start = header_end + 4;
    if body_start > raw.len { return []; }
    let body = raw[body_start..];
    if body.len == 0 || body.len >= expected_length { return []; }
    return str(body);
}

fn w2_http_parse_limited_content_length(value: const u8[:], limit: i64) -> i64 {
    if value.len == 0 { return -1; }
    var parsed: i64 = 0;
    for byte in value {
        if byte < '0' || byte > '9' { return -1; }
        let digit = byte - '0';
        if limit >= 0 && (parsed > limit / 10 || (parsed == limit / 10 && digit > limit % 10)) { return -1; }
        if parsed > 922337203685477580 { return -1; }
        parsed = parsed * 10 + digit;
        if parsed < 0 { return -1; }
    }
    return parsed;
}

fn w2_http_response_status_needs_normalization(raw: const u8[:]) -> i64 {
    let status_end = find(raw, "\r\n");
    if status_end < 0 { return -1; }
    let status_line = raw[..status_end];
    let status_start = w2_http_status_code_start(status_line);
    if status_start < 0 || status_start + 3 > status_line.len { return -1; }
    if status_start + 3 < status_line.len && status_line[status_start + 3] != ' ' { return -1; }
    var code: i64 = 0;
    for index in 3 {
        let byte = status_line[status_start + index];
        if byte < '0' || byte > '9' { return -1; }
        code = code * 10 + byte - '0';
    }
    return if code < 100 || code > 599 { code } else { -1 };
}

fn w2_http_status_code_start(status_line: const u8[:]) -> i64 {
    let version_end = find(status_line, " ");
    if version_end < 0 { return -1; }
    var status_start = version_end;
    while status_start < status_line.len && status_line[status_start] == ' ' { status_start++; }
    return status_start;
}

fn w2_http_client_header_name_equal(left: const u8[:], right: const u8[:]) -> bool {
    if left.len != right.len { return false; }
    for index in left.len {
        if w2_http_client_ascii_lower(left[index]) != w2_http_client_ascii_lower(right[index]) { return false; }
    }
    return true;
}

fn w2_http_client_ascii_lower(byte: u8) -> u8 {
    if byte >= 'A' && byte <= 'Z' { return byte + 32; }
    return byte;
}

// IDNAToASCII encodes Unicode domain labels with the RFC 3492 Punycode
// algorithm and lowercases ASCII output for canonical comparison. Input is
// expected to be valid UTF-8 and already normalized; this does not perform
// full UTS #46 mapping or NFC normalization.
fn IDNAToASCII(host: const u8[:]) -> u8[>..], bool {
    return w2_idna_host_to_ascii(host, true);
}

// IDNAPunycodeToASCII matches Go's PunycodeHostPort form used in a request's
// Host field: it encodes Unicode labels but preserves ASCII case.
fn IDNAPunycodeToASCII(host: const u8[:]) -> u8[>..], bool {
    return w2_idna_host_to_ascii(host, false);
}

// IDNALookupToASCII applies Go's lowercase, width, separator, ignored-codepoint,
// selected compatibility, and NFC mappings before encoding. Other UTS #46
// mappings and complete IDNA validation remain unsupported.
fn IDNALookupToASCII(host: const u8[:]) -> u8[>..], bool {
    let mapped_host, mapping_ok = w2_idna_lookup_map(host);
    if !mapping_ok { return [], false; }
    let normalized_host, normalization_ok = IDNAUnicode::NormalizeNFC(mapped_host);
    if !normalization_ok { return [], false; }
    let lower_host = S::ToLower(normalized_host);
    return IDNAToASCII(lower_host);
}

// w2_http_client_idna_lookup_host matches net/http's idnaASCII fallback: use
// the lookup A-label when valid, otherwise preserve the original Unicode host.
fn w2_http_client_idna_lookup_host(host: const u8[:]) -> u8[>..] {
    let ascii_host, valid = IDNALookupToASCII(host);
    if valid { return ascii_host; }
    return str(host);
}

fn w2_idna_lookup_map(host: const u8[:]) -> u8[>..], bool {
    if host.len == 0 || host.len > 255 { return [], false; }
    var mapped: u8[>..] = [];
    var position = 0;
    while position < host.len {
        let codepoint, next_position, valid = w2_idna_decode_utf8(host, position);
        if !valid { return [], false; }
        if w2_idna_lookup_disallowed_codepoint(codepoint) { return [], false; }
        if codepoint == 0x3002 || codepoint == 0xFF61 {
            mapped.push('.');
        } else if codepoint >= 0xFF01 && codepoint <= 0xFF5E {
            mapped.push((codepoint - 0xFEE0) as! u8);
        } else if codepoint == 0x00AA {
            mapped.append("a");
        } else if codepoint == 0x00BA {
            mapped.append("o");
        } else if codepoint == 0x00B5 {
            mapped.append("μ");
        } else if codepoint == 0x2160 {
            mapped.append("i");
        } else if codepoint == 0xFB01 {
            mapped.append("fi");
        } else if codepoint == 0x00B2 {
            mapped.append("2");
        } else if codepoint == 0x00B3 {
            mapped.append("3");
        } else if codepoint == 0x00B9 {
            mapped.append("1");
        } else if codepoint == 0x207F {
            mapped.append("n");
        } else if codepoint == 0xFB02 {
            mapped.append("fl");
        } else if codepoint == 0xFB03 {
            mapped.append("ffi");
        } else if codepoint == 0x2163 {
            mapped.append("iv");
        } else if codepoint == 0x2121 {
            mapped.append("tel");
        } else if !w2_idna_ignored_codepoint(codepoint) {
            mapped.append(host[position..next_position]);
        }
        position = next_position;
    }
    return mapped, true;
}

fn w2_idna_lookup_disallowed_codepoint(codepoint: i64) -> bool {
    let noncharacter = (codepoint >= 0xFDD0 && codepoint <= 0xFDEF) ||
        codepoint % 0x10000 == 0xFFFE || codepoint % 0x10000 == 0xFFFF;
    let private_use = (codepoint >= 0xE000 && codepoint <= 0xF8FF) ||
        (codepoint >= 0xF0000 && codepoint <= 0xFFFFD) ||
        (codepoint >= 0x100000 && codepoint <= 0x10FFFD);
    return noncharacter || private_use;
}

fn w2_idna_ignored_codepoint(codepoint: i64) -> bool {
    return codepoint == 0x00AD || codepoint == 0x034F || codepoint == 0x200B ||
        codepoint == 0x2060 || (codepoint >= 0xFE00 && codepoint <= 0xFE0F) ||
        codepoint == 0xFEFF;
}

fn w2_idna_host_to_ascii(host: const u8[:], lowercase_ascii: bool) -> u8[>..], bool {
    if host.len == 0 || host.len > 255 { return [], false; }
    var output: u8[>..] = [];
    var label_start = 0;
    while label_start < host.len {
        let relative_dot = find(host[label_start..], ".");
        let label_end = if relative_dot < 0 { host.len } else { label_start + relative_dot };
        let label, ok = w2_idna_label_to_ascii(host[label_start..label_end], lowercase_ascii);
        if !ok { return [], false; }
        output.append(label);
        if relative_dot < 0 { break; }
        output.push('.');
        label_start = label_end + 1;
        if label_start == host.len { return output, output.len <= 254; }
    }
    return output, output.len <= 253;
}

fn w2_idna_label_to_ascii(label: const u8[:], lowercase_ascii: bool) -> u8[>..], bool {
    if label.len == 0 { return [], false; }
    var codepoints: i64[>..] = [];
    var position = 0;
    var has_non_ascii = false;
    while position < label.len {
        let codepoint, next_position, valid = w2_idna_decode_utf8(label, position);
        if !valid { return [], false; }
        if codepoint >= 128 { has_non_ascii = true; }
        codepoints.push(codepoint);
        position = next_position;
    }

    if !has_non_ascii {
        var ascii_label: u8[>..] = [];
        for codepoint in codepoints {
            let byte = codepoint as! u8;
            if !w2_idna_ascii_label_byte(byte) { return [], false; }
            ascii_label.push(if lowercase_ascii { w2_idna_ascii_lower(byte) } else { byte });
        }
        if ascii_label.len > 63 || ascii_label[0] == '-' || ascii_label[ascii_label.len - 1] == '-' {
            return [], false;
        }
        return ascii_label, true;
    }

    var encoded: u8[>..] = str("xn--");
    var basic = 0;
    for codepoint in codepoints {
        if codepoint < 128 {
            let byte = codepoint as! u8;
            if !w2_idna_ascii_label_byte(byte) { return [], false; }
            encoded.push(if lowercase_ascii { w2_idna_ascii_lower(byte) } else { byte });
            basic++;
        }
    }
    var handled = basic;
    if basic > 0 { encoded.push('-'); }
    var n:     i64 = 128;
    var delta: i64 = 0;
    var bias:  i64 = 72;
    while handled < codepoints.len {
        var next = 0x10FFFF;
        for codepoint in codepoints {
            if codepoint >= n && codepoint < next { next = codepoint; }
        }
        if next == 0x10FFFF && w2_idna_codepoint_count(codepoints, next) == 0 { return [], false; }
        let step = (next - n) * (handled + 1);
        if step < 0 || delta > 0x7FFFFFFF - step { return [], false; }
        delta += step;
        n = next;
        for codepoint in codepoints {
            if codepoint < n { delta++; }
            if codepoint == n {
                var q = delta;
                var k: i64 = 36;
                loop {
                    let threshold = if k <= bias + 1 { 1 } else if k >= bias + 26 { 26 } else { k - bias };
                    if q < threshold { break; }
                    let digit = threshold + ((q - threshold) % (36 - threshold));
                    encoded.push(w2_idna_digit(digit));
                    q = (q - threshold) / (36 - threshold);
                    k += 36;
                }
                encoded.push(w2_idna_digit(q));
                bias = w2_idna_adapt(delta, handled + 1, handled == basic);
                delta = 0;
                handled++;
            }
        }
        delta++;
        n++;
        if encoded.len > 63 { return [], false; }
    }
    if encoded.len > 63 { return [], false; }
    return encoded, true;
}

fn w2_idna_decode_utf8(value: const u8[:], start: i64) -> i64, i64, bool {
    let first = value[start] as! i64;
    if first < 128 { return first, start + 1, true; }
    if first >= 0xC2 && first <= 0xDF {
        if start + 1 >= value.len { return 0, start, false; }
        let second = value[start + 1] as! i64;
        if second < 0x80 || second > 0xBF { return 0, start, false; }
        return (first - 0xC0) * 64 + second - 0x80, start + 2, true;
    }
    if first >= 0xE0 && first <= 0xEF {
        if start + 2 >= value.len { return 0, start, false; }
        let second = value[start + 1] as! i64;
        let third = value[start + 2] as! i64;
        if second < 0x80 || second > 0xBF || third < 0x80 || third > 0xBF { return 0, start, false; }
        if first == 0xE0 && second < 0xA0 || first == 0xED && second >= 0xA0 { return 0, start, false; }
        return (first - 0xE0) * 4096 + (second - 0x80) * 64 + third - 0x80, start + 3, true;
    }
    if first >= 0xF0 && first <= 0xF4 {
        if start + 3 >= value.len { return 0, start, false; }
        let second = value[start + 1] as! i64;
        let third = value[start + 2] as! i64;
        let fourth = value[start + 3] as! i64;
        if second < 0x80 || second > 0xBF || third < 0x80 || third > 0xBF || fourth < 0x80 || fourth > 0xBF {
            return 0, start, false;
        }
        if first == 0xF0 && second < 0x90 || first == 0xF4 && second > 0x8F { return 0, start, false; }
        return (first - 0xF0) * 262144 + (second - 0x80) * 4096 +
            (third - 0x80) * 64 + fourth - 0x80, start + 4, true;
    }
    return 0, start, false;
}

fn w2_idna_ascii_label_byte(byte: u8) -> bool {
    return byte == '-' || byte >= 'a' && byte <= 'z' || byte >= 'A' && byte <= 'Z' || byte >= '0' && byte <= '9';
}

fn w2_idna_ascii_lower(byte: u8) -> u8 {
    if byte >= 'A' && byte <= 'Z' { return byte + 32; }
    return byte;
}

fn w2_idna_digit(digit: i64) -> u8 {
    if digit < 26 { return ('a' + digit) as! u8; }
    return ('0' + digit - 26) as! u8;
}

fn w2_idna_adapt(delta_in: i64, num_points: i64, first_time: bool) -> i64 {
    var delta = if first_time { delta_in / 700 } else { delta_in / 2 };
    delta += delta / num_points;
    var k: i64 = 0;
    while delta > 455 {
        delta /= 35;
        k += 36;
    }
    return k + 36 * delta / (delta + 38);
}

fn w2_idna_codepoint_count(codepoints: const i64[:], want: i64) -> i64 {
    var count = 0;
    for codepoint in codepoints { if codepoint == want { count++; } }
    return count;
}

fn w2_http_client_host_has_non_ascii(host: const u8[:]) -> bool {
    for byte in host { if byte >= 128 { return true; } }
    return false;
}

// Keep a custom Host field from becoming request-line or header syntax. Match
// net/http's PunycodeHostPort followed by ValidHostHeader for ASCII fields:
// invalid ASCII is sent as an empty Host, while valid U-labels become A-labels.
fn w2_http_client_sanitize_request_host(host: const u8[:]) -> u8[>..] {
    var sanitized: u8[>..] = [];
    if w2_http_client_host_has_non_ascii(host) {
        var colon = -1;
        for index in host.len {
            if host[index] == ':' {
                if colon >= 0 { return []; }
                colon = index;
            }
        }
        let domain: const u8[:] = if colon >= 0 { host[..colon] } else { host };
        let ascii_domain, ok = IDNAPunycodeToASCII(domain);
        if !ok { return []; }
        sanitized.append(ascii_domain);
        if colon >= 0 { sanitized.append(host[colon..]); }
    } else {
        sanitized = str(host);
    }
    if !W2Http::ValidRequestHost(sanitized) { return []; }
    return sanitized;
}
