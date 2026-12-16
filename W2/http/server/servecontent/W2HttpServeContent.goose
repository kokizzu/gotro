import A from "../../../../A";
import http from "github.com/kaitk/goose-http@v0.5.10";
import W2Http from "../..";

namespace W2HttpServeContent;

let SERVE_CONTENT_RANGE_BOUNDARY = "gotro-serve-content";

// ServeContentBytes serves an immutable byte slice with the applicable
// net/http.ServeContent range and cache-precondition behavior. modtime is an
// empty string for an unknown time, or a canonical RFC1123 GMT date such as
// "Wed, 25 Jun 2014 17:12:18 GMT". Invalid nonempty values return 0 without
// writing. response_headers are caller-set fields, including Content-Type,
// Content-Encoding, ETag, and Cache-Control.
fn ServeContentBytes(
    out:              http::Reply,
    request:          const http::Request&,
    name:             const u8[:],
    modtime:          const u8[:],
    content:          const u8[:],
    response_headers: const W2Http::HeaderField[:],
) -> i32 {
    return ServeContentBytesWithOptions(out, request, name, modtime, content, response_headers, false);
}

// ServeContentBytesWithOptions lets callers preserve Cache-Control,
// Content-Encoding, ETag, and Last-Modified on range errors, matching Go's
// httpservecontentkeepheaders compatibility switch when enabled.
fn ServeContentBytesWithOptions(
    out:                    http::Reply,
    request:                const http::Request&,
    name:                   const u8[:],
    modtime:                const u8[:],
    content:                const u8[:],
    response_headers:       const W2Http::HeaderField[:],
    preserve_error_headers: bool,
) -> i32 {
    var modtime_seconds: i64 = 0;
    var has_modtime = modtime.len > 0;
    if modtime.len > 0 {
        if modtime.len != 29 { return 0; }
        let parsed_modtime, valid_modtime = w2_serve_content_parse_http_time(modtime);
        if !valid_modtime { return 0; }
        modtime_seconds = parsed_modtime;
        if modtime == "Mon, 01 Jan 0001 00:00:00 GMT" { has_modtime = false; }
    }

    let last_modified: const u8[:] = if has_modtime && modtime_seconds != 0 { modtime } else { "" };
    let etag, _ = w2_serve_content_header_value(response_headers, "ETag");
    let if_match_values = W2Http::RequestHeaderValues(request, "If-Match");
    let if_match: const u8[:] = if A::StringListLen(if_match_values) == 0 { "" } else { A::StringListAt(if_match_values, 0) };
    if if_match.len > 0 {
        if !w2_serve_content_etag_list_matches(if_match, etag, true) {
            let fields = w2_serve_content_build_fields(response_headers, last_modified, "", false, "", false, "", false, false, false, false, false, false, false, false);
            return w2_serve_content_finish(out, 412, fields, "");
        }
    } else {
        let if_unmodified_values = W2Http::RequestHeaderValues(request, "If-Unmodified-Since");
        let if_unmodified: const u8[:] = if A::StringListLen(if_unmodified_values) == 0 { "" } else { A::StringListAt(if_unmodified_values, 0) };
        if has_modtime && modtime_seconds != 0 && if_unmodified.len > 0 {
            let header_time, valid_time = w2_serve_content_parse_http_time(if_unmodified);
            if valid_time && modtime_seconds > header_time {
                let fields = w2_serve_content_build_fields(response_headers, last_modified, "", false, "", false, "", false, false, false, false, false, false, false, false);
                return w2_serve_content_finish(out, 412, fields, "");
            }
        }
    }

    let if_none_values = W2Http::RequestHeaderValues(request, "If-None-Match");
    let if_none: const u8[:] = if A::StringListLen(if_none_values) == 0 { "" } else { A::StringListAt(if_none_values, 0) };
    if if_none.len > 0 {
        if w2_serve_content_etag_list_matches(if_none, etag, false) {
            if request.method == "GET" || request.method == "HEAD" {
                let fields = w2_serve_content_build_fields(response_headers, last_modified, "", false, "", false, "", false, false, true, true, true, etag.len > 0, false, false);
                return w2_serve_content_finish(out, 304, fields, "");
            }
            let fields = w2_serve_content_build_fields(response_headers, last_modified, "", false, "", false, "", false, false, false, false, false, false, false, false);
            return w2_serve_content_finish(out, 412, fields, "");
        }
    } else if (request.method == "GET" || request.method == "HEAD") && has_modtime && modtime_seconds != 0 {
        let if_modified_values = W2Http::RequestHeaderValues(request, "If-Modified-Since");
        if A::StringListLen(if_modified_values) > 0 {
            let if_modified = A::StringListAt(if_modified_values, 0);
            let header_time, valid_time = w2_serve_content_parse_http_time(if_modified);
            if valid_time && modtime_seconds <= header_time {
                let fields = w2_serve_content_build_fields(response_headers, last_modified, "", false, "", false, "", false, false, true, true, true, etag.len > 0, false, false);
                return w2_serve_content_finish(out, 304, fields, "");
            }
        }
    }

    let range_values = W2Http::RequestHeaderValues(request, "Range");
    var range_header: u8[>..] = [];
    if A::StringListLen(range_values) > 0 { range_header.append(A::StringListAt(range_values, 0)); }
    if range_header.len > 0 && (request.method == "GET" || request.method == "HEAD") {
        let if_range_values = W2Http::RequestHeaderValues(request, "If-Range");
        if A::StringListLen(if_range_values) > 0 {
            let if_range = A::StringListAt(if_range_values, 0);
            if if_range.len > 0 && !w2_serve_content_if_range_matches(if_range, etag, modtime_seconds, has_modtime) {
                range_header.clear();
            }
        }
    }

    let caller_content_type, has_content_type = w2_serve_content_header_value(response_headers, "Content-Type");
    var content_type: u8[>..] = [];
    if has_content_type { content_type.append(caller_content_type); }
    else {
        let extension_type = w2_serve_content_type_by_name(name);
        if extension_type.len > 0 { content_type.append(extension_type); }
        else {
            let sniff_length = if content.len < 512 { content.len } else { 512 };
            content_type = W2Http::DetectContentType(content[..sniff_length]);
        }
    }

    let size: i64 = content.len;
    let ranges, range_valid = W2Http::ParseByteRanges(range_header, size);
    let no_overlap = !range_valid && w2_serve_content_range_has_no_overlap(range_header, size);
    if !range_valid && !(size == 0 && no_overlap) {
        var content_range: u8[>..] = [];
        if no_overlap {
            content_range.append("bytes */");
            content_range.append(w2_serve_content_number(size));
        }
        let remove_error_headers = !preserve_error_headers;
        let fields = w2_serve_content_build_fields(response_headers, last_modified, content_type, !has_content_type, content_range, no_overlap, "", false, false, false, false, remove_error_headers, remove_error_headers, remove_error_headers, remove_error_headers);
        let message: const u8[:] = if no_overlap { "invalid range: failed to overlap" } else { "invalid range" };
        return W2Http::WriteErrorResponse(out, fields, message, 416);
    }

    var selected_ranges = copy(ranges);
    if size == 0 && no_overlap { selected_ranges.clear(); }
    var summed_length: i64 = 0;
    var excessive_ranges = false;
    for range in selected_ranges {
        if range.Length > size - summed_length { excessive_ranges = true; break; }
        summed_length += range.Length;
    }
    if excessive_ranges { selected_ranges.clear(); }

    var status: i32     = 200;
    var body:   u8[>..] = [];
    var send_length = size;
    var content_range: u8[>..] = [];
    var set_content_type = !has_content_type;
    if selected_ranges.len == 1 {
        let range = selected_ranges[0];
        let end = range.Start + range.Length;
        body.append(content[range.Start..end]);
        send_length = range.Length;
        status = 206;
        content_range = w2_serve_content_format_range(range, size);
    } else if selected_ranges.len > 1 {
        body = w2_serve_content_multipart(selected_ranges, content_type, content, size);
        send_length = body.len;
        status = 206;
        content_type = str("multipart/byteranges; boundary=", SERVE_CONTENT_RANGE_BOUNDARY);
        set_content_type = true;
    } else {
        body.append(content);
    }

    let content_encoding, has_content_encoding = w2_serve_content_header_value(response_headers, "Content-Encoding");
    let set_content_length = selected_ranges.len > 0 || !has_content_encoding || content_encoding.len == 0;
    var content_length: u8[>..] = [];
    if set_content_length { content_length.append(w2_serve_content_number(send_length)); }
    let fields = w2_serve_content_build_fields(
        response_headers, last_modified, content_type, set_content_type,
        content_range, selected_ranges.len == 1, content_length, set_content_length,
        true, false, false, false, false, false, false,
    );
    return w2_serve_content_finish(out, status, fields, body);
}

fn w2_serve_content_finish(
    out: http::Reply, status: i32, fields: const W2Http::HeaderField[:], body: const u8[:],
) -> i32 {
    W2Http::StartResponse(out, status);
    var exclude = A::NewStringList();
    W2Http::WriteResponseHeaderSubset(out, fields, exclude);
    W2Http::FinishResponse(out, body, true);
    return status;
}

fn w2_serve_content_header_value(
    fields: const W2Http::HeaderField[:], name: const u8[:],
) -> const u8[:], bool {
    for field in fields {
        if http::same_name(field.Name, name) {
            if !field.HasValue { return "", true; }
            return field.Value, true;
        }
    }
    return "", false;
}

fn w2_serve_content_build_fields(
    source:                  const W2Http::HeaderField[:],
    last_modified:           const u8[:],
    content_type:            const u8[:], set_content_type: bool,
    content_range:           const u8[:], set_content_range: bool,
    content_length:          const u8[:], set_content_length: bool,
    set_accept_ranges:       bool,
    remove_content_type:     bool,
    remove_content_length:   bool,
    remove_content_encoding: bool,
    remove_last_modified:    bool,
    remove_etag:             bool,
    remove_cache_control:    bool,
) -> W2Http::HeaderField[>..] {
    var updated: W2Http::HeaderField[>..] = [];
    for field in source {
        if (remove_content_type && http::same_name(field.Name, "Content-Type")) ||
            (remove_content_length && http::same_name(field.Name, "Content-Length")) ||
            (remove_content_encoding && http::same_name(field.Name, "Content-Encoding")) ||
            (remove_last_modified && http::same_name(field.Name, "Last-Modified")) ||
            (remove_etag && http::same_name(field.Name, "ETag")) ||
            (remove_cache_control && http::same_name(field.Name, "Cache-Control")) ||
            (set_content_type && http::same_name(field.Name, "Content-Type")) ||
            (set_content_range && http::same_name(field.Name, "Content-Range")) ||
            (set_content_length && http::same_name(field.Name, "Content-Length")) ||
            (set_accept_ranges && http::same_name(field.Name, "Accept-Ranges")) ||
            (last_modified.len > 0 && http::same_name(field.Name, "Last-Modified")) {
            continue;
        }
        updated.push(field);
    }
    if last_modified.len > 0 && !remove_last_modified {
        updated.push(W2Http::HeaderField { Name: "Last-Modified", Value: last_modified, HasValue: true });
    }
    if set_content_type { updated.push(W2Http::HeaderField { Name: "Content-Type", Value: content_type, HasValue: true }); }
    if set_content_range { updated.push(W2Http::HeaderField { Name: "Content-Range", Value: content_range, HasValue: true }); }
    if set_accept_ranges { updated.push(W2Http::HeaderField { Name: "Accept-Ranges", Value: "bytes", HasValue: true }); }
    if set_content_length { updated.push(W2Http::HeaderField { Name: "Content-Length", Value: content_length, HasValue: true }); }
    return updated;
}

fn w2_serve_content_etag_list_matches(header: const u8[:], etag: const u8[:], strong: bool) -> bool {
    var rest = header;
    while rest.len > 0 {
        rest = w2_serve_content_trim_ows(rest);
        if rest.len == 0 { break; }
        if rest[0] == ',' { rest = rest[1..]; continue; }
        if rest[0] == '*' { return true; }
        let candidate, remaining, valid = w2_serve_content_scan_etag(rest);
        if !valid { return false; }
        if strong {
            if candidate == etag && !starts_with(candidate, "W/") { return true; }
        } else if w2_serve_content_weak_etag_equal(candidate, etag) { return true; }
        rest = remaining;
    }
    return false;
}

fn w2_serve_content_scan_etag(value: const u8[:]) -> const u8[:], const u8[:], bool {
    let start = if starts_with(value, "W/") { 2 } else { 0 };
    if value.len < start + 2 || value[start] != '"' { return "", "", false; }
    var index = start + 1;
    while index < value.len {
        let byte = value[index];
        if byte == '"' { return value[..index + 1], value[index + 1..], true; }
        if !(byte == 0x21 || (byte >= 0x23 && byte <= 0x7E) || byte >= 0x80) { return "", "", false; }
        index++;
    }
    return "", "", false;
}

fn w2_serve_content_weak_etag_equal(left: const u8[:], right: const u8[:]) -> bool {
    let weak_left = if starts_with(left, "W/") { left[2..] } else { left };
    let weak_right = if starts_with(right, "W/") { right[2..] } else { right };
    return weak_left == weak_right;
}

fn w2_serve_content_if_range_matches(value: const u8[:], etag: const u8[:], modtime_seconds: i64, has_modtime: bool) -> bool {
    let trimmed = w2_serve_content_trim_ows(value);
    let candidate, _, valid_etag = w2_serve_content_scan_etag(trimmed);
    if valid_etag { return candidate == etag && !starts_with(candidate, "W/"); }
    if !has_modtime { return false; }
    let date_seconds, valid_date = w2_serve_content_parse_http_time(trimmed);
    return valid_date && date_seconds == modtime_seconds;
}

fn w2_serve_content_range_has_no_overlap(value: const u8[:], size: i64) -> bool {
    if !starts_with(value, "bytes=") { return false; }
    let spec = value[6..];
    if spec.len == 0 { return false; }
    var cursor = 0;
    var saw_range = false;
    while cursor <= spec.len {
        let comma = find(spec[cursor..], ",");
        let end = if comma < 0 { spec.len } else { cursor + comma };
        let part = w2_serve_content_trim_range(spec[cursor..end]);
        if part.len > 0 {
            let dash = find(part, "-");
            if dash <= 0 { return false; }
            let start_value = w2_serve_content_trim_range(part[..dash]);
            let end_value = w2_serve_content_trim_range(part[dash + 1..]);
            let start, start_valid = w2_serve_content_parse_integer(start_value);
            if !start_valid || start < size { return false; }
            if end_value.len > 0 {
                let finish, end_valid = w2_serve_content_parse_integer(end_value);
                if !end_valid || start > finish { return false; }
            }
            saw_range = true;
        }
        if comma < 0 { break; }
        cursor = end + 1;
    }
    return saw_range;
}

fn w2_serve_content_trim_range(value: const u8[:]) -> const u8[:] {
    var start = 0;
    var end = value.len;
    while start < end && (value[start] == ' ' || value[start] == '\t') { start++; }
    while end > start && (value[end - 1] == ' ' || value[end - 1] == '\t') { end--; }
    return value[start..end];
}

fn w2_serve_content_trim_ows(value: const u8[:]) -> const u8[:] {
    var start = 0;
    var end = value.len;
    while start < end && (value[start] == ' ' || value[start] == '\t') { start++; }
    while end > start && (value[end - 1] == ' ' || value[end - 1] == '\t') { end--; }
    return value[start..end];
}

fn w2_serve_content_parse_integer(value: const u8[:]) -> i64, bool {
    if value.len == 0 { return 0, false; }
    var result: i64 = 0;
    for byte in value {
        if byte < '0' || byte > '9' { return 0, false; }
        let digit = (byte - '0') as! i64;
        if result > (9223372036854775807 - digit) / 10 { return 0, false; }
        result = result * 10 + digit;
    }
    return result, true;
}

fn w2_serve_content_parse_http_time(value: const u8[:]) -> i64, bool {
    var year:   i64 = 0;
    var month:  i64 = 0;
    var day:    i64 = 0;
    var hour:   i64 = 0;
    var minute: i64 = 0;
    var second: i64 = 0;
    if value.len == 29 && value[3] == ',' && value[4] == ' ' && value[7] == ' ' &&
        value[11] == ' ' && value[16] == ' ' && value[19] == ':' && value[22] == ':' &&
        value[25] == ' ' && value[26..] == "GMT" {
        let parsed_day, day_valid = w2_serve_content_parse_integer(value[5..7]);
        let parsed_year, year_valid = w2_serve_content_parse_integer(value[12..16]);
        let parsed_hour, hour_valid = w2_serve_content_parse_integer(value[17..19]);
        let parsed_minute, minute_valid = w2_serve_content_parse_integer(value[20..22]);
        let parsed_second, second_valid = w2_serve_content_parse_integer(value[23..25]);
        if !day_valid || !year_valid || !hour_valid || !minute_valid || !second_valid { return 0, false; }
        year = parsed_year;
        day = parsed_day;
        hour = parsed_hour;
        minute = parsed_minute;
        second = parsed_second;
        month = w2_serve_content_month_number(value[8..11]);
    } else {
        let comma = find(value, ",");
        if comma > 0 && comma + 2 < value.len {
            let start = comma + 2;
            if value.len != start + 22 || value[start + 2] != '-' || value[start + 6] != '-' ||
                value[start + 9] != ' ' || value[start + 12] != ':' || value[start + 15] != ':' ||
                value[start + 18] != ' ' || value[start + 19..] != "GMT" { return 0, false; }
            let parsed_day, day_valid = w2_serve_content_parse_integer(value[start..start + 2]);
            let short_year, year_valid = w2_serve_content_parse_integer(value[start + 7..start + 9]);
            let parsed_hour, hour_valid = w2_serve_content_parse_integer(value[start + 10..start + 12]);
            let parsed_minute, minute_valid = w2_serve_content_parse_integer(value[start + 13..start + 15]);
            let parsed_second, second_valid = w2_serve_content_parse_integer(value[start + 16..start + 18]);
            if !day_valid || !year_valid || !hour_valid || !minute_valid || !second_valid { return 0, false; }
            year = if short_year >= 69 { short_year + 1900 } else { short_year + 2000 };
            day = parsed_day;
            hour = parsed_hour;
            minute = parsed_minute;
            second = parsed_second;
            month = w2_serve_content_month_number(value[start + 3..start + 6]);
        } else if value.len == 24 && value[3] == ' ' && value[7] == ' ' && value[10] == ' ' &&
            value[13] == ':' && value[16] == ':' && value[19] == ' ' {
            let parsed_day, day_valid = w2_serve_content_parse_integer(w2_serve_content_trim_ows(value[8..10]));
            let parsed_hour, hour_valid = w2_serve_content_parse_integer(value[11..13]);
            let parsed_minute, minute_valid = w2_serve_content_parse_integer(value[14..16]);
            let parsed_second, second_valid = w2_serve_content_parse_integer(value[17..19]);
            let parsed_year, year_valid = w2_serve_content_parse_integer(value[20..24]);
            if !day_valid || !year_valid || !hour_valid || !minute_valid || !second_valid { return 0, false; }
            year = parsed_year;
            month = w2_serve_content_month_number(value[4..7]);
            day = parsed_day;
            hour = parsed_hour;
            minute = parsed_minute;
            second = parsed_second;
        } else { return 0, false; }
    }
    if month == 0 || day < 1 || hour > 23 || minute > 59 || second > 59 { return 0, false; }
    let leap = year % 4 == 0 && (year % 100 != 0 || year % 400 == 0);
    let month_days = if month == 2 { if leap { 29 } else { 28 } }
        else if month == 4 || month == 6 || month == 9 || month == 11 { 30 } else { 31 };
    if day > month_days { return 0, false; }
    let adjusted_year = if month <= 2 { year - 1 } else { year };
    let era = adjusted_year / 400;
    let year_of_era = adjusted_year - era * 400;
    let adjusted_month = if month > 2 { month - 3 } else { month + 9 };
    let day_of_year = (153 * adjusted_month + 2) / 5 + day - 1;
    let day_of_era = year_of_era * 365 + year_of_era / 4 - year_of_era / 100 + day_of_year;
    let days_since_epoch = era * 146097 + day_of_era - 719468;
    return days_since_epoch * 86400 + hour * 3600 + minute * 60 + second, true;
}

fn w2_serve_content_month_number(value: const u8[:]) -> i64 {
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

fn w2_serve_content_format_range(range: W2Http::ByteRange, size: i64) -> u8[>..] {
    var value: u8[>..] = [];
    value.append("bytes ");
    format(value, range.Start);
    value.push('-');
    format(value, range.Start + range.Length - 1);
    value.push('/');
    format(value, size);
    return value;
}

fn w2_serve_content_multipart(
    ranges: const W2Http::ByteRange[:], content_type: const u8[:], content: const u8[:], size: i64,
) -> u8[>..] {
    var body: u8[>..] = [];
    for range in ranges {
        body.append("--");
        body.append(SERVE_CONTENT_RANGE_BOUNDARY);
        body.append("\r\nContent-Range: ");
        body.append(w2_serve_content_format_range(range, size));
        body.append("\r\nContent-Type: ");
        body.append(content_type);
        body.append("\r\n\r\n");
        body.append(content[range.Start..range.Start + range.Length]);
        body.append("\r\n");
    }
    body.append("--");
    body.append(SERVE_CONTENT_RANGE_BOUNDARY);
    body.append("--\r\n");
    return body;
}

fn w2_serve_content_type_by_name(name: const u8[:]) -> const u8[:] {
    var dot = -1;
    for index in name.len { if name[index] == '.' { dot = index; } }
    if dot < 0 { return ""; }
    var extension: u8[>..] = [];
    for byte in name[dot..] {
        if byte >= 'A' && byte <= 'Z' { extension.push(byte + 32); }
        else { extension.push(byte); }
    }
    if extension == ".css" { return "text/css; charset=utf-8"; }
    if extension == ".html" || extension == ".htm" { return "text/html; charset=utf-8"; }
    if extension == ".txt" { return "text/plain; charset=utf-8"; }
    if extension == ".js" || extension == ".mjs" { return "text/javascript; charset=utf-8"; }
    if extension == ".json" { return "application/json"; }
    if extension == ".svg" { return "image/svg+xml"; }
    if extension == ".xml" { return "text/xml; charset=utf-8"; }
    if extension == ".png" { return "image/png"; }
    if extension == ".jpg" || extension == ".jpeg" { return "image/jpeg"; }
    if extension == ".gif" { return "image/gif"; }
    if extension == ".webp" { return "image/webp"; }
    return "";
}

fn w2_serve_content_number(value: i64) -> u8[>..] {
    var result: u8[>..] = [];
    format(result, value);
    return result;
}
