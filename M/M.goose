import std;
import binary;
import dictionary;
import json;
import A from "../A";
import F from "../F";
import S from "../S";
import X from "../X";

namespace M;

// These generic helpers operate on Goose dictionaries with fixed-size key
// and value types. The X::Any ToJson/ToMsgp overloads below cover explicit
// dynamic maps with string root keys; neither path uses runtime reflection.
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

// These SS getters mirror Gotro's typed string-map conversions. Explicit
// X::Any overloads below cover supported dynamic map scalars; JSON tree
// projections remain available for callers keeping the parsed tree alive.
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

// Explicit X::Any scalar getters use Go-compatible strconv parsing for string
// values; integer getters fall back to parsing a float when integer parsing fails.
fn GetInt(value: X::Any&, key: const u8[:]) -> i64 {
    let item, found = X::AnyMapGetString(value, key);
    if !found { return 0; }
    let kind = X::AnyKind(item);
    if kind == X::AnyKindString {
        let text, text_ok = X::AnyAsString(item);
        if !text_ok { return 0; }
        let integer, integer_ok = S::AsI(text);
        if integer_ok { return integer; }
        let number, number_ok = S::AsF(text);
        if number_ok { return number as! i64; }
        return 0;
    }
    if kind == X::AnyKindBinary { return 0; }
    return X::ToI(item);
}

fn GetUint(value: X::Any&, key: const u8[:]) -> u64 {
    let item, found = X::AnyMapGetString(value, key);
    if !found { return 0; }
    let kind = X::AnyKind(item);
    if kind == X::AnyKindString {
        let text, text_ok = X::AnyAsString(item);
        if !text_ok { return 0; }
        let integer, integer_ok = S::AsUint64(text);
        if integer_ok { return integer; }
        let number, number_ok = S::AsF(text);
        if number_ok { return number as! u64; }
        return 0;
    }
    if kind == X::AnyKindBinary { return 0; }
    return X::ToU(item);
}

fn GetFloat(value: X::Any&, key: const u8[:]) -> f64 {
    let item, found = X::AnyMapGetString(value, key);
    if !found { return 0.0; }
    let kind = X::AnyKind(item);
    if kind == X::AnyKindString {
        let text, text_ok = X::AnyAsString(item);
        if !text_ok { return 0.0; }
        let number, number_ok = S::AsF(text);
        if number_ok { return number; }
        return 0.0;
    }
    if kind == X::AnyKindBinary { return 0.0; }
    return X::ToF(item);
}

fn GetStr(value: X::Any&, key: const u8[:]) -> u8[>..] {
    return X::AnyMapGetStringValue(value, key);
}

fn GetBool(value: X::Any&, key: const u8[:]) -> bool {
    return X::AnyMapGetBoolValue(value, key);
}

// FromJson follows Gotro's M.SX.FromJson contract for an explicit dynamic
// string-keyed map: object fields merge into an existing map, a JSON null root
// is a successful no-op, and invalid JSON or a non-object root leaves the
// destination unchanged.
fn FromJson(value: X::Any&, source: const u8[:]) -> bool {
    if source.len < 3 { return false; }
    let parsed, parsed_ok = X::AnyStringMapFromJson(source);
    if !parsed_ok { return false; }
    let parsed_kind = X::AnyKind(parsed);
    if parsed_kind == X::AnyKindNil { return true; }
    if parsed_kind != X::AnyKindMap { return false; }

    let current_kind = X::AnyKind(value);
    if current_kind == X::AnyKindInvalid || current_kind == X::AnyKindNil {
        value = copy(parsed);
        return true;
    }
    let current_count, current_is_map = X::AnyMapLen(value);
    if !current_is_map { return false; }

    // M.SX has only string keys, so reject explicit X maps whose existing
    // root contains another key type before changing anything.
    for index in current_count {
        let key, _, entry_ok = X::AnyMapEntry(value, index);
        if !entry_ok { return false; }
        let _, string_key = X::AnyAsString(key);
        if !string_key { return false; }
    }

    let incoming_count, incoming_is_map = X::AnyMapLen(parsed);
    if !incoming_is_map { return false; }
    var merged = copy(value);
    for index in incoming_count {
        let key, item, entry_ok = X::AnyMapEntry(parsed, index);
        if !entry_ok { return false; }
        let key_text, string_key = X::AnyAsString(key);
        if !string_key || !X::AnyMapSetString(merged, key_text, item) { return false; }
    }
    value = copy(merged);
    return true;
}

// ToSX converts an explicit integer-keyed X::Any map to a string-keyed map,
// matching M.IX.ToSX. Values are copied as owned X::Any elements; non-integer
// keys and unsigned keys outside i64 are rejected.
fn ToSX(value: X::Any&) -> X::Any, bool {
    let count, is_map = X::AnyMapLen(value);
    if !is_map { return X::AnyInvalid(), false; }
    var builder = X::AnyMapBegin();
    for index in count {
        let key, item, entry_ok = X::AnyMapEntry(value, index);
        if !entry_ok { return X::AnyInvalid(), false; }
        let kind = X::AnyKind(key);
        if kind != X::AnyKindInt && kind != X::AnyKindUInt { return X::AnyInvalid(), false; }
        let integer_key, key_ok = X::AnyAsInt(key);
        if !key_ok { return X::AnyInvalid(), false; }
        var key_text: u8[>..] = [];
        format_int(key_text, integer_key);
        if !X::AnyMapAppendString(builder, key_text, item) { return X::AnyInvalid(), false; }
    }
    return X::AnyMapFinish(builder), true;
}

// GetIntArr projects an explicit dynamic array to i64 values like SX.GetIntArr.
// Numeric values truncate to i64; numeric strings are parsed as both integer
// and float, so an integer string is appended twice. Other values are skipped.
fn GetIntArr(value: X::Any&, key: const u8[:]) -> i64[>..] {
    var result: i64[>..] = [];
    let array, found = X::AnyMapGetString(value, key);
    if !found { return result; }
    let count, is_array = X::AnyArrayLen(array);
    if !is_array { return result; }
    for index in count {
        let child, valid = X::AnyArrayAt(array, index);
        if !valid { continue; }
        let kind = X::AnyKind(child);
        if kind == X::AnyKindInt || kind == X::AnyKindUInt || kind == X::AnyKindFloat {
            result.push(X::ToI(child));
        } else if kind == X::AnyKindString {
            let text, string_ok = X::AnyAsString(child);
            if string_ok {
                let integer, integer_ok = S::AsI(text);
                if integer_ok { result.push(integer); }
                let number, float_ok = S::AsF(text);
                if float_ok { result.push(number as! i64); }
            }
        }
    }
    return result;
}

fn m_any_nested_map(value: X::Any&, key: const u8[:]) -> X::Any, i64, bool {
    let nested, found = X::AnyMapGetString(value, key);
    if !found { return X::AnyInvalid(), 0, false; }
    let count, valid = X::AnyMapLen(nested);
    if !valid { return X::AnyInvalid(), 0, false; }
    return nested, count, true;
}

// GetMSB copies boolean members from an X::Any map value. String keys are
// copied into the caller-owned backing buffer and remain valid with it.
fn GetMSB(
    value: X::Any&, key: const u8[:], backing: u8[>..]&,
) -> dictionary<const u8[:], bool>, bool {
    var result = dictionary<const u8[:], bool> {};
    let nested, count, valid = m_any_nested_map(value, key);
    if !valid { return result, false; }
    for index in count {
        let field, item, entry_valid = X::AnyMapEntry(nested, index);
        if !entry_valid { return dictionary<const u8[:], bool> {}, false; }
        let field_name, field_ok = X::AnyAsString(field);
        let boolean, boolean_ok = X::AnyAsBool(item);
        if field_ok && boolean_ok {
            result.insert(json_tree_owned_key(field_name, backing), boolean);
        }
    }
    return result, true;
}

// GetMSF copies Float64 members and converts string members with S.ToF,
// matching SX.GetMSF. Float32 values are skipped like Go's map[string]any
// projection. String keys are copied into the caller-owned backing buffer.
fn GetMSF(
    value: X::Any&, key: const u8[:], backing: u8[>..]&,
) -> dictionary<const u8[:], f64>, bool {
    var result = dictionary<const u8[:], f64> {};
    let nested, count, valid = m_any_nested_map(value, key);
    if !valid { return result, false; }
    for index in count {
        let field, item, entry_valid = X::AnyMapEntry(nested, index);
        if !entry_valid { return dictionary<const u8[:], f64> {}, false; }
        let field_name, field_ok = X::AnyAsString(field);
        let kind = X::AnyKind(item);
        var number: f64 = 0.0;
        var include = false;
        if kind == X::AnyKindFloat {
            // AnyKind normalizes Float32 and Float64 to Float; Go's map reader
            // accepts only Float64 values.
            if !X::AnyIsFloat32(item) {
                number = X::ToF(item);
                include = true;
            }
        } else if kind == X::AnyKindString {
            let text, text_ok = X::AnyAsString(item);
            if text_ok { number = S::ToF(text); include = true; }
        }
        if field_ok && include {
            result.insert(json_tree_owned_key(field_name, backing), number);
        }
    }
    return result, true;
}

// GetMSI copies signed-integer members and converts string members with S.ToI,
// matching SX.GetMSI. String keys are copied into the caller-owned backing
// buffer.
fn GetMSI(
    value: X::Any&, key: const u8[:], backing: u8[>..]&,
) -> dictionary<const u8[:], i64>, bool {
    var result = dictionary<const u8[:], i64> {};
    let nested, count, valid = m_any_nested_map(value, key);
    if !valid { return result, false; }
    for index in count {
        let field, item, entry_valid = X::AnyMapEntry(nested, index);
        if !entry_valid { return dictionary<const u8[:], i64> {}, false; }
        let field_name, field_ok = X::AnyAsString(field);
        let kind = X::AnyKind(item);
        var integer: i64 = 0;
        var include = false;
        if kind == X::AnyKindInt {
            integer, include = X::AnyAsInt(item);
        } else if kind == X::AnyKindString {
            let text, text_ok = X::AnyAsString(item);
            if text_ok { integer = S::ToI(text); include = true; }
        }
        if field_ok && include {
            result.insert(json_tree_owned_key(field_name, backing), integer);
        }
    }
    return result, true;
}

// GetMIB copies boolean members from a nested map with integer or decimal
// string keys; invalid keys and non-boolean values are skipped.
fn GetMIB(value: X::Any&, key: const u8[:]) -> dictionary<i64, bool>, bool {
    var result = dictionary<i64, bool> {};
    let nested, count, valid = m_any_nested_map(value, key);
    if !valid { return result, false; }
    for index in count {
        let field, item, entry_valid = X::AnyMapEntry(nested, index);
        if !entry_valid { return dictionary<i64, bool> {}, false; }
        let kind = X::AnyKind(field);
        var integer_key: i64 = 0;
        var key_ok = false;
        if kind == X::AnyKindInt || kind == X::AnyKindUInt {
            integer_key, key_ok = X::AnyAsInt(field);
        } else if kind == X::AnyKindString {
            let text, text_ok = X::AnyAsString(field);
            if text_ok { integer_key, key_ok = S::AsI(text); }
        }
        let boolean, boolean_ok = X::AnyAsBool(item);
        if key_ok && boolean_ok { result.insert(integer_key, boolean); }
    }
    return result, true;
}

// GetMSX returns a nested string-keyed map without changing its Any payload.
fn GetMSX(value: X::Any&, key: const u8[:]) -> X::Any, bool {
    let nested, found = X::AnyMapGetString(value, key);
    if !found { return X::AnyInvalid(), false; }
    return X::ToMSX(nested);
}

// GetAX copies a nested array to the caller-owned packed A::X output; null is
// an empty array, while a missing key or a value of another kind reports false.
fn GetAX(value: X::Any&, key: const u8[:], result: X::AnyArray&) -> bool {
    let nested, found = X::AnyMapGetString(value, key);
    if !found { A::XClear(result); return false; }
    return X::ToAX(nested, result);
}

// JsonTreeGetNode and JsonTreeGetArrayNode expose nested values from a parsed
// JSON object without inventing a dynamic any type. Returned nodes borrow the
// JsonTree; keep the tree alive while reading them with S::JsonTree helpers.
fn JsonTreeGetNode(tree: S::JsonTree&, key: const u8[:]) -> json::Node?, bool {
    let value = S::JsonTreeMember(S::JsonTreeRoot(tree), key);
    return value, S::JsonTreeKind(value) != S::JSON_KIND_MISSING;
}

fn JsonTreeGetArrayNode(tree: S::JsonTree&, key: const u8[:]) -> json::Node?, bool {
    let value = S::JsonTreeMember(S::JsonTreeRoot(tree), key);
    return value, S::JsonTreeKind(value) == S::JSON_KIND_ARRAY;
}

// JsonTreeGetIntArr projects a JSON array into i64 values like SX.GetIntArr:
// integer values are copied, fractional values truncate toward zero, and
// numeric strings are parsed as int and then float. As in Go, an integer
// string is appended by both successful parse paths. Other values are skipped.
fn JsonTreeGetIntArr(tree: S::JsonTree&, key: const u8[:]) -> i64[>..], bool {
    var result: i64[>..] = [];
    let value = S::JsonTreeMember(S::JsonTreeRoot(tree), key);
    if S::JsonTreeKind(value) != S::JSON_KIND_ARRAY { return result, false; }
    S::JsonTreeEach(value) { child =>
        let kind = S::JsonTreeKind(child);
        if kind == S::JSON_KIND_INT {
            let integer, ok = S::JsonTreeAsInt(child);
            if ok { result.push(integer); }
        } else if kind == S::JSON_KIND_NUMBER {
            let number, ok = S::JsonTreeAsFloat(child);
            if ok { result.push(number as! i64); }
        } else if kind == S::JSON_KIND_STRING {
            let text, string_ok = S::JsonTreeAsString(child);
            if string_ok {
                let integer, integer_ok = S::AsI(text);
                if integer_ok { result.push(integer); }
                let number, float_ok = S::AsF(text);
                if float_ok { result.push(number as! i64); }
            }
        }
    };
    return result, true;
}

fn json_tree_map_object(tree: S::JsonTree&, key: const u8[:]) -> json::Node?, bool {
    let value = S::JsonTreeMember(S::JsonTreeRoot(tree), key);
    return value, S::JsonTreeKind(value) == S::JSON_KIND_OBJECT;
}

fn json_tree_owned_key(key: const u8[:], backing: u8[>..]&) -> const u8[:] {
    let start = backing.len;
    backing.append(key);
    return backing[start..backing.len];
}

// JsonTreeGetMSI, JsonTreeGetMSF, JsonTreeGetMSB, and JsonTreeGetMIB provide
// typed projections of nested JSON maps, covering the useful static part of
// Go's SX dynamic-map getters. Incompatible members are skipped like the Go
// getters; `ok` reports whether the requested value was an object.
fn JsonTreeGetMSI(
    tree: S::JsonTree&, key: const u8[:], backing: u8[>..]&,
) -> dictionary<const u8[:], i64>, bool {
    var result = dictionary<const u8[:], i64> {};
    let object, ok = json_tree_map_object(tree, key);
    if !ok { return result, false; }
    S::JsonTreeEach(object) { child =>
        let kind = S::JsonTreeKind(child);
        var value: i64 = 0;
        var include = false;
        if kind == S::JSON_KIND_INT {
            value, include = S::JsonTreeAsInt(child);
        } else if kind == S::JSON_KIND_STRING {
            let text, text_ok = S::JsonTreeAsString(child);
            if text_ok { value = S::ToI(text); include = true; }
        }
        if include { result.insert(json_tree_owned_key(S::JsonTreeKey(child), backing), value); }
    };
    return result, true;
}

fn JsonTreeGetMSF(
    tree: S::JsonTree&, key: const u8[:], backing: u8[>..]&,
) -> dictionary<const u8[:], f64>, bool {
    var result = dictionary<const u8[:], f64> {};
    let object, ok = json_tree_map_object(tree, key);
    if !ok { return result, false; }
    S::JsonTreeEach(object) { child =>
        let kind = S::JsonTreeKind(child);
        var value: f64 = 0.0;
        var include = false;
        if kind == S::JSON_KIND_NUMBER {
            value, include = S::JsonTreeAsFloat(child);
        } else if kind == S::JSON_KIND_INT {
            let integer, integer_ok = S::JsonTreeAsInt(child);
            if integer_ok { value = integer as! f64; include = true; }
        } else if kind == S::JSON_KIND_STRING {
            let text, text_ok = S::JsonTreeAsString(child);
            if text_ok { value = S::ToF(text); include = true; }
        }
        if include { result.insert(json_tree_owned_key(S::JsonTreeKey(child), backing), value); }
    };
    return result, true;
}

fn JsonTreeGetMSB(
    tree: S::JsonTree&, key: const u8[:], backing: u8[>..]&,
) -> dictionary<const u8[:], bool>, bool {
    var result = dictionary<const u8[:], bool> {};
    let object, ok = json_tree_map_object(tree, key);
    if !ok { return result, false; }
    S::JsonTreeEach(object) { child =>
        let value, value_ok = S::JsonTreeAsBool(child);
        if value_ok { result.insert(json_tree_owned_key(S::JsonTreeKey(child), backing), value); }
    };
    return result, true;
}

fn JsonTreeGetMIB(
    tree: S::JsonTree&, key: const u8[:],
) -> dictionary<i64, bool>, bool {
    var result = dictionary<i64, bool> {};
    let object, ok = json_tree_map_object(tree, key);
    if !ok { return result, false; }
    S::JsonTreeEach(object) { child =>
        let integer_key, key_ok = parse_int(S::JsonTreeKey(child), 10);
        let value, value_ok = S::JsonTreeAsBool(child);
        if key_ok && value_ok { result.insert(integer_key, value); }
    };
    return result, true;
}

fn Keys<K, V>(values: dictionary<K, V>&) -> K[>..] {
    var result: K[>..] = [];
    values.each() { key, _ => result.push(key); };
    return result;
}

fn any_string_keys(value: X::Any&) -> A::StringList, bool {
    var result = A::NewStringList();
    if X::AnyIsNull(value) { return result, true; }
    let count, map_valid = X::AnyMapLen(value);
    if !map_valid { return result, false; }

    var all_keys = A::NewStringList();
    for index in count {
        let key, _, entry_valid = X::AnyMapEntry(value, index);
        if !entry_valid { return result, false; }
        let key_text, key_valid = X::AnyAsString(key);
        if !key_valid { return result, false; }
        A::StringListPush(all_keys, key_text);
    }

    var views: const u8[:][>..] = [];
    for index in A::StringListLen(all_keys) {
        views.push(A::StringListAt(all_keys, index));
    }
    sort(views) { left, right => StringLess(left, right) };

    for index in views.len {
        let key = views[index];
        if index == 0 || views[index - 1] != key { A::StringListPush(result, key); }
    }
    return result, true;
}

fn any_string_map_valid(value: X::Any&) -> bool {
    let count, map_valid = X::AnyMapLen(value);
    if !map_valid { return false; }
    for index in count {
        let key, _, entry_valid = X::AnyMapEntry(value, index);
        if !entry_valid { return false; }
        let _, key_valid = X::AnyAsString(key);
        if !key_valid { return false; }
    }
    return true;
}

// Set replaces or inserts one value in an explicit dynamic string-keyed map.
// Invalid roots, non-string keys, and invalid Any values are rejected.
fn Set(value: X::Any&, key: const u8[:], item: X::Any&) -> bool {
    if !any_string_map_valid(value) { return false; }
    return X::AnyMapSetString(value, key, item);
}

// Keys returns unique, owned string keys from an explicit dynamic map. Null
// maps match Go's empty-map result.
fn Keys(value: X::Any&) -> A::StringList, bool {
    return any_string_keys(value);
}

// SortedKeys returns unique string keys in bytewise order, matching SX's
// SortedKeys.
fn SortedKeys(value: X::Any&) -> A::StringList, bool {
    return any_string_keys(value);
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

// KeysConcat is the Go-named integer-keyed overload. IntKeysConcat remains
// available for existing Goose callers.
fn KeysConcat<V>(values: dictionary<i64, V>&, separator: u8[:]) -> u8[>..] {
    return IntKeysConcat(values, separator);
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

fn m_json_float_is_finite(value: f64) -> bool {
    return value == value && value < INF && value > -INF;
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
        if !m_json_float_is_finite(value) { return []; }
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
        if !m_json_float_is_finite(value) { return []; }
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

fn m_any_string_map_is_valid(value: X::Any&) -> bool {
    if !X::AnyIsValid(value) { return false; }
    let kind = X::AnyKind(value);
    if kind == X::AnyKindNil { return true; }
    if kind != X::AnyKindMap { return false; }
    let count, valid = X::AnyMapLen(value);
    if !valid { return false; }
    for index in count {
        let key, _, entry_valid = X::AnyMapEntry(value, index);
        if !entry_valid || X::AnyKind(key) != X::AnyKindString { return false; }
    }
    return true;
}

// m_append_pretty_msgp mirrors Go's fmt %+v formatting for the dynamic
// MessagePack values supported here. Repeated scans keep recursive frames
// fixed-size while sorting string map keys like Go's formatter.
fn m_pretty_float_fixed(fixed: const u8[:], value: f64, scientific: bool) -> u8[>..] {
    if value == 0.0 {
        if fixed.len > 0 && fixed[0] == '-' { return "-0"; }
        return "0";
    }
    if fixed == "NaN" || fixed == "+Inf" || fixed == "-Inf" {
        return str(fixed);
    }
    for character in fixed {
        if character == 'e' || character == 'E' { return str(fixed); }
    }
    if scientific {
        var digits: u8[>..] = [];
        var decimal_position = 0;
        var saw_decimal = false;
        var negative = false;
        for character in fixed {
            if character == '-' && digits.len == 0 { negative = true; }
            else if character == '.' {
                if !saw_decimal { decimal_position = digits.len; }
                saw_decimal = true;
            } else { digits.push(character); }
        }
        if !saw_decimal { decimal_position = digits.len; }
        var first = 0;
        while first < digits.len && digits[first] == '0' { first++; }
        if first >= digits.len { return "0"; }
        var last = digits.len;
        while last > first + 1 && digits[last - 1] == '0' { last--; }
        let exponent = decimal_position - first - 1;
        var scientific: u8[>..] = [];
        if negative { scientific.push('-'); }
        scientific.push(digits[first]);
        if last > first + 1 {
            scientific.push('.');
            scientific.append(digits[first + 1..last]);
        }
        scientific.push('e');
        var exponent_magnitude = exponent;
        if exponent < 0 { scientific.push('-'); exponent_magnitude = -exponent; }
        else { scientific.push('+'); }
        if exponent_magnitude < 10 { scientific.push('0'); }
        format_int(scientific, exponent_magnitude);
        return scientific;
    }
    var end = fixed.len;
    if end >= 2 && fixed[end - 2] == '.' && fixed[end - 1] == '0' { end -= 2; }
    return str(fixed[0..end]);
}

fn m_pretty_float(value: f64) -> u8[>..] {
    let scientific = (value > -0.0001 && value < 0.0001 && value != 0.0)
        || value >= 1000000.0 || value <= -1000000.0;
    return m_pretty_float_fixed(F::ToS(value), value, scientific);
}

fn m_pretty_float32(value: f32) -> u8[>..] {
    let scientific = (value > -0.0001 && value < 0.0001 && value != 0.0)
        || value >= 1000000.0 || value <= -1000000.0;
    return m_pretty_float_fixed(str(value), value, scientific);
}

fn m_pretty_timestamp(value: X::Timestamp) -> u8[>..] {
    var result: u8[>..] = [];
    if value.UnixSeconds == -62135596800 {
        result.append("0001-01-01 00:00:00");
    } else {
        let days = m_pretty_floor_div(value.UnixSeconds, 86400);
        let second_of_day = value.UnixSeconds - days * 86400;
        result.append(F::ToDateStr(value.UnixSeconds));
        result.push(' ');
        format_int(result, second_of_day / 3600, 10, 2, '0');
        result.push(':');
        format_int(result, (second_of_day / 60) % 60, 10, 2, '0');
        result.push(':');
        format_int(result, second_of_day % 60, 10, 2, '0');
    }
    if value.Nanoseconds > 0 {
        var fraction: u8[>..] = [];
        format_int(fraction, value.Nanoseconds, 10, 9, '0');
        var fraction_length = 9;
        while fraction_length > 0 && fraction[fraction_length - 1] == '0' { fraction_length--; }
        result.push('.');
        result.append(fraction[..fraction_length]);
    }
    result.append(" +0000 UTC");
    return result;
}

fn m_pretty_floor_div(value: i64, divisor: i64) -> i64 {
    let quotient = value / divisor;
    let remainder = value % divisor;
    if value < 0 && remainder != 0 { return quotient - 1; }
    return quotient;
}

fn m_pretty_msgp_key_supported(value: S::MsgpValue) -> bool {
    return value.kind == S::MSGP_BOOL || value.kind == S::MSGP_INT || value.kind == S::MSGP_UINT
        || value.kind == S::MSGP_FLOAT || value.kind == S::MSGP_STRING;
}

// Compare scalar MessagePack map keys of the same dynamic kind. Mixed key
// types are rejected because Go's fmt ordering for interface keys depends on
// runtime reflect.Type identity, which X::Any does not retain.
fn m_compare_pretty_msgp_keys(source: const u8[:], left_offset: i64, right_offset: i64) -> i64, bool {
    let left, left_valid = S::MsgpReadValue(source, left_offset);
    let right, right_valid = S::MsgpReadValue(source, right_offset);
    if !left_valid || !right_valid || left.kind != right.kind { return 0, false; }
    if left.kind == S::MSGP_BOOL {
        if left.boolean == right.boolean { return 0, true; }
        return if left.boolean { 1 } else { -1 }, true;
    }
    if left.kind == S::MSGP_INT {
        if left.signed < right.signed { return -1, true; }
        if left.signed > right.signed { return 1, true; }
        return 0, true;
    }
    if left.kind == S::MSGP_UINT {
        if left.unsigned < right.unsigned { return -1, true; }
        if left.unsigned > right.unsigned { return 1, true; }
        return 0, true;
    }
    if left.kind == S::MSGP_FLOAT {
        if source[left_offset] != source[right_offset] { return 0, false; }
        let left_nan = left.floating != left.floating;
        let right_nan = right.floating != right.floating;
        if left_nan {
            return if right_nan { 0 } else { -1 }, true;
        }
        if right_nan { return 1, true; }
        if left.floating < right.floating { return -1, true; }
        if left.floating > right.floating { return 1, true; }
        return 0, true;
    }
    if left.kind == S::MSGP_STRING {
        let left_text = source[left.bytes_start..left.bytes_start + left.bytes_len];
        let right_text = source[right.bytes_start..right.bytes_start + right.bytes_len];
        if StringLess(left_text, right_text) { return -1, true; }
        if StringLess(right_text, left_text) { return 1, true; }
        return 0, true;
    }
    return 0, false;
}

fn m_append_pretty_msgp_key(source: const u8[:], offset: i64, output: u8[>..]&) -> bool {
    let key, valid = S::MsgpReadValue(source, offset);
    if !valid { return false; }
    if key.kind == S::MSGP_BOOL {
        output.append(if key.boolean { "true" } else { "false" });
        return true;
    }
    if key.kind == S::MSGP_INT { format_int(output, key.signed); return true; }
    if key.kind == S::MSGP_UINT { format_uint(output, key.unsigned); return true; }
    if key.kind == S::MSGP_STRING {
        output.append(source[key.bytes_start..key.bytes_start + key.bytes_len]);
        return true;
    }
    if key.kind == S::MSGP_FLOAT {
        if source[offset] == 0xCA { output.append(m_pretty_float32(key.floating as! f32)); }
        else { output.append(m_pretty_float(key.floating)); }
        return true;
    }
    return false;
}

recursive fn m_append_pretty_msgp(
    source: const u8[:], offset: i64, output: u8[>..]&, root: bool, separator: const u8[:],
) -> i64, bool {
    let value, valid = S::MsgpReadValue(source, offset);
    if !valid { return offset, false; }
    if value.kind == S::MSGP_NIL { output.append("<nil>"); return value.next, true; }
    if value.kind == S::MSGP_BOOL {
        output.append(if value.boolean { "true" } else { "false" });
        return value.next, true;
    }
    if value.kind == S::MSGP_INT { format_int(output, value.signed); return value.next, true; }
    if value.kind == S::MSGP_UINT { format_uint(output, value.unsigned); return value.next, true; }
    if value.kind == S::MSGP_FLOAT {
        if source[offset] == 0xCA { output.append(m_pretty_float32(value.floating as! f32)); }
        else { output.append(m_pretty_float(value.floating)); }
        return value.next, true;
    }
    if value.kind == S::MSGP_EXTENSION {
        if value.extension_type != -1 { return offset, false; }
        let extension_bytes = source[value.bytes_start..value.bytes_start + value.bytes_len];
        let timestamp_any = X::AnyExtension(value.extension_type, extension_bytes);
        let timestamp, timestamp_ok = X::ToTime(timestamp_any);
        if !timestamp_ok { return offset, false; }
        output.append(m_pretty_timestamp(timestamp));
        return value.next, true;
    }
    if value.kind == S::MSGP_STRING {
        output.append(source[value.bytes_start..value.bytes_start + value.bytes_len]);
        return value.next, true;
    }
    if value.kind == S::MSGP_BINARY {
        output.push('[');
        for index in value.bytes_len {
            if index > 0 { output.push(' '); }
            format_int(output, source[value.bytes_start + index]);
        }
        output.push(']');
        return value.next, true;
    }
    if value.kind == S::MSGP_ARRAY {
        let count, cursor_start, array_valid = S::MsgpArrayHeaderAt(source, offset);
        if !array_valid { return offset, false; }
        output.push('[');
        var cursor = cursor_start;
        for index in count {
            if index > 0 { output.push(' '); }
            let child_next, child_valid = m_append_pretty_msgp(source, cursor, output, false, separator);
            if !child_valid { return offset, false; }
            cursor = child_next;
        }
        if cursor != value.next { return offset, false; }
        output.push(']');
        return value.next, true;
    }
    if value.kind == S::MSGP_MAP {
        let count, cursor_start, map_valid = S::MsgpMapHeaderAt(source, offset);
        if !map_valid { return offset, false; }
        if !root { output.append("map["); }
        var last_key_offset: i64 = -1;
        for output_index in count {
            var scan = cursor_start;
            var best_key_offset:   i64 = -1;
            var best_value_offset: i64 = -1;
            for _ in count {
                let key, key_valid = S::MsgpReadValue(source, scan);
                if !key_valid || !m_pretty_msgp_key_supported(key) || (root && key.kind != S::MSGP_STRING) {
                    return offset, false;
                }
                let item_offset = key.next;
                let item, item_valid = S::MsgpReadValue(source, item_offset);
                if !item_valid { return offset, false; }

                var after_last = true;
                if last_key_offset >= 0 {
                    let order, comparable = m_compare_pretty_msgp_keys(source, last_key_offset, scan);
                    if !comparable { return offset, false; }
                    after_last = order < 0;
                }
                var before_best = true;
                if best_key_offset >= 0 {
                    let order, comparable = m_compare_pretty_msgp_keys(source, scan, best_key_offset);
                    if !comparable { return offset, false; }
                    before_best = order < 0;
                }
                if after_last && (best_key_offset < 0 || before_best) {
                    best_key_offset = scan;
                    best_value_offset = item_offset;
                }
                scan = item.next;
            }
            if best_key_offset < 0 { return offset, false; }
            let key, key_valid = S::MsgpReadValue(source, best_key_offset);
            if !key_valid || !m_pretty_msgp_key_supported(key) || (root && key.kind != S::MSGP_STRING) {
                return offset, false;
            }
            if root {
                output.append(source[key.bytes_start..key.bytes_start + key.bytes_len]);
                output.push(' ');
            } else {
                if output_index > 0 { output.push(' '); }
                if !m_append_pretty_msgp_key(source, best_key_offset, output) { return offset, false; }
                output.push(':');
            }
            let child_next, child_valid = m_append_pretty_msgp(source, best_value_offset, output, false, separator);
            if !child_valid { return offset, false; }
            if root { output.append(separator); }
            last_key_offset = best_key_offset;
        }
        if !root { output.push(']'); }
        return value.next, true;
    }
    return offset, false;
}

// Pretty formats an explicit dynamic string-keyed map like Go's M.SX.Pretty.
// `ok` is false when the root is not string-keyed or a nested map has mixed,
// duplicate, or non-scalar keys, or a value uses an unknown/malformed extension.
fn Pretty(value: X::Any&, separator: u8[:]) -> u8[>..], bool {
    if !X::AnyIsValid(value) { return [], false; }
    let kind = X::AnyKind(value);
    if kind == X::AnyKindNil { return [], true; }
    if kind != X::AnyKindMap { return [], false; }
    let encoded = X::AnyToMsgp(value);
    var result: u8[>..] = [];
    let end, pretty_valid = m_append_pretty_msgp(encoded, 0, result, true, separator);
    if !pretty_valid || end != encoded.len { return [], false; }
    return result, true;
}

fn ToJson(value: X::Any&) -> u8[>..], bool {
    if !m_any_string_map_is_valid(value) { return [], false; }
    return X::AnyToJson(value);
}

fn ToJsonPretty(value: X::Any&) -> u8[>..], bool {
    if !m_any_string_map_is_valid(value) { return [], false; }
    return X::AnyToJsonPretty(value);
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

fn IntoJson(value: X::Any&) -> u8[>..], bool {
    return ToJson(value);
}

fn IntoMsgp(values: dictionary<const u8[:], bool>&) -> u8[>..], bool {
    return ToMsgp(values), true;
}

fn IntoJsonPretty(value: X::Any&) -> u8[>..], bool {
    return ToJsonPretty(value);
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

// PrettyFunc formats each sorted root-map value with a caller-supplied adapter
// and appends the separator after each entry. Null roots format as empty maps.
// The callback can use generated or hand-written X::Any-to-type mappings when
// formatting records, pointer values, or application-specific string forms.
fn PrettyFunc<F: fn(const u8[:], X::Any&) -> u8[>..]>(
    value: X::Any&, separator: const u8[:],
) -> u8[>..], bool {
    if !X::AnyIsValid(value) { return [], false; }
    let kind = X::AnyKind(value);
    if kind == X::AnyKindNil { return [], true; }
    if kind != X::AnyKindMap { return [], false; }

    let encoded = X::AnyToMsgp(value);
    let count, cursor_start, map_valid = S::MsgpMapHeaderAt(encoded, 0);
    if !map_valid { return [], false; }

    var left_scan = cursor_start;
    var left_index = 0;
    for _ in count {
        let left_key, left_key_valid = S::MsgpReadValue(encoded, left_scan);
        if !left_key_valid || left_key.kind != S::MSGP_STRING { return [], false; }
        let left_value, left_value_valid = S::MsgpReadValue(encoded, left_key.next);
        if !left_value_valid { return [], false; }

        var right_scan = cursor_start;
        var right_index = 0;
        for _ in count {
            let right_key, right_key_valid = S::MsgpReadValue(encoded, right_scan);
            if !right_key_valid || right_key.kind != S::MSGP_STRING { return [], false; }
            let right_value, right_value_valid = S::MsgpReadValue(encoded, right_key.next);
            if !right_value_valid { return [], false; }
            if right_index > left_index {
                let order, comparable = m_compare_pretty_msgp_keys(encoded, left_scan, right_scan);
                if !comparable || order == 0 { return [], false; }
            }
            right_scan = right_value.next;
            right_index++;
        }
        left_scan = left_value.next;
        left_index++;
    }

    var result:          u8[>..] = [];
    var last_key_offset: i64     = -1;
    for _ in count {
        var scan = cursor_start;
        var best_key_offset:   i64 = -1;
        var best_value_offset: i64 = -1;
        for _ in count {
            let key, key_valid = S::MsgpReadValue(encoded, scan);
            if !key_valid || key.kind != S::MSGP_STRING { return [], false; }
            let item_offset = key.next;
            let item, item_valid = S::MsgpReadValue(encoded, item_offset);
            if !item_valid { return [], false; }

            var after_last = true;
            if last_key_offset >= 0 {
                let order, comparable = m_compare_pretty_msgp_keys(encoded, last_key_offset, scan);
                if !comparable { return [], false; }
                after_last = order < 0;
            }
            var before_best = true;
            if best_key_offset >= 0 {
                let order, comparable = m_compare_pretty_msgp_keys(encoded, scan, best_key_offset);
                if !comparable { return [], false; }
                before_best = order < 0;
            }
            if after_last && (best_key_offset < 0 || before_best) {
                best_key_offset = scan;
                best_value_offset = item_offset;
            }
            scan = item.next;
        }
        if scan != encoded.len || best_key_offset < 0 { return [], false; }

        let key, key_valid = S::MsgpReadValue(encoded, best_key_offset);
        let item, item_valid = S::MsgpReadValue(encoded, best_value_offset);
        if !key_valid || !item_valid { return [], false; }
        let key_text = encoded[key.bytes_start..key.bytes_start + key.bytes_len];
        let item_value, item_value_valid = X::AnyFromMsgp(encoded[best_value_offset..item.next]);
        if !item_value_valid { return [], false; }
        result.append(key_text);
        result.push(' ');
        result.append(F(key_text, item_value));
        result.append(separator);
        last_key_offset = best_key_offset;
    }
    return result, true;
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

fn ToMsgp(value: X::Any&) -> u8[>..], bool {
    if !m_any_string_map_is_valid(value) { return [], false; }
    if X::AnyKind(value) == X::AnyKindNil { return X::AnyMessagePack(value), true; }
    return X::AnyMapToMsgp(value), true;
}

fn IntoMsgp(value: X::Any&) -> u8[>..], bool {
    return ToMsgp(value);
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
    A::AppendJsonString(out, value);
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
