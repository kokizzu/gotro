import std;
import A from "../A";
import B from "../B";
import dictionary;
import F from "../F";
import I from "../I";
import S from "../S";
import base64;
import json;

namespace X;

type AnyArray = A::X;

// Timestamp is a UTC instant with nanosecond precision. Its zero value matches
// Go's time.Time{}; Go location names and monotonic clock data are not retained.
struct Timestamp {
    UnixSeconds: i64 = -62135596800,
    Nanoseconds: i64 = 0,
}

fn ToU(value: u64) -> u64 { return value; }
fn ToU(value: i64) -> u64 { return value as! u64; }
fn ToU(value: i8) -> u64 { return value as! u64; }
fn ToU(value: i16) -> u64 { return value as! u64; }
fn ToU(value: i32) -> u64 { return value as! u64; }
fn ToU(value: u8) -> u64 { return value; }
fn ToU(value: u16) -> u64 { return value; }
fn ToU(value: u32) -> u64 { return value; }
fn ToU(value: f64) -> u64 { return value as! u64; }
fn ToU(value: f32) -> u64 { return value as! u64; }
fn ToU(value: bool) -> u64 { if value { return 1; } return 0; }
fn ToU(value: u8[:]) -> u64 {
    let text = S::Trim(value);
    if text.len == 0 { return 0; }
    let integer, integer_ok = parse_uint(text, 10);
    if integer_ok { return integer; }
    var has_decimal_or_exponent = false;
    for byte in text {
        if byte == '.' || byte == 'e' || byte == 'E' {
            has_decimal_or_exponent = true;
            break;
        }
    }
    if !has_decimal_or_exponent { return 0; }
    let decimal, decimal_ok = S::AsF(text);
    if decimal_ok { return decimal as! u64; }
    return 0;
}

fn ToByte(value: u8) -> u8 { return value; }
fn ToByte(value: i8) -> u8 { return value as! u8; }
fn ToByte(value: i16) -> u8 { return value as! u8; }
fn ToByte(value: i32) -> u8 { return value as! u8; }
fn ToByte(value: u16) -> u8 { return value as! u8; }
fn ToByte(value: u32) -> u8 { return value as! u8; }
fn ToByte(value: i64) -> u8 { return value as! u8; }
fn ToByte(value: u64) -> u8 { return value as! u8; }
fn ToByte(value: f64) -> u8 { return value as! u8; }
fn ToByte(value: f32) -> u8 { return value as! u8; }
fn ToByte(value: bool) -> u8 { if value { return 1; } return 0; }
fn ToByte(value: u8[:]) -> u8 {
    let integer, integer_ok = parse_int(value, 10);
    if integer_ok { return integer as! u8; }
    let decimal, decimal_ok = S::AsF(value);
    if decimal_ok { return decimal as! u8; }
    return 0;
}

fn ToI(value: i64) -> i64 { return value; }
fn ToI(value: i8) -> i64 { return value; }
fn ToI(value: i16) -> i64 { return value; }
fn ToI(value: i32) -> i64 { return value; }
fn ToI(value: u8) -> i64 { return value; }
fn ToI(value: u16) -> i64 { return value; }
fn ToI(value: u32) -> i64 { return value; }
fn ToI(value: u64) -> i64 { return value as! i64; }
fn ToI(value: f64) -> i64 { return value as! i64; }
fn ToI(value: f32) -> i64 { return value as! i64; }
fn ToI(value: bool) -> i64 { if value { return 1; } return 0; }
fn ToI(value: u8[:]) -> i64 {
    let integer, integer_ok = parse_int(value, 10);
    if integer_ok { return integer; }
    let decimal, decimal_ok = S::AsF(value);
    if decimal_ok { return decimal as! i64; }
    return 0;
}

fn ToF(value: f64) -> f64 { return value; }
fn ToF(value: i8) -> f64 { return value; }
fn ToF(value: i16) -> f64 { return value; }
fn ToF(value: i32) -> f64 { return value; }
fn ToF(value: u8) -> f64 { return value; }
fn ToF(value: u16) -> f64 { return value; }
fn ToF(value: u32) -> f64 { return value; }
fn ToF(value: i64) -> f64 { return value; }
fn ToF(value: u64) -> f64 { return value; }
fn ToF(value: f32) -> f64 { return value; }
fn ToF(value: bool) -> f64 { if value { return 1.0; } return 0.0; }
fn ToF(value: u8[:]) -> f64 {
    let parsed, ok = S::AsF(value);
    if ok { return parsed; }
    return 0.0;
}

fn ToS(value: u8[:]) -> u8[>..] { return str(value); }
fn ToS(value: i8) -> u8[>..] { return I::ToS(value); }
fn ToS(value: i16) -> u8[>..] { return I::ToS(value); }
fn ToS(value: i32) -> u8[>..] { return I::ToS(value); }
fn ToS(value: u8) -> u8[>..] { return I::UToS(value); }
fn ToS(value: u16) -> u8[>..] { return I::UToS(value); }
fn ToS(value: u32) -> u8[>..] { return I::UToS(value); }
fn ToS(value: i64) -> u8[>..] { return I::ToS(value); }
fn ToS(value: u64) -> u8[>..] { return I::UToS(value); }
fn ToS(value: f32) -> u8[>..] { return F::ToS(value); }
fn ToS(value: f64) -> u8[>..] { return F::ToS(value); }
fn ToS(value: bool) -> u8[>..] { return B::ToS(value); }

fn ToBool(value: bool) -> bool { return value; }
fn ToBool(value: i8) -> bool { return value != 0; }
fn ToBool(value: i16) -> bool { return value != 0; }
fn ToBool(value: i32) -> bool { return value != 0; }
fn ToBool(value: u8) -> bool { return value != 0; }
fn ToBool(value: u16) -> bool { return value != 0; }
fn ToBool(value: u32) -> bool { return value != 0; }
fn ToBool(value: i64) -> bool { return value != 0; }
fn ToBool(value: u64) -> bool { return value != 0; }
fn ToBool(value: f64) -> bool { return value != 0.0; }
fn ToBool(value: f32) -> bool { return value != 0.0; }
fn ToBool(value: u8[:]) -> bool {
    let text = S::ToLower(S::Trim(value));
    return !(text.len == 0 || text == "0" || text == "f" || text == "false" || text == "no" || text == "n");
}

fn ToJson(value: u8[:]) -> u8[>..] {
    return A::JsonString(value);
}

fn ToJson(value: i64) -> u8[>..] {
    var result: u8[>..] = [];
    json::format_int(result, value);
    return result;
}

fn ToJson(value: i8) -> u8[>..] { return I::ToS(value); }
fn ToJson(value: i16) -> u8[>..] { return I::ToS(value); }
fn ToJson(value: i32) -> u8[>..] { return I::ToS(value); }

fn ToJson(value: u8) -> u8[>..] { return I::UToS(value); }
fn ToJson(value: u16) -> u8[>..] { return I::UToS(value); }
fn ToJson(value: u32) -> u8[>..] { return I::UToS(value); }

fn ToJson(value: u64) -> u8[>..] {
    return I::UToS(value);
}

fn ToJson(value: f32) -> u8[>..] {
    var dynamic_value = AnyFloat32(value);
    let result, valid = AnyToJson(dynamic_value);
    if !valid { return []; }
    return result;
}

fn ToJson(value: f64) -> u8[>..] {
    return A::JsonFloat(value);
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

const AnyKindNil:        i64 = 0;
const AnyKindBool:       i64 = 1;
const AnyKindInt:        i64 = 2;
const AnyKindUInt:       i64 = 3;
const AnyKindFloat:      i64 = 4;
const AnyKindString:     i64 = 5;
const AnyKindBinary:     i64 = 6;
const AnyKindArray:      i64 = 7;
const AnyKindMap:        i64 = 8;
const AnyKindExtension:  i64 = 9;
const AnyKindJsonNumber: i64 = 10;
const AnyKindInvalid:    i64 = -1;

// Exact JSON number lexemes use a private MessagePack extension marker so
// decimal and arbitrary-width integer tokens can survive dynamic decoding.
const AnyJsonNumberExtension: i8 = -2;

fn x_any_json_number_text_valid(value: const u8[:]) -> bool {
    if value.len == 0 { return false; }
    var cursor: i64 = 0;
    if value[cursor] == '-' {
        cursor++;
        if cursor >= value.len { return false; }
    }
    if value[cursor] == '0' {
        cursor++;
        if cursor < value.len && value[cursor] >= '0' && value[cursor] <= '9' { return false; }
    } else {
        if value[cursor] < '1' || value[cursor] > '9' { return false; }
        while cursor < value.len && value[cursor] >= '0' && value[cursor] <= '9' { cursor++; }
    }
    if cursor < value.len && value[cursor] == '.' {
        cursor++;
        let fraction_start = cursor;
        while cursor < value.len && value[cursor] >= '0' && value[cursor] <= '9' { cursor++; }
        if cursor == fraction_start { return false; }
    }
    if cursor < value.len && (value[cursor] == 'e' || value[cursor] == 'E') {
        cursor++;
        if cursor < value.len && (value[cursor] == '+' || value[cursor] == '-') { cursor++; }
        let exponent_start = cursor;
        while cursor < value.len && value[cursor] >= '0' && value[cursor] <= '9' { cursor++; }
        if cursor == exponent_start { return false; }
    }
    return cursor == value.len;
}

// Any stores common integer and boolean values in one scalar field. Arrays,
// maps, extensions, Float32 values, and NaNs use an owned MessagePack fallback.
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

struct Any {
    kind:         AnyTag  = AnyTag.Invalid,
    scalar_value: u64     = 0,
    float_value:  f64     = 0.0,
    data:         u8[>..] = [],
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

struct AnyIntegerMapBuilder {
    count: i64     = 0,
    items: u8[>..] = [],
}

// AnyNull and the scalar constructors avoid MessagePack work for scalar-only
// operations. Signed integers use the same 64-bit slot as unsigned integers;
// casting back preserves their two's-complement representation.
fn AnyInvalid() -> Any { return Any { .. }; }
fn AnyNull() -> Any { return Any { kind: AnyTag.Null, .. }; }
fn AnyBool(value: bool) -> Any { return Any { kind: AnyTag.Bool, scalar_value: if value { 1 } else { 0 }, .. }; }
fn AnyInt(value: i64) -> Any { return Any { kind: AnyTag.Int, scalar_value: value as! u64, .. }; }
fn AnyUInt(value: u64) -> Any { return Any { kind: AnyTag.UInt, scalar_value: value, .. }; }
fn AnyFloat(value: f64) -> Any { return Any { kind: AnyTag.Float, float_value: value, .. }; }

// AnyFloat32 retains Go's float32 MessagePack width instead of promoting it.
fn AnyFloat32(value: f32) -> Any {
    var encoded: u8[>..] = [];
    S::MsgpAppendFloat32(encoded, value);
    return Any { kind: AnyTag.MessagePack, data: encoded, .. };
}

fn AnyString(value: const u8[:]) -> Any {
    var owned: u8[>..] = [];
    owned.append(value);
    return Any { kind: AnyTag.String, data: owned, .. };
}

fn AnyBinary(value: const u8[:]) -> Any {
    var owned: u8[>..] = [];
    owned.append(value);
    return Any { kind: AnyTag.Binary, data: owned, .. };
}

fn AnyExtension(extension_type: i8, value: const u8[:]) -> Any {
    var encoded: u8[>..] = [];
    S::MsgpAppendExtension(encoded, extension_type, value);
    let extension, valid = AnyFromMsgp(encoded);
    if !valid { return Any { .. }; }
    return extension;
}

// AnyTimestamp stores a timestamp using the standard MessagePack extension -1.
// Invalid nanoseconds return an invalid Any value.
fn AnyTimestamp(value: Timestamp) -> Any {
    if value.Nanoseconds < 0 || value.Nanoseconds >= 1000000000 { return AnyInvalid(); }
    var payload: u8[>..] = [];
    if value.Nanoseconds == 0 && value.UnixSeconds >= 0 && value.UnixSeconds <= 0xFFFFFFFF {
        binary::write_u32be(payload, value.UnixSeconds as! u32);
    } else if value.UnixSeconds >= 0 && value.UnixSeconds <= 0x3FFFFFFFF {
        let packed = ((value.Nanoseconds as! u64) << 34) | (value.UnixSeconds as! u64);
        binary::write_u64be(payload, packed);
    } else {
        binary::write_u32be(payload, value.Nanoseconds as! u32);
        binary::write_i64be(payload, value.UnixSeconds);
    }
    return AnyExtension(-1, payload);
}

fn AnyIsValid(value: Any&) -> bool {
    if value.kind == AnyTag.Invalid { return false; }
    if value.kind != AnyTag.MessagePack { return true; }
    let end, valid = S::MsgpValueEnd(value.data, 0);
    return valid && end == value.data.len;
}

// AnyIsFloat32 reports whether an Any retains MessagePack Float32 width.
// AnyKind intentionally reports both Float32 and Float64 as AnyKindFloat.
fn AnyIsFloat32(value: Any&) -> bool {
    if value.kind != AnyTag.MessagePack || value.data.len == 0 || value.data[0] != 0xCA { return false; }
    let decoded, valid = S::MsgpReadValue(value.data, 0);
    return valid && decoded.kind == AnyKindFloat && decoded.next == value.data.len;
}

fn AnyKind(value: Any&) -> i64 {
    if value.kind == AnyTag.Invalid { return AnyKindInvalid; }
    if value.kind == AnyTag.Null { return AnyKindNil; }
    if value.kind == AnyTag.Bool { return AnyKindBool; }
    if value.kind == AnyTag.Int { return AnyKindInt; }
    if value.kind == AnyTag.UInt { return AnyKindUInt; }
    if value.kind == AnyTag.Float { return AnyKindFloat; }
    if value.kind == AnyTag.String { return AnyKindString; }
    if value.kind == AnyTag.Binary { return AnyKindBinary; }
    if value.kind == AnyTag.MessagePack {
        if !AnyIsValid(value) { return AnyKindInvalid; }
        let decoded, valid = S::MsgpReadValue(value.data, 0);
        if !valid { return AnyKindInvalid; }
        if decoded.kind == AnyKindExtension && decoded.extension_type == AnyJsonNumberExtension {
            let text = value.data[decoded.bytes_start..decoded.bytes_start + decoded.bytes_len];
            if x_any_json_number_text_valid(text) { return AnyKindJsonNumber; }
            return AnyKindInvalid;
        }
        return decoded.kind;
    }
    return AnyKindInvalid;
}

// AnyIntegerBits reports the decoded or stored integer width, or zero for
// values that are not signed or unsigned integers.
fn AnyIntegerBits(value: Any&) -> i64 {
    let kind = AnyKind(value);
    if kind != AnyKindInt && kind != AnyKindUInt { return 0; }
    if value.kind == AnyTag.Int || value.kind == AnyTag.UInt { return 64; }
    if value.kind != AnyTag.MessagePack || value.data.len == 0 { return 0; }
    let code = value.data[0];
    if code == 0xCC || code == 0xD0 { return 8; }
    if code == 0xCD || code == 0xD1 { return 16; }
    if code == 0xCE || code == 0xD2 { return 32; }
    if code == 0xCF || code == 0xD3 { return 64; }
    return 0;
}

fn AnyIsNull(value: Any&) -> bool {
    return AnyKind(value) == AnyKindNil;
}

// AnyFromMsgp decodes the first MessagePack value and ignores trailing bytes,
// like Go's msgpack.Unmarshal. Integer widths smaller than 64 bits and compound
// values remain owned MessagePack data; Float32 and NaN wire values are kept.
fn AnyFromMsgp(source: const u8[:]) -> Any, bool {
    let end, valid = S::MsgpValueEnd(source, 0);
    if !valid { return Any { .. }, false; }
    if source[0] <= 0x7F || source[0] >= 0xE0 {
        var encoded: u8[>..] = [];
        encoded.push(0xD0);
        encoded.push(source[0]);
        return Any { kind: AnyTag.MessagePack, data: encoded, .. }, true;
    }
    let decoded, decoded_ok = S::MsgpReadValue(source, 0);
    if !decoded_ok { return Any { .. }, false; }
    if decoded.kind == AnyKindNil { return AnyNull(), true; }
    if decoded.kind == AnyKindBool { return AnyBool(decoded.boolean), true; }
    if decoded.kind == AnyKindInt {
        if source[0] == 0xD3 { return AnyInt(decoded.signed), true; }
        var encoded: u8[>..] = [];
        encoded.append(source[0..end]);
        return Any { kind: AnyTag.MessagePack, data: encoded, .. }, true;
    }
    if decoded.kind == AnyKindUInt {
        if source[0] == 0xCF { return AnyUInt(decoded.unsigned), true; }
        var encoded: u8[>..] = [];
        encoded.append(source[0..end]);
        return Any { kind: AnyTag.MessagePack, data: encoded, .. }, true;
    }
    if decoded.kind == AnyKindFloat {
        // Preserve float32's wire width and NaN payloads in the fallback arm.
        if source[0] == 0xCA || decoded.floating != decoded.floating {
            var encoded: u8[>..] = [];
            encoded.append(source[0..end]);
            return Any { kind: AnyTag.MessagePack, data: encoded, .. }, true;
        }
        return AnyFloat(decoded.floating), true;
    }
    if decoded.kind == AnyKindString {
        return AnyString(source[decoded.bytes_start..decoded.bytes_start + decoded.bytes_len]), true;
    }
    if decoded.kind == AnyKindBinary {
        return AnyBinary(source[decoded.bytes_start..decoded.bytes_start + decoded.bytes_len]), true;
    }
    var encoded: u8[>..] = [];
    encoded.append(source[0..end]);
    return Any { kind: AnyTag.MessagePack, data: encoded, .. }, true;
}

// AnyJsonNumber stores one valid JSON number without rounding or limiting its
// width. Exact JSON object/array parsing uses the same tagged representation.
fn AnyJsonNumber(text: const u8[:]) -> Any, bool {
    if !x_any_json_number_text_valid(text) { return Any { .. }, false; }
    var encoded: u8[>..] = [];
    S::MsgpAppendExtension(encoded, AnyJsonNumberExtension, text);
    return AnyFromMsgp(encoded);
}

// AnyFromMsgpTree converts one borrowed tree node to an owned dynamic value.
// The returned Any does not depend on the tree or its source buffer.
fn AnyFromMsgpTree(tree: S::MsgpTree&, node_index: i64) -> Any, bool {
    let encoded, valid = S::MsgpTreeEncodedValue(tree, node_index);
    if !valid { return Any { .. }, false; }
    return AnyFromMsgp(encoded);
}

// AnyToMsgp returns Go-compatible MessagePack for scalar 64-bit integers and
// copies the opaque MessagePack fallback.
fn any_msgp_append_int64(out: u8[>..]&, value: i64) {
    out.push(0xD3);
    binary::write_i64be(out, value);
}

fn any_msgp_append_uint64(out: u8[>..]&, value: u64) {
    out.push(0xCF);
    binary::write_u64be(out, value);
}

fn AnyToMsgp(value: Any&) -> u8[>..] {
    var encoded: u8[>..] = [];
    if value.kind == AnyTag.Invalid { return encoded; }
    if value.kind == AnyTag.MessagePack && !AnyIsValid(value) { return encoded; }
    if value.kind == AnyTag.Null { S::MsgpAppendNil(encoded); }
    else if value.kind == AnyTag.Bool { S::MsgpAppendBool(encoded, value.scalar_value != 0); }
    else if value.kind == AnyTag.Int { any_msgp_append_int64(encoded, value.scalar_value as! i64); }
    else if value.kind == AnyTag.UInt { any_msgp_append_uint64(encoded, value.scalar_value); }
    else if value.kind == AnyTag.Float { S::MsgpAppendFloat64(encoded, value.float_value); }
    else if value.kind == AnyTag.String { S::MsgpAppendString(encoded, value.data); }
    else if value.kind == AnyTag.Binary { S::MsgpAppendBinary(encoded, value.data); }
    else if value.kind == AnyTag.MessagePack { encoded.append(value.data); }
    return encoded;
}

fn AnyMessagePack(value: Any&) -> u8[>..] { return AnyToMsgp(value); }

fn x_msgp_read_i64(source: const u8[:]) -> i64, bool {
    let value, valid = S::MsgpReadValue(source, 0);
    if !valid { return 0, false; }
    if value.kind == S::MSGP_NIL { return 0, true; }
    if value.kind == S::MSGP_INT { return value.signed, true; }
    if value.kind == S::MSGP_UINT { return value.unsigned as! i64, true; }
    return 0, false;
}

fn x_msgp_read_u64(source: const u8[:]) -> u64, bool {
    let value, valid = S::MsgpReadValue(source, 0);
    if !valid { return 0, false; }
    if value.kind == S::MSGP_NIL { return 0, true; }
    if value.kind == S::MSGP_UINT { return value.unsigned, true; }
    if value.kind == S::MSGP_INT { return value.signed as! u64, true; }
    return 0, false;
}

fn x_msgp_read_f64(source: const u8[:]) -> f64, bool {
    let value, valid = S::MsgpReadValue(source, 0);
    if !valid { return 0.0, false; }
    if value.kind == S::MSGP_NIL { return 0.0, true; }
    if value.kind == S::MSGP_FLOAT { return value.floating, true; }
    if value.kind == S::MSGP_INT { return value.signed, true; }
    if value.kind == S::MSGP_UINT { return value.unsigned, true; }
    return 0.0, false;
}

fn FromMsgp(source: const u8[:], destination: bool&) -> bool {
    let value, valid = S::MsgpReadValue(source, 0);
    if !valid { destination = false; return false; }
    if value.kind == S::MSGP_NIL { destination = false; return true; }
    if value.kind != S::MSGP_BOOL { destination = false; return false; }
    destination = value.boolean;
    return true;
}

fn FromMsgp(source: const u8[:], destination: i8&) -> bool {
    let value, valid = x_msgp_read_i64(source);
    if !valid { destination = 0; return false; }
    destination = value as! i8;
    return true;
}

fn FromMsgp(source: const u8[:], destination: i16&) -> bool {
    let value, valid = x_msgp_read_i64(source);
    if !valid { destination = 0; return false; }
    destination = value as! i16;
    return true;
}

fn FromMsgp(source: const u8[:], destination: i32&) -> bool {
    let value, valid = x_msgp_read_i64(source);
    if !valid { destination = 0; return false; }
    destination = value as! i32;
    return true;
}

fn FromMsgp(source: const u8[:], destination: i64&) -> bool {
    let value, valid = x_msgp_read_i64(source);
    if !valid { destination = 0; return false; }
    destination = value;
    return true;
}

fn FromMsgp(source: const u8[:], destination: u8&) -> bool {
    let value, valid = x_msgp_read_u64(source);
    if !valid { destination = 0; return false; }
    destination = value as! u8;
    return true;
}

fn FromMsgp(source: const u8[:], destination: u16&) -> bool {
    let value, valid = x_msgp_read_u64(source);
    if !valid { destination = 0; return false; }
    destination = value as! u16;
    return true;
}

fn FromMsgp(source: const u8[:], destination: u32&) -> bool {
    let value, valid = x_msgp_read_u64(source);
    if !valid { destination = 0; return false; }
    destination = value as! u32;
    return true;
}

fn FromMsgp(source: const u8[:], destination: u64&) -> bool {
    let value, valid = x_msgp_read_u64(source);
    if !valid { destination = 0; return false; }
    destination = value;
    return true;
}

fn FromMsgp(source: const u8[:], destination: f32&) -> bool {
    let value, valid = x_msgp_read_f64(source);
    if !valid { destination = 0.0; return false; }
    destination = value as! f32;
    return true;
}

fn FromMsgp(source: const u8[:], destination: f64&) -> bool {
    let value, valid = x_msgp_read_f64(source);
    if !valid { destination = 0.0; return false; }
    destination = value;
    return true;
}

fn x_msgp_decode_dictionary_scalar_item<T>(source: const u8[:], type_hint: T) -> T, bool {
    let value, valid = S::MsgpReadValue(source, 0);
    if !valid { return default<T>(), false; }
    if value.kind == S::MSGP_NIL { return default<T>(), true; }
    var destination = default<T>();
    let decoded = FromMsgp(source, destination);
    return destination, decoded;
}

fn x_msgp_decode_dictionary_item(source: const u8[:], type_hint: bool) -> bool, bool { return x_msgp_decode_dictionary_scalar_item(source, type_hint); }
fn x_msgp_decode_dictionary_item(source: const u8[:], type_hint: i8) -> i8, bool { return x_msgp_decode_dictionary_scalar_item(source, type_hint); }
fn x_msgp_decode_dictionary_item(source: const u8[:], type_hint: i16) -> i16, bool { return x_msgp_decode_dictionary_scalar_item(source, type_hint); }
fn x_msgp_decode_dictionary_item(source: const u8[:], type_hint: i32) -> i32, bool { return x_msgp_decode_dictionary_scalar_item(source, type_hint); }
fn x_msgp_decode_dictionary_item(source: const u8[:], type_hint: i64) -> i64, bool { return x_msgp_decode_dictionary_scalar_item(source, type_hint); }
fn x_msgp_decode_dictionary_item(source: const u8[:], type_hint: u8) -> u8, bool { return x_msgp_decode_dictionary_scalar_item(source, type_hint); }
fn x_msgp_decode_dictionary_item(source: const u8[:], type_hint: u16) -> u16, bool { return x_msgp_decode_dictionary_scalar_item(source, type_hint); }
fn x_msgp_decode_dictionary_item(source: const u8[:], type_hint: u32) -> u32, bool { return x_msgp_decode_dictionary_scalar_item(source, type_hint); }
fn x_msgp_decode_dictionary_item(source: const u8[:], type_hint: u64) -> u64, bool { return x_msgp_decode_dictionary_scalar_item(source, type_hint); }
fn x_msgp_decode_dictionary_item(source: const u8[:], type_hint: f32) -> f32, bool { return x_msgp_decode_dictionary_scalar_item(source, type_hint); }
fn x_msgp_decode_dictionary_item(source: const u8[:], type_hint: f64) -> f64, bool { return x_msgp_decode_dictionary_scalar_item(source, type_hint); }
fn x_msgp_decode_dictionary_item(source: const u8[:], type_hint: Any) -> Any, bool { return AnyFromMsgp(source); }

recursive fn x_msgp_decode_dictionary_item<T, i64 N>(source: const u8[:], type_hint: T[N]) -> T[N], bool {
    let value, valid = S::MsgpReadValue(source, 0);
    if !valid { return default<T[N]>(), false; }
    if value.kind == S::MSGP_NIL { return default<T[N]>(), true; }
    let count, cursor_start, header_valid = S::MsgpArrayHeaderAt(source, 0);
    if !header_valid { return default<T[N]>(), false; }
    var decoded_values = default<T[N]>();
    var cursor = cursor_start;
    for index in count {
        let item_value, item_valid = S::MsgpReadValue(source, cursor);
        if !item_valid { return default<T[N]>(), false; }
        if index < N {
            let item, item_decoded = x_msgp_decode_dictionary_item(source[cursor..item_value.next], default<T>());
            if !item_decoded { return default<T[N]>(), false; }
            decoded_values[index] = item;
        }
        cursor = item_value.next;
    }
    return decoded_values, true;
}

fn x_msgp_decode_dictionary_item(source: const u8[:], type_hint: const u8[:]) -> const u8[:], bool {
    let value, valid = S::MsgpReadValue(source, 0);
    if !valid { return "", false; }
    if value.kind == S::MSGP_NIL { return "", true; }
    if value.kind != S::MSGP_STRING && value.kind != S::MSGP_BINARY { return "", false; }
    let start = value.bytes_start;
    let end = start + value.bytes_len;
    if start < 0 || end > source.len { return "", false; }
    return source[start..end], true;
}

fn x_from_msgp_typed_dictionary<K, V>(source: const u8[:], destination: dictionary<K, V>&) -> bool {
    if source.len == 0 { return false; }
    if source[0] == 0xC0 { destination.clear(); return true; }
    let count, cursor_start, header_valid = S::MsgpMapHeaderAt(source, 0);
    if !header_valid { return false; }
    var cursor = cursor_start;
    for _ in count {
        let key_value, key_valid = S::MsgpReadValue(source, cursor);
        if !key_valid { return false; }
        let key, key_decoded = x_msgp_decode_dictionary_item(source[cursor..key_value.next], default<K>());
        if !key_decoded { return false; }
        let value_offset = key_value.next;
        let item_value, item_valid = S::MsgpReadValue(source, value_offset);
        if !item_valid { return false; }
        let item, item_decoded = x_msgp_decode_dictionary_item(source[value_offset..item_value.next], default<V>());
        if !item_decoded { return false; }
        destination.insert(key, item);
        cursor = item_value.next;
    }
    return true;
}

fn FromMsgp<V>(source: const u8[:], destination: dictionary<const u8[:], V>&) -> bool {
    return x_from_msgp_typed_dictionary(source, destination);
}

fn FromMsgp<V>(source: const u8[:], destination: dictionary<bool, V>&) -> bool {
    return x_from_msgp_typed_dictionary(source, destination);
}

fn FromMsgp<V>(source: const u8[:], destination: dictionary<f32, V>&) -> bool {
    return x_from_msgp_typed_dictionary(source, destination);
}

fn FromMsgp<V>(source: const u8[:], destination: dictionary<f64, V>&) -> bool {
    return x_from_msgp_typed_dictionary(source, destination);
}

fn FromMsgp<V>(source: const u8[:], destination: dictionary<i8, V>&) -> bool {
    return x_from_msgp_typed_dictionary(source, destination);
}

fn FromMsgp<V>(source: const u8[:], destination: dictionary<i16, V>&) -> bool {
    return x_from_msgp_typed_dictionary(source, destination);
}

fn FromMsgp<V>(source: const u8[:], destination: dictionary<i32, V>&) -> bool {
    return x_from_msgp_typed_dictionary(source, destination);
}

fn FromMsgp<V>(source: const u8[:], destination: dictionary<i64, V>&) -> bool {
    return x_from_msgp_typed_dictionary(source, destination);
}

fn FromMsgp<V>(source: const u8[:], destination: dictionary<u8, V>&) -> bool {
    return x_from_msgp_typed_dictionary(source, destination);
}

fn FromMsgp<V>(source: const u8[:], destination: dictionary<u16, V>&) -> bool {
    return x_from_msgp_typed_dictionary(source, destination);
}

fn FromMsgp<V>(source: const u8[:], destination: dictionary<u32, V>&) -> bool {
    return x_from_msgp_typed_dictionary(source, destination);
}

fn FromMsgp<V>(source: const u8[:], destination: dictionary<u64, V>&) -> bool {
    return x_from_msgp_typed_dictionary(source, destination);
}

// FromMsgp decodes into a fixed array of any compile-time extent. Short arrays
// preserve the destination tail, long arrays fail without mutation, and nil
// leaves it intact.
fn FromMsgp<T, i64 N>(source: const u8[:], destination: T[N]&) -> bool {
    if source.len == 0 { return false; }
    if source[0] == 0xC0 { return true; }
    let count, cursor_start, header_valid = S::MsgpArrayHeaderAt(source, 0);
    if !header_valid || count > N { return false; }
    var cursor = cursor_start;
    for index in count {
        let item_value, item_valid = S::MsgpReadValue(source, cursor);
        if !item_valid { return false; }
        let item, item_decoded = x_msgp_decode_dictionary_item(source[cursor..item_value.next], default<T>());
        if !item_decoded { return false; }
        destination[index] = item;
        cursor = item_value.next;
    }
    return true;
}

// FromMsgp decodes a MessagePack array into a native Goose slice. This applies
// to top-level slices; dictionary values remain subject to Goose's resizable
// dictionary-slot restriction.
fn FromMsgp<T>(source: const u8[:], destination: T[>..]&) -> bool {
    if source.len == 0 { return false; }
    if source[0] == 0xC0 { destination.clear(); return true; }
    let count, cursor_start, header_valid = S::MsgpArrayHeaderAt(source, 0);
    if !header_valid { return false; }
    destination.resize(count, default<T>());
    var cursor = cursor_start;
    for index in count {
        let item_value, item_valid = S::MsgpReadValue(source, cursor);
        if !item_valid { return false; }
        let item, item_decoded = x_msgp_decode_dictionary_item(source[cursor..item_value.next], default<T>());
        if !item_decoded { return false; }
        destination[index] = item;
        cursor = item_value.next;
    }
    return true;
}

fn x_msgp_count_typed_slice_items<T>(source: const u8[:], total: i64&) -> bool {
    let value, valid = S::MsgpReadValue(source, 0);
    if !valid { return false; }
    if value.kind == S::MSGP_NIL { return true; }
    if value.kind != S::MSGP_ARRAY { return false; }
    let count, cursor_start, header_valid = S::MsgpArrayHeaderAt(source, 0);
    if !header_valid { return false; }
    var cursor = cursor_start;
    for _ in count {
        let item_value, item_valid = S::MsgpReadValue(source, cursor);
        if !item_valid { return false; }
        let _, item_decoded = x_msgp_decode_dictionary_item(source[cursor..item_value.next], default<T>());
        if !item_decoded { return false; }
        total += 1;
        cursor = item_value.next;
    }
    return true;
}

fn x_msgp_write_typed_slice_items<T>(source: const u8[:], destination: T[:], offset: i64) -> i64, bool {
    let value, valid = S::MsgpReadValue(source, 0);
    if !valid { return offset, false; }
    if value.kind == S::MSGP_NIL { return offset, true; }
    let count, cursor_start, header_valid = S::MsgpArrayHeaderAt(source, 0);
    if !header_valid { return offset, false; }
    var cursor = cursor_start;
    var output = offset;
    for _ in count {
        let item_value, item_valid = S::MsgpReadValue(source, cursor);
        if !item_valid { return output, false; }
        let item, item_decoded = x_msgp_decode_dictionary_item(source[cursor..item_value.next], default<T>());
        if !item_decoded { return output, false; }
        destination[output] = item;
        output += 1;
        cursor = item_value.next;
    }
    return output, true;
}

// MsgpNestedSlicesFlatLen validates one nested-array level and returns the
// number of scalar items needed for caller-owned backing storage.
fn MsgpNestedSlicesFlatLen<T>(source: const u8[:]) -> i64, bool {
    if source.len == 0 { return 0, false; }
    if source[0] == 0xC0 { return 0, true; }
    let count, cursor_start, header_valid = S::MsgpArrayHeaderAt(source, 0);
    if !header_valid { return 0, false; }
    var cursor = cursor_start;
    var total = 0;
    for _ in count {
        let row_value, row_valid = S::MsgpReadValue(source, cursor);
        if !row_valid { return 0, false; }
        if !x_msgp_count_typed_slice_items<T>(source[cursor..row_value.next], total) { return 0, false; }
        cursor = row_value.next;
    }
    return total, true;
}

// FromMsgpNestedSlices decodes one nested slice level into fixed-size row
// views backed by caller-owned flat storage. Prepare backing using
// MsgpNestedSlicesFlatLen first; this function never resizes it. The complete
// input is validated before destination is replaced. Nil inner rows become
// empty views, and trailing bytes after the root are ignored.
fn FromMsgpNestedSlices<T>(source: const u8[:], destination: const T[:][>..]&, backing: T[:]) -> bool {
    let total, valid = MsgpNestedSlicesFlatLen<T>(source);
    if !valid || total > backing.len { return false; }
    if source[0] == 0xC0 { destination.clear(); return true; }
    let count, cursor_start, header_valid = S::MsgpArrayHeaderAt(source, 0);
    if !header_valid { return false; }
    var cursor = cursor_start;
    destination.clear();
    var output = 0;
    for _ in count {
        let row_value, row_valid = S::MsgpReadValue(source, cursor);
        if !row_valid { return false; }
        let row_start = output;
        let next, row_decoded = x_msgp_write_typed_slice_items<T>(source[cursor..row_value.next], backing, output);
        if !row_decoded { return false; }
        output = next;
        destination.push(backing[row_start..output]);
        cursor = row_value.next;
    }
    return true;
}

fn x_msgp_count_typed_slice_map<K, T>(source: const u8[:], total: i64&) -> bool {
    if source.len == 0 { return false; }
    if source[0] == 0xC0 { return true; }
    let count, cursor_start, header_valid = S::MsgpMapHeaderAt(source, 0);
    if !header_valid { return false; }
    var cursor = cursor_start;
    for _ in count {
        let key_value, key_valid = S::MsgpReadValue(source, cursor);
        if !key_valid { return false; }
        let _, key_decoded = x_msgp_decode_dictionary_item(source[cursor..key_value.next], default<K>());
        if !key_decoded { return false; }
        let value_offset = key_value.next;
        let item_value, item_valid = S::MsgpReadValue(source, value_offset);
        if !item_valid { return false; }
        if !x_msgp_count_typed_slice_items<T>(source[value_offset..item_value.next], total) { return false; }
        cursor = item_value.next;
    }
    return true;
}

// MsgpSliceMapFlatLen validates a native map of typed slices and returns the
// scalar storage needed for its entries. Trailing bytes after the map are
// ignored.
fn MsgpSliceMapFlatLen<K, T>(source: const u8[:]) -> i64, bool {
    var total = 0;
    if !x_msgp_count_typed_slice_map<K, T>(source, total) { return 0, false; }
    return total, true;
}

// FromMsgpSliceMap merges native map entries whose values are fixed-size
// slices into caller-owned flat storage. Pass an already prepared backing
// view and the number of elements already used in it. The map keeps views
// into this storage, so do not resize or overwrite the used prefix while those
// entries remain. Clear the map before resizing or repurposing its backing.
// Invalid input or insufficient storage leaves all outputs unchanged. Nil map
// roots clear the destination and reset backing_used; nil slice values become
// empty views. Duplicate keys keep the last value, and trailing bytes are
// ignored. String keys and slice elements borrow from source.
fn FromMsgpSliceMap<K, T>(source: const u8[:], destination: dictionary<K, const T[:]>&, backing: T[:], backing_used: i64&) -> bool {
    let added, valid = MsgpSliceMapFlatLen<K, T>(source);
    if !valid { return false; }
    if source[0] == 0xC0 {
        destination.clear();
        backing_used = 0;
        return true;
    }
    if backing_used < 0 || backing_used > backing.len { return false; }
    if added > backing.len - backing_used { return false; }
    let count, cursor_start, header_valid = S::MsgpMapHeaderAt(source, 0);
    if !header_valid { return false; }
    var cursor = cursor_start;
    var output = backing_used;
    for _ in count {
        let key_value, key_valid = S::MsgpReadValue(source, cursor);
        if !key_valid { return false; }
        let key, key_decoded = x_msgp_decode_dictionary_item(source[cursor..key_value.next], default<K>());
        if !key_decoded { return false; }
        let value_offset = key_value.next;
        let item_value, item_valid = S::MsgpReadValue(source, value_offset);
        if !item_valid { return false; }
        let row_start = output;
        let next, item_decoded = x_msgp_write_typed_slice_items<T>(source[value_offset..item_value.next], backing, output);
        if !item_decoded { return false; }
        output = next;
        destination.insert(key, backing[row_start..output]);
        cursor = item_value.next;
    }
    backing_used = output;
    return true;
}

fn x_from_msgp_byte_buffer(source: const u8[:], destination: u8[>..]&) -> bool {
    if source.len == 0 { return false; }
    if source[0] == 0xC0 { destination.clear(); return true; }
    let count, cursor_start, header_valid = S::MsgpArrayHeaderAt(source, 0);
    if header_valid {
        destination.resize(count, 0);
        var cursor = cursor_start;
        for index in count {
            let item_value, item_valid = S::MsgpReadValue(source, cursor);
            if !item_valid { return false; }
            let item, item_decoded = x_msgp_read_u64(source[cursor..item_value.next]);
            if !item_decoded { return false; }
            destination[index] = item as u8;
            cursor = item_value.next;
        }
        return true;
    }
    let value, valid = S::MsgpReadValue(source, 0);
    if !valid { return false; }
    if value.kind != S::MSGP_STRING && value.kind != S::MSGP_BINARY { return false; }
    destination.clear();
    destination.append(source[value.bytes_start..value.bytes_start + value.bytes_len]);
    return true;
}

fn FromMsgp(source: const u8[:], destination: u8[>..]&) -> bool {
    return x_from_msgp_byte_buffer(source, destination);
}

// Keep a concrete overload for resizable MessagePack values. Their implicit
// conversion to a byte slice otherwise ties the generic typed-slice overload.
fn FromMsgp(source: u8[>..], destination: u8[>..]&) -> bool {
    return x_from_msgp_byte_buffer(source, destination);
}

fn FromMsgp(source: const u8[:], destination: AnyArray&) -> bool {
    let value, valid = S::MsgpReadValue(source, 0);
    if !valid { return false; }
    if value.kind == S::MSGP_NIL { A::XClear(destination); return true; }
    if value.kind != S::MSGP_ARRAY { return false; }
    return AnyArrayFromMsgp(destination, source[0..value.next]);
}

fn x_from_msgp_string_map(source: const u8[:]) -> Any, bool {
    let root, root_valid = S::MsgpReadValue(source, 0);
    if !root_valid || root.kind != S::MSGP_MAP { return Any { .. }, false; }
    let count, cursor_start, header_valid = S::MsgpMapHeaderAt(source, 0);
    if !header_valid { return Any { .. }, false; }
    var last = dictionary<const u8[:], i64> {};
    var cursor = cursor_start;
    for index in count {
        let key, key_valid = S::MsgpReadValue(source, cursor);
        if !key_valid { return Any { .. }, false; }
        let key_text = if key.kind == S::MSGP_STRING || key.kind == S::MSGP_BINARY {
            source[key.bytes_start..key.bytes_start + key.bytes_len]
        } else if key.kind == S::MSGP_NIL {
            ""
        } else { return Any { .. }, false; };
        let item_value, item_value_valid = S::MsgpReadValue(source, key.next);
        if !item_value_valid { return Any { .. }, false; }
        last.insert(key_text, index);
        cursor = item_value.next;
    }
    if cursor != source.len { return Any { .. }, false; }

    var builder = AnyMapBegin();
    cursor = cursor_start;
    for index in count {
        let key, key_valid = S::MsgpReadValue(source, cursor);
        if !key_valid { return Any { .. }, false; }
        let key_text = if key.kind == S::MSGP_STRING || key.kind == S::MSGP_BINARY {
            source[key.bytes_start..key.bytes_start + key.bytes_len]
        } else { "" };
        let item_value, item_value_valid = S::MsgpReadValue(source, key.next);
        if !item_value_valid { return Any { .. }, false; }
        let last_index = last.get(key_text);
        if last_index && last_index == index {
            let item, item_valid = AnyFromMsgp(source[key.next..item_value.next]);
            if !item_valid || !AnyMapAppendString(builder, key_text, item) { return Any { .. }, false; }
        }
        cursor = item_value.next;
    }
    return AnyMapFinish(builder), true;
}

// This direct FromMsgp overload follows Go's []map[string]any key conversion:
// string, binary, and nil keys become strings, and duplicate converted keys
// keep the last value. MSXFromMsgp remains the strict unique-string-key API.
fn x_from_msgp_map_array(destination: A::MSX&, source: const u8[:]) -> bool {
    let root, root_valid = S::MsgpReadValue(source, 0);
    if !root_valid { return false; }
    if root.kind == S::MSGP_NIL { MSXSetNull(destination); return true; }
    if root.kind != S::MSGP_ARRAY { return false; }
    let count, cursor_start, header_valid = S::MsgpArrayHeaderAt(source, 0);
    if !header_valid { return false; }
    var updated = A::MSX { .. };
    var cursor = cursor_start;
    for _ in count {
        let item_value, item_valid = S::MsgpReadValue(source, cursor);
        if !item_valid { return false; }
        if item_value.kind == S::MSGP_NIL {
            let nil_map = AnyNull();
            if !MSXPush(updated, nil_map) { return false; }
        } else {
            let map_value, map_valid = x_from_msgp_string_map(source[cursor..item_value.next]);
            if !map_valid || !MSXPush(updated, map_value) { return false; }
        }
        cursor = item_value.next;
    }
    if cursor != source.len { return false; }
    destination.items = copy(updated.items);
    destination.payloads = copy(updated.payloads);
    destination.is_null = false;
    return true;
}

fn FromMsgp(source: const u8[:], destination: A::MSX&) -> bool {
    let value, valid = S::MsgpReadValue(source, 0);
    if !valid { return false; }
    if value.kind != S::MSGP_NIL && value.kind != S::MSGP_ARRAY { return false; }
    return x_from_msgp_map_array(destination, source[0..value.next]);
}

fn FromMsgp(source: const u8[:], destination: Any&) -> bool {
    let parsed, valid = AnyFromMsgp(source);
    if !valid { return false; }
    destination = copy(parsed);
    return true;
}

fn AnyAsBool(value: Any&) -> bool, bool {
    if value.kind == AnyTag.Bool { return value.scalar_value != 0, true; }
    if value.kind == AnyTag.MessagePack {
        let decoded, valid = S::MsgpReadValue(value.data, 0);
        if valid && decoded.next == value.data.len && decoded.kind == AnyKindBool {
            return decoded.boolean, true;
        }
    }
    return false, false;
}

fn AnyAsInt(value: Any&) -> i64, bool {
    if value.kind == AnyTag.Int { return value.scalar_value as! i64, true; }
    if value.kind == AnyTag.UInt && value.scalar_value <= 0x7FFFFFFFFFFFFFFF {
        return value.scalar_value as! i64, true;
    }
    if value.kind == AnyTag.MessagePack {
        let decoded, valid = S::MsgpReadValue(value.data, 0);
        if !valid || decoded.next != value.data.len { return 0, false; }
        if decoded.kind == AnyKindInt { return decoded.signed, true; }
        if decoded.kind == AnyKindUInt && decoded.unsigned <= 0x7FFFFFFFFFFFFFFF {
            return decoded.unsigned as! i64, true;
        }
        if decoded.kind == AnyKindExtension && decoded.extension_type == AnyJsonNumberExtension {
            let text, text_valid = x_any_msgp_json_number_text(value.data, decoded);
            if !text_valid { return 0, false; }
            let integer, integer_valid = parse_int(text, 10);
            return integer, integer_valid;
        }
    }
    return 0, false;
}

fn AnyAsUInt(value: Any&) -> u64, bool {
    if value.kind == AnyTag.UInt { return value.scalar_value, true; }
    if value.kind == AnyTag.Int && value.scalar_value as! i64 >= 0 { return value.scalar_value, true; }
    if value.kind == AnyTag.MessagePack {
        let decoded, valid = S::MsgpReadValue(value.data, 0);
        if !valid || decoded.next != value.data.len { return 0, false; }
        if decoded.kind == AnyKindUInt { return decoded.unsigned, true; }
        if decoded.kind == AnyKindInt && decoded.signed >= 0 { return decoded.signed as! u64, true; }
        if decoded.kind == AnyKindExtension && decoded.extension_type == AnyJsonNumberExtension {
            let text, text_valid = x_any_msgp_json_number_text(value.data, decoded);
            if !text_valid { return 0, false; }
            let integer, integer_valid = parse_uint(text, 10);
            return integer, integer_valid;
        }
    }
    return 0, false;
}

fn AnyAsFloat(value: Any&) -> f64, bool {
    if value.kind == AnyTag.Float { return value.float_value, true; }
    if value.kind == AnyTag.Int { return value.scalar_value as! i64, true; }
    if value.kind == AnyTag.UInt { return value.scalar_value, true; }
    if value.kind == AnyTag.MessagePack {
        let decoded, valid = S::MsgpReadValue(value.data, 0);
        if !valid || decoded.next != value.data.len { return 0.0, false; }
        if decoded.kind == AnyKindFloat { return decoded.floating, true; }
        if decoded.kind == AnyKindInt { return decoded.signed, true; }
        if decoded.kind == AnyKindUInt { return decoded.unsigned, true; }
        if decoded.kind == AnyKindExtension && decoded.extension_type == AnyJsonNumberExtension {
            let text, text_valid = x_any_msgp_json_number_text(value.data, decoded);
            if !text_valid { return 0.0, false; }
            let number, number_valid = parse_flt(text);
            return number, number_valid;
        }
    }
    return 0.0, false;
}

fn AnyAsString(value: Any&) -> const u8[:], bool {
    if value.kind == AnyTag.String { return value.data, true; }
    if value.kind == AnyTag.MessagePack {
        let decoded, valid = S::MsgpReadValue(value.data, 0);
        if valid && decoded.next == value.data.len && decoded.kind == AnyKindString {
            return value.data[decoded.bytes_start..decoded.bytes_start + decoded.bytes_len], true;
        }
    }
    return "", false;
}

fn AnyAsBinary(value: Any&) -> const u8[:], bool {
    if value.kind == AnyTag.Binary { return value.data, true; }
    if value.kind == AnyTag.MessagePack {
        let decoded, valid = S::MsgpReadValue(value.data, 0);
        if valid && decoded.next == value.data.len && decoded.kind == AnyKindBinary {
            return value.data[decoded.bytes_start..decoded.bytes_start + decoded.bytes_len], true;
        }
    }
    return "", false;
}

fn AnyAsStringOrBinary(value: Any&) -> const u8[:], bool {
    if value.kind == AnyTag.String || value.kind == AnyTag.Binary { return value.data, true; }
    if value.kind == AnyTag.MessagePack {
        let decoded, valid = S::MsgpReadValue(value.data, 0);
        if valid && decoded.next == value.data.len &&
            (decoded.kind == AnyKindString || decoded.kind == AnyKindBinary) {
            return value.data[decoded.bytes_start..decoded.bytes_start + decoded.bytes_len], true;
        }
    }
    return "", false;
}

fn AnyExtensionType(value: Any&) -> i8, bool {
    if value.kind != AnyTag.MessagePack || !AnyIsValid(value) { return 0, false; }
    let decoded, valid = S::MsgpReadValue(value.data, 0);
    if !valid || decoded.kind != AnyKindExtension { return 0, false; }
    return decoded.extension_type, true;
}

fn AnyExtensionBytes(value: Any&) -> const u8[:], bool {
    if value.kind != AnyTag.MessagePack || !AnyIsValid(value) { return "", false; }
    let decoded, valid = S::MsgpReadValue(value.data, 0);
    if !valid || decoded.kind != AnyKindExtension { return "", false; }
    return value.data[decoded.bytes_start..decoded.bytes_start + decoded.bytes_len], true;
}

// AnyAsJsonNumber returns the original JSON number spelling for a value from
// AnyJsonNumber or AnyFromJsonExact.
fn AnyAsJsonNumber(value: Any&) -> const u8[:], bool {
    if AnyKind(value) != AnyKindJsonNumber { return "", false; }
    let text, valid = AnyExtensionBytes(value);
    if !valid || !x_any_json_number_text_valid(text) { return "", false; }
    return text, true;
}

fn x_any_msgp_json_number_text(source: const u8[:], value: S::MsgpValue) -> const u8[:], bool {
    if value.kind != AnyKindExtension || value.extension_type != AnyJsonNumberExtension { return "", false; }
    let start = value.bytes_start;
    let end = start + value.bytes_len;
    if start < 0 || end > source.len { return "", false; }
    let text = source[start..end];
    if !x_any_json_number_text_valid(text) { return "", false; }
    return text, true;
}

fn any_append_msgp(out: u8[>..]&, value: Any&) -> bool {
    if !AnyIsValid(value) { return false; }
    if value.kind == AnyTag.Null { S::MsgpAppendNil(out); }
    else if value.kind == AnyTag.Bool { S::MsgpAppendBool(out, value.scalar_value != 0); }
    else if value.kind == AnyTag.Int { any_msgp_append_int64(out, value.scalar_value as! i64); }
    else if value.kind == AnyTag.UInt { any_msgp_append_uint64(out, value.scalar_value); }
    else if value.kind == AnyTag.Float { S::MsgpAppendFloat64(out, value.float_value); }
    else if value.kind == AnyTag.String { S::MsgpAppendString(out, value.data); }
    else if value.kind == AnyTag.Binary { S::MsgpAppendBinary(out, value.data); }
    else if value.kind == AnyTag.MessagePack { out.append(value.data); }
    else { return false; }
    return true;
}

fn AnyArrayBegin() -> AnyArrayBuilder {
    return AnyArrayBuilder { .. };
}

fn AnyArrayAppend(builder: AnyArrayBuilder&, value: Any&) -> bool {
    if !any_append_msgp(builder.items, value) { return false; }
    builder.count++;
    return true;
}

fn AnyArrayFinish(builder: AnyArrayBuilder&) -> Any {
    var encoded: u8[>..] = [];
    S::MsgpAppendArrayHeader(encoded, builder.count);
    encoded.append(builder.items);
    return Any { kind: AnyTag.MessagePack, data: encoded, .. };
}

fn AnyEmptyArray() -> Any {
    var builder = AnyArrayBegin();
    return AnyArrayFinish(builder);
}

fn AnyArrayLen(value: Any&) -> i64, bool {
    if value.kind != AnyTag.MessagePack || !AnyIsValid(value) { return 0, false; }
    let decoded, valid = S::MsgpReadValue(value.data, 0);
    if !valid || decoded.next != value.data.len || decoded.kind != AnyKindArray { return 0, false; }
    return decoded.count, true;
}

fn AnyArrayAt(value: Any&, index: i64) -> Any, bool {
    if value.kind != AnyTag.MessagePack { return Any { .. }, false; }
    let offset, valid = S::MsgpArrayItemOffset(value.data, 0, index);
    if !valid { return Any { .. }, false; }
    let end, end_valid = S::MsgpValueEnd(value.data, offset);
    if !end_valid { return Any { .. }, false; }
    return AnyFromMsgp(value.data[offset..end]);
}

// AnyArrayPush appends a tagged value and stores only variable payload bytes
// in the shared buffer.
fn AnyArrayPush(values: AnyArray&, value: Any&) -> bool {
    if !AnyIsValid(value) { return false; }
    let payload_length = if value.kind == AnyTag.String || value.kind == AnyTag.Binary || value.kind == AnyTag.MessagePack { value.data.len } else { 0 };
    if payload_length < 0 || values.payloads.len + payload_length > 4294967295 { return false; }
    let start = values.payloads.len as! u32;
    let end = (values.payloads.len + payload_length) as! u32;
    values.is_null = false;
    if value.kind == AnyTag.Null { values.items.push(A::XItem.Null); }
    else if value.kind == AnyTag.Bool { values.items.push(A::XItem.Bool { value: value.scalar_value != 0 }); }
    else if value.kind == AnyTag.Int { values.items.push(A::XItem.Int { value: value.scalar_value as! i64 }); }
    else if value.kind == AnyTag.UInt { values.items.push(A::XItem.UInt { value: value.scalar_value }); }
    else if value.kind == AnyTag.Float { values.items.push(A::XItem.Float { value: value.float_value }); }
    else if value.kind == AnyTag.String {
        values.payloads.append(value.data);
        values.items.push(A::XItem.String { start: start, end: end });
    } else if value.kind == AnyTag.Binary {
        values.payloads.append(value.data);
        values.items.push(A::XItem.Binary { start: start, end: end });
    } else if value.kind == AnyTag.MessagePack {
        values.payloads.append(value.data);
        values.items.push(A::XItem.MessagePack { start: start, end: end });
    } else { return false; }
    return true;
}

fn any_array_append_payload(values: AnyArray&, payload: const u8[:], kind: AnyTag) -> bool {
    if kind != AnyTag.String && kind != AnyTag.Binary && kind != AnyTag.MessagePack { return false; }
    if values.payloads.len + payload.len > 4294967295 { return false; }
    let start = values.payloads.len as! u32;
    let end = (values.payloads.len + payload.len) as! u32;
    values.payloads.append(payload);
    if kind == AnyTag.String { values.items.push(A::XItem.String { start: start, end: end }); }
    else if kind == AnyTag.Binary { values.items.push(A::XItem.Binary { start: start, end: end }); }
    else if kind == AnyTag.MessagePack { values.items.push(A::XItem.MessagePack { start: start, end: end }); }
    values.is_null = false;
    return true;
}

// Copy one validated packed slot without materializing an owned intermediate Any.
fn any_array_append_stored_item(target: AnyArray&, source: AnyArray&, index: i64) -> bool {
    let item, item_valid = A::XItemAt(source, index);
    if !item_valid { return false; }
    match item {
        Null => {
            target.items.push(A::XItem.Null);
            target.is_null = false;
            return true;
        },
        Bool stored => {
            target.items.push(A::XItem.Bool { value: stored.value });
            target.is_null = false;
            return true;
        },
        Int stored => {
            target.items.push(A::XItem.Int { value: stored.value });
            target.is_null = false;
            return true;
        },
        UInt stored => {
            target.items.push(A::XItem.UInt { value: stored.value });
            target.is_null = false;
            return true;
        },
        Float stored => {
            target.items.push(A::XItem.Float { value: stored.value });
            target.is_null = false;
            return true;
        },
        String stored => {
            let payload, payload_valid = A::XPayloadAt(source, stored.start, stored.end);
            if !payload_valid { return false; }
            return any_array_append_payload(target, payload, AnyTag.String);
        },
        Binary stored => {
            let payload, payload_valid = A::XPayloadAt(source, stored.start, stored.end);
            if !payload_valid { return false; }
            return any_array_append_payload(target, payload, AnyTag.Binary);
        },
        MessagePack stored => {
            let payload, payload_valid = A::XPayloadAt(source, stored.start, stored.end);
            if !payload_valid { return false; }
            let payload_end, messagepack_valid = S::MsgpValueEnd(payload, 0);
            if !messagepack_valid || payload_end != payload.len { return false; }
            return any_array_append_payload(target, payload, AnyTag.MessagePack);
        },
    }
}

fn any_array_scalar_item(value: Any&) -> A::XItem, bool {
    if value.kind == AnyTag.Null { return A::XItem.Null, true; }
    if value.kind == AnyTag.Bool { return A::XItem.Bool { value: value.scalar_value != 0 }, true; }
    if value.kind == AnyTag.Int { return A::XItem.Int { value: value.scalar_value as! i64 }, true; }
    if value.kind == AnyTag.UInt { return A::XItem.UInt { value: value.scalar_value }, true; }
    if value.kind == AnyTag.Float { return A::XItem.Float { value: value.float_value }, true; }
    return A::XItem.Null, false;
}

fn any_array_scalar_slot(item: A::XItem) -> bool {
    match item {
        Null => { return true; },
        Bool _ => { return true; },
        Int _ => { return true; },
        UInt _ => { return true; },
        Float _ => { return true; },
        String _ => { return false; },
        Binary _ => { return false; },
        MessagePack _ => { return false; },
    }
}

// AnyArraySet replaces one item; payload-free scalar arrays use a direct slot update.
fn AnyArraySet(values: AnyArray&, index: i64, value: Any&) -> bool {
    if index < 0 || index >= values.items.len || !AnyIsValid(value) { return false; }
    // With no payload bytes, scalar replacement cannot need offset repair or
    // compaction, so update the packed slot directly like Go []any assignment.
    if values.payloads.len == 0 {
        let replacement, replacement_is_scalar = any_array_scalar_item(value);
        if replacement_is_scalar && any_array_scalar_slot(values.items[index]) {
            values.items[index] = replacement;
            values.is_null = false;
            return true;
        }
    }
    var updated = AnyArray { .. };
    for current in values.items.len {
        if current == index {
            if !AnyArrayPush(updated, value) { return false; }
        } else {
            if !any_array_append_stored_item(updated, values, current) { return false; }
        }
    }
    values.items = copy(updated.items);
    values.payloads = copy(updated.payloads);
    values.is_null = updated.is_null;
    return true;
}

// AnyArrayInsert inserts before index; len appends to the end.
fn AnyArrayInsert(values: AnyArray&, index: i64, value: Any&) -> bool {
    if index < 0 || index > values.items.len || !AnyIsValid(value) { return false; }
    var updated = AnyArray { .. };
    for current in values.items.len {
        if current == index && !AnyArrayPush(updated, value) { return false; }
        if !any_array_append_stored_item(updated, values, current) { return false; }
    }
    if index == values.items.len && !AnyArrayPush(updated, value) { return false; }
    values.items = copy(updated.items);
    values.payloads = copy(updated.payloads);
    values.is_null = updated.is_null;
    return true;
}

// AnyArrayRemove removes index, compacts payload storage, and returns the old item.
fn AnyArrayRemove(values: AnyArray&, index: i64) -> Any, bool {
    if index < 0 || index >= values.items.len { return Any { .. }, false; }
    let removed, removed_valid = AnyArrayAt(values, index);
    if !removed_valid { return Any { .. }, false; }
    var updated = AnyArray { .. };
    for current in values.items.len {
        if current == index { continue; }
        if !any_array_append_stored_item(updated, values, current) { return Any { .. }, false; }
    }
    values.items = copy(updated.items);
    values.payloads = copy(updated.payloads);
    values.is_null = updated.is_null;
    return removed, true;
}

// AnyArrayPop removes and returns the last item; empty arrays return false.
fn AnyArrayPop(values: AnyArray&) -> Any, bool {
    if values.items.len == 0 { return Any { .. }, false; }
    return AnyArrayRemove(values, values.items.len - 1);
}

fn AnyArrayLen(values: AnyArray&) -> i64 {
    return values.items.len;
}

fn AnyArrayAt(values: AnyArray&, index: i64) -> Any, bool {
    if index < 0 || index >= values.items.len { return Any { .. }, false; }
    match values.items[index] {
        Null => { return AnyNull(), true; },
        Bool item => { return AnyBool(item.value), true; },
        Int item => { return AnyInt(item.value), true; },
        UInt item => { return AnyUInt(item.value), true; },
        Float item => { return AnyFloat(item.value), true; },
        String item => {
            let start = item.start as! i64;
            let end = item.end as! i64;
            if start > end || end > values.payloads.len { return Any { .. }, false; }
            return AnyString(values.payloads[start..end]), true;
        },
        Binary item => {
            let start = item.start as! i64;
            let end = item.end as! i64;
            if start > end || end > values.payloads.len { return Any { .. }, false; }
            return AnyBinary(values.payloads[start..end]), true;
        },
        MessagePack item => {
            let start = item.start as! i64;
            let end = item.end as! i64;
            if start > end || end > values.payloads.len { return Any { .. }, false; }
            var data: u8[>..] = [];
            data.append(values.payloads[start..end]);
            let value = Any { kind: AnyTag.MessagePack, data: copy(data), .. };
            if !AnyIsValid(value) { return Any { .. }, false; }
            return value, true;
        },
    }
}

fn AnyArrayToMsgp(values: AnyArray&) -> u8[>..] {
    let encoded, _valid = AnyArrayToMsgpChecked(values);
    return encoded;
}

// AnyArrayToMsgpChecked distinguishes invalid stored data from a valid empty array.
fn AnyArrayToMsgpChecked(values: AnyArray&) -> u8[>..], bool {
    if A::XIsNull(values) {
        if values.items.len != 0 || values.payloads.len != 0 { return [], false; }
        return "\xC0", true;
    }
    var encoded: u8[>..] = [];
    S::MsgpAppendArrayHeader(encoded, values.items.len);
    for index in values.items.len {
        let value, valid = AnyArrayAt(values, index);
        if !valid || !any_append_msgp(encoded, value) { return [], false; }
    }
    return encoded, true;
}

fn AnyArrayToJson(values: AnyArray&) -> u8[>..], bool {
    let encoded, encoded_valid = AnyArrayToMsgpChecked(values);
    if !encoded_valid { return [], false; }
    let value, valid = AnyFromMsgp(encoded);
    if !valid { return [], false; }
    return AnyToJson(value);
}

fn AnyArrayFromJson(values: AnyArray&, source: const u8[:]) -> bool {
    let value, valid = AnyFromJson(source);
    if !valid { return false; }
    let kind = AnyKind(value);
    if kind == AnyKindNil { A::XSetNull(values); return true; }
    if kind != AnyKindArray { return false; }
    return AnyArrayFromMsgp(values, AnyToMsgp(value));
}

fn AnyArrayFromMsgp(values: AnyArray&, source: const u8[:]) -> bool {
    let source_end, source_valid = S::MsgpValueEnd(source, 0);
    if !source_valid || source_end != source.len { return false; }
    let source_value, source_value_valid = S::MsgpReadValue(source, 0);
    if !source_value_valid { return false; }
    if source_value.kind == AnyKindNil { A::XSetNull(values); return true; }
    if source_value.kind != AnyKindArray { return false; }
    let count, cursor_start, header_valid = S::MsgpArrayHeaderAt(source, 0);
    if !header_valid { return false; }

    var updated = AnyArray { .. };
    var cursor = cursor_start;
    for _ in count {
        let item_end, item_end_valid = S::MsgpValueEnd(source, cursor);
        if !item_end_valid { return false; }
        let item, item_valid = AnyFromMsgp(source[cursor..item_end]);
        if !item_valid || !AnyArrayPush(updated, item) { return false; }
        cursor = item_end;
    }
    if cursor != source.len { return false; }
    values.items = copy(updated.items);
    values.payloads = copy(updated.payloads);
    values.is_null = false;
    return true;
}

// AnyDynamicArrayFromJson follows Go's []any JSON decoder contract. JSON null
// remains AnyNull and JSON numbers become Float64; packed AnyArrayFromJson
// keeps its existing integer-preserving behavior.
fn AnyDynamicArrayFromJson(source: const u8[:]) -> Any, bool {
    let float_json = x_any_json_numbers_as_float(source);
    let value, valid = AnyFromJson(float_json);
    if !valid { return Any { .. }, false; }
    let kind = AnyKind(value);
    if kind == AnyKindNil || kind == AnyKindArray { return value, true; }
    return Any { .. }, false;
}

// AnyDynamicArrayFromMsgp matches Go's []any MessagePack reader: nil roots
// are valid and bytes after the first encoded value are ignored.
fn AnyDynamicArrayFromMsgp(source: const u8[:]) -> Any, bool {
    let tree, valid = S::MsgpAsArrTree(source);
    if !valid { return Any { .. }, false; }
    let root, root_valid = S::MsgpTreeRoot(tree);
    if !root_valid { return Any { .. }, false; }
    return AnyFromMsgpTree(tree, root);
}

fn AnyMapBegin() -> AnyMapBuilder {
    return AnyMapBuilder { .. };
}

// Signed dynamic map keys retain Go's fixed-width int64 MessagePack encoding.
fn any_append_msgp_signed_map_key(out: u8[>..]&, value: i64) {
    any_msgp_append_int64(out, value);
}

fn AnyMapAppend(builder: AnyMapBuilder&, key: Any&, value: Any&) -> bool {
    if !AnyIsValid(key) || !AnyIsValid(value) { return false; }
    if key.kind == AnyTag.Int { any_append_msgp_signed_map_key(builder.items, key.scalar_value as! i64); }
    else if !any_append_msgp(builder.items, key) { return false; }
    if !any_append_msgp(builder.items, value) { return false; }
    builder.count++;
    return true;
}

fn AnyMapAppendString(builder: AnyMapBuilder&, key: const u8[:], value: Any&) -> bool {
    if !AnyIsValid(value) { return false; }
    S::MsgpAppendString(builder.items, key);
    if !any_append_msgp(builder.items, value) { return false; }
    builder.count++;
    return true;
}

fn AnyMapAppendInt(builder: AnyMapBuilder&, key: i64, value: Any&) -> bool {
    if !AnyIsValid(value) { return false; }
    any_append_msgp_signed_map_key(builder.items, key);
    if !any_append_msgp(builder.items, value) { return false; }
    builder.count++;
    return true;
}

fn AnyMapAppendUInt(builder: AnyMapBuilder&, key: u64, value: Any&) -> bool {
    if !AnyIsValid(value) { return false; }
    any_msgp_append_uint64(builder.items, key);
    if !any_append_msgp(builder.items, value) { return false; }
    builder.count++;
    return true;
}

fn AnyMapFinish(builder: AnyMapBuilder&) -> Any {
    var encoded: u8[>..] = [];
    S::MsgpAppendMapHeader(encoded, builder.count);
    encoded.append(builder.items);
    return Any { kind: AnyTag.MessagePack, data: encoded, .. };
}

// AnyIntegerMapBegin starts a compact event builder. Callers provide indexed
// key maps so unique insertions and duplicate replacement remain average O(1).
fn AnyIntegerMapBegin() -> AnyIntegerMapBuilder {
    return AnyIntegerMapBuilder { .. };
}

fn any_integer_map_set(
    builder:         AnyIntegerMapBuilder&,
    first_positions: dictionary<u64, i64>&,
    latest_offsets:  dictionary<u64, i64>&,
    key:             u64,
    item:            Any&,
    unsigned:        bool,
) -> bool {
    if !AnyIsValid(item) { return false; }
    let first_position = first_positions.get(key);
    if !first_position { first_positions.insert(key, builder.count + 1); }
    if unsigned { any_msgp_append_uint64(builder.items, key); }
    else { any_append_msgp_signed_map_key(builder.items, key as! i64); }
    let value_offset = builder.items.len;
    if !any_append_msgp(builder.items, item) { return false; }
    latest_offsets.insert(key, value_offset + 1);
    builder.count++;
    return true;
}

fn AnyIntegerMapSetInt(
    builder:         AnyIntegerMapBuilder&,
    first_positions: dictionary<u64, i64>&,
    latest_offsets:  dictionary<u64, i64>&,
    key:             i64,
    item:            Any&,
) -> bool {
    return any_integer_map_set(builder, first_positions, latest_offsets, key as! u64, item, false);
}

fn AnyIntegerMapSetUInt(
    builder:         AnyIntegerMapBuilder&,
    first_positions: dictionary<u64, i64>&,
    latest_offsets:  dictionary<u64, i64>&,
    key:             u64,
    item:            Any&,
) -> bool {
    return any_integer_map_set(builder, first_positions, latest_offsets, key, item, true);
}

fn AnyIntegerMapFinish(
    builder:         AnyIntegerMapBuilder&,
    first_positions: dictionary<u64, i64>&,
    latest_offsets:  dictionary<u64, i64>&,
    unsigned:        bool,
) -> Any {
    var result = AnyMapBegin();
    var cursor: i64 = 0;
    for position in builder.count {
        let encoded_key, key_valid = S::MsgpReadValue(builder.items, cursor);
        if !key_valid { return Any { .. }; }
        let encoded_item, item_valid = S::MsgpReadValue(builder.items, encoded_key.next);
        if !item_valid { return Any { .. }; }
        let key_any, key_any_valid = AnyFromMsgp(builder.items[cursor..encoded_key.next]);
        if !key_any_valid { return Any { .. }; }
        var integer_key: u64 = 0;
        var signed_key:  i64 = 0;
        if unsigned {
            let key, valid = AnyAsUInt(key_any);
            if !valid { return Any { .. }; }
            integer_key = key;
        } else {
            let key, valid = AnyAsInt(key_any);
            if !valid { return Any { .. }; }
            signed_key = key;
            integer_key = key as! u64;
        }
        let first_position = first_positions.get(integer_key);
        if first_position && first_position == position + 1 {
            let latest_offset = latest_offsets.get(integer_key);
            if !latest_offset { return Any { .. }; }
            let item_offset = latest_offset - 1;
            let latest_item, latest_item_valid = S::MsgpReadValue(builder.items, item_offset);
            if !latest_item_valid { return Any { .. }; }
            let item, latest_value_valid = AnyFromMsgp(builder.items[item_offset..latest_item.next]);
            if !latest_value_valid { return Any { .. }; }
            if unsigned {
                if !AnyMapAppendUInt(result, integer_key, item) { return Any { .. }; }
            } else {
                if !AnyMapAppendInt(result, signed_key, item) { return Any { .. }; }
            }
        }
        cursor = encoded_item.next;
    }
    if cursor != builder.items.len { return Any { .. }; }
    return AnyMapFinish(result);
}

fn AnyMapLen(value: Any&) -> i64, bool {
    if value.kind != AnyTag.MessagePack || !AnyIsValid(value) { return 0, false; }
    let decoded, valid = S::MsgpReadValue(value.data, 0);
    if !valid || decoded.next != value.data.len || decoded.kind != AnyKindMap { return 0, false; }
    return decoded.count, true;
}

fn AnyMapGetString(value: Any&, key: const u8[:]) -> Any, bool {
    if AnyKind(value) != AnyKindMap { return Any { .. }, false; }
    let offset, found = S::MsgpMapValueOffset(value.data, 0, key);
    if !found { return Any { .. }, false; }
    let end, valid = S::MsgpValueEnd(value.data, offset);
    if !valid { return Any { .. }, false; }
    return AnyFromMsgp(value.data[offset..end]);
}

// x_any_map_get_string_case_insensitive_except follows encoding/json's case-insensitive
// struct-field fallback while preserving input order: the last matching key
// wins. exact_field_names lists other fields in the same struct; their exact
// keys must not also be treated as fallback matches for this field.
fn x_any_map_get_string_case_insensitive_except(
    value:             Any&,
    wanted:            const u8[:],
    exact_field_names: const u8[:][],
) -> Any, bool {
    if AnyKind(value) != AnyKindMap { return Any { .. }, false; }
    let encoded = AnyToMsgp(value);
    let count, cursor_start, header_valid = S::MsgpMapHeaderAt(encoded, 0);
    if !header_valid { return Any { .. }, false; }
    var cursor = cursor_start;
    var result = Any { .. };
    var found = false;
    for _ in count {
        let map_key, key_valid = S::MsgpReadValue(encoded, cursor);
        if !key_valid { return Any { .. }, false; }
        let value_start = map_key.next;
        let value_end, value_valid = S::MsgpValueEnd(encoded, value_start);
        if !value_valid { return Any { .. }, false; }
        if map_key.kind == S::MSGP_STRING || map_key.kind == S::MSGP_BINARY {
            let key_text = encoded[map_key.bytes_start..map_key.bytes_start + map_key.bytes_len];
            var matches = S::EqualsSimpleFold(key_text, wanted);
            if matches && key_text != wanted {
                for exact_name in exact_field_names {
                    if key_text == exact_name { matches = false; break; }
                }
            }
            if matches {
                let item, item_valid = AnyFromMsgp(encoded[value_start..value_end]);
                if !item_valid { return Any { .. }, false; }
                result = copy(item);
                found = true;
            }
        }
        cursor = value_end;
    }
    if cursor != encoded.len { return Any { .. }, false; }
    return result, found;
}

fn AnyMapGetInt(value: Any&, key: i64) -> Any, bool {
    if AnyKind(value) != AnyKindMap { return Any { .. }, false; }
    let offset, found = S::MsgpMapIntValueOffset(value.data, 0, key);
    if !found { return Any { .. }, false; }
    let end, valid = S::MsgpValueEnd(value.data, offset);
    if !valid { return Any { .. }, false; }
    return AnyFromMsgp(value.data[offset..end]);
}

fn AnyMapEntry(value: Any&, index: i64) -> Any, Any, bool {
    let encoded = AnyToMsgp(value);
    let count, offset, valid = S::MsgpMapHeaderAt(encoded, 0);
    if !valid || index < 0 || index >= count { return Any { .. }, Any { .. }, false; }
    var cursor = offset;
    for pair in count {
        let key_value, key_valid = S::MsgpReadValue(encoded, cursor);
        if !key_valid { return Any { .. }, Any { .. }, false; }
        let value_offset = key_value.next;
        let item_value, item_valid = S::MsgpReadValue(encoded, value_offset);
        if !item_valid { return Any { .. }, Any { .. }, false; }
        if pair == index {
            let key, key_ok = AnyFromMsgp(encoded[cursor..key_value.next]);
            let item, item_ok = AnyFromMsgp(encoded[value_offset..item_value.next]);
            if !key_ok || !item_ok { return Any { .. }, Any { .. }, false; }
            return key, item, true;
        }
        cursor = item_value.next;
    }
    return Any { .. }, Any { .. }, false;
}

fn msgp_string_map_is_valid(encoded: const u8[:], allow_null: bool) -> bool {
    let end, end_valid = S::MsgpValueEnd(encoded, 0);
    if !end_valid || end != encoded.len { return false; }
    let map, map_valid = S::MsgpReadValue(encoded, 0);
    if !map_valid { return false; }
    if map.kind == AnyKindNil { return allow_null; }
    if map.kind != AnyKindMap { return false; }
    let count, cursor_start, header_valid = S::MsgpMapHeaderAt(encoded, 0);
    if !header_valid { return false; }

    var keys = dictionary<const u8[:], bool> {};
    var cursor = cursor_start;
    for _ in count {
        let key, key_valid = S::MsgpReadValue(encoded, cursor);
        if !key_valid || key.kind != AnyKindString { return false; }
        let key_text = encoded[key.bytes_start..key.bytes_start + key.bytes_len];
        if keys.contains(key_text) { return false; }
        keys.insert(key_text, true);

        let value_end, value_valid = S::MsgpValueEnd(encoded, key.next);
        if !value_valid { return false; }
        cursor = value_end;
    }
    return cursor == encoded.len;
}

fn any_string_map_payload(value: Any&) -> const u8[:], bool {
    if value.kind != AnyTag.MessagePack || !msgp_string_map_is_valid(value.data, false) { return "", false; }
    return value.data, true;
}

fn any_msx_element_payload(value: Any&) -> const u8[:], bool {
    if AnyKind(value) == AnyKindNil { return "\xC0", true; }
    return any_string_map_payload(value);
}

fn msx_stored_payload_at(values: A::MSX&, index: i64) -> const u8[:], bool {
    if index < 0 || index >= values.items.len { return "", false; }
    match values.items[index] {
        MessagePack item => { return A::MSXPayloadAt(values, item.start, item.end); },
        _ => { return "", false; },
    }
}

fn msx_payload_at(values: A::MSX&, index: i64) -> const u8[:], bool {
    let encoded, stored = msx_stored_payload_at(values, index);
    if !stored || !msgp_string_map_is_valid(encoded, true) { return "", false; }
    return encoded, true;
}

fn msx_append_encoded(values: A::MSX&, encoded: const u8[:]) -> bool {
    if values.payloads.len + encoded.len > 4294967295 { return false; }
    let start = values.payloads.len as! u32;
    let end = (values.payloads.len + encoded.len) as! u32;
    values.payloads.append(encoded);
    values.items.push(A::XItem.MessagePack { start: start, end: end });
    values.is_null = false;
    return true;
}

// The source array must have passed msx_array_is_valid before copying its spans.
fn msx_append_stored_map(target: A::MSX&, source: A::MSX&, index: i64) -> bool {
    let encoded, valid = msx_stored_payload_at(source, index);
    if !valid { return false; }
    return msx_append_encoded(target, encoded);
}

fn msx_array_is_valid(values: A::MSX&) -> bool {
    if values.is_null && (values.items.len != 0 || values.payloads.len != 0) { return false; }
    for index in values.items.len {
        let _, valid = msx_payload_at(values, index);
        if !valid { return false; }
    }
    return true;
}

// MSXSetNull sets the nil-slice state used by Go's A.MSX.
fn MSXSetNull(values: A::MSX&) {
    values.items = [];
    values.payloads = [];
    values.is_null = true;
}

fn MSXIsNull(values: A::MSX&) -> bool { return values.is_null; }

// MSXPush appends a map with unique string keys, or a nil map, to A.MSX.
fn MSXPush(values: A::MSX&, map: Any&) -> bool {
    let encoded, valid = any_msx_element_payload(map);
    if !valid { return false; }
    return msx_append_encoded(values, encoded);
}

fn MSXLen(values: A::MSX&) -> i64 { return A::MSXLen(values); }

fn MSXAt(values: A::MSX&, index: i64) -> Any, bool {
    let encoded, valid = msx_payload_at(values, index);
    if !valid { return Any { .. }, false; }
    return AnyFromMsgp(encoded);
}

fn MSXSet(values: A::MSX&, index: i64, map: Any&) -> bool {
    if index < 0 || index >= values.items.len || !msx_array_is_valid(values) { return false; }
    let encoded_map, map_valid = any_msx_element_payload(map);
    if !map_valid { return false; }
    var updated = A::MSX { .. };
    for current in values.items.len {
        if current == index {
            if !msx_append_encoded(updated, encoded_map) { return false; }
        } else {
            if !msx_append_stored_map(updated, values, current) { return false; }
        }
    }
    values.items = copy(updated.items);
    values.payloads = copy(updated.payloads);
    values.is_null = updated.is_null;
    return true;
}

fn MSXInsert(values: A::MSX&, index: i64, map: Any&) -> bool {
    if index < 0 || index > values.items.len || !msx_array_is_valid(values) { return false; }
    let encoded_map, map_valid = any_msx_element_payload(map);
    if !map_valid { return false; }
    var updated = A::MSX { .. };
    for current in values.items.len {
        if current == index && !msx_append_encoded(updated, encoded_map) { return false; }
        if !msx_append_stored_map(updated, values, current) { return false; }
    }
    if index == values.items.len && !msx_append_encoded(updated, encoded_map) { return false; }
    values.items = copy(updated.items);
    values.payloads = copy(updated.payloads);
    values.is_null = updated.is_null;
    return true;
}

fn MSXRemove(values: A::MSX&, index: i64) -> Any, bool {
    if index < 0 || index >= values.items.len { return Any { .. }, false; }
    if !msx_array_is_valid(values) { return Any { .. }, false; }
    let removed_payload, removed_valid = msx_stored_payload_at(values, index);
    if !removed_valid { return Any { .. }, false; }
    let removed, removed_decoded = AnyFromMsgp(removed_payload);
    if !removed_decoded { return Any { .. }, false; }
    var updated = A::MSX { .. };
    for current in values.items.len {
        if current == index { continue; }
        if !msx_append_stored_map(updated, values, current) { return Any { .. }, false; }
    }
    values.items = copy(updated.items);
    values.payloads = copy(updated.payloads);
    values.is_null = updated.is_null;
    return removed, true;
}

fn MSXPop(values: A::MSX&) -> Any, bool {
    if values.items.len == 0 { return Any { .. }, false; }
    return MSXRemove(values, values.items.len - 1);
}

fn MSXClear(values: A::MSX&) { A::MSXClear(values); }

fn MSXToMsgpChecked(values: A::MSX&) -> u8[>..], bool {
    if !msx_array_is_valid(values) { return [], false; }
    if values.is_null { return "\xC0", true; }
    var encoded: u8[>..] = [];
    S::MsgpAppendArrayHeader(encoded, values.items.len);
    for index in values.items.len {
        let map, valid = msx_stored_payload_at(values, index);
        if !valid { return [], false; }
        encoded.append(map);
    }
    return encoded, true;
}

fn MSXToMsgp(values: A::MSX&) -> u8[>..] {
    let encoded, _valid = MSXToMsgpChecked(values);
    return encoded;
}

fn MSXToJson(values: A::MSX&) -> u8[>..], bool {
    let encoded, encoded_valid = MSXToMsgpChecked(values);
    if !encoded_valid { return [], false; }
    let map_array, valid = AnyFromMsgp(encoded);
    let expected_kind = if values.is_null { AnyKindNil } else { AnyKindArray };
    if !valid || AnyKind(map_array) != expected_kind { return [], false; }
    return AnyToJson(map_array);
}

fn MSXToJsonPretty(values: A::MSX&) -> u8[>..], bool {
    let encoded, encoded_valid = MSXToMsgpChecked(values);
    if !encoded_valid { return [], false; }
    let map_array, valid = AnyFromMsgp(encoded);
    let expected_kind = if values.is_null { AnyKindNil } else { AnyKindArray };
    if !valid || AnyKind(map_array) != expected_kind { return [], false; }
    return AnyToJsonPretty(map_array);
}

fn MSXFromMsgp(values: A::MSX&, source: const u8[:]) -> bool {
    let source_end, source_valid = S::MsgpValueEnd(source, 0);
    if !source_valid || source_end != source.len { return false; }
    let source_value, source_value_valid = S::MsgpReadValue(source, 0);
    if !source_value_valid { return false; }
    if source_value.kind == AnyKindNil {
        MSXSetNull(values);
        return true;
    }
    if source_value.kind != AnyKindArray { return false; }
    let count, cursor_start, header_valid = S::MsgpArrayHeaderAt(source, 0);
    if !header_valid { return false; }
    var updated = A::MSX { .. };
    var cursor = cursor_start;
    for _ in count {
        let item_end, item_valid = S::MsgpValueEnd(source, cursor);
        if !item_valid { return false; }
        let map_payload = source[cursor..item_end];
        if !msgp_string_map_is_valid(map_payload, true) || !msx_append_encoded(updated, map_payload) { return false; }
        cursor = item_end;
    }
    if cursor != source.len { return false; }
    values.items = copy(updated.items);
    values.payloads = copy(updated.payloads);
    values.is_null = false;
    return true;
}

fn MSXFromJson(values: A::MSX&, source: const u8[:]) -> bool {
    let decoded, valid = AnyFromJson(source);
    if !valid { return false; }
    let kind = AnyKind(decoded);
    if kind != AnyKindArray && kind != AnyKindNil { return false; }
    return MSXFromMsgp(values, AnyToMsgp(decoded));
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
    if kind == AnyKindExtension {
        let timestamp, timestamp_ok = ToTime(item);
        if !timestamp_ok { return []; }
        let rendered, rendered_ok = x_any_timestamp_go_string(timestamp);
        if rendered_ok { return rendered; }
        return [];
    }
    if kind == AnyKindBinary || kind == AnyKindArray || kind == AnyKindMap {
        return [];
    }
    return ToS(item);
}

fn AnyMapGetBoolValue(value: Any&, key: const u8[:]) -> bool {
    let item, found = AnyMapGetString(value, key);
    if !found { return false; }
    if item.kind == AnyTag.Null { return false; }
    if item.kind == AnyTag.Bool { return item.scalar_value != 0; }
    if item.kind == AnyTag.Int { return item.scalar_value != 0; }
    if item.kind == AnyTag.UInt { return item.scalar_value != 0; }
    if item.kind == AnyTag.Float { return item.float_value != 0.0; }
    if AnyKind(item) == AnyKindJsonNumber { return ToBool(item); }
    if AnyKind(item) == AnyKindExtension {
        let _, timestamp_ok = ToTime(item);
        return timestamp_ok;
    }
    let text, text_ok = AnyAsString(item);
    if text_ok {
        let normalized = ToLowerAscii(trim(text));
        return !(normalized.len == 0 || normalized == "0" || normalized == "f" || normalized == "false");
    }
    return false;
}

// AnyMapSetString replaces all duplicate string keys at the first position,
// or appends key when it was absent.
fn AnyMapSetString(value: Any&, key: const u8[:], item: Any&) -> bool {
    let encoded = AnyToMsgp(value);
    let count, offset, valid = S::MsgpMapHeaderAt(encoded, 0);
    if !valid || AnyKind(value) != AnyKindMap || !AnyIsValid(item) { return false; }
    var builder = AnyMapBegin();
    var cursor = offset;
    var replaced = false;
    for _ in count {
        let map_key, key_valid = S::MsgpReadValue(encoded, cursor);
        if !key_valid { return false; }
        let map_value, item_valid = S::MsgpReadValue(encoded, map_key.next);
        if !item_valid { return false; }
        let decoded_key, decoded_key_ok = AnyFromMsgp(encoded[cursor..map_key.next]);
        if !decoded_key_ok { return false; }
        let key_text, is_string = AnyAsString(decoded_key);
        if is_string && key_text == key {
            if !replaced {
                S::MsgpAppendString(builder.items, key);
                if !any_append_msgp(builder.items, item) { return false; }
                builder.count++;
                replaced = true;
            }
        } else {
            builder.items.append(encoded[cursor..map_value.next]);
            builder.count++;
        }
        cursor = map_value.next;
    }
    if !replaced && !AnyMapAppendString(builder, key, item) { return false; }
    let updated = AnyMapFinish(builder);
    value = copy(updated);
    return true;
}

// AnyMapDeleteString removes all entries with the requested string key.
fn AnyMapDeleteString(value: Any&, key: const u8[:]) -> bool {
    let encoded = AnyToMsgp(value);
    let count, offset, valid = S::MsgpMapHeaderAt(encoded, 0);
    if !valid || AnyKind(value) != AnyKindMap { return false; }
    var builder = AnyMapBegin();
    var cursor = offset;
    var removed = false;
    for _ in count {
        let map_key, key_valid = S::MsgpReadValue(encoded, cursor);
        if !key_valid { return false; }
        let map_value, item_valid = S::MsgpReadValue(encoded, map_key.next);
        if !item_valid { return false; }
        let decoded_key, decoded_key_ok = AnyFromMsgp(encoded[cursor..map_key.next]);
        if !decoded_key_ok { return false; }
        let key_text, is_string = AnyAsString(decoded_key);
        if is_string && key_text == key {
            removed = true;
        } else {
            builder.items.append(encoded[cursor..map_value.next]);
            builder.count++;
        }
        cursor = map_value.next;
    }
    if removed {
        let updated = AnyMapFinish(builder);
        value = copy(updated);
    }
    return removed;
}

// AnyToJson emits compact JSON with Go-compatible key ordering and escaping.
fn AnyToJson(value: Any&) -> u8[>..], bool {
    if !AnyIsValid(value) { return [], false; }
    var output: u8[>..] = [];
    if !x_any_json_append_compact_json(value, output) { return [], false; }
    return output, true;
}

fn x_any_json_utf8_sequence_len(value: const u8[:], offset: i64) -> i64, bool {
    if offset < 0 || offset >= value.len { return 0, false; }
    let first = value[offset];
    if first <= 0x7F { return 1, true; }
    if first >= 0xC2 && first <= 0xDF {
        if offset + 1 < value.len && value[offset + 1] >= 0x80 && value[offset + 1] <= 0xBF { return 2, true; }
        return 1, false;
    }
    if first == 0xE0 {
        if offset + 2 < value.len && value[offset + 1] >= 0xA0 && value[offset + 1] <= 0xBF
            && value[offset + 2] >= 0x80 && value[offset + 2] <= 0xBF { return 3, true; }
        return 1, false;
    }
    if (first >= 0xE1 && first <= 0xEC) || (first >= 0xEE && first <= 0xEF) {
        if offset + 2 < value.len && value[offset + 1] >= 0x80 && value[offset + 1] <= 0xBF
            && value[offset + 2] >= 0x80 && value[offset + 2] <= 0xBF { return 3, true; }
        return 1, false;
    }
    if first == 0xED {
        if offset + 2 < value.len && value[offset + 1] >= 0x80 && value[offset + 1] <= 0x9F
            && value[offset + 2] >= 0x80 && value[offset + 2] <= 0xBF { return 3, true; }
        return 1, false;
    }
    if first == 0xF0 {
        if offset + 3 < value.len && value[offset + 1] >= 0x90 && value[offset + 1] <= 0xBF
            && value[offset + 2] >= 0x80 && value[offset + 2] <= 0xBF
            && value[offset + 3] >= 0x80 && value[offset + 3] <= 0xBF { return 4, true; }
        return 1, false;
    }
    if first >= 0xF1 && first <= 0xF3 {
        if offset + 3 < value.len && value[offset + 1] >= 0x80 && value[offset + 1] <= 0xBF
            && value[offset + 2] >= 0x80 && value[offset + 2] <= 0xBF
            && value[offset + 3] >= 0x80 && value[offset + 3] <= 0xBF { return 4, true; }
        return 1, false;
    }
    if first == 0xF4 {
        if offset + 3 < value.len && value[offset + 1] >= 0x80 && value[offset + 1] <= 0x8F
            && value[offset + 2] >= 0x80 && value[offset + 2] <= 0xBF
            && value[offset + 3] >= 0x80 && value[offset + 3] <= 0xBF { return 4, true; }
        return 1, false;
    }
    return 1, false;
}

fn x_any_json_normalized_utf8_length(value: const u8[:]) -> i64 {
    var length: i64 = 0;
    var offset = 0;
    while offset < value.len {
        let sequence_length, valid = x_any_json_utf8_sequence_len(value, offset);
        if valid {
            length += sequence_length;
            offset += sequence_length;
        } else {
            length += 3;
            offset++;
        }
    }
    return length;
}

fn x_any_json_append_normalized_utf8(output: u8[>..]&, value: const u8[:]) {
    var offset = 0;
    while offset < value.len {
        let length, valid = x_any_json_utf8_sequence_len(value, offset);
        if valid {
            output.append(value[offset..offset + length]);
            offset += length;
        } else {
            output.append("\xEF\xBF\xBD");
            offset++;
        }
    }
}

fn x_any_json_append_msgp_string(output: u8[>..]&, value: const u8[:]) -> bool {
    let length = x_any_json_normalized_utf8_length(value);
    if length <= 31 { output.push(0xA0 | (length as! u8)); }
    else if length <= 0xFF { output.push(0xD9); output.push(length as! u8); }
    else if length <= 0xFFFF {
        output.push(0xDA);
        binary::write_u16be(output, length as! u16);
    } else if length <= 0xFFFFFFFF {
        output.push(0xDB);
        binary::write_u32be(output, length as! u32);
    } else { return false; }
    x_any_json_append_normalized_utf8(output, value);
    return true;
}

fn x_any_json_normalized_utf8_equal(left: const u8[:], right: const u8[:]) -> bool {
    let replacement = "\xEF\xBF\xBD";
    var left_offset = 0;
    var right_offset = 0;
    while left_offset < left.len && right_offset < right.len {
        let left_length, left_valid = x_any_json_utf8_sequence_len(left, left_offset);
        let right_length, right_valid = x_any_json_utf8_sequence_len(right, right_offset);
        let normalized_left_length = if left_valid { left_length } else { 3 };
        let normalized_right_length = if right_valid { right_length } else { 3 };
        if normalized_left_length != normalized_right_length { return false; }
        for byte_index in normalized_left_length {
            let left_byte = if left_valid { left[left_offset + byte_index] } else { replacement[byte_index] };
            let right_byte = if right_valid { right[right_offset + byte_index] } else { replacement[byte_index] };
            if left_byte != right_byte { return false; }
        }
        left_offset += if left_valid { left_length } else { 1 };
        right_offset += if right_valid { right_length } else { 1 };
    }
    return left_offset == left.len && right_offset == right.len;
}

fn x_any_json_map_last_key_index(source: const u8[:], map_offset: i64, wanted: const u8[:]) -> i64 {
    let count, cursor_start, header_valid = S::MsgpMapHeaderAt(source, map_offset);
    if !header_valid { return -1; }
    var cursor = cursor_start;
    var last_index: i64 = -1;
    for index in count {
        let key, key_valid = S::MsgpReadValue(source, cursor);
        if !key_valid || key.kind != AnyKindString { return -1; }
        let key_end = key.bytes_start + key.bytes_len;
        if key.bytes_start < 0 || key_end > source.len { return -1; }
        if x_any_json_normalized_utf8_equal(source[key.bytes_start..key_end], wanted) { last_index = index; }
        let child, child_valid = S::MsgpReadValue(source, key.next);
        if !child_valid { return -1; }
        cursor = child.next;
    }
    return last_index;
}

recursive fn x_any_json_normalize_parsed_msgp(
    source: const u8[:], offset: i64, output: u8[>..]&, depth: i64,
) -> i64, bool {
    if depth > 64 { return offset, false; }
    let value, valid = S::MsgpReadValue(source, offset);
    if !valid { return offset, false; }
    if value.kind == AnyKindInt {
        any_msgp_append_int64(output, value.signed);
        return value.next, true;
    }
    if value.kind == AnyKindUInt {
        any_msgp_append_uint64(output, value.unsigned);
        return value.next, true;
    }
    if value.kind == AnyKindString {
        let start = value.bytes_start;
        let end = start + value.bytes_len;
        if start < 0 || end > source.len { return offset, false; }
        if !x_any_json_append_msgp_string(output, source[start..end]) { return offset, false; }
        return value.next, true;
    }
    if value.kind == AnyKindArray {
        var count, cursor, header_valid = S::MsgpArrayHeaderAt(source, offset);
        if !header_valid { return offset, false; }
        S::MsgpAppendArrayHeader(output, count);
        for _ in count {
            let child, child_valid = x_any_json_normalize_parsed_msgp(source, cursor, output, depth + 1);
            if !child_valid || child <= cursor { return offset, false; }
            cursor = child;
        }
        return value.next, cursor == value.next;
    }
    if value.kind == AnyKindMap {
        var count, cursor_start, header_valid = S::MsgpMapHeaderAt(source, offset);
        if !header_valid { return offset, false; }
        var cursor = cursor_start;
        var unique_count: i64 = 0;
        for index in count {
            let key, key_valid = S::MsgpReadValue(source, cursor);
            if !key_valid || key.kind != AnyKindString { return offset, false; }
            let key_end = key.bytes_start + key.bytes_len;
            if key.bytes_start < 0 || key_end > source.len { return offset, false; }
            if x_any_json_map_last_key_index(source, offset, source[key.bytes_start..key_end]) == index {
                unique_count++;
            }
            let child, child_valid = S::MsgpReadValue(source, key.next);
            if !child_valid { return offset, false; }
            cursor = child.next;
        }
        if cursor != value.next { return offset, false; }
        S::MsgpAppendMapHeader(output, unique_count);
        cursor = cursor_start;
        for index in count {
            let key, key_valid = S::MsgpReadValue(source, cursor);
            if !key_valid || key.kind != AnyKindString { return offset, false; }
            let key_end = key.bytes_start + key.bytes_len;
            if key.bytes_start < 0 || key_end > source.len { return offset, false; }
            let child, child_valid = S::MsgpReadValue(source, key.next);
            if !child_valid { return offset, false; }
            if x_any_json_map_last_key_index(source, offset, source[key.bytes_start..key_end]) == index {
                if !x_any_json_append_msgp_string(output, source[key.bytes_start..key_end]) { return offset, false; }
                let child_end, normalized = x_any_json_normalize_parsed_msgp(source, key.next, output, depth + 1);
                if !normalized || child_end != child.next { return offset, false; }
            }
            cursor = child.next;
        }
        return value.next, true;
    }
    output.append(source[offset..value.next]);
    return value.next, true;
}

fn AnyFromJson(source: const u8[:]) -> Any, bool {
    var tree = S::JsonTree { .. };
    if !S::JsonParseTree(tree, source) { return Any { .. }, false; }
    let encoded, encoded_ok = S::JsonTreeToMsgp(tree);
    if !encoded_ok { return Any { .. }, false; }
    var normalized: u8[>..] = [];
    let end, normalized_ok = x_any_json_normalize_parsed_msgp(encoded, 0, normalized, 0);
    if !normalized_ok || end != encoded.len { return Any { .. }, false; }
    return AnyFromMsgp(normalized);
}

// AnyFromJsonNode converts a node from Goose's standard JSON parser to an
// owned X::Any value. Nonnegative integers become UInt and negative values
// become Int. The standard parser has already rounded values outside its
// signed i64 range to f64, and it does not retain negative zero's sign. A
// null node reference is invalid, while a JSON null node is valid.
fn AnyFromJsonNode(node: json::Node?) -> Any, bool {
    guard node else { return Any { .. }, false; }
    var current: json::Node? = null;
    current .= node;
    var encoded:          u8[>..]         = [];
    var child_counts:     i64[64]         = [0; 64];
    var after_containers: json::Node?[64] = [null; 64];
    var parent_is_object: bool[64]        = [false; 64];
    var depth:            i64             = 0;
    var root_pending = true;
    loop {
        guard current && depth <= 64 else { return Any { .. }, false; }
        if depth > 0 {
            let parent = depth - 1;
            if child_counts[parent] <= 0 { return Any { .. }, false; }
            if parent_is_object[parent] { S::MsgpAppendString(encoded, current.key); }
            child_counts[parent]--;
        }
        var following: json::Node? = null;
        if !root_pending { following .= current.next; }
        root_pending = false;
        match current.val {
            Null => { S::MsgpAppendNil(encoded); },
            Bool value => { S::MsgpAppendBool(encoded, value.v); },
            Int value => {
                let item = if value.v >= 0 { AnyUInt(value.v as! u64) } else { AnyInt(value.v) };
                if !any_append_msgp(encoded, item) { return Any { .. }, false; }
            },
            Num value => {
                let item = AnyFloat(value.v);
                if !any_append_msgp(encoded, item) { return Any { .. }, false; }
            },
            Str value => { S::MsgpAppendString(encoded, value.s); },
            Arr value => {
                S::MsgpAppendArrayHeader(encoded, value.count);
                if value.count > 0 {
                    if depth >= 64 { return Any { .. }, false; }
                    child_counts[depth] = value.count;
                    after_containers[depth] .= following;
                    parent_is_object[depth] = false;
                    depth++;
                    current .= current.first;
                    continue;
                }
            },
            Obj value => {
                S::MsgpAppendMapHeader(encoded, value.count);
                if value.count > 0 {
                    if depth >= 64 { return Any { .. }, false; }
                    child_counts[depth] = value.count;
                    after_containers[depth] .= following;
                    parent_is_object[depth] = true;
                    depth++;
                    current .= current.first;
                    continue;
                }
            },
        }
        current .= following;
        while depth > 0 && child_counts[depth - 1] == 0 {
            if current { return Any { .. }, false; }
            current .= after_containers[depth - 1];
            depth--;
        }
        if depth == 0 {
            if current { return Any { .. }, false; }
            var normalized: u8[>..] = [];
            let end, normalized_ok = x_any_json_normalize_parsed_msgp(encoded, 0, normalized, 0);
            if !normalized_ok || end != encoded.len { return Any { .. }, false; }
            return AnyFromMsgp(normalized);
        }
    }
}

fn x_any_json_append_exact_number(output: u8[>..]&, token: const u8[:]) -> bool {
    if !x_any_json_number_text_valid(token) { return false; }
    let has_fraction_or_exponent = find(token, ".") >= 0 || find(token, "e") >= 0 || find(token, "E") >= 0;
    if !has_fraction_or_exponent && token != "-0" {
        if token[0] == '-' {
            let signed, valid = parse_int(token, 10);
            if valid { any_msgp_append_int64(output, signed); return true; }
        } else {
            let signed, signed_valid = parse_int(token, 10);
            if signed_valid { any_msgp_append_int64(output, signed); return true; }
            let unsigned, unsigned_valid = parse_uint(token, 10);
            if unsigned_valid { any_msgp_append_uint64(output, unsigned); return true; }
        }
    }
    S::MsgpAppendExtension(output, AnyJsonNumberExtension, token);
    return true;
}

fn x_any_json_append_next_exact_number(
    output: u8[>..]&, number_tokens: A::StringList&, number_index: i64&,
) -> bool {
    if number_index < 0 || number_index >= A::StringListLen(number_tokens) { return false; }
    let token = A::StringListAt(number_tokens, number_index);
    number_index++;
    return x_any_json_append_exact_number(output, token);
}

recursive fn x_any_json_tree_append_exact_msgp(
    output: u8[>..]&, node: json::Node?, number_tokens: A::StringList&, number_index: i64&, depth: i64,
) -> bool {
    guard node else { return false; }
    if depth > 64 { return false; }
    match node.val {
        Null => { S::MsgpAppendNil(output); },
        Bool value => { S::MsgpAppendBool(output, value.v); },
        Int _ => { return x_any_json_append_next_exact_number(output, number_tokens, number_index); },
        Num _ => { return x_any_json_append_next_exact_number(output, number_tokens, number_index); },
        Str value => { S::MsgpAppendString(output, value.s); },
        Arr value => {
            S::MsgpAppendArrayHeader(output, value.count);
            var child = node.first;
            var count: i64 = 0;
            while child {
                if count >= value.count
                    || !x_any_json_tree_append_exact_msgp(output, child, number_tokens, number_index, depth + 1) {
                    return false;
                }
                child .= child.next;
                count++;
            }
            if count != value.count { return false; }
        },
        Obj value => {
            S::MsgpAppendMapHeader(output, value.count);
            var child = node.first;
            var count: i64 = 0;
            while child {
                if count >= value.count { return false; }
                S::MsgpAppendString(output, child.key);
                if !x_any_json_tree_append_exact_msgp(output, child, number_tokens, number_index, depth + 1) {
                    return false;
                }
                child .= child.next;
                count++;
            }
            if count != value.count { return false; }
        },
    }
    return true;
}

// AnyFromJsonExact preserves JSON numeric values without routing them through
// Float64: signed/unsigned 64-bit integer tokens stay integers, while decimal,
// exponent, and out-of-range integer tokens retain their spelling as AnyKindJsonNumber.
fn AnyFromJsonExact(source: const u8[:]) -> Any, bool {
    var tree = S::JsonTree { .. };
    if !S::JsonParseTree(tree, source) { return Any { .. }, false; }
    let number_tokens, tokens_valid = S::JsonTreeNumberTokens(tree);
    if !tokens_valid { return Any { .. }, false; }
    var encoded:      u8[>..] = [];
    var number_index: i64     = 0;
    if !x_any_json_tree_append_exact_msgp(encoded, S::JsonTreeRoot(tree), number_tokens, number_index, 0)
        || number_index != A::StringListLen(number_tokens) { return Any { .. }, false; }
    var normalized: u8[>..] = [];
    let end, normalized_ok = x_any_json_normalize_parsed_msgp(encoded, 0, normalized, 0);
    if !normalized_ok || end != encoded.len { return Any { .. }, false; }
    return AnyFromMsgp(normalized);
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

// AnyStringMapFromJson follows Go's map[string]any JSON decoder contract.
// JSON null is retained as AnyNull and JSON numbers become Float64.
fn AnyStringMapFromJson(source: const u8[:]) -> Any, bool {
    let float_json = x_any_json_numbers_as_float(source);
    let value, valid = AnyFromJson(float_json);
    if !valid { return Any { .. }, false; }
    let kind = AnyKind(value);
    if kind == AnyKindNil { return value, true; }
    if kind != AnyKindMap { return Any { .. }, false; }
    return value, true;
}

// AnyStringMapFromMsgp matches Go's map[string]any MessagePack reader: it
// accepts nil roots, string/binary/nil keys, and bytes after the first value.
fn AnyStringMapFromMsgp(source: const u8[:]) -> Any, bool {
    let tree, valid = S::MsgpAsMapTree(source);
    if !valid { return Any { .. }, false; }
    let root, root_valid = S::MsgpTreeRoot(tree);
    if !root_valid { return Any { .. }, false; }
    return AnyFromMsgpTree(tree, root);
}

// AnyObjectArrayFromJson validates the []map[string]any JSON shape and returns
// one owned dynamic array. A null root is returned as AnyNull; nested values
// remain owned by the result. Like encoding/json decoding into any, JSON
// numbers are represented as Float64, including integers outside u64 range
// when their Float64 value is finite.
fn x_any_json_numbers_as_float(source: const u8[:]) -> u8[>..] {
    var output: u8[>..] = [];
    var offset: i64     = 0;
    while offset < source.len {
        let byte = source[offset];
        if byte == '"' {
            let start = offset;
            offset++;
            while offset < source.len {
                if source[offset] == '\\' {
                    offset += 2;
                } else if source[offset] == '"' {
                    offset++;
                    break;
                } else {
                    offset++;
                }
            }
            output.append(source[start..min(offset, source.len)]);
        } else if byte == '-' || (byte >= '0' && byte <= '9') {
            let start = offset;
            while offset < source.len {
                let token_byte = source[offset];
                if token_byte == ',' || token_byte == ']' || token_byte == '}'
                    || token_byte == ' ' || token_byte == '\t' || token_byte == '\r' || token_byte == '\n' { break; }
                offset++;
            }
            let token = source[start..offset];
            output.append(token);
            if find(token, ".") < 0 && find(token, "e") < 0 && find(token, "E") < 0 {
                output.append(".0");
            }
        } else {
            output.push(byte);
            offset++;
        }
    }
    return output;
}

fn AnyObjectArrayFromJson(source: const u8[:]) -> Any, bool {
    let float_json = x_any_json_numbers_as_float(source);
    let value, valid = AnyFromJson(float_json);
    if !valid { return Any { .. }, false; }
    let kind = AnyKind(value);
    if kind == AnyKindNil { return value, true; }
    if kind != AnyKindArray { return Any { .. }, false; }
    let count, array_valid = AnyArrayLen(value);
    if !array_valid { return Any { .. }, false; }
    for index in count {
        let item, item_valid = AnyArrayAt(value, index);
        if !item_valid { return Any { .. }, false; }
        let item_kind = AnyKind(item);
        if item_kind != AnyKindNil && item_kind != AnyKindMap { return Any { .. }, false; }
    }
    return value, true;
}

// AnyObjectArrayFromMsgp returns one owned dynamic array whose elements are
// maps or nil. AnyMapGetString applies Go's string/binary/nil key conversion
// and last-duplicate-wins lookup; only the first MessagePack value is read.
fn AnyObjectArrayFromMsgp(source: const u8[:]) -> Any, bool {
    let tree, valid = S::MsgpAsObjArrTree(source);
    if !valid { return Any { .. }, false; }
    let root, root_valid = S::MsgpTreeRoot(tree);
    if !root_valid { return Any { .. }, false; }
    return AnyFromMsgpTree(tree, root);
}

// The names below mirror S's Go dynamic-decoder helpers. The X namespace owns
// dynamic values, so callers receive X::Any instead of Go interface values.
fn JsonAsMap(source: const u8[:]) -> Any, bool {
    return AnyStringMapFromJson(source);
}

fn MsgpAsMap(source: const u8[:]) -> Any, bool {
    return AnyStringMapFromMsgp(source);
}

fn JsonToMap(source: const u8[:]) -> Any {
    let value, valid = AnyStringMapFromJson(source);
    if valid { return value; }
    var empty = AnyMapBegin();
    return AnyMapFinish(empty);
}

fn MsgpToMap(source: const u8[:]) -> Any {
    let value, valid = AnyStringMapFromMsgp(source);
    if valid { return value; }
    var empty = AnyMapBegin();
    return AnyMapFinish(empty);
}

fn JsonAsArr(source: const u8[:]) -> Any, bool {
    return AnyDynamicArrayFromJson(source);
}

fn MsgpAsArr(source: const u8[:]) -> Any, bool {
    return AnyDynamicArrayFromMsgp(source);
}

fn JsonToArr(source: const u8[:]) -> Any {
    let value, valid = AnyDynamicArrayFromJson(source);
    if valid { return value; }
    return AnyEmptyArray();
}

fn MsgpToArr(source: const u8[:]) -> Any {
    let value, valid = AnyDynamicArrayFromMsgp(source);
    if valid { return value; }
    return AnyEmptyArray();
}

fn JsonAsObjArr(source: const u8[:]) -> Any, bool {
    return AnyObjectArrayFromJson(source);
}

fn MsgpAsObjArr(source: const u8[:]) -> Any, bool {
    return AnyObjectArrayFromMsgp(source);
}

fn JsonToObjArr(source: const u8[:]) -> Any {
    let value, valid = AnyObjectArrayFromJson(source);
    if valid { return value; }
    return AnyEmptyArray();
}

fn MsgpToObjArr(source: const u8[:]) -> Any {
    let value, valid = AnyObjectArrayFromMsgp(source);
    if valid { return value; }
    return AnyEmptyArray();
}

fn AnyMapToJson(value: Any&) -> u8[>..], bool {
    if AnyKind(value) != AnyKindMap { return [], false; }
    return AnyToJson(value);
}

fn x_any_json_pretty_indent(output: u8[>..]&, depth: i64) {
    for _ in depth { output.append("  "); }
}

fn x_any_json_pretty_append_string(output: u8[>..]&, value: const u8[:]) {
    output.append(A::JsonString(value));
}

// The dynamic JSON encoder shares A's Go-compatible float notation.
fn x_any_json_pretty_append_number(output: u8[>..]&, value: f64) {
    output.append(A::JsonFloat(value));
}

fn x_any_json_pretty_key_text(source: const u8[:], key: S::MsgpValue) -> u8[>..], bool {
    var text: u8[>..] = [];
    if key.kind == AnyKindNil { return text, true; }
    if key.kind == AnyKindInt { text.append(I::ToS(key.signed)); return text, true; }
    if key.kind == AnyKindUInt { text.append(I::UToS(key.unsigned)); return text, true; }
    if key.kind == AnyKindString || key.kind == AnyKindBinary {
        let start = key.bytes_start;
        let end = start + key.bytes_len;
        if start < 0 || end > source.len { return [], false; }
        text.append(source[start..end]);
        return text, true;
    }
    return [], false;
}

fn x_any_json_pretty_string_less(left: const u8[:], right: const u8[:]) -> bool {
    let shared_length = min(left.len, right.len);
    for index in shared_length {
        if left[index] != right[index] { return left[index] < right[index]; }
    }
    return left.len < right.len;
}

fn x_any_json_pretty_key_compare(source: const u8[:], left_offset: i64, right_offset: i64) -> i64, bool {
    let left, left_valid = S::MsgpReadValue(source, left_offset);
    let right, right_valid = S::MsgpReadValue(source, right_offset);
    if !left_valid || !right_valid { return 0, false; }
    let left_text, left_text_valid = x_any_json_pretty_key_text(source, left);
    let right_text, right_text_valid = x_any_json_pretty_key_text(source, right);
    if !left_text_valid || !right_text_valid { return 0, false; }
    if x_any_json_pretty_string_less(left_text, right_text) { return -1, true; }
    if x_any_json_pretty_string_less(right_text, left_text) { return 1, true; }
    return 0, true;
}

fn x_any_json_pretty_append_scalar(
    source: const u8[:], offset: i64, value: S::MsgpValue, output: u8[>..]&,
) -> bool {
    if value.kind == AnyKindNil { output.append("null"); return true; }
    if value.kind == AnyKindBool { json::format_bool(output, value.boolean); return true; }
    if value.kind == AnyKindInt { json::format_int(output, value.signed); return true; }
    if value.kind == AnyKindUInt { output.append(I::UToS(value.unsigned)); return true; }
    if value.kind == AnyKindFloat {
        if value.floating != value.floating
            || value.floating > 1.7976931348623157e308
            || value.floating < -1.7976931348623157e308 { return false; }
        if source[offset] == 0xCA {
            // Keep float32's shortest decimal before applying JSON notation rules.
            let float32_text = str(value.floating as! f32);
            let float32_value, parsed = parse_flt(float32_text);
            if !parsed { return false; }
            x_any_json_pretty_append_number(output, float32_value);
            return true;
        }
        x_any_json_pretty_append_number(output, value.floating);
        return true;
    }
    if value.kind == AnyKindExtension && value.extension_type == AnyJsonNumberExtension {
        let start = value.bytes_start;
        let end = start + value.bytes_len;
        if start < 0 || end > source.len { return false; }
        let number_text = source[start..end];
        if !x_any_json_number_text_valid(number_text) { return false; }
        output.append(number_text);
        return true;
    }
    if value.kind == AnyKindString {
        let start = value.bytes_start;
        let end = start + value.bytes_len;
        if start < 0 || end > source.len { return false; }
        x_any_json_pretty_append_string(output, source[start..end]);
        return true;
    }
    if value.kind == AnyKindExtension && value.extension_type == -1 {
        let timestamp, valid = x_any_timestamp_from_msgpack_value(source, value);
        if !valid { return false; }
        let text, text_valid = x_any_timestamp_rfc3339(timestamp);
        if !text_valid { return false; }
        x_any_json_pretty_append_string(output, text);
        return true;
    }
    if value.kind == AnyKindBinary {
        let start = value.bytes_start;
        let end = start + value.bytes_len;
        if start < 0 || end > source.len { return false; }
        var encoded: u8[>..] = [];
        base64::encode(encoded, source[start..end]);
        x_any_json_pretty_append_string(output, encoded);
        return true;
    }
    return false;
}

recursive fn x_any_json_pretty_render(source: const u8[:], offset: i64, output: u8[>..]&, depth: i64) -> i64, bool {
    if depth > 64 { return offset, false; }
    let value, valid = S::MsgpReadValue(source, offset);
    if !valid { return offset, false; }
    if value.kind == AnyKindArray {
        var count, cursor, header_valid = S::MsgpArrayHeaderAt(source, offset);
        if !header_valid { return offset, false; }
        if count == 0 { output.append("[]"); return value.next, true; }
        output.append("[\n");
        for index in count {
            x_any_json_pretty_indent(output, depth + 1);
            let child, child_valid = S::MsgpReadValue(source, cursor);
            if !child_valid { return offset, false; }
            let child_end, rendered = x_any_json_pretty_render(source, cursor, output, depth + 1);
            if !rendered || child_end != child.next { return offset, false; }
            if index + 1 < count { output.push(','); }
            output.push('\n');
            cursor = child_end;
        }
        x_any_json_pretty_indent(output, depth);
        output.push(']');
        return value.next, cursor == value.next;
    }
    if value.kind == AnyKindMap {
        var count, cursor, header_valid = S::MsgpMapHeaderAt(source, offset);
        if !header_valid { return offset, false; }
        if count == 0 { output.append("{}"); return value.next, true; }
        output.append("{\n");
        var previous_key_offset:  i64 = 0;
        var previous_entry_index: i64 = -1;
        var has_previous = false;
        for output_index in count {
            var candidate_key_offset:   i64 = 0;
            var candidate_value_offset: i64 = 0;
            var candidate_entry_index:  i64 = -1;
            var candidate_found = false;
            var scan = cursor;
            for input_index in count {
                let key, key_valid = S::MsgpReadValue(source, scan);
                if !key_valid { return offset, false; }
                let value_offset = key.next;
                let child, child_valid = S::MsgpReadValue(source, value_offset);
                if !child_valid { return offset, false; }
                var eligible = true;
                if has_previous {
                    let previous_order, previous_valid = x_any_json_pretty_key_compare(source, previous_key_offset, scan);
                    if !previous_valid { return offset, false; }
                    eligible = previous_order < 0 || (previous_order == 0 && input_index > previous_entry_index);
                }
                if eligible {
                    var choose = !candidate_found;
                    if candidate_found {
                        let candidate_order, candidate_valid = x_any_json_pretty_key_compare(source, scan, candidate_key_offset);
                        if !candidate_valid { return offset, false; }
                        choose = candidate_order < 0 || (candidate_order == 0 && input_index < candidate_entry_index);
                    }
                    if choose {
                        candidate_key_offset = scan;
                        candidate_value_offset = value_offset;
                        candidate_entry_index = input_index;
                        candidate_found = true;
                    }
                }
                scan = child.next;
            }
            if !candidate_found { return offset, false; }
            x_any_json_pretty_indent(output, depth + 1);
            {
                let key, key_valid = S::MsgpReadValue(source, candidate_key_offset);
                if !key_valid { return offset, false; }
                let key_text, key_text_valid = x_any_json_pretty_key_text(source, key);
                if !key_text_valid { return offset, false; }
                x_any_json_pretty_append_string(output, key_text);
            }
            output.append(": ");
            let child, child_valid = S::MsgpReadValue(source, candidate_value_offset);
            if !child_valid { return offset, false; }
            let child_end, rendered = x_any_json_pretty_render(source, candidate_value_offset, output, depth + 1);
            if !rendered || child_end != child.next { return offset, false; }
            if output_index + 1 < count { output.push(','); }
            output.push('\n');
            previous_key_offset = candidate_key_offset;
            previous_entry_index = candidate_entry_index;
            has_previous = true;
        }
        x_any_json_pretty_indent(output, depth);
        output.push('}');
        return value.next, true;
    }
    if !x_any_json_pretty_append_scalar(source, offset, value, output) { return offset, false; }
    return value.next, true;
}

// AnyToJsonPretty mirrors Go's two-space indented JSON for explicitly
// represented X::Any values. Map keys use JSON's lexically sorted text form.
// Reflection is unavailable; non-finite floats, unsupported map keys, and
// non-timestamp MessagePack extensions are rejected. Invalid UTF-8 strings are
// replaced with U+FFFD like Go's JSON encoder.
fn AnyToJsonPretty(value: Any&) -> u8[>..], bool {
    if !AnyIsValid(value) { return [], false; }
    let source = AnyToMsgp(value);
    if source.len == 0 { return [], false; }
    let end, valid = S::MsgpValueEnd(source, 0);
    if !valid || end != source.len { return [], false; }
    var output: u8[>..] = [];
    let rendered_end, rendered = x_any_json_pretty_render(source, 0, output, 0);
    if !rendered || rendered_end != source.len { return [], false; }
    return output, true;
}

fn AnyArrayToJsonPretty(values: AnyArray&) -> u8[>..], bool {
    let encoded, encoded_valid = AnyArrayToMsgpChecked(values);
    if !encoded_valid { return [], false; }
    let value, valid = AnyFromMsgp(encoded);
    if !valid { return [], false; }
    return AnyToJsonPretty(value);
}

fn ToJsonPretty(value: u8[:]) -> u8[>..] { return ToJson(value); }
fn ToJsonPretty(value: i64) -> u8[>..] { return ToJson(value); }
fn ToJsonPretty(value: u8) -> u8[>..] { return ToJson(value); }
fn ToJsonPretty(value: u16) -> u8[>..] { return ToJson(value); }
fn ToJsonPretty(value: u32) -> u8[>..] { return ToJson(value); }
fn ToJsonPretty(value: u64) -> u8[>..] { return ToJson(value); }
fn ToJsonPretty(value: f32) -> u8[>..] { return ToJson(value); }
fn ToJsonPretty(value: f64) -> u8[>..] { return ToJson(value); }
fn ToJsonPretty(value: bool) -> u8[>..] { return ToJson(value); }

// ToJsonPretty is the Go-named entry point for explicitly represented values.
fn ToJsonPretty(value: Any&) -> u8[>..], bool {
    return AnyToJsonPretty(value);
}

fn ToJsonPretty(values: AnyArray&) -> u8[>..], bool {
    return AnyArrayToJsonPretty(values);
}

fn ToJsonPretty(values: A::MSX&) -> u8[>..], bool {
    return MSXToJsonPretty(values);
}

fn x_any_json5_map_key_mode(source: const u8[:], offset: i64) -> i64, bool {
    var count, cursor, valid = S::MsgpMapHeaderAt(source, offset);
    if !valid { return 0, false; }
    if count == 0 { return 1, true; }
    var mode: i64 = 0;
    for _ in count {
        let key, key_valid = S::MsgpReadValue(source, cursor);
        if !key_valid { return 0, false; }
        var key_mode: i64 = 0;
        if key.kind == AnyKindString { key_mode = 1; }
        else if key.kind == AnyKindInt { key_mode = 2; }
        else if key.kind == AnyKindUInt { key_mode = 3; }
        else { return 0, false; }
        if mode != 0 && mode != key_mode { return 0, false; }
        mode = key_mode;
        let child, child_valid = S::MsgpReadValue(source, key.next);
        if !child_valid { return 0, false; }
        cursor = child.next;
    }
    let map_value, map_valid = S::MsgpReadValue(source, offset);
    return mode, map_valid && map_value.next == cursor;
}

fn x_any_json_append_compact_json(value: Any&, output: u8[>..]&) -> bool {
    let pretty, valid = AnyToJsonPretty(value);
    if !valid { return false; }
    var in_string = false;
    var escaped = false;
    for index in pretty.len {
        let byte = pretty[index];
        if in_string {
            output.push(byte);
            if escaped { escaped = false; }
            else if byte == '\\' { escaped = true; }
            else if byte == '"' { in_string = false; }
        } else if byte == '"' {
            in_string = true;
            output.push(byte);
        } else if byte != ' ' && byte != '\n' && byte != '\r' && byte != '\t' {
            output.push(byte);
        }
    }
    return !in_string;
}

recursive fn x_any_json5_render(source: const u8[:], offset: i64, output: u8[>..]&, depth: i64) -> i64, bool {
    if depth > 64 { return offset, false; }
    let value, valid = S::MsgpReadValue(source, offset);
    if !valid { return offset, false; }
    if value.kind == AnyKindNil { output.append("''"); return value.next, true; }
    if value.kind == AnyKindBool { json::format_bool(output, value.boolean); return value.next, true; }
    if value.kind == AnyKindInt { output.append(I::ToS(value.signed)); return value.next, true; }
    if value.kind == AnyKindUInt { output.append(I::UToS(value.unsigned)); return value.next, true; }
    if value.kind == AnyKindFloat { output.append(F::ToS(value.floating)); return value.next, true; }
    if value.kind == AnyKindExtension && value.extension_type == AnyJsonNumberExtension {
        let start = value.bytes_start;
        let end = start + value.bytes_len;
        if start < 0 || end > source.len { return offset, false; }
        let number_text = source[start..end];
        if !x_any_json_number_text_valid(number_text) { return offset, false; }
        output.append(number_text);
        return value.next, true;
    }
    if value.kind == AnyKindString || value.kind == AnyKindBinary {
        let start = value.bytes_start;
        let end = start + value.bytes_len;
        if start < 0 || end > source.len { return offset, false; }
        output.append(S::ZJJ(source[start..end]));
        return value.next, true;
    }
    if value.kind == AnyKindExtension && value.extension_type == -1 {
        let timestamp, timestamp_valid = x_any_timestamp_from_msgpack_value(source, value);
        if !timestamp_valid { return offset, false; }
        let text, text_valid = x_any_timestamp_rfc3339(timestamp);
        if !text_valid { return offset, false; }
        json::format_string(output, text);
        return value.next, true;
    }
    if value.kind == AnyKindArray {
        let array, array_valid = AnyFromMsgp(source[offset..value.next]);
        if !array_valid { return offset, false; }
        if !x_any_json_append_compact_json(array, output) { return offset, false; }
        return value.next, true;
    }
    if value.kind == AnyKindMap {
        let mode, mode_valid = x_any_json5_map_key_mode(source, offset);
        if !mode_valid { return offset, false; }
        if mode != 2 {
            let map, map_valid = AnyFromMsgp(source[offset..value.next]);
            if !map_valid { return offset, false; }
            if !x_any_json_append_compact_json(map, output) { return offset, false; }
            return value.next, true;
        }
        var count, cursor, header_valid = S::MsgpMapHeaderAt(source, offset);
        if !header_valid { return offset, false; }
        output.push('{');
        for index in count {
            let key, key_valid = S::MsgpReadValue(source, cursor);
            if !key_valid { return offset, false; }
            if index > 0 { output.push(','); }
            if key.kind == AnyKindInt { output.append(I::ToS(key.signed)); }
            else if key.kind == AnyKindUInt { output.append(I::UToS(key.unsigned)); }
            else { return offset, false; }
            output.push(':');
            let child, child_valid = S::MsgpReadValue(source, key.next);
            if !child_valid { return offset, false; }
            let child_end, rendered = x_any_json5_render(source, key.next, output, depth + 1);
            if !rendered || child_end != child.next { return offset, false; }
            cursor = child_end;
        }
        output.push('}');
        return value.next, cursor == value.next;
    }
    return offset, false;
}

// AnyToJson5 follows the Go X.ToJson5 branches for explicitly represented
// values: arrays and string-keyed maps use compact JSON, signed integer-keyed
// maps keep bare keys and recursively format their values, and unsigned-keyed
// maps use JSON's quoted keys. It cannot infer
// Go's original static map type or reflect over structs; mixed/unsupported map
// keys and non-timestamp MessagePack extensions return valid=false.
fn AnyToJson5(value: Any&) -> u8[>..], bool {
    if !AnyIsValid(value) { return [], false; }
    let source = AnyToMsgp(value);
    if source.len == 0 { return [], false; }
    let end, valid = S::MsgpValueEnd(source, 0);
    if !valid || end != source.len { return [], false; }
    var output: u8[>..] = [];
    let rendered_end, rendered = x_any_json5_render(source, 0, output, 0);
    if !rendered || rendered_end != source.len { return [], false; }
    return output, true;
}

// ToJson5 is the Go-named entry point for explicitly represented values.
fn ToJson5(value: u8[:]) -> u8[>..] { return S::ZJJ(value); }
fn ToJson5(value: i64) -> u8[>..] { return I::ToS(value); }
fn ToJson5(value: i8) -> u8[>..] { return I::ToS(value); }
fn ToJson5(value: i16) -> u8[>..] { return I::ToS(value); }
fn ToJson5(value: i32) -> u8[>..] { return I::ToS(value); }
fn ToJson5(value: u8) -> u8[>..] { return I::UToS(value); }
fn ToJson5(value: u16) -> u8[>..] { return I::UToS(value); }
fn ToJson5(value: u32) -> u8[>..] { return I::UToS(value); }
fn ToJson5(value: u64) -> u8[>..] { return I::UToS(value); }
fn ToJson5(value: f32) -> u8[>..] { return F::ToS(value); }
fn ToJson5(value: f64) -> u8[>..] { return F::ToS(value); }
fn ToJson5(value: bool) -> u8[>..] { return B::ToS(value); }

fn x_json_append_dictionary_encoded(output: u8[>..]&, encoded: const u8[:]) -> bool {
    if encoded.len == 0 { return false; }
    output.append(encoded);
    return true;
}

fn x_json_append_dictionary_value(output: u8[>..]&, value: const u8[:]) -> bool {
    return x_json_append_dictionary_encoded(output, ToJson(value));
}
fn x_json_append_dictionary_value(output: u8[>..]&, value: bool) -> bool {
    return x_json_append_dictionary_encoded(output, ToJson(value));
}
fn x_json_append_dictionary_value(output: u8[>..]&, value: i8) -> bool {
    return x_json_append_dictionary_encoded(output, ToJson(value));
}
fn x_json_append_dictionary_value(output: u8[>..]&, value: i16) -> bool {
    return x_json_append_dictionary_encoded(output, ToJson(value));
}
fn x_json_append_dictionary_value(output: u8[>..]&, value: i32) -> bool {
    return x_json_append_dictionary_encoded(output, ToJson(value));
}
fn x_json_append_dictionary_value(output: u8[>..]&, value: i64) -> bool {
    return x_json_append_dictionary_encoded(output, ToJson(value));
}
fn x_json_append_dictionary_value(output: u8[>..]&, value: u8) -> bool {
    return x_json_append_dictionary_encoded(output, ToJson(value));
}
fn x_json_append_dictionary_value(output: u8[>..]&, value: u16) -> bool {
    return x_json_append_dictionary_encoded(output, ToJson(value));
}
fn x_json_append_dictionary_value(output: u8[>..]&, value: u32) -> bool {
    return x_json_append_dictionary_encoded(output, ToJson(value));
}
fn x_json_append_dictionary_value(output: u8[>..]&, value: u64) -> bool {
    return x_json_append_dictionary_encoded(output, ToJson(value));
}
fn x_json_append_dictionary_value(output: u8[>..]&, value: f32) -> bool {
    return x_json_append_dictionary_encoded(output, ToJson(value));
}
fn x_json_append_dictionary_value(output: u8[>..]&, value: f64) -> bool {
    return x_json_append_dictionary_encoded(output, ToJson(value));
}
fn x_json_append_dictionary_value(output: u8[>..]&, value: Any) -> bool {
    let encoded, valid = AnyToJson(value);
    if !valid { return false; }
    output.append(encoded);
    return true;
}

recursive fn x_json_append_dictionary_value<T>(output: u8[>..]&, values: const T[:]) -> bool {
    output.push('[');
    for index in values.len {
        if index > 0 { output.push(','); }
        let value = values[index];
        if !x_json_append_dictionary_value(output, value) { return false; }
    }
    output.push(']');
    return true;
}

fn x_json_append_typed_slice_item(output: u8[>..]&, value: f32) -> bool {
    if is_finite(value) { return x_json_append_dictionary_value(output, value); }
    return x_json_append_dictionary_encoded(output, F::ToS(value));
}
fn x_json_append_typed_slice_item<T>(output: u8[>..]&, value: T) -> bool {
    return x_json_append_dictionary_value(output, value);
}
recursive fn x_json_append_typed_slice_values<T>(output: u8[>..]&, values: const T[:]) -> bool {
    output.push('[');
    for index in values.len {
        if index > 0 { output.push(','); }
        if !x_json_append_typed_slice_item(output, values[index]) { return false; }
    }
    output.push(']');
    return true;
}

// Match Go's json.Marshal fallback for typed slices of supported scalar values.
recursive fn ToJson5<T>(values: const T[:]) -> u8[>..], bool {
    var output: u8[>..] = [];
    if !x_json_append_typed_slice_values(output, values) { return [], false; }
    return output, true;
}

fn ToJson5(values: A::StringList&) -> u8[>..], bool {
    return A::ToJson(values), true;
}

fn x_json_typed_slice_to_json<T>(values: const T[:]) -> u8[>..] {
    var output: u8[>..] = [];
    if !x_json_append_typed_slice_values(output, values) { return []; }
    return output;
}

fn x_json_typed_slice_json_to_pretty(compact: const u8[:]) -> u8[>..] {
    if compact.len == 0 { return []; }
    let decoded, decoded_valid = AnyFromJson(compact);
    if !decoded_valid { return []; }
    let pretty, pretty_valid = AnyToJsonPretty(decoded);
    if !pretty_valid { return []; }
    return pretty;
}

fn x_json_typed_slice_to_json_pretty<T>(values: const T[:]) -> u8[>..] {
    return x_json_typed_slice_json_to_pretty(x_json_typed_slice_to_json(values));
}

fn x_json_float32_slice_to_json_pretty(values: const f32[:]) -> u8[>..] {
    var output: u8[>..] = [];
    output.push('[');
    for index in values.len {
        if index == 0 { output.append("\n  "); }
        else { output.append(",\n  "); }
        let value = values[index];
        if is_finite(value) {
            let dynamic_value = AnyFloat32(value);
            let encoded, encoded_valid = AnyToJsonPretty(dynamic_value);
            if !encoded_valid { return []; }
            output.append(encoded);
        } else { output.append(F::ToS(value)); }
    }
    if values.len > 0 { output.push('\n'); }
    output.push(']');
    return output;
}

fn x_json_string_slice_to_json_pretty(values: const u8[:][:]) -> u8[>..] {
    var output: u8[>..] = [];
    output.push('[');
    for index in values.len {
        if index == 0 { output.append("\n  "); }
        else { output.append(",\n  "); }
        output.append(ToJson(values[index]));
    }
    if values.len > 0 { output.push('\n'); }
    output.push(']');
    return output;
}

fn x_json_string_list_to_json_pretty(values: A::StringList&) -> u8[>..] {
    var output: u8[>..] = [];
    let count = A::StringListLen(values);
    output.push('[');
    for index in count {
        if index == 0 { output.append("\n  "); }
        else { output.append(",\n  "); }
        output.append(ToJson(A::StringListAt(values, index)));
    }
    if count > 0 { output.push('\n'); }
    output.push(']');
    return output;
}

fn ToJson(values: i8[:]) -> u8[>..] { return x_json_typed_slice_to_json(values); }
fn ToJson(values: i16[:]) -> u8[>..] { return x_json_typed_slice_to_json(values); }
fn ToJson(values: i32[:]) -> u8[>..] { return x_json_typed_slice_to_json(values); }
fn ToJson(values: i64[:]) -> u8[>..] { return x_json_typed_slice_to_json(values); }
fn ToJson(values: u16[:]) -> u8[>..] { return x_json_typed_slice_to_json(values); }
fn ToJson(values: u32[:]) -> u8[>..] { return x_json_typed_slice_to_json(values); }
fn ToJson(values: u64[:]) -> u8[>..] { return x_json_typed_slice_to_json(values); }
fn ToJson(values: f32[:]) -> u8[>..] { return x_json_typed_slice_to_json(values); }
fn ToJson(values: f64[:]) -> u8[>..] { return x_json_typed_slice_to_json(values); }
fn ToJson(values: bool[:]) -> u8[>..] { return x_json_typed_slice_to_json(values); }
fn ToJson(values: const u8[:][:]) -> u8[>..] { return x_json_typed_slice_to_json(values); }

fn ToJson(values: A::StringList&) -> u8[>..] {
    return A::ToJson(values);
}

// Match Go's json.MarshalIndent fallback for native scalar slices. Raw bytes
// retain the existing string overload; callers can use AnyBinary for base64.
fn ToJsonPretty(values: i8[:]) -> u8[>..] { return x_json_typed_slice_to_json_pretty(values); }
fn ToJsonPretty(values: i16[:]) -> u8[>..] { return x_json_typed_slice_to_json_pretty(values); }
fn ToJsonPretty(values: i32[:]) -> u8[>..] { return x_json_typed_slice_to_json_pretty(values); }
fn ToJsonPretty(values: i64[:]) -> u8[>..] { return x_json_typed_slice_to_json_pretty(values); }
fn ToJsonPretty(values: u16[:]) -> u8[>..] { return x_json_typed_slice_to_json_pretty(values); }
fn ToJsonPretty(values: u32[:]) -> u8[>..] { return x_json_typed_slice_to_json_pretty(values); }
fn ToJsonPretty(values: u64[:]) -> u8[>..] { return x_json_typed_slice_to_json_pretty(values); }
fn ToJsonPretty(values: f32[:]) -> u8[>..] { return x_json_float32_slice_to_json_pretty(values); }
fn ToJsonPretty(values: f64[:]) -> u8[>..] { return x_json_typed_slice_to_json_pretty(values); }
fn ToJsonPretty(values: bool[:]) -> u8[>..] { return x_json_typed_slice_to_json_pretty(values); }
fn ToJsonPretty(values: const u8[:][:]) -> u8[>..] { return x_json_string_slice_to_json_pretty(values); }
fn ToJsonPretty(values: A::StringList&) -> u8[>..] { return x_json_string_list_to_json_pretty(values); }

fn x_json_string_dictionary<V>(values: dictionary<const u8[:], V>&) -> u8[>..], bool {
    var keys: const u8[:][>..] = [];
    values.each() { key, _ => keys.push(key); };
    sort(keys) { left, right => x_any_json_pretty_string_less(left, right) };

    var output: u8[>..] = [];
    output.push('{');
    for index in keys.len {
        if index > 0 { output.push(','); }
        let key = keys[index];
        let value = values.get(key);
        guard value else { return [], false; }
        output.append(ToJson(key));
        output.push(':');
        if !x_json_append_dictionary_value(output, value) { return [], false; }
    }
    output.push('}');
    return output, true;
}

fn x_json_typed_key_text(value: i8) -> u8[>..] { return I::ToS(value); }
fn x_json_typed_key_text(value: i16) -> u8[>..] { return I::ToS(value); }
fn x_json_typed_key_text(value: i32) -> u8[>..] { return I::ToS(value); }
fn x_json_typed_key_text(value: i64) -> u8[>..] { return I::ToS(value); }
fn x_json_typed_key_text(value: u8) -> u8[>..] { return I::UToS(value); }
fn x_json_typed_key_text(value: u16) -> u8[>..] { return I::UToS(value); }
fn x_json_typed_key_text(value: u32) -> u8[>..] { return I::UToS(value); }
fn x_json_typed_key_text(value: u64) -> u8[>..] { return I::UToS(value); }

fn x_json_typed_key_less<K>(left: K, right: K) -> bool {
    return x_any_json_pretty_string_less(x_json_typed_key_text(left), x_json_typed_key_text(right));
}

fn x_json_numeric_dictionary<K, V>(values: dictionary<K, V>&) -> u8[>..], bool {
    var keys: K[>..] = [];
    values.each() { key, _ => keys.push(key); };
    sort(keys) { left, right => x_json_typed_key_less(left, right) };

    var output: u8[>..] = [];
    output.push('{');
    for index in keys.len {
        if index > 0 { output.push(','); }
        let key = keys[index];
        let value = values.get(key);
        guard value else { return [], false; }
        output.append(ToJson(x_json_typed_key_text(key)));
        output.push(':');
        if !x_json_append_dictionary_value(output, value) { return [], false; }
    }
    output.push('}');
    return output, true;
}

fn ToJson<V>(values: dictionary<const u8[:], V>&) -> u8[>..] {
    let output, valid = x_json_string_dictionary(values);
    if !valid { return []; }
    return output;
}

fn ToJson<V>(values: dictionary<i8, V>&) -> u8[>..] {
    let output, valid = x_json_numeric_dictionary(values);
    if !valid { return []; }
    return output;
}

fn ToJson<V>(values: dictionary<i16, V>&) -> u8[>..] {
    let output, valid = x_json_numeric_dictionary(values);
    if !valid { return []; }
    return output;
}

fn ToJson<V>(values: dictionary<i32, V>&) -> u8[>..] {
    let output, valid = x_json_numeric_dictionary(values);
    if !valid { return []; }
    return output;
}
fn ToJson<V>(values: dictionary<i64, V>&) -> u8[>..] {
    let output, valid = x_json_numeric_dictionary(values);
    if !valid { return []; }
    return output;
}

fn ToJson<V>(values: dictionary<u8, V>&) -> u8[>..] {
    let output, valid = x_json_numeric_dictionary(values);
    if !valid { return []; }
    return output;
}

fn ToJson<V>(values: dictionary<u16, V>&) -> u8[>..] {
    let output, valid = x_json_numeric_dictionary(values);
    if !valid { return []; }
    return output;
}

fn ToJson<V>(values: dictionary<u32, V>&) -> u8[>..] {
    let output, valid = x_json_numeric_dictionary(values);
    if !valid { return []; }
    return output;
}
fn ToJson<V>(values: dictionary<u64, V>&) -> u8[>..] {
    let output, valid = x_json_numeric_dictionary(values);
    if !valid { return []; }
    return output;
}

fn x_json_pretty_dictionary<K, V>(values: dictionary<K, V>&) -> u8[>..] {
    let compact = ToJson(values);
    if compact.len == 0 { return []; }
    let decoded, decoded_valid = AnyFromJson(compact);
    if !decoded_valid { return []; }
    let pretty, pretty_valid = AnyToJsonPretty(decoded);
    if !pretty_valid { return []; }
    return pretty;
}

fn ToJsonPretty<V>(values: dictionary<const u8[:], V>&) -> u8[>..] {
    return x_json_pretty_dictionary(values);
}

fn ToJsonPretty<V>(values: dictionary<i8, V>&) -> u8[>..] {
    return x_json_pretty_dictionary(values);
}

fn ToJsonPretty<V>(values: dictionary<i16, V>&) -> u8[>..] {
    return x_json_pretty_dictionary(values);
}

fn ToJsonPretty<V>(values: dictionary<i32, V>&) -> u8[>..] {
    return x_json_pretty_dictionary(values);
}

fn ToJsonPretty<V>(values: dictionary<i64, V>&) -> u8[>..] {
    return x_json_pretty_dictionary(values);
}

fn ToJsonPretty<V>(values: dictionary<u8, V>&) -> u8[>..] {
    return x_json_pretty_dictionary(values);
}

fn ToJsonPretty<V>(values: dictionary<u16, V>&) -> u8[>..] {
    return x_json_pretty_dictionary(values);
}

fn ToJsonPretty<V>(values: dictionary<u32, V>&) -> u8[>..] {
    return x_json_pretty_dictionary(values);
}

fn ToJsonPretty<V>(values: dictionary<u64, V>&) -> u8[>..] {
    return x_json_pretty_dictionary(values);
}

fn ToJson5<V>(values: dictionary<const u8[:], V>&) -> u8[>..], bool {
    return x_json_string_dictionary(values);
}

fn ToJson5<V>(values: dictionary<i8, V>&) -> u8[>..], bool { return x_json_numeric_dictionary(values); }
fn ToJson5<V>(values: dictionary<i16, V>&) -> u8[>..], bool { return x_json_numeric_dictionary(values); }
fn ToJson5<V>(values: dictionary<i32, V>&) -> u8[>..], bool { return x_json_numeric_dictionary(values); }
fn ToJson5<V>(values: dictionary<i64, V>&) -> u8[>..], bool {
    return x_json_numeric_dictionary(values);
}

fn ToJson5<V>(values: dictionary<u8, V>&) -> u8[>..], bool { return x_json_numeric_dictionary(values); }
fn ToJson5<V>(values: dictionary<u16, V>&) -> u8[>..], bool { return x_json_numeric_dictionary(values); }
fn ToJson5<V>(values: dictionary<u32, V>&) -> u8[>..], bool { return x_json_numeric_dictionary(values); }
fn ToJson5<V>(values: dictionary<u64, V>&) -> u8[>..], bool {
    return x_json_numeric_dictionary(values);
}

// Go's M.SI branch preserves its legacy single-quoted key spelling.
fn ToJson5(values: dictionary<const u8[:], i64>&) -> u8[>..], bool {
    var keys: const u8[:][>..] = [];
    values.each() { key, _ => keys.push(key); };
    sort(keys) { left, right => x_any_json_pretty_string_less(left, right) };

    var output: u8[>..] = [];
    output.push('{');
    for index in keys.len {
        if index > 0 { output.push(','); }
        let key = keys[index];
        let value = values.get(key);
        guard value else { return [], false; }
        output.append(S::Q(key));
        output.push(':');
        output.append(I::ToS(value));
    }
    output.push('}');
    return output, true;
}

// Go's M.IB branch writes signed integer keys without JSON string quotes.
fn ToJson5(values: dictionary<i64, bool>&) -> u8[>..], bool {
    var output: u8[>..] = [];
    output.push('{');
    var first = true;
    values.each() { key, value =>
        if !first { output.push(','); }
        first = false;
        output.append(I::ToS(key));
        output.push(':');
        output.append(ToJson(value));
    };
    output.push('}');
    return output, true;
}

fn ToJson5(values: AnyArray&) -> u8[>..], bool {
    return AnyArrayToJson(values);
}

fn ToJson5(values: A::MSX&) -> u8[>..], bool {
    return MSXToJson(values);
}

fn ToJson5(value: Any&) -> u8[>..], bool {
    return AnyToJson5(value);
}

fn x_any_yaml_append_prefix(out: u8[>..]&, spaces: i64, dashes: i64) {
    for _ in spaces { out.push(' '); }
    for _ in dashes { out.append("- "); }
}

fn x_any_yaml_looks_numeric(value: const u8[:]) -> bool {
    if value.len == 0 || value == "-" || value == "." || value == "+" || value == "_" || value[0] == '_' {
        return false;
    }
    let negative = value[0] == '-';
    var dot_found = false;
    var exponent = false;
    for index in value.len {
        let byte = value[index];
        if byte == 'x' || byte == 'o' {
            if (negative && index == 2) || (!negative && index == 1) { continue; }
            return false;
        }
        if byte >= '0' && byte <= '9' { continue; }
        if (byte >= 'a' && byte <= 'f') || (byte >= 'A' && byte <= 'F') {
            let hexadecimal = (value.len > 2 && value[0] == '0' && value[1] == 'x') ||
                (value.len > 3 && negative && value[1] == '0' && value[2] == 'x');
            if hexadecimal { continue; }
            if byte == 'b' && ((negative && index == 2) || (!negative && index == 1)) { continue; }
            if (byte == 'e' || byte == 'E') && dot_found { exponent = true; continue; }
            return false;
        }
        if byte == '.' {
            if dot_found { return false; }
            dot_found = true;
            continue;
        }
        if byte == '-' || byte == '+' {
            if index == 0 || exponent { continue; }
            return false;
        }
        if byte == '_' { continue; }
        return false;
    }
    return true;
}

fn x_any_yaml_looks_like_time(value: const u8[:]) -> bool {
    for index in value.len {
        let byte = value[index];
        if byte == ':' || (byte >= '1' && byte <= '9') { continue; }
        if byte == '0' && index != 0 { continue; }
        return false;
    }
    return value.len > 0;
}

fn x_any_yaml_needs_quote(value: const u8[:]) -> bool {
    if value.len == 0 { return true; }
    if value == "null" || value == "Null" || value == "NULL" || value == "~" ||
        value == "true" || value == "True" || value == "TRUE" ||
        value == "false" || value == "False" || value == "FALSE" ||
        value == ".inf" || value == ".Inf" || value == ".INF" ||
        value == "-.inf" || value == "-.Inf" || value == "-.INF" ||
        value == ".nan" || value == ".NaN" || value == ".NAN" { return true; }
    if x_any_yaml_looks_numeric(value) { return true; }
    let first = value[0];
    if first == '*' || first == '&' || first == '[' || first == '{' || first == '}' ||
        first == ']' || first == ',' || first == '!' || first == '|' || first == '>' ||
        first == '%' || first == '\'' || first == '"' { return true; }
    if value[value.len - 1] == ':' || x_any_yaml_looks_like_time(value) { return true; }
    for index in value.len {
        let byte = value[index];
        if byte == '#' || byte == '\\' { return true; }
        if byte == ':' && index + 1 < value.len && value[index + 1] == ' ' { return true; }
    }
    return false;
}

fn x_any_yaml_plain_string(value: const u8[:]) -> bool {
    return !x_any_yaml_needs_quote(value);
}

fn x_any_yaml_append_text(out: u8[>..]&, value: const u8[:]) {
    if x_any_yaml_plain_string(value) { out.append(value); }
    else { json::format_string(out, value); }
}

fn x_any_yaml_string_less(left: const u8[:], right: const u8[:]) -> bool {
    let shared_length = min(left.len, right.len);
    for index in shared_length {
        if left[index] != right[index] { return left[index] < right[index]; }
    }
    return left.len < right.len;
}

fn x_any_yaml_key_text(source: const u8[:], offset: i64, key: S::MsgpValue) -> u8[>..], bool {
    var text: u8[>..] = [];
    if key.kind == AnyKindBool {
        text.append(if key.boolean { "true" } else { "false" });
        return text, true;
    }
    if key.kind == AnyKindInt { text.append(I::ToS(key.signed)); return text, true; }
    if key.kind == AnyKindUInt { text.append(I::UToS(key.unsigned)); return text, true; }
    if key.kind == AnyKindFloat {
        if key.floating != key.floating { text.append("NaN"); return text, true; }
        if key.floating > 0.0 && key.floating / 2.0 == key.floating {
            text.append("+Inf");
            return text, true;
        }
        if key.floating < 0.0 && key.floating / 2.0 == key.floating {
            text.append("-Inf");
            return text, true;
        }
        let rendered = if source[offset] == 0xCA { str(key.floating as! f32) } else { str(key.floating) };
        if rendered.len >= 2 && rendered[rendered.len - 2] == '.' && rendered[rendered.len - 1] == '0' {
            text.append(rendered[0..rendered.len - 2]);
        } else {
            text.append(rendered);
        }
        return text, true;
    }
    if key.kind == AnyKindString {
        let start = key.bytes_start;
        let end = start + key.bytes_len;
        if start < 0 || end > source.len { return [], false; }
        text.append(source[start..end]);
        return text, true;
    }
    return [], false;
}

fn x_any_yaml_key_compare(source: const u8[:], left_offset: i64, right_offset: i64) -> i64, bool {
    let left, left_valid = S::MsgpReadValue(source, left_offset);
    let right, right_valid = S::MsgpReadValue(source, right_offset);
    if !left_valid || !right_valid { return 0, false; }
    let left_text, left_text_valid = x_any_yaml_key_text(source, left_offset, left);
    let right_text, right_text_valid = x_any_yaml_key_text(source, right_offset, right);
    if !left_text_valid || !right_text_valid { return 0, false; }
    if x_any_yaml_string_less(left_text, right_text) { return -1, true; }
    if x_any_yaml_string_less(right_text, left_text) { return 1, true; }
    return 0, true;
}

fn x_any_yaml_append_key(source: const u8[:], key_offset: i64, out: u8[>..]&) -> bool {
    let key, key_valid = S::MsgpReadValue(source, key_offset);
    if !key_valid { return false; }
    let text, text_valid = x_any_yaml_key_text(source, key_offset, key);
    if !text_valid { return false; }
    x_any_yaml_append_text(out, text);
    return true;
}

fn x_any_yaml_append_scalar(source: const u8[:], offset: i64, value: S::MsgpValue, out: u8[>..]&) -> bool {
    if value.kind == AnyKindNil { out.append("null"); return true; }
    if value.kind == AnyKindBool {
        out.append(if value.boolean { "true" } else { "false" });
        return true;
    }
    if value.kind == AnyKindInt { out.append(I::ToS(value.signed)); return true; }
    if value.kind == AnyKindUInt { out.append(I::UToS(value.unsigned)); return true; }
    if value.kind == AnyKindFloat {
        if value.floating != value.floating { out.append(".nan"); return true; }
        if value.floating > 0.0 && value.floating / 2.0 == value.floating { out.append(".inf"); return true; }
        if value.floating < 0.0 && value.floating / 2.0 == value.floating { out.append("-.inf"); return true; }
        let rendered = if source[offset] == 0xCA { str(value.floating as! f32) } else { str(value.floating) };
        out.append(rendered);
        if find(rendered, ".") < 0 && find(rendered, "e") < 0 && find(rendered, "E") < 0 {
            out.append(".0");
        }
        return true;
    }
    if value.kind == AnyKindExtension && value.extension_type == AnyJsonNumberExtension {
        let start = value.bytes_start;
        let end = start + value.bytes_len;
        if start < 0 || end > source.len { return false; }
        let number_text = source[start..end];
        if !x_any_json_number_text_valid(number_text) { return false; }
        out.append(number_text);
        return true;
    }
    if value.kind == AnyKindString {
        let start = value.bytes_start;
        let end = start + value.bytes_len;
        if start < 0 || end > source.len { return false; }
        x_any_yaml_append_text(out, source[start..end]);
        return true;
    }
    if value.kind == AnyKindExtension && value.extension_type == -1 {
        let timestamp, timestamp_valid = x_any_timestamp_from_msgpack_value(source, value);
        if !timestamp_valid { return false; }
        let text, text_valid = x_any_timestamp_rfc3339(timestamp);
        if !text_valid { return false; }
        json::format_string(out, text);
        return true;
    }
    return false;
}

recursive fn x_any_yaml_render(
    source:       const u8[:],
    offset:       i64,
    out:          u8[>..]&,
    first_indent: i64,
    first_dashes: i64,
    indentation:  i64,
    depth:        i64,
) -> i64, bool {
    if depth > 64 { return offset, false; }
    let value, valid = S::MsgpReadValue(source, offset);
    if !valid { return offset, false; }
    if value.kind == AnyKindArray {
        var count, cursor, header_valid = S::MsgpArrayHeaderAt(source, offset);
        if !header_valid { return offset, false; }
        if count == 0 {
            x_any_yaml_append_prefix(out, first_indent, first_dashes);
            out.append("[]\n");
            return value.next, true;
        }
        for index in count {
            let child, child_valid = S::MsgpReadValue(source, cursor);
            if !child_valid { return offset, false; }
            var child_end = cursor;
            var rendered = false;
            if index == 0 {
                child_end, rendered = x_any_yaml_render(
                    source, cursor, out, first_indent, first_dashes + 1, indentation + 2, depth + 1,
                );
            } else {
                child_end, rendered = x_any_yaml_render(
                    source, cursor, out, indentation, 1, indentation + 2, depth + 1,
                );
            }
            if !rendered || child_end != child.next { return offset, false; }
            cursor = child_end;
        }
        return value.next, cursor == value.next;
    }
    if value.kind == AnyKindBinary {
        let start = value.bytes_start;
        let end = start + value.bytes_len;
        if start < 0 || end > source.len { return offset, false; }
        if value.bytes_len == 0 {
            x_any_yaml_append_prefix(out, first_indent, first_dashes);
            out.append("[]\n");
            return value.next, true;
        }
        for index in value.bytes_len {
            if index == 0 { x_any_yaml_append_prefix(out, first_indent, first_dashes + 1); }
            else { x_any_yaml_append_prefix(out, indentation, 1); }
            out.append(I::ToS(source[start + index]));
            out.push('\n');
        }
        return value.next, true;
    }
    if value.kind == AnyKindMap {
        var count, cursor, header_valid = S::MsgpMapHeaderAt(source, offset);
        if !header_valid { return offset, false; }
        if count == 0 {
            x_any_yaml_append_prefix(out, first_indent, first_dashes);
            out.append("{}\n");
            return value.next, true;
        }
        var previous_key_offset:  i64 = 0;
        var previous_entry_index: i64 = -1;
        var has_previous = false;
        for output_index in count {
            var candidate_key_offset:   i64 = 0;
            var candidate_value_offset: i64 = 0;
            var candidate_entry_index:  i64 = -1;
            var candidate_found = false;
            var scan = cursor;
            for input_index in count {
                let key, key_valid = S::MsgpReadValue(source, scan);
                if !key_valid { return offset, false; }
                let value_offset = key.next;
                let child, child_valid = S::MsgpReadValue(source, value_offset);
                if !child_valid { return offset, false; }
                var eligible = true;
                if has_previous {
                    let previous_order, previous_order_valid = x_any_yaml_key_compare(source, previous_key_offset, scan);
                    if !previous_order_valid { return offset, false; }
                    eligible = previous_order < 0 || (previous_order == 0 && input_index > previous_entry_index);
                }
                if eligible {
                    var choose = !candidate_found;
                    if candidate_found {
                        let candidate_order, candidate_order_valid = x_any_yaml_key_compare(source, scan, candidate_key_offset);
                        if !candidate_order_valid { return offset, false; }
                        choose = candidate_order < 0 || (candidate_order == 0 && input_index < candidate_entry_index);
                    }
                    if choose {
                        candidate_key_offset = scan;
                        candidate_value_offset = value_offset;
                        candidate_entry_index = input_index;
                        candidate_found = true;
                    }
                }
                scan = child.next;
            }
            if !candidate_found { return offset, false; }
            if output_index == 0 { x_any_yaml_append_prefix(out, first_indent, first_dashes); }
            else { x_any_yaml_append_prefix(out, indentation, 0); }
            if !x_any_yaml_append_key(source, candidate_key_offset, out) { return offset, false; }
            let key, key_valid = S::MsgpReadValue(source, candidate_key_offset);
            if !key_valid { return offset, false; }
            if key.kind == AnyKindFloat && key.floating != key.floating {
                // Go's YAML encoder looks up map values by key; NaN is not
                // equal to itself, so those lookups produce the zero value.
                out.append(": null\n");
            } else {
                let value_offset = candidate_value_offset;
                let child, child_valid = S::MsgpReadValue(source, value_offset);
                if !child_valid { return offset, false; }
                if child.kind == AnyKindArray || child.kind == AnyKindMap || child.kind == AnyKindBinary {
                    var empty = false;
                    if child.kind == AnyKindArray {
                        let child_count, _, child_header_valid = S::MsgpArrayHeaderAt(source, value_offset);
                        if !child_header_valid { return offset, false; }
                        empty = child_count == 0;
                    } else if child.kind == AnyKindMap {
                        let child_count, _, child_header_valid = S::MsgpMapHeaderAt(source, value_offset);
                        if !child_header_valid { return offset, false; }
                        empty = child_count == 0;
                    } else { empty = child.bytes_len == 0; }
                    if empty {
                        out.append(": ");
                        out.append(if child.kind == AnyKindMap { "{}\n" } else { "[]\n" });
                    } else {
                        out.append(":\n");
                        var child_end = value_offset;
                        var rendered = false;
                        if child.kind == AnyKindMap {
                            child_end, rendered = x_any_yaml_render(
                                source, value_offset, out, indentation + 2, 0, indentation + 2, depth + 1,
                            );
                        } else {
                            child_end, rendered = x_any_yaml_render(
                                source, value_offset, out, indentation, 0, indentation, depth + 1,
                            );
                        }
                        if !rendered || child_end != child.next { return offset, false; }
                    }
                } else {
                    out.append(": ");
                    if !x_any_yaml_append_scalar(source, value_offset, child, out) { return offset, false; }
                    out.push('\n');
                }
            }
            previous_key_offset = candidate_key_offset;
            previous_entry_index = candidate_entry_index;
            has_previous = true;
        }
        return value.next, true;
    }

    x_any_yaml_append_prefix(out, first_indent, first_dashes);
    if !x_any_yaml_append_scalar(source, offset, value, out) { return offset, false; }
    out.push('\n');
    return value.next, true;
}

// AnyToYaml serializes the explicitly represented dynamic value. It supports
// scalar values, byte slices, arrays, and maps with boolean, numeric, or string
// keys; non-timestamp extension values, invalid values, nil keys, and maps with
// binary or compound keys return false. Reflection- or struct-based Go values
// have no Goose representation here.
fn AnyToYaml(value: Any&) -> u8[>..], bool {
    if !AnyIsValid(value) { return [], false; }
    let source = AnyToMsgp(value);
    if source.len == 0 { return [], false; }
    let end, valid = S::MsgpValueEnd(source, 0);
    if !valid || end != source.len { return [], false; }
    var output: u8[>..] = [];
    let rendered_end, rendered = x_any_yaml_render(source, 0, output, 0, 0, 0, 0);
    if !rendered || rendered_end != source.len { return [], false; }
    return output, true;
}

// ToYaml is the Go-named entry point for explicitly represented values.
fn x_yaml_scalar(value: Any) -> u8[>..] {
    let output, valid = AnyToYaml(value);
    assert(valid);
    return output;
}

fn x_yaml_from_msgp(encoded: const u8[:]) -> u8[>..], bool {
    let value, valid = AnyFromMsgp(encoded);
    if !valid { return [], false; }
    return AnyToYaml(value);
}

fn ToYaml(value: u8[:]) -> u8[>..] { return x_yaml_scalar(AnyString(value)); }
fn ToYaml(value: bool) -> u8[>..] { return x_yaml_scalar(AnyBool(value)); }
fn ToYaml(value: i8) -> u8[>..] { return x_yaml_scalar(AnyInt(value)); }
fn ToYaml(value: i16) -> u8[>..] { return x_yaml_scalar(AnyInt(value)); }
fn ToYaml(value: i32) -> u8[>..] { return x_yaml_scalar(AnyInt(value)); }
fn ToYaml(value: i64) -> u8[>..] { return x_yaml_scalar(AnyInt(value)); }
fn ToYaml(value: u8) -> u8[>..] { return x_yaml_scalar(AnyUInt(value)); }
fn ToYaml(value: u16) -> u8[>..] { return x_yaml_scalar(AnyUInt(value)); }
fn ToYaml(value: u32) -> u8[>..] { return x_yaml_scalar(AnyUInt(value)); }
fn ToYaml(value: u64) -> u8[>..] { return x_yaml_scalar(AnyUInt(value)); }
fn ToYaml(value: f32) -> u8[>..] { return x_yaml_scalar(AnyFloat32(value)); }
fn ToYaml(value: f64) -> u8[>..] { return x_yaml_scalar(AnyFloat(value)); }

fn x_yaml_typed_value(value: const u8[:]) -> Any { return AnyString(value); }
fn x_yaml_typed_value(value: bool) -> Any { return AnyBool(value); }
fn x_yaml_typed_value(value: i8) -> Any { return AnyInt(value); }
fn x_yaml_typed_value(value: i16) -> Any { return AnyInt(value); }
fn x_yaml_typed_value(value: i32) -> Any { return AnyInt(value); }
fn x_yaml_typed_value(value: i64) -> Any { return AnyInt(value); }
fn x_yaml_typed_value(value: u8) -> Any { return AnyUInt(value); }
fn x_yaml_typed_value(value: u16) -> Any { return AnyUInt(value); }
fn x_yaml_typed_value(value: u32) -> Any { return AnyUInt(value); }
fn x_yaml_typed_value(value: u64) -> Any { return AnyUInt(value); }
fn x_yaml_typed_value(value: f32) -> Any { return AnyFloat32(value); }
fn x_yaml_typed_value(value: f64) -> Any { return AnyFloat(value); }

fn x_yaml_typed_array_element(value: const u8[:]) -> Any { return x_yaml_typed_value(value); }
fn x_yaml_typed_array_element(value: bool) -> Any { return x_yaml_typed_value(value); }
fn x_yaml_typed_array_element(value: i8) -> Any { return x_yaml_typed_value(value); }
fn x_yaml_typed_array_element(value: i16) -> Any { return x_yaml_typed_value(value); }
fn x_yaml_typed_array_element(value: i32) -> Any { return x_yaml_typed_value(value); }
fn x_yaml_typed_array_element(value: i64) -> Any { return x_yaml_typed_value(value); }
fn x_yaml_typed_array_element(value: u8) -> Any { return x_yaml_typed_value(value); }
fn x_yaml_typed_array_element(value: u16) -> Any { return x_yaml_typed_value(value); }
fn x_yaml_typed_array_element(value: u32) -> Any { return x_yaml_typed_value(value); }
fn x_yaml_typed_array_element(value: u64) -> Any { return x_yaml_typed_value(value); }

fn x_yaml_typed_array_element(value: f32) -> Any { return x_yaml_typed_value(value); }
fn x_yaml_typed_array_element(value: f64) -> Any { return x_yaml_typed_value(value); }

recursive fn x_yaml_typed_array_element<T>(values: const T[:]) -> Any {
    var builder = AnyArrayBegin();
    for value in values {
        let any_value = x_yaml_typed_array_element(value);
        if !AnyArrayAppend(builder, any_value) { return AnyInvalid(); }
    }
    return AnyArrayFinish(builder);
}

fn ToYaml<T>(values: const T[:]) -> u8[>..] {
    var dynamic_array = x_yaml_typed_array_element(values);
    let output, valid = AnyToYaml(dynamic_array);
    if !valid { return []; }
    return output;
}

fn x_yaml_dictionary<K, V>(values: dictionary<K, V>&) -> u8[>..] {
    var builder = AnyMapBegin();
    var valid = true;
    values.each() { key, value =>
        if valid {
            let any_key = x_yaml_typed_value(key);
            let any_value = x_yaml_typed_array_element(value);
            valid = AnyMapAppend(builder, any_key, any_value);
        }
    };
    if !valid { return []; }
    let dynamic_map = AnyMapFinish(builder);
    let output, output_valid = AnyToYaml(dynamic_map);
    if !output_valid { return []; }
    return output;
}

fn ToYaml<V>(values: dictionary<const u8[:], V>&) -> u8[>..] { return x_yaml_dictionary(values); }
fn ToYaml<V>(values: dictionary<bool, V>&) -> u8[>..] { return x_yaml_dictionary(values); }
fn ToYaml<V>(values: dictionary<f32, V>&) -> u8[>..] { return x_yaml_dictionary(values); }
fn ToYaml<V>(values: dictionary<f64, V>&) -> u8[>..] { return x_yaml_dictionary(values); }
fn ToYaml<V>(values: dictionary<i8, V>&) -> u8[>..] { return x_yaml_dictionary(values); }
fn ToYaml<V>(values: dictionary<i16, V>&) -> u8[>..] { return x_yaml_dictionary(values); }
fn ToYaml<V>(values: dictionary<i32, V>&) -> u8[>..] { return x_yaml_dictionary(values); }
fn ToYaml<V>(values: dictionary<i64, V>&) -> u8[>..] { return x_yaml_dictionary(values); }
fn ToYaml<V>(values: dictionary<u8, V>&) -> u8[>..] { return x_yaml_dictionary(values); }
fn ToYaml<V>(values: dictionary<u16, V>&) -> u8[>..] { return x_yaml_dictionary(values); }
fn ToYaml<V>(values: dictionary<u32, V>&) -> u8[>..] { return x_yaml_dictionary(values); }
fn ToYaml<V>(values: dictionary<u64, V>&) -> u8[>..] { return x_yaml_dictionary(values); }

fn ToYaml(values: AnyArray&) -> u8[>..], bool {
    let encoded, valid = AnyArrayToMsgpChecked(values);
    if !valid { return [], false; }
    if A::XIsNull(values) { return x_yaml_from_msgp("\x90"); }
    return x_yaml_from_msgp(encoded);
}
fn ToYaml(values: A::MSX&) -> u8[>..], bool {
    if !msx_array_is_valid(values) { return [], false; }
    if values.is_null { return x_yaml_from_msgp("\x90"); }
    var yaml_encoded: u8[>..] = [];
    S::MsgpAppendArrayHeader(yaml_encoded, values.items.len);
    for index in values.items.len {
        let map, map_valid = msx_stored_payload_at(values, index);
        if !map_valid { return [], false; }
        let root, root_valid = S::MsgpReadValue(map, 0);
        if !root_valid || root.next != map.len { return [], false; }
        if root.kind == S::MSGP_NIL { S::MsgpAppendMapHeader(yaml_encoded, 0); }
        else { yaml_encoded.append(map); }
    }
    return x_yaml_from_msgp(yaml_encoded);
}
fn ToYaml(values: A::StringList&) -> u8[>..], bool {
    return x_yaml_from_msgp(A::ToMsgpStringList(values));
}
fn ToYaml(value: Any&) -> u8[>..], bool {
    return AnyToYaml(value);
}

fn AnyMapToMsgp(value: Any&) -> u8[>..] {
    var encoded: u8[>..] = [];
    if value.kind != AnyTag.MessagePack || !AnyIsValid(value) { return encoded; }
    let decoded, valid = S::MsgpReadValue(value.data, 0);
    if !valid || decoded.kind != AnyKindMap { return encoded; }
    encoded.append(value.data);
    return encoded;
}

fn ToU(value: Any&) -> u64 {
    if value.kind == AnyTag.Bool { return if value.scalar_value != 0 { 1 } else { 0 }; }
    if value.kind == AnyTag.Int { return ToU(value.scalar_value as! i64); }
    if value.kind == AnyTag.UInt { return value.scalar_value; }
    if value.kind == AnyTag.Float { return ToU(value.float_value); }
    if value.kind == AnyTag.String || value.kind == AnyTag.Binary { return ToU(value.data); }
    if value.kind == AnyTag.MessagePack {
        let decoded, valid = S::MsgpReadValue(value.data, 0);
        if !valid { return 0; }
        if decoded.kind == AnyKindBool { return if decoded.boolean { 1 } else { 0 }; }
        if decoded.kind == AnyKindInt { return ToU(decoded.signed); }
        if decoded.kind == AnyKindUInt { return decoded.unsigned; }
        if decoded.kind == AnyKindFloat { return ToU(decoded.floating); }
        if decoded.kind == AnyKindExtension && decoded.extension_type == AnyJsonNumberExtension {
            let text, text_valid = x_any_msgp_json_number_text(value.data, decoded);
            if text_valid { return ToU(text); }
        }
        if decoded.kind == AnyKindString || decoded.kind == AnyKindBinary {
            return ToU(value.data[decoded.bytes_start..decoded.bytes_start + decoded.bytes_len]);
        }
    }
    return 0;
}

fn ToByte(value: Any&) -> u8 {
    if value.kind == AnyTag.Bool { return if value.scalar_value != 0 { 1 } else { 0 }; }
    if value.kind == AnyTag.Int { return ToByte(value.scalar_value as! i64); }
    if value.kind == AnyTag.UInt { return ToByte(value.scalar_value); }
    if value.kind == AnyTag.Float { return ToByte(value.float_value); }
    if value.kind == AnyTag.String || value.kind == AnyTag.Binary { return ToByte(value.data); }
    if value.kind == AnyTag.MessagePack {
        let decoded, valid = S::MsgpReadValue(value.data, 0);
        if !valid { return 0; }
        if decoded.kind == AnyKindBool { return if decoded.boolean { 1 } else { 0 }; }
        if decoded.kind == AnyKindInt { return ToByte(decoded.signed); }
        if decoded.kind == AnyKindUInt { return ToByte(decoded.unsigned); }
        if decoded.kind == AnyKindFloat { return ToByte(decoded.floating); }
        if decoded.kind == AnyKindExtension && decoded.extension_type == AnyJsonNumberExtension {
            let text, text_valid = x_any_msgp_json_number_text(value.data, decoded);
            if text_valid { return ToByte(text); }
        }
        if decoded.kind == AnyKindString || decoded.kind == AnyKindBinary {
            return ToByte(value.data[decoded.bytes_start..decoded.bytes_start + decoded.bytes_len]);
        }
    }
    return 0;
}

fn ToI(value: Any&) -> i64 {
    if value.kind == AnyTag.Bool { return if value.scalar_value != 0 { 1 } else { 0 }; }
    if value.kind == AnyTag.Int { return value.scalar_value as! i64; }
    if value.kind == AnyTag.UInt { return value.scalar_value as! i64; }
    if value.kind == AnyTag.Float { return ToI(value.float_value); }
    if value.kind == AnyTag.String || value.kind == AnyTag.Binary { return ToI(value.data); }
    if value.kind == AnyTag.MessagePack {
        let decoded, valid = S::MsgpReadValue(value.data, 0);
        if !valid { return 0; }
        if decoded.kind == AnyKindBool { return if decoded.boolean { 1 } else { 0 }; }
        if decoded.kind == AnyKindInt { return decoded.signed; }
        if decoded.kind == AnyKindUInt { return decoded.unsigned as! i64; }
        if decoded.kind == AnyKindFloat { return ToI(decoded.floating); }
        if decoded.kind == AnyKindExtension && decoded.extension_type == AnyJsonNumberExtension {
            let text, text_valid = x_any_msgp_json_number_text(value.data, decoded);
            if text_valid { return ToI(text); }
        }
        if decoded.kind == AnyKindString || decoded.kind == AnyKindBinary {
            return ToI(value.data[decoded.bytes_start..decoded.bytes_start + decoded.bytes_len]);
        }
    }
    return 0;
}

fn ToF(value: Any&) -> f64 {
    if value.kind == AnyTag.Bool { return if value.scalar_value != 0 { 1.0 } else { 0.0 }; }
    if value.kind == AnyTag.Int { return value.scalar_value as! i64; }
    if value.kind == AnyTag.UInt { return value.scalar_value; }
    if value.kind == AnyTag.Float { return value.float_value; }
    if value.kind == AnyTag.String || value.kind == AnyTag.Binary { return ToF(value.data); }
    if value.kind == AnyTag.MessagePack {
        let decoded, valid = S::MsgpReadValue(value.data, 0);
        if !valid { return 0.0; }
        if decoded.kind == AnyKindBool { return if decoded.boolean { 1.0 } else { 0.0 }; }
        if decoded.kind == AnyKindInt { return decoded.signed; }
        if decoded.kind == AnyKindUInt { return decoded.unsigned; }
        if decoded.kind == AnyKindFloat { return decoded.floating; }
        if decoded.kind == AnyKindExtension && decoded.extension_type == AnyJsonNumberExtension {
            let text, text_valid = x_any_msgp_json_number_text(value.data, decoded);
            if text_valid { return ToF(text); }
        }
        if decoded.kind == AnyKindString || decoded.kind == AnyKindBinary {
            return ToF(value.data[decoded.bytes_start..decoded.bytes_start + decoded.bytes_len]);
        }
    }
    return 0.0;
}

fn ToS(value: Any&) -> u8[>..] {
    if value.kind == AnyTag.Null || value.kind == AnyTag.Invalid { return []; }
    if value.kind == AnyTag.Bool { return ToS(value.scalar_value != 0); }
    if value.kind == AnyTag.Int { return ToS(value.scalar_value as! i64); }
    if value.kind == AnyTag.UInt { return ToS(value.scalar_value); }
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
        if decoded.kind == AnyKindExtension && decoded.extension_type == AnyJsonNumberExtension {
            let text, text_valid = x_any_msgp_json_number_text(value.data, decoded);
            if text_valid { return str(text); }
        }
        if decoded.kind == AnyKindString || decoded.kind == AnyKindBinary {
            return str(value.data[decoded.bytes_start..decoded.bytes_start + decoded.bytes_len]);
        }
        if decoded.kind == AnyKindExtension && decoded.extension_type == -1 {
            let timestamp, timestamp_ok = ToTime(value);
            if timestamp_ok {
                let text, text_ok = x_any_timestamp_go_string(timestamp);
                if text_ok { return text; }
            }
        }
        if decoded.kind == AnyKindArray || decoded.kind == AnyKindMap {
            let json5_text, json5_ok = AnyToJson5(value);
            if json5_ok { return json5_text; }
            let json_text, json_ok = AnyToJson(value);
            if json_ok { return json_text; }
        }
    }
    return [];
}

fn ToBool(value: Any&) -> bool {
    if value.kind == AnyTag.Bool { return value.scalar_value != 0; }
    if value.kind == AnyTag.Int { return value.scalar_value != 0; }
    if value.kind == AnyTag.UInt { return value.scalar_value != 0; }
    if value.kind == AnyTag.Float { return value.float_value != 0.0; }
    if value.kind == AnyTag.String { return ToBool(value.data); }
    if value.kind == AnyTag.Binary { return false; }
    if value.kind == AnyTag.MessagePack {
        let decoded, valid = S::MsgpReadValue(value.data, 0);
        if !valid || decoded.kind == AnyKindNil { return false; }
        if decoded.kind == AnyKindBool { return decoded.boolean; }
        if decoded.kind == AnyKindInt { return decoded.signed != 0; }
        if decoded.kind == AnyKindUInt { return decoded.unsigned != 0; }
        if decoded.kind == AnyKindFloat { return decoded.floating != 0.0; }
        if decoded.kind == AnyKindExtension && decoded.extension_type == AnyJsonNumberExtension {
            let text, text_valid = x_any_msgp_json_number_text(value.data, decoded);
            if text_valid { return ToF(text) != 0.0; }
        }
        if decoded.kind == AnyKindString {
            return ToBool(value.data[decoded.bytes_start..decoded.bytes_start + decoded.bytes_len]);
        }
        if decoded.kind == AnyKindExtension && decoded.extension_type == -1 {
            let _, timestamp_ok = ToTime(value);
            return timestamp_ok;
        }
    }
    return false;
}

// ToTime converts an explicit X::Any value to a UTC timestamp. Null maps to
// Go's zero time; strings and binary values use Go's ToTime text layouts, and
// extension -1 decodes the standard MessagePack timestamp. Invalid or
// unsupported values return a zero timestamp and false instead of logging.
fn ToTime(value: Any&) -> Timestamp, bool {
    let kind = AnyKind(value);
    if kind == AnyKindNil { return Timestamp { .. }, true; }
    if kind == AnyKindString || kind == AnyKindBinary {
        let text, valid = AnyAsStringOrBinary(value);
        if !valid { return Timestamp { .. }, false; }
        return parse_any_timestamp_text(text);
    }
    if kind == AnyKindExtension {
        let extension_type, type_valid = AnyExtensionType(value);
        if !type_valid || extension_type != -1 { return Timestamp { .. }, false; }
        let bytes, bytes_valid = AnyExtensionBytes(value);
        if !bytes_valid { return Timestamp { .. }, false; }
        return parse_any_timestamp_msgpack(bytes);
    }
    return Timestamp { .. }, false;
}

fn parse_any_timestamp_rfc3339(value: const u8[:]) -> Timestamp, bool {
    let empty = Timestamp { .. };
    if value.len < 20 || value[4] != '-' || value[7] != '-' || value[10] != 'T' ||
        value[13] != ':' || value[16] != ':' { return empty, false; }

    let year, year_ok = parse_any_timestamp_digits(value[..4]);
    let month, month_ok = parse_any_timestamp_digits(value[5..7]);
    let day, day_ok = parse_any_timestamp_digits(value[8..10]);
    let hour, hour_ok = parse_any_timestamp_digits(value[11..13]);
    let minute, minute_ok = parse_any_timestamp_digits(value[14..16]);
    let second, second_ok = parse_any_timestamp_digits(value[17..19]);
    if !year_ok || !month_ok || !day_ok || !hour_ok || !minute_ok || !second_ok { return empty, false; }
    if month < 1 || month > 12 || day < 1 || day > any_timestamp_days_in_month(year, month) ||
        hour > 23 || minute > 59 || second > 59 { return empty, false; }

    var zone_start = value.len - 1;
    var utc_offset: i64 = 0;
    if value[value.len - 1] != 'Z' {
        if value.len < 25 { return empty, false; }
        zone_start = value.len - 6;
        if (value[zone_start] != '+' && value[zone_start] != '-') || value[zone_start + 3] != ':' {
            return empty, false;
        }
        let offset_hour, offset_hour_ok = parse_any_timestamp_digits(value[zone_start + 1..zone_start + 3]);
        let offset_minute, offset_minute_ok = parse_any_timestamp_digits(value[zone_start + 4..zone_start + 6]);
        if !offset_hour_ok || !offset_minute_ok || offset_hour > 23 || offset_minute > 59 { return empty, false; }
        utc_offset = offset_hour * 3600 + offset_minute * 60;
        if value[zone_start] == '-' { utc_offset = -utc_offset; }
    }

    var nanoseconds: i64 = 0;
    if zone_start > 19 {
        if value[19] != '.' { return empty, false; }
        let fraction_length = zone_start - 20;
        if fraction_length < 1 || fraction_length > 9 { return empty, false; }
        var place: i64 = 100000000;
        for digit in value[20..zone_start] {
            if digit < '0' || digit > '9' { return empty, false; }
            nanoseconds += (digit - '0') * place;
            place /= 10;
        }
    } else if zone_start != 19 { return empty, false; }

    var parsed: Timestamp;
    if year == 0 {
        parsed = Timestamp {
            UnixSeconds: any_timestamp_days_from_civil(year, month, day) * 86400 + hour * 3600 + minute * 60 + second,
            Nanoseconds: nanoseconds,
        };
    } else {
        parsed = any_timestamp_from_fields(year, month, day, hour, minute, second, nanoseconds);
    }
    parsed.UnixSeconds -= utc_offset;
    return parsed, true;
}

fn parse_any_timestamp_text(value: const u8[:]) -> Timestamp, bool {
    let empty = Timestamp { .. };
    if value.len >= 20 && value[10] == 'T' { return parse_any_timestamp_rfc3339(value); }
    if value.len != 10 && value.len != 19 && (value.len < 21 || value.len > 26) { return empty, false; }
    let zero_text: const u8[:] = "0000-00-00 00:00:00.000000";
    if value == zero_text[..value.len] { return empty, true; }
    if value[4] != '-' || value[7] != '-' { return empty, false; }
    let year, year_ok = parse_any_timestamp_digits(value[..4]);
    let month, month_ok = parse_any_timestamp_digits(value[5..7]);
    let day, day_ok = parse_any_timestamp_digits(value[8..10]);
    if !year_ok || !month_ok || !day_ok { return empty, false; }
    if value.len == 10 { return any_timestamp_from_fields(year, month, day, 0, 0, 0, 0), true; }
    if value[10] != ' ' || value[13] != ':' || value[16] != ':' { return empty, false; }
    let hour, hour_ok = parse_any_timestamp_digits(value[11..13]);
    let minute, minute_ok = parse_any_timestamp_digits(value[14..16]);
    let second, second_ok = parse_any_timestamp_digits(value[17..19]);
    if !hour_ok || !minute_ok || !second_ok { return empty, false; }
    var nanoseconds: i64 = 0;
    if value.len > 19 {
        if value[19] != '.' { return empty, false; }
        var place: i64 = 100000000;
        for digit in value[20..] {
            if digit < '0' || digit > '9' { return empty, false; }
            nanoseconds += (digit - '0') * place;
            place /= 10;
        }
    }
    return any_timestamp_from_fields(year, month, day, hour, minute, second, nanoseconds), true;
}

fn any_timestamp_days_in_month(year: i64, month: i64) -> i64 {
    if month == 2 {
        if year % 400 == 0 || (year % 4 == 0 && year % 100 != 0) { return 29; }
        return 28;
    }
    if month == 4 || month == 6 || month == 9 || month == 11 { return 30; }
    return 31;
}

fn parse_any_timestamp_msgpack(value: const u8[:]) -> Timestamp, bool {
    let empty = Timestamp { .. };
    if value.len == 4 {
        let seconds = any_timestamp_read_be(value, 0, 4) as! i64;
        return Timestamp { UnixSeconds: seconds, Nanoseconds: 0 }, true;
    }
    if value.len == 8 {
        let packed = any_timestamp_read_be(value, 0, 8);
        let nanoseconds = (packed >> 34) as! i64;
        let seconds = (packed & 0x3FFFFFFFF) as! i64;
        if nanoseconds >= 1000000000 { return empty, false; }
        return Timestamp { UnixSeconds: seconds, Nanoseconds: nanoseconds }, true;
    }
    if value.len == 12 {
        let nanoseconds = any_timestamp_read_be(value, 0, 4) as! i64;
        let seconds = any_timestamp_read_be(value, 4, 8) as! i64;
        if nanoseconds >= 1000000000 { return empty, false; }
        return Timestamp { UnixSeconds: seconds, Nanoseconds: nanoseconds }, true;
    }
    return empty, false;
}

fn x_any_timestamp_from_msgpack_value(source: const u8[:], value: S::MsgpValue) -> Timestamp, bool {
    if value.kind != AnyKindExtension || value.extension_type != -1 { return Timestamp { .. }, false; }
    let end = value.bytes_start + value.bytes_len;
    if value.bytes_start < 0 || end > source.len { return Timestamp { .. }, false; }
    return parse_any_timestamp_msgpack(source[value.bytes_start..end]);
}

fn x_any_timestamp_rfc3339(value: Timestamp) -> u8[>..], bool {
    if value.Nanoseconds < 0 || value.Nanoseconds >= 1000000000 { return [], false; }
    let days = any_timestamp_floor_div(value.UnixSeconds, 86400);
    let day_start = days * 86400;
    let second_of_day = value.UnixSeconds - day_start;
    let civil_days = days + 719468;
    let era = any_timestamp_floor_div(civil_days, 146097);
    let day_of_era = civil_days - era * 146097;
    let year_of_era = (day_of_era - day_of_era / 1460 + day_of_era / 36524 - day_of_era / 146096) / 365;
    var year = year_of_era + era * 400;
    let day_of_year = day_of_era - (365 * year_of_era + year_of_era / 4 - year_of_era / 100);
    let month_prime = (5 * day_of_year + 2) / 153;
    let day = day_of_year - (153 * month_prime + 2) / 5 + 1;
    let month = if month_prime < 10 { month_prime + 3 } else { month_prime - 9 };
    if month <= 2 { year++; }
    if year < 0 || year > 9999 { return [], false; }

    var result: u8[>..] = [];
    format_int(result, year, 10, 4, '0');
    result.push('-');
    format_int(result, month, 10, 2, '0');
    result.push('-');
    format_int(result, day, 10, 2, '0');
    result.push('T');
    format_int(result, second_of_day / 3600, 10, 2, '0');
    result.push(':');
    format_int(result, (second_of_day / 60) % 60, 10, 2, '0');
    result.push(':');
    format_int(result, second_of_day % 60, 10, 2, '0');
    if value.Nanoseconds > 0 {
        var fraction: u8[>..] = [];
        format_int(fraction, value.Nanoseconds, 10, 9, '0');
        var fraction_length = 9;
        var trailing = value.Nanoseconds;
        while trailing % 10 == 0 { trailing /= 10; fraction_length--; }
        result.push('.');
        result.append(fraction[..fraction_length]);
    }
    result.push('Z');
    return result, true;
}

// x_any_timestamp_go_string matches time.Time.String for the UTC instant
// represented by a MessagePack timestamp extension. Timestamp values do not
// retain Go location names or monotonic clock readings.
fn x_any_timestamp_go_string(value: Timestamp) -> u8[>..], bool {
    if value.Nanoseconds < 0 || value.Nanoseconds >= 1000000000 { return [], false; }
    let days = any_timestamp_floor_div(value.UnixSeconds, 86400);
    let day_start = days * 86400;
    let second_of_day = value.UnixSeconds - day_start;
    let civil_days = days + 719468;
    let era = any_timestamp_floor_div(civil_days, 146097);
    let day_of_era = civil_days - era * 146097;
    let year_of_era = (day_of_era - day_of_era / 1460 + day_of_era / 36524 - day_of_era / 146096) / 365;
    var year = year_of_era + era * 400;
    let day_of_year = day_of_era - (365 * year_of_era + year_of_era / 4 - year_of_era / 100);
    let month_prime = (5 * day_of_year + 2) / 153;
    let day = day_of_year - (153 * month_prime + 2) / 5 + 1;
    let month = if month_prime < 10 { month_prime + 3 } else { month_prime - 9 };
    if month <= 2 { year++; }

    var result: u8[>..] = [];
    if year < 0 {
        result.push('-');
        format_int(result, 0 - year, 10, 4, '0');
    } else {
        format_int(result, year, 10, 4, '0');
    }
    result.push('-');
    format_int(result, month, 10, 2, '0');
    result.push('-');
    format_int(result, day, 10, 2, '0');
    result.push(' ');
    format_int(result, second_of_day / 3600, 10, 2, '0');
    result.push(':');
    format_int(result, (second_of_day / 60) % 60, 10, 2, '0');
    result.push(':');
    format_int(result, second_of_day % 60, 10, 2, '0');
    if value.Nanoseconds > 0 {
        var fraction: u8[>..] = [];
        format_int(fraction, value.Nanoseconds, 10, 9, '0');
        var fraction_length = 9;
        var trailing = value.Nanoseconds;
        while trailing % 10 == 0 { trailing /= 10; fraction_length--; }
        result.push('.');
        result.append(fraction[..fraction_length]);
    }
    result.append(" +0000 UTC");
    return result, true;
}

fn any_timestamp_from_fields(
    year_value: i64, month_value: i64, day_value: i64,
    hour:       i64, minute: i64, second: i64, nanoseconds: i64,
) -> Timestamp {
    var year = year_value;
    var month = month_value;
    var day = day_value;
    if year <= 0 { year = 1; }
    if month <= 0 { month = 1; }
    if day <= 0 { day = 1; }
    let month_index = month - 1;
    let year_delta = any_timestamp_floor_div(month_index, 12);
    year += year_delta;
    month = month_index - year_delta * 12 + 1;
    let days = any_timestamp_days_from_civil(year, month, 1) + day - 1;
    return Timestamp {
        UnixSeconds: days * 86400 + hour * 3600 + minute * 60 + second,
        Nanoseconds: nanoseconds,
    };
}

fn parse_any_timestamp_digits(value: const u8[:]) -> i64, bool {
    if value.len == 0 { return 0, false; }
    var result: i64 = 0;
    for digit in value {
        if digit < '0' || digit > '9' { return 0, false; }
        result = result * 10 + digit - '0';
    }
    return result, true;
}

fn any_timestamp_read_be(value: const u8[:], start: i64, count: i64) -> u64 {
    var result: u64 = 0;
    for index in count { result = (result << 8) | value[start + index]; }
    return result;
}

fn any_timestamp_days_from_civil(year: i64, month: i64, day: i64) -> i64 {
    var adjusted_year = year;
    if month <= 2 { adjusted_year -= 1; }
    let era = any_timestamp_floor_div(adjusted_year, 400);
    let year_of_era = adjusted_year - era * 400;
    let adjusted_month = if month > 2 { month - 3 } else { month + 9 };
    let day_of_year = (153 * adjusted_month + 2) / 5 + day - 1;
    let day_of_era = year_of_era * 365 + year_of_era / 4 - year_of_era / 100 + day_of_year;
    return era * 146097 + day_of_era - 719468;
}

fn any_timestamp_floor_div(value: i64, divisor: i64) -> i64 {
    let quotient = value / divisor;
    let remainder = value % divisor;
    if value < 0 && remainder != 0 { return quotient - 1; }
    return quotient;
}

// ToArr copies a valid MessagePack array value into out's compact AnyArray
// representation. Non-array or invalid values clear out and return false,
// matching Go's empty result for an input that is not a []any.
fn ToArr(value: Any&, out: AnyArray&) -> bool {
    A::XClear(out);
    if value.kind != AnyTag.MessagePack { return false; }
    return AnyArrayFromMsgp(out, value.data);
}

// ToAX converts an explicit Any array into the packed A::X representation.
// The output is cleared on failure; null follows Go's empty-slice result.
fn ToAX(value: Any&, out: AnyArray&) -> bool {
    if AnyIsNull(value) {
        A::XClear(out);
        return true;
    }
    return ToArr(value, out);
}

// ToMSX projects an explicit string-keyed Any map into its canonical map form.
// Null matches Go's nil-map conversion and returns an empty map. Invalid values
// or non-string keys return false without exposing a partial result.
fn ToMSX(value: Any&) -> Any, bool {
    if !AnyIsValid(value) { return AnyInvalid(), false; }
    if AnyIsNull(value) {
        var empty_builder = AnyMapBegin();
        return AnyMapFinish(empty_builder), true;
    }
    let count, map_valid = AnyMapLen(value);
    if !map_valid { return AnyInvalid(), false; }

    var result_builder = AnyMapBegin();
    var result = AnyMapFinish(result_builder);
    for index in count {
        let key, item, entry_valid = AnyMapEntry(value, index);
        if !entry_valid { return AnyInvalid(), false; }
        let key_text, key_valid = AnyAsString(key);
        if !key_valid || !AnyMapSetString(result, key_text, item) { return AnyInvalid(), false; }
    }
    return result, true;
}

// ToMSS projects an explicit string-to-string Any map into a typed Goose
// dictionary. Goose callers use the dictionary directly in place of Go's
// runtime M.SS cast; backing owns the copied key and value bytes.
fn ToMSS(
    value:   Any&,
    backing: u8[>..]&,
) -> dictionary<const u8[:], const u8[:]>, bool {
    let empty = dictionary<const u8[:], const u8[:]> {};
    if !AnyIsValid(value) { return empty, false; }
    if AnyIsNull(value) { return empty, true; }
    if value.kind != AnyTag.MessagePack { return empty, false; }
    let root, root_valid = S::MsgpReadValue(value.data, 0);
    if !root_valid || root.kind != AnyKindMap { return empty, false; }
    let count, map_valid = AnyMapLen(value);
    if !map_valid { return empty, false; }
    for index in count {
        let key, item, entry_valid = AnyMapEntry(value, index);
        if !entry_valid { return empty, false; }
        let _, key_valid = AnyAsString(key);
        let _, item_valid = AnyAsString(item);
        if !key_valid || !item_valid { return empty, false; }
    }
    let result, result_valid = S::MsgpAsStrStrMap(value.data, backing);
    if !result_valid { return empty, false; }
    return result, true;
}

// ArrToStrArr converts each AnyArray element with X.ToS, retaining the
// original order and returning strings in Gotro's packed StringList form.
fn ArrToStrArr(any_arr: AnyArray&) -> A::StringList {
    var result = A::NewStringList();
    for index in AnyArrayLen(any_arr) {
        let value, valid = AnyArrayAt(any_arr, index);
        if !valid { return A::NewStringList(); }
        A::StringListPush(result, ToS(value));
    }
    return result;
}

// ArrToIntArr converts each AnyArray element with X.ToI, retaining order.
fn ArrToIntArr(any_arr: AnyArray&) -> i64[>..] {
    var result: i64[>..] = [];
    for index in AnyArrayLen(any_arr) {
        let value, valid = AnyArrayAt(any_arr, index);
        if !valid { return []; }
        result.push(ToI(value));
    }
    return result;
}

// ToAF converts each AnyArray element with X.ToF, retaining order.
fn ToAF(any_arr: AnyArray&) -> f64[>..] {
    var result: f64[>..] = [];
    for index in AnyArrayLen(any_arr) {
        let value, valid = AnyArrayAt(any_arr, index);
        if !valid { return []; }
        result.push(ToF(value));
    }
    return result;
}

fn ToMsgp(value: u8[:]) -> u8[>..] {
    var encoded: u8[>..] = [];
    S::MsgpAppendString(encoded, value);
    return encoded;
}

fn ToMsgp(value: bool) -> u8[>..] {
    var encoded: u8[>..] = [];
    S::MsgpAppendBool(encoded, value);
    return encoded;
}

fn ToMsgp(value: i8) -> u8[>..] {
    var encoded: u8[>..] = [0xD0];
    encoded.push(value as! u8);
    return encoded;
}

fn ToMsgp(value: i16) -> u8[>..] {
    var encoded: u8[>..] = [0xD1];
    binary::write_i16be(encoded, value);
    return encoded;
}

fn ToMsgp(value: i32) -> u8[>..] {
    var encoded: u8[>..] = [0xD2];
    binary::write_i32be(encoded, value);
    return encoded;
}

fn ToMsgp(value: i64) -> u8[>..] {
    var encoded: u8[>..] = [];
    any_msgp_append_int64(encoded, value);
    return encoded;
}

fn ToMsgp(value: u8) -> u8[>..] {
    return [0xCC, value];
}

fn ToMsgp(value: u16) -> u8[>..] {
    var encoded: u8[>..] = [0xCD];
    binary::write_u16be(encoded, value);
    return encoded;
}

fn ToMsgp(value: u32) -> u8[>..] {
    var encoded: u8[>..] = [0xCE];
    binary::write_u32be(encoded, value);
    return encoded;
}

fn ToMsgp(value: u64) -> u8[>..] {
    var encoded: u8[>..] = [];
    any_msgp_append_uint64(encoded, value);
    return encoded;
}

fn ToMsgp(value: f32) -> u8[>..] {
    var encoded: u8[>..] = [];
    S::MsgpAppendFloat32(encoded, value);
    return encoded;
}

fn ToMsgp(value: f64) -> u8[>..] {
    var encoded: u8[>..] = [];
    S::MsgpAppendFloat64(encoded, value);
    return encoded;
}

fn x_msgp_append_dictionary_encoded(output: u8[>..]&, encoded: const u8[:]) -> bool {
    if encoded.len == 0 { return false; }
    output.append(encoded);
    return true;
}
fn x_msgp_append_dictionary_value(output: u8[>..]&, value: const u8[:]) -> bool { return x_msgp_append_dictionary_encoded(output, ToMsgp(value)); }
fn x_msgp_append_dictionary_value(output: u8[>..]&, value: bool) -> bool { return x_msgp_append_dictionary_encoded(output, ToMsgp(value)); }
fn x_msgp_append_dictionary_value(output: u8[>..]&, value: i8) -> bool { return x_msgp_append_dictionary_encoded(output, ToMsgp(value)); }
fn x_msgp_append_dictionary_value(output: u8[>..]&, value: i16) -> bool { return x_msgp_append_dictionary_encoded(output, ToMsgp(value)); }
fn x_msgp_append_dictionary_value(output: u8[>..]&, value: i32) -> bool { return x_msgp_append_dictionary_encoded(output, ToMsgp(value)); }
fn x_msgp_append_dictionary_value(output: u8[>..]&, value: i64) -> bool { return x_msgp_append_dictionary_encoded(output, ToMsgp(value)); }
fn x_msgp_append_dictionary_value(output: u8[>..]&, value: u8) -> bool { return x_msgp_append_dictionary_encoded(output, ToMsgp(value)); }
fn x_msgp_append_dictionary_value(output: u8[>..]&, value: u16) -> bool { return x_msgp_append_dictionary_encoded(output, ToMsgp(value)); }
fn x_msgp_append_dictionary_value(output: u8[>..]&, value: u32) -> bool { return x_msgp_append_dictionary_encoded(output, ToMsgp(value)); }
fn x_msgp_append_dictionary_value(output: u8[>..]&, value: u64) -> bool { return x_msgp_append_dictionary_encoded(output, ToMsgp(value)); }
fn x_msgp_append_dictionary_value(output: u8[>..]&, value: f32) -> bool { return x_msgp_append_dictionary_encoded(output, ToMsgp(value)); }
fn x_msgp_append_dictionary_value(output: u8[>..]&, value: f64) -> bool { return x_msgp_append_dictionary_encoded(output, ToMsgp(value)); }
fn x_msgp_append_dictionary_value(output: u8[>..]&, value: Any) -> bool { return x_msgp_append_dictionary_encoded(output, AnyToMsgp(value)); }

recursive fn x_msgp_append_dictionary_value<T>(output: u8[>..]&, values: const T[:]) -> bool {
    S::MsgpAppendArrayHeader(output, values.len);
    for index in values.len {
        let value = values[index];
        if !x_msgp_append_dictionary_value(output, value) { return false; }
    }
    return true;
}

fn x_msgp_dictionary<K, V>(values: dictionary<K, V>&) -> u8[>..] {
    var keys: K[>..] = [];
    values.each() { key, _ => keys.push(key); };
    var encoded: u8[>..] = [];
    S::MsgpAppendMapHeader(encoded, keys.len);
    for index in keys.len {
        let key = keys[index];
        let value = values.get(key);
        guard value else { return []; }
        encoded.append(ToMsgp(key));
        if !x_msgp_append_dictionary_value(encoded, value) { return []; }
    }
    return encoded;
}

fn ToMsgp<V>(values: dictionary<const u8[:], V>&) -> u8[>..] { return x_msgp_dictionary(values); }
fn ToMsgp<V>(values: dictionary<bool, V>&) -> u8[>..] { return x_msgp_dictionary(values); }
fn ToMsgp<V>(values: dictionary<f32, V>&) -> u8[>..] { return x_msgp_dictionary(values); }
fn ToMsgp<V>(values: dictionary<f64, V>&) -> u8[>..] { return x_msgp_dictionary(values); }
fn ToMsgp<V>(values: dictionary<i8, V>&) -> u8[>..] { return x_msgp_dictionary(values); }
fn ToMsgp<V>(values: dictionary<i16, V>&) -> u8[>..] { return x_msgp_dictionary(values); }
fn ToMsgp<V>(values: dictionary<i32, V>&) -> u8[>..] { return x_msgp_dictionary(values); }
fn ToMsgp<V>(values: dictionary<i64, V>&) -> u8[>..] { return x_msgp_dictionary(values); }
fn ToMsgp<V>(values: dictionary<u8, V>&) -> u8[>..] { return x_msgp_dictionary(values); }
fn ToMsgp<V>(values: dictionary<u16, V>&) -> u8[>..] { return x_msgp_dictionary(values); }
fn ToMsgp<V>(values: dictionary<u32, V>&) -> u8[>..] { return x_msgp_dictionary(values); }
fn ToMsgp<V>(values: dictionary<u64, V>&) -> u8[>..] { return x_msgp_dictionary(values); }

fn ToMsgp(values: AnyArray&) -> u8[>..] { return AnyArrayToMsgp(values); }
fn ToMsgp(values: A::MSX&) -> u8[>..] { return MSXToMsgp(values); }

fn ToMsgp(value: Any&) -> u8[>..] { return AnyToMsgp(value); }

fn ToJson(value: Any&) -> u8[>..] {
    let encoded, valid = AnyToJson(value);
    if !valid { return []; }
    return encoded;
}

fn ToJson(values: AnyArray&) -> u8[>..] {
    let encoded, valid = AnyArrayToJson(values);
    if !valid { return []; }
    return encoded;
}

fn ToJson(values: A::MSX&) -> u8[>..] {
    let encoded, valid = MSXToJson(values);
    if !valid { return []; }
    return encoded;
}
