import std;
import dictionary;
import L from "../L";
import os;

namespace Z;

// Render expands #{key} markers from a typed string dictionary. A missing
// value leaves the trimmed key text in the output, matching Gotro's renderer.
fn Render(template: u8[:], values: dictionary<const u8[:], const u8[:]>&) -> u8[>..] {
    var result: u8[>..] = [];
    var offset = 0;
    while offset < template.len {
        let key_start, key_end, token_end, found = marker_at(template, offset);
        if !found {
            result.push(template[offset]);
            offset += 1;
            continue;
        }
        let key = trim(template[key_start..key_end]);
        let value = values.get(key);
        if value { result.append(value); }
        else { result.append(key); }
        offset = token_end;
    }
    return result;
}

fn Str(template: u8[:], values: dictionary<const u8[:], const u8[:]>&) -> u8[>..] {
    return Render(template, values);
}

fn RenderFile(path: u8[:], values: dictionary<const u8[:], const u8[:]>&) -> u8[>..], bool {
    if !L::FileExists(path) { return [], false; }
    var template: u8[>..] = [];
    if !read_file(path, template) { return [], false; }
    return Render(template, values), true;
}

fn marker_at(template: u8[:], start: i64) -> i64, i64, i64, bool {
    var kind = 0;
    var key_start = 0;
    if has_at(template, start, "#{") { kind = 1; key_start = start + 2; }
    else if has_at(template, start, "/*!") { kind = 2; key_start = start + 3; }
    else if has_at(template, start, "[/*") { kind = 3; key_start = start + 3; }
    else if has_at(template, start, "[ /*") { kind = 3; key_start = start + 4; }
    else if has_at(template, start, "{/*") { kind = 4; key_start = start + 3; }
    else if has_at(template, start, "{ /*") { kind = 4; key_start = start + 4; }
    else { return 0, 0, 0, false; }

    let search_end = min(template.len, key_start + 32);
    var scan = key_start;
    while scan < search_end {
        if kind == 1 && template[scan] == '}' { return key_start, scan, scan + 1, true; }
        if kind > 1 && scan + 1 < template.len && template[scan] == '*' && template[scan + 1] == '/' {
            let suffix = scan + 2;
            if kind == 2 { return key_start, scan, suffix, true; }
            if kind == 3 {
                if has_at(template, suffix, "]") { return key_start, scan, suffix + 1, true; }
                if has_at(template, suffix, " ]") { return key_start, scan, suffix + 2, true; }
            }
            if kind == 4 {
                if has_at(template, suffix, "}") { return key_start, scan, suffix + 1, true; }
                if has_at(template, suffix, " }") { return key_start, scan, suffix + 2, true; }
            }
        }
        scan += 1;
    }
    return 0, 0, 0, false;
}

fn has_at(value: u8[:], offset: i64, expected: u8[:]) -> bool {
    if offset < 0 || offset + expected.len > value.len { return false; }
    return value[offset..offset + expected.len] == expected;
}
