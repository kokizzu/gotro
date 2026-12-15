import http from "github.com/kaitk/goose-http@v0.5.10";
import http.client;

namespace W2HttpClient;

// ReadResponse adapts goose-http's response parser to Go's tolerant HTTP/1.x
// response handling. It normalizes accepted protocol versions, duplicate
// status-line spacing, and HTTP/1.0 Transfer-Encoding handling; closed,
// truncated fixed-length responses retain their available body bytes.
fn ReadResponse(
    raw:      const u8[:],
    closed:   bool,
    head:     bool,
    max_body: i64,
    response: http::ClientResponse&,
) -> i64 {
    if raw == "HTTP/1.1" || raw == "HTTP/2.0" { return http::READ_MALFORMED; }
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

// ResponseHeaderValue returns the view of Response.Header.Get that Go exposes:
// Transfer-Encoding is stored separately, and Content-Length is ignored when
// transfer framing is present.
fn ResponseHeaderValue(response: const http::ClientResponse&, name: const u8[:]) -> const u8[:], bool {
    if w2_http_client_header_name_equal(name, "Transfer-Encoding") { return "", false; }
    if w2_http_client_header_name_equal(name, "Content-Length") {
        let _, has_transfer_encoding = http::header(response, "Transfer-Encoding");
        if has_transfer_encoding { return "", false; }
    }
    return http::header(response, name);
}

fn w2_http_response_needs_normalization(raw: const u8[:]) -> bool {
    let status_end = find(raw, "\r\n");
    if status_end < 0 { return false; }
    let status_line = raw[..status_end];
    if starts_with(status_line, "HTTP/1.0  ") || starts_with(status_line, "HTTP/1.1  ") { return true; }
    if w2_http_response_version_needs_normalization(status_line) { return true; }
    if w2_http_response_status_needs_normalization(raw) >= 0 { return true; }
    if !starts_with(status_line, "HTTP/1.0 ") { return false; }

    var line_start = status_end + 2;
    while line_start + 1 < raw.len {
        if raw[line_start] == '\r' && raw[line_start + 1] == '\n' { return false; }
        let line_length = find(raw[line_start..], "\r\n");
        if line_length < 0 { return false; }
        let line = raw[line_start..line_start + line_length];
        let colon = find(line, ":");
        if colon > 0 && w2_http_client_header_name_equal(line[..colon], "Transfer-Encoding") { return true; }
        line_start += line_length + 2;
    }
    return false;
}

fn w2_http_normalize_response(raw: const u8[:]) -> u8[>..] {
    let status_end = find(raw, "\r\n");
    guard status_end >= 0 else { return str(raw); }
    let status_line = raw[..status_end];
    let double_space = starts_with(status_line, "HTTP/1.0  ") || starts_with(status_line, "HTTP/1.1  ");
    let normalize_version = w2_http_response_version_needs_normalization(status_line);
    let ignore_transfer_encoding = starts_with(status_line, "HTTP/1.0 ");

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
    loop {
        if line_start + 1 < raw.len && raw[line_start] == '\r' && raw[line_start + 1] == '\n' {
            normalized.append("\r\n");
            normalized.append(raw[line_start + 2..]);
            break;
        }
        let line_length = find(raw[line_start..], "\r\n");
        if line_length < 0 {
            normalized.append(raw[line_start..]);
            break;
        }
        let line = raw[line_start..line_start + line_length];
        let colon = find(line, ":");
        let skip_transfer_encoding = ignore_transfer_encoding && colon > 0
            && w2_http_client_header_name_equal(line[..colon], "Transfer-Encoding");
        if !skip_transfer_encoding {
            normalized.append(line);
            normalized.append("\r\n");
        }
        line_start += line_length + 2;
    }
    return normalized;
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
