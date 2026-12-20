import A from "../../../A";
import http from "github.com/kaitk/goose-http@v0.5.10";
import W2Http from "..";
import W2HttpServeContent from "./servecontent";

namespace W2HttpServer;

let CROSS_ORIGIN_AUTHORITY_END = byte_set("/?#");
let NET_HTTP_UNLIMITED_BODY: i64 = 9223372036854775807;

// ParseRequest applies the net/http server's default 1 MiB request-header cap
// and widens goose-http's standalone parser limits to that cap. A positive
// max_header_bytes overrides it; zero or a negative value uses the default.
// Unsupported transfer codings return status 501.
fn ParseRequest(
    request_text:     const u8[:],
    max_header_bytes: i64 = 0,
) -> http::Request, i64 {
    if server_has_leading_blank_request_line(request_text) {
        return http::Request { .. }, 400;
    }
    let normalized_request, request_head_changed, header_size, line_ending_extra =
        server_normalize_request_head(request_text);
    let request_head: const u8[:] = if request_head_changed { normalized_request } else { request_text };
    let normalized_target_request, target_escape_extra, target_changed =
        server_escape_non_ascii_request_target(request_head);
    let parse_request_text: const u8[:] = if target_changed { normalized_target_request } else { request_head };
    let limit = if max_header_bytes > 0 { max_header_bytes } else { 1048576 };
    if header_size > limit { return http::Request { .. }, 431; }
    let parser_extra = line_ending_extra + target_escape_extra;
    let parser_limit = if parser_extra > 0 && limit > NET_HTTP_UNLIMITED_BODY - parser_extra {
        NET_HTTP_UNLIMITED_BODY
    } else {
        limit + parser_extra
    };
    let framing_input, request_content_length, override_content_length, framing_changed, framing_status =
        server_content_length_input(parse_request_text);
    if framing_status != 200 { return http::Request { .. }, framing_status; }
    let parser_input: const u8[:] = if framing_changed { framing_input } else { parse_request_text };
    // Apply Go's header cap here, and don't inherit goose-http's smaller
    // standalone limits for request lines, field counts, or body length.
    let request, status = http::parse(parser_input, parser_limit, NET_HTTP_UNLIMITED_BODY, parser_limit, parser_limit);
    if status == 505 && parse_request_text == "PRI * HTTP/2.0\r\n\r\n" {
        // Go accepts this request as HTTP/2.0 and marks it close. goose-http's
        // Request has only a minor version, so preserve the visible fields.
        return http::Request {
            method:     "PRI",
            target:     "*",
            minor:      0,
            keep_alive: false,
            body:       0,
            chunked:    false,
            expect:     false,
            len:        request_text.len,
            fields:     request_text[request_text.len..],
        }, 200;
    }
    if status == 200 {
        return server_restore_original_request(
            request_text, request, override_content_length, request_content_length,
        ), 200;
    }
    if status != 400 {
        return server_restore_original_request(
            request_text, request, override_content_length, request_content_length,
        ), status;
    }

    let long_method_input, _, _, _, _, _, _, long_method_ok =
        server_long_method_input(parser_input);
    if long_method_ok {
        let parsed_long_method, long_method_status = http::parse(
            long_method_input, NET_HTTP_UNLIMITED_BODY, NET_HTTP_UNLIMITED_BODY, parser_limit, parser_limit,
        );
        if long_method_status == 200 {
            return server_restore_original_request(
                request_text, parsed_long_method, override_content_length, request_content_length,
            ), 200;
        }
        if long_method_status == 400 {
            let long_query_input, _, _, _, _, _, long_query_ok =
                server_malformed_query_escape_input(long_method_input);
            if long_query_ok {
                let parsed_long_query, long_query_status = http::parse(
                    long_query_input, NET_HTTP_UNLIMITED_BODY, NET_HTTP_UNLIMITED_BODY,
                    NET_HTTP_UNLIMITED_BODY, parser_limit,
                );
                if long_query_status == 200 {
                    return server_restore_original_request(
                        request_text, parsed_long_query, override_content_length, request_content_length,
                    ), 200;
                }
                if long_query_status != 400 { return http::Request { .. }, long_query_status; }
            }
        }
        if long_method_status != 400 { return http::Request { .. }, long_method_status; }
    }

    let asterisk_method_input, asterisk_method_ok = server_asterisk_method_input(parser_input);
    if asterisk_method_ok {
        let parsed_asterisk_method, asterisk_method_status = http::parse(
            asterisk_method_input, NET_HTTP_UNLIMITED_BODY, NET_HTTP_UNLIMITED_BODY, parser_limit, parser_limit,
        );
        if asterisk_method_status == 200 {
            return server_restore_original_request(
                request_text, parsed_asterisk_method, override_content_length, request_content_length,
            ), 200;
        }
        if asterisk_method_status != 400 { return http::Request { .. }, asterisk_method_status; }
    }

    let connect_input, _, _, _, _, _, connect_ok =
        server_connect_authority_input(parser_input);
    if connect_ok {
        let parsed_connect, connect_status = http::parse(
            connect_input, NET_HTTP_UNLIMITED_BODY, NET_HTTP_UNLIMITED_BODY, parser_limit, parser_limit,
        );
        if connect_status == 200 {
            return server_restore_original_request(
                request_text, parsed_connect, override_content_length, request_content_length,
            ), 200;
        }
    }

    let query_input, _, _, _, _, _, query_ok =
        server_malformed_query_escape_input(parser_input);
    if query_ok {
        let parsed_query, query_status = http::parse(
            query_input, NET_HTTP_UNLIMITED_BODY, NET_HTTP_UNLIMITED_BODY,
            NET_HTTP_UNLIMITED_BODY, parser_limit,
        );
        if query_status == 200 {
            return server_restore_original_request(
                request_text, parsed_query, override_content_length, request_content_length,
            ), 200;
        }
    }

    // net/http accepts absolute URIs without an authority (opaque URIs and
    // empty-authority hierarchical URIs). goose-http requires a path-form
    // target, so validate a path-only copy and restore the original target.
    let no_authority_uri_input, no_authority_uri_ok =
        server_no_authority_uri_input(parser_input);
    if no_authority_uri_ok {
        let parsed_no_authority_uri, no_authority_uri_status = http::parse(
            no_authority_uri_input, parser_limit, NET_HTTP_UNLIMITED_BODY, parser_limit, parser_limit,
        );
        if no_authority_uri_status == 200 {
            return server_restore_original_request(
                request_text, parsed_no_authority_uri, override_content_length, request_content_length,
            ), 200;
        }
        if no_authority_uri_status == 400 {
            let no_authority_query_input, _, _, _, _, _, no_authority_query_ok =
                server_malformed_query_escape_input(no_authority_uri_input);
            if no_authority_query_ok {
                let parsed_no_authority_query, no_authority_query_status = http::parse(
                    no_authority_query_input, NET_HTTP_UNLIMITED_BODY, NET_HTTP_UNLIMITED_BODY,
                    NET_HTTP_UNLIMITED_BODY, parser_limit,
                );
                if no_authority_query_status == 200 {
                    return server_restore_original_request(
                        request_text, parsed_no_authority_query, override_content_length, request_content_length,
                    ), 200;
                }
                if no_authority_query_status != 400 {
                    return http::Request { .. }, no_authority_query_status;
                }
            }
        } else {
            return http::Request { .. }, no_authority_uri_status;
        }
    }

    let lenient_host_input, lenient_host_ok = server_lenient_host_input(parser_input);
    if lenient_host_ok {
        let parsed_lenient_host, lenient_host_status = http::parse(
            lenient_host_input, parser_limit, NET_HTTP_UNLIMITED_BODY, parser_limit, parser_limit,
        );
        if lenient_host_status == 200 {
            let unsupported, scan_ok = server_has_unsupported_transfer_encoding(parse_request_text);
            if scan_ok && unsupported { return http::Request { .. }, 501; }
            return server_restore_original_request(
                request_text, parsed_lenient_host, override_content_length, request_content_length,
            ), 200;
        }
        if lenient_host_status != 400 { return http::Request { .. }, lenient_host_status; }
    }

    let unsupported, scan_ok = server_has_unsupported_transfer_encoding(parse_request_text);
    if scan_ok && unsupported { return http::Request { .. }, 501; }
    return server_restore_original_request(
        request_text, request, override_content_length, request_content_length,
    ), status;
}

// RequestProtoMajor returns the HTTP major version from the request line,
// matching net/http.Request.ProtoMajor. Pass the same request text used by
// ParseRequest; malformed or incomplete version text returns zero.
fn RequestProtoMajor(request_text: const u8[:]) -> i64 {
    let major, _, valid = server_request_proto_version(request_text);
    if !valid { return 0; }
    return major;
}

// RequestProtoMinor returns the HTTP minor version from the request line.
// Malformed or incomplete version text returns zero.
fn RequestProtoMinor(request_text: const u8[:]) -> i64 {
    let _, minor, valid = server_request_proto_version(request_text);
    if !valid { return 0; }
    return minor;
}

// RequestProtoAtLeast matches http.Request.ProtoAtLeast for a parsed request.
// It returns false when the request line has no supported HTTP version.
fn RequestProtoAtLeast(request_text: const u8[:], major: i64, minor: i64) -> bool {
    let request_major, request_minor, valid = server_request_proto_version(request_text);
    if !valid { return false; }
    return request_major > major || (request_major == major && request_minor >= minor);
}

fn server_request_proto_version(request_text: const u8[:]) -> i64, i64, bool {
    let _, _, _, target_end, _, _, _, spans_ok = server_request_spans(request_text);
    if !spans_ok { return 0, 0, false; }
    let line_offset = find(request_text[target_end..], "\n");
    if line_offset < 0 { return 0, 0, false; }
    let line_lf = target_end + line_offset;
    let version_end = if line_lf > 0 && request_text[line_lf - 1] == '\r' { line_lf - 1 } else { line_lf };
    let version_start = target_end + 1;
    if version_end < version_start { return 0, 0, false; }
    let version = request_text[version_start..version_end];
    if version.len != 8 || version[..5] != "HTTP/" || version[6] != '.' ||
        version[5] < '0' || version[5] > '9' || version[7] < '0' || version[7] > '9' {
        return 0, 0, false;
    }
    return version[5] - '0', version[7] - '0', true;
}

// net/http rejects an empty first request line instead of skipping it.
fn server_has_leading_blank_request_line(request_text: const u8[:]) -> bool {
    return request_text.len > 0 && request_text[0] == '\n' ||
        request_text.len > 1 && request_text[0] == '\r' && request_text[1] == '\n';
}

// Goose validates Host more strictly than net/http. Retry only a Host value
// allowed by net/http, using a one-byte safe value in the parser copy.
fn server_lenient_host_input(request_text: const u8[:]) -> u8[>..], bool {
    let _, _, _, _, fields_start, fields_end, _, spans_ok = server_request_spans(request_text);
    if !spans_ok { return [], false; }
    var position = fields_start;
    var host_count = 0;
    var host_value_start = 0;
    var host_value_end = 0;
    while position < fields_end {
        let line_break = find(request_text[position..fields_end + 2], "\r\n");
        if line_break < 0 { return [], false; }
        let line_end = position + line_break;
        let line = request_text[position..line_end];
        let colon = find(line, ":");
        if colon <= 0 { return [], false; }
        if server_header_name_equal(line[..colon], "Host") {
            host_count++;
            if host_count > 1 { return [], false; }
            var value_start = position + colon + 1;
            var value_end = line_end;
            while value_start < value_end &&
                (request_text[value_start] == ' ' || request_text[value_start] == '\t') { value_start++; }
            while value_end > value_start &&
                (request_text[value_end - 1] == ' ' || request_text[value_end - 1] == '\t') { value_end--; }
            host_value_start = value_start;
            host_value_end = value_end;
        }
        position = line_end + 2;
    }
    if host_count != 1 || host_value_end <= host_value_start { return [], false; }
    let host = request_text[host_value_start..host_value_end];
    if !server_valid_host_header(host) { return [], false; }
    var normalized: u8[>..] = [];
    normalized.append(request_text[..host_value_start]);
    normalized.push('a');
    normalized.append(request_text[host_value_end..]);
    return normalized, true;
}

fn server_valid_host_header(host: const u8[:]) -> bool {
    for byte in host {
        if byte >= 128 { return false; }
    }
    return W2Http::ValidRequestHost(host);
}

// net/http's text protocol reader accepts bare LF request/header lines. Count
// the raw header bytes for the server cap, then give goose-http CRLF lines so
// its parser sees the same request. The body bytes are left untouched.
fn server_normalize_request_head(
    request_text: const u8[:],
) -> u8[>..], bool, i64, i64 {
    var line_start = 0;
    var header_size = request_text.len;
    var line_ending_extra = 0;
    var changed = false;
    var folded_header = false;
    var position = 0;
    while position < request_text.len {
        if request_text[position] == '\n' {
            let content_end = if position > line_start && request_text[position - 1] == '\r' {
                position - 1
            } else {
                position
            };
            if content_end == line_start {
                header_size = position + 1;
                break;
            }
            if line_start > 0 && (request_text[line_start] == ' ' || request_text[line_start] == '\t') {
                changed = true;
                folded_header = true;
            }
            if position == 0 || request_text[position - 1] != '\r' {
                changed = true;
                line_ending_extra++;
            }
            line_start = position + 1;
        }
        position++;
    }
    if !changed { return [], false, header_size, 0; }

    var normalized: u8[>..] = [];
    for index in header_size {
        if request_text[index] == '\n' && (index == 0 || request_text[index - 1] != '\r') {
            normalized.push('\r');
        }
        normalized.push(request_text[index]);
    }
    normalized.append(request_text[header_size..]);
    if folded_header {
        let unfolded, unfolded_changed = server_unfold_request_headers(normalized);
        if unfolded_changed { return unfolded, true, header_size, line_ending_extra; }
    }
    return normalized, true, header_size, line_ending_extra;
}

// Goose's HTTP parser requires an ASCII request target, while net/http accepts
// UTF-8 bytes there. Percent-encode only the parser copy; ParseRequest later
// restores method, target, and header slices from the original request text.
fn server_escape_non_ascii_request_target(request_text: const u8[:]) -> u8[>..], i64, bool {
    let _, _, target_start, target_end, _, _, _, spans_ok = server_request_spans(request_text);
    if !spans_ok { return [], 0, false; }
    var extra = 0;
    for byte in request_text[target_start..target_end] {
        if byte >= 128 { extra += 2; }
    }
    if extra == 0 { return [], 0, false; }

    let hex = "0123456789ABCDEF";
    var normalized: u8[>..] = [];
    normalized.append(request_text[..target_start]);
    for byte in request_text[target_start..target_end] {
        if byte >= 128 {
            normalized.push('%');
            normalized.push(hex[(byte >> 4) as! i64]);
            normalized.push(hex[(byte & 0x0F) as! i64]);
        } else {
            normalized.push(byte);
        }
    }
    normalized.append(request_text[target_end..]);
    return normalized, extra, true;
}

// Fasthttp folds obsolete continuation lines into the preceding header using
// one space. Normalize them only in the parser's validation copy; callers keep
// the original wire fields after parsing.
fn server_unfold_request_headers(request_text: const u8[:]) -> u8[>..], bool {
    var request_line_start = 0;
    while request_line_start + 1 < request_text.len &&
        request_text[request_line_start] == '\r' && request_text[request_line_start + 1] == '\n' {
        request_line_start += 2;
    }
    let request_line_offset = find(request_text[request_line_start..], "\r\n");
    if request_line_offset < 0 { return [], false; }
    let request_line_end = request_line_start + request_line_offset;
    let header_end_offset = find(request_text[request_line_end..], "\r\n\r\n");
    if header_end_offset < 0 { return [], false; }
    let header_end = request_line_end + header_end_offset;
    let header_start = request_line_end + 2;
    if header_end < header_start { return [], false; }

    var unfolded: u8[>..] = [];
    unfolded.append(request_text[..header_start]);
    var position = header_start;
    var has_header = false;
    var changed = false;
    while position < header_end {
        let line_break = find(request_text[position..header_end + 2], "\r\n");
        if line_break < 0 { return [], false; }
        let line_end = position + line_break;
        let line = request_text[position..line_end];
        if line.len > 0 && has_header && (line[0] == ' ' || line[0] == '\t') {
            unfolded.resize(unfolded.len - 2, 0);
            while unfolded.len > 0 &&
                (unfolded[unfolded.len - 1] == ' ' || unfolded[unfolded.len - 1] == '\t') {
                unfolded.resize(unfolded.len - 1, 0);
            }
            unfolded.push(' ');
            var value_start = 0;
            var value_end = line.len;
            while value_start < value_end && (line[value_start] == ' ' || line[value_start] == '\t') {
                value_start++;
            }
            while value_end > value_start && (line[value_end - 1] == ' ' || line[value_end - 1] == '\t') {
                value_end--;
            }
            unfolded.append(line[value_start..value_end]);
            unfolded.append("\r\n");
            changed = true;
        } else {
            unfolded.append(line);
            unfolded.append("\r\n");
            if line.len > 0 { has_header = true; }
        }
        position = line_end + 2;
    }
    unfolded.append("\r\n");
    unfolded.append(request_text[header_end + 4..]);
    return unfolded, changed;
}

fn server_content_length_input(
    request_text: const u8[:],
) -> u8[>..], i64, bool, bool, i64 {
    var request_line_start = 0;
    while request_line_start + 1 < request_text.len &&
        request_text[request_line_start] == '\r' && request_text[request_line_start + 1] == '\n' {
        request_line_start += 2;
    }
    let request_line_offset = find(request_text[request_line_start..], "\r\n");
    let header_end = find(request_text, "\r\n\r\n");
    if request_line_offset < 0 || header_end < 0 { return [], 0, false, false, 200; }
    let http10_request = server_request_is_http10(request_text);
    let request_line_end = request_line_start + request_line_offset;
    if request_line_end > header_end { return [], 0, false, false, 200; }

    var position = request_line_end + 2;
    var content_length_count = 0;
    var content_length_text: const u8[:] = request_text[..0];
    var content_length = 0;
    var content_length_valid = true;
    var content_length_equal_text = true;
    var transfer_encoding_count = 0;
    var transfer_encoding_chunked = false;
    var transfer_encoding_header_valid = true;
    while position < header_end {
        let line_break = find(request_text[position..header_end + 2], "\r\n");
        if line_break < 0 { return [], 0, false, false, 200; }
        let line_end = position + line_break;
        let line = request_text[position..line_end];
        let colon = find(line, ":");
        if colon <= 0 { return [], 0, false, false, 200; }
        var value_start = colon + 1;
        var value_end = line.len;
        while value_start < value_end && (line[value_start] == ' ' || line[value_start] == '\t') {
            value_start++;
        }
        while value_end > value_start && (line[value_end - 1] == ' ' || line[value_end - 1] == '\t') {
            value_end--;
        }
        let value = line[value_start..value_end];
        if server_header_name_equal(line[..colon], "Content-Length") {
            let parsed_length, length_ok = server_parse_content_length(value);
            if content_length_count == 0 {
                content_length_text = value;
                content_length = parsed_length;
                content_length_valid = length_ok;
            } else {
                content_length_equal_text = content_length_equal_text && value == content_length_text;
                content_length_valid = content_length_valid && length_ok && parsed_length == content_length;
            }
            content_length_count++;
        } else if server_header_name_equal(line[..colon], "Transfer-Encoding") {
            transfer_encoding_count++;
            transfer_encoding_chunked = transfer_encoding_chunked ||
                server_ascii_case_equal(value, "chunked");
            for byte in value {
                if (byte < 0x20 && byte != '\t') || byte == 0x7f {
                    transfer_encoding_header_valid = false;
                }
            }
        }
        position = line_end + 2;
    }

    let valid_chunked = !http10_request && transfer_encoding_count == 1 && transfer_encoding_chunked;
    let remove_transfer_encoding = http10_request && transfer_encoding_count > 0 && transfer_encoding_header_valid;
    let unsupported_transfer_encoding = !http10_request && transfer_encoding_count > 0 && !valid_chunked;
    if unsupported_transfer_encoding { return [], 0, false, false, 200; }
    if content_length_count > 0 && (!content_length_valid || !content_length_equal_text) {
        return [], 0, false, false, 400;
    }

    let remove_content_length = valid_chunked && content_length_count > 0;
    let normalize_content_length = content_length_count > 0 && !valid_chunked && content_length_text.len > 18;
    if !remove_content_length && !normalize_content_length && !remove_transfer_encoding {
        return [], content_length, false, false, 200;
    }

    var normalized: u8[>..] = [];
    normalized.append(request_text[..request_line_end + 2]);
    position = request_line_end + 2;
    while position < header_end {
        let line_break = find(request_text[position..header_end + 2], "\r\n");
        let line_end = position + line_break;
        let line = request_text[position..line_end];
        let colon = find(line, ":");
        if server_header_name_equal(line[..colon], "Content-Length") {
            if remove_content_length {
                // Go drops Content-Length when valid HTTP/1.1 chunking takes precedence.
            } else if normalize_content_length {
                normalized.append(line[..colon + 1]);
                normalized.append(" 0\r\n");
            } else {
                normalized.append(line);
                normalized.append("\r\n");
            }
        } else if remove_transfer_encoding && server_header_name_equal(line[..colon], "Transfer-Encoding") {
            // Go discards Transfer-Encoding on HTTP/1.0 requests.
        } else {
            normalized.append(line);
            normalized.append("\r\n");
        }
        position = line_end + 2;
    }
    normalized.append("\r\n");
    normalized.append(request_text[header_end + 4..]);
    return normalized, content_length, normalize_content_length, true, 200;
}

fn server_parse_content_length(value: const u8[:]) -> i64, bool {
    if value.len == 0 { return 0, false; }
    var result = 0;
    for byte in value {
        if byte < '0' || byte > '9' { return 0, false; }
        let digit = byte - '0';
        if result > (NET_HTTP_UNLIMITED_BODY - digit) / 10 { return 0, false; }
        result = result * 10 + digit;
    }
    return result, true;
}

fn server_request_is_http10(request_text: const u8[:]) -> bool {
    var request_line_start = 0;
    while request_line_start + 1 < request_text.len &&
        request_text[request_line_start] == '\r' && request_text[request_line_start + 1] == '\n' {
        request_line_start += 2;
    }
    let line_end = find(request_text[request_line_start..], "\r\n");
    if line_end < 0 { return false; }
    let request_line = request_text[request_line_start..request_line_start + line_end];
    let method_end = find(request_line, " ");
    if method_end <= 0 { return false; }
    let target_start = method_end + 1;
    let version_offset = find(request_line[target_start..], " ");
    if version_offset < 0 { return false; }
    let version_start = target_start + version_offset + 1;
    return request_line[version_start..] == "HTTP/1.0";
}

fn server_long_method_input(
    request_text: const u8[:],
) -> u8[>..], i64, i64, i64, i64, i64, i64, bool {
    var request_line_start = 0;
    while request_line_start + 1 < request_text.len &&
        request_text[request_line_start] == '\r' && request_text[request_line_start + 1] == '\n' {
        request_line_start += 2;
    }
    let line_end_offset = find(request_text[request_line_start..], "\r\n");
    let header_end = find(request_text, "\r\n\r\n");
    if line_end_offset < 0 || header_end < 0 { return [], 0, 0, 0, 0, 0, 0, false; }
    let request_line_end = request_line_start + line_end_offset;
    if request_line_end > header_end { return [], 0, 0, 0, 0, 0, 0, false; }
    let request_line = request_text[request_line_start..request_line_end];
    let method_end_offset = find(request_line, " ");
    if method_end_offset <= 16 { return [], 0, 0, 0, 0, 0, 0, false; }
    let method_start = request_line_start;
    let method_end = request_line_start + method_end_offset;
    let method = request_text[method_start..method_end];
    if !server_valid_method_token(method) { return [], 0, 0, 0, 0, 0, 0, false; }

    let target_start = method_end + 1;
    let version_start_offset = find(request_line[target_start - request_line_start..], " ");
    if version_start_offset <= 0 { return [], 0, 0, 0, 0, 0, 0, false; }
    let target_end = target_start + version_start_offset;
    let target = request_text[target_start..target_end];
    if target.len == 0 { return [], 0, 0, 0, 0, 0, 0, false; }

    let replacement = if target == "*" { "OPTIONS" } else { "GET" };
    var normalized: u8[>..] = [];
    normalized.append(request_text[..method_start]);
    normalized.append(replacement);
    normalized.append(request_text[method_end..]);
    return normalized, method_start, method_end, target_start, target_end,
        request_line_end, header_end, true;
}

fn server_valid_method_token(method: const u8[:]) -> bool {
    if method.len == 0 { return false; }
    for byte in method {
        if byte >= 'a' && byte <= 'z' || byte >= 'A' && byte <= 'Z' || byte >= '0' && byte <= '9' ||
            byte == '!' || byte == '#' || byte == '$' || byte == '%' || byte == '&' || byte == '\'' ||
            byte == '*' || byte == '+' || byte == '-' || byte == '.' || byte == '^' || byte == '_' ||
            byte == '`' || byte == '|' || byte == '~' { continue; }
        return false;
    }
    return true;
}

// goose-http restricts the asterisk-form target to OPTIONS. net/http accepts
// other valid methods with `*`, so retry rejected cases as OPTIONS and restore
// the original method and target for the W2 handler.
fn server_asterisk_method_input(request_text: const u8[:]) -> u8[>..], bool {
    let method_start, method_end, target_start, target_end, _, _, _, spans_ok =
        server_request_spans(request_text);
    if !spans_ok { return [], false; }
    let method = request_text[method_start..method_end];
    let target = request_text[target_start..target_end];
    if target != "*" || method == "OPTIONS" || method == "CONNECT" ||
        !server_valid_method_token(method) {
        return [], false;
    }
    var normalized: u8[>..] = [];
    normalized.append(request_text[..method_start]);
    normalized.append("OPTIONS");
    normalized.append(request_text[method_end..]);
    return normalized, true;
}

// Build a Goose-compatible path target for Go-valid URI request targets whose
// URL has no authority. A real authority remains on the normal parser path.
fn server_no_authority_uri_input(request_text: const u8[:]) -> u8[>..], bool {
    let _, _, target_start, target_end, _, _, _, spans_ok =
        server_request_spans(request_text);
    if !spans_ok { return [], false; }
    let target = request_text[target_start..target_end];
    let scheme_end = find(target, ":");
    if scheme_end <= 0 || !server_valid_uri_scheme(target[..scheme_end]) {
        return [], false;
    }

    let after_scheme = target[scheme_end + 1..];
    var normalized_target: u8[>..] = [];
    if after_scheme.len >= 2 && after_scheme[0] == '/' && after_scheme[1] == '/' {
        let authority_and_path = after_scheme[2..];
        var authority_end = 0;
        while authority_end < authority_and_path.len &&
            authority_and_path[authority_end] != '/' &&
            authority_and_path[authority_end] != '?' &&
            authority_and_path[authority_end] != '#' {
            authority_end++;
        }
        if authority_end > 0 { return [], false; }
        let suffix = authority_and_path[authority_end..];
        if suffix.len > 0 && suffix[0] == '/' {
            normalized_target.append(suffix);
        } else {
            normalized_target.push('/');
            normalized_target.append(suffix);
        }
    } else if after_scheme.len > 0 && after_scheme[0] == '/' {
        normalized_target.append(after_scheme);
    } else {
        let query_start = find(after_scheme, "?");
        normalized_target.push('/');
        if query_start >= 0 { normalized_target.append(after_scheme[query_start..]); }
    }

    var normalized: u8[>..] = [];
    normalized.append(request_text[..target_start]);
    normalized.append(normalized_target);
    normalized.append(request_text[target_end..]);
    return normalized, true;
}

fn server_valid_uri_scheme(scheme: const u8[:]) -> bool {
    if scheme.len == 0 { return false; }
    let first = scheme[0];
    if !((first >= 'A' && first <= 'Z') || (first >= 'a' && first <= 'z')) {
        return false;
    }
    for byte in scheme[1..] {
        if (byte >= 'A' && byte <= 'Z') || (byte >= 'a' && byte <= 'z') ||
            (byte >= '0' && byte <= '9') || byte == '+' || byte == '-' || byte == '.' {
            continue;
        }
        return false;
    }
    return true;
}

fn server_restore_original_request(
    request_text:            const u8[:],
    parsed:                  http::Request,
    override_content_length: bool,
    content_length:          i64,
) -> http::Request {
    let method_start, method_end, target_start, target_end, fields_start, fields_end, request_len, spans_ok =
        server_request_spans(request_text);
    if !spans_ok { return http::Request { .. }; }
    return http::Request {
        method:     request_text[method_start..method_end],
        target:     request_text[target_start..target_end],
        minor:      parsed.minor,
        keep_alive: parsed.keep_alive,
        body:       if override_content_length { content_length } else { parsed.body },
        chunked:    parsed.chunked,
        expect:     parsed.expect,
        len:        request_len,
        fields:     request_text[fields_start..fields_end],
    };
}

fn server_request_spans(
    request_text: const u8[:],
) -> i64, i64, i64, i64, i64, i64, i64, bool {
    var request_line_start = 0;
    while request_line_start + 1 < request_text.len &&
        request_text[request_line_start] == '\r' && request_text[request_line_start + 1] == '\n' {
        request_line_start += 2;
    }
    let request_line_offset = find(request_text[request_line_start..], "\n");
    if request_line_offset < 0 { return 0, 0, 0, 0, 0, 0, 0, false; }
    let request_line_lf = request_line_start + request_line_offset;
    let request_line_end = if request_line_lf > request_line_start && request_text[request_line_lf - 1] == '\r' {
        request_line_lf - 1
    } else {
        request_line_lf
    };
    let request_line = request_text[request_line_start..request_line_end];
    let method_end_offset = find(request_line, " ");
    if method_end_offset <= 0 { return 0, 0, 0, 0, 0, 0, 0, false; }
    let method_start = request_line_start;
    let method_end = request_line_start + method_end_offset;
    let target_start = method_end + 1;
    let version_start_offset = find(request_line[target_start - request_line_start..], " ");
    if version_start_offset <= 0 { return 0, 0, 0, 0, 0, 0, 0, false; }
    let target_end = target_start + version_start_offset;

    var fields_start = request_line_lf + 1;
    var fields_end = fields_start;
    var request_len = request_text.len;
    while fields_start < request_text.len {
        let line_offset = find(request_text[fields_start..], "\n");
        if line_offset < 0 { return 0, 0, 0, 0, 0, 0, 0, false; }
        let line_lf = fields_start + line_offset;
        let line_end = if line_lf > fields_start && request_text[line_lf - 1] == '\r' {
            line_lf - 1
        } else {
            line_lf
        };
        if line_end == fields_start {
            fields_end = fields_start;
            request_len = line_lf + 1;
            return method_start, method_end, target_start, target_end,
                request_line_lf + 1, fields_end, request_len, true;
        }
        fields_start = line_lf + 1;
    }
    return 0, 0, 0, 0, 0, 0, 0, false;
}

fn server_connect_authority_input(
    request_text: const u8[:],
) -> u8[>..], i64, i64, i64, i64, i64, bool {
    let request_line_end = find(request_text, "\r\n");
    let header_end = find(request_text, "\r\n\r\n");
    if request_line_end < 0 || header_end < request_line_end { return [], 0, 0, 0, 0, 0, false; }

    let request_line = request_text[..request_line_end];
    let method_end = find(request_line, " ");
    if method_end <= 0 || request_line[..method_end] != "CONNECT" {
        return [], 0, 0, 0, 0, 0, false;
    }
    let target_start = method_end + 1;
    let version_start_offset = find(request_line[target_start..], " ");
    if version_start_offset <= 0 { return [], 0, 0, 0, 0, 0, false; }
    let target_end = target_start + version_start_offset;
    let target = request_line[target_start..target_end];
    let version = request_line[target_end + 1..];
    let forbidden_target_bytes = byte_set("/?#");
    if version != "HTTP/1.1" || find(target, ":") <= 0 || find_any(target, forbidden_target_bytes) >= 0 {
        return [], 0, 0, 0, 0, 0, false;
    }

    var position = request_line_end + 2;
    var host_count = 0;
    while position < header_end {
        let line_break = find(request_text[position..header_end + 2], "\r\n");
        if line_break < 0 { return [], 0, 0, 0, 0, 0, false; }
        let line_end = position + line_break;
        let line = request_text[position..line_end];
        let colon = find(line, ":");
        if colon <= 0 { return [], 0, 0, 0, 0, 0, false; }
        if server_header_name_equal(line[..colon], "Host") {
            host_count++;
            if host_count > 1 { return [], 0, 0, 0, 0, 0, false; }
        }
        position = line_end + 2;
    }

    var normalized: u8[>..] = [];
    normalized.append("GET / HTTP/1.1\r\nHost: ");
    normalized.append(target);
    normalized.append("\r\n");
    position = request_line_end + 2;
    while position < header_end {
        let line_break = find(request_text[position..header_end + 2], "\r\n");
        if line_break < 0 { return [], 0, 0, 0, 0, 0, false; }
        let line_end = position + line_break;
        let line = request_text[position..line_end];
        let colon = find(line, ":");
        if colon <= 0 { return [], 0, 0, 0, 0, 0, false; }
        if !server_header_name_equal(line[..colon], "Host") {
            normalized.append(line);
            normalized.append("\r\n");
        }
        position = line_end + 2;
    }
    normalized.append("\r\n");
    normalized.append(request_text[header_end + 4..]);
    return normalized, method_end, target_start, target_end, request_line_end, header_end, true;
}

fn server_malformed_query_escape_input(
    request_text: const u8[:],
) -> u8[>..], i64, i64, i64, i64, i64, bool {
    let request_line_end = find(request_text, "\r\n");
    let header_end = find(request_text, "\r\n\r\n");
    if request_line_end < 0 || header_end < request_line_end { return [], 0, 0, 0, 0, 0, false; }

    let request_line = request_text[..request_line_end];
    let method_end = find(request_line, " ");
    if method_end <= 0 { return [], 0, 0, 0, 0, 0, false; }
    let target_start = method_end + 1;
    let version_start_offset = find(request_line[target_start..], " ");
    if version_start_offset <= 0 { return [], 0, 0, 0, 0, 0, false; }
    let target_end = target_start + version_start_offset;
    let target = request_text[target_start..target_end];
    let query_offset = find(target, "?");
    if query_offset < 0 { return [], 0, 0, 0, 0, 0, false; }
    let fragment_offset = find(target, "#");
    if fragment_offset >= 0 && fragment_offset < query_offset { return [], 0, 0, 0, 0, 0, false; }
    let query_end_offset = find(target[query_offset + 1..], "#");
    let query_end = if query_end_offset < 0 { target.len } else { query_offset + 1 + query_end_offset };

    var normalized_target: u8[>..] = [];
    normalized_target.append(target[..query_offset + 1]);
    var changed = false;
    var index = query_offset + 1;
    while index < query_end {
        if target[index] == '%' &&
            (index + 2 >= query_end || server_percent_hex(target[index + 1]) < 0 ||
                server_percent_hex(target[index + 2]) < 0) {
                normalized_target.append("%25");
                changed = true;
                index++;
            } else {
                normalized_target.push(target[index]);
                index++;
            }
    }
    normalized_target.append(target[query_end..]);
    if !changed { return [], 0, 0, 0, 0, 0, false; }

    var normalized: u8[>..] = [];
    normalized.append(request_text[..target_start]);
    normalized.append(normalized_target);
    normalized.append(request_text[target_end..]);
    return normalized, method_end, target_start, target_end, request_line_end, header_end, true;
}

fn server_percent_hex(byte: u8) -> i64 {
    if byte >= '0' && byte <= '9' { return byte - '0'; }
    if byte >= 'a' && byte <= 'f' { return byte - 'a' + 10; }
    if byte >= 'A' && byte <= 'F' { return byte - 'A' + 10; }
    return -1;
}

fn server_has_unsupported_transfer_encoding(
    request_text: const u8[:],
) -> bool, bool {
    if server_request_is_http10(request_text) { return false, true; }
    let request_line_end = find(request_text, "\r\n");
    let header_end = find(request_text, "\r\n\r\n");
    if request_line_end < 0 || header_end < request_line_end { return false, false; }

    var position = request_line_end + 2;
    var unsupported = false;
    while position < header_end {
        let line_break = find(request_text[position..header_end + 2], "\r\n");
        if line_break < 0 { return false, false; }
        let line_end = position + line_break;
        let line = request_text[position..line_end];
        let colon = find(line, ":");
        if colon <= 0 { return false, false; }

        if server_header_name_equal(line[..colon], "Transfer-Encoding") {
            var value_start = colon + 1;
            var value_end = line.len;
            while value_start < value_end && (line[value_start] == ' ' || line[value_start] == '\t') {
                value_start++;
            }
            while value_end > value_start && (line[value_end - 1] == ' ' || line[value_end - 1] == '\t') {
                value_end--;
            }
            let value = line[value_start..value_end];
            for byte in value {
                if (byte < 0x20 && byte != '\t') || byte == 0x7f { return false, false; }
            }
            if !server_ascii_case_equal(value, "chunked") { unsupported = true; }
        }
        position = line_end + 2;
    }

    return unsupported, true;
}

fn server_header_name_equal(name: const u8[:], expected: const u8[:]) -> bool {
    return server_ascii_case_equal(name, expected);
}

fn server_ascii_case_equal(left: const u8[:], right: const u8[:]) -> bool {
    if left.len != right.len { return false; }
    for index in left.len {
        var left_byte = left[index];
        var right_byte = right[index];
        if left_byte >= 'A' && left_byte <= 'Z' { left_byte += 32; }
        if right_byte >= 'A' && right_byte <= 'Z' { right_byte += 32; }
        if left_byte != right_byte { return false; }
    }
    return true;
}

// CrossOriginProtection holds caller-owned trusted origins and ServeMux
// bypass patterns. Build it before sharing it with request handlers; Goose
// values do not provide Go's concurrent mutation guarantees.
struct CrossOriginProtection {
    Entries: A::StringList,
}

fn NewCrossOriginProtection() -> CrossOriginProtection {
    return CrossOriginProtection {
        Entries: A::NewStringList(),
    };
}

// AddTrustedOrigin accepts an absolute scheme://host origin without a
// nonempty path, query, or fragment, matching net/http's validation. It
// returns false for invalid input and leaves the configuration unchanged.
fn AddTrustedOrigin(protection: CrossOriginProtection&, origin: const u8[:]) -> bool {
    if !cross_origin_valid_trusted_origin(origin) { return false; }
    A::StringListPush(protection.Entries, str("O:", origin));
    return true;
}

// AddInsecureBypassPattern registers a valid, non-conflicting Go ServeMux
// pattern. Unlike net/http's panic on invalid or conflicting patterns, this
// helper returns false and leaves the existing pattern set unchanged.
fn AddInsecureBypassPattern(protection: CrossOriginProtection&, pattern: const u8[:]) -> bool {
    var patterns: const u8[:][>..] = [];
    for index in A::StringListLen(protection.Entries) {
        let entry = A::StringListAt(protection.Entries, index);
        if starts_with(entry, "P:") { patterns.push(entry[2..]); }
    }
    patterns.push(pattern);
    if !PatternsValid(patterns) { return false; }
    A::StringListPush(protection.Entries, str("P:", pattern));
    return true;
}

// CheckCrossOriginProtection returns true when a request should be rejected
// with 403. Safe methods, same-origin/none fetch metadata, absent browser
// metadata, exact trusted origins, matching Origin hosts, and direct bypass
// pattern matches are allowed. The caller owns the response and deny policy.
fn CheckCrossOriginProtection(
    protection: const CrossOriginProtection&,
    request:    const http::Request&,
) -> bool {
    if request.method == "GET" || request.method == "HEAD" || request.method == "OPTIONS" {
        return false;
    }

    let fetch_site, _ = W2Http::RequestHeaderFirst(request, "Sec-Fetch-Site");
    if fetch_site == "same-origin" || fetch_site == "none" { return false; }

    let origin, _ = W2Http::RequestHeaderFirst(request, "Origin");
    if fetch_site.len > 0 {
        return !cross_origin_is_exempt(protection, request, origin);
    }
    if origin.len == 0 { return false; }

    let origin_host, origin_valid = cross_origin_url_host(origin);
    if origin_valid && origin_host == W2Http::RequestAuthority(request) { return false; }
    return !cross_origin_is_exempt(protection, request, origin);
}

fn cross_origin_is_exempt(
    protection: const CrossOriginProtection&,
    request:    const http::Request&,
    origin:     const u8[:],
) -> bool {
    if origin.len > 0 && A::StringListContains(protection.Entries, str("O:", origin)) { return true; }
    var has_bypass_pattern = false;
    for index in A::StringListLen(protection.Entries) {
        if starts_with(A::StringListAt(protection.Entries, index), "P:") { has_bypass_pattern = true; break; }
    }
    if !has_bypass_pattern { return false; }

    let query_at = find(request.target, "?");
    let escaped_path: const u8[:] = if query_at < 0 { request.target } else { request.target[..query_at] };
    if escaped_path.len == 0 || escaped_path[0] != '/' { return false; }
    var decoded_path: u8[>..] = [];
    if !http::decode(escaped_path, decoded_path, false) || !mux_request_path_is_clean(decoded_path) {
        return false;
    }

    for pattern_index in A::StringListLen(protection.Entries) {
        let entry = A::StringListAt(protection.Entries, pattern_index);
        if !starts_with(entry, "P:") { continue; }
        let _, valid, matched = MatchPattern(
            entry[2..], request.method, W2Http::RequestAuthority(request), escaped_path,
        );
        if valid && matched { return true; }
    }
    return false;
}

fn cross_origin_valid_trusted_origin(origin: const u8[:]) -> bool {
    let _, host, path, query, fragment, valid = cross_origin_absolute_url_parts(origin);
    return valid && host.len > 0 && path.len == 0 && query.len == 0 && fragment.len == 0;
}

fn cross_origin_url_host(origin: const u8[:]) -> const u8[:], bool {
    let _, host, _, _, _, valid = cross_origin_absolute_url_parts(origin);
    return host, valid && host.len > 0;
}

fn cross_origin_absolute_url_parts(
    value: const u8[:],
) -> const u8[:], const u8[:], const u8[:], const u8[:], const u8[:], bool {
    let scheme_end = find(value, "://");
    if scheme_end <= 0 || !cross_origin_url_bytes_valid(value) || !cross_origin_url_scheme_valid(value[..scheme_end]) {
        return "", "", "", "", "", false;
    }

    let rest = value[scheme_end + 3..];
    var authority_end = find_any(rest, CROSS_ORIGIN_AUTHORITY_END);
    if authority_end < 0 { authority_end = rest.len; }
    if authority_end == 0 { return "", "", "", "", "", false; }
    let authority = rest[..authority_end];

    var userinfo_end = -1;
    for index in authority.len { if authority[index] == '@' { userinfo_end = index; } }
    let host = if userinfo_end < 0 { authority } else { authority[userinfo_end + 1..] };
    if host.len == 0 || cross_origin_host_has_invalid_character(host) { return "", "", "", "", "", false; }

    let suffix = rest[authority_end..];
    let query_at = find(suffix, "?");
    let fragment_at = find(suffix, "#");
    var path_end = suffix.len;
    if query_at >= 0 && query_at < path_end { path_end = query_at; }
    if fragment_at >= 0 && fragment_at < path_end { path_end = fragment_at; }
    let path = suffix[..path_end];

    let query: const u8[:] = if query_at < 0 { "" } else {
        let query_end = if fragment_at >= 0 && fragment_at > query_at { fragment_at } else { suffix.len };
        suffix[query_at + 1..query_end]
    };
    let fragment: const u8[:] = if fragment_at < 0 { "" } else { suffix[fragment_at + 1..] };
    return value[..scheme_end], host, path, query, fragment, true;
}

fn cross_origin_url_scheme_valid(scheme: const u8[:]) -> bool {
    if scheme.len == 0 || !cross_origin_ascii_alpha(scheme[0]) { return false; }
    for byte in scheme[1..] {
        if !cross_origin_ascii_alpha(byte) && !(byte >= '0' && byte <= '9') &&
            byte != '+' && byte != '-' && byte != '.' {
            return false;
        }
    }
    return true;
}

fn cross_origin_url_bytes_valid(value: const u8[:]) -> bool {
    var index: i64 = 0;
    while index < value.len {
        let byte = value[index];
        if byte <= 0x20 || byte == 0x7f { return false; }
        if byte == '%' {
            if index + 2 >= value.len || cross_origin_hex(value[index + 1]) < 0 || cross_origin_hex(value[index + 2]) < 0 {
                return false;
            }
            index += 3;
        } else { index++; }
    }
    return true;
}

fn cross_origin_host_has_invalid_character(host: const u8[:]) -> bool {
    for byte in host {
        if byte == '<' || byte == '>' || byte == '"' || byte == '\\' || byte == '^' || byte == '`' ||
            byte == '{' || byte == '}' || byte == '|' {
            return true;
        }
    }

    if host[0] == '[' {
        let close = find(host, "]");
        if close <= 1 || find(host[close + 1..], "[") >= 0 || find(host[close + 1..], "]") >= 0 {
            return true;
        }
        let port_suffix = host[close + 1..];
        if port_suffix.len == 0 { return false; }
        if port_suffix[0] != ':' { return true; }
        for byte in port_suffix[1..] { if byte < '0' || byte > '9' { return true; } }
        return false;
    }

    if find(host, "[") >= 0 { return true; }
    let colon = find(host, ":");
    if colon < 0 { return false; }
    if find(host[colon + 1..], ":") >= 0 { return true; }
    for byte in host[colon + 1..] { if byte < '0' || byte > '9' { return true; } }
    return false;
}

fn cross_origin_ascii_alpha(byte: u8) -> bool {
    return (byte >= 'A' && byte <= 'Z') || (byte >= 'a' && byte <= 'z');
}

fn cross_origin_hex(byte: u8) -> i64 {
    if byte >= '0' && byte <= '9' { return byte - '0'; }
    if byte >= 'a' && byte <= 'f' { return byte - 'a' + 10; }
    if byte >= 'A' && byte <= 'F' { return byte - 'A' + 10; }
    return -1;
}

// ServeContentBytes serves an immutable byte slice using net/http-compatible
// range and cache-precondition behavior. See W2HttpServeContent for details.
fn ServeContentBytes(
    out:              http::Reply,
    request:          const http::Request&,
    name:             const u8[:],
    modtime:          const u8[:],
    content:          const u8[:],
    response_headers: const W2Http::HeaderField[:],
) -> i32 {
    return W2HttpServeContent::ServeContentBytes(out, request, name, modtime, content, response_headers);
}

// ServeContentBytesWithOptions exposes the error-header compatibility option.
// When preserve_error_headers is true, range errors retain the handler's
// Cache-Control, Content-Encoding, ETag, and Last-Modified fields.
fn ServeContentBytesWithOptions(
    out:                    http::Reply,
    request:                const http::Request&,
    name:                   const u8[:],
    modtime:                const u8[:],
    content:                const u8[:],
    response_headers:       const W2Http::HeaderField[:],
    preserve_error_headers: bool,
) -> i32 {
    return W2HttpServeContent::ServeContentBytesWithOptions(
        out, request, name, modtime, content, response_headers, preserve_error_headers,
    );
}

let MUX_PATTERN_SPACE = byte_set(" \t");
let MUX_HOST_FORBIDDEN = byte_set("{ \t\r\n");

// MatchPattern applies one Go 1.22+ net/http.ServeMux pattern to a request.
// PathValues contains alternating wildcard names and decoded values. The
// result reports pattern validity separately from whether this request matches.
fn MatchPattern(
    pattern: const u8[:], method: const u8[:], host: const u8[:], path: const u8[:],
) -> A::StringList, bool, bool {
    let route_method, route_host, route_path, valid = mux_pattern_parts(pattern);
    if !valid { return A::NewStringList(), false, false; }
    if !mux_pattern_path_valid(route_path, route_method) {
        return A::NewStringList(), false, false;
    }
    if !mux_method_matches(route_method, method) || !mux_host_matches_for_mode(route_host, host, method == "CONNECT") {
        return A::NewStringList(), true, false;
    }
    let values, matched = mux_path_matches(route_path, path, method == "CONNECT");
    if !matched { return A::NewStringList(), true, false; }
    return values, true, true;
}

// MatchPatterns selects the most specific match from a non-conflicting set of
// Go ServeMux patterns. It returns the selected pattern's zero-based index.
fn MatchPatterns(
    patterns: const u8[:][>..]&, method: const u8[:], host: const u8[:], path: const u8[:],
) -> i64, A::StringList, bool, bool {
    var best_index = -1;
    var best_score: i64 = -1;
    for pattern_index in patterns.len {
        let _, valid, matched = MatchPattern(patterns[pattern_index], method, host, path);
        if !valid { return -1, A::NewStringList(), false, false; }
        if matched {
            let score = mux_pattern_specificity(patterns[pattern_index], method);
            if best_index < 0 || score > best_score {
                best_index = pattern_index;
                best_score = score;
            }
        }
    }
    if best_index < 0 { return -1, A::NewStringList(), true, false; }
    let values, valid, matched = MatchPattern(patterns[best_index], method, host, path);
    if !valid || !matched { return -1, A::NewStringList(), false, false; }
    return best_index, values, true, true;
}

// PathValue retrieves one named value from MatchPattern or MatchPatterns output.
// Missing names return an empty view, matching Go Request.PathValue. A found
// value borrows from values and is valid while that StringList remains alive.
fn PathValue(values: A::StringList&, name: const u8[:]) -> const u8[:] {
    for pair_index in A::StringListLen(values) / 2 {
        let name_index = pair_index * 2;
        if A::StringListAt(values, name_index) == name {
            return A::StringListAt(values, name_index + 1);
        }
    }
    return "";
}

// SetPathValue replaces a matched wildcard value or adds a custom path value.
// The caller-owned alternating name/value pairs are updated to the new value.
fn SetPathValue(values: A::StringList&, name: const u8[:], value: const u8[:]) {
    var updated = A::NewStringList();
    var found = false;
    for pair_index in A::StringListLen(values) / 2 {
        let name_index = pair_index * 2;
        let current_name = A::StringListAt(values, name_index);
        A::StringListPush(updated, current_name);
        if current_name == name {
            A::StringListPush(updated, value);
            found = true;
        } else {
            A::StringListPush(updated, A::StringListAt(values, name_index + 1));
        }
    }
    if !found {
        A::StringListPush(updated, name);
        A::StringListPush(updated, value);
    }
    values = copy(updated);
}

// SelectedPattern returns the pattern at MatchPatterns' selected index. A
// negative or out-of-range index returns an empty view, as on an unmatched request.
fn SelectedPattern(patterns: const u8[:][>..]&, index: i64) -> const u8[:] {
    if index < 0 || index >= patterns.len { return ""; }
    return patterns[index];
}

// MatchingMethods returns a sorted comma-space Allow value for patterns whose
// host and path match, or an empty string if no method-specific pattern matches.
// The caller checks MatchPatterns first; an empty-method pattern already matches
// every request and therefore does not produce a method-mismatch response.
fn MatchingMethods(
    patterns: const u8[:][>..]&, request_method: const u8[:], host: const u8[:], path: const u8[:],
) -> u8[>..], bool {
    var candidates = A::NewStringList();
    for pattern_index in patterns.len {
        let route_method, route_host, route_path, valid = mux_pattern_parts(patterns[pattern_index]);
        if !valid || !mux_pattern_path_valid(route_path, route_method) {
            return [], false;
        }
        if route_method.len == 0 || !mux_host_matches_for_mode(route_host, host, request_method == "CONNECT") {
            continue;
        }
        let _, path_matches = mux_path_matches(route_path, path, request_method == "CONNECT");
        if !path_matches { continue; }
        if !A::StringListContains(candidates, route_method) { A::StringListPush(candidates, route_method); }
        if route_method == "GET" && !A::StringListContains(candidates, "HEAD") {
            A::StringListPush(candidates, "HEAD");
        }
    }

    var emitted = A::NewStringList();
    var header: u8[>..] = [];
    let candidate_count = A::StringListLen(candidates);
    for _ in candidate_count {
        var smallest: u8[>..] = [];
        for candidate_index in candidate_count {
            let candidate = A::StringListAt(candidates, candidate_index);
            if A::StringListContains(emitted, candidate) { continue; }
            if smallest.len == 0 || mux_string_less(candidate, smallest) {
                smallest.clear();
                smallest.append(candidate);
            }
        }
        if smallest.len == 0 { break; }
        if A::StringListLen(emitted) > 0 { header.append(", "); }
        header.append(smallest);
        A::StringListPush(emitted, smallest);
    }
    return header, true;
}

// PatternsValid checks that all patterns are syntactically valid and can be
// registered together without the conflicts rejected by net/http.ServeMux.
fn PatternsValid(patterns: const u8[:][>..]&) -> bool {
    for pattern_index in patterns.len {
        let method, _, path, valid = mux_pattern_parts(patterns[pattern_index]);
        if !valid || !mux_pattern_path_valid(path, method) { return false; }
        for previous_index in pattern_index {
            if mux_patterns_conflict(patterns[pattern_index], patterns[previous_index]) { return false; }
        }
    }
    return true;
}

// RequestOutcome mirrors the route status and canonical redirect selected by
// Go 1.22+ net/http.ServeMux for an escaped request target. Successful fixture
// handlers return 204; method mismatches return 405 and misses return 404.
// CONNECT paths remain uncleaned, while its implicit slash redirect is checked
// before the request Host fallback just as in net/http.
fn RequestOutcome(
    patterns: const u8[:][>..]&, method: const u8[:], request_host: const u8[:], request_target: const u8[:],
) -> i64, u8[>..], bool {
    if !PatternsValid(patterns) { return 0, [], false; }
    let query_at = find(request_target, "?");
    let escaped_path: const u8[:] = if query_at < 0 { request_target } else { request_target[..query_at] };
    let raw_query:    const u8[:] = if query_at < 0 { "" } else { request_target[query_at + 1..] };

    var route_host: u8[>..] = [];
    route_host.append(request_host);
    var route_path: u8[>..] = [];
    route_path.append(escaped_path);
    if method == "CONNECT" {
        if !mux_path_is_exact_match(patterns, method, "", route_path) && route_path.len > 0 && !ends_with(route_path, "/") {
            var slash_path: u8[>..] = [];
            slash_path.append(route_path);
            slash_path.push('/');
            if mux_path_is_exact_match(patterns, method, "", slash_path) {
                var decoded_path: u8[>..] = [];
                if !http::decode(route_path, decoded_path, false) { return 0, [], false; }
                let redirect_path = mux_clean_path(decoded_path);
                redirect_path.push('/');
                return 307, mux_redirect_location(redirect_path, raw_query), true;
            }
        }
    } else {
        route_host.clear();
        route_host.append(mux_host_without_port(request_host));
        route_path = mux_clean_path(escaped_path);
        if !mux_path_is_exact_match(patterns, method, route_host, route_path) &&
            route_path.len > 0 && !ends_with(route_path, "/") {
            var slash_path: u8[>..] = [];
            slash_path.append(route_path);
            slash_path.push('/');
            if mux_path_is_exact_match(patterns, method, route_host, slash_path) {
                var decoded_path: u8[>..] = [];
                if !http::decode(escaped_path, decoded_path, false) { return 0, [], false; }
                let redirect_path = mux_clean_path(decoded_path);
                redirect_path.push('/');
                return 307, mux_redirect_location(redirect_path, raw_query), true;
            }
        }
        if route_path != escaped_path {
            return 307, mux_redirect_location(route_path, raw_query), true;
        }
    }

    let _, _, route_set_valid, matched = MatchPatterns(patterns, method, route_host, route_path);
    if !route_set_valid { return 0, [], false; }
    if matched { return 204, [], true; }
    let allow, methods_valid = MatchingMethods(patterns, method, route_host, route_path);
    if !methods_valid { return 0, [], false; }
    if allow.len > 0 { return 405, [], true; }
    if route_path.len > 0 && !ends_with(route_path, "/") {
        var slash_path: u8[>..] = [];
        slash_path.append(route_path);
        slash_path.push('/');
        let slash_allow, slash_methods_valid = MatchingMethods(patterns, method, route_host, slash_path);
        if !slash_methods_valid { return 0, [], false; }
        if slash_allow.len > 0 { return 405, [], true; }
    }
    return 404, [], true;
}

fn mux_path_is_exact_match(
    patterns: const u8[:][>..]&, method: const u8[:], host: const u8[:], path: const u8[:],
) -> bool {
    let index, _, valid, matched = MatchPatterns(patterns, method, host, path);
    if !valid || !matched { return false; }
    let _, _, pattern_path, _ = mux_pattern_parts(patterns[index]);
    let tokens = mux_path_tokens(pattern_path);
    let token_count = A::StringListLen(tokens);
    if token_count == 0 || A::StringListAt(tokens, token_count - 1) != "M" { return true; }
    if !ends_with(path, "/") { return false; }
    var slash_count: i64 = 0;
    for byte in path { if byte == '/' { slash_count++; } }
    return slash_count == token_count;
}

fn mux_clean_path(path: const u8[:]) -> u8[>..] {
    if path.len == 0 { return "/"; }
    var source: u8[>..] = [];
    if path[0] != '/' { source.push('/'); }
    source.append(path);
    let keep_trailing_slash = source[source.len - 1] == '/';
    var segment_starts:  i64[>..]    = [];
    var segment_lengths: i64[>..]    = [];
    var segment_count:   i64         = 0;
    var rest:            const u8[:] = source[1..];
    var offset:          i64         = 1;
    var has_segment = true;
    while has_segment {
        let segment, next, has_next = mux_next_segment(rest, has_segment);
        if segment.len > 0 && segment != "." {
            if segment == ".." {
                if segment_count > 0 { segment_count--; }
            } else {
                if segment_count == segment_starts.len {
                    segment_starts.push(offset);
                    segment_lengths.push(segment.len);
                } else {
                    segment_starts[segment_count] = offset;
                    segment_lengths[segment_count] = segment.len;
                }
                segment_count++;
            }
        }
        offset += segment.len + 1;
        rest = next;
        has_segment = has_next;
    }
    var result: u8[>..] = [];
    result.push('/');
    for index in segment_count {
        if result.len > 1 { result.push('/'); }
        let start = segment_starts[index];
        result.append(source[start..start + segment_lengths[index]]);
    }
    if keep_trailing_slash && result.len > 1 { result.push('/'); }
    return result;
}

fn mux_redirect_location(path: const u8[:], raw_query: const u8[:]) -> u8[>..] {
    var location = mux_url_escape_path(path);
    if raw_query.len > 0 {
        location.push('?');
        location.append(raw_query);
    }
    return location;
}

fn mux_url_escape_path(path: const u8[:]) -> u8[>..] {
    let hex = "0123456789ABCDEF";
    var escaped: u8[>..] = [];
    for byte in path {
        let alphanumeric = (byte >= 'A' && byte <= 'Z') || (byte >= 'a' && byte <= 'z') ||
            (byte >= '0' && byte <= '9');
        let path_character = byte == '-' || byte == '_' || byte == '.' || byte == '~' || byte == '!' ||
            byte == '$' || byte == '&' || byte == '\'' || byte == '(' || byte == ')' || byte == '*' ||
            byte == '+' || byte == ',' || byte == ';' || byte == '=' || byte == ':' || byte == '@' || byte == '/';
        if alphanumeric || path_character { escaped.push(byte); }
        else {
            escaped.push('%');
            escaped.push(hex[(byte >> 4) as! i64]);
            escaped.push(hex[(byte & 0x0F) as! i64]);
        }
    }
    return escaped;
}

fn mux_patterns_conflict(left: const u8[:], right: const u8[:]) -> bool {
    let left_method, left_host, left_path, left_valid = mux_pattern_parts(left);
    let right_method, right_host, right_path, right_valid = mux_pattern_parts(right);
    if !left_valid || !right_valid || left_host != right_host { return false; }
    let method_relation = mux_compare_methods(left_method, right_method);
    if method_relation == MUX_REL_DISJOINT { return false; }
    let path_relation = mux_compare_paths(left_path, right_path);
    let relation = mux_combine_relations(method_relation, path_relation);
    return relation == MUX_REL_EQUIVALENT || relation == MUX_REL_OVERLAPS;
}

const MUX_REL_DISJOINT:      i64 = 0;
const MUX_REL_EQUIVALENT:    i64 = 1;
const MUX_REL_MORE_GENERAL:  i64 = 2;
const MUX_REL_MORE_SPECIFIC: i64 = 3;
const MUX_REL_OVERLAPS:      i64 = 4;

fn mux_compare_methods(left: const u8[:], right: const u8[:]) -> i64 {
    if left == right { return MUX_REL_EQUIVALENT; }
    if left.len == 0 { return MUX_REL_MORE_GENERAL; }
    if right.len == 0 { return MUX_REL_MORE_SPECIFIC; }
    if left == "GET" && right == "HEAD" { return MUX_REL_MORE_GENERAL; }
    if left == "HEAD" && right == "GET" { return MUX_REL_MORE_SPECIFIC; }
    return MUX_REL_DISJOINT;
}

fn mux_compare_paths(left: const u8[:], right: const u8[:]) -> i64 {
    let left_segments = mux_path_tokens(left);
    let right_segments = mux_path_tokens(right);
    let left_count = A::StringListLen(left_segments);
    let right_count = A::StringListLen(right_segments);
    let left_multi = A::StringListAt(left_segments, left_count - 1) == "M";
    let right_multi = A::StringListAt(right_segments, right_count - 1) == "M";
    if left_count != right_count && !left_multi && !right_multi { return MUX_REL_DISJOINT; }

    let shared_count = if left_count < right_count { left_count } else { right_count };
    var relation = MUX_REL_EQUIVALENT;
    for index in shared_count {
        let segment_relation = mux_compare_path_tokens(
            A::StringListAt(left_segments, index), A::StringListAt(right_segments, index),
        );
        relation = mux_combine_relations(relation, segment_relation);
        if relation == MUX_REL_DISJOINT { return relation; }
    }
    if left_count == right_count { return relation; }
    if left_count < right_count && left_multi {
        return mux_combine_relations(relation, MUX_REL_MORE_GENERAL);
    }
    if right_count < left_count && right_multi {
        return mux_combine_relations(relation, MUX_REL_MORE_SPECIFIC);
    }
    return MUX_REL_DISJOINT;
}

fn mux_path_tokens(path: const u8[:]) -> A::StringList {
    var tokens = A::NewStringList();
    if path == "/" {
        A::StringListPush(tokens, "M");
        return tokens;
    }
    var rest = path[1..];
    var has_segment = true;
    while has_segment {
        let segment, next, has_next = mux_next_segment(rest, has_segment);
        let last = !has_next;
        if segment.len == 0 && last && path[path.len - 1] == '/' {
            A::StringListPush(tokens, "M");
        } else {
            let open = find(segment, "{");
            let close = find(segment, "}");
            if open == 0 && close == segment.len - 1 && segment.len >= 3 {
                let wildcard = segment[1..segment.len - 1];
                if wildcard == "$" { A::StringListPush(tokens, "L/"); }
                else if ends_with(wildcard, "...") { A::StringListPush(tokens, "M"); }
                else { A::StringListPush(tokens, "S"); }
            } else {
                var decoded: u8[>..] = [];
                if !http::decode(segment, decoded, false) { decoded.clear(); decoded.append(segment); }
                var literal: u8[>..] = [];
                literal.append("L");
                literal.append(decoded);
                A::StringListPush(tokens, literal);
            }
        }
        rest = next;
        has_segment = has_next;
    }
    return tokens;
}

fn mux_compare_path_tokens(left: const u8[:], right: const u8[:]) -> i64 {
    let left_kind = left[0];
    let right_kind = right[0];
    if left_kind == 'M' && right_kind == 'M' { return MUX_REL_EQUIVALENT; }
    if left_kind == 'M' { return MUX_REL_MORE_GENERAL; }
    if right_kind == 'M' { return MUX_REL_MORE_SPECIFIC; }
    if left_kind == 'S' && right_kind == 'S' { return MUX_REL_EQUIVALENT; }
    if left_kind == 'S' {
        if right[1..] == "/" { return MUX_REL_DISJOINT; }
        return MUX_REL_MORE_GENERAL;
    }
    if right_kind == 'S' {
        if left[1..] == "/" { return MUX_REL_DISJOINT; }
        return MUX_REL_MORE_SPECIFIC;
    }
    if left[1..] == right[1..] { return MUX_REL_EQUIVALENT; }
    return MUX_REL_DISJOINT;
}

fn mux_combine_relations(left: i64, right: i64) -> i64 {
    if left == MUX_REL_EQUIVALENT { return right; }
    if left == MUX_REL_DISJOINT { return MUX_REL_DISJOINT; }
    if left == MUX_REL_OVERLAPS {
        if right == MUX_REL_DISJOINT { return MUX_REL_DISJOINT; }
        return MUX_REL_OVERLAPS;
    }
    if left == MUX_REL_MORE_GENERAL || left == MUX_REL_MORE_SPECIFIC {
        if right == MUX_REL_EQUIVALENT { return left; }
        if (left == MUX_REL_MORE_GENERAL && right == MUX_REL_MORE_SPECIFIC) ||
            (left == MUX_REL_MORE_SPECIFIC && right == MUX_REL_MORE_GENERAL) {
            return MUX_REL_OVERLAPS;
        }
        return right;
    }
    return MUX_REL_DISJOINT;
}

fn mux_string_less(left: const u8[:], right: const u8[:]) -> bool {
    var index: i64 = 0;
    while index < left.len && index < right.len {
        if left[index] < right[index] { return true; }
        if left[index] > right[index] { return false; }
        index++;
    }
    return left.len < right.len;
}

fn mux_pattern_specificity(pattern: const u8[:], method: const u8[:]) -> i64 {
    let route_method, route_host, route_path, _ = mux_pattern_parts(pattern);
    var score: i64 = 0;
    if route_host.len > 0 { score += 1000000000000000; }
    if route_method == method { score += 1000000000000; }
    else if route_method == "GET" && method == "HEAD" { score += 500000000000; }

    if route_path == "/" { return score + 1; }
    var rest = route_path[1..];
    var has_segment = true;
    while has_segment {
        let segment, next, has_next = mux_next_segment(rest, has_segment);
        let last = !has_next;
        if segment.len == 0 && last && route_path[route_path.len - 1] == '/' {
            score += 1;
        } else {
            let open = find(segment, "{");
            let close = find(segment, "}");
            if open == 0 && close == segment.len - 1 && segment.len >= 3 {
                let wildcard = segment[1..segment.len - 1];
                if wildcard == "$" { score += 1000000; }
                else if ends_with(wildcard, "...") { score += 1; }
                else { score += 1000; }
            } else { score += 1000000; }
        }
        score += 10;
        rest = next;
        has_segment = has_next;
    }
    return score;
}

fn mux_pattern_parts(pattern: const u8[:]) -> u8[>..], u8[>..], const u8[:], bool {
    if pattern.len == 0 { return [], [], "", false; }
    var method: u8[>..] = [];
    var rest = pattern;
    if pattern[0] != '/' {
        let space = find_any(pattern, MUX_PATTERN_SPACE);
        if space >= 0 {
            method.append(pattern[..space]);
            if !mux_valid_method(method) { return [], [], "", false; }
            rest = mux_trim_ows(pattern[space..]);
            if rest.len == 0 { return [], [], "", false; }
        }
    }

    var host: u8[>..] = [];
    var path = rest;
    if rest.len == 0 || rest[0] != '/' {
        let slash = find(rest, "/");
        if slash <= 0 { return [], [], "", false; }
        host.append(rest[..slash]);
        if find_any(host, MUX_HOST_FORBIDDEN) >= 0 { return [], [], "", false; }
        path = rest[slash..];
    }
    if path.len == 0 || path[0] != '/' { return [], [], "", false; }
    return method, host, path, true;
}

fn mux_trim_ows(value: const u8[:]) -> const u8[:] {
    var start = 0;
    var end = value.len;
    while start < end && (value[start] == ' ' || value[start] == '\t') { start++; }
    while end > start && (value[end - 1] == ' ' || value[end - 1] == '\t') { end--; }
    return value[start..end];
}

fn mux_valid_method(method: const u8[:]) -> bool {
    if method.len == 0 { return false; }
    for byte in method {
        let alpha = (byte >= 'A' && byte <= 'Z') || (byte >= 'a' && byte <= 'z');
        let digit = byte >= '0' && byte <= '9';
        let punctuation = byte == 33 || byte == 35 || byte == 36 || byte == 37 || byte == 38 || byte == 39 ||
            byte == 42 || byte == 43 || byte == 45 || byte == 46 || byte == 94 || byte == 95 ||
            byte == 96 || byte == 124 || byte == 126;
        if !(alpha || digit || punctuation) { return false; }
    }
    return true;
}

fn mux_pattern_path_valid(path: const u8[:], method: const u8[:]) -> bool {
    if path.len == 0 || path[0] != '/' { return false; }
    if method.len > 0 && method != "CONNECT" && (find(path, "//") >= 0 || find(path, "/./") >= 0 ||
        find(path, "/../") >= 0 || ends_with(path, "/.") || ends_with(path, "/..")) {
        return false;
    }
    if path == "/" { return true; }

    var names = A::NewStringList();
    var rest = path[1..];
    var has_segment = true;
    while has_segment {
        let segment, next, has_next = mux_next_segment(rest, has_segment);
        let last = !has_next;
        if segment.len == 0 && last && path[path.len - 1] == '/' { return true; }
        let open = find(segment, "{");
        let close = find(segment, "}");
        if open >= 0 {
            if open != 0 || close != segment.len - 1 || segment.len < 3 { return false; }
            let wildcard = segment[1..segment.len - 1];
            if wildcard == "$" {
                if !last { return false; }
            } else {
                let multi = ends_with(wildcard, "...");
                if multi && !last { return false; }
                let name = if multi { wildcard[..wildcard.len - 3] } else { wildcard };
                if !mux_valid_wildcard_name(name) { return false; }
                for name_index in A::StringListLen(names) {
                    if A::StringListAt(names, name_index) == name { return false; }
                }
                A::StringListPush(names, name);
            }
        } else {
            var decoded: u8[>..] = [];
            if !http::decode(segment, decoded, false) { decoded.clear(); decoded.append(segment); }
        }
        rest = next;
        has_segment = has_next;
    }
    return true;
}

fn mux_valid_wildcard_name(name: const u8[:]) -> bool {
    if name.len == 0 { return false; }
    for index in name.len {
        let byte = name[index];
        let alpha = (byte >= 'A' && byte <= 'Z') || (byte >= 'a' && byte <= 'z');
        let digit = byte >= '0' && byte <= '9';
        if index == 0 {
            if !(alpha || byte == '_') { return false; }
        } else if !(alpha || digit || byte == '_') { return false; }
    }
    return true;
}

fn mux_next_segment(value: const u8[:], has_segment: bool) -> const u8[:], const u8[:], bool {
    if !has_segment { return "", "", false; }
    let slash = find(value, "/");
    if slash < 0 { return value, "", false; }
    return value[..slash], value[slash + 1..], true;
}

fn mux_method_matches(pattern: const u8[:], method: const u8[:]) -> bool {
    return pattern.len == 0 || pattern == method || (pattern == "GET" && method == "HEAD");
}

fn mux_host_matches_for_mode(pattern: const u8[:], request_host: const u8[:], preserve_port: bool) -> bool {
    if pattern.len == 0 { return true; }
    let host = if preserve_port { request_host } else { mux_host_without_port(request_host) };
    if host.len != pattern.len { return false; }
    for index in pattern.len {
        if pattern[index] != host[index] { return false; }
    }
    return true;
}

fn mux_host_without_port(host: const u8[:]) -> const u8[:] {
    if host.len > 0 && host[0] == '[' {
        let bracket = find(host, "]");
        if bracket >= 0 && bracket + 1 < host.len && host[bracket + 1] == ':' { return host[..bracket + 1]; }
        return host;
    }
    let colon = find(host, ":");
    if colon >= 0 && find(host[colon + 1..], ":") < 0 { return host[..colon]; }
    return host;
}

fn mux_path_matches(pattern: const u8[:], request_path: const u8[:], allow_unclean: bool) -> A::StringList, bool {
    var values = A::NewStringList();
    if request_path.len == 0 || request_path[0] != '/' { return values, false; }
    if !allow_unclean && !mux_request_path_is_clean(request_path) { return values, false; }
    if pattern == "/" { return values, true; }

    var pattern_rest = pattern[1..];
    var request_rest = request_path[1..];
    var pattern_has = true;
    var request_has = true;
    let implicit_multi = pattern_rest.len > 0 && pattern_rest[pattern_rest.len - 1] == '/';
    if implicit_multi { pattern_rest = pattern_rest[..pattern_rest.len - 1]; }

    while pattern_has {
        let pattern_segment, pattern_next, pattern_after = mux_next_segment(pattern_rest, pattern_has);
        let last = !pattern_after;
        let open = find(pattern_segment, "{");
        let close = find(pattern_segment, "}");
        if open == 0 && close == pattern_segment.len - 1 && pattern_segment.len >= 3 {
            let wildcard = pattern_segment[1..pattern_segment.len - 1];
            if wildcard == "$" {
                if !last || !request_has { return A::NewStringList(), false; }
                let request_segment, _, request_after = mux_next_segment(request_rest, request_has);
                var decoded: u8[>..] = [];
                if request_path == "/" || request_rest.len == 0 {
                    decoded.append("/");
                } else if !http::decode(request_segment, decoded, false) {
                    decoded.clear();
                    decoded.append(request_segment);
                }
                if decoded != "/" || request_after { return A::NewStringList(), false; }
                request_has = false;
            } else if ends_with(wildcard, "...") {
                if !last || !request_has { return A::NewStringList(), false; }
                let name = wildcard[..wildcard.len - 3];
                var decoded: u8[>..] = [];
                if !http::decode(request_rest, decoded, false) { decoded.clear(); decoded.append(request_rest); }
                A::StringListPush(values, name);
                A::StringListPush(values, decoded);
                request_has = false;
            } else {
                if !request_has { return A::NewStringList(), false; }
                let request_segment, next_request, request_after = mux_next_segment(request_rest, request_has);
                if request_segment.len == 0 { return A::NewStringList(), false; }
                var decoded: u8[>..] = [];
                if !http::decode(request_segment, decoded, false) { decoded.clear(); decoded.append(request_segment); }
                if decoded == "/" { return A::NewStringList(), false; }
                A::StringListPush(values, wildcard);
                A::StringListPush(values, decoded);
                request_rest = next_request;
                request_has = request_after;
            }
        } else {
            if !request_has { return A::NewStringList(), false; }
            let request_segment, next_request, request_after = mux_next_segment(request_rest, request_has);
            var decoded_pattern: u8[>..] = [];
            var decoded_request: u8[>..] = [];
            if !http::decode(pattern_segment, decoded_pattern, false) {
                decoded_pattern.clear();
                decoded_pattern.append(pattern_segment);
            }
            if !http::decode(request_segment, decoded_request, false) {
                decoded_request.clear();
                decoded_request.append(request_segment);
            }
            if decoded_pattern != decoded_request { return A::NewStringList(), false; }
            request_rest = next_request;
            request_has = request_after;
        }
        pattern_rest = pattern_next;
        pattern_has = pattern_after;
    }

    if implicit_multi { return values, request_has; }
    return values, !request_has;
}

fn mux_request_path_is_clean(path: const u8[:]) -> bool {
    if path.len == 0 || path[0] != '/' || find(path, "//") >= 0 { return false; }
    if path == "/" { return true; }
    var rest = path[1..];
    var has_segment = true;
    while has_segment {
        let segment, next, has_next = mux_next_segment(rest, has_segment);
        if segment == "." || segment == ".." { return false; }
        rest = next;
        has_segment = has_next;
    }
    return true;
}
