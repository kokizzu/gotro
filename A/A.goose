import std;
import binary;
import json;

namespace A;

// XItem is the fixed-size tagged-union entry stored in a heterogeneous X.
// Strings, binary values, and MessagePack fallbacks refer into X.payloads.
enum XItem {
    Null,
    Bool { value: bool },
    Int { value: i64 },
    UInt { value: u64 },
    Float { value: f64 },
    String { start: u32, end: u32 },
    Binary { start: u32, end: u32 },
    MessagePack { start: u32, end: u32 },
}

// X is the packed Goose counterpart of Go's []any. Variable-size payloads
// share one byte buffer instead of allocating one resizable value per item.
root struct X {
    items:    XItem[>..] = [],
    payloads: u8[>..]    = [],
}

fn XClear(values: X&) {
    values.items = [];
    values.payloads = [];
}

fn XLen(values: X&) -> i64 {
    return values.items.len;
}

fn XItemAt(values: X&, index: i64) -> XItem, bool {
    if index < 0 || index >= values.items.len { return XItem.Null, false; }
    return values.items[index], true;
}

fn XPayloadAt(values: X&, start: u32, end: u32) -> const u8[:], bool {
    let start_index = start as! i64;
    let end_index = end as! i64;
    if start_index > end_index || end_index > values.payloads.len { return "", false; }
    return values.payloads[start_index..end_index], true;
}

fn XPushNull(values: X&) -> bool {
    values.items.push(XItem.Null);
    return true;
}

fn XPushBool(values: X&, value: bool) -> bool {
    values.items.push(XItem.Bool { value: value });
    return true;
}

fn XPushInt(values: X&, value: i64) -> bool {
    values.items.push(XItem.Int { value: value });
    return true;
}

fn XPushUInt(values: X&, value: u64) -> bool {
    values.items.push(XItem.UInt { value: value });
    return true;
}

fn XPushFloat(values: X&, value: f64) -> bool {
    values.items.push(XItem.Float { value: value });
    return true;
}

fn XPushString(values: X&, value: const u8[:]) -> bool {
    if values.payloads.len + value.len > 4294967295 { return false; }
    let start = values.payloads.len as! u32;
    let end = (values.payloads.len + value.len) as! u32;
    values.payloads.append(value);
    values.items.push(XItem.String { start: start, end: end });
    return true;
}

fn XPushBinary(values: X&, value: const u8[:]) -> bool {
    if values.payloads.len + value.len > 4294967295 { return false; }
    let start = values.payloads.len as! u32;
    let end = (values.payloads.len + value.len) as! u32;
    values.payloads.append(value);
    values.items.push(XItem.Binary { start: start, end: end });
    return true;
}

// XPushMessagePack stores one raw value; callers should use X::AnyArrayPush
// when they need validation before appending.
fn XPushMessagePack(values: X&, value: const u8[:]) -> bool {
    if values.payloads.len + value.len > 4294967295 { return false; }
    let start = values.payloads.len as! u32;
    let end = (values.payloads.len + value.len) as! u32;
    values.payloads.append(value);
    values.items.push(XItem.MessagePack { start: start, end: end });
    return true;
}

fn XToMsgp(values: X&) -> u8[>..] {
    let encoded, _valid = XToMsgpChecked(values);
    return encoded;
}

// XToMsgpChecked returns false for invalid payload offsets; a valid empty X
// still encodes as the one-byte empty-array MessagePack value.
fn XToMsgpChecked(values: X&) -> u8[>..], bool {
    var encoded: u8[>..] = [];
    msgpack_array_header(encoded, values.items.len);
    for index in values.items.len {
        match values.items[index] {
            Null => { encoded.push(0xC0); },
            Bool item => { encoded.push(if item.value { 0xC3 } else { 0xC2 }); },
            Int item => { msgpack_int(encoded, item.value); },
            UInt item => { msgpack_uint(encoded, item.value); },
            Float item => { encoded.push(0xCB); binary::write_f64be(encoded, item.value); },
            String item => {
                let value, valid = XPayloadAt(values, item.start, item.end);
                if !valid { return [], false; }
                msgpack_string(encoded, value);
            },
            Binary item => {
                let value, valid = XPayloadAt(values, item.start, item.end);
                if !valid { return [], false; }
                msgpack_binary(encoded, value);
            },
            MessagePack item => {
                let value, valid = XPayloadAt(values, item.start, item.end);
                if !valid { return [], false; }
                encoded.append(value);
            },
        }
    }
    return encoded, true;
}

fn ToMsgp(values: X&) -> u8[>..] { return XToMsgp(values); }
fn ToMsgpChecked(values: X&) -> u8[>..], bool { return XToMsgpChecked(values); }

fn msgpack_binary(out: u8[>..]&, value: const u8[:]) {
    let length = value.len;
    assert(length <= 0xFFFFFFFF);
    if length <= 0xFF {
        out.push(0xC4);
        out.push(length as! u8);
    } else if length <= 0xFFFF {
        out.push(0xC5);
        binary::write_u16be(out, length as! u16);
    } else {
        out.push(0xC6);
        binary::write_u32be(out, length as! u32);
    }
    out.append(value);
}

// StringList stores variable-length strings in one byte buffer with spans.
struct StringList {
    count: i64,
    data:  u8[>..],
}

fn NewStringList() -> StringList {
    return StringList { count: 0, data: [] };
}

fn StringListClear(values: StringList&) {
    values.count = 0;
    values.data = [];
}

fn StringListPush(values: StringList&, value: u8[:]) {
    format_uleb(values.data, value.len);
    values.data.append(value);
    values.count += 1;
}

fn StringListLen(values: StringList&) -> i64 {
    return values.count;
}

fn StringListAt(values: StringList&, index: i64) -> u8[:] {
    assert(index >= 0 && index < values.count);
    var offset = 0;
    for current in (index + 1) {
        let length, header = parse_uleb(values.data[offset..]);
        offset += header;
        if current == index { return values.data[offset..offset + length]; }
        offset += length;
    }
    abort("StringList index out of range");
}

fn StringListFrom(values: const u8[:][:]) -> StringList {
    var result = NewStringList();
    for value in values { StringListPush(result, value); }
    return result;
}

fn StrJoin(values: const u8[:][:], separator: u8[:]) -> u8[>..] {
    var result: u8[>..] = [];
    for index in values.len {
        if index > 0 { result.append(separator); }
        result.append(values[index]);
    }
    return result;
}

fn IntJoin(values: i64[:], separator: u8[:]) -> u8[>..] {
    var result: u8[>..] = [];
    for index in values.len {
        if index > 0 { result.append(separator); }
        format(result, values[index]);
    }
    return result;
}

fn UIntJoin(values: u64[:], separator: u8[:]) -> u8[>..] {
    var result: u8[>..] = [];
    for index in values.len {
        if index > 0 { result.append(separator); }
        format(result, values[index]);
    }
    return result;
}

fn StrToInt(values: const u8[:][:]) -> i64[>..] {
    var result: i64[>..] = [];
    for value in values {
        if value.len == 0 { continue; }
        let parsed, valid = parse_int(value);
        if valid { result.push(parsed); }
        else { result.push(0); }
    }
    return result;
}

fn StrContains(values: const u8[:][:], value: u8[:]) -> bool {
    for current in values {
        if current == value { return true; }
    }
    return false;
}

fn IntContains(values: i64[:], value: i64) -> bool {
    for current in values {
        if current == value { return true; }
    }
    return false;
}

fn StringListContains(values: StringList&, value: u8[:]) -> bool {
    for index in StringListLen(values) {
        if StringListAt(values, index) == value { return true; }
    }
    return false;
}

fn StrAppendIfNotExists(values: const u8[:][:], value: u8[:]) -> StringList {
    var result = StringListFrom(values);
    if !StrContains(values, value) { StringListPush(result, value); }
    return result;
}

fn IntAppendIfNotExists(values: i64[:], value: i64) -> i64[>..] {
    var result: i64[>..] = [];
    for current in values { result.push(current); }
    if !IntContains(values, value) { result.push(value); }
    return result;
}

fn StrsAppendIfNotExists(values: StringList&, additions: StringList&) -> StringList {
    var result = NewStringList();
    for index in StringListLen(values) { StringListPush(result, StringListAt(values, index)); }
    for index in StringListLen(additions) {
        let value = StringListAt(additions, index);
        if !StringListContains(result, value) { StringListPush(result, value); }
    }
    return result;
}

fn IntsAppendIfNotExists(values: i64[:], additions: i64[:]) -> i64[>..] {
    var result: i64[>..] = [];
    for current in values { result.push(current); }
    for value in additions {
        if !IntContains(result, value) { result.push(value); }
    }
    return result;
}

fn ParseEmail(addresses: u8[:], name: u8[:]) -> StringList {
    var safe_name: u8[>..] = [];
    for character in name {
        if character == ',' || character == '.' || character == '<' || character == '>' || character == '(' || character == ')' {
            safe_name.push('_');
        } else {
            safe_name.push(character);
        }
    }

    var result = NewStringList();
    let parts = split(addresses, ',');
    for address in parts {
        let trimmed = trim(address);
        if trimmed.len == 0 { continue; }
        StringListPush(result, str(safe_name, "<", trimmed, ">"));
    }
    return result;
}

fn FloatExist(values: f64[:], value: f64) -> bool {
    for current in values {
        if current == value { return true; }
    }
    return false;
}

fn ToMsgpIntArray(values: i64[:]) -> u8[>..] {
    var result: u8[>..] = [];
    msgpack_array_header(result, values.len);
    for value in values { msgpack_int(result, value); }
    return result;
}

fn ToMsgpBoolArray(values: bool[:]) -> u8[>..] {
    var result: u8[>..] = [];
    msgpack_array_header(result, values.len);
    for value in values {
        if value { result.push(0xC3); } else { result.push(0xC2); }
    }
    return result;
}

fn ToMsgpUIntArray(values: u64[:]) -> u8[>..] {
    var result: u8[>..] = [];
    msgpack_array_header(result, values.len);
    for value in values { msgpack_uint(result, value); }
    return result;
}

fn ToMsgpFloatArray(values: f64[:]) -> u8[>..] {
    var result: u8[>..] = [];
    msgpack_array_header(result, values.len);
    for value in values {
        result.push(0xCB);
        binary::write_f64be(result, value);
    }
    return result;
}

fn ToMsgpStringList(values: StringList&) -> u8[>..] {
    var result: u8[>..] = [];
    msgpack_array_header(result, values.count);
    for index in values.count { msgpack_string(result, StringListAt(values, index)); }
    return result;
}

fn ToJsonIntArray(values: i64[:]) -> u8[>..] {
    var result: u8[>..] = [];
    result.push('[');
    for index in values.len {
        if index > 0 { result.push(','); }
        json::format_int(result, values[index]);
    }
    result.push(']');
    return result;
}

fn ToJsonUIntArray(values: u64[:]) -> u8[>..] {
    var result: u8[>..] = [];
    result.push('[');
    for index in values.len {
        if index > 0 { result.push(','); }
        format_uint(result, values[index]);
    }
    result.push(']');
    return result;
}

fn ToJsonFloatArray(values: f64[:]) -> u8[>..] {
    for value in values {
        if value != value || value > 1.0e308 || value < -1.0e308 { return []; }
    }
    var result: u8[>..] = [];
    result.push('[');
    for index in values.len {
        if index > 0 { result.push(','); }
        json::format_number(result, values[index]);
    }
    result.push(']');
    return result;
}

fn ToJsonBoolArray(values: bool[:]) -> u8[>..] {
    var result: u8[>..] = [];
    result.push('[');
    for index in values.len {
        if index > 0 { result.push(','); }
        json::format_bool(result, values[index]);
    }
    result.push(']');
    return result;
}

fn ToJsonStringArray(values: const u8[:][:]) -> u8[>..] {
    var result: u8[>..] = [];
    result.push('[');
    for index in values.len {
        if index > 0 { result.push(','); }
        json::format_string(result, values[index]);
    }
    result.push(']');
    return result;
}

fn ToJsonStringList(values: StringList&) -> u8[>..] {
    var result: u8[>..] = [];
    result.push('[');
    for index in values.count {
        if index > 0 { result.push(','); }
        json::format_string(result, StringListAt(values, index));
    }
    result.push(']');
    return result;
}

fn ToJson(values: i64[:]) -> u8[>..] { return ToJsonIntArray(values); }
fn ToJson(values: u64[:]) -> u8[>..] { return ToJsonUIntArray(values); }
fn ToJson(values: f64[:]) -> u8[>..] { return ToJsonFloatArray(values); }
fn ToJson(values: bool[:]) -> u8[>..] { return ToJsonBoolArray(values); }
fn ToJson(values: const u8[:][:]) -> u8[>..] { return ToJsonStringArray(values); }
fn ToJson(values: StringList&) -> u8[>..] { return ToJsonStringList(values); }

fn ToMsgp(values: i64[:]) -> u8[>..] { return ToMsgpIntArray(values); }
fn ToMsgp(values: u64[:]) -> u8[>..] { return ToMsgpUIntArray(values); }
fn ToMsgp(values: f64[:]) -> u8[>..] { return ToMsgpFloatArray(values); }
fn ToMsgp(values: bool[:]) -> u8[>..] { return ToMsgpBoolArray(values); }
fn ToMsgp(values: StringList&) -> u8[>..] { return ToMsgpStringList(values); }

fn msgpack_array_header(out: u8[>..]&, count: i64) {
    assert(count >= 0 && count <= 0xFFFFFFFF);
    if count <= 15 { out.push(0x90 | (count as! u8)); }
    else if count <= 0xFFFF {
        out.push(0xDC);
        binary::write_u16be(out, count as! u16);
    } else {
        out.push(0xDD);
        binary::write_u32be(out, count as! u32);
    }
}

fn msgpack_int(out: u8[>..]&, value: i64) {
    if value >= 0 {
        if value <= 0x7F { out.push(value as! u8); }
        else if value <= 0xFF { out.push(0xCC); out.push(value as! u8); }
        else if value <= 0xFFFF { out.push(0xCD); binary::write_u16be(out, value as! u16); }
        else if value <= 0xFFFFFFFF { out.push(0xCE); binary::write_u32be(out, value as! u32); }
        else { out.push(0xCF); binary::write_u64be(out, value as! u64); }
    } else if value >= -32 { out.push(value as! u8); }
    else if value >= -128 { out.push(0xD0); out.push(value as! u8); }
    else if value >= -32768 { out.push(0xD1); binary::write_i16be(out, value as! i16); }
    else if value >= -2147483648 { out.push(0xD2); binary::write_i32be(out, value as! i32); }
    else { out.push(0xD3); binary::write_i64be(out, value); }
}

fn msgpack_uint(out: u8[>..]&, value: u64) {
    if value <= 0x7F { out.push(value as! u8); }
    else if value <= 0xFF { out.push(0xCC); out.push(value as! u8); }
    else if value <= 0xFFFF { out.push(0xCD); binary::write_u16be(out, value as! u16); }
    else if value <= 0xFFFFFFFF { out.push(0xCE); binary::write_u32be(out, value as! u32); }
    else { out.push(0xCF); binary::write_u64be(out, value); }
}

fn msgpack_string(out: u8[>..]&, value: u8[:]) {
    let length = value.len;
    if length <= 31 { out.push(0xA0 | (length as! u8)); }
    else if length <= 0xFF { out.push(0xD9); out.push(length as! u8); }
    else if length <= 0xFFFF {
        out.push(0xDA);
        binary::write_u16be(out, length as! u16);
    } else {
        assert(length <= 0xFFFFFFFF);
        out.push(0xDB);
        binary::write_u32be(out, length as! u32);
    }
    out.append(value);
}
