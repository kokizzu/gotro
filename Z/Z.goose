import std;
import dictionary;
import L from "../L";
import M from "../M";
import S from "../S";
import T from "../T";
import X from "../X";

namespace Z;

struct TemplateSegment {
    part_start: i64,
    part_end:   i64,
    key_start:  i64,
    key_end:    i64,
}

// The cache is one growable tail: source bytes followed by four i64 offsets
// per segment. Keeping it in one buffer lets Goose refresh a chain in place.
struct TemplateChain {
    filename_len:  i64  = 0,
    modified_ns:   i64  = 0,
    source_len:    i64  = 0,
    segment_count: i64  = 0,
    auto_refresh:  bool = false,
    print_debug:   bool = false,
    in_memory:     bool = false,
    cache:         u8[>..],
}

const TemplateValueKindNull:   i64 = 0;
const TemplateValueKindString: i64 = 1;
const TemplateValueKindInt:    i64 = 2;
const TemplateValueKindUint:   i64 = 3;
const TemplateValueKindFloat:  i64 = 4;
const TemplateValueKindBool:   i64 = 5;

struct TemplateValue {
    kind:           i64         = TemplateValueKindNull,
    string_value:   const u8[:] = "",
    signed_value:   i64         = 0,
    unsigned_value: u64         = 0,
    float_value:    f64         = 0.0,
    bool_value:     bool        = false,
}

// TemplateWriterResult reports one synchronous sink write. A short write or
// error is returned by RenderTo but does not stop later template chunks.
struct TemplateWriterResult {
    written:   i64  = 0,
    has_error: bool = false,
}

fn ValueNull() -> TemplateValue { return TemplateValue {}; }

// ValueString borrows its input; keep the source bytes alive through rendering.
fn ValueString(value: const u8[:]) -> TemplateValue {
    return TemplateValue { kind: TemplateValueKindString, string_value: value };
}

fn ValueInt(value: i64) -> TemplateValue {
    return TemplateValue { kind: TemplateValueKindInt, signed_value: value };
}

fn ValueUint(value: u64) -> TemplateValue {
    return TemplateValue { kind: TemplateValueKindUint, unsigned_value: value };
}

fn ValueFloat(value: f64) -> TemplateValue {
    return TemplateValue { kind: TemplateValueKindFloat, float_value: value };
}

fn ValueBool(value: bool) -> TemplateValue {
    return TemplateValue { kind: TemplateValueKindBool, bool_value: value };
}

extern fn gotro_z_file_mtime_ns(path: const u8[:], modified_ns: i64&) -> i32;

// Default source arguments preserve the FromString caller for debug labels.
fn FromString(
    template:    u8[:],
    print_debug: bool        = false,
    caller_file: const u8[:] = src_file(),
    caller_line: i64         = src_line(),
) -> TemplateChain {
    var chain = TemplateChain {
        print_debug: print_debug,
        in_memory:   true,
        cache:       [],
    };
    if print_debug {
        let debug_filename = str(caller_file, ":", caller_line);
        chain.filename_len = debug_filename.len;
        chain.cache.append(debug_filename);
    } else {
        chain.filename_len = template.len;
        chain.cache.append(template);
    }
    chain.cache.push(0);
    set_template(chain, template, T::UnixNano());
    return chain;
}

fn ParseTemplate(chain: TemplateChain&, source: u8[:]) -> TemplateChain {
    set_template(chain, source, chain.modified_ns);
    return copy(chain);
}

fn ParseFile(auto_refresh: bool, print_debug: bool, filename: u8[:]) -> TemplateChain, bool {
    var chain = TemplateChain {
        filename_len: filename.len,
        auto_refresh: auto_refresh,
        print_debug:  print_debug,
        cache:        [],
    };
    chain.cache.append(filename);
    chain.cache.push(0);
    let modified_ns, stat_ok = file_mtime_ns(chain.cache[..chain.filename_len + 1]);
    if !stat_ok {
        set_template(chain, str("failed to stat the template: ", template_path_base(filename)), 0);
        return chain, false;
    }
    var source: u8[>..] = [];
    if !read_file(chain.cache[..chain.filename_len], source) {
        set_template(chain, str("template not found: ", template_path_base(filename)), modified_ns);
        return chain, false;
    }
    set_template(chain, source, modified_ns);
    return chain, true;
}

fn Reload(chain: TemplateChain&) -> TemplateChain, bool {
    if chain.in_memory { return copy(chain), true; }
    let filename = chain.cache[..chain.filename_len];
    let modified_ns, stat_ok = file_mtime_ns(chain.cache[..chain.filename_len + 1]);
    if !stat_ok {
        var failed = copy(chain);
        set_template(failed, str("failed to stat the template: ", template_path_base(filename)), chain.modified_ns);
        return failed, false;
    }
    if template_mtime_unchanged(modified_ns, chain.modified_ns) { return copy(chain), true; }
    var updated = copy(chain);
    var source: u8[>..] = [];
    if !read_file(filename, source) {
        set_template(updated, str("template not found: ", template_path_base(filename)), modified_ns);
        return updated, false;
    }
    set_template(updated, source, modified_ns);
    return updated, true;
}

fn Print(chain: TemplateChain&) {
    for index in chain.segment_count { L::Print(template_debug_line(chain, index)); }
}

// Parts and Keys return snapshots of Go's exported TemplateChain fields. The
// byte slices borrow the cached source and remain valid until the chain changes.
fn Parts(chain: TemplateChain&) -> const u8[:][>..] {
    let source = chain.cache[chain.filename_len + 1..chain.filename_len + 1 + chain.source_len];
    var result: const u8[:][>..] = [];
    var record = chain.filename_len + 1 + chain.source_len;
    for _ in chain.segment_count {
        let part_start = cache_i64(chain, record);
        let part_end = cache_i64(chain, record + 8);
        result.push(source[part_start..part_end]);
        record += 32;
    }
    return result;
}

fn Keys(chain: TemplateChain&) -> const u8[:][>..] {
    let source = chain.cache[chain.filename_len + 1..chain.filename_len + 1 + chain.source_len];
    var result: const u8[:][>..] = [];
    var record = chain.filename_len + 1 + chain.source_len;
    for _ in chain.segment_count {
        let key_start = cache_i64(chain, record + 16);
        let key_end = cache_i64(chain, record + 24);
        if key_start >= 0 { result.push(source[key_start..key_end]); }
        record += 32;
    }
    return result;
}

fn Filename(chain: TemplateChain&) -> const u8[:] {
    return chain.cache[..chain.filename_len];
}

fn ModTime(chain: TemplateChain&) -> T::Timestamp {
    var unix_seconds = chain.modified_ns / 1000000000;
    var nanoseconds = chain.modified_ns % 1000000000;
    if nanoseconds < 0 {
        unix_seconds--;
        nanoseconds += 1000000000;
    }
    return T::Timestamp { UnixSeconds: unix_seconds, Nanoseconds: nanoseconds };
}

fn AutoRefresh(chain: TemplateChain&) -> bool { return chain.auto_refresh; }
fn SetAutoRefresh(chain: TemplateChain&, enabled: bool) { chain.auto_refresh = enabled; }
fn PrintDebug(chain: TemplateChain&) -> bool { return chain.print_debug; }
fn SetPrintDebug(chain: TemplateChain&, enabled: bool) { chain.print_debug = enabled; }
fn InMemory(chain: TemplateChain&) -> bool { return chain.in_memory; }
fn SetInMemory(chain: TemplateChain&, enabled: bool) { chain.in_memory = enabled; }

fn Render<V>(template: u8[:], values: dictionary<const u8[:], V>&) -> u8[>..] {
    var chain = FromString(template);
    return render_chain(chain, values);
}

fn Render(template: u8[:], values: X::Any&) -> u8[>..] {
    var chain = FromString(template);
    return render_any_chain(chain, values);
}

fn Str<V>(template: u8[:], values: dictionary<const u8[:], V>&) -> u8[>..] {
    return Render(template, values);
}

fn Str(template: u8[:], values: X::Any&) -> u8[>..] {
    return Render(template, values);
}

fn Render<V>(chain: TemplateChain&, values: dictionary<const u8[:], V>&) -> u8[>..] {
    refresh_chain_if_changed(chain);
    return render_chain(chain, values);
}

fn Render(chain: TemplateChain&, values: X::Any&) -> u8[>..] {
    refresh_chain_if_changed(chain);
    return render_any_chain(chain, values);
}

fn refresh_chain_if_changed(chain: TemplateChain&) {
    if !chain.auto_refresh || chain.in_memory { return; }
    let filename = chain.cache[..chain.filename_len];
    let modified_ns, stat_ok = file_mtime_ns(chain.cache[..chain.filename_len + 1]);
    if !stat_ok || template_mtime_unchanged(modified_ns, chain.modified_ns) { return; }
    var source: u8[>..] = [];
    if read_file(filename, source) { set_template(chain, source, modified_ns); }
}

fn template_writer_record(result: TemplateWriterResult, piece: const u8[:], total_written: i64&, failed: bool&) {
    var accepted = result.written;
    if accepted < 0 { accepted = 0; failed = true; }
    else if accepted > piece.len { accepted = piece.len; failed = true; }
    total_written += accepted;
    if result.has_error || accepted != piece.len { failed = true; }
}

// RenderTo writes each literal part and placeholder value in the same order
// as Go TemplateChain.Render. It calls the sink for empty literal parts too;
// short writes and errors are reported while later chunks are still sent.
fn RenderTo<V, F: fn(const u8[:]) -> TemplateWriterResult>(
    chain:  TemplateChain&,
    values: dictionary<const u8[:], V>&,
) -> i64, bool {
    refresh_chain_if_changed(chain);
    let source = chain.cache[chain.filename_len + 1..chain.filename_len + 1 + chain.source_len];
    var record = chain.filename_len + 1 + chain.source_len;
    var total_written = 0;
    var failed = false;
    var used = dictionary<const u8[:], bool> {};
    var missing = dictionary<const u8[:], bool> {};
    for _ in chain.segment_count {
        let part_start = cache_i64(chain, record);
        let part_end = cache_i64(chain, record + 8);
        let key_start = cache_i64(chain, record + 16);
        let key_end = cache_i64(chain, record + 24);
        record += 32;
        let literal = source[part_start..part_end];
        template_writer_record(F(literal), literal, total_written, failed);
        if key_start < 0 { continue; }
        let key = source[key_start..key_end];
        let value = values.get(key);
        if value {
            let text = template_value_to_text(value);
            template_writer_record(F(text), text, total_written, failed);
            if chain.print_debug { used.insert(key, true); }
        } else {
            template_writer_record(F(key), key, total_written, failed);
            if chain.print_debug { missing.insert(key, true); }
        }
    }
    if chain.print_debug {
        let filename = chain.cache[..chain.filename_len];
        let value_keys = M::SortedStringKeys(values);
        var unused = dictionary<const u8[:], bool> {};
        for key in value_keys {
            let was_used = used.get(key);
            if !was_used { unused.insert(key, true); }
        }
        let unused_keys = M::SortedStringKeys(unused);
        if unused_keys.len > 0 {
            L::Print(str("Unused template parameter on ", filename, " ", template_debug_key_list(unused_keys)));
        }
        let missing_keys = M::SortedStringKeys(missing);
        if missing_keys.len > 0 {
            L::Print(str("Template parameter not found on ", filename, " ", template_debug_key_list(missing_keys)));
        }
    }
    return total_written, failed;
}

fn RenderTo<F: fn(const u8[:]) -> TemplateWriterResult>(
    chain:  TemplateChain&,
    values: X::Any&,
) -> i64, bool {
    refresh_chain_if_changed(chain);
    let source = chain.cache[chain.filename_len + 1..chain.filename_len + 1 + chain.source_len];
    var record = chain.filename_len + 1 + chain.source_len;
    var total_written = 0;
    var failed = false;
    var used = dictionary<const u8[:], bool> {};
    var missing = dictionary<const u8[:], bool> {};
    for _ in chain.segment_count {
        let part_start = cache_i64(chain, record);
        let part_end = cache_i64(chain, record + 8);
        let key_start = cache_i64(chain, record + 16);
        let key_end = cache_i64(chain, record + 24);
        record += 32;
        let literal = source[part_start..part_end];
        template_writer_record(F(literal), literal, total_written, failed);
        if key_start < 0 { continue; }
        let key = source[key_start..key_end];
        let value, found = X::AnyMapGetString(values, key);
        if found {
            let text = X::ToS(value);
            template_writer_record(F(text), text, total_written, failed);
            if chain.print_debug { used.insert(key, true); }
        } else {
            template_writer_record(F(key), key, total_written, failed);
            if chain.print_debug { missing.insert(key, true); }
        }
    }
    if chain.print_debug {
        let filename = chain.cache[..chain.filename_len];
        let value_keys, is_map = M::SortedKeys(values);
        var unused_text: u8[>..] = [];
        var unused_count = 0;
        if is_map {
            for index in A::StringListLen(value_keys) {
                let key = A::StringListAt(value_keys, index);
                let was_used = used.get(key);
                if !was_used {
                    if unused_count == 0 { unused_text.push('['); }
                    else { unused_text.push(' '); }
                    unused_text.append(key);
                    unused_count++;
                }
            }
        }
        if unused_count > 0 {
            unused_text.push(']');
            L::Print(str("Unused template parameter on ", filename, " ", unused_text));
        }
        let missing_keys = M::SortedStringKeys(missing);
        if missing_keys.len > 0 {
            L::Print(str("Template parameter not found on ", filename, " ", template_debug_key_list(missing_keys)));
        }
    }
    return total_written, failed;
}

fn Str<V>(chain: TemplateChain&, values: dictionary<const u8[:], V>&) -> u8[>..] {
    return Render(chain, values);
}

fn Str(chain: TemplateChain&, values: X::Any&) -> u8[>..] {
    return Render(chain, values);
}

fn ByteBuffer<V>(chain: TemplateChain&, values: dictionary<const u8[:], V>&) -> u8[>..] {
    return Render(chain, values);
}

fn ByteBuffer(chain: TemplateChain&, values: X::Any&) -> u8[>..] {
    return Render(chain, values);
}

fn RenderFile<V>(path: u8[:], values: dictionary<const u8[:], V>&) -> u8[>..], bool {
    if !L::FileExists(path) { return [], false; }
    var template: u8[>..] = [];
    if !read_file(path, template) { return [], false; }
    return Render(template, values), true;
}

fn RenderFile(path: u8[:], values: X::Any&) -> u8[>..], bool {
    if !L::FileExists(path) { return [], false; }
    var template: u8[>..] = [];
    if !read_file(path, template) { return [], false; }
    return Render(template, values), true;
}

fn set_template(chain: TemplateChain&, source: u8[:], modified_ns: i64) {
    let segments = parse_template(source);
    var filename: u8[>..] = [];
    filename.append(chain.cache[..chain.filename_len + 1]);
    chain.cache.clear();
    chain.cache.append(filename);
    chain.cache.append(source);
    for segment in segments {
        append_cache_i64(chain, segment.part_start);
        append_cache_i64(chain, segment.part_end);
        append_cache_i64(chain, segment.key_start);
        append_cache_i64(chain, segment.key_end);
    }
    chain.source_len = source.len;
    chain.segment_count = segments.len;
    chain.modified_ns = modified_ns;
}

fn append_cache_i64(chain: TemplateChain&, value: i64) {
    let bits = value as! u64;
    for byte in 8 { chain.cache.push((bits >> (byte * 8)) as! u8); }
}

fn cache_i64(chain: TemplateChain&, offset: i64) -> i64 {
    let byte0 = chain.cache[offset] as u64;
    let byte1 = (chain.cache[offset + 1] as u64) << 8;
    let byte2 = (chain.cache[offset + 2] as u64) << 16;
    let byte3 = (chain.cache[offset + 3] as u64) << 24;
    let byte4 = (chain.cache[offset + 4] as u64) << 32;
    let byte5 = (chain.cache[offset + 5] as u64) << 40;
    let byte6 = (chain.cache[offset + 6] as u64) << 48;
    let byte7 = (chain.cache[offset + 7] as u64) << 56;
    return (byte0 | byte1 | byte2 | byte3 | byte4 | byte5 | byte6 | byte7) as! i64;
}

fn template_debug_line(chain: TemplateChain&, index: i64) -> u8[>..] {
    if index < 0 || index >= chain.segment_count { return []; }
    let source_at = chain.filename_len + 1;
    let segment_at = source_at + chain.source_len + index * 32;
    let part_start = cache_i64(chain, segment_at);
    let part_end = cache_i64(chain, segment_at + 8);
    return str(X::ToS(index), " ", chain.cache[source_at + part_start..source_at + part_end]);
}

fn parse_template(template: u8[:]) -> TemplateSegment[>..] {
    var segments: TemplateSegment[>..] = [];
    var part_start = 0;
    var offset = 0;
    // Match Go's scan bound: the parser examines positions with at least four bytes left.
    while offset < template.len - 3 {
        let key_start, key_end, token_end, found = marker_at(template, offset);
        if !found {
            offset += 1;
            continue;
        }
        let raw_key = template[key_start..key_end];
        let trimmed_key = S::Trim(raw_key);
        let trimmed_start = key_start + S::IndexOf(raw_key, trimmed_key);
        let trimmed_end = trimmed_start + trimmed_key.len;
        segments.push(TemplateSegment {
            part_start: part_start,
            part_end:   offset,
            key_start:  trimmed_start,
            key_end:    trimmed_end,
        });
        part_start = token_end;
        offset = token_end;
    }
    segments.push(TemplateSegment {
        part_start: part_start,
        part_end:   template.len,
        key_start:  -1,
        key_end:    -1,
    });
    return segments;
}

fn file_mtime_ns(path: u8[:]) -> i64, bool {
    var modified_ns = 0;
    if gotro_z_file_mtime_ns(path, modified_ns) != 1 { return 0, false; }
    return modified_ns, true;
}

// Match Go's Reload sentinel: a zero timestamp is never a cache hit.
fn template_mtime_unchanged(modified_ns: i64, cached_ns: i64) -> bool {
    return modified_ns == cached_ns && modified_ns != 0;
}

fn template_path_base(path: const u8[:]) -> const u8[:] {
    if path.len == 0 { return "."; }
    var end = path.len;
    while end > 0 && path[end - 1] == '/' { end--; }
    if end == 0 { return "/"; }
    var start = end;
    while start > 0 && path[start - 1] != '/' { start--; }
    return path[start..end];
}

fn render_chain<V>(chain: TemplateChain&, values: dictionary<const u8[:], V>&) -> u8[>..] {
    let source = chain.cache[chain.filename_len + 1..chain.filename_len + 1 + chain.source_len];
    var result: u8[>..] = [];
    var record = chain.filename_len + 1 + chain.source_len;
    if !chain.print_debug {
        for _ in chain.segment_count {
            let part_start = cache_i64(chain, record);
            let part_end = cache_i64(chain, record + 8);
            let key_start = cache_i64(chain, record + 16);
            let key_end = cache_i64(chain, record + 24);
            record += 32;
            result.append(source[part_start..part_end]);
            if key_start < 0 { continue; }
            let key = source[key_start..key_end];
            let value = values.get(key);
            if value { result.append(template_value_to_text(value)); }
            else { result.append(key); }
        }
        return result;
    }

    var used = dictionary<const u8[:], bool> {};
    var missing = dictionary<const u8[:], bool> {};
    for _ in chain.segment_count {
        let part_start = cache_i64(chain, record);
        let part_end = cache_i64(chain, record + 8);
        let key_start = cache_i64(chain, record + 16);
        let key_end = cache_i64(chain, record + 24);
        record += 32;
        result.append(source[part_start..part_end]);
        if key_start < 0 { continue; }
        let key = source[key_start..key_end];
        let value = values.get(key);
        if value {
            result.append(template_value_to_text(value));
            if chain.print_debug { used.insert(key, true); }
        } else {
            result.append(key);
            if chain.print_debug { missing.insert(key, true); }
        }
    }
    if chain.print_debug {
        let filename = chain.cache[..chain.filename_len];
        let value_keys = M::SortedStringKeys(values);
        var unused = dictionary<const u8[:], bool> {};
        for key in value_keys {
            let was_used = used.get(key);
            if !was_used { unused.insert(key, true); }
        }
        let unused_keys = M::SortedStringKeys(unused);
        if unused_keys.len > 0 {
            L::Print(str("Unused template parameter on ", filename, " ", template_debug_key_list(unused_keys)));
        }
        let missing_keys = M::SortedStringKeys(missing);
        if missing_keys.len > 0 {
            L::Print(str("Template parameter not found on ", filename, " ", template_debug_key_list(missing_keys)));
        }
    }
    return result;
}

fn render_any_chain(chain: TemplateChain&, values: X::Any&) -> u8[>..] {
    let source = chain.cache[chain.filename_len + 1..chain.filename_len + 1 + chain.source_len];
    var result: u8[>..] = [];
    var record = chain.filename_len + 1 + chain.source_len;
    var used = dictionary<const u8[:], bool> {};
    var missing = dictionary<const u8[:], bool> {};
    for _ in chain.segment_count {
        let part_start = cache_i64(chain, record);
        let part_end = cache_i64(chain, record + 8);
        let key_start = cache_i64(chain, record + 16);
        let key_end = cache_i64(chain, record + 24);
        record += 32;
        result.append(source[part_start..part_end]);
        if key_start < 0 { continue; }
        let key = source[key_start..key_end];
        let value, found = X::AnyMapGetString(values, key);
        if found {
            result.append(X::ToS(value));
            if chain.print_debug { used.insert(key, true); }
        } else {
            result.append(key);
            if chain.print_debug { missing.insert(key, true); }
        }
    }
    if chain.print_debug {
        let filename = chain.cache[..chain.filename_len];
        let value_keys, is_map = M::SortedKeys(values);
        var unused_text: u8[>..] = [];
        var unused_count = 0;
        if is_map {
            for index in A::StringListLen(value_keys) {
                let key = A::StringListAt(value_keys, index);
                let was_used = used.get(key);
                if !was_used {
                    if unused_count == 0 { unused_text.push('['); }
                    else { unused_text.push(' '); }
                    unused_text.append(key);
                    unused_count++;
                }
            }
        }
        if unused_count > 0 {
            unused_text.push(']');
            L::Print(str("Unused template parameter on ", filename, " ", unused_text));
        }
        let missing_keys = M::SortedStringKeys(missing);
        if missing_keys.len > 0 {
            L::Print(str("Template parameter not found on ", filename, " ", template_debug_key_list(missing_keys)));
        }
    }
    return result;
}

// Match Go's fmt slice form used by L.Print for missing/unused keys.
fn template_debug_key_list(keys: const u8[:][>..]&) -> u8[>..] {
    var result: u8[>..] = [];
    result.push('[');
    for index in keys.len {
        if index > 0 { result.push(' '); }
        result.append(keys[index]);
    }
    result.push(']');
    return result;
}

fn template_value_to_text(value: const u8[:]) -> u8[>..] { return str(value); }
fn template_value_to_text(value: i8) -> u8[>..] { return X::ToS(value); }
fn template_value_to_text(value: i16) -> u8[>..] { return X::ToS(value); }
fn template_value_to_text(value: i32) -> u8[>..] { return X::ToS(value); }
fn template_value_to_text(value: i64) -> u8[>..] { return X::ToS(value); }
fn template_value_to_text(value: u8) -> u8[>..] { return X::ToS(value); }
fn template_value_to_text(value: u16) -> u8[>..] { return X::ToS(value); }
fn template_value_to_text(value: u32) -> u8[>..] { return X::ToS(value); }
fn template_value_to_text(value: u64) -> u8[>..] { return X::ToS(value); }
fn template_value_to_text(value: f32) -> u8[>..] { return X::ToS(value); }
fn template_value_to_text(value: f64) -> u8[>..] { return X::ToS(value); }
fn template_value_to_text(value: bool) -> u8[>..] { return X::ToS(value); }
fn template_value_to_text(value: TemplateValue) -> u8[>..] {
    if value.kind == TemplateValueKindString { return str(value.string_value); }
    if value.kind == TemplateValueKindInt { return X::ToS(value.signed_value); }
    if value.kind == TemplateValueKindUint { return X::ToS(value.unsigned_value); }
    if value.kind == TemplateValueKindFloat { return X::ToS(value.float_value); }
    if value.kind == TemplateValueKindBool { return X::ToS(value.bool_value); }
    return [];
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
