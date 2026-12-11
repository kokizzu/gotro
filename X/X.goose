import std;
import B from "../B";
import F from "../F";
import I from "../I";
import S from "../S";
import json;

namespace X;

fn ToU(value: u64) -> u64 { return value; }
fn ToU(value: i64) -> u64 { return value as! u64; }
fn ToU(value: f64) -> u64 { return value as! u64; }
fn ToU(value: bool) -> u64 { if value { return 1; } return 0; }
fn ToU(value: u8[:]) -> u64 {
    let text = trim(value);
    if text.len == 0 { return 0; }
    let integer, integer_ok = parse_uint(text, 10);
    if integer_ok { return integer; }
    let decimal, decimal_ok = parse_flt(text);
    if decimal_ok { return decimal as! u64; }
    return 0;
}

fn ToByte(value: u8) -> u8 { return value; }
fn ToByte(value: i64) -> u8 { return value as! u8; }
fn ToByte(value: u64) -> u8 { return value as! u8; }
fn ToByte(value: f64) -> u8 { return value as! u8; }
fn ToByte(value: bool) -> u8 { if value { return 1; } return 0; }
fn ToByte(value: u8[:]) -> u8 {
    let text = trim(value);
    let integer, integer_ok = parse_int(text, 10);
    if integer_ok { return integer as! u8; }
    let decimal, decimal_ok = parse_flt(text);
    if decimal_ok { return decimal as! u8; }
    return 0;
}

fn ToI(value: i64) -> i64 { return value; }
fn ToI(value: u64) -> i64 { return value as! i64; }
fn ToI(value: f64) -> i64 { return value as! i64; }
fn ToI(value: bool) -> i64 { if value { return 1; } return 0; }
fn ToI(value: u8[:]) -> i64 {
    let text = trim(value);
    let integer, integer_ok = parse_int(text, 10);
    if integer_ok { return integer; }
    let decimal, decimal_ok = parse_flt(text);
    if decimal_ok { return decimal as! i64; }
    return 0;
}

fn ToF(value: f64) -> f64 { return value; }
fn ToF(value: i64) -> f64 { return value; }
fn ToF(value: u64) -> f64 { return value; }
fn ToF(value: bool) -> f64 { if value { return 1.0; } return 0.0; }
fn ToF(value: u8[:]) -> f64 {
    let parsed, ok = parse_flt(trim(value));
    if ok { return parsed; }
    return 0.0;
}

fn ToS(value: u8[:]) -> u8[>..] { return str(value); }
fn ToS(value: i64) -> u8[>..] { return I::ToS(value); }
fn ToS(value: u64) -> u8[>..] { return I::UToS(value); }
fn ToS(value: f64) -> u8[>..] { return F::ToS(value); }
fn ToS(value: bool) -> u8[>..] { return B::ToS(value); }

fn ToBool(value: bool) -> bool { return value; }
fn ToBool(value: i64) -> bool { return value != 0; }
fn ToBool(value: u64) -> bool { return value != 0; }
fn ToBool(value: f64) -> bool { return value != 0.0; }
fn ToBool(value: u8[:]) -> bool {
    let text = ToLowerAscii(trim(value));
    return !(text.len == 0 || text == "0" || text == "f" || text == "false" || text == "no" || text == "n");
}

fn ToJson(value: u8[:]) -> u8[>..] {
    var result: u8[>..] = [];
    json::format_string(result, value);
    return result;
}

fn ToJson(value: i64) -> u8[>..] {
    var result: u8[>..] = [];
    json::format_int(result, value);
    return result;
}

fn ToJson(value: f64) -> u8[>..] {
    if value != value || value > 1.0e308 || value < -1.0e308 { return []; }
    var result: u8[>..] = [];
    json::format_number(result, value);
    return result;
}

fn ToJson(value: bool) -> u8[>..] {
    var result: u8[>..] = [];
    json::format_bool(result, value);
    return result;
}

fn ToLowerAscii(value: u8[:]) -> u8[>..] {
    var result: u8[>..] = [];
    for byte in value {
        if byte >= 'A' && byte <= 'Z' { result.push(byte + ('a' - 'A')); }
        else { result.push(byte); }
    }
    return result;
}

const AnyKindNil:       i64 = 0;
const AnyKindBool:      i64 = 1;
const AnyKindInt:       i64 = 2;
const AnyKindUInt:      i64 = 3;
const AnyKindFloat:     i64 = 4;
const AnyKindString:    i64 = 5;
const AnyKindBinary:    i64 = 6;
const AnyKindArray:     i64 = 7;
const AnyKindMap:       i64 = 8;
const AnyKindExtension: i64 = 9;
const AnyKindInvalid:   i64 = -1;

// Any owns one complete MessagePack value. The encoded representation keeps
// recursive arrays, maps, binary data, and extension values in one tail buffer.
struct Any {
    msgpack: u8[>..] = [],
}

// AnyEnum uses a C-like enum tag and a shared payload record. Common scalar
// values stay typed; arrays, maps, and extensions keep their encoded fallback.
enum AnyTag {
    Invalid,
    Null,
    Bool,
    Int,
    UInt,
    Float,
    String,
    Binary,
    MessagePack,
}

struct AnyEnum {
    kind:        AnyTag  = AnyTag.Invalid,
    bool_value:  bool    = false,
    int_value:   i64     = 0,
    uint_value:  u64     = 0,
    float_value: f64     = 0.0,
    data:        u8[>..] = [],
}

// Builders collect encoded children before writing a count-prefixed container.
// This avoids storing nested growable arrays inside a Goose struct.
struct AnyArrayBuilder {
    count: i64     = 0,
    items: u8[>..] = [],
}

struct AnyMapBuilder {
    count: i64     = 0,
    items: u8[>..] = [],
}

struct AnyEnumArrayBuilder {
    count: i64     = 0,
    items: u8[>..] = [],
}

struct AnyEnumMapBuilder {
    count: i64     = 0,
    items: u8[>..] = [],
}

fn AnyIsValid(value: Any&) -> bool {
    let end, valid = S::MsgpValueEnd(value.msgpack, 0);
    return valid && end == value.msgpack.len;
}

fn AnyKind(value: Any&) -> i64 {
    if !AnyIsValid(value) { return AnyKindInvalid; }
    let decoded, valid = S::MsgpReadValue(value.msgpack, 0);
    if !valid { return AnyKindInvalid; }
    return decoded.kind;
}

fn AnyIsNull(value: Any&) -> bool {
    return AnyKind(value) == AnyKindNil;
}

// AnyFromMsgp copies exactly one valid MessagePack value into an owned Any.
fn AnyFromMsgp(source: const u8[:]) -> Any, bool {
    let end, valid = S::MsgpValueEnd(source, 0);
    if !valid || end != source.len { return Any { .. }, false; }
    var encoded: u8[>..] = [];
    encoded.append(source);
    return Any { msgpack: encoded }, true;
}

// AnyMessagePack returns an owned copy of the complete encoded value.
fn AnyMessagePack(value: Any&) -> u8[>..] {
    var encoded: u8[>..] = [];
    if !AnyIsValid(value) { return encoded; }
    encoded.append(value.msgpack);
    return encoded;
}

fn AnyNull() -> Any {
    var encoded: u8[>..] = [];
    S::MsgpAppendNil(encoded);
    return Any { msgpack: encoded };
}

fn AnyBool(value: bool) -> Any {
    var encoded: u8[>..] = [];
    S::MsgpAppendBool(encoded, value);
    return Any { msgpack: encoded };
}

fn AnyInt(value: i64) -> Any {
    var encoded: u8[>..] = [];
    S::MsgpAppendInt(encoded, value);
    return Any { msgpack: encoded };
}

fn AnyUInt(value: u64) -> Any {
    var encoded: u8[>..] = [];
    S::MsgpAppendUInt(encoded, value);
    return Any { msgpack: encoded };
}

fn AnyFloat(value: f64) -> Any {
    var encoded: u8[>..] = [];
    S::MsgpAppendFloat64(encoded, value);
    return Any { msgpack: encoded };
}

fn AnyString(value: const u8[:]) -> Any {
    var encoded: u8[>..] = [];
    S::MsgpAppendString(encoded, value);
    return Any { msgpack: encoded };
}

fn AnyBinary(value: const u8[:]) -> Any {
    var encoded: u8[>..] = [];
    S::MsgpAppendBinary(encoded, value);
    return Any { msgpack: encoded };
}

fn AnyExtension(extension_type: i8, value: const u8[:]) -> Any {
    var encoded: u8[>..] = [];
    S::MsgpAppendExtension(encoded, extension_type, value);
    return Any { msgpack: encoded };
}

fn AnyAsBool(value: Any&) -> bool, bool {
    let decoded, valid = S::MsgpReadValue(value.msgpack, 0);
    if !valid || decoded.kind != AnyKindBool { return false, false; }
    return decoded.boolean, true;
}

fn AnyAsInt(value: Any&) -> i64, bool {
    let decoded, valid = S::MsgpReadValue(value.msgpack, 0);
    if !valid { return 0, false; }
    if decoded.kind == AnyKindInt { return decoded.signed, true; }
    if decoded.kind == AnyKindUInt && decoded.unsigned <= 0x7FFFFFFFFFFFFFFF {
        return decoded.unsigned as! i64, true;
    }
    return 0, false;
}

fn AnyAsUInt(value: Any&) -> u64, bool {
    let decoded, valid = S::MsgpReadValue(value.msgpack, 0);
    if !valid { return 0, false; }
    if decoded.kind == AnyKindUInt { return decoded.unsigned, true; }
    if decoded.kind == AnyKindInt && decoded.signed >= 0 { return decoded.signed as! u64, true; }
    return 0, false;
}

fn AnyAsFloat(value: Any&) -> f64, bool {
    let decoded, valid = S::MsgpReadValue(value.msgpack, 0);
    if !valid { return 0.0, false; }
    if decoded.kind == AnyKindFloat { return decoded.floating, true; }
    if decoded.kind == AnyKindInt { return decoded.signed, true; }
    if decoded.kind == AnyKindUInt { return decoded.unsigned, true; }
    return 0.0, false;
}

fn AnyAsString(value: Any&) -> const u8[:], bool {
    let decoded, valid = S::MsgpReadValue(value.msgpack, 0);
    if !valid || decoded.kind != AnyKindString { return "", false; }
    return value.msgpack[decoded.bytes_start..decoded.bytes_start + decoded.bytes_len], true;
}

fn AnyAsBinary(value: Any&) -> const u8[:], bool {
    let decoded, valid = S::MsgpReadValue(value.msgpack, 0);
    if !valid || decoded.kind != AnyKindBinary { return "", false; }
    return value.msgpack[decoded.bytes_start..decoded.bytes_start + decoded.bytes_len], true;
}

fn AnyExtensionType(value: Any&) -> i8, bool {
    let decoded, valid = S::MsgpReadValue(value.msgpack, 0);
    if !valid || decoded.kind != AnyKindExtension { return 0, false; }
    return decoded.extension_type, true;
}

fn AnyExtensionBytes(value: Any&) -> const u8[:], bool {
    let decoded, valid = S::MsgpReadValue(value.msgpack, 0);
    if !valid || decoded.kind != AnyKindExtension { return "", false; }
    return value.msgpack[decoded.bytes_start..decoded.bytes_start + decoded.bytes_len], true;
}

fn AnyArrayBegin() -> AnyArrayBuilder {
    return AnyArrayBuilder { .. };
}

fn AnyArrayAppend(builder: AnyArrayBuilder&, value: Any&) -> bool {
    if !AnyIsValid(value) { return false; }
    builder.items.append(value.msgpack);
    builder.count++;
    return true;
}

fn AnyArrayFinish(builder: AnyArrayBuilder&) -> Any {
    var encoded: u8[>..] = [];
    S::MsgpAppendArrayHeader(encoded, builder.count);
    encoded.append(builder.items);
    return Any { msgpack: encoded };
}

fn AnyArrayLen(value: Any&) -> i64, bool {
    let decoded, valid = S::MsgpReadValue(value.msgpack, 0);
    if !valid || decoded.kind != AnyKindArray { return 0, false; }
    return decoded.count, true;
}

fn AnyArrayAt(value: Any&, index: i64) -> Any, bool {
    let offset, valid = S::MsgpArrayItemOffset(value.msgpack, 0, index);
    if !valid { return Any { .. }, false; }
    let end, end_valid = S::MsgpValueEnd(value.msgpack, offset);
    if !end_valid { return Any { .. }, false; }
    return AnyFromMsgp(value.msgpack[offset..end]);
}

fn AnyMapBegin() -> AnyMapBuilder {
    return AnyMapBuilder { .. };
}

fn AnyMapAppend(builder: AnyMapBuilder&, key: Any&, value: Any&) -> bool {
    if !AnyIsValid(key) || !AnyIsValid(value) { return false; }
    builder.items.append(key.msgpack);
    builder.items.append(value.msgpack);
    builder.count++;
    return true;
}

fn AnyMapAppendString(builder: AnyMapBuilder&, key: const u8[:], value: Any&) -> bool {
    let encoded_key = AnyString(key);
    return AnyMapAppend(builder, encoded_key, value);
}

fn AnyMapAppendInt(builder: AnyMapBuilder&, key: i64, value: Any&) -> bool {
    let encoded_key = AnyInt(key);
    return AnyMapAppend(builder, encoded_key, value);
}

fn AnyMapFinish(builder: AnyMapBuilder&) -> Any {
    var encoded: u8[>..] = [];
    S::MsgpAppendMapHeader(encoded, builder.count);
    encoded.append(builder.items);
    return Any { msgpack: encoded };
}

fn AnyMapLen(value: Any&) -> i64, bool {
    let decoded, valid = S::MsgpReadValue(value.msgpack, 0);
    if !valid || decoded.kind != AnyKindMap { return 0, false; }
    return decoded.count, true;
}

fn AnyMapEntry(value: Any&, index: i64) -> Any, Any, bool {
    let count, offset, valid = S::MsgpMapHeaderAt(value.msgpack, 0);
    if !valid || index < 0 || index >= count { return Any { .. }, Any { .. }, false; }
    var cursor = offset;
    for pair in count {
        let key_value, key_valid = S::MsgpReadValue(value.msgpack, cursor);
        if !key_valid { return Any { .. }, Any { .. }, false; }
        let value_offset = key_value.next;
        let item_value, item_valid = S::MsgpReadValue(value.msgpack, value_offset);
        if !item_valid { return Any { .. }, Any { .. }, false; }
        if pair == index {
            let key, key_copy_ok = AnyFromMsgp(value.msgpack[cursor..key_value.next]);
            let item, item_copy_ok = AnyFromMsgp(value.msgpack[value_offset..item_value.next]);
            if !key_copy_ok || !item_copy_ok { return Any { .. }, Any { .. }, false; }
            return key, item, true;
        }
        cursor = item_value.next;
    }
    return Any { .. }, Any { .. }, false;
}

fn AnyMapGetString(value: Any&, key: const u8[:]) -> Any, bool {
    let offset, found = S::MsgpMapValueOffset(value.msgpack, 0, key);
    if !found { return Any { .. }, false; }
    let end, valid = S::MsgpValueEnd(value.msgpack, offset);
    if !valid { return Any { .. }, false; }
    return AnyFromMsgp(value.msgpack[offset..end]);
}

fn AnyMapGetIntValue(value: Any&, key: const u8[:]) -> i64 {
    let item, found = AnyMapGetString(value, key);
    if !found { return 0; }
    return ToI(item);
}

fn AnyMapGetUIntValue(value: Any&, key: const u8[:]) -> u64 {
    let item, found = AnyMapGetString(value, key);
    if !found { return 0; }
    return ToU(item);
}

fn AnyMapGetFloatValue(value: Any&, key: const u8[:]) -> f64 {
    let item, found = AnyMapGetString(value, key);
    if !found { return 0.0; }
    return ToF(item);
}

fn AnyMapGetStringValue(value: Any&, key: const u8[:]) -> u8[>..] {
    let item, found = AnyMapGetString(value, key);
    if !found { return []; }
    let kind = AnyKind(item);
    if kind == AnyKindBinary || kind == AnyKindArray || kind == AnyKindMap || kind == AnyKindExtension {
        return [];
    }
    return ToS(item);
}

fn AnyMapGetBoolValue(value: Any&, key: const u8[:]) -> bool {
    let item, found = AnyMapGetString(value, key);
    if !found { return false; }
    let decoded, valid = S::MsgpReadValue(item.msgpack, 0);
    if !valid || decoded.kind == AnyKindNil { return false; }
    if decoded.kind == AnyKindBool { return decoded.boolean; }
    if decoded.kind == AnyKindInt { return decoded.signed != 0; }
    if decoded.kind == AnyKindUInt { return decoded.unsigned != 0; }
    if decoded.kind == AnyKindFloat { return decoded.floating != 0.0; }
    if decoded.kind == AnyKindString {
        let normalized = ToLowerAscii(trim(item.msgpack[decoded.bytes_start..decoded.bytes_start + decoded.bytes_len]));
        return !(normalized.len == 0 || normalized == "0" || normalized == "f" || normalized == "false");
    }
    return false;
}

// AnyMapSetString replaces all existing entries with the key and stores one
// replacement at the first matching position. It appends a missing key.
fn AnyMapSetString(value: Any&, key: const u8[:], item: Any&) -> bool {
    let count, offset, valid = S::MsgpMapHeaderAt(value.msgpack, 0);
    if !valid || !AnyIsValid(value) || !AnyIsValid(item) { return false; }
    var builder = AnyMapBegin();
    var cursor = offset;
    var replaced = false;
    for _ in count {
        let map_key, key_valid = S::MsgpReadValue(value.msgpack, cursor);
        if !key_valid { return false; }
        let map_value, item_valid = S::MsgpReadValue(value.msgpack, map_key.next);
        if !item_valid { return false; }
        let decoded_key, decoded_key_valid = AnyFromMsgp(value.msgpack[cursor..map_key.next]);
        let decoded_item, decoded_item_valid = AnyFromMsgp(value.msgpack[map_key.next..map_value.next]);
        if !decoded_key_valid || !decoded_item_valid { return false; }
        let key_text, is_string = AnyAsString(decoded_key);
        if is_string && key_text == key {
            if !replaced && !AnyMapAppendString(builder, key, item) { return false; }
            replaced = true;
        } else if !AnyMapAppend(builder, decoded_key, decoded_item) {
            return false;
        }
        cursor = map_value.next;
    }
    if !replaced && !AnyMapAppendString(builder, key, item) { return false; }
    let updated = AnyMapFinish(builder);
    value.msgpack = copy(updated.msgpack);
    return true;
}

// AnyMapDeleteString removes all string-keyed entries matching key.
fn AnyMapDeleteString(value: Any&, key: const u8[:]) -> bool {
    let count, offset, valid = S::MsgpMapHeaderAt(value.msgpack, 0);
    if !valid || !AnyIsValid(value) { return false; }
    var builder = AnyMapBegin();
    var cursor = offset;
    var removed = false;
    for _ in count {
        let map_key, key_valid = S::MsgpReadValue(value.msgpack, cursor);
        if !key_valid { return false; }
        let map_value, item_valid = S::MsgpReadValue(value.msgpack, map_key.next);
        if !item_valid { return false; }
        let decoded_key, decoded_key_valid = AnyFromMsgp(value.msgpack[cursor..map_key.next]);
        let decoded_item, decoded_item_valid = AnyFromMsgp(value.msgpack[map_key.next..map_value.next]);
        if !decoded_key_valid || !decoded_item_valid { return false; }
        let key_text, is_string = AnyAsString(decoded_key);
        if is_string && key_text == key {
            removed = true;
        } else if !AnyMapAppend(builder, decoded_key, decoded_item) {
            return false;
        }
        cursor = map_value.next;
    }
    if removed {
        let updated = AnyMapFinish(builder);
        value.msgpack = copy(updated.msgpack);
    }
    return removed;
}

fn AnyMapGetInt(value: Any&, key: i64) -> Any, bool {
    let offset, found = S::MsgpMapIntValueOffset(value.msgpack, 0, key);
    if !found { return Any { .. }, false; }
    let end, valid = S::MsgpValueEnd(value.msgpack, offset);
    if !valid { return Any { .. }, false; }
    return AnyFromMsgp(value.msgpack[offset..end]);
}

// AnyFromJson parses JSON into an owned MessagePack-backed dynamic value.
fn AnyFromJson(source: const u8[:]) -> Any, bool {
    var tree = S::JsonTree { .. };
    if !S::JsonParseTree(tree, source) { return Any { .. }, false; }
    let encoded, encoded_ok = S::JsonTreeToMsgp(tree);
    if !encoded_ok { return Any { .. }, false; }
    return AnyFromMsgp(encoded);
}

fn AnyMapFromJson(source: const u8[:]) -> Any, bool {
    let value, valid = AnyFromJson(source);
    if !valid || AnyKind(value) != AnyKindMap { return Any { .. }, false; }
    return value, true;
}

fn AnyMapFromMsgp(source: const u8[:]) -> Any, bool {
    let value, valid = AnyFromMsgp(source);
    if !valid || AnyKind(value) != AnyKindMap { return Any { .. }, false; }
    return value, true;
}

fn AnyMapToJson(value: Any&) -> u8[>..], bool {
    if AnyKind(value) != AnyKindMap { return [], false; }
    return AnyToJson(value);
}

fn AnyMapToMsgp(value: Any&) -> u8[>..] {
    if AnyKind(value) != AnyKindMap { return []; }
    return AnyMessagePack(value);
}

// AnyToJson emits compact JSON for JSON-compatible MessagePack values. Binary
// data uses Go's base64 form; unsupported keys, extensions, invalid UTF-8, and
// non-finite floats fail.
fn AnyToJson(value: Any&) -> u8[>..], bool {
    if !AnyIsValid(value) { return [], false; }
    let tree, decoded = S::MsgpDecodeTree(value.msgpack);
    if !decoded { return [], false; }
    return S::MsgpTreeToJson(tree);
}

fn FromMsgp(source: const u8[:], destination: Any&) -> bool {
    let parsed, valid = AnyFromMsgp(source);
    if !valid { return false; }
    destination = copy(parsed);
    return true;
}

fn ToMsgp(value: Any&) -> u8[>..] {
    return AnyMessagePack(value);
}

fn ToJson(value: Any&) -> u8[>..] {
    let encoded, valid = AnyToJson(value);
    if !valid { return []; }
    return encoded;
}

fn ToU(value: Any&) -> u64 {
    let decoded, valid = S::MsgpReadValue(value.msgpack, 0);
    if !valid { return 0; }
    if decoded.kind == AnyKindNil { return 0; }
    if decoded.kind == AnyKindBool { return if decoded.boolean { 1 } else { 0 }; }
    if decoded.kind == AnyKindInt { return ToU(decoded.signed); }
    if decoded.kind == AnyKindUInt { return decoded.unsigned; }
    if decoded.kind == AnyKindFloat { return ToU(decoded.floating); }
    if decoded.kind == AnyKindString || decoded.kind == AnyKindBinary {
        let bytes, bytes_ok = AnyAsStringOrBinary(value);
        if bytes_ok { return ToU(bytes); }
    }
    return 0;
}

fn ToByte(value: Any&) -> u8 {
    let decoded, valid = S::MsgpReadValue(value.msgpack, 0);
    if !valid { return 0; }
    if decoded.kind == AnyKindNil { return 0; }
    if decoded.kind == AnyKindBool { return if decoded.boolean { 1 } else { 0 }; }
    if decoded.kind == AnyKindInt { return ToByte(decoded.signed); }
    if decoded.kind == AnyKindUInt { return ToByte(decoded.unsigned); }
    if decoded.kind == AnyKindFloat { return ToByte(decoded.floating); }
    if decoded.kind == AnyKindString || decoded.kind == AnyKindBinary {
        let bytes, bytes_ok = AnyAsStringOrBinary(value);
        if bytes_ok { return ToByte(bytes); }
    }
    return 0;
}

fn ToI(value: Any&) -> i64 {
    let decoded, valid = S::MsgpReadValue(value.msgpack, 0);
    if !valid { return 0; }
    if decoded.kind == AnyKindNil { return 0; }
    if decoded.kind == AnyKindBool { return if decoded.boolean { 1 } else { 0 }; }
    if decoded.kind == AnyKindInt { return decoded.signed; }
    if decoded.kind == AnyKindUInt { return decoded.unsigned as! i64; }
    if decoded.kind == AnyKindFloat { return ToI(decoded.floating); }
    if decoded.kind == AnyKindString || decoded.kind == AnyKindBinary {
        let bytes, bytes_ok = AnyAsStringOrBinary(value);
        if bytes_ok { return ToI(bytes); }
    }
    return 0;
}

fn ToF(value: Any&) -> f64 {
    let decoded, valid = S::MsgpReadValue(value.msgpack, 0);
    if !valid { return 0.0; }
    if decoded.kind == AnyKindNil { return 0.0; }
    if decoded.kind == AnyKindBool { return if decoded.boolean { 1.0 } else { 0.0 }; }
    if decoded.kind == AnyKindInt { return decoded.signed; }
    if decoded.kind == AnyKindUInt { return decoded.unsigned; }
    if decoded.kind == AnyKindFloat { return decoded.floating; }
    if decoded.kind == AnyKindString || decoded.kind == AnyKindBinary {
        let bytes, bytes_ok = AnyAsStringOrBinary(value);
        if bytes_ok { return ToF(bytes); }
    }
    return 0.0;
}

fn ToS(value: Any&) -> u8[>..] {
    let decoded, valid = S::MsgpReadValue(value.msgpack, 0);
    if !valid || decoded.kind == AnyKindNil { return []; }
    if decoded.kind == AnyKindBool { return ToS(decoded.boolean); }
    if decoded.kind == AnyKindInt { return ToS(decoded.signed); }
    if decoded.kind == AnyKindUInt { return ToS(decoded.unsigned); }
    if decoded.kind == AnyKindFloat { return ToS(decoded.floating); }
    if decoded.kind == AnyKindString || decoded.kind == AnyKindBinary {
        let bytes, bytes_ok = AnyAsStringOrBinary(value);
        if bytes_ok { return str(bytes); }
    }
    if decoded.kind == AnyKindArray || decoded.kind == AnyKindMap {
        let json_text, json_ok = AnyToJson(value);
        if json_ok { return json_text; }
    }
    return [];
}

fn ToBool(value: Any&) -> bool {
    let decoded, valid = S::MsgpReadValue(value.msgpack, 0);
    if !valid || decoded.kind == AnyKindNil { return false; }
    if decoded.kind == AnyKindBool { return decoded.boolean; }
    if decoded.kind == AnyKindInt { return decoded.signed != 0; }
    if decoded.kind == AnyKindUInt { return decoded.unsigned != 0; }
    if decoded.kind == AnyKindFloat { return decoded.floating != 0.0; }
    if decoded.kind == AnyKindString || decoded.kind == AnyKindBinary {
        let bytes, bytes_ok = AnyAsStringOrBinary(value);
        if bytes_ok { return ToBool(bytes); }
    }
    return false;
}

fn AnyAsStringOrBinary(value: Any&) -> const u8[:], bool {
    let decoded, valid = S::MsgpReadValue(value.msgpack, 0);
    if !valid || (decoded.kind != AnyKindString && decoded.kind != AnyKindBinary) { return "", false; }
    return value.msgpack[decoded.bytes_start..decoded.bytes_start + decoded.bytes_len], true;
}

// AnyEnumNull and the scalar constructors keep common values in typed fields,
// avoiding MessagePack encoding and decoding for scalar-only operations.
fn AnyEnumInvalid() -> AnyEnum { return AnyEnum { .. }; }
fn AnyEnumNull() -> AnyEnum { return AnyEnum { kind: AnyTag.Null, .. }; }
fn AnyEnumBool(value: bool) -> AnyEnum { return AnyEnum { kind: AnyTag.Bool, bool_value: value, .. }; }
fn AnyEnumInt(value: i64) -> AnyEnum { return AnyEnum { kind: AnyTag.Int, int_value: value, .. }; }
fn AnyEnumUInt(value: u64) -> AnyEnum { return AnyEnum { kind: AnyTag.UInt, uint_value: value, .. }; }
fn AnyEnumFloat(value: f64) -> AnyEnum { return AnyEnum { kind: AnyTag.Float, float_value: value, .. }; }

fn AnyEnumString(value: const u8[:]) -> AnyEnum {
    var owned: u8[>..] = [];
    owned.append(value);
    return AnyEnum { kind: AnyTag.String, data: owned, .. };
}

fn AnyEnumBinary(value: const u8[:]) -> AnyEnum {
    var owned: u8[>..] = [];
    owned.append(value);
    return AnyEnum { kind: AnyTag.Binary, data: owned, .. };
}

fn AnyEnumIsValid(value: AnyEnum&) -> bool {
    if value.kind == AnyTag.Invalid { return false; }
    if value.kind != AnyTag.MessagePack { return true; }
    let end, valid = S::MsgpValueEnd(value.data, 0);
    return valid && end == value.data.len;
}

fn AnyEnumKind(value: AnyEnum&) -> i64 {
    if value.kind == AnyTag.Invalid { return AnyKindInvalid; }
    if value.kind == AnyTag.Null { return AnyKindNil; }
    if value.kind == AnyTag.Bool { return AnyKindBool; }
    if value.kind == AnyTag.Int { return AnyKindInt; }
    if value.kind == AnyTag.UInt { return AnyKindUInt; }
    if value.kind == AnyTag.Float { return AnyKindFloat; }
    if value.kind == AnyTag.String { return AnyKindString; }
    if value.kind == AnyTag.Binary { return AnyKindBinary; }
    if value.kind == AnyTag.MessagePack {
        if !AnyEnumIsValid(value) { return AnyKindInvalid; }
        let decoded, valid = S::MsgpReadValue(value.data, 0);
        if !valid { return AnyKindInvalid; }
        return decoded.kind;
    }
    return AnyKindInvalid;
}

fn AnyEnumIsNull(value: AnyEnum&) -> bool {
    return AnyEnumKind(value) == AnyKindNil;
}

// AnyEnumFromMsgp decodes MessagePack scalars into enum tags. Arrays, maps,
// and extensions remain opaque owned MessagePack values. Re-encoding a scalar
// may use its canonical marker; use Any for exact arbitrary scalar bytes.
fn AnyEnumFromMsgp(source: const u8[:]) -> AnyEnum, bool {
    let end, valid = S::MsgpValueEnd(source, 0);
    if !valid || end != source.len { return AnyEnum { .. }, false; }
    let decoded, decoded_ok = S::MsgpReadValue(source, 0);
    if !decoded_ok { return AnyEnum { .. }, false; }
    if decoded.kind == AnyKindNil { return AnyEnumNull(), true; }
    if decoded.kind == AnyKindBool { return AnyEnumBool(decoded.boolean), true; }
    if decoded.kind == AnyKindInt { return AnyEnumInt(decoded.signed), true; }
    if decoded.kind == AnyKindUInt { return AnyEnumUInt(decoded.unsigned), true; }
    if decoded.kind == AnyKindFloat {
        // Preserve float32's wire width and NaN payloads in the fallback arm.
        if source[0] == 0xCA || decoded.floating != decoded.floating {
            var encoded: u8[>..] = [];
            encoded.append(source);
            return AnyEnum { kind: AnyTag.MessagePack, data: encoded, .. }, true;
        }
        return AnyEnumFloat(decoded.floating), true;
    }
    if decoded.kind == AnyKindString {
        return AnyEnumString(source[decoded.bytes_start..decoded.bytes_start + decoded.bytes_len]), true;
    }
    if decoded.kind == AnyKindBinary {
        return AnyEnumBinary(source[decoded.bytes_start..decoded.bytes_start + decoded.bytes_len]), true;
    }
    var encoded: u8[>..] = [];
    encoded.append(source);
    return AnyEnum { kind: AnyTag.MessagePack, data: encoded, .. }, true;
}

// AnyEnumToMsgp returns canonical MessagePack for a scalar or copies the
// opaque MessagePack fallback.
fn AnyEnumToMsgp(value: AnyEnum&) -> u8[>..] {
    var encoded: u8[>..] = [];
    if value.kind == AnyTag.Invalid { return encoded; }
    if value.kind == AnyTag.MessagePack && !AnyEnumIsValid(value) { return encoded; }
    if value.kind == AnyTag.Null { S::MsgpAppendNil(encoded); }
    else if value.kind == AnyTag.Bool { S::MsgpAppendBool(encoded, value.bool_value); }
    else if value.kind == AnyTag.Int { S::MsgpAppendInt(encoded, value.int_value); }
    else if value.kind == AnyTag.UInt { S::MsgpAppendUInt(encoded, value.uint_value); }
    else if value.kind == AnyTag.Float { S::MsgpAppendFloat64(encoded, value.float_value); }
    else if value.kind == AnyTag.String { S::MsgpAppendString(encoded, value.data); }
    else if value.kind == AnyTag.Binary { S::MsgpAppendBinary(encoded, value.data); }
    else if value.kind == AnyTag.MessagePack { encoded.append(value.data); }
    return encoded;
}

fn AnyEnumAsBool(value: AnyEnum&) -> bool, bool {
    if value.kind == AnyTag.Bool { return value.bool_value, true; }
    if value.kind == AnyTag.MessagePack {
        let decoded, valid = S::MsgpReadValue(value.data, 0);
        if valid && decoded.next == value.data.len && decoded.kind == AnyKindBool {
            return decoded.boolean, true;
        }
    }
    return false, false;
}

fn AnyEnumAsInt(value: AnyEnum&) -> i64, bool {
    if value.kind == AnyTag.Int { return value.int_value, true; }
    if value.kind == AnyTag.UInt && value.uint_value <= 0x7FFFFFFFFFFFFFFF {
        return value.uint_value as! i64, true;
    }
    if value.kind == AnyTag.MessagePack {
        let decoded, valid = S::MsgpReadValue(value.data, 0);
        if !valid || decoded.next != value.data.len { return 0, false; }
        if decoded.kind == AnyKindInt { return decoded.signed, true; }
        if decoded.kind == AnyKindUInt && decoded.unsigned <= 0x7FFFFFFFFFFFFFFF {
            return decoded.unsigned as! i64, true;
        }
    }
    return 0, false;
}

fn AnyEnumAsUInt(value: AnyEnum&) -> u64, bool {
    if value.kind == AnyTag.UInt { return value.uint_value, true; }
    if value.kind == AnyTag.Int && value.int_value >= 0 { return value.int_value as! u64, true; }
    if value.kind == AnyTag.MessagePack {
        let decoded, valid = S::MsgpReadValue(value.data, 0);
        if !valid || decoded.next != value.data.len { return 0, false; }
        if decoded.kind == AnyKindUInt { return decoded.unsigned, true; }
        if decoded.kind == AnyKindInt && decoded.signed >= 0 { return decoded.signed as! u64, true; }
    }
    return 0, false;
}

fn AnyEnumAsFloat(value: AnyEnum&) -> f64, bool {
    if value.kind == AnyTag.Float { return value.float_value, true; }
    if value.kind == AnyTag.Int { return value.int_value, true; }
    if value.kind == AnyTag.UInt { return value.uint_value, true; }
    if value.kind == AnyTag.MessagePack {
        let decoded, valid = S::MsgpReadValue(value.data, 0);
        if !valid || decoded.next != value.data.len { return 0.0, false; }
        if decoded.kind == AnyKindFloat { return decoded.floating, true; }
        if decoded.kind == AnyKindInt { return decoded.signed, true; }
        if decoded.kind == AnyKindUInt { return decoded.unsigned, true; }
    }
    return 0.0, false;
}

fn AnyEnumAsString(value: AnyEnum&) -> const u8[:], bool {
    if value.kind == AnyTag.String { return value.data, true; }
    if value.kind == AnyTag.MessagePack {
        let decoded, valid = S::MsgpReadValue(value.data, 0);
        if valid && decoded.next == value.data.len && decoded.kind == AnyKindString {
            return value.data[decoded.bytes_start..decoded.bytes_start + decoded.bytes_len], true;
        }
    }
    return "", false;
}

fn AnyEnumAsBinary(value: AnyEnum&) -> const u8[:], bool {
    if value.kind == AnyTag.Binary { return value.data, true; }
    if value.kind == AnyTag.MessagePack {
        let decoded, valid = S::MsgpReadValue(value.data, 0);
        if valid && decoded.next == value.data.len && decoded.kind == AnyKindBinary {
            return value.data[decoded.bytes_start..decoded.bytes_start + decoded.bytes_len], true;
        }
    }
    return "", false;
}

fn any_enum_append_msgp(out: u8[>..]&, value: AnyEnum&) -> bool {
    if !AnyEnumIsValid(value) { return false; }
    if value.kind == AnyTag.Null { S::MsgpAppendNil(out); }
    else if value.kind == AnyTag.Bool { S::MsgpAppendBool(out, value.bool_value); }
    else if value.kind == AnyTag.Int { S::MsgpAppendInt(out, value.int_value); }
    else if value.kind == AnyTag.UInt { S::MsgpAppendUInt(out, value.uint_value); }
    else if value.kind == AnyTag.Float { S::MsgpAppendFloat64(out, value.float_value); }
    else if value.kind == AnyTag.String { S::MsgpAppendString(out, value.data); }
    else if value.kind == AnyTag.Binary { S::MsgpAppendBinary(out, value.data); }
    else if value.kind == AnyTag.MessagePack { out.append(value.data); }
    else { return false; }
    return true;
}

fn AnyEnumArrayBegin() -> AnyEnumArrayBuilder {
    return AnyEnumArrayBuilder { .. };
}

fn AnyEnumArrayAppend(builder: AnyEnumArrayBuilder&, value: AnyEnum&) -> bool {
    if !any_enum_append_msgp(builder.items, value) { return false; }
    builder.count++;
    return true;
}

fn AnyEnumArrayFinish(builder: AnyEnumArrayBuilder&) -> AnyEnum {
    var encoded: u8[>..] = [];
    S::MsgpAppendArrayHeader(encoded, builder.count);
    encoded.append(builder.items);
    return AnyEnum { kind: AnyTag.MessagePack, data: encoded, .. };
}

fn AnyEnumArrayLen(value: AnyEnum&) -> i64, bool {
    if value.kind != AnyTag.MessagePack || !AnyEnumIsValid(value) { return 0, false; }
    let decoded, valid = S::MsgpReadValue(value.data, 0);
    if !valid || decoded.next != value.data.len || decoded.kind != AnyKindArray { return 0, false; }
    return decoded.count, true;
}

fn AnyEnumArrayAt(value: AnyEnum&, index: i64) -> AnyEnum, bool {
    if value.kind != AnyTag.MessagePack { return AnyEnum { .. }, false; }
    let offset, valid = S::MsgpArrayItemOffset(value.data, 0, index);
    if !valid { return AnyEnum { .. }, false; }
    let end, end_valid = S::MsgpValueEnd(value.data, offset);
    if !end_valid { return AnyEnum { .. }, false; }
    return AnyEnumFromMsgp(value.data[offset..end]);
}

fn AnyEnumMapBegin() -> AnyEnumMapBuilder {
    return AnyEnumMapBuilder { .. };
}

fn AnyEnumMapAppend(builder: AnyEnumMapBuilder&, key: AnyEnum&, value: AnyEnum&) -> bool {
    if !AnyEnumIsValid(key) || !AnyEnumIsValid(value) { return false; }
    if !any_enum_append_msgp(builder.items, key) || !any_enum_append_msgp(builder.items, value) { return false; }
    builder.count++;
    return true;
}

fn AnyEnumMapAppendString(builder: AnyEnumMapBuilder&, key: const u8[:], value: AnyEnum&) -> bool {
    if !AnyEnumIsValid(value) { return false; }
    S::MsgpAppendString(builder.items, key);
    if !any_enum_append_msgp(builder.items, value) { return false; }
    builder.count++;
    return true;
}

fn AnyEnumMapAppendInt(builder: AnyEnumMapBuilder&, key: i64, value: AnyEnum&) -> bool {
    if !AnyEnumIsValid(value) { return false; }
    S::MsgpAppendInt(builder.items, key);
    if !any_enum_append_msgp(builder.items, value) { return false; }
    builder.count++;
    return true;
}

fn AnyEnumMapAppendUInt(builder: AnyEnumMapBuilder&, key: u64, value: AnyEnum&) -> bool {
    if !AnyEnumIsValid(value) { return false; }
    S::MsgpAppendUInt(builder.items, key);
    if !any_enum_append_msgp(builder.items, value) { return false; }
    builder.count++;
    return true;
}

fn AnyEnumMapFinish(builder: AnyEnumMapBuilder&) -> AnyEnum {
    var encoded: u8[>..] = [];
    S::MsgpAppendMapHeader(encoded, builder.count);
    encoded.append(builder.items);
    return AnyEnum { kind: AnyTag.MessagePack, data: encoded, .. };
}

fn AnyEnumMapLen(value: AnyEnum&) -> i64, bool {
    if value.kind != AnyTag.MessagePack || !AnyEnumIsValid(value) { return 0, false; }
    let decoded, valid = S::MsgpReadValue(value.data, 0);
    if !valid || decoded.next != value.data.len || decoded.kind != AnyKindMap { return 0, false; }
    return decoded.count, true;
}

fn AnyEnumMapGetString(value: AnyEnum&, key: const u8[:]) -> AnyEnum, bool {
    if value.kind != AnyTag.MessagePack { return AnyEnum { .. }, false; }
    let offset, found = S::MsgpMapValueOffset(value.data, 0, key);
    if !found { return AnyEnum { .. }, false; }
    let end, valid = S::MsgpValueEnd(value.data, offset);
    if !valid { return AnyEnum { .. }, false; }
    return AnyEnumFromMsgp(value.data[offset..end]);
}

fn AnyEnumMapGetInt(value: AnyEnum&, key: i64) -> AnyEnum, bool {
    if value.kind != AnyTag.MessagePack { return AnyEnum { .. }, false; }
    let offset, found = S::MsgpMapIntValueOffset(value.data, 0, key);
    if !found { return AnyEnum { .. }, false; }
    let end, valid = S::MsgpValueEnd(value.data, offset);
    if !valid { return AnyEnum { .. }, false; }
    return AnyEnumFromMsgp(value.data[offset..end]);
}

fn AnyEnumToJson(value: AnyEnum&) -> u8[>..], bool {
    if !AnyEnumIsValid(value) { return [], false; }
    let encoded = AnyEnumToMsgp(value);
    let baseline, valid = AnyFromMsgp(encoded);
    if !valid { return [], false; }
    return AnyToJson(baseline);
}

fn AnyEnumFromJson(source: const u8[:]) -> AnyEnum, bool {
    var tree = S::JsonTree { .. };
    if !S::JsonParseTree(tree, source) { return AnyEnum { .. }, false; }
    let encoded, encoded_ok = S::JsonTreeToMsgp(tree);
    if !encoded_ok { return AnyEnum { .. }, false; }
    return AnyEnumFromMsgp(encoded);
}

fn AnyEnumMapFromJson(source: const u8[:]) -> AnyEnum, bool {
    let value, valid = AnyEnumFromJson(source);
    if !valid || AnyEnumKind(value) != AnyKindMap { return AnyEnum { .. }, false; }
    return value, true;
}

fn AnyEnumMapFromMsgp(source: const u8[:]) -> AnyEnum, bool {
    let value, valid = AnyEnumFromMsgp(source);
    if !valid || AnyEnumKind(value) != AnyKindMap { return AnyEnum { .. }, false; }
    return value, true;
}

fn AnyEnumMapToJson(value: AnyEnum&) -> u8[>..], bool {
    if AnyEnumKind(value) != AnyKindMap { return [], false; }
    return AnyEnumToJson(value);
}

fn AnyEnumMapToMsgp(value: AnyEnum&) -> u8[>..] {
    var encoded: u8[>..] = [];
    if value.kind != AnyTag.MessagePack || !AnyEnumIsValid(value) { return encoded; }
    let decoded, valid = S::MsgpReadValue(value.data, 0);
    if !valid || decoded.kind != AnyKindMap { return encoded; }
    encoded.append(value.data);
    return encoded;
}

fn ToU(value: AnyEnum&) -> u64 {
    if value.kind == AnyTag.Bool { return if value.bool_value { 1 } else { 0 }; }
    if value.kind == AnyTag.Int { return ToU(value.int_value); }
    if value.kind == AnyTag.UInt { return value.uint_value; }
    if value.kind == AnyTag.Float { return ToU(value.float_value); }
    if value.kind == AnyTag.String || value.kind == AnyTag.Binary { return ToU(value.data); }
    if value.kind == AnyTag.MessagePack {
        let decoded, valid = S::MsgpReadValue(value.data, 0);
        if !valid { return 0; }
        if decoded.kind == AnyKindBool { return if decoded.boolean { 1 } else { 0 }; }
        if decoded.kind == AnyKindInt { return ToU(decoded.signed); }
        if decoded.kind == AnyKindUInt { return decoded.unsigned; }
        if decoded.kind == AnyKindFloat { return ToU(decoded.floating); }
        if decoded.kind == AnyKindString || decoded.kind == AnyKindBinary {
            return ToU(value.data[decoded.bytes_start..decoded.bytes_start + decoded.bytes_len]);
        }
    }
    return 0;
}

fn ToByte(value: AnyEnum&) -> u8 {
    if value.kind == AnyTag.Bool { return if value.bool_value { 1 } else { 0 }; }
    if value.kind == AnyTag.Int { return ToByte(value.int_value); }
    if value.kind == AnyTag.UInt { return ToByte(value.uint_value); }
    if value.kind == AnyTag.Float { return ToByte(value.float_value); }
    if value.kind == AnyTag.String || value.kind == AnyTag.Binary { return ToByte(value.data); }
    if value.kind == AnyTag.MessagePack {
        let decoded, valid = S::MsgpReadValue(value.data, 0);
        if !valid { return 0; }
        if decoded.kind == AnyKindBool { return if decoded.boolean { 1 } else { 0 }; }
        if decoded.kind == AnyKindInt { return ToByte(decoded.signed); }
        if decoded.kind == AnyKindUInt { return ToByte(decoded.unsigned); }
        if decoded.kind == AnyKindFloat { return ToByte(decoded.floating); }
        if decoded.kind == AnyKindString || decoded.kind == AnyKindBinary {
            return ToByte(value.data[decoded.bytes_start..decoded.bytes_start + decoded.bytes_len]);
        }
    }
    return 0;
}

fn ToI(value: AnyEnum&) -> i64 {
    if value.kind == AnyTag.Bool { return if value.bool_value { 1 } else { 0 }; }
    if value.kind == AnyTag.Int { return value.int_value; }
    if value.kind == AnyTag.UInt { return value.uint_value as! i64; }
    if value.kind == AnyTag.Float { return ToI(value.float_value); }
    if value.kind == AnyTag.String || value.kind == AnyTag.Binary { return ToI(value.data); }
    if value.kind == AnyTag.MessagePack {
        let decoded, valid = S::MsgpReadValue(value.data, 0);
        if !valid { return 0; }
        if decoded.kind == AnyKindBool { return if decoded.boolean { 1 } else { 0 }; }
        if decoded.kind == AnyKindInt { return decoded.signed; }
        if decoded.kind == AnyKindUInt { return decoded.unsigned as! i64; }
        if decoded.kind == AnyKindFloat { return ToI(decoded.floating); }
        if decoded.kind == AnyKindString || decoded.kind == AnyKindBinary {
            return ToI(value.data[decoded.bytes_start..decoded.bytes_start + decoded.bytes_len]);
        }
    }
    return 0;
}

fn ToF(value: AnyEnum&) -> f64 {
    if value.kind == AnyTag.Bool { return if value.bool_value { 1.0 } else { 0.0 }; }
    if value.kind == AnyTag.Int { return value.int_value; }
    if value.kind == AnyTag.UInt { return value.uint_value; }
    if value.kind == AnyTag.Float { return value.float_value; }
    if value.kind == AnyTag.String || value.kind == AnyTag.Binary { return ToF(value.data); }
    if value.kind == AnyTag.MessagePack {
        let decoded, valid = S::MsgpReadValue(value.data, 0);
        if !valid { return 0.0; }
        if decoded.kind == AnyKindBool { return if decoded.boolean { 1.0 } else { 0.0 }; }
        if decoded.kind == AnyKindInt { return decoded.signed; }
        if decoded.kind == AnyKindUInt { return decoded.unsigned; }
        if decoded.kind == AnyKindFloat { return decoded.floating; }
        if decoded.kind == AnyKindString || decoded.kind == AnyKindBinary {
            return ToF(value.data[decoded.bytes_start..decoded.bytes_start + decoded.bytes_len]);
        }
    }
    return 0.0;
}

fn ToS(value: AnyEnum&) -> u8[>..] {
    if value.kind == AnyTag.Null || value.kind == AnyTag.Invalid { return []; }
    if value.kind == AnyTag.Bool { return ToS(value.bool_value); }
    if value.kind == AnyTag.Int { return ToS(value.int_value); }
    if value.kind == AnyTag.UInt { return ToS(value.uint_value); }
    if value.kind == AnyTag.Float { return ToS(value.float_value); }
    if value.kind == AnyTag.String || value.kind == AnyTag.Binary { return str(value.data); }
    if value.kind == AnyTag.MessagePack {
        let decoded, valid = S::MsgpReadValue(value.data, 0);
        if !valid { return []; }
        if decoded.kind == AnyKindNil { return []; }
        if decoded.kind == AnyKindBool { return ToS(decoded.boolean); }
        if decoded.kind == AnyKindInt { return ToS(decoded.signed); }
        if decoded.kind == AnyKindUInt { return ToS(decoded.unsigned); }
        if decoded.kind == AnyKindFloat { return ToS(decoded.floating); }
        if decoded.kind == AnyKindString || decoded.kind == AnyKindBinary {
            return str(value.data[decoded.bytes_start..decoded.bytes_start + decoded.bytes_len]);
        }
        if decoded.kind == AnyKindArray || decoded.kind == AnyKindMap {
            let baseline, baseline_ok = AnyFromMsgp(value.data);
            if baseline_ok { return ToS(baseline); }
        }
    }
    return [];
}

fn ToBool(value: AnyEnum&) -> bool {
    if value.kind == AnyTag.Bool { return value.bool_value; }
    if value.kind == AnyTag.Int { return value.int_value != 0; }
    if value.kind == AnyTag.UInt { return value.uint_value != 0; }
    if value.kind == AnyTag.Float { return value.float_value != 0.0; }
    if value.kind == AnyTag.String || value.kind == AnyTag.Binary { return ToBool(value.data); }
    if value.kind == AnyTag.MessagePack {
        let decoded, valid = S::MsgpReadValue(value.data, 0);
        if !valid || decoded.kind == AnyKindNil { return false; }
        if decoded.kind == AnyKindBool { return decoded.boolean; }
        if decoded.kind == AnyKindInt { return decoded.signed != 0; }
        if decoded.kind == AnyKindUInt { return decoded.unsigned != 0; }
        if decoded.kind == AnyKindFloat { return decoded.floating != 0.0; }
        if decoded.kind == AnyKindString || decoded.kind == AnyKindBinary {
            return ToBool(value.data[decoded.bytes_start..decoded.bytes_start + decoded.bytes_len]);
        }
    }
    return false;
}

fn ToMsgp(value: AnyEnum&) -> u8[>..] { return AnyEnumToMsgp(value); }

fn ToJson(value: AnyEnum&) -> u8[>..] {
    let encoded, valid = AnyEnumToJson(value);
    if !valid { return []; }
    return encoded;
}
