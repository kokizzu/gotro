import A from "../../../A";
import http from "github.com/kaitk/goose-http@v0.5.10";

namespace W2HttpServer;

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
