import std;
import binary;
import dictionary;
import json;
import A from "../A";
import S from "../S";

namespace M;

// These generic helpers operate on Goose dictionaries with fixed-size key
// and value types. They are the typed counterpart to Gotro's dynamic maps.
fn Has<K, V>(values: dictionary<K, V>&, key: K) -> bool {
    return values.contains(key);
}

fn Put<K, V>(values: dictionary<K, V>&, key: K, value: V) -> bool {
    return values.insert(key, value);
}

fn Set<K, V>(values: dictionary<K, V>&, key: K, value: V) {
    values.insert(key, value);
}

fn Delete<K, V>(values: dictionary<K, V>&, key: K) -> bool {
    return values.remove(key);
}

fn Clear<K, V>(values: dictionary<K, V>&) {
    values.clear();
}

fn GetOr<K, V>(values: dictionary<K, V>&, key: K, fallback: V) -> V {
    let found = values.get(key);
    if found { return found; }
    return fallback;
}

fn TryGet<K, V>(values: dictionary<K, V>&, key: K) -> V, bool {
    let found = values.get(key);
    if found { return found, true; }
    return default<V>(), false;
}

fn Merge<K, V>(target: dictionary<K, V>&, source: dictionary<K, V>&) {
    source.each() { key, value => target.insert(key, value); };
}

// These SS getters mirror Gotro's typed string-map conversions. The dynamic
// SX getters cannot be represented without a runtime any value.
fn GetStr(values: dictionary<const u8[:], const u8[:]>&, key: u8[:]) -> const u8[:] {
    return GetOr(values, key, "");
}

fn GetInt(values: dictionary<const u8[:], const u8[:]>&, key: u8[:]) -> i64 {
    return S::ToI(GetOr(values, key, ""));
}

fn GetUint(values: dictionary<const u8[:], const u8[:]>&, key: u8[:]) -> u64 {
    return S::ToU(GetOr(values, key, ""));
}

fn GetFloat(values: dictionary<const u8[:], const u8[:]>&, key: u8[:]) -> f64 {
    return S::ToF(GetOr(values, key, ""));
}

fn GetBool(values: dictionary<const u8[:], const u8[:]>&, key: u8[:]) -> bool {
    let text = trim(GetOr(values, key, ""));
    var normalized: u8[>..] = [];
    for byte in text {
        if byte >= 'A' && byte <= 'Z' { normalized.push(byte + ('a' - 'A')); }
        else { normalized.push(byte); }
    }
    return !(normalized.len == 0 || normalized == "0" || normalized == "f" || normalized == "false");
}

fn GetBool(values: dictionary<const u8[:], bool>&, key: u8[:]) -> bool {
    return GetOr(values, key, false);
}

fn GetBool(values: dictionary<const u8[:], i8>&, key: u8[:]) -> bool {
    return GetOr(values, key, 0) != 0;
}

fn GetBool(values: dictionary<const u8[:], i16>&, key: u8[:]) -> bool {
    return GetOr(values, key, 0) != 0;
}

fn GetBool(values: dictionary<const u8[:], i32>&, key: u8[:]) -> bool {
    return GetOr(values, key, 0) != 0;
}

fn GetBool(values: dictionary<const u8[:], i64>&, key: u8[:]) -> bool {
    return GetOr(values, key, 0) != 0;
}

fn GetBool(values: dictionary<const u8[:], u8>&, key: u8[:]) -> bool {
    return GetOr(values, key, 0) != 0;
}

fn GetBool(values: dictionary<const u8[:], u16>&, key: u8[:]) -> bool {
    return GetOr(values, key, 0) != 0;
}

fn GetBool(values: dictionary<const u8[:], u32>&, key: u8[:]) -> bool {
    return GetOr(values, key, 0) != 0;
}

fn GetBool(values: dictionary<const u8[:], u64>&, key: u8[:]) -> bool {
    return GetOr(values, key, 0) != 0;
}

fn GetBool(values: dictionary<const u8[:], f32>&, key: u8[:]) -> bool {
    return GetOr(values, key, 0.0) != 0.0;
}

fn GetBool(values: dictionary<const u8[:], f64>&, key: u8[:]) -> bool {
    return GetOr(values, key, 0.0) != 0.0;
}

fn Keys<K, V>(values: dictionary<K, V>&) -> K[>..] {
    var result: K[>..] = [];
    values.each() { key, _ => result.push(key); };
    return result;
}

fn SortedKeys<V>(values: dictionary<const u8[:], V>&) -> const u8[:][>..] {
    return SortedStringKeys(values);
}

fn SortedKeys<V>(values: dictionary<i64, V>&) -> i64[>..] {
    return SortedIntKeys(values);
}

fn SortedStringKeys<V>(values: dictionary<const u8[:], V>&) -> const u8[:][>..] {
    var result: const u8[:][>..] = [];
    values.each() { key, _ => result.push(key); };
    sort(result) { left, right => StringLess(left, right) };
    return result;
}

fn SortedIntKeys<V>(values: dictionary<i64, V>&) -> i64[>..] {
    var result: i64[>..] = [];
    values.each() { key, _ => result.push(key); };
    sort(result) { left, right => left < right };
    return result;
}

fn SortedIntKeysForJson<V>(values: dictionary<i64, V>&) -> i64[>..] {
    var result: i64[>..] = [];
    values.each() { key, _ => result.push(key); };
    sort(result) { left, right => IntKeyStringLess(left, right) };
    return result;
}

fn IntKeyStringLess(left: i64, right: i64) -> bool {
    var left_text:  u8[>..] = [];
    var right_text: u8[>..] = [];
    format_int(left_text, left);
    format_int(right_text, right);
    return StringLess(left_text, right_text);
}

fn StringLess(left: u8[:], right: u8[:]) -> bool {
    let shared_length = min(left.len, right.len);
    for index in shared_length {
        if left[index] != right[index] { return left[index] < right[index]; }
    }
    return left.len < right.len;
}

fn Values<K, V>(values: dictionary<K, V>&) -> V[>..] {
    var result: V[>..] = [];
    values.each() { _, value => result.push(value); };
    return result;
}

fn KeysConcat<V>(values: dictionary<const u8[:], V>&, separator: u8[:]) -> u8[>..] {
    var result: u8[>..] = [];
    var first = true;
    values.each() { key, _ =>
        if !first { result.append(separator); }
        result.append(key);
        first = false;
    };
    return result;
}

fn IntKeysConcat<V>(values: dictionary<i64, V>&, separator: u8[:]) -> u8[>..] {
    var result: u8[>..] = [];
    var first = true;
    values.each() { key, _ =>
        if !first { result.append(separator); }
        format_int(result, key);
        first = false;
    };
    return result;
}

fn KeysStartedWith<V>(values: dictionary<const u8[:], V>&, prefix: u8[:]) -> A::StringList {
    var result = A::NewStringList();
    values.each() { key, _ =>
        if starts_with(key, prefix) { A::StringListPush(result, key); }
    };
    return result;
}

fn SSKeysStartedWith(values: dictionary<const u8[:], const u8[:]>&, prefix: u8[:]) -> A::StringList {
    return KeysStartedWith(values, prefix);
}

fn StringMapToJson(values: dictionary<const u8[:], const u8[:]>&) -> u8[>..] {
    var result: u8[>..] = [];
    result.push('{');
    let keys = SortedStringKeys(values);
    for index in keys.len {
        if index > 0 { result.push(','); }
        let key = keys[index];
        let value = values.get(key);
        guard value else { abort("sorted map key was not found"); }
        json_quote(result, key);
        result.push(':');
        json_quote(result, value);
    }
    result.push('}');
    return result;
}

fn StringIntMapToJson(values: dictionary<const u8[:], i64>&) -> u8[>..] {
    var result: u8[>..] = [];
    result.push('{');
    let keys = SortedStringKeys(values);
    for index in keys.len {
        if index > 0 { result.push(','); }
        let key = keys[index];
        let value = values.get(key);
        guard value else { abort("sorted map key was not found"); }
        json_quote(result, key);
        result.push(':');
        json::format_int(result, value);
    }
    result.push('}');
    return result;
}

fn StringUIntMapToJson(values: dictionary<const u8[:], u64>&) -> u8[>..] {
    var result: u8[>..] = [];
    result.push('{');
    let keys = SortedStringKeys(values);
    for index in keys.len {
        if index > 0 { result.push(','); }
        let key = keys[index];
        let value = values.get(key);
        guard value else { abort("sorted map key was not found"); }
        json_quote(result, key);
        result.push(':');
        format_uint(result, value);
    }
    result.push('}');
    return result;
}

fn StringBoolMapToJson(values: dictionary<const u8[:], bool>&) -> u8[>..] {
    var result: u8[>..] = [];
    result.push('{');
    let keys = SortedStringKeys(values);
    for index in keys.len {
        if index > 0 { result.push(','); }
        let key = keys[index];
        let value = values.get(key);
        guard value else { abort("sorted map key was not found"); }
        json_quote(result, key);
        result.push(':');
        json::format_bool(result, value);
    }
    result.push('}');
    return result;
}

fn StringFloatMapToJson(values: dictionary<const u8[:], f64>&) -> u8[>..] {
    var result: u8[>..] = [];
    result.push('{');
    let keys = SortedStringKeys(values);
    for index in keys.len {
        if index > 0 { result.push(','); }
        let key = keys[index];
        let value = values.get(key);
        guard value else { abort("sorted map key was not found"); }
        assert(value == value && value < 1.0e308 && value > -1.0e308);
        json_quote(result, key);
        result.push(':');
        json::format_number(result, value);
    }
    result.push('}');
    return result;
}

fn StringMapToMsgp(values: dictionary<const u8[:], const u8[:]>&) -> u8[>..] {
    var result: u8[>..] = [];
    let keys = SortedStringKeys(values);
    msgpack_map_header(result, keys.len);
    for key in keys {
        let value = values.get(key);
        guard value else { abort("sorted map key was not found"); }
        A::msgpack_string(result, key);
        A::msgpack_string(result, value);
    }
    return result;
}

fn StringIntMapToMsgp(values: dictionary<const u8[:], i64>&) -> u8[>..] {
    var result: u8[>..] = [];
    let keys = SortedStringKeys(values);
    msgpack_map_header(result, keys.len);
    for key in keys {
        let value = values.get(key);
        guard value else { abort("sorted map key was not found"); }
        A::msgpack_string(result, key);
        A::msgpack_int(result, value);
    }
    return result;
}

fn StringUIntMapToMsgp(values: dictionary<const u8[:], u64>&) -> u8[>..] {
    var result: u8[>..] = [];
    let keys = SortedStringKeys(values);
    msgpack_map_header(result, keys.len);
    for key in keys {
        let value = values.get(key);
        guard value else { abort("sorted map key was not found"); }
        A::msgpack_string(result, key);
        A::msgpack_uint(result, value);
    }
    return result;
}

fn StringBoolMapToMsgp(values: dictionary<const u8[:], bool>&) -> u8[>..] {
    var result: u8[>..] = [];
    let keys = SortedStringKeys(values);
    msgpack_map_header(result, keys.len);
    for key in keys {
        let value, found = TryGet(values, key);
        guard found else { abort("sorted map key was not found"); }
        A::msgpack_string(result, key);
        if value { result.push(0xC3); } else { result.push(0xC2); }
    }
    return result;
}

fn StringFloatMapToMsgp(values: dictionary<const u8[:], f64>&) -> u8[>..] {
    var result: u8[>..] = [];
    let keys = SortedStringKeys(values);
    msgpack_map_header(result, keys.len);
    for key in keys {
        let value = values.get(key);
        guard value else { abort("sorted map key was not found"); }
        A::msgpack_string(result, key);
        result.push(0xCB);
        binary::write_f64be(result, value);
    }
    return result;
}

fn IntStringMapToJson(values: dictionary<i64, const u8[:]>&) -> u8[>..] {
    var result: u8[>..] = [];
    result.push('{');
    let keys = SortedIntKeysForJson(values);
    for index in keys.len {
        if index > 0 { result.push(','); }
        let key = keys[index];
        let value = values.get(key);
        guard value else { abort("sorted integer map key was not found"); }
        var key_text: u8[>..] = [];
        format_int(key_text, key);
        json_quote(result, key_text);
        result.push(':');
        json_quote(result, value);
    }
    result.push('}');
    return result;
}

fn IntIntMapToJson(values: dictionary<i64, i64>&) -> u8[>..] {
    var result: u8[>..] = [];
    result.push('{');
    let keys = SortedIntKeysForJson(values);
    for index in keys.len {
        if index > 0 { result.push(','); }
        let key = keys[index];
        let value = values.get(key);
        guard value else { abort("sorted integer map key was not found"); }
        var key_text: u8[>..] = [];
        format_int(key_text, key);
        json_quote(result, key_text);
        result.push(':');
        json::format_int(result, value);
    }
    result.push('}');
    return result;
}

fn IntUIntMapToJson(values: dictionary<i64, u64>&) -> u8[>..] {
    var result: u8[>..] = [];
    result.push('{');
    let keys = SortedIntKeysForJson(values);
    for index in keys.len {
        if index > 0 { result.push(','); }
        let key = keys[index];
        let value = values.get(key);
        guard value else { abort("sorted integer map key was not found"); }
        var key_text: u8[>..] = [];
        format_int(key_text, key);
        json_quote(result, key_text);
        result.push(':');
        format_uint(result, value);
    }
    result.push('}');
    return result;
}

fn IntBoolMapToJson(values: dictionary<i64, bool>&) -> u8[>..] {
    var result: u8[>..] = [];
    result.push('{');
    let keys = SortedIntKeysForJson(values);
    for index in keys.len {
        if index > 0 { result.push(','); }
        let key = keys[index];
        let value = values.get(key);
        guard value else { abort("sorted integer map key was not found"); }
        var key_text: u8[>..] = [];
        format_int(key_text, key);
        json_quote(result, key_text);
        result.push(':');
        json::format_bool(result, value);
    }
    result.push('}');
    return result;
}

fn IntFloatMapToJson(values: dictionary<i64, f64>&) -> u8[>..] {
    var result: u8[>..] = [];
    result.push('{');
    let keys = SortedIntKeysForJson(values);
    for index in keys.len {
        if index > 0 { result.push(','); }
        let key = keys[index];
        let value = values.get(key);
        guard value else { abort("sorted integer map key was not found"); }
        assert(value == value && value < 1.0e308 && value > -1.0e308);
        var key_text: u8[>..] = [];
        format_int(key_text, key);
        json_quote(result, key_text);
        result.push(':');
        json::format_number(result, value);
    }
    result.push('}');
    return result;
}

fn IntStringMapToMsgp(values: dictionary<i64, const u8[:]>&) -> u8[>..] {
    var result: u8[>..] = [];
    let keys = SortedIntKeys(values);
    msgpack_map_header(result, keys.len);
    for key in keys {
        let value = values.get(key);
        guard value else { abort("sorted integer map key was not found"); }
        A::msgpack_int(result, key);
        A::msgpack_string(result, value);
    }
    return result;
}

fn IntIntMapToMsgp(values: dictionary<i64, i64>&) -> u8[>..] {
    var result: u8[>..] = [];
    let keys = SortedIntKeys(values);
    msgpack_map_header(result, keys.len);
    for key in keys {
        let value = values.get(key);
        guard value else { abort("sorted integer map key was not found"); }
        A::msgpack_int(result, key);
        A::msgpack_int(result, value);
    }
    return result;
}

fn IntUIntMapToMsgp(values: dictionary<i64, u64>&) -> u8[>..] {
    var result: u8[>..] = [];
    let keys = SortedIntKeys(values);
    msgpack_map_header(result, keys.len);
    for key in keys {
        let value = values.get(key);
        guard value else { abort("sorted integer map key was not found"); }
        A::msgpack_int(result, key);
        A::msgpack_uint(result, value);
    }
    return result;
}

fn IntBoolMapToMsgp(values: dictionary<i64, bool>&) -> u8[>..] {
    var result: u8[>..] = [];
    let keys = SortedIntKeys(values);
    msgpack_map_header(result, keys.len);
    for key in keys {
        let value = values.get(key);
        guard value else { abort("sorted integer map key was not found"); }
        A::msgpack_int(result, key);
        if value { result.push(0xC3); } else { result.push(0xC2); }
    }
    return result;
}

fn IntFloatMapToMsgp(values: dictionary<i64, f64>&) -> u8[>..] {
    var result: u8[>..] = [];
    let keys = SortedIntKeys(values);
    msgpack_map_header(result, keys.len);
    for key in keys {
        let value = values.get(key);
        guard value else { abort("sorted integer map key was not found"); }
        A::msgpack_int(result, key);
        result.push(0xCB);
        binary::write_f64be(result, value);
    }
    return result;
}

fn ToJson(values: dictionary<const u8[:], const u8[:]>&) -> u8[>..] { return StringMapToJson(values); }
fn ToJson(values: dictionary<const u8[:], i64>&) -> u8[>..] { return StringIntMapToJson(values); }
fn ToJson(values: dictionary<const u8[:], u64>&) -> u8[>..] { return StringUIntMapToJson(values); }
fn ToJson(values: dictionary<const u8[:], bool>&) -> u8[>..] { return StringBoolMapToJson(values); }
fn ToJson(values: dictionary<const u8[:], f64>&) -> u8[>..] { return StringFloatMapToJson(values); }
fn ToJson(values: dictionary<i64, const u8[:]>&) -> u8[>..] { return IntStringMapToJson(values); }
fn ToJson(values: dictionary<i64, i64>&) -> u8[>..] { return IntIntMapToJson(values); }
fn ToJson(values: dictionary<i64, u64>&) -> u8[>..] { return IntUIntMapToJson(values); }
fn ToJson(values: dictionary<i64, bool>&) -> u8[>..] { return IntBoolMapToJson(values); }
fn ToJson(values: dictionary<i64, f64>&) -> u8[>..] { return IntFloatMapToJson(values); }

fn ToJsonPretty<K, V>(values: dictionary<K, V>&) -> u8[>..] {
    return pretty_json_object(ToJson(values));
}

fn IntoJson(values: dictionary<const u8[:], bool>&) -> u8[>..], bool {
    return ToJson(values), true;
}

fn IntoMsgp(values: dictionary<const u8[:], bool>&) -> u8[>..], bool {
    return ToMsgp(values), true;
}

fn IntoJsonPretty(values: dictionary<const u8[:], bool>&) -> u8[>..], bool {
    return ToJsonPretty(values), true;
}

fn Pretty(values: dictionary<const u8[:], const u8[:]>&, separator: u8[:]) -> u8[>..] {
    var result: u8[>..] = [];
    let keys = SortedStringKeys(values);
    for index in keys.len {
        let key = keys[index];
        let value = values.get(key);
        guard value else { abort("sorted map key was not found"); }
        result.append(key);
        result.push(' ');
        result.append(value);
        if index > 0 { result.append(separator); }
    }
    return result;
}

fn PrettyFunc<F>(values: dictionary<const u8[:], const u8[:]>&, separator: u8[:]) -> u8[>..] {
    var result: u8[>..] = [];
    let keys = SortedStringKeys(values);
    for key in keys {
        let value = values.get(key);
        guard value else { abort("sorted map key was not found"); }
        result.append(key);
        result.push(' ');
        result.append(F(key, value));
        if result.len > 0 { result.append(separator); }
    }
    return result;
}

fn scylla_append_quoted(out: u8[>..]&, value: u8[:]) {
    for index in value.len {
        let byte = value[index];
        if byte == 0x27 { out.append("&apos;"); }
        else { out.push(byte); }
    }
}

fn ToScylla(values: dictionary<const u8[:], const u8[:]>&) -> u8[>..] {
    var result: u8[>..] = [];
    result.push('{');
    let keys = SortedStringKeys(values);
    for key in keys {
        let value = values.get(key);
        guard value else { abort("sorted map key was not found"); }
        result.append("'");
        scylla_append_quoted(result, key);
        result.append("':'");
        scylla_append_quoted(result, value);
        result.append("',");
    }
    result.append("'':''}");
    return result;
}

fn ToMsgp(values: dictionary<const u8[:], const u8[:]>&) -> u8[>..] { return StringMapToMsgp(values); }
fn ToMsgp(values: dictionary<const u8[:], i64>&) -> u8[>..] { return StringIntMapToMsgp(values); }
fn ToMsgp(values: dictionary<const u8[:], u64>&) -> u8[>..] { return StringUIntMapToMsgp(values); }
fn ToMsgp(values: dictionary<const u8[:], bool>&) -> u8[>..] { return StringBoolMapToMsgp(values); }
fn ToMsgp(values: dictionary<const u8[:], f64>&) -> u8[>..] { return StringFloatMapToMsgp(values); }
fn ToMsgp(values: dictionary<i64, const u8[:]>&) -> u8[>..] { return IntStringMapToMsgp(values); }
fn ToMsgp(values: dictionary<i64, i64>&) -> u8[>..] { return IntIntMapToMsgp(values); }
fn ToMsgp(values: dictionary<i64, u64>&) -> u8[>..] { return IntUIntMapToMsgp(values); }
fn ToMsgp(values: dictionary<i64, bool>&) -> u8[>..] { return IntBoolMapToMsgp(values); }
fn ToMsgp(values: dictionary<i64, f64>&) -> u8[>..] { return IntFloatMapToMsgp(values); }

fn json_quote(out: u8[>..]&, value: u8[:]) {
    json::format_string(out, value);
}

fn pretty_json_object(compact: u8[:]) -> u8[>..] {
    if compact.len <= 2 { return str(compact); }
    var result: u8[>..] = [];
    var inside_string = false;
    var escaped = false;
    for index in compact.len {
        let byte = compact[index];
        if index == 0 { result.push(byte); result.push('\n'); result.append("  "); continue; }
        if index == compact.len - 1 { result.push('\n'); result.push(byte); continue; }
        if inside_string {
            result.push(byte);
            if escaped { escaped = false; }
            else if byte == '\\' { escaped = true; }
            else if byte == '"' { inside_string = false; }
            continue;
        }
        if byte == '"' { inside_string = true; result.push(byte); }
        else if byte == ',' { result.append(",\n  "); }
        else if byte == ':' { result.append(": "); }
        else { result.push(byte); }
    }
    return result;
}

fn msgpack_map_header(out: u8[>..]&, count: i64) {
    assert(count >= 0 && count <= 0xFFFFFFFF);
    if count <= 15 { out.push(0x80 | (count as! u8)); }
    else if count <= 0xFFFF {
        out.push(0xDE);
        binary::write_u16be(out, count as! u16);
    } else {
        out.push(0xDF);
        binary::write_u32be(out, count as! u32);
    }
}
