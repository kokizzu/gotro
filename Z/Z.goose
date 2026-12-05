import std;
import dictionary;
import L from "../L";
import M from "../M";
import os;

namespace Z;

struct TemplateChain {
    source:       u8[varint],
    filename:     u8[varint],
    auto_refresh: bool = false,
    print_debug:  bool = false,
    in_memory:    bool = false,
}

fn FromString(template: u8[:]) -> TemplateChain {
    return FromString(template, false);
}

fn FromString(template: u8[:], print_debug: bool) -> TemplateChain {
    return TemplateChain {
        source:      template,
        filename:    template,
        print_debug: print_debug,
        in_memory:   true,
    };
}

fn ParseTemplate(chain: TemplateChain&, source: u8[:]) -> TemplateChain {
    return TemplateChain {
        source:       source,
        filename:     copy(chain.filename),
        auto_refresh: chain.auto_refresh,
        print_debug:  chain.print_debug,
        in_memory:    chain.in_memory,
    };
}

fn ParseFile(auto_refresh: bool, print_debug: bool, filename: u8[:]) -> TemplateChain, bool {
    var source: u8[>..] = [];
    if !read_file(filename, source) {
        return TemplateChain { filename: filename, .. }, false;
    }
    return TemplateChain {
        source:       source,
        filename:     filename,
        auto_refresh: auto_refresh,
        print_debug:  print_debug,
    }, true;
}

fn Reload(chain: TemplateChain&) -> TemplateChain, bool {
    if chain.in_memory { return copy(chain), true; }
    var source: u8[>..] = [];
    if !read_file(chain.filename, source) { return copy(chain), false; }
    return TemplateChain {
        source:       source,
        filename:     copy(chain.filename),
        auto_refresh: chain.auto_refresh,
        print_debug:  chain.print_debug,
    }, true;
}

fn Print(chain: TemplateChain&) {
    L::Print(chain.source);
}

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

fn Render(chain: TemplateChain&, values: dictionary<const u8[:], const u8[:]>&) -> u8[>..] {
    if chain.auto_refresh && !chain.in_memory {
        let refreshed, ok = Reload(chain);
        if ok { return render_chain(refreshed, refreshed.source, values); }
    }
    return render_chain(chain, chain.source, values);
}

fn Str(chain: TemplateChain&, values: dictionary<const u8[:], const u8[:]>&) -> u8[>..] {
    return Render(chain, values);
}

fn ByteBuffer(chain: TemplateChain&, values: dictionary<const u8[:], const u8[:]>&) -> u8[>..] {
    return Render(chain, values);
}

fn RenderFile(path: u8[:], values: dictionary<const u8[:], const u8[:]>&) -> u8[>..], bool {
    if !L::FileExists(path) { return [], false; }
    var template: u8[>..] = [];
    if !read_file(path, template) { return [], false; }
    return Render(template, values), true;
}

fn render_chain(chain: TemplateChain&, source: u8[:], values: dictionary<const u8[:], const u8[:]>&) -> u8[>..] {
    let result = Render(source, values);
    if !chain.print_debug { return result; }

    var used = dictionary<const u8[:], bool> {};
    var missing = dictionary<const u8[:], bool> {};
    var offset = 0;
    while offset < source.len {
        let key_start, key_end, token_end, found = marker_at(source, offset);
        if !found { offset += 1; continue; }
        let key = trim(source[key_start..key_end]);
        if values.get(key) { used.insert(key, true); }
        else { missing.insert(key, true); }
        offset = token_end;
    }

    let missing_keys = M::SortedStringKeys(missing);
    for key in missing_keys { L::Print(str("Template parameter not found on ", chain.filename, ": ", key)); }
    let value_keys = M::SortedStringKeys(values);
    for key in value_keys {
        let was_used = used.get(key);
        if !was_used { L::Print(str("Unused template parameter on ", chain.filename, ": ", key)); }
    }
    return result;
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
