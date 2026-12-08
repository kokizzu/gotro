import std;
import A from "../A";
import base64;
import json;
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import L from "../L";
import M from "../M";
import S from "../S";
import X from "../X";

namespace W2;

// StructField describes a statically known field for API documentation and
// generated route metadata. Goose requires these declarations explicitly;
// unlike the Go implementation, this module does not inspect Go ASTs.
struct StructField {
    Name:       const u8[:],
    Type:       const u8[:],
    MapKeyType: const u8[:],
    Tags:       const u8[:],
    Comment:    const u8[:],
    IsArray:    bool,
    IsMap:      bool,
}

struct ErrorSpec {
    Code:    i64,
    Message: const u8[:],
}

struct RouteSpec {
    Name:         const u8[:],
    Method:       const u8[:],
    Path:         const u8[:],
    Handler:      const u8[:],
    InputFields:  const StructField[:],
    OutputFields: const StructField[:],
    Reads:        const u8[:][:],
    Writes:       const u8[:][:],
    Statistics:   const u8[:][:],
    Dependencies: const u8[:][:],
    Errors:       const ErrorSpec[:],
}

struct ModelSpec {
    Name:   const u8[:],
    Fields: const StructField[:],
}

struct GeneratorConfig {
    ProjectName:  const u8[:],
    ApiPrefix:    const u8[:],
    UpdatedAt:    i64,
    Port:         i64,
    Routes:       const RouteSpec[:],
    Models:       const ModelSpec[:],
    ThirdParties: const u8[:][:],
}

// DbChangeEntry is the string-valued Goose form of a database change log.
struct DbChangeEntry {
    Field: const u8[:],
    Old:   const u8[:],
    New:   const u8[:],
}

const DbTraceKindString:  u8 = 1;
const DbTraceKindInt:     u8 = 2;
const DbTraceKindUInt:    u8 = 3;
const DbTraceKindFloat:   u8 = 4;
const DbTraceKindBool:    u8 = 5;
const DbTraceKindNull:    u8 = 6;
const DbTraceKindRawJson: u8 = 7;

// DbTraceValue is a statically typed JSON scalar for database change traces.
// RawJson carries a caller-serialized nested JSON value.
struct DbTraceValue {
    Kind:   u8,
    Text:   const u8[:],
    Int:    i64,
    UInt:   u64,
    Number: f64,
    Bool:   bool,
}

struct DbChangeValueEntry {
    Field: const u8[:],
    Old:   DbTraceValue,
    New:   DbTraceValue,
}

// ResponseCommon mirrors the response fields that do not require Go's
// dynamic any serialization. Use BeginResponse before http::finish.
root struct ResponseCommon {
    SessionToken:         const u8[:],
    SessionMaxAgeSeconds: i64,
    HasSessionMaxAge:     bool,
    Error:                const u8[:],
    StatusCode:           i32,
    Redirect:             const u8[:],
    RequestId:            u8[>..] = [],
    DebugJson:            u8[>..] = [],
    HasDebugJson:         bool,
    TraceEntries:         u8[>..] = [],
    TraceCount:           i64,
}

// ParsedRequestInput owns one JSON tree so handlers can read several typed
// fields from the same request body without parsing it again for each field.
root struct ParsedRequestInput {
    body:         const u8[:],
    json_body:    bool,
    form_body:    bool,
    json_valid:   bool,
    json_nodes:   json::Node[>..],
    json_decoded: u8[>..],
}

// RequestContextConfig supplies transport and application values that a
// parsed goose-http request does not carry by itself, including the selected
// route action used by RequestCommon.
struct RequestContextConfig {
    CookieName:            const u8[:],
    RemoteIP:              const u8[:],
    HeaderName:            const u8[:],
    Action:                const u8[:],
    Now:                   i64,
    TrustForwardedHeaders: bool,
    TransportTLS:          bool,
    RequiredHeaderRoute:   bool,
    ForceDebug:            bool,
}

// RequestIdGenerator mirrors lexid's second/counter/identity format. Keep one
// generator per process identity and serialize access to it when requests can
// run concurrently; Goose does not provide an atomic counter here.
root struct RequestIdGenerator {
    LastSecond:       i64,
    Counter:          u32,
    MinTimeLength:    i64,
    MinCounterLength: i64,
    Separator:        const u8[:],
    Identity:         u8[>..] = [],
}

// RequestContext mirrors the scalar request metadata in Go's RequestCommon.
// Multipart files use UploadedFile; tracing remains adapter-owned.
root struct RequestContext {
    RequestId:    u8[>..] = [],
    SessionToken: u8[>..] = [],
    UserAgent:    u8[>..] = [],
    IpAddress:    u8[>..] = [],
    OutputFormat: u8[>..] = [],
    Action:       u8[>..] = [],
    Lat:          f64,
    Long:         f64,
    StartedAtNs:  i64,
    Now:          i64,
    Debug:        bool,
    Header:       u8[>..] = [],
    RawBody:      u8[>..] = [],
    Host:         u8[>..] = [],
}

// UploadedFile owns one multipart file field's metadata and content.
root struct UploadedFile {
    FileName: u8[>..] = [],
    Mime:     u8[>..] = [],
    Size:     i64,
    Content:  u8[>..] = [],
}

// CookieConfig keeps application cookie policy explicit at the W2 boundary.
struct CookieConfig {
    Name:     const u8[:],
    Logout:   const u8[:],
    Days:     i64,
    Path:     const u8[:],
    Secure:   bool,
    HttpOnly: bool,
    SameSite: const u8[:],
}

fn LowerFirstLetter(value: const u8[:]) -> u8[>..] {
    if value.len == 0 { return []; }
    var result: u8[>..] = [];
    for index in value.len {
        if index == 0 && value[index] >= 'A' && value[index] <= 'Z' {
            result.push(value[index] + ('a' - 'A'));
        } else {
            result.push(value[index]);
        }
    }
    return result;
}

fn ApiComment(field: StructField) -> u8[>..] {
    var type_name = str(field.Type);
    if field.IsMap {
        let key_type = if field.MapKeyType.len == 0 { "?" } else { field.MapKeyType };
        type_name = str("map[", key_type, "]", field.Type);
    } else if field.IsArray {
        type_name = str("[]", field.Type);
    }
    if field.Comment.len == 0 {
        if type_name.len == 0 { return []; }
        return str("// ", type_name);
    }
    return str("//", type_name, " | ", field.Comment);
}

fn RouteParameterNames(path: const u8[:]) -> A::StringList {
    var result = A::NewStringList();
    var start = 0;
    while start < path.len {
        if path[start] != '/' { start += 1; continue; }
        start += 1;
        var end = start;
        while end < path.len && path[end] != '/' { end += 1; }
        let segment = path[start..end];
        if segment.len > 0 && segment[0] == ':' {
            A::StringListPush(result, fiber_route_segment_param_name(segment));
        } else if segment.len > 1 && segment[0] == '*' {
            A::StringListPush(result, segment[1..]);
        } else if segment.len == 1 && segment[0] == '*' {
            A::StringListPush(result, "*");
        } else if segment.len == 1 && segment[0] == '+' {
            A::StringListPush(result, "+");
        }
        start = end;
    }
    return result;
}

fn RouteParameterSegment(path: const u8[:], name: const u8[:]) -> i64 {
    var start = 0;
    // Go's strings.Split retains the leading empty segment of a slash path.
    var segment = 1;
    while start < path.len {
        if path[start] != '/' { start += 1; continue; }
        start += 1;
        var end = start;
        while end < path.len && path[end] != '/' { end += 1; }
        let route_segment = path[start..end];
        if route_segment.len > 0 && route_segment[0] == ':' {
            if fiber_route_segment_param_name(route_segment) == name { return segment; }
        } else if route_segment.len > 1 && route_segment[0] == '*' && route_segment[1..] == name {
            return segment;
        } else if route_segment.len == 1 && route_segment[0] == '*' && name == "*" {
            return segment;
        } else if route_segment.len == 1 && route_segment[0] == '+' && name == "+" {
            return segment;
        }
        segment += 1;
        start = end;
    }
    return -1;
}

fn fiber_route_segment_param_name(segment: const u8[:]) -> const u8[:] {
    if segment.len < 2 || segment[0] != ':' { return ""; }
    var name_end = segment.len;
    let constraint_start = find(segment, "<");
    if constraint_start >= 0 { name_end = constraint_start; }
    if name_end > 1 && segment[name_end - 1] == '?' { name_end--; }
    return segment[1..name_end];
}

fn fiber_route_segment_constraint(segment: const u8[:]) -> const u8[:] {
    let constraint_start = find(segment, "<");
    if constraint_start < 0 { return ""; }
    let after_start = constraint_start + 1;
    let constraint_length = find(segment[after_start..], ">");
    if constraint_length < 0 { return ""; }
    return segment[after_start..after_start + constraint_length];
}

fn fiber_route_segment_without_constraint(segment: const u8[:]) -> u8[>..] {
    if segment.len == 0 || segment[0] != ':' { return str(segment); }
    let constraint_start = find(segment, "<");
    if constraint_start < 0 { return str(segment); }
    var output: u8[>..] = [];
    output.append(segment[..constraint_start]);
    if segment[segment.len - 1] == '?' { output.push('?'); }
    return output;
}

fn fiber_guid_hex_byte(value: u8) -> bool {
    return (value >= '0' && value <= '9') || (value >= 'a' && value <= 'f') || (value >= 'A' && value <= 'F');
}

fn fiber_guid_valid(input: const u8[:]) -> bool {
    var value = input;
    if value.len == 45 {
        if !fiber_param_name_equal(value[..9], "urn:uuid:") { return false; }
        value = value[9..];
    }
    if value.len == 38 {
        value = value[1..value.len - 1];
    }
    if value.len == 32 {
        for byte in value { if !fiber_guid_hex_byte(byte) { return false; } }
        return true;
    }
    if value.len != 36 { return false; }
    for index in value.len {
        let byte = value[index];
        if index == 8 || index == 13 || index == 18 || index == 23 {
            if byte != '-' { return false; }
        } else if !fiber_guid_hex_byte(byte) { return false; }
    }
    return true;
}

fn fiber_constraint_piece_matches(value: const u8[:], piece: const u8[:]) -> bool {
    let data_start = find(piece, "(");
    var name = piece;
    var data: const u8[:] = "";
    if data_start >= 0 {
        if piece.len == 0 || piece[piece.len - 1] != ')' { return false; }
        name = piece[..data_start];
        data = piece[data_start + 1..piece.len - 1];
    }
    if name == "int" {
        let _, valid = parse_int(value);
        return valid;
    }
    if name == "bool" {
        let _, valid = parse_bool_value(value);
        return valid;
    }
    if name == "guid" { return fiber_guid_valid(value); }
    if name == "float" {
        var unsigned_value = value;
        var has_sign = false;
        if value.len > 0 && (value[0] == '+' || value[0] == '-') { unsigned_value = value[1..]; has_sign = true; }
        let special = S::ToLower(unsigned_value);
        if special == "nan" { return !has_sign; }
        if special == "inf" || special == "infinity" { return true; }
        for byte in value {
            if !(byte >= '0' && byte <= '9') && byte != '.' && byte != '+' && byte != '-' && byte != 'e' && byte != 'E' { return false; }
        }
        let parsed, valid = S::AsF(value);
        let max_f32_roundable = 3.4028235677973366e38;
        let min_f32_roundable = 7.006492321624085e-46;
        let absolute = if parsed < 0.0 { -parsed } else { parsed };
        if !valid || absolute > max_f32_roundable { return false; }
        if absolute > 0.0 { return absolute >= min_f32_roundable; }
        var mantissa_end = find(value, "e");
        if mantissa_end < 0 { mantissa_end = find(value, "E"); }
        if mantissa_end < 0 { mantissa_end = find(value, "p"); }
        if mantissa_end < 0 { mantissa_end = find(value, "P"); }
        let mantissa = if mantissa_end < 0 { value } else { value[..mantissa_end] };
        for byte in mantissa {
            if (byte >= '1' && byte <= '9') || (byte >= 'a' && byte <= 'f') || (byte >= 'A' && byte <= 'F') { return false; }
        }
        return true;
    }
    if name == "minLen" || name == "minlen" || name == "maxLen" || name == "maxlen" || name == "len" {
        let bound, bound_ok = parse_int(data);
        if !bound_ok { return false; }
        if name == "minLen" || name == "minlen" { return value.len >= bound; }
        if name == "maxLen" || name == "maxlen" { return value.len <= bound; }
        return value.len == bound;
    }
    if name == "betweenLen" || name == "betweenlen" || name == "range" {
        let separator = find(data, ",");
        if separator < 0 { return false; }
        let lower, lower_ok = parse_int(data[..separator]);
        let upper, upper_ok = parse_int(trim(data[separator + 1..]));
        if !lower_ok || !upper_ok { return false; }
        if name == "betweenLen" || name == "betweenlen" {
            return value.len >= lower && value.len <= upper;
        }
        let numeric, numeric_ok = parse_int(value);
        return numeric_ok && numeric >= lower && numeric <= upper;
    }
    if name == "min" || name == "max" {
        let bound, bound_ok = parse_int(data);
        let numeric, numeric_ok = parse_int(value);
        if !bound_ok || !numeric_ok { return false; }
        return if name == "min" { numeric >= bound } else { numeric <= bound };
    }
    if name == "alpha" || name == "datetime" || name == "regex" { return false; }
    // Fiber treats unrecognized constraint names as noConstraint.
    return true;
}

fn fiber_constraints_match(value: const u8[:], constraints: const u8[:]) -> bool {
    var start = 0;
    while start <= constraints.len {
        let separator = find(constraints[start..], ";");
        let end = if separator < 0 { constraints.len } else { start + separator };
        if !fiber_constraint_piece_matches(value, trim(constraints[start..end])) { return false; }
        if separator < 0 { break; }
        start = end + 1;
    }
    return true;
}

fn fiber_route_params_match_constraints(pattern: const u8[:], params: const http::Param[:]) -> bool {
    var start = 0;
    while start < pattern.len {
        if pattern[start] != '/' { start++; continue; }
        start++;
        var end = start;
        while end < pattern.len && pattern[end] != '/' { end++; }
        let segment = pattern[start..end];
        let constraints = fiber_route_segment_constraint(segment);
        if segment.len > 0 && segment[0] == ':' && constraints.len > 0 {
            let name = fiber_route_segment_param_name(segment);
            var found = false;
            for param in params {
                if fiber_param_name_equal(param.name, name) {
                    found = true;
                    if !fiber_constraints_match(param.value, constraints) { return false; }
                    break;
                }
            }
            if !found && segment[segment.len - 1] != '?' { return false; }
        }
        start = end;
    }
    return true;
}

fn fiber_route_path(path: const u8[:]) -> u8[>..] {
    var end = path.len;
    while end > 1 && path[end - 1] == '/' { end--; }
    var folded: u8[>..] = [];
    for index in end {
        let byte = path[index];
        folded.push(if byte >= 'A' && byte <= 'Z' { byte + 32 } else { byte });
    }
    return folded;
}

fn fiber_http_route_pattern(pattern: const u8[:]) -> u8[>..] {
    var output: u8[>..] = [];
    var start = 0;
    while start < pattern.len {
        if pattern[start] != '/' { start++; continue; }
        start++;
        var end = start;
        while end < pattern.len && pattern[end] != '/' { end++; }
        let segment = pattern[start..end];
        output.push('/');
        if segment == "+" { output.push('*'); }
        else { output.append(fiber_route_segment_without_constraint(segment)); }
        start = end;
    }
    if output.len == 0 { output.push('/'); }
    return output;
}

fn fiber_optional_route_segments(pattern: const u8[:]) -> i64 {
    var count = 0;
    var start = 0;
    while start < pattern.len {
        if pattern[start] != '/' { start += 1; continue; }
        start++;
        var end = start;
        while end < pattern.len && pattern[end] != '/' { end++; }
        if end > start + 2 && pattern[start] == ':' && pattern[end - 1] == '?' { count++; }
        start = end;
    }
    return count;
}

fn fiber_trailing_optional_route_segments(pattern: const u8[:]) -> i64 {
    var count = 0;
    var start = 0;
    while start < pattern.len {
        if pattern[start] != '/' { start++; continue; }
        start++;
        var end = start;
        while end < pattern.len && pattern[end] != '/' { end++; }
        let optional = end > start + 2 && pattern[start] == ':' && pattern[end - 1] == '?';
        if optional { count++; } else { count = 0; }
        start = end;
    }
    return count;
}

fn fiber_route_pattern_variant(pattern: const u8[:], optional_count: i64, omitted_suffix: i64) -> u8[>..] {
    var output: u8[>..] = [];
    var start = 0;
    var optional_index = 0;
    while start < pattern.len {
        if pattern[start] != '/' { start++; continue; }
        start++;
        var end = start;
        while end < pattern.len && pattern[end] != '/' { end++; }
        let segment = pattern[start..end];
        if segment.len > 2 && segment[0] == ':' && segment[segment.len - 1] == '?' {
            if optional_index < optional_count - omitted_suffix {
                output.push('/');
                output.append(segment[0..segment.len - 1]);
            }
            optional_index++;
        } else {
            output.push('/');
            output.append(segment);
        }
        start = end;
    }
    if output.len == 0 { output.push('/'); }
    return output;
}

fn fiber_optional_route_path(
    path: const u8[:], pattern: const u8[:], optional_count: i64, omitted_suffix: i64,
) -> u8[>..] {
    var path_end = path.len;
    while path_end > 1 && path[path_end - 1] == '/' { path_end--; }
    var output: u8[>..] = [];
    var path_at = 0;
    var pattern_at = 0;
    var optional_index = 0;
    while path_at < path_end {
        var pattern_end = pattern_at;
        var has_pattern_segment = false;
        var optional_segment = false;
        while pattern_at < pattern.len {
            if pattern[pattern_at] == '/' { pattern_at++; }
            if pattern_at >= pattern.len { break; }
            pattern_end = pattern_at;
            while pattern_end < pattern.len && pattern[pattern_end] != '/' { pattern_end++; }
            let segment = pattern[pattern_at..pattern_end];
            optional_segment = segment.len > 2 && segment[0] == ':' && segment[segment.len - 1] == '?';
            let skip_optional = optional_segment && optional_index >= optional_count - omitted_suffix;
            if optional_segment { optional_index++; }
            if skip_optional { pattern_at = pattern_end; continue; }
            has_pattern_segment = true;
            break;
        }
        if path[path_at] == '/' { path_at++; }
        var current_path_end = path_at;
        while current_path_end < path_end && path[current_path_end] != '/' { current_path_end++; }
        output.push('/');
        if has_pattern_segment && optional_segment && current_path_end == path_at {
            output.append("__gotro_optional_empty_segment__");
        } else {
            for index in path_at..current_path_end {
                let byte = path[index];
                output.push(if byte >= 'A' && byte <= 'Z' { byte + 32 } else { byte });
            }
        }
        path_at = current_path_end;
        if has_pattern_segment { pattern_at = pattern_end; }
    }
    if output.len == 0 { output.push('/'); }
    return output;
}

fn fiber_restore_route_params(
    router:         http::Router&, original_path: const u8[:], pattern: const u8[:],
    optional_count: i64, omitted_suffix: i64, param_count: i64,
) {
    router.params.clear();
    var pattern_at = 0;
    var path_at = 0;
    var param_at = 0;
    var optional_index = 0;
    while pattern_at < pattern.len {
        if pattern[pattern_at] == '/' { pattern_at++; }
        var pattern_end = pattern_at;
        while pattern_end < pattern.len && pattern[pattern_end] != '/' { pattern_end++; }
        let segment = pattern[pattern_at..pattern_end];
        let optional = segment.len > 2 && segment[0] == ':' && segment[segment.len - 1] == '?';
        let skip_optional = optional && optional_index >= optional_count - omitted_suffix;
        if optional { optional_index++; }
        if skip_optional {
            pattern_at = pattern_end;
            continue;
        }
        if path_at < original_path.len && original_path[path_at] == '/' { path_at++; }
        var path_end = path_at;
        while path_end < original_path.len && original_path[path_end] != '/' { path_end++; }
        if segment.len > 0 && (segment[0] == '*' || segment[0] == '+') {
            if param_at < param_count {
                let wildcard_name = if segment.len == 1 { segment[0..1] } else { segment[1..] };
                router.params.push(http::Param { name: wildcard_name, value: original_path[path_at..] });
            }
            return;
        }
        if segment.len > 0 && segment[0] == ':' && param_at < param_count {
            router.params.push(http::Param { name: fiber_route_segment_param_name(segment), value: original_path[path_at..path_end] });
            param_at++;
        }
        pattern_at = pattern_end;
        path_at = path_end;
    }
}

fn fiber_try_route(
    router: http::Router&, original_path: const u8[:], normalized_path: const u8[:], pattern: const u8[:],
    method: const u8[:], candidate: const u8[:], optional_count: i64, omitted_suffix: i64,
) -> bool {
    var route_check = http::Router {
        method: router.method,
        path:   normalized_path,
        params: [],
        allow:  router.allow,
        bad:    router.bad,
    };
    if http::on(route_check, method, candidate) {
        router.allow = route_check.allow;
        fiber_restore_route_params(router, original_path, pattern, optional_count, omitted_suffix, route_check.params.len);
        var empty_required_wildcard = false;
        for param in router.params {
            if param.name == "+" && param.value.len == 0 { empty_required_wildcard = true; }
        }
        if empty_required_wildcard { router.params.clear(); return false; }
        if !fiber_route_params_match_constraints(pattern, router.params) { router.params.clear(); return false; }
        return true;
    }
    router.allow = route_check.allow;
    return false;
}

// FiberRouteOn keeps goose-http's traversal protection and router status
// behavior, while matching Fiber's default ASCII case-insensitive,
// non-strict path settings. Parameter values remain slices of the original
// request target and preserve their case and percent encoding.
fn FiberRouteOn(router: http::Router&, method: const u8[:], pattern: const u8[:]) -> bool {
    let original_path = router.path;
    let normalized_pattern = fiber_route_path(pattern);
    let http_pattern = fiber_http_route_pattern(normalized_pattern);
    let actual_method = if method == "*" { router.method } else { method };
    let optional_count = fiber_optional_route_segments(normalized_pattern);
    let trailing_optional_count = fiber_trailing_optional_route_segments(normalized_pattern);
    // goose-http stores at most eight route parameters. Keep optional-route
    // expansion within that bound and avoid exponential work for invalid routes.
    if optional_count > 8 { router.params.clear(); return false; }
    if optional_count == 0 {
        let normalized_path = fiber_route_path(original_path);
        let matched = fiber_try_route(router, original_path, normalized_path, pattern, actual_method, http_pattern, 0, 0);
        if !matched { router.params.clear(); }
        return matched;
    }
    for omitted_suffix in trailing_optional_count + 1 {
        let candidate = fiber_route_pattern_variant(http_pattern, optional_count, omitted_suffix);
        let normalized_path = fiber_optional_route_path(original_path, normalized_pattern, optional_count, omitted_suffix);
        if fiber_try_route(router, original_path, normalized_path, pattern, actual_method, candidate, optional_count, omitted_suffix) { return true; }
    }
    router.params.clear();
    return false;
}

fn fiber_param_name_equal(left: const u8[:], right: const u8[:]) -> bool {
    if left.len != right.len { return false; }
    for index in left.len {
        let a = left[index];
        let b = right[index];
        let lower_a = if a >= 'A' && a <= 'Z' { a + 32 } else { a };
        let lower_b = if b >= 'A' && b <= 'Z' { b + 32 } else { b };
        if lower_a != lower_b { return false; }
    }
    return true;
}

fn fiber_route_param(router: const http::Router&, name: const u8[:]) -> u8[>..] {
    for param in router.params {
        if fiber_param_name_equal(param.name, name) { return str(param.value); }
    }
    return "";
}

// RouteMatches and RouteParam preserve Fiber's default route case and
// trailing-slash behavior while delegating parameter syntax and path safety
// checks to goose-http.
fn RouteMatches(req: const http::Request&, method: const u8[:], path: const u8[:]) -> bool {
    var router = http::router(req);
    return FiberRouteOn(router, method, path);
}

fn RouteParam(req: const http::Request&, method: const u8[:], path: const u8[:], name: const u8[:]) -> u8[>..] {
    var router = http::router(req);
    if FiberRouteOn(router, method, path) { return fiber_route_param(router, name); }
    return "";
}

// RouteParamU64 matches W2's Fiber route generation for path fields ending in
// Id: malformed or missing values become zero, as they do through S::ToU.
fn RouteParamU64(req: const http::Request&, method: const u8[:], path: const u8[:], name: const u8[:]) -> u64 {
    return S::ToU(RouteParam(req, method, path, name));
}

fn RouteParamInt(req: const http::Request&, method: const u8[:], path: const u8[:], name: const u8[:]) -> i64 {
    return X::ToI(RouteParam(req, method, path, name));
}

fn RouteParamBool(req: const http::Request&, method: const u8[:], path: const u8[:], name: const u8[:]) -> bool {
    return X::ToBool(RouteParam(req, method, path, name));
}

// RouteParamJsonObject parses the text returned by RouteParam into caller-owned
// typed JSON storage. Keep the source text alive and unchanged while using tree
// because JsonTree retains a view of its source. Go's
// map[string]any equivalent becomes an S::JsonTree because Goose has no
// heterogeneous dynamic map.
fn RouteParamJsonObject(source: const u8[:], tree: S::JsonTree&) -> bool {
    if !S::JsonParseTree(tree, source) { return false; }
    return S::JsonTreeKind(S::JsonTreeRoot(tree)) == S::JSON_KIND_OBJECT;
}

// RouteParamJsonStrArr ports W.Context.ParamJsonStrArr and owns its decoded
// values in Goose's StringList representation.
fn RouteParamJsonStrArr(
    req: const http::Request&, method: const u8[:], path: const u8[:], name: const u8[:],
) -> A::StringList {
    return S::JsonToStrArr(RouteParam(req, method, path, name));
}

// RequestQuery returns a percent-decoded query value. A '+' is a space, as in
// Fiber's query parser.
fn RequestQuery(req: const http::Request&, name: const u8[:]) -> u8[>..] {
    let raw, found = http::query_of(req.target, name);
    guard found else { return []; }
    var value: u8[>..] = [];
    guard http::decode(raw, value, true) else { return []; }
    return value;
}

fn RequestQueryInt(req: const http::Request&, name: const u8[:]) -> i64 {
    return X::ToI(RequestQuery(req, name));
}

fn RequestQueryFloat(req: const http::Request&, name: const u8[:]) -> f64 {
    return X::ToF(RequestQuery(req, name));
}

fn append_cookie_value(field: const u8[:], name: const u8[:], output: u8[>..]&) -> bool {
    var start = 0;
    while start < field.len {
        var end = start;
        while end < field.len && field[end] != ';' { end++; }
        var pair_start = start;
        var pair_end = end;
        while pair_start < pair_end && (field[pair_start] == ' ' || field[pair_start] == '\t') { pair_start++; }
        while pair_end > pair_start && (field[pair_end - 1] == ' ' || field[pair_end - 1] == '\t') { pair_end--; }
        let equals = find(field[pair_start..pair_end], "=");
        if equals > 0 {
            let key_end = pair_start + equals;
            var key_stop = key_end;
            while key_stop > pair_start && (field[key_stop - 1] == ' ' || field[key_stop - 1] == '\t') { key_stop--; }
            if field[pair_start..key_stop] == name {
                var value_start = key_end + 1;
                var value_end = pair_end;
                while value_start < value_end && (field[value_start] == ' ' || field[value_start] == '\t') { value_start++; }
                while value_end > value_start && (field[value_end - 1] == ' ' || field[value_end - 1] == '\t') { value_end--; }
                if value_end - value_start >= 2 && field[value_start] == '"' && field[value_end - 1] == '"' {
                    value_start++;
                    value_end--;
                }
                output.append(field[value_start..value_end]);
                return true;
            }
        }
        if end == field.len { break; }
        start = end + 1;
    }
    return false;
}

fn RequestCookie(req: const http::Request&, name: const u8[:]) -> u8[>..], bool {
    var output: u8[>..] = [];
    var found = false;
    http::each_field(req) { field_name, field_value =>
        if !found && http::same_name(field_name, "Cookie") {
            found = append_cookie_value(field_value, name, output);
        }
    };
    return output, found;
}

fn RequestUserAgent(req: const http::Request&) -> u8[>..] {
    let value, _ = http::field_of(req, "User-Agent");
    return str(value);
}

fn RequestHeader(req: const http::Request&, name: const u8[:]) -> const u8[:], bool {
    return http::field_of(req, name);
}

// RequestHeaders snapshots every request header using lowercase names, as
// W.Context.Headers does. Header values borrow from req; key_storage owns the
// normalized names and must outlive the returned dictionary.
fn RequestHeaders(
    req:         const http::Request&,
    key_storage: u8[>..]&,
) -> dictionary<const u8[:], const u8[:]> {
    var headers = dictionary<const u8[:], const u8[:]> {};
    http::each_field(req) { field_name, field_value =>
        let normalized = S::ToLower(field_name);
        let key_start = key_storage.len;
        for byte in normalized { key_storage.push(byte); }
        headers.insert(key_storage[key_start..key_storage.len], field_value);
    };
    return headers;
}

// RequestId preserves Fiber's X-Request-ID when present. Otherwise it creates
// an r-prefixed, 128-bit random ID; unlike the Go middleware's lexid value, it
// is random rather than time-and-counter ordered.
fn RequestId(req: const http::Request&) -> u8[>..] {
    let value, found = RequestHeader(req, "X-Request-ID");
    if found && value.len > 0 { return str(value); }
    return str("r-", S::RandomCB63(2));
}

// InitRequestIdGenerator sets the same default widths, separator, and identity
// as lexid.Config. Use a distinct identity for each process sharing a store.
fn InitRequestIdGenerator(generator: RequestIdGenerator&, identity: const u8[:] = "~0") {
    generator.LastSecond = 0;
    generator.Counter = 0;
    generator.MinTimeLength = S::EncodeCB63((time_ns() / 1000000000) as! u64, 0).len;
    generator.MinCounterLength = S::EncodeCB63(4294967295, 0).len;
    generator.Separator = "~";
    generator.Identity = str(identity);
}

// NextLexidAt generates lexid's second/counter/identity value for the supplied
// Unix second. The explicit time makes the counter behavior deterministic in
// tests and is useful to callers that already have a request timestamp.
fn NextLexidAt(generator: RequestIdGenerator&, unix_seconds: i64) -> u8[>..] {
    if unix_seconds != generator.LastSecond {
        generator.LastSecond = unix_seconds;
        generator.Counter = 0;
    }
    if generator.Counter == 4294967295 {
        generator.Counter = 0;
    } else {
        generator.Counter += 1;
    }
    return str(
        S::EncodeCB63(unix_seconds as! u64, generator.MinTimeLength),
        generator.Separator,
        S::EncodeCB63(generator.Counter, generator.MinCounterLength),
        generator.Identity,
    );
}

// RequestIdWithGenerator preserves Fiber's inbound request ID and otherwise
// creates Go lexid-compatible output with the caller-owned generator.
fn RequestIdWithGenerator(req: const http::Request&, generator: RequestIdGenerator&) -> u8[>..] {
    let value, found = RequestHeader(req, "X-Request-ID");
    if found && value.len > 0 { return str(value); }
    return str("r-", NextLexidAt(generator, time_ns() / 1000000000));
}

fn request_forwarded_ip(value: const u8[:]) -> u8[>..] {
    let comma = find(value, ",");
    let first = if comma < 0 { value } else { value[0..comma] };
    return str(trim(first));
}

// RequestClientIP accepts the transport peer address from the server adapter.
// Forwarding headers are only honored when the caller explicitly trusts the
// immediate proxy; X-Forwarded-For's first address takes precedence.
fn RequestClientIP(req: const http::Request&, remote_ip: const u8[:], trust_forwarded_headers: bool) -> u8[>..] {
    if trust_forwarded_headers {
        let forwarded, has_forwarded = RequestHeader(req, "X-Forwarded-For");
        if has_forwarded {
            let first = request_forwarded_ip(forwarded);
            if first.len > 0 { return first; }
        }
        let real_ip, has_real_ip = RequestHeader(req, "X-Real-IP");
        if has_real_ip {
            let candidate = request_forwarded_ip(real_ip);
            if candidate.len > 0 { return candidate; }
        }
    }
    if remote_ip.len > 0 { return str(remote_ip); }
    return "0.0.0.0";
}

fn request_content_type_is_json(req: const http::Request&) -> bool {
    let content_type, found = RequestHeader(req, "Content-Type");
    guard found else { return false; }
    let media_type = S::ToLower(trim(content_type));
    let parameters = find(media_type, ";");
    // Fiber accepts vendor JSON types (for example application/problem+json)
    // by checking the normalized media type's json suffix.
    if parameters >= 0 { return ends_with(media_type[..parameters], "json"); }
    return ends_with(media_type, "json");
}

fn request_body_is_json(req: const http::Request&, body: const u8[:]) -> bool {
    return body.len > 0 && ((body[0] == '{') || request_content_type_is_json(req));
}

fn ParseRequestInput(req: const http::Request&, body: const u8[:], input: ParsedRequestInput&) -> bool {
    if input.json_nodes.len > 0 || input.json_decoded.len > 0 { return false; }
    input.body = body;
    input.json_body = request_body_is_json(req, body);
    input.form_body = http::has_type(req, "application/x-www-form-urlencoded");
    input.json_valid = false;
    if input.json_body {
        let root, parse_error = json::parse(body, input.json_nodes, input.json_decoded);
        input.json_valid = root && parse_error.len == 0;
    }
    return !input.json_body || input.json_valid;
}

fn request_json_key_matches(raw: const u8[:], wanted: const u8[:]) -> bool {
    if raw == wanted { return true; }
    if fiber_param_name_equal(raw, wanted) { return true; }
    var has_non_ascii = false;
    for index in raw.len {
        if raw[index] >= 128 { has_non_ascii = true; break; }
    }
    if !has_non_ascii {
        for index in wanted.len {
            if wanted[index] >= 128 { has_non_ascii = true; break; }
        }
    }
    if !has_non_ascii { return false; }
    return S::ToLower(raw) == S::ToLower(wanted);
}

// request_json_member mirrors encoding/json's tagged-field lookup: names are
// matched case-insensitively, and later matching object members replace earlier ones.
fn request_json_member(object: json::Node?, wanted: const u8[:]) -> json::Node? {
    guard object else { return null; }
    match object.val { Obj => {}, _ => { return null; } }
    var found: json::Node? = null;
    json::each(object) { item =>
        if request_json_key_matches(item.key, wanted) { found .= item; }
    };
    return found;
}

fn request_json_scalar_member(object: json::Node?, wanted: const u8[:]) -> json::Node? {
    guard object else { return null; }
    match object.val { Obj => {}, _ => { return null; } }
    var found:      json::Node? = null;
    var found_null: json::Node? = null;
    json::each(object) { item =>
        match item.val {
            Null => { if request_json_key_matches(item.key, wanted) { found_null .= item; } },
            _ => { if request_json_key_matches(item.key, wanted) { found .= item; } },
        }
    };
    if found { return found; }
    return found_null;
}

fn RequestInputString(req: const http::Request&, input: ParsedRequestInput&, name: const u8[:]) -> u8[>..] {
    let value, _ = RequestInputStringChecked(req, input, name);
    return value;
}

// RequestInputStringChecked returns false for a malformed JSON body or a
// present non-null JSON value that is not a string. Missing and null body
// values fall back to query input, matching scalar null handling in Go.
fn RequestInputStringChecked(req: const http::Request&, input: ParsedRequestInput&, name: const u8[:]) -> u8[>..], bool {
    if input.json_body {
        if !input.json_valid { return [], false; }
        let value = request_json_scalar_member(input.json_nodes[0], name);
        if value && !request_json_value_is_null(value) {
            let text, ok = json::as_string(value);
            if !ok { return [], false; }
            return str(text), true;
        }
    } else if input.form_body {
        var form_value: u8[>..] = [];
        if http::form_value(input.body, name, form_value) { return form_value, true; }
    }

    let raw, found = http::query_of(req.target, name);
    if found {
        var query_value: u8[>..] = [];
        if !http::decode(raw, query_value, true) { return [], false; }
        return query_value, true;
    }
    return [], true;
}

fn RequestInputInt(req: const http::Request&, input: ParsedRequestInput&, name: const u8[:]) -> i64, bool {
    if input.json_body && !input.json_valid { return 0, false; }
    if input.json_body && input.json_valid {
        let value = request_json_scalar_member(input.json_nodes[0], name);
        if value && !request_json_value_is_null(value) {
            let number, number_ok = json::as_i64(value);
            if number_ok { return number, true; }
            let text, string_ok = json::as_string(value);
            if string_ok { return S::AsI(text); }
            return 0, false;
        }
    }
    return S::AsI(RequestInputString(req, input, name));
}

fn RequestInputUint(req: const http::Request&, input: ParsedRequestInput&, name: const u8[:]) -> u64, bool {
    if input.json_body && !input.json_valid { return 0, false; }
    if input.json_body && input.json_valid {
        let value = request_json_scalar_member(input.json_nodes[0], name);
        if value && !request_json_value_is_null(value) {
            let number, number_ok = json::as_i64(value);
            if number_ok {
                if number < 0 { return 0, false; }
                return number as! u64, true;
            }
            let text, string_ok = json::as_string(value);
            if string_ok { return parse_uint(text, 10); }
            return 0, false;
        }
    }
    let text = RequestInputString(req, input, name);
    return parse_uint(text, 10);
}

fn RequestInputFloat(req: const http::Request&, input: ParsedRequestInput&, name: const u8[:]) -> f64, bool {
    if input.json_body && !input.json_valid { return 0.0, false; }
    if input.json_body && input.json_valid {
        let value = request_json_scalar_member(input.json_nodes[0], name);
        if value && !request_json_value_is_null(value) {
            let number, number_ok = json::as_f64(value);
            if number_ok { return number, true; }
            let text, string_ok = json::as_string(value);
            if string_ok { return S::AsF(text); }
            return 0.0, false;
        }
    }
    return S::AsF(RequestInputString(req, input, name));
}

fn parse_bool_value(value: const u8[:]) -> bool, bool {
    if value == "1" || value == "t" || value == "T" || value == "true" ||
        value == "TRUE" || value == "True" { return true, true; }
    if value == "0" || value == "f" || value == "F" || value == "false" ||
        value == "FALSE" || value == "False" { return false, true; }
    return false, false;
}

fn RequestInputBool(req: const http::Request&, input: ParsedRequestInput&, name: const u8[:]) -> bool, bool {
    if input.json_body && !input.json_valid { return false, false; }
    if input.json_body && input.json_valid {
        let value = request_json_scalar_member(input.json_nodes[0], name);
        if value && !request_json_value_is_null(value) {
            let parsed, parsed_ok = json::as_bool(value);
            if parsed_ok { return parsed, true; }
            let text, string_ok = json::as_string(value);
            if string_ok { return parse_bool_value(text); }
            return false, false;
        }
    }
    return parse_bool_value(RequestInputString(req, input, name));
}

fn field_tag_value(tags: const u8[:], wanted: const u8[:]) -> u8[>..], bool {
    var start = 0;
    while start < tags.len {
        while start < tags.len && (tags[start] == ' ' || tags[start] == '\t' || tags[start] == '`') { start++; }
        if start == tags.len { break; }

        let key_start = start;
        while start < tags.len && tags[start] != ':' && tags[start] != ' ' && tags[start] != '`' { start++; }
        if start == tags.len || tags[start] != ':' { continue; }
        let key = tags[key_start..start];
        start++;
        if start == tags.len || tags[start] != '"' { continue; }
        start++;
        let value_start = start;
        while start < tags.len {
            if tags[start] == '\\' {
                start += if start + 1 < tags.len { 2 } else { 1 };
                continue;
            }
            if tags[start] == '"' { break; }
            start++;
        }
        if start == tags.len { return [], false; }
        if key == wanted { return str(tags[value_start..start]), true; }
        start++;
    }
    return [], false;
}

fn field_input_name(field: StructField, tag_name: const u8[:]) -> u8[>..], bool {
    let tag_value, has_tag = field_tag_value(field.Tags, tag_name);
    if has_tag {
        let comma = find(tag_value, ",");
        let name = if comma >= 0 { tag_value[0..comma] } else { tag_value };
        if name == "-" { return [], false; }
        if name.len > 0 { return str(name), true; }
    }
    return str(field.Name), field.Name.len > 0;
}

fn field_json_string_option(field: StructField) -> bool {
    let tag_value, has_tag = field_tag_value(field.Tags, "json");
    if !has_tag { return false; }
    let first_option = find(tag_value, ",");
    if first_option < 0 { return false; }
    var start = first_option + 1;
    while start < tag_value.len {
        let next_option = find(tag_value[start..], ",");
        let end = if next_option < 0 { tag_value.len } else { start + next_option };
        if tag_value[start..end] == "string" { return true; }
        if next_option < 0 { break; }
        start = end + 1;
    }
    return false;
}

fn request_field_name_matches(raw: const u8[:], wanted: const u8[:]) -> bool {
    var name: u8[>..] = [];
    if !http::decode(raw, name, true) { return false; }
    if name == wanted { return true; }
    return name.len == wanted.len + 2 && name[..wanted.len] == wanted && name[wanted.len..] == "[]";
}

fn RequestFieldString(req: const http::Request&, input: ParsedRequestInput&, field: StructField) -> u8[>..] {
    let query_name, query_ok = field_input_name(field, "query");
    let json_name, json_ok = field_input_name(field, "json");
    let form_name, form_ok = field_input_name(field, "form");
    if input.json_body {
        if input.json_valid && json_ok {
            let value = request_json_scalar_member(input.json_nodes[0], json_name);
            let text, ok = json::as_string(value);
            if ok { return str(text); }
        }
    } else if input.form_body && form_ok {
        var form_value: u8[>..] = [];
        if http::form_value(input.body, form_name, form_value) { return form_value; }
    }
    if query_ok { return RequestQuery(req, query_name); }
    return [];
}

fn request_json_value_is_null(value: json::Node?) -> bool {
    guard value else { return false; }
    match value.val {
        Null => { return true; },
        _ => { return false; },
    }
}

// RequestFieldStringChecked reports malformed present JSON/form/query values
// while treating a missing optional string as a successful empty value.
fn RequestFieldStringChecked(req: const http::Request&, input: ParsedRequestInput&, field: StructField) -> u8[>..], bool {
    let json_name, json_ok = field_input_name(field, "json");
    if input.json_body && input.json_valid && json_ok {
        let value = request_json_scalar_member(input.json_nodes[0], json_name);
        if value && !request_json_value_is_null(value) {
            let text, ok = json::as_string(value);
            if !ok { return [], false; }
            return str(text), true;
        }
    }

    let form_name, form_ok = field_input_name(field, "form");
    if input.form_body && form_ok {
        var form_value: u8[>..] = [];
        if http::form_value(input.body, form_name, form_value) { return form_value, true; }
    }

    let query_name, query_ok = field_input_name(field, "query");
    if query_ok {
        let raw, found = http::query_of(req.target, query_name);
        if found {
            var value: u8[>..] = [];
            if !http::decode(raw, value, true) { return [], false; }
            return value, true;
        }
    }
    return [], true;
}

// RequestFieldPresent distinguishes an omitted optional field from an invalid
// value. Body values take precedence over query values, matching RequestField*.
fn RequestFieldPresent(req: const http::Request&, input: ParsedRequestInput&, field: StructField) -> bool {
    let json_name, json_ok = field_input_name(field, "json");
    if input.json_body && input.json_valid && json_ok {
        let value = request_json_scalar_member(input.json_nodes[0], json_name);
        if value && !request_json_value_is_null(value) { return true; }
    }

    let form_name, form_ok = field_input_name(field, "form");
    if input.form_body && form_ok {
        var found = false;
        http::each_form(input.body) { raw_name, _ =>
            if request_field_name_matches(raw_name, form_name) { found = true; }
        };
        if found { return true; }
    }

    let query_name, query_ok = field_input_name(field, "query");
    if query_ok {
        var found = false;
        http::each_query(req.target) { raw_name, _ =>
            if request_field_name_matches(raw_name, query_name) { found = true; }
        };
        return found;
    }
    return false;
}

fn RequestFieldInt(req: const http::Request&, input: ParsedRequestInput&, field: StructField) -> i64, bool {
    let json_name, json_ok = field_input_name(field, "json");
    if input.json_body && input.json_valid && json_ok {
        let value = request_json_scalar_member(input.json_nodes[0], json_name);
        if value && !request_json_value_is_null(value) {
            if field_json_string_option(field) {
                let text, string_ok = json::as_string(value);
                if !string_ok { return 0, false; }
                let number, number_ok = S::AsI(text);
                if !number_ok || !request_int_fits_type(number, field.Type) { return 0, false; }
                return number, true;
            }
            return request_json_int_value(value, field.Type);
        }
    }
    let number, ok = S::AsI(RequestFieldString(req, input, field));
    if !ok || !request_int_fits_type(number, field.Type) { return 0, false; }
    return number, true;
}

fn RequestFieldUint(req: const http::Request&, input: ParsedRequestInput&, field: StructField) -> u64, bool {
    let json_name, json_ok = field_input_name(field, "json");
    if input.json_body && input.json_valid && json_ok {
        let value = request_json_scalar_member(input.json_nodes[0], json_name);
        if value && !request_json_value_is_null(value) {
            if field_json_string_option(field) {
                let text, string_ok = json::as_string(value);
                if !string_ok { return 0, false; }
                let number, number_ok = parse_uint(text, 10);
                if !number_ok || !request_uint_fits_type(number, field.Type) { return 0, false; }
                return number, true;
            }
            return request_json_uint_value(value, field.Type);
        }
    }
    let number, ok = parse_uint(RequestFieldString(req, input, field), 10);
    if !ok || !request_uint_fits_type(number, field.Type) { return 0, false; }
    return number, true;
}

fn RequestFieldFloat(req: const http::Request&, input: ParsedRequestInput&, field: StructField) -> f64, bool {
    let json_name, json_ok = field_input_name(field, "json");
    if input.json_body && input.json_valid && json_ok {
        let value = request_json_scalar_member(input.json_nodes[0], json_name);
        if value && !request_json_value_is_null(value) {
            if field_json_string_option(field) {
                let text, string_ok = json::as_string(value);
                if !string_ok { return 0.0, false; }
                return S::AsF(text);
            }
            return json::as_f64(value);
        }
    }
    return S::AsF(RequestFieldString(req, input, field));
}

// RequestFieldFloat32 applies Go float32 decoding semantics, including
// narrowing and rejecting values outside the float32 range.
fn RequestFieldFloat32(req: const http::Request&, input: ParsedRequestInput&, field: StructField) -> f32, bool {
    let json_name, json_ok = field_input_name(field, "json");
    if input.json_body && input.json_valid && json_ok {
        let value = request_json_scalar_member(input.json_nodes[0], json_name);
        if value && !request_json_value_is_null(value) {
            if field_json_string_option(field) {
                let text, string_ok = json::as_string(value);
                if !string_ok { return 0.0, false; }
                return request_text_float32_value(text);
            }
            return request_json_float32_value(value);
        }
    }
    return request_text_float32_value(RequestFieldString(req, input, field));
}

fn RequestFieldBool(req: const http::Request&, input: ParsedRequestInput&, field: StructField) -> bool, bool {
    let json_name, json_ok = field_input_name(field, "json");
    if input.json_body && input.json_valid && json_ok {
        let value = request_json_scalar_member(input.json_nodes[0], json_name);
        if value && !request_json_value_is_null(value) {
            if field_json_string_option(field) {
                let text, string_ok = json::as_string(value);
                if !string_ok { return false, false; }
                return parse_bool_value(text);
            }
            return json::as_bool(value);
        }
    }
    return parse_bool_value(RequestFieldString(req, input, field));
}

// RequestFieldJsonNode returns a field's JSON node using its json tag. It
// exposes nested objects and arrays for handlers that need application types
// not represented by W2's scalar readers.
fn RequestFieldJsonNode(input: ParsedRequestInput&, field: StructField) -> json::Node? {
    if !input.json_body || !input.json_valid || input.json_nodes.len == 0 { return null; }
    let json_name, json_ok = field_input_name(field, "json");
    if !json_ok { return null; }
    return request_json_member(input.json_nodes[0], json_name);
}

// RequestModelFieldNode resolves a tagged field inside a nested JSON object.
// Handlers can compose these readers for statically typed nested models.
fn RequestModelFieldNode(parent: json::Node?, field: StructField) -> json::Node? {
    guard parent else { return null; }
    let json_name, json_ok = field_input_name(field, "json");
    if !json_ok { return null; }
    return request_json_member(parent, json_name);
}

fn RequestModelScalarFieldNode(parent: json::Node?, field: StructField) -> json::Node? {
    let json_name, json_ok = field_input_name(field, "json");
    if !json_ok { return null; }
    return request_json_scalar_member(parent, json_name);
}

fn RequestModelFieldIsNull(parent: json::Node?, field: StructField) -> bool {
    let value = RequestModelFieldNode(parent, field);
    guard value else { return false; }
    match value.val { Null => { return true; }, _ => { return false; } }
}

fn RequestModelStringView(parent: json::Node?, field: StructField) -> const u8[:], bool {
    let value = RequestModelScalarFieldNode(parent, field);
    guard value else { return "", false; }
    match value.val { Null => { return "", true; }, _ => {} }
    let text, ok = json::as_string(value);
    if !ok { return "", false; }
    return text, true;
}

fn RequestModelString(parent: json::Node?, field: StructField) -> u8[>..], bool {
    let value = RequestModelScalarFieldNode(parent, field);
    guard value else { return [], false; }
    match value.val { Null => { return [], true; }, _ => {} }
    let text, ok = json::as_string(value);
    if !ok { return [], false; }
    return str(text), true;
}

fn RequestModelInt(parent: json::Node?, field: StructField) -> i64, bool {
    let value = RequestModelScalarFieldNode(parent, field);
    guard value else { return 0, false; }
    match value.val { Null => { return 0, true; }, _ => {} }
    if field_json_string_option(field) {
        let text, string_ok = json::as_string(value);
        if !string_ok { return 0, false; }
        let number, number_ok = S::AsI(text);
        if !number_ok || !request_int_fits_type(number, field.Type) { return 0, false; }
        return number, true;
    }
    return request_json_int_value(value, field.Type);
}

fn RequestModelUint(parent: json::Node?, field: StructField) -> u64, bool {
    let value = RequestModelScalarFieldNode(parent, field);
    guard value else { return 0, false; }
    match value.val { Null => { return 0, true; }, _ => {} }
    if field_json_string_option(field) {
        let text, string_ok = json::as_string(value);
        if !string_ok { return 0, false; }
        let number, number_ok = parse_uint(text, 10);
        if !number_ok || !request_uint_fits_type(number, field.Type) { return 0, false; }
        return number, true;
    }
    return request_json_uint_value(value, field.Type);
}

fn RequestModelFloat(parent: json::Node?, field: StructField) -> f64, bool {
    let value = RequestModelScalarFieldNode(parent, field);
    guard value else { return 0.0, false; }
    match value.val { Null => { return 0.0, true; }, _ => {} }
    if field_json_string_option(field) {
        let text, string_ok = json::as_string(value);
        if !string_ok { return 0.0, false; }
        return S::AsF(text);
    }
    return json::as_f64(value);
}

// RequestModelFloat32 matches Go's float32 model field conversion and
// rejects numeric or ,string values outside the representable range.
fn RequestModelFloat32(parent: json::Node?, field: StructField) -> f32, bool {
    let value = RequestModelScalarFieldNode(parent, field);
    guard value else { return 0.0, false; }
    match value.val { Null => { return 0.0, true; }, _ => {} }
    if field_json_string_option(field) {
        let text, string_ok = json::as_string(value);
        if !string_ok { return 0.0, false; }
        return request_text_float32_value(text);
    }
    return request_json_float32_value(value);
}

fn RequestModelBool(parent: json::Node?, field: StructField) -> bool, bool {
    let value = RequestModelScalarFieldNode(parent, field);
    guard value else { return false, false; }
    match value.val { Null => { return false, true; }, _ => {} }
    if field_json_string_option(field) {
        let text, string_ok = json::as_string(value);
        if !string_ok { return false, false; }
        return parse_bool_value(text);
    }
    return json::as_bool(value);
}

// request_each_object validates that every array member is an object before
// calling the visitor, so malformed arrays cannot leave partially applied
// model updates in the caller.
fn request_each_object<F: fn(json::Node)>(node: json::Node?) -> bool {
    guard node else { return false; }
    match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        match item.val { Obj => {}, _ => { valid = false; } }
    };
    if !valid { return false; }
    json::each(node) { item => F(item); };
    return true;
}

// request_each_model validates an array of Go-style model values before
// visiting it. A null slice is empty, and null members represent zero values.
fn request_each_model<F: fn(json::Node)>(node: json::Node?) -> bool {
    guard node else { return false; }
    match node.val { Null => { return true; }, Arr => {}, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        match item.val { Obj => {}, Null => {}, _ => { valid = false; } }
    };
    if !valid { return false; }
    json::each(node) { item => F(item); };
    return true;
}

// RequestModelEachObject visits each object in a nested model array. The
// visitor may use RequestModel* readers for typed fields on each item.
fn RequestModelEachObject<F: fn(json::Node)>(parent: json::Node?, field: StructField) -> bool {
    return request_each_object(RequestModelFieldNode(parent, field)) { item => F(item); };
}

// request_each_object_field validates and visits every matching object or
// null member in source order. This preserves encoding/json merge behavior for
// repeated struct- and map-valued keys.
fn request_each_object_field<F: fn(json::Node)>(parent: json::Node?, name: const u8[:]) -> bool, bool {
    guard parent else { return false, false; }
    match parent.val { Obj => {}, _ => { return false, false; } }
    var valid = true;
    var found = false;
    json::each(parent) { item =>
        if request_json_key_matches(item.key, name) {
            found = true;
            match item.val { Null => {}, Obj => {}, _ => { valid = false; } }
        }
    };
    if !valid { return false, found; }
    json::each(parent) { item =>
        if request_json_key_matches(item.key, name) {
            F(item);
        }
    };
    return true, found;
}

// RequestModelEachFieldObject visits every matching object or null value for
// a repeated nested struct field, in source order. Null values are no-ops.
fn RequestModelEachFieldObject<F: fn(json::Node)>(parent: json::Node?, field: StructField) -> bool, bool {
    let name, found = field_input_name(field, "json");
    if !found { return true, false; }
    return request_each_object_field(parent, name) { item => F(item); };
}

// RequestModelEachFieldValue visits repeated object or null values for a
// nested JSON field, in source order.
fn RequestModelEachFieldValue<F: fn(json::Node)>(parent: json::Node?, field: StructField) -> bool, bool {
    return RequestModelEachFieldObject(parent, field) { item => F(item); };
}

// RequestModelEachModel visits nested arrays of Go-style model values.
// Null slices are empty and null elements are passed through for zero-value binding.
fn RequestModelEachModel<F: fn(json::Node)>(parent: json::Node?, field: StructField) -> bool {
    return request_each_model(RequestModelFieldNode(parent, field)) { item => F(item); };
}

fn RequestModelStringArray(parent: json::Node?, field: StructField, values: const u8[:][>..]&) -> bool {
    values = [];
    let node = RequestModelFieldNode(parent, field);
    guard node else { return false; }
    match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        match item.val {
            Null => { values.push(""); },
            _ => {
                let value, ok = json::as_string(item);
                if ok { values.push(value); } else { valid = false; }
            },
        }
    };
    if !valid { values = []; }
    return valid;
}

fn RequestModelBytesArray(parent: json::Node?, field: StructField, values: u8[>..]&) -> bool {
    values = [];
    let node = RequestModelFieldNode(parent, field);
    guard node else { return false; }
    match node.val { Null => { return true; }, Str => {}, _ => { return false; } }
    let encoded, ok = json::as_string(node);
    if !ok { return false; }
    var decoded: u8[>..] = [];
    if !base64::decode(decoded, encoded) { return false; }
    values = copy(decoded);
    return true;
}

fn RequestModelIntArray(parent: json::Node?, field: StructField, values: i64[>..]&) -> bool {
    values = [];
    let node = RequestModelFieldNode(parent, field);
    guard node else { return false; }
    match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        let value, ok = request_json_int_value(item, field.Type);
        if ok { values.push(value); } else { valid = false; }
    };
    if !valid { values = []; }
    return valid;
}

fn request_uint_fits_type(value: u64, type_name: const u8[:]) -> bool {
    if type_name == "uint8" && value > 255 { return false; }
    if type_name == "uint16" && value > 65535 { return false; }
    if type_name == "uint32" && value > 4294967295 { return false; }
    return true;
}

fn request_int_fits_type(value: i64, type_name: const u8[:]) -> bool {
    if type_name == "int8" && (value < -128 || value > 127) { return false; }
    if type_name == "int16" && (value < -32768 || value > 32767) { return false; }
    if type_name == "int32" && (value < -2147483648 || value > 2147483647) { return false; }
    return true;
}

fn request_json_int_value(node: const json::Node&, type_name: const u8[:]) -> i64, bool {
    match node.val { Null => { return 0, true; }, _ => {} }
    let value, ok = json::as_i64(node);
    if !ok || !request_int_fits_type(value, type_name) { return 0, false; }
    return value, true;
}

// Goose's JSON number reader currently exposes exact integers as i64. This
// accepts non-negative JSON integers in that range and leaves larger unsigned
// JSON values to the application's own decoder.
fn request_json_uint_value(node: const json::Node&, type_name: const u8[:]) -> u64, bool {
    match node.val { Null => { return 0, true; }, _ => {} }
    let value, ok = json::as_i64(node);
    if !ok || value < 0 { return 0, false; }
    let unsigned = value as! u64;
    if !request_uint_fits_type(unsigned, type_name) { return 0, false; }
    return unsigned, true;
}

fn RequestModelUintArray(parent: json::Node?, field: StructField, values: u64[>..]&) -> bool {
    values = [];
    let node = RequestModelFieldNode(parent, field);
    guard node else { return false; }
    match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        let value, ok = request_json_uint_value(item, field.Type);
        if ok { values.push(value); } else { valid = false; }
    };
    if !valid { values = []; }
    return valid;
}

fn RequestModelFloatArray(parent: json::Node?, field: StructField, values: f64[>..]&) -> bool {
    values = [];
    let node = RequestModelFieldNode(parent, field);
    guard node else { return false; }
    match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        match item.val {
            Null => { values.push(0.0); },
            _ => {
                let value, ok = json::as_f64(item);
                if ok { values.push(value); } else { valid = false; }
            },
        }
    };
    if !valid { values = []; }
    return valid;
}

fn RequestModelFloat32Array(parent: json::Node?, field: StructField, values: f32[>..]&) -> bool {
    values = [];
    let node = RequestModelFieldNode(parent, field);
    guard node else { return false; }
    match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        let value, ok = request_json_float32_value(item);
        if ok { values.push(value); } else { valid = false; }
    };
    if !valid { values = []; }
    return valid;
}

fn RequestModelBoolArray(parent: json::Node?, field: StructField, values: bool[>..]&) -> bool {
    values = [];
    let node = RequestModelFieldNode(parent, field);
    guard node else { return false; }
    match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        match item.val {
            Null => { values.push(false); },
            _ => {
                let value, ok = json::as_bool(item);
                if ok { values.push(value); } else { valid = false; }
            },
        }
    };
    if !valid { values = []; }
    return valid;
}

fn RequestModelStringMapValue(node: const json::Node&, values: dictionary<const u8[:], const u8[:]>&) -> bool {
    match node.val { Obj => {}, Null => { M::Clear(values); return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        match item.val {
            Null => { M::Set(values, item.key, ""); },
            _ => {
                let value, ok = json::as_string(item);
                if ok { M::Set(values, item.key, value); } else { valid = false; }
            },
        }
    };
    if !valid { M::Clear(values); }
    return valid;
}

fn RequestModelStringMap(
    parent: json::Node?, field: StructField,
    values: dictionary<const u8[:], const u8[:]>&,
) -> bool {
    M::Clear(values);
    var valid = true;
    let field_ok, found = RequestModelEachFieldValue(parent, field) { item =>
        if !RequestModelStringMapValue(item, values) { valid = false; }
    };
    if !field_ok || !valid { M::Clear(values); return false; }
    return found;
}

fn request_json_int_map_value(node: const json::Node&, type_name: const u8[:]) -> i64, bool {
    return request_json_int_value(node, type_name);
}

fn request_json_uint_map_value(node: const json::Node&, type_name: const u8[:]) -> u64, bool {
    return request_json_uint_value(node, type_name);
}

fn RequestModelIntMapValue(node: const json::Node&, field: StructField, values: dictionary<const u8[:], i64>&) -> bool {
    match node.val { Obj => {}, Null => { M::Clear(values); return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        let value, ok = request_json_int_map_value(item, field.Type);
        if ok { M::Set(values, item.key, value); } else { valid = false; }
    };
    if !valid { M::Clear(values); }
    return valid;
}

fn RequestModelIntMap(parent: json::Node?, field: StructField, values: dictionary<const u8[:], i64>&) -> bool {
    M::Clear(values);
    var valid = true;
    let field_ok, found = RequestModelEachFieldValue(parent, field) { item =>
        if !RequestModelIntMapValue(item, field, values) { valid = false; }
    };
    if !field_ok || !valid { M::Clear(values); return false; }
    return found;
}

fn RequestModelUintMapValue(node: const json::Node&, field: StructField, values: dictionary<const u8[:], u64>&) -> bool {
    match node.val { Obj => {}, Null => { M::Clear(values); return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        let value, ok = request_json_uint_map_value(item, field.Type);
        if ok { M::Set(values, item.key, value); } else { valid = false; }
    };
    if !valid { M::Clear(values); }
    return valid;
}

fn RequestModelUintMap(parent: json::Node?, field: StructField, values: dictionary<const u8[:], u64>&) -> bool {
    M::Clear(values);
    var valid = true;
    let field_ok, found = RequestModelEachFieldValue(parent, field) { item =>
        if !RequestModelUintMapValue(item, field, values) { valid = false; }
    };
    if !field_ok || !valid { M::Clear(values); return false; }
    return found;
}

fn RequestModelFloatMapValue(node: const json::Node&, values: dictionary<const u8[:], f64>&) -> bool {
    match node.val { Obj => {}, Null => { M::Clear(values); return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        match item.val {
            Null => { M::Set(values, item.key, 0.0); },
            _ => {
                let value, ok = json::as_f64(item);
                if ok { M::Set(values, item.key, value); } else { valid = false; }
            },
        }
    };
    if !valid { M::Clear(values); }
    return valid;
}

fn RequestModelFloatMap(parent: json::Node?, field: StructField, values: dictionary<const u8[:], f64>&) -> bool {
    M::Clear(values);
    var valid = true;
    let field_ok, found = RequestModelEachFieldValue(parent, field) { item =>
        if !RequestModelFloatMapValue(item, values) { valid = false; }
    };
    if !field_ok || !valid { M::Clear(values); return false; }
    return found;
}

fn request_json_float32_value(node: const json::Node&) -> f32, bool {
    match node.val { Null => { return 0.0, true; }, _ => {} }
    let value, ok = json::as_f64(node);
    if !ok { return 0.0, false; }
    if value > 3.4028234663852886e38 || value < -3.4028234663852886e38 { return 0.0, false; }
    let narrowed = value as! f32;
    return narrowed, true;
}

fn request_text_float32_value(text: const u8[:]) -> f32, bool {
    let value, ok = S::AsF(text);
    if !ok { return 0.0, false; }
    if value > 3.4028234663852886e38 || value < -3.4028234663852886e38 { return 0.0, false; }
    let narrowed = value as! f32;
    return narrowed, true;
}

fn RequestModelFloat32MapValue(node: const json::Node&, values: dictionary<const u8[:], f32>&) -> bool {
    match node.val { Obj => {}, Null => { M::Clear(values); return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        let value, ok = request_json_float32_value(item);
        if ok { M::Set(values, item.key, value); } else { valid = false; }
    };
    if !valid { M::Clear(values); }
    return valid;
}

fn RequestModelFloat32Map(parent: json::Node?, field: StructField, values: dictionary<const u8[:], f32>&) -> bool {
    M::Clear(values);
    var valid = true;
    let field_ok, found = RequestModelEachFieldValue(parent, field) { item =>
        if !RequestModelFloat32MapValue(item, values) { valid = false; }
    };
    if !field_ok || !valid { M::Clear(values); return false; }
    return found;
}

fn RequestModelBoolMapValue(node: const json::Node&, values: dictionary<const u8[:], bool>&) -> bool {
    match node.val { Obj => {}, Null => { M::Clear(values); return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        match item.val {
            Null => { M::Set(values, item.key, false); },
            _ => {
                let value, ok = json::as_bool(item);
                if ok { M::Set(values, item.key, value); } else { valid = false; }
            },
        }
    };
    if !valid { M::Clear(values); }
    return valid;
}

fn RequestModelBoolMap(parent: json::Node?, field: StructField, values: dictionary<const u8[:], bool>&) -> bool {
    M::Clear(values);
    var valid = true;
    let field_ok, found = RequestModelEachFieldValue(parent, field) { item =>
        if !RequestModelBoolMapValue(item, values) { valid = false; }
    };
    if !field_ok || !valid { M::Clear(values); return false; }
    return found;
}

fn RequestFieldStringArray(input: ParsedRequestInput&, field: StructField, values: const u8[:][>..]&) -> bool {
    values = [];
    let node = RequestFieldJsonNode(input, field);
    guard node else { return false; }
    match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        match item.val {
            Null => { values.push(""); },
            _ => {
                let value, ok = json::as_string(item);
                if ok { values.push(value); } else { valid = false; }
            },
        }
    };
    if !valid { values = []; }
    return valid;
}

fn RequestFieldIntArray(input: ParsedRequestInput&, field: StructField, values: i64[>..]&) -> bool {
    values = [];
    let node = RequestFieldJsonNode(input, field);
    guard node else { return false; }
    match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        let value, ok = request_json_int_value(item, field.Type);
        if ok { values.push(value); } else { valid = false; }
    };
    if !valid { values = []; }
    return valid;
}

fn RequestFieldUintArray(input: ParsedRequestInput&, field: StructField, values: u64[>..]&) -> bool {
    values = [];
    let node = RequestFieldJsonNode(input, field);
    guard node else { return false; }
    match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        let value, ok = request_json_uint_value(item, field.Type);
        if ok { values.push(value); } else { valid = false; }
    };
    if !valid { values = []; }
    return valid;
}

fn RequestFieldFloatArray(input: ParsedRequestInput&, field: StructField, values: f64[>..]&) -> bool {
    values = [];
    let node = RequestFieldJsonNode(input, field);
    guard node else { return false; }
    match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        match item.val {
            Null => { values.push(0.0); },
            _ => {
                let value, ok = json::as_f64(item);
                if ok { values.push(value); } else { valid = false; }
            },
        }
    };
    if !valid { values = []; }
    return valid;
}

fn RequestFieldFloat32Array(input: ParsedRequestInput&, field: StructField, values: f32[>..]&) -> bool {
    values = [];
    let node = RequestFieldJsonNode(input, field);
    guard node else { return false; }
    match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        let value, ok = request_json_float32_value(item);
        if ok { values.push(value); } else { valid = false; }
    };
    if !valid { values = []; }
    return valid;
}

fn RequestFieldBoolArray(input: ParsedRequestInput&, field: StructField, values: bool[>..]&) -> bool {
    values = [];
    let node = RequestFieldJsonNode(input, field);
    guard node else { return false; }
    match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
    var valid = true;
    json::each(node) { item =>
        match item.val {
            Null => { values.push(false); },
            _ => {
                let value, ok = json::as_bool(item);
                if ok { values.push(value); } else { valid = false; }
            },
        }
    };
    if !valid { values = []; }
    return valid;
}

// Visits decoded form or query values in request order. A present form field
// replaces query values, matching Fiber's QueryParser followed by BodyParser.
fn request_field_each_text<F: fn(const u8[:])>(
    req: const http::Request&, input: ParsedRequestInput&, field: StructField,
) -> bool {
    let form_name, form_ok = field_input_name(field, "form");
    if input.form_body && form_ok {
        var found = false;
        var valid = true;
        http::each_form(input.body) { raw_name, raw_value =>
            if request_field_name_matches(raw_name, form_name) {
                found = true;
                var value: u8[>..] = [];
                if http::decode(raw_value, value, true) { F(value); } else { valid = false; }
            }
        };
        if found { return valid; }
    }

    let query_name, query_ok = field_input_name(field, "query");
    if query_ok {
        var valid = true;
        http::each_query(req.target) { raw_name, raw_value =>
            if request_field_name_matches(raw_name, query_name) {
                var value: u8[>..] = [];
                if http::decode(raw_value, value, true) { F(value); } else { valid = false; }
            }
        };
        return valid;
    }
    return true;
}

// Generated input binders copy string-array values so decoded form/query data
// remains valid independently of parser scratch space.
fn RequestFieldStringArrayInput(
    req:    const http::Request&, input: ParsedRequestInput&, field: StructField,
    values: A::StringList&,
) -> bool {
    A::StringListClear(values);
    let node = RequestFieldJsonNode(input, field);
    if node {
        match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
        var valid = true;
        json::each(node) { item =>
            match item.val {
                Null => { A::StringListPush(values, ""); },
                _ => {
                    let value, ok = json::as_string(item);
                    if ok { A::StringListPush(values, value); } else { valid = false; }
                },
            }
        };
        if !valid { A::StringListClear(values); return false; }
    } else {
        let valid = request_field_each_text(req, input, field) { value => A::StringListPush(values, value); };
        if !valid { A::StringListClear(values); return false; }
    }
    return true;
}

fn RequestFieldBytesArrayInput(
    req:    const http::Request&, input: ParsedRequestInput&, field: StructField,
    values: u8[>..]&,
) -> bool {
    values = [];
    let node = RequestFieldJsonNode(input, field);
    if node {
        match node.val { Null => { return true; }, Str => {}, _ => { return false; } }
        let encoded, ok = json::as_string(node);
        if !ok { return false; }
        var decoded: u8[>..] = [];
        if !base64::decode(decoded, encoded) { return false; }
        values = copy(decoded);
        return true;
    }

    var valid = true;
    request_field_each_text(req, input, field) { text =>
        if text.len == 0 { values.push(0); }
        else {
            let value, ok = parse_uint(text, 10);
            if ok && value <= 255 { values.push(value as! u8); } else { valid = false; }
        }
    };
    if !valid { values = []; }
    return valid;
}

fn RequestFieldIntArrayInput(
    req:    const http::Request&, input: ParsedRequestInput&, field: StructField,
    values: i64[>..]&,
) -> bool {
    values = [];
    let node = RequestFieldJsonNode(input, field);
    if node {
        match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
        var valid = true;
        json::each(node) { item =>
            let value, ok = request_json_int_value(item, field.Type);
            if ok { values.push(value); } else { valid = false; }
        };
        if !valid { values = []; }
        return valid;
    }
    var valid = true;
    request_field_each_text(req, input, field) { text =>
        if text.len == 0 { values.push(0); }
        else {
            let value, ok = S::AsI(text);
            if ok && request_int_fits_type(value, field.Type) { values.push(value); } else { valid = false; }
        }
    };
    if !valid { values = []; }
    return valid;
}

fn RequestFieldUintArrayInput(
    req:    const http::Request&, input: ParsedRequestInput&, field: StructField,
    values: u64[>..]&,
) -> bool {
    values = [];
    let node = RequestFieldJsonNode(input, field);
    if node {
        match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
        var valid = true;
        json::each(node) { item =>
            let value, ok = request_json_uint_value(item, field.Type);
            if ok { values.push(value); } else { valid = false; }
        };
        if !valid { values = []; }
        return valid;
    }
    var valid = true;
    request_field_each_text(req, input, field) { text =>
        if text.len == 0 { values.push(0); }
        else {
            let value, ok = parse_uint(text, 10);
            if ok && request_uint_fits_type(value, field.Type) { values.push(value); } else { valid = false; }
        }
    };
    if !valid { values = []; }
    return valid;
}

fn RequestFieldFloatArrayInput(
    req:    const http::Request&, input: ParsedRequestInput&, field: StructField,
    values: f64[>..]&,
) -> bool {
    values = [];
    let node = RequestFieldJsonNode(input, field);
    if node {
        match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
        var valid = true;
        json::each(node) { item =>
            match item.val {
                Null => { values.push(0.0); },
                _ => {
                    let value, ok = json::as_f64(item);
                    if ok { values.push(value); } else { valid = false; }
                },
            }
        };
        if !valid { values = []; }
        return valid;
    }
    var valid = true;
    request_field_each_text(req, input, field) { text =>
        if text.len == 0 { values.push(0.0); }
        else {
            let value, ok = S::AsF(text);
            if ok { values.push(value); } else { valid = false; }
        }
    };
    if !valid { values = []; }
    return valid;
}

fn RequestFieldFloat32ArrayInput(
    req:    const http::Request&, input: ParsedRequestInput&, field: StructField,
    values: f32[>..]&,
) -> bool {
    values = [];
    let node = RequestFieldJsonNode(input, field);
    if node {
        match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
        var valid = true;
        json::each(node) { item =>
            let value, ok = request_json_float32_value(item);
            if ok { values.push(value); } else { valid = false; }
        };
        if !valid { values = []; }
        return valid;
    }
    var valid = true;
    request_field_each_text(req, input, field) { text =>
        if text.len == 0 { values.push(0.0); }
        else {
            let value, ok = request_text_float32_value(text);
            if ok { values.push(value); } else { valid = false; }
        }
    };
    if !valid { values = []; }
    return valid;
}

fn RequestFieldBoolArrayInput(
    req:    const http::Request&, input: ParsedRequestInput&, field: StructField,
    values: bool[>..]&,
) -> bool {
    values = [];
    let node = RequestFieldJsonNode(input, field);
    if node {
        match node.val { Arr => {}, Null => { return true; }, _ => { return false; } }
        var valid = true;
        json::each(node) { item =>
            match item.val {
                Null => { values.push(false); },
                _ => {
                    let value, ok = json::as_bool(item);
                    if ok { values.push(value); } else { valid = false; }
                },
            }
        };
        if !valid { values = []; }
        return valid;
    }
    var valid = true;
    request_field_each_text(req, input, field) { text =>
        if text.len == 0 { values.push(false); }
        else {
            let value, ok = parse_bool_value(text);
            if ok { values.push(value); } else { valid = false; }
        }
    };
    if !valid { values = []; }
    return valid;
}

fn RequestFieldStringMap(
    input:  ParsedRequestInput&, field: StructField,
    values: dictionary<const u8[:], const u8[:]>&,
) -> bool {
    if !input.json_body || !input.json_valid || input.json_nodes.len == 0 { M::Clear(values); return false; }
    return RequestModelStringMap(input.json_nodes[0], field, values);
}

fn RequestFieldIntMap(
    input:  ParsedRequestInput&, field: StructField,
    values: dictionary<const u8[:], i64>&,
) -> bool {
    if !input.json_body || !input.json_valid || input.json_nodes.len == 0 { M::Clear(values); return false; }
    return RequestModelIntMap(input.json_nodes[0], field, values);
}

fn RequestFieldUintMap(
    input:  ParsedRequestInput&, field: StructField,
    values: dictionary<const u8[:], u64>&,
) -> bool {
    if !input.json_body || !input.json_valid || input.json_nodes.len == 0 { M::Clear(values); return false; }
    return RequestModelUintMap(input.json_nodes[0], field, values);
}

fn RequestFieldFloatMap(
    input:  ParsedRequestInput&, field: StructField,
    values: dictionary<const u8[:], f64>&,
) -> bool {
    if !input.json_body || !input.json_valid || input.json_nodes.len == 0 { M::Clear(values); return false; }
    return RequestModelFloatMap(input.json_nodes[0], field, values);
}

fn RequestFieldFloat32Map(
    input:  ParsedRequestInput&, field: StructField,
    values: dictionary<const u8[:], f32>&,
) -> bool {
    if !input.json_body || !input.json_valid || input.json_nodes.len == 0 { M::Clear(values); return false; }
    return RequestModelFloat32Map(input.json_nodes[0], field, values);
}

fn RequestFieldBoolMap(
    input:  ParsedRequestInput&, field: StructField,
    values: dictionary<const u8[:], bool>&,
) -> bool {
    if !input.json_body || !input.json_valid || input.json_nodes.len == 0 { M::Clear(values); return false; }
    return RequestModelBoolMap(input.json_nodes[0], field, values);
}

// RequestFieldEachObject visits each object in a top-level JSON array field.
// The visitor may use RequestModel* readers to decode the item's fields.
fn RequestFieldEachObject<F: fn(json::Node)>(input: ParsedRequestInput&, field: StructField) -> bool {
    return request_each_object(RequestFieldJsonNode(input, field)) { item => F(item); };
}

// RequestFieldEachModel visits top-level arrays of known Go model values.
// Null slices are empty and null elements are passed through for zero-value binding.
fn RequestFieldEachModel<F: fn(json::Node)>(input: ParsedRequestInput&, field: StructField) -> bool {
    return request_each_model(RequestFieldJsonNode(input, field)) { item => F(item); };
}

// RequestFieldEachFieldObject visits every repeated nested struct object or
// null value in the request body, in source order. Null values are no-ops.
fn RequestFieldEachFieldObject<F: fn(json::Node)>(input: ParsedRequestInput&, field: StructField) -> bool, bool {
    if !input.json_body { return true, false; }
    if !input.json_valid || input.json_nodes.len == 0 { return false, false; }
    let name, found = field_input_name(field, "json");
    if !found { return true, false; }
    return request_each_object_field(input.json_nodes[0], name) { item => F(item); };
}

fn RequestInputString(req: const http::Request&, body: const u8[:], name: const u8[:]) -> u8[>..] {
    var input = ParsedRequestInput { .. };
    ParseRequestInput(req, body, input);
    return RequestInputString(req, input, name);
}

fn RequestInputStringChecked(req: const http::Request&, body: const u8[:], name: const u8[:]) -> u8[>..], bool {
    var input = ParsedRequestInput { .. };
    if !ParseRequestInput(req, body, input) { return [], false; }
    return RequestInputStringChecked(req, input, name);
}

fn RequestInputInt(req: const http::Request&, body: const u8[:], name: const u8[:]) -> i64, bool {
    var input = ParsedRequestInput { .. };
    ParseRequestInput(req, body, input);
    return RequestInputInt(req, input, name);
}

fn RequestInputUint(req: const http::Request&, body: const u8[:], name: const u8[:]) -> u64, bool {
    var input = ParsedRequestInput { .. };
    ParseRequestInput(req, body, input);
    return RequestInputUint(req, input, name);
}

fn RequestInputFloat(req: const http::Request&, body: const u8[:], name: const u8[:]) -> f64, bool {
    var input = ParsedRequestInput { .. };
    ParseRequestInput(req, body, input);
    return RequestInputFloat(req, input, name);
}

fn RequestInputBool(req: const http::Request&, body: const u8[:], name: const u8[:]) -> bool, bool {
    var input = ParsedRequestInput { .. };
    ParseRequestInput(req, body, input);
    return RequestInputBool(req, input, name);
}

// RequestSessionToken follows Fiber's common input order: query, then body,
// then cookie (which FromFiberCtx applies after webApiParseInput).
fn RequestSessionToken(req: const http::Request&, body: const u8[:], cookie_name: const u8[:]) -> u8[>..] {
    let cookie, has_cookie = RequestCookie(req, cookie_name);
    if has_cookie { return str(cookie); }
    var input = ParsedRequestInput { .. };
    ParseRequestInput(req, body, input);
    return RequestSessionToken(req, input, cookie_name);
}

fn RequestSessionToken(req: const http::Request&, input: ParsedRequestInput&, cookie_name: const u8[:]) -> u8[>..] {
    let cookie, has_cookie = RequestCookie(req, cookie_name);
    if has_cookie { return str(cookie); }
    return RequestInputString(req, input, "sessionToken");
}

fn SessionUserAgentPrefix(user_agent: const u8[:]) -> u8[>..] {
    return str(S::HashPassword(user_agent), "|");
}

// SessionTokenCandidate matches W's user-agent prefix and random suffix.
// The caller must check the candidate against its session store before use.
fn SessionTokenCandidate(user_agent: const u8[:]) -> u8[>..] {
    return str(SessionUserAgentPrefix(user_agent), S::RandomCB63(8));
}

fn SessionTokenMatchesUserAgent(session_token: const u8[:], user_agent: const u8[:]) -> bool {
    return S::StartsWith(session_token, SessionUserAgentPrefix(user_agent));
}

fn RequestOutputFormat(req: const http::Request&, body: const u8[:]) -> u8[>..] {
    var input = ParsedRequestInput { .. };
    ParseRequestInput(req, body, input);
    return RequestOutputFormat(req, input);
}

fn RequestOutputFormat(req: const http::Request&, input: ParsedRequestInput&) -> u8[>..] {
    return RequestInputString(req, input, "outputFormat");
}

fn RequestDebug(req: const http::Request&, body: const u8[:]) -> bool {
    var input = ParsedRequestInput { .. };
    ParseRequestInput(req, body, input);
    return RequestDebug(req, input);
}

fn RequestDebug(req: const http::Request&, input: ParsedRequestInput&) -> bool {
    let debug, found = RequestInputBool(req, input, "debug");
    return found && debug;
}

// RequestRawBody preserves the complete body for a configured required-header
// route, or the first 1024 bytes when debug logging is enabled, matching Fiber.
fn RequestRawBody(body: const u8[:], debug: bool, required_header_route: bool) -> u8[>..] {
    var value: u8[>..] = [];
    if required_header_route { value.append(body); }
    else if debug {
        let length = if body.len > 1024 { 1024 } else { body.len };
        value.append(body[..length]);
    }
    return value;
}

// RequestMultipartFile reads the first file with field_name from a complete
// multipart/form-data body. Non-file fields with the same name are skipped.
// It verifies every part before returning and owns the copied file content.
fn RequestMultipartFile(
    req: const http::Request&, body: const u8[:], field_name: const u8[:], file: UploadedFile&,
) -> bool {
    clear_uploaded_file(file);
    var parts = http::Multipart { .. };
    if !http::start_multipart(req, parts) { return false; }
    var found_file = false;
    var reading_file = false;
    let body_ok = http::each_part(parts, body) { part =>
        match part {
            Head head => {
                reading_file = false;
                let part_name, filename, ok = http::disposition(head.fields);
                if !ok || part_name.len == 0 {
                    http::fail_multipart(parts);
                } else if !found_file && part_name == field_name && filename.len > 0 {
                    found_file = true;
                    reading_file = true;
                    file.FileName.append(filename);
                    let mime, has_mime = http::field_in(head.fields, "content-type");
                    if has_mime { file.Mime.append(mime); }
                }
            },
            Data data => { if reading_file { file.Content.append(data.bytes); } },
            End => { reading_file = false; },
        }
    };
    if !body_ok || !http::multipart_done(parts) || !found_file {
        clear_uploaded_file(file);
        return false;
    }
    file.Size = file.Content.len;
    return true;
}

fn clear_uploaded_file(file: UploadedFile&) {
    file.FileName.clear();
    file.Mime.clear();
    file.Size = 0;
    file.Content.clear();
}

// SaveUploadedFile writes the file content to the caller-selected path. Pick
// the destination independently of the untrusted uploaded filename.
fn SaveUploadedFile(file: const UploadedFile&, path: const u8[:]) -> bool {
    if file.FileName.len == 0 { return false; }
    return L::CreateFile(path, file.Content);
}

// RequestHost matches Fiber's Hostname: the first X-Forwarded-Host value when
// present, otherwise the authority used by goose-http.
fn RequestHost(req: const http::Request&) -> u8[>..] {
    let forwarded_host, has_forwarded_host = RequestHeader(req, "x-forwarded-host");
    if has_forwarded_host && forwarded_host.len > 0 {
        let comma = find(forwarded_host, ",");
        return str(if comma < 0 { forwarded_host } else { forwarded_host[..comma] });
    }
    return str(http::authority(req));
}

// RequestURL returns the request-target exactly as received, retaining its
// query string and percent-encoding for logging.
fn RequestURL(req: const http::Request&) -> u8[>..] {
    return str(req.target);
}

// RequestProto matches Fiber's default proxy-scheme headers. The caller
// supplies transport TLS state because goose-http requests do not retain it.
fn RequestProto(req: const http::Request&, transport_tls: bool) -> u8[>..] {
    if transport_tls { return "https://"; }
    let forwarded_proto, has_forwarded_proto = RequestHeader(req, "x-forwarded-proto");
    if has_forwarded_proto {
        let comma = find(forwarded_proto, ",");
        let scheme = if comma < 0 { forwarded_proto } else { forwarded_proto[..comma] };
        return str(scheme, "://");
    }
    let forwarded_protocol, has_forwarded_protocol = RequestHeader(req, "x-forwarded-protocol");
    if has_forwarded_protocol {
        let comma = find(forwarded_protocol, ",");
        let scheme = if comma < 0 { forwarded_protocol } else { forwarded_protocol[..comma] };
        return str(scheme, "://");
    }
    let forwarded_ssl, has_forwarded_ssl = RequestHeader(req, "x-forwarded-ssl");
    if has_forwarded_ssl && forwarded_ssl == "on" { return "https://"; }
    let url_scheme, has_url_scheme = RequestHeader(req, "x-url-scheme");
    if has_url_scheme { return str(url_scheme, "://"); }
    return "http://";
}

// RequestHostURL combines W.Context.Proto and W.Context.Host semantics.
fn RequestHostURL(req: const http::Request&, transport_tls: bool) -> u8[>..] {
    return str(RequestProto(req, transport_tls), RequestHost(req));
}

// BuildRequestContext collects the request metadata represented by Go's
// RequestCommon. The caller supplies the selected action, transport peer/TLS,
// and app policy; parsed bodies are read once, and uploads/tracing remain
// adapter-owned.
fn build_request_context(
    req:        const http::Request&, body: const u8[:], config: RequestContextConfig,
    request_id: const u8[:], started_at_ns: i64, context: RequestContext&,
) {
    context.StartedAtNs = started_at_ns;
    var input = ParsedRequestInput { .. };
    ParseRequestInput(req, body, input);
    let debug = RequestDebug(req, input) || config.ForceDebug;
    context.RequestId = str(request_id);
    context.SessionToken = RequestSessionToken(req, input, config.CookieName);
    context.UserAgent = RequestUserAgent(req);
    context.IpAddress = RequestClientIP(req, config.RemoteIP, config.TrustForwardedHeaders);
    context.OutputFormat = RequestOutputFormat(req, input);
    context.Action = str(config.Action);
    let latitude, has_latitude = RequestInputFloat(req, input, "lat");
    context.Lat = if has_latitude { latitude } else { 0.0 };
    let longitude, has_longitude = RequestInputFloat(req, input, "long");
    context.Long = if has_longitude { longitude } else { 0.0 };
    context.Now = config.Now;
    if context.Now == 0 { context.Now = time_ns() / 1000000000; }
    context.Debug = debug;
    context.Header = [];
    let header, has_header = RequestHeader(req, config.HeaderName);
    if has_header { context.Header = str(header); }
    context.RawBody = RequestRawBody(body, debug, config.RequiredHeaderRoute);
    context.Host = RequestHostURL(req, config.TransportTLS);
}

// BuildRequestContext collects request metadata using the concurrency-safe
// random request ID fallback.
fn BuildRequestContext(req: const http::Request&, body: const u8[:], config: RequestContextConfig, context: RequestContext&) {
    let started_at_ns = clock_ns();
    let request_id = RequestId(req);
    build_request_context(req, body, config, request_id, started_at_ns, context);
}

// BuildRequestContextWithGenerator opts into lexid-compatible request IDs.
// Serialize calls sharing generator because Goose has no atomic counter here.
fn BuildRequestContextWithGenerator(
    req:     const http::Request&, body: const u8[:], config: RequestContextConfig,
    context: RequestContext&, generator: RequestIdGenerator&,
) {
    let started_at_ns = clock_ns();
    let request_id = RequestIdWithGenerator(req, generator);
    build_request_context(req, body, config, request_id, started_at_ns, context);
}

// RequestLatency reports elapsed request time in seconds, matching
// RequestCommon.Latency. BuildRequestContext initializes the monotonic start.
fn RequestLatency(context: const RequestContext&) -> f64 {
    if context.StartedAtNs <= 0 { return 0.0; }
    let elapsed_ns = clock_ns() - context.StartedAtNs;
    if elapsed_ns <= 0 { return 0.0; }
    return elapsed_ns / 1000000000.0;
}

// RequestIsAjax preserves W.Context.IsAjax: it reports whether the request
// method is POST.
fn RequestIsAjax(req: const http::Request&) -> bool {
    return req.method == "POST";
}

// RequestFirstPath preserves W.Context.FirstPath's URI-suffix behavior. When
// the URI has another slash, it returns the first path segment; otherwise it
// returns everything after the first byte, including any query string.
fn RequestFirstPath(req: const http::Request&) -> u8[>..] {
    let target = req.target;
    if target.len == 0 { return ""; }
    if target.len == 1 { return ""; }
    let next_slash = find(target[1..], "/");
    if next_slash < 0 { return str(target[1..]); }
    return str(target[1..next_slash + 1]);
}

fn HasError(response: const ResponseCommon&) -> bool {
    return response.StatusCode >= 400 || response.Error.len > 0;
}

fn SetError(response: ResponseCommon&, code: i32, message: const u8[:]) {
    response.StatusCode = code;
    response.Error = message;
}

fn AddTrace(response: ResponseCommon&, action: const u8[:]) {
    begin_trace_entry(response);
    json::format_string(response.TraceEntries, action);
}

// AddDbChange records the string-valued form of Go's [field, old, new] trace.
fn AddDbChange(response: ResponseCommon&, field: const u8[:], old_value: const u8[:], new_value: const u8[:]) {
    begin_trace_entry(response);
    response.TraceEntries.push('[');
    json::format_string(response.TraceEntries, field);
    response.TraceEntries.push(',');
    json::format_string(response.TraceEntries, old_value);
    response.TraceEntries.push(',');
    json::format_string(response.TraceEntries, new_value);
    response.TraceEntries.push(']');
}

// AddDbChangeLogs appends a batch of typed string-valued changes in order.
fn AddDbChangeLogs(response: ResponseCommon&, changes: const DbChangeEntry[:]) {
    for change in changes { AddDbChange(response, change.Field, change.Old, change.New); }
}

fn DbTraceStringValue(value: const u8[:]) -> DbTraceValue {
    return DbTraceValue { Kind: DbTraceKindString, Text: value, .. };
}

fn DbTraceIntValue(value: i64) -> DbTraceValue {
    return DbTraceValue { Kind: DbTraceKindInt, Int: value, .. };
}

fn DbTraceUIntValue(value: u64) -> DbTraceValue {
    return DbTraceValue { Kind: DbTraceKindUInt, UInt: value, .. };
}

fn DbTraceFloatValue(value: f64) -> DbTraceValue {
    return DbTraceValue { Kind: DbTraceKindFloat, Number: value, .. };
}

fn DbTraceBoolValue(value: bool) -> DbTraceValue {
    return DbTraceValue { Kind: DbTraceKindBool, Bool: value, .. };
}

fn DbTraceNullValue() -> DbTraceValue {
    return DbTraceValue { Kind: DbTraceKindNull, .. };
}

// DbTraceRawJsonValue embeds a nested JSON object or array after strict
// validation. The bytes are borrowed until the trace append call completes.
fn DbTraceRawJsonValue(value: const u8[:]) -> DbTraceValue {
    return DbTraceValue { Kind: DbTraceKindRawJson, Text: value, .. };
}

fn db_trace_raw_json_valid(value: const u8[:]) -> bool {
    if value.len == 0 { return false; }
    var nodes:   json::Node[>..] = [];
    var decoded: u8[>..]         = [];
    let root, parse_error = json::parse(value, nodes, decoded);
    return root && parse_error.len == 0;
}

// compact_db_trace_json removes JSON whitespace outside strings and applies
// encoding/json's default HTML escaping to raw nested values.
fn compact_db_trace_json(value: const u8[:]) -> u8[>..] {
    var output: u8[>..] = [];
    var in_string = false;
    var escaped = false;
    var index = 0;
    while index < value.len {
        let byte = value[index];
        if in_string {
            if escaped {
                output.push(byte);
                escaped = false;
            } else if byte == '\\' {
                output.push(byte);
                escaped = true;
            } else if byte == '"' {
                output.push(byte);
                in_string = false;
            } else if byte == '<' {
                output.append("\\u003c");
            } else if byte == '>' {
                output.append("\\u003e");
            } else if byte == '&' {
                output.append("\\u0026");
            } else if byte == 0xe2 && index + 2 < value.len && value[index + 1] == 0x80 && value[index + 2] == 0xa8 {
                output.append("\\u2028");
                index += 3;
                continue;
            } else if byte == 0xe2 && index + 2 < value.len && value[index + 1] == 0x80 && value[index + 2] == 0xa9 {
                output.append("\\u2029");
                index += 3;
                continue;
            } else {
                output.push(byte);
            }
        } else if byte == '"' {
            output.push(byte);
            in_string = true;
        } else if byte != ' ' && byte != '\t' && byte != '\r' && byte != '\n' {
            output.push(byte);
        }
        index += 1;
    }
    return output;
}

// SetDebugJson stores a caller-serialized JSON value for Fiber's ResponseCommon.Debug.
// The value is validated, compacted, copied, and HTML-escaped like encoding/json.
fn SetDebugJson(response: ResponseCommon&, value: const u8[:]) -> bool {
    if !db_trace_raw_json_valid(value) { return false; }
    let compact = compact_db_trace_json(value);
    response.DebugJson.clear();
    response.DebugJson.append(compact);
    response.HasDebugJson = true;
    return true;
}

fn db_trace_value_valid(value: DbTraceValue) -> bool {
    if value.Kind == DbTraceKindRawJson { return db_trace_raw_json_valid(value.Text); }
    if value.Kind == DbTraceKindString || value.Kind == DbTraceKindInt || value.Kind == DbTraceKindUInt || value.Kind == DbTraceKindBool || value.Kind == DbTraceKindNull { return true; }
    if value.Kind == DbTraceKindFloat {
        if value.Number != value.Number { return false; }
        return value.Number == 0.0 || value.Number / 2.0 != value.Number;
    }
    return false;
}

fn append_db_trace_value(output: u8[>..]&, value: DbTraceValue) -> bool {
    if value.Kind == DbTraceKindString { json::format_string(output, value.Text); }
    else if value.Kind == DbTraceKindInt { json::format_int(output, value.Int); }
    else if value.Kind == DbTraceKindUInt { format_uint(output, value.UInt); }
    else if value.Kind == DbTraceKindFloat { json::format_number(output, value.Number); }
    else if value.Kind == DbTraceKindBool { json::format_bool(output, value.Bool); }
    else if value.Kind == DbTraceKindNull { output.append("null"); }
    else if value.Kind == DbTraceKindRawJson { output.append(compact_db_trace_json(value.Text)); }
    else { return false; }
    return true;
}

fn append_db_change_values(response: ResponseCommon&, field: const u8[:], old_value: DbTraceValue, new_value: DbTraceValue) {
    var entry: u8[>..] = [];
    entry.push('[');
    json::format_string(entry, field);
    entry.push(',');
    assert(append_db_trace_value(entry, old_value));
    entry.push(',');
    assert(append_db_trace_value(entry, new_value));
    entry.push(']');
    begin_trace_entry(response);
    response.TraceEntries.append(entry);
}

// AddDbChangeValues preserves JSON scalar and raw nested JSON values for
// [field, old, new]. Invalid values leave the trace unchanged.
fn AddDbChangeValues(response: ResponseCommon&, field: const u8[:], old_value: DbTraceValue, new_value: DbTraceValue) -> bool {
    if !db_trace_value_valid(old_value) || !db_trace_value_valid(new_value) { return false; }
    append_db_change_values(response, field, old_value, new_value);
    return true;
}

// AddDbChangeValueLogs validates the full batch before appending any entries.
fn AddDbChangeValueLogs(response: ResponseCommon&, changes: const DbChangeValueEntry[:]) -> bool {
    for change in changes {
        if !db_trace_value_valid(change.Old) || !db_trace_value_valid(change.New) { return false; }
    }
    for change in changes {
        append_db_change_values(response, change.Field, change.Old, change.New);
    }
    return true;
}

// Traces returns JSON for the string trace subset; an empty trace list is "".
fn Traces(response: const ResponseCommon&) -> u8[>..] {
    if response.TraceCount == 0 { return []; }
    var result: u8[>..] = [];
    result.push('[');
    result.append(response.TraceEntries);
    result.push(']');
    return result;
}

fn begin_trace_entry(response: ResponseCommon&) {
    if response.TraceCount > 0 { response.TraceEntries.push(','); }
    response.TraceCount += 1;
}

fn SetRedirect(response: ResponseCommon&, target: const u8[:], status: i32 = 302) {
    response.StatusCode = status;
    response.Redirect = target;
}

fn SetRequestId(response: ResponseCommon&, request_id: const u8[:]) {
    response.RequestId = str(request_id);
}

// SetSessionMaxAge applies an application-derived remaining session lifetime
// to the cookie written by BeginResponse. Zero expires it immediately.
fn SetSessionMaxAge(response: ResponseCommon&, seconds: i64) {
    response.SessionMaxAgeSeconds = seconds;
    response.HasSessionMaxAge = true;
}

// ResponseJsonWithDebug adds the caller-serialized debug value to a JSON object
// body. The body must not already contain a top-level "debug" field.
fn ResponseJsonWithDebug(response: const ResponseCommon&, body: const u8[:]) -> u8[>..], bool {
    if !response.HasDebugJson { return str(body), true; }

    var tree = S::JsonTree { .. };
    if !S::JsonParseTree(tree, body) { return [], false; }
    let root = S::JsonTreeRoot(tree);
    if S::JsonTreeKind(root) != S::JSON_KIND_OBJECT { return [], false; }
    if S::JsonTreeKind(S::JsonTreeMember(root, "debug")) != S::JSON_KIND_MISSING { return [], false; }

    var close = body.len - 1;
    while close >= 0 && (body[close] == ' ' || body[close] == '\t' || body[close] == '\r' || body[close] == '\n') {
        close -= 1;
    }
    if close < 0 || body[close] != '}' { return [], false; }

    var result: u8[>..] = [];
    result.append(body[..close]);
    if S::JsonTreeCount(root) > 0 { result.push(','); }
    json::format_string(result, "debug");
    result.push(':');
    result.append(response.DebugJson);
    result.append(body[close..]);
    return result, true;
}

// BeginResponse applies status, redirect, and session-cookie semantics. The
// caller then writes its JSON or text body and ends it with http::finish.
fn BeginResponse(out: http::Reply, response: const ResponseCommon&, cookie: CookieConfig) -> i32 {
    let status = if response.Redirect.len > 0 && response.StatusCode > 0 { response.StatusCode }
        else if response.Redirect.len > 0 { 302 }
        else if response.StatusCode > 0 { response.StatusCode }
        else { 200 };
    http::start(out, status);
    if response.SessionToken.len > 0 {
        let clear_cookie = response.SessionToken == cookie.Logout;
        let max_age = if clear_cookie { 0 }
            else if response.HasSessionMaxAge { response.SessionMaxAgeSeconds }
            else if cookie.Days > 0 { cookie.Days * 86400 }
            else { -1 };
        let value = if clear_cookie { "" } else { response.SessionToken };
        http::set_cookie(out, http::Cookie {
            name:      cookie.Name,
            value:     value,
            max_age:   max_age,
            path:      cookie.Path,
            secure:    cookie.Secure,
            http_only: cookie.HttpOnly,
            same_site: cookie.SameSite,
        });
    }
    if response.Redirect.len > 0 { http::field(out, "Location", response.Redirect); }
    if response.RequestId.len > 0 { http::field(out, "X-Request-ID", response.RequestId); }
    return status;
}

fn FindModel(models: const ModelSpec[:], name: const u8[:]) -> i64 {
    for index in models.len {
        if models[index].Name == name { return index; }
    }
    return -1;
}

fn FieldDefault(field: StructField) -> u8[:], bool {
    if field.IsArray { return "[]", true; }
    if field.IsMap { return "{key: 'value'}", true; }
    if field.Type == "string" || find(field.Tags, ",string") >= 0 { return "''", true; }
    if field.Type == "bool" { return "false", true; }
    if field.Type == "float32" || field.Type == "float64" { return "0.0", true; }
    return "0", true;
}

fn append_js_string(output: u8[>..]&, value: u8[:]) {
    output.push('"');
    for byte in value {
        if byte == '"' || byte == '\\' { output.push('\\'); output.push(byte); }
        else if byte == '\n' { output.append("\\n"); }
        else if byte == '\r' { output.append("\\r"); }
        else if byte == '\t' { output.append("\\t"); }
        else { output.push(byte); }
    }
    output.push('"');
}

fn append_indent(output: u8[>..]&, depth: i64) {
    for _ in (depth * 2) { output.push(' '); }
}

fn append_field_value(output: u8[>..]&, field: StructField, models: const ModelSpec[:], depth: i64) {
    let model_index = FindModel(models, field.Type);
    if model_index < 0 {
        let value, _ = FieldDefault(field);
        output.append(value);
        return;
    }

    if field.IsArray { output.append("[{\n"); }
    else { output.append("{\n"); }
    let fields = models[model_index].Fields;
    for index in fields.len {
        if fields[index].Name == "Adapter" { continue; }
        append_indent(output, depth + 1);
        output.append(LowerFirstLetter(fields[index].Name));
        output.append(": ");
        let nested, _ = FieldDefault(fields[index]);
        output.append(nested);
        output.push(',');
        let comment = ApiComment(fields[index]);
        if comment.len > 0 { output.append(" "); output.append(comment); }
        output.push('\n');
    }
    append_indent(output, depth);
    if field.IsArray { output.append("}]"); }
    else { output.push('}'); }
}

fn append_fields(output: u8[>..]&, fields: const StructField[:], models: const ModelSpec[:], depth: i64) {
    for index in fields.len {
        append_indent(output, depth);
        output.append(LowerFirstLetter(fields[index].Name));
        output.append(": ");
        append_field_value(output, fields[index], models, depth);
        output.push(',');
        let comment = ApiComment(fields[index]);
        if comment.len > 0 { output.append(" "); output.append(comment); }
        output.push('\n');
    }
}

fn append_string_list(output: u8[>..]&, values: const u8[:][:], depth: i64) {
    for index in values.len {
        append_indent(output, depth);
        append_js_string(output, values[index]);
        output.append(",\n");
    }
}

fn output_field_seen(fields: const StructField[:], index: i64) -> bool {
    for previous in index {
        if fields[previous].Name == fields[index].Name { return true; }
    }
    return false;
}

fn BuildApiDocs(config: GeneratorConfig) -> u8[>..] {
    var output: u8[>..] = [];
    output.append("// Generated from the typed Goose route descriptors for ");
    format(output, config.ProjectName);
    output.append(".\nexport const LastUpdatedAt = ");
    format(output, config.UpdatedAt);
    output.append("\nexport const APIs = {\n");
    for route_index in config.Routes.len {
        let route = config.Routes[route_index];
        if route.Name == "XXX" { continue; }
        output.append("  ");
        format(output, route.Name);
        output.append(": {\n    in: {\n");
        append_fields(output, route.InputFields, config.Models, 3);
        output.append("    },\n    out: {\n");
        for field_index in route.OutputFields.len {
            if !output_field_seen(route.OutputFields, field_index) {
                append_fields(output, route.OutputFields[field_index..field_index + 1], config.Models, 3);
            }
        }
        output.append("    },\n    read: [\n");
        append_string_list(output, route.Reads, 3);
        output.append("    ],\n    write: [\n");
        append_string_list(output, route.Writes, 3);
        output.append("    ],\n    stat: [\n");
        append_string_list(output, route.Statistics, 3);
        output.append("    ],\n    deps: [\n");
        append_string_list(output, route.Dependencies, 3);
        output.append("    ],\n    err: [\n");
        for error_index in route.Errors.len {
            append_indent(output, 3);
            output.push('[');
            format(output, route.Errors[error_index].Code);
            output.append(", ");
            append_js_string(output, route.Errors[error_index].Message);
            output.append("],\n");
        }
        output.append("    ],\n  },\n");
    }
    output.append("}\n");
    return output;
}

fn append_web_router_matcher(output: u8[>..]&) {
    output.append("fn w2_route_path(path: const u8[:]) -> u8[>..] {\n");
    output.append("    var end = path.len;\n");
    output.append("    while end > 1 && path[end - 1] == '/' { end--; }\n");
    output.append("    var folded: u8[>..] = [];\n");
    output.append("    for index in end {\n        let byte = path[index];\n        folded.push(if byte >= 'A' && byte <= 'Z' { byte + 32 } else { byte });\n    }\n");
    output.append("    return folded;\n}\n\n");
    output.append("fn w2_route_param_name(segment: const u8[:]) -> const u8[:] {\n");
    output.append("    if segment.len < 2 || segment[0] != ':' { return \"\"; }\n    var name_end = segment.len;\n");
    output.append("    let constraint_start = find(segment, \"<\");\n    if constraint_start >= 0 { name_end = constraint_start; }\n");
    output.append("    if name_end > 1 && segment[name_end - 1] == '?' { name_end--; }\n    return segment[1..name_end];\n}\n\n");
    output.append("fn w2_route_segment_constraint(segment: const u8[:]) -> const u8[:] {\n");
    output.append("    let constraint_start = find(segment, \"<\");\n    if constraint_start < 0 { return \"\"; }\n");
    output.append("    let after_start = constraint_start + 1;\n    let constraint_length = find(segment[after_start..], \">\");\n");
    output.append("    if constraint_length < 0 { return \"\"; }\n    return segment[after_start..after_start + constraint_length];\n}\n\n");
    output.append("fn w2_route_segment_without_constraint(segment: const u8[:]) -> u8[>..] {\n");
    output.append("    if segment.len == 0 || segment[0] != ':' { return str(segment); }\n");
    output.append("    let constraint_start = find(segment, \"<\");\n    if constraint_start < 0 { return str(segment); }\n");
    output.append("    var output: u8[>..] = [];\n    output.append(segment[..constraint_start]);\n");
    output.append("    if segment[segment.len - 1] == '?' { output.push('?'); }\n    return output;\n}\n\n");
    output.append("fn w2_float32_significant_compare(value: const u8[:], threshold: const u8[:]) -> i64 {\n    var index = 0;\n    if index < value.len && (value[index] == '+' || value[index] == '-') { index++; }\n    var digits: u8[>..] = [];\n    while index < value.len && value[index] != 'e' && value[index] != 'E' {\n        if value[index] >= '0' && value[index] <= '9' { digits.push(value[index]); }\n        index++;\n    }\n    var first_nonzero = 0;\n    while first_nonzero < digits.len && digits[first_nonzero] == '0' { first_nonzero++; }\n    if first_nonzero == digits.len { return -1; }\n    for offset in threshold.len {\n        let digit = if first_nonzero + offset < digits.len { digits[first_nonzero + offset] } else { '0' };\n        if digit < threshold[offset] { return -1; }\n        if digit > threshold[offset] { return 1; }\n    }\n    for offset in first_nonzero + threshold.len..digits.len { if digits[offset] != '0' { return 1; } }\n    return 0;\n}\n\n");
    output.append("fn w2_float32_valid(value: const u8[:]) -> bool {\n    if value == \"NaN\" || value == \"+Inf\" || value == \"-Inf\" { return true; }\n    if value.len == 0 { return false; }\n    var index = 0;\n    if value[index] == '+' || value[index] == '-' { index++; }\n    var digits_before_decimal = 0;\n    var digit_count = 0;\n    var decimal_seen = false;\n    while index < value.len && value[index] != 'e' && value[index] != 'E' {\n        let byte = value[index];\n        if byte == '.' {\n            if decimal_seen { return false; }\n            decimal_seen = true;\n        } else if byte >= '0' && byte <= '9' {\n            digit_count++;\n            if !decimal_seen { digits_before_decimal++; }\n        } else { return false; }\n        index++;\n    }\n    if digit_count == 0 { return false; }\n    var explicit_exponent: i64 = 0;\n    if index < value.len {\n        index++;\n        var negative_exponent = false;\n        if index < value.len && (value[index] == '+' || value[index] == '-') { negative_exponent = value[index] == '-'; index++; }\n        if index == value.len { return false; }\n        let parsed_exponent, exponent_ok = parse_int(value[index..]);\n        if !exponent_ok { return false; }\n        explicit_exponent = if negative_exponent { -parsed_exponent } else { parsed_exponent };\n        index = value.len;\n    }\n    if index != value.len { return false; }\n    var digits: u8[>..] = [];\n    var digit_at = 0;\n    if value[0] == '+' || value[0] == '-' { digit_at++; }\n    while digit_at < value.len && value[digit_at] != 'e' && value[digit_at] != 'E' {\n        if value[digit_at] != '.' { digits.push(value[digit_at]); }\n        digit_at++;\n    }\n    var first_nonzero = 0;\n    while first_nonzero < digits.len && digits[first_nonzero] == '0' { first_nonzero++; }\n    if first_nonzero == digits.len { return true; }\n    let decimal_exponent = explicit_exponent + digits_before_decimal - first_nonzero - 1;\n    if decimal_exponent > 38 || decimal_exponent < -46 { return false; }\n    if decimal_exponent == 38 { return w2_float32_significant_compare(value, \"340282356779733661637539395458142568448\") <= 0; }\n    if decimal_exponent == -46 { return w2_float32_significant_compare(value, \"700649232162408535461864791644958065640130970938258\") >= 0; }\n    return true;\n}\n\n");
    output.append("fn w2_constraint_piece_matches(value: const u8[:], piece: const u8[:]) -> bool {\n");
    output.append("    let data_start = find(piece, \"(\");\n    var name = piece;\n    var data: const u8[:] = \"\";\n");
    output.append("    if data_start >= 0 {\n        if piece.len == 0 || piece[piece.len - 1] != ')' { return false; }\n        name = piece[..data_start];\n        data = piece[data_start + 1..piece.len - 1];\n    }\n");
    output.append("    if name == \"int\" { let _, valid = parse_int(value); return valid; }\n");
    output.append("    if name == \"bool\" {\n        return value == \"1\" || value == \"t\" || value == \"T\" || value == \"true\" || value == \"TRUE\" || value == \"True\" || value == \"0\" || value == \"f\" || value == \"F\" || value == \"false\" || value == \"FALSE\" || value == \"False\";\n    }\n");
    output.append("    if name == \"guid\" { return w2_guid_compatible(value); }\n");
    output.append("    if name == \"float\" { return w2_float32_valid(value) || w2_float_special(value); }\n");
    output.append("    if name == \"minLen\" || name == \"minlen\" || name == \"maxLen\" || name == \"maxlen\" || name == \"len\" {\n        let bound, bound_ok = parse_int(data);\n        if !bound_ok { return false; }\n        if name == \"minLen\" || name == \"minlen\" { return value.len >= bound; }\n        if name == \"maxLen\" || name == \"maxlen\" { return value.len <= bound; }\n        return value.len == bound;\n    }\n");
    output.append("    if name == \"betweenLen\" || name == \"betweenlen\" || name == \"range\" {\n        let separator = find(data, \",\");\n        if separator < 0 { return false; }\n        let lower, lower_ok = parse_int(data[..separator]);\n        let upper, upper_ok = parse_int(trim(data[separator + 1..]));\n        if !lower_ok || !upper_ok { return false; }\n        if name == \"betweenLen\" || name == \"betweenlen\" { return value.len >= lower && value.len <= upper; }\n        let numeric, numeric_ok = parse_int(value);\n        return numeric_ok && numeric >= lower && numeric <= upper;\n    }\n");
    output.append("    if name == \"min\" || name == \"max\" {\n        let bound, bound_ok = parse_int(data);\n        let numeric, numeric_ok = parse_int(value);\n        if !bound_ok || !numeric_ok { return false; }\n        return if name == \"min\" { numeric >= bound } else { numeric <= bound };\n    }\n");
    output.append("    if name == \"alpha\" || name == \"datetime\" || name == \"regex\" { return false; }\n");
    output.append("    return true;\n}\n\n");
    output.append("fn w2_constraints_match(value: const u8[:], constraints: const u8[:]) -> bool {\n    var start = 0;\n    while start <= constraints.len {\n");
    output.append("        let separator = find(constraints[start..], \";\");\n        let end = if separator < 0 { constraints.len } else { start + separator };\n        if !w2_constraint_piece_matches(value, trim(constraints[start..end])) { return false; }\n        if separator < 0 { break; }\n        start = end + 1;\n    }\n    return true;\n}\n\n");
    output.append("fn w2_route_params_match_constraints(pattern: const u8[:], params: const http::Param[:]) -> bool {\n    var start = 0;\n    while start < pattern.len {\n        if pattern[start] != '/' { start++; continue; }\n        start++;\n        var end = start;\n        while end < pattern.len && pattern[end] != '/' { end++; }\n");
    output.append("        let segment = pattern[start..end];\n        let constraints = w2_route_segment_constraint(segment);\n        if segment.len > 0 && segment[0] == ':' && constraints.len > 0 {\n            let name = w2_route_param_name(segment);\n            var found = false;\n            for param in params {\n                if param.name == name { found = true; if !w2_constraints_match(param.value, constraints) { return false; } break; }\n            }\n            if !found && segment[segment.len - 1] != '?' { return false; }\n        }\n        start = end;\n    }\n    return true;\n}\n\n");
    output.append("fn w2_http_route_pattern(pattern: const u8[:]) -> u8[>..] {\n");
    output.append("    var output: u8[>..] = [];\n    var start = 0;\n    while start < pattern.len {\n");
    output.append("        if pattern[start] != '/' { start++; continue; }\n        start++;\n        var end = start;\n        while end < pattern.len && pattern[end] != '/' { end++; }\n");
    output.append("        let segment = pattern[start..end];\n        output.push('/');\n");
    output.append("        if segment == \"+\" { output.push('*'); } else { output.append(w2_route_segment_without_constraint(segment)); }\n        start = end;\n    }\n");
    output.append("    if output.len == 0 { output.push('/'); }\n    return output;\n}\n\n");
    output.append("fn w2_optional_count(pattern: const u8[:]) -> i64 {\n");
    output.append("    var count = 0;\n    var start = 0;\n    while start < pattern.len {\n");
    output.append("        if pattern[start] != '/' { start++; continue; }\n        start++;\n        var end = start;\n");
    output.append("        while end < pattern.len && pattern[end] != '/' { end++; }\n");
    output.append("        if end > start + 2 && pattern[start] == ':' && pattern[end - 1] == '?' { count++; }\n        start = end;\n    }\n");
    output.append("    return count;\n}\n\n");
    output.append("fn w2_trailing_optional_count(pattern: const u8[:]) -> i64 {\n");
    output.append("    var count = 0;\n    var start = 0;\n    while start < pattern.len {\n        if pattern[start] != '/' { start++; continue; }\n        start++;\n        var end = start;\n        while end < pattern.len && pattern[end] != '/' { end++; }\n");
    output.append("        let optional = end > start + 2 && pattern[start] == ':' && pattern[end - 1] == '?';\n        if optional { count++; } else { count = 0; }\n        start = end;\n    }\n    return count;\n}\n\n");
    output.append("fn w2_pattern_variant(pattern: const u8[:], optional_count: i64, omitted_suffix: i64) -> u8[>..] {\n");
    output.append("    var output: u8[>..] = [];\n    var start = 0;\n    var optional_index = 0;\n    while start < pattern.len {\n");
    output.append("        if pattern[start] != '/' { start++; continue; }\n        start++;\n        var end = start;\n");
    output.append("        while end < pattern.len && pattern[end] != '/' { end++; }\n        let segment = pattern[start..end];\n");
    output.append("        if segment.len > 2 && segment[0] == ':' && segment[segment.len - 1] == '?' {\n");
    output.append("            if optional_index < optional_count - omitted_suffix { output.push('/'); output.append(segment[0..segment.len - 1]); }\n");
    output.append("            optional_index++;\n        } else { output.push('/'); output.append(segment); }\n        start = end;\n    }\n");
    output.append("    if output.len == 0 { output.push('/'); }\n    return output;\n}\n\n");
    output.append("fn w2_optional_path(path: const u8[:], pattern: const u8[:], optional_count: i64, omitted_suffix: i64) -> u8[>..] {\n");
    output.append("    var path_end = path.len;\n    while path_end > 1 && path[path_end - 1] == '/' { path_end--; }\n    var output: u8[>..] = [];\n");
    output.append("    var path_at = 0;\n    var pattern_at = 0;\n    var optional_index = 0;\n    while path_at < path_end {\n");
    output.append("        var pattern_end = pattern_at;\n        var has_pattern_segment = false;\n        var optional_segment = false;\n        while pattern_at < pattern.len {\n");
    output.append("            if pattern[pattern_at] == '/' { pattern_at++; }\n            if pattern_at >= pattern.len { break; }\n            pattern_end = pattern_at;\n");
    output.append("            while pattern_end < pattern.len && pattern[pattern_end] != '/' { pattern_end++; }\n            let segment = pattern[pattern_at..pattern_end];\n");
    output.append("            optional_segment = segment.len > 2 && segment[0] == ':' && segment[segment.len - 1] == '?';\n");
    output.append("            let skip_optional = optional_segment && optional_index >= optional_count - omitted_suffix;\n            if optional_segment { optional_index++; }\n");
    output.append("            if skip_optional { pattern_at = pattern_end; continue; }\n            has_pattern_segment = true;\n            break;\n        }\n");
    output.append("        if path[path_at] == '/' { path_at++; }\n        var current_path_end = path_at;\n        while current_path_end < path_end && path[current_path_end] != '/' { current_path_end++; }\n");
    output.append("        output.push('/');\n        if has_pattern_segment && optional_segment && current_path_end == path_at { output.append(\"__gotro_optional_empty_segment__\"); }\n");
    output.append("        else { for index in path_at..current_path_end { let byte = path[index]; output.push(if byte >= 'A' && byte <= 'Z' { byte + 32 } else { byte }); } }\n");
    output.append("        path_at = current_path_end;\n        if has_pattern_segment { pattern_at = pattern_end; }\n    }\n");
    output.append("    if output.len == 0 { output.push('/'); }\n    return output;\n}\n\n");
    output.append("fn w2_restore_params(router: http::Router&, original_path: const u8[:], pattern: const u8[:], optional_count: i64, omitted_suffix: i64, param_count: i64) {\n");
    output.append("    router.params.clear();\n    var pattern_at = 0;\n    var path_at = 0;\n    var param_at = 0;\n    var optional_index = 0;\n");
    output.append("    while pattern_at < pattern.len {\n        if pattern[pattern_at] == '/' { pattern_at++; }\n");
    output.append("        var pattern_end = pattern_at;\n        while pattern_end < pattern.len && pattern[pattern_end] != '/' { pattern_end++; }\n");
    output.append("        let segment = pattern[pattern_at..pattern_end];\n        let optional = segment.len > 2 && segment[0] == ':' && segment[segment.len - 1] == '?';\n");
    output.append("        let skip_optional = optional && optional_index >= optional_count - omitted_suffix;\n        if optional { optional_index++; }\n");
    output.append("        if skip_optional { pattern_at = pattern_end; continue; }\n        if path_at < original_path.len && original_path[path_at] == '/' { path_at++; }\n");
    output.append("        var path_end = path_at;\n        while path_end < original_path.len && original_path[path_end] != '/' { path_end++; }\n");
    output.append("        if segment.len > 0 && (segment[0] == '*' || segment[0] == '+') {\n");
    output.append("            if param_at < param_count { let wildcard_name = if segment.len == 1 { segment[0..1] } else { segment[1..] }; router.params.push(http::Param { name: wildcard_name, value: original_path[path_at..] }); }\n            return;\n        }\n");
    output.append("        if segment.len > 0 && segment[0] == ':' && param_at < param_count {\n");
    output.append("            router.params.push(http::Param { name: w2_route_param_name(segment), value: original_path[path_at..path_end] });\n            param_at++;\n        }\n");
    output.append("        pattern_at = pattern_end;\n        path_at = path_end;\n    }\n}\n\n");
    output.append("fn w2_try_route(router: http::Router&, original_path: const u8[:], normalized_path: const u8[:], pattern: const u8[:], method: const u8[:], candidate: const u8[:], optional_count: i64, omitted_suffix: i64) -> bool {\n");
    output.append("    var route_check = http::Router { method: router.method, path: normalized_path, params: [], allow: router.allow, bad: router.bad };\n");
    output.append("    if http::on(route_check, method, candidate) {\n        router.allow = route_check.allow;\n");
    output.append("        w2_restore_params(router, original_path, pattern, optional_count, omitted_suffix, route_check.params.len);\n");
    output.append("        var empty_required_wildcard = false;\n        for param in router.params { if param.name == \"+\" && param.value.len == 0 { empty_required_wildcard = true; } }\n");
    output.append("        if empty_required_wildcard { router.params.clear(); return false; }\n        if !w2_route_params_match_constraints(pattern, router.params) { router.params.clear(); return false; }\n        return true;\n    }\n");
    output.append("    router.allow = route_check.allow;\n    return false;\n}\n\n");
    output.append("fn w2_route_on(router: http::Router&, method: const u8[:], pattern: const u8[:]) -> bool {\n");
    output.append("    let actual_method = if method == \"*\" { router.method } else { method };\n");
    output.append("    let original_path = router.path;\n    let normalized_pattern = w2_route_path(pattern);\n");
    output.append("    let http_pattern = w2_http_route_pattern(normalized_pattern);\n");
    output.append("    let optional_count = w2_optional_count(normalized_pattern);\n    if optional_count > 8 { router.params.clear(); return false; }\n");
    output.append("    if optional_count == 0 {\n        let normalized_path = w2_route_path(original_path);\n        let matched = w2_try_route(router, original_path, normalized_path, pattern, actual_method, http_pattern, 0, 0);\n        if !matched { router.params.clear(); }\n        return matched;\n    }\n");
    output.append("    let trailing_optional_count = w2_trailing_optional_count(normalized_pattern);\n    for omitted_suffix in trailing_optional_count + 1 {\n");
    output.append("        let candidate = w2_pattern_variant(http_pattern, optional_count, omitted_suffix);\n");
    output.append("        let normalized_path = w2_optional_path(original_path, normalized_pattern, optional_count, omitted_suffix);\n");
    output.append("        if w2_try_route(router, original_path, normalized_path, pattern, actual_method, candidate, optional_count, omitted_suffix) { return true; }\n");
    output.append("    }\n    router.params.clear();\n    return false;\n}\n\n");
}

fn BuildWebRoutes(config: GeneratorConfig) -> u8[>..] {
    var output: u8[>..] = [];
    output.append("import http from \"github.com/kaitk/goose-http@v0.5.10\";\n\n");
    output.append("fn w2_ascii_case_equal(left: const u8[:], right: const u8[:]) -> bool {\n    if left.len != right.len { return false; }\n    for index in left.len {\n        let byte = left[index];\n        let lower = if byte >= 'A' && byte <= 'Z' { byte + 32 } else { byte };\n        if lower != right[index] { return false; }\n    }\n    return true;\n}\n\n");
    output.append("fn w2_float_special(value: const u8[:]) -> bool {\n    var unsigned_value = value;\n    var has_sign = false;\n    if value.len > 0 && (value[0] == '+' || value[0] == '-') { unsigned_value = value[1..]; has_sign = true; }\n    if w2_ascii_case_equal(unsigned_value, \"nan\") { return !has_sign; }\n    return w2_ascii_case_equal(unsigned_value, \"inf\") || w2_ascii_case_equal(unsigned_value, \"infinity\");\n}\n\n");
    output.append("fn w2_guid_hex_byte(value: u8) -> bool {\n    return (value >= '0' && value <= '9') || (value >= 'a' && value <= 'f') || (value >= 'A' && value <= 'F');\n}\n\n");
    output.append("fn w2_guid_valid(input: const u8[:]) -> bool {\n    var value = input;\n    if value.len == 45 { if !w2_ascii_case_equal(value[..9], \"urn:uuid:\") { return false; } value = value[9..]; }\n    if value.len == 38 { if value[0] != '{' || value[value.len - 1] != '}' { return false; } value = value[1..value.len - 1]; }\n    if value.len == 32 { for byte in value { if !w2_guid_hex_byte(byte) { return false; } } return true; }\n    if value.len != 36 { return false; }\n    for index in value.len {\n        let byte = value[index];\n        if index == 8 || index == 13 || index == 18 || index == 23 { if byte != '-' { return false; } }\n        else if !w2_guid_hex_byte(byte) { return false; }\n    }\n    return true;\n}\n\n");
    output.append("fn w2_guid_compatible(input: const u8[:]) -> bool {\n    if input.len == 38 { return w2_guid_valid(input[1..input.len - 1]); }\n    return w2_guid_valid(input);\n}\n\n");
    append_web_router_matcher(output);
    output.append("inline fn w2_route(req: const http::Request&, body: const u8[:], out: http::Reply) {\n");
    output.append("    var r = http::router(req);\n");
    if config.Routes.len == 0 {
        output.append("    http::otherwise(r, out);\n");
    } else {
        for route_index in config.Routes.len {
            let route = config.Routes[route_index];
            let full_path = str(config.ApiPrefix, route.Path);
            output.append(if route_index == 0 { "    if " } else { "    else if " });
            if route.Method == "*" {
                output.append("w2_route_on(r, req.method, ");
                append_js_string(output, full_path);
                output.append(") {\n");
            } else {
                output.append("w2_route_on(r, ");
                append_js_string(output, route.Method);
                output.append(", ");
                append_js_string(output, full_path);
                output.append(") {\n");
            }
            output.append("        ");
            output.append(route.Handler);
            output.append("(req, body, out, r);\n    }\n");
        }
        output.append("    else { http::otherwise(r, out); }\n");
    }
    output.append("}\n\n");
    output.append("thread_fn worker(cfg: http::Config) {\n");
    output.append("    let err = http::serve(cfg, w2_route);\n");
    output.append("    http::report(err);\n}\n\n");
    output.append("fn main() {\n    http::exit_on_error(http::stop_on_signals());\n");
    output.append("    http::run(http::Config { port: ");
    format(output, config.Port);
    output.append(", .. }, worker);\n}\n");
    return output;
}

fn BuildCliArgs(config: GeneratorConfig) -> u8[>..] {
    var output: u8[>..] = [];
    output.append("import std;\n\nfn cliArgsRunner(args: const u8[:][:]) {\n");
    output.append("    if args.len == 0 { return; }\n");
    for route_index in config.Routes.len {
        let route = config.Routes[route_index];
        output.append(if route_index == 0 { "    if " } else { "    else if " });
        output.append("args[0] == ");
        append_js_string(output, route.Name);
        output.append(" {\n        ");
        output.append(route.Handler);
        output.append("Cli(args[1..]);\n    }\n");
    }
    output.append("}\n");
    return output;
}

fn GraphqlModelName(name: const u8[:]) -> u8[>..] {
    var output: u8[>..] = [];
    if name.len > 0 && name[0] >= '0' && name[0] <= '9' { output.push('_'); }
    for index in name.len {
        let byte = name[index];
        if (byte >= 'a' && byte <= 'z') || (byte >= 'A' && byte <= 'Z') ||
            (byte >= '0' && byte <= '9') || byte == '_' { output.push(byte); }
        else { output.push('_'); }
    }
    return output;
}

fn graphql_type(field: StructField, models: const ModelSpec[:]) -> u8[>..] {
    var output: u8[>..] = [];
    let model_index = FindModel(models, field.Type);
    if field.IsMap { output.append("String"); }
    else if model_index >= 0 { output.append(GraphqlModelName(models[model_index].Name)); }
    else if field.Type == "string" { output.append("String"); }
    else if field.Type == "bool" { output.append("Boolean"); }
    else if field.Type == "float32" || field.Type == "float64" { output.append("Float"); }
    else if (field.Type == "int" || field.Type == "int32" || field.Type == "int64" ||
        field.Type == "uint" || field.Type == "uint32" || field.Type == "uint64") &&
        (ends_with(field.Name, "Id") || ends_with(field.Name, "By")) { output.append("ID"); }
    else if field.Type == "int" || field.Type == "int32" || field.Type == "int64" ||
        field.Type == "uint" || field.Type == "uint32" || field.Type == "uint64" { output.append("Int"); }
    else { output.append("String"); }
    if field.IsArray {
        var wrapped: u8[>..] = [];
        wrapped.push('[');
        wrapped.append(output);
        wrapped.push(']');
        return wrapped;
    }
    if field.IsMap { return "String"; }
    return output;
}

fn BuildGraphqlSDL(config: GeneratorConfig) -> u8[>..] {
    var output: u8[>..] = [];
    output.append("# Goose W2 emits GraphQL SDL; resolver/runtime wiring remains application-owned.\n");
    var query_count = 0;
    var mutation_count = 0;
    for route_index in config.Routes.len {
        if config.Routes[route_index].Writes.len > 0 { mutation_count += 1; }
        else { query_count += 1; }
    }
    output.append("type Query {\n");
    if query_count == 0 { output.append("  _empty: Boolean\n"); }
    for route_index in config.Routes.len {
        let route = config.Routes[route_index];
        if route.Writes.len > 0 { continue; }
        output.append("  ");
        output.append(route.Name);
        output.push('(');
        for field_index in route.InputFields.len {
            let field = route.InputFields[field_index];
            if field_index > 0 { output.append(", "); }
            output.append(LowerFirstLetter(field.Name));
            output.append(": ");
            output.append(graphql_type(field, config.Models));
        }
        output.append("): ");
        output.append(route.Name);
        output.append("Out!\n");
    }
    output.append("}\n");
    if mutation_count > 0 {
        output.append("\ntype Mutation {\n");
        for route_index in config.Routes.len {
            let route = config.Routes[route_index];
            if route.Writes.len == 0 { continue; }
            output.append("  ");
            output.append(route.Name);
            output.push('(');
            for field_index in route.InputFields.len {
                let field = route.InputFields[field_index];
                if field_index > 0 { output.append(", "); }
                output.append(LowerFirstLetter(field.Name));
                output.append(": ");
                output.append(graphql_type(field, config.Models));
            }
            output.append("): ");
            output.append(route.Name);
            output.append("Out!\n");
        }
        output.append("}\n");
    }
    for route_index in config.Routes.len {
        let route = config.Routes[route_index];
        output.append("\ntype ");
        output.append(route.Name);
        output.append("Out {\n");
        for field_index in route.OutputFields.len {
            let field = route.OutputFields[field_index];
            if LowerFirstLetter(field.Name) == "sessionToken" || output_field_seen(route.OutputFields, field_index) { continue; }
            output.append("  ");
            output.append(LowerFirstLetter(field.Name));
            output.append(": ");
            output.append(graphql_type(field, config.Models));
            output.push('\n');
        }
        output.append("}\n");
    }
    for model_index in config.Models.len {
        let model = config.Models[model_index];
        output.append("\ntype ");
        output.append(GraphqlModelName(model.Name));
        output.append(" {\n");
        for field_index in model.Fields.len {
            let field = model.Fields[field_index];
            if field.Name == "Adapter" { continue; }
            output.append("  ");
            output.append(LowerFirstLetter(field.Name));
            output.append(": ");
            output.append(graphql_type(field, config.Models));
            output.push('\n');
        }
        output.append("}\n");
    }
    return output;
}

fn GenerateGooseHttpAndCli(config: GeneratorConfig, web_path: const u8[:], cli_path: const u8[:]) -> bool {
    return write_file(web_path, BuildWebRoutes(config)) && write_file(cli_path, BuildCliArgs(config));
}

fn GenerateApiDocs(config: GeneratorConfig, path: const u8[:]) -> bool {
    return write_file(path, BuildApiDocs(config));
}

fn GenerateGraphqlSDL(config: GeneratorConfig, path: const u8[:]) -> bool {
    return write_file(path, BuildGraphqlSDL(config));
}
