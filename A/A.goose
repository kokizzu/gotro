import std;
import binary;
import json;
import math;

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

// MSX is a separate packed array for string-keyed dynamic map values.
root struct MSX {
    items:    XItem[>..] = [],
    payloads: u8[>..]    = [],
    is_null:  bool       = false,
}

fn XClear(values: X&) {
    values.items = [];
    values.payloads = [];
}

fn MSXClear(values: MSX&) {
    values.items = [];
    values.payloads = [];
    values.is_null = false;
}

fn XLen(values: X&) -> i64 {
    return values.items.len;
}

fn MSXLen(values: MSX&) -> i64 { return values.items.len; }

fn MSXPayloadAt(values: MSX&, start: u32, end: u32) -> const u8[:], bool {
    let start_index = start as! i64;
    let end_index = end as! i64;
    if start_index > end_index || end_index > values.payloads.len { return "", false; }
    return values.payloads[start_index..end_index], true;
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

// XPushMessagePack stores one complete, validated MessagePack value.
fn XPushMessagePack(values: X&, value: const u8[:]) -> bool {
    if values.payloads.len + value.len > 4294967295 { return false; }
    let value_end, valid = MsgpValueEnd(value, 0);
    if !valid || value_end != value.len { return false; }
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

fn StrJoin(values: StringList&, separator: u8[:]) -> u8[>..] {
    var result: u8[>..] = [];
    for index in StringListLen(values) {
        if index > 0 { result.append(separator); }
        result.append(StringListAt(values, index));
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

fn JsonString(value: const u8[:]) -> u8[>..] {
    var result: u8[>..] = [];
    json_append_go_string(result, value);
    return result;
}

// AppendJsonString writes one Go-compatible JSON string literal into output.
fn AppendJsonString(output: u8[>..]&, value: const u8[:]) {
    json_append_go_string(output, value);
}

fn json_append_go_utf8_sequence_len(value: const u8[:], offset: i64) -> i64, bool {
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

fn json_append_go_valid_string_segment(output: u8[>..]&, value: const u8[:]) {
    if value.len == 0 { return; }
    var encoded: u8[>..] = [];
    json::format_string(encoded, value);
    if encoded.len >= 2 { output.append(encoded[1..encoded.len - 1]); }
}

fn json_append_go_string(output: u8[>..]&, value: const u8[:]) {
    var encoded: u8[>..] = [];
    encoded.push('"');
    var offset = 0;
    var segment_start = 0;
    while offset < value.len {
        let length, valid = json_append_go_utf8_sequence_len(value, offset);
        if valid { offset += length; continue; }
        json_append_go_valid_string_segment(encoded, value[segment_start..offset]);
        encoded.append("\\ufffd");
        offset++;
        segment_start = offset;
    }
    json_append_go_valid_string_segment(encoded, value[segment_start..]);
    encoded.push('"');
    var skip = 0;
    for index in encoded.len {
        if skip > 0 { skip--; continue; }
        let byte = encoded[index];
        if byte == '<' { output.append("\\u003c"); }
        else if byte == '>' { output.append("\\u003e"); }
        else if byte == '&' { output.append("\\u0026"); }
        else if byte == 0xE2 && index + 2 < encoded.len && encoded[index + 1] == 0x80
            && encoded[index + 2] == 0xA8 {
            output.append("\\u2028");
            skip = 2;
        } else if byte == 0xE2 && index + 2 < encoded.len && encoded[index + 1] == 0x80
            && encoded[index + 2] == 0xA9 {
            output.append("\\u2029");
            skip = 2;
        } else { output.push(byte); }
    }
}

fn JsonFloat(value: f64) -> u8[>..] {
    if !is_finite(value) { return []; }
    var result: u8[>..] = [];
    json_append_go_float(result, value);
    return result;
}

fn json_append_go_float(output: u8[>..]&, value: f64) {
    var formatted: u8[>..] = [];
    json::format_number(formatted, value);
    var exponent_at: i64 = -1;
    for index in formatted.len {
        if formatted[index] == 'e' || formatted[index] == 'E' {
            exponent_at = index;
            break;
        }
    }
    if exponent_at < 0 {
        let mantissa_end = if formatted.len >= 2 && formatted[formatted.len - 2] == '.'
            && formatted[formatted.len - 1] == '0' { formatted.len - 2 } else { formatted.len };
        output.append(formatted[..mantissa_end]);
        return;
    }
    if json_append_fixed_exponent_float(output, formatted, exponent_at) { return; }
    let mantissa_end = if exponent_at >= 2 && formatted[exponent_at - 2] == '.'
        && formatted[exponent_at - 1] == '0' { exponent_at - 2 } else { exponent_at };
    output.append(formatted[0..mantissa_end]);
    output.push('e');
    var exponent_start = exponent_at + 1;
    if exponent_start < formatted.len && (formatted[exponent_start] == '+' || formatted[exponent_start] == '-') {
        output.push(formatted[exponent_start]);
        exponent_start++;
    } else { output.push('+'); }
    if formatted.len - exponent_start < 2 { output.push('0'); }
    output.append(formatted[exponent_start..]);
}

fn json_append_fixed_exponent_float(
    output: u8[>..]&, formatted: const u8[:], exponent_at: i64,
) -> bool {
    var exponent_start = exponent_at + 1;
    var exponent_sign: i64 = 1;
    if exponent_start < formatted.len && formatted[exponent_start] == '+' { exponent_start++; }
    else if exponent_start < formatted.len && formatted[exponent_start] == '-' {
        exponent_sign = -1;
        exponent_start++;
    }
    if exponent_start >= formatted.len { return false; }
    var exponent: i64 = 0;
    for index in formatted.len - exponent_start {
        let byte = formatted[exponent_start + index];
        if byte < '0' || byte > '9' { return false; }
        exponent = exponent * 10 + (byte - '0');
    }
    exponent *= exponent_sign;
    if exponent < -6 || exponent >= 21 { return false; }

    let negative = formatted.len > 0 && formatted[0] == '-';
    let mantissa_start = if negative { 1 } else { 0 };
    var digits:                u8[>..] = [];
    var digits_before_decimal: i64     = 0;
    var after_decimal = false;
    for index in exponent_at - mantissa_start {
        let byte = formatted[mantissa_start + index];
        if byte == '.' { after_decimal = true; }
        else {
            if byte < '0' || byte > '9' { return false; }
            digits.push(byte);
            if !after_decimal { digits_before_decimal++; }
        }
    }
    if digits.len == 0 { return false; }
    var significant_length = digits.len;
    while significant_length > 1 && digits[significant_length - 1] == '0' { significant_length--; }
    let decimal_position = digits_before_decimal + exponent;

    if negative { output.push('-'); }
    if decimal_position <= 0 {
        output.append("0.");
        for _ in -decimal_position { output.push('0'); }
        output.append(digits[..significant_length]);
    } else if decimal_position >= significant_length {
        output.append(digits[..significant_length]);
        for _ in decimal_position - significant_length { output.push('0'); }
    } else {
        output.append(digits[..decimal_position]);
        output.push('.');
        output.append(digits[decimal_position..significant_length]);
    }
    return true;
}

fn parse_i64_saturating(value: const u8[:]) -> i64 {
    var index = 0;
    var negative = false;
    if value.len == 0 { return 0; }
    if value[0] == '-' { negative = true; index = 1; }
    else if value[0] == '+' { index = 1; }
    if index == value.len { return 0; }

    var limit: u64 = 0x7FFFFFFFFFFFFFFF;
    if negative { limit = 0x8000000000000000; }
    var magnitude: u64 = 0;
    while index < value.len {
        let character = value[index];
        if character < '0' || character > '9' { return 0; }
        let digit = (character - '0') as! u64;
        if magnitude > (limit - digit) / 10 {
            if negative { return -0x7FFFFFFFFFFFFFFF - 1; }
            return 0x7FFFFFFFFFFFFFFF;
        }
        magnitude = magnitude * 10 + digit;
        index++;
    }
    if negative {
        if magnitude == 0x8000000000000000 { return -0x7FFFFFFFFFFFFFFF - 1; }
        return 0 - (magnitude as! i64);
    }
    return magnitude as! i64;
}

fn StrToInt(values: const u8[:][:]) -> i64[>..] {
    var result: i64[>..] = [];
    for value in values {
        if value.len == 0 { continue; }
        result.push(parse_i64_saturating(value));
    }
    return result;
}

fn StrToInt(values: StringList&) -> i64[>..] {
    var result: i64[>..] = [];
    for index in StringListLen(values) {
        let value = StringListAt(values, index);
        if value.len == 0 { continue; }
        result.push(parse_i64_saturating(value));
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

fn StrContains(values: StringList&, value: u8[:]) -> bool {
    return StringListContains(values, value);
}

fn StrAppendIfNotExists(values: const u8[:][:], value: u8[:]) -> StringList {
    var result = StringListFrom(values);
    if !StrContains(values, value) { StringListPush(result, value); }
    return result;
}

fn StrAppendIfNotExists(values: StringList&, value: u8[:]) -> StringList {
    var result = NewStringList();
    for index in StringListLen(values) { StringListPush(result, StringListAt(values, index)); }
    if !StringListContains(values, value) { StringListPush(result, value); }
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

fn StrsAppendIfNotExists(values: const u8[:][:], additions: const u8[:][:]) -> StringList {
    var result = StringListFrom(values);
    for value in additions {
        if !StringListContains(result, value) { StringListPush(result, value); }
    }
    return result;
}

fn StrsAppendIfNotExists(values: StringList&, additions: const u8[:][:]) -> StringList {
    var result = NewStringList();
    for index in StringListLen(values) { StringListPush(result, StringListAt(values, index)); }
    for value in additions {
        if !StringListContains(result, value) { StringListPush(result, value); }
    }
    return result;
}

fn StrsAppendIfNotExists(values: const u8[:][:], additions: StringList&) -> StringList {
    var result = StringListFrom(values);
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

// email_trim_space mirrors Go's strings.TrimSpace without importing S, which depends on A.
fn email_trim_space(value: u8[:]) -> u8[>..] {
    var offset = 0;
    var start = value.len;
    var end = 0;
    while offset < value.len {
        let codepoint, length = email_decode_rune(value, offset);
        if !email_is_space(codepoint) {
            if start == value.len { start = offset; }
            end = offset + length;
        }
        offset += length;
    }
    if start == value.len { return []; }
    return str(value[start..end]);
}

fn email_decode_rune(value: u8[:], offset: i64) -> i64, i64 {
    let first = value[offset];
    if first < 0x80 { return first, 1; }
    if first < 0xC2 || first > 0xF4 { return 0xFFFD, 1; }
    if first <= 0xDF {
        if offset + 1 >= value.len || (value[offset + 1] & 0xC0) != 0x80 { return 0xFFFD, 1; }
        var codepoint: i64 = first & 0x1F;
        codepoint = (codepoint << 6) | (value[offset + 1] & 0x3F);
        return codepoint, 2;
    }
    if first <= 0xEF {
        if offset + 2 >= value.len || (value[offset + 1] & 0xC0) != 0x80 || (value[offset + 2] & 0xC0) != 0x80 {
            return 0xFFFD, 1;
        }
        let second = value[offset + 1];
        if (first == 0xE0 && second < 0xA0) || (first == 0xED && second >= 0xA0) { return 0xFFFD, 1; }
        var codepoint: i64 = first & 0x0F;
        codepoint = (codepoint << 6) | (second & 0x3F);
        codepoint = (codepoint << 6) | (value[offset + 2] & 0x3F);
        return codepoint, 3;
    }
    if offset + 3 >= value.len || (value[offset + 1] & 0xC0) != 0x80 ||
        (value[offset + 2] & 0xC0) != 0x80 || (value[offset + 3] & 0xC0) != 0x80 {
        return 0xFFFD, 1;
    }
    let second = value[offset + 1];
    if (first == 0xF0 && second < 0x90) || (first == 0xF4 && second > 0x8F) { return 0xFFFD, 1; }
    var codepoint: i64 = first & 0x07;
    codepoint = (codepoint << 6) | (second & 0x3F);
    codepoint = (codepoint << 6) | (value[offset + 2] & 0x3F);
    codepoint = (codepoint << 6) | (value[offset + 3] & 0x3F);
    return codepoint, 4;
}

// email_is_space matches Go's Unicode whitespace set.
fn email_is_space(codepoint: i64) -> bool {
    if codepoint >= 0x09 && codepoint <= 0x0D { return true; }
    if codepoint == 0x20 || codepoint == 0x85 || codepoint == 0xA0 || codepoint == 0x1680 { return true; }
    if codepoint >= 0x2000 && codepoint <= 0x200A { return true; }
    return codepoint == 0x2028 || codepoint == 0x2029 || codepoint == 0x202F ||
        codepoint == 0x205F || codepoint == 0x3000;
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
        let trimmed = email_trim_space(address);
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
        if !is_finite(value) { return []; }
    }
    var result: u8[>..] = [];
    result.push('[');
    for index in values.len {
        if index > 0 { result.push(','); }
        json_append_go_float(result, values[index]);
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
        json_append_go_string(result, values[index]);
    }
    result.push(']');
    return result;
}

fn ToJsonStringList(values: StringList&) -> u8[>..] {
    var result: u8[>..] = [];
    result.push('[');
    for index in values.count {
        if index > 0 { result.push(','); }
        json_append_go_string(result, StringListAt(values, index));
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

// MsgpValueEnd returns the byte offset after one complete MessagePack value.
// It rejects malformed markers, truncated fields, and excessive nesting.
fn MsgpValueEnd(text: const u8[:], offset: i64) -> i64, bool {
    return msgp_value_end(text, offset, 0);
}

recursive fn msgp_value_end(text: const u8[:], offset: i64, depth: i64) -> i64, bool {
    if depth > 64 || offset < 0 || offset >= text.len { return offset, false; }
    let marker = text[offset];
    if marker <= 0x7F || marker >= 0xE0 || marker == 0xC0 || marker == 0xC2 || marker == 0xC3 {
        return offset + 1, true;
    }
    if marker >= 0xA0 && marker <= 0xBF { return msgp_checked_end(text, offset + 1, marker & 0x1F); }
    if marker >= 0x90 && marker <= 0x9F { return msgp_children_end(text, offset + 1, marker & 0x0F, depth); }
    if marker >= 0x80 && marker <= 0x8F { return msgp_children_end(text, offset + 1, (marker & 0x0F) * 2, depth); }
    if marker == 0xC1 { return offset, false; }
    if marker == 0xCC || marker == 0xD0 { return msgp_checked_end(text, offset + 1, 1); }
    if marker == 0xCD || marker == 0xD1 { return msgp_checked_end(text, offset + 1, 2); }
    if marker == 0xCE || marker == 0xD2 || marker == 0xCA { return msgp_checked_end(text, offset + 1, 4); }
    if marker == 0xCF || marker == 0xD3 || marker == 0xCB { return msgp_checked_end(text, offset + 1, 8); }
    if marker == 0xC4 || marker == 0xD9 {
        let length, ok = binary::read_u8(text, offset + 1);
        if !ok { return offset, false; }
        return msgp_checked_end(text, offset + 2, length);
    }
    if marker == 0xC5 || marker == 0xDA || marker == 0xDC || marker == 0xDE {
        let length, ok = binary::read_u16be(text, offset + 1);
        if !ok { return offset, false; }
        if marker == 0xDC { return msgp_children_end(text, offset + 3, length, depth); }
        if marker == 0xDE { return msgp_children_end(text, offset + 3, length * 2, depth); }
        return msgp_checked_end(text, offset + 3, length);
    }
    if marker == 0xC6 || marker == 0xDB || marker == 0xDD || marker == 0xDF {
        let length, ok = binary::read_u32be(text, offset + 1);
        if !ok { return offset, false; }
        if marker == 0xDD { return msgp_children_end(text, offset + 5, length, depth); }
        if marker == 0xDF {
            let item_count: i64 = length;
            return msgp_children_end(text, offset + 5, item_count * 2, depth);
        }
        return msgp_checked_end(text, offset + 5, length);
    }
    if marker == 0xD4 || marker == 0xD5 || marker == 0xD6 || marker == 0xD7 || marker == 0xD8 {
        let length, start, ok = msgp_extension_length(text, offset, marker);
        if !ok { return offset, false; }
        return msgp_checked_end(text, start, length);
    }
    if marker == 0xC7 {
        let length, ok = binary::read_u8(text, offset + 1);
        if !ok { return offset, false; }
        return msgp_checked_end(text, offset + 3, length);
    }
    if marker == 0xC8 {
        let length, ok = binary::read_u16be(text, offset + 1);
        if !ok { return offset, false; }
        return msgp_checked_end(text, offset + 4, length);
    }
    if marker == 0xC9 {
        let length, ok = binary::read_u32be(text, offset + 1);
        if !ok { return offset, false; }
        return msgp_checked_end(text, offset + 6, length);
    }
    return offset, false;
}

fn msgp_checked_end(text: const u8[:], start: i64, length: i64) -> i64, bool {
    if start < 0 || length < 0 || start > text.len || length > text.len - start { return start, false; }
    return start + length, true;
}

fn msgp_extension_length(text: const u8[:], offset: i64, marker: u8) -> i64, i64, bool {
    if marker == 0xD4 { return 1, offset + 2, offset + 2 <= text.len; }
    if marker == 0xD5 { return 2, offset + 2, offset + 2 <= text.len; }
    if marker == 0xD6 { return 4, offset + 2, offset + 2 <= text.len; }
    if marker == 0xD7 { return 8, offset + 2, offset + 2 <= text.len; }
    if marker == 0xD8 { return 16, offset + 2, offset + 2 <= text.len; }
    return 0, offset, false;
}

recursive fn msgp_children_end(text: const u8[:], start: i64, count: i64, depth: i64) -> i64, bool {
    if count < 0 || start < 0 || start > text.len || count > text.len - start { return start, false; }
    var offset = start;
    for _ in count {
        let next, ok = msgp_value_end(text, offset, depth + 1);
        if !ok { return offset, false; }
        offset = next;
    }
    return offset, true;
}
