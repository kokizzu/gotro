import std;
import dictionary;
import json;

namespace M;

// These generic helpers operate on Goose dictionaries with fixed-size key
// and value types. They are the typed counterpart to Gotro's dynamic maps.
fn Has<K, V>(values: dictionary<K, V>&, key: K) -> bool {
    return values.contains(key);
}

fn Put<K, V>(values: dictionary<K, V>&, key: K, value: V) -> bool {
    return values.insert(key, value);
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

fn Keys<K, V>(values: dictionary<K, V>&) -> K[>..] {
    var result: K[>..] = [];
    values.each() { key, _ => result.push(key); };
    return result;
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

fn StringMapToJson(values: dictionary<const u8[:], const u8[:]>&) -> u8[>..] {
    var result: u8[>..] = [];
    result.push('{');
    var first = true;
    values.each() { key, value =>
        if !first { result.push(','); }
        json_quote(result, key);
        result.push(':');
        json_quote(result, value);
        first = false;
    };
    result.push('}');
    return result;
}

fn StringIntMapToJson(values: dictionary<const u8[:], i64>&) -> u8[>..] {
    var result: u8[>..] = [];
    result.push('{');
    var first = true;
    values.each() { key, value =>
        if !first { result.push(','); }
        json_quote(result, key);
        result.push(':');
        json::format_int(result, value);
        first = false;
    };
    result.push('}');
    return result;
}

fn StringBoolMapToJson(values: dictionary<const u8[:], bool>&) -> u8[>..] {
    var result: u8[>..] = [];
    result.push('{');
    var first = true;
    values.each() { key, value =>
        if !first { result.push(','); }
        json_quote(result, key);
        result.push(':');
        json::format_bool(result, value);
        first = false;
    };
    result.push('}');
    return result;
}

fn StringFloatMapToJson(values: dictionary<const u8[:], f64>&) -> u8[>..] {
    var result: u8[>..] = [];
    result.push('{');
    var first = true;
    values.each() { key, value =>
        assert(value == value && value < 1.0e308 && value > -1.0e308);
        if !first { result.push(','); }
        json_quote(result, key);
        result.push(':');
        json::format_number(result, value);
        first = false;
    };
    result.push('}');
    return result;
}

fn IntStringMapToJson(values: dictionary<i64, const u8[:]>&) -> u8[>..] {
    var result: u8[>..] = [];
    result.push('{');
    var first = true;
    values.each() { key, value =>
        if !first { result.push(','); }
        var key_text: u8[>..] = [];
        format_int(key_text, key);
        json_quote(result, key_text);
        result.push(':');
        json_quote(result, value);
        first = false;
    };
    result.push('}');
    return result;
}

fn json_quote(out: u8[>..]&, value: u8[:]) {
    json::format_string(out, value);
}
