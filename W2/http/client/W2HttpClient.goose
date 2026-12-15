import http from "github.com/kaitk/goose-http@v0.5.10";
import http.client;

namespace W2HttpClient;

// ReadResponse adapts goose-http's response parser to Go's tolerant HTTP/1.x
// response handling. It normalizes the duplicated status-line space accepted
// by net/http and ignores Transfer-Encoding on HTTP/1.0 responses.
fn ReadResponse(
    raw:      const u8[:],
    closed:   bool,
    head:     bool,
    max_body: i64,
    response: http::ClientResponse&,
) -> i64 {
    if !w2_http_response_needs_normalization(raw) {
        return http::read_response(raw, closed, head, max_body, response);
    }
    let normalized = w2_http_normalize_response(raw);
    return http::read_response(normalized, closed, head, max_body, response);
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
    let ignore_transfer_encoding = starts_with(status_line, "HTTP/1.0 ");

    var normalized: u8[>..] = [];
    if double_space {
        normalized.append(status_line[..9]);
        normalized.append(status_line[10..]);
    } else {
        normalized.append(status_line);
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
