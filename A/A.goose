import std;
import binary;
import base64;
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
    is_null:  bool       = false,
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
    values.is_null = false;
}

fn XSetNull(values: X&) {
    values.items = [];
    values.payloads = [];
    values.is_null = true;
}

fn XIsNull(values: X&) -> bool {
    return values.is_null;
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
    values.is_null = false;
    values.items.push(XItem.Null);
    return true;
}

fn XPushBool(values: X&, value: bool) -> bool {
    values.is_null = false;
    values.items.push(XItem.Bool { value: value });
    return true;
}

fn XPushInt(values: X&, value: i64) -> bool {
    values.is_null = false;
    values.items.push(XItem.Int { value: value });
    return true;
}

fn XPushUInt(values: X&, value: u64) -> bool {
    values.is_null = false;
    values.items.push(XItem.UInt { value: value });
    return true;
}

fn XPushFloat(values: X&, value: f64) -> bool {
    values.is_null = false;
    values.items.push(XItem.Float { value: value });
    return true;
}

fn XPushString(values: X&, value: const u8[:]) -> bool {
    if values.payloads.len + value.len > 4294967295 { return false; }
    let start = values.payloads.len as! u32;
    let end = (values.payloads.len + value.len) as! u32;
    values.is_null = false;
    values.payloads.append(value);
    values.items.push(XItem.String { start: start, end: end });
    return true;
}

fn XPushBinary(values: X&, value: const u8[:]) -> bool {
    if values.payloads.len + value.len > 4294967295 { return false; }
    let start = values.payloads.len as! u32;
    let end = (values.payloads.len + value.len) as! u32;
    values.is_null = false;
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
    values.is_null = false;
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
    if values.is_null {
        if values.items.len != 0 || values.payloads.len != 0 { return [], false; }
        encoded.push(0xC0);
        return encoded, true;
    }
    msgpack_array_header(encoded, values.items.len);
    for index in values.items.len {
        match values.items[index] {
            Null => { encoded.push(0xC0); },
            Bool item => { encoded.push(if item.value { 0xC3 } else { 0xC2 }); },
            Int item => { msgpack_dynamic_int(encoded, item.value); },
            UInt item => { msgpack_dynamic_uint(encoded, item.value); },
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

// Bound iterative Goose MessagePack walkers to Go's JSON nesting limit.
const A_JSON_MSGP_MAX_DEPTH:   i64 = 10000;
const A_JSON_MSGP_NIL:         i64 = 0;
const A_JSON_MSGP_BOOL:        i64 = 1;
const A_JSON_MSGP_INT:         i64 = 2;
const A_JSON_MSGP_UINT:        i64 = 3;
const A_JSON_MSGP_FLOAT:       i64 = 4;
const A_JSON_MSGP_STRING:      i64 = 5;
const A_JSON_MSGP_BINARY:      i64 = 6;
const A_JSON_MSGP_ARRAY:       i64 = 7;
const A_JSON_MSGP_MAP:         i64 = 8;
const A_JSON_MSGP_EXTENSION:   i64 = 9;
const A_JSON_MSGP_JSON_NUMBER: i8  = -2;
const A_JSON_MSGP_FRAME_ARRAY: i64 = 1;
const A_JSON_MSGP_FRAME_MAP:   i64 = 2;

struct AJsonMsgpValue {
    kind:           i64  = A_JSON_MSGP_NIL,
    next:           i64  = 0,
    signed:         i64  = 0,
    unsigned:       u64  = 0,
    floating:       f64  = 0.0,
    float32:        bool = false,
    boolean:        bool = false,
    bytes_start:    i64  = 0,
    bytes_len:      i64  = 0,
    count:          i64  = 0,
    extension_type: i8   = 0,
}

fn a_json_msgp_string_span(text: const u8[:], offset: i64) -> i64, i64, bool {
    if offset < 0 || offset >= text.len { return 0, 0, false; }
    let marker = text[offset];
    if marker >= 0xA0 && marker <= 0xBF {
        let start = offset + 1;
        let length: i64 = marker & 0x1F;
        return start, length, start <= text.len && length <= text.len - start;
    }
    if marker == 0xD9 {
        let length, ok = binary::read_u8(text, offset + 1);
        if !ok { return 0, 0, false; }
        let start = offset + 2;
        return start, length, start <= text.len && length <= text.len - start;
    }
    if marker == 0xDA {
        let length, ok = binary::read_u16be(text, offset + 1);
        if !ok { return 0, 0, false; }
        let start = offset + 3;
        return start, length, start <= text.len && length <= text.len - start;
    }
    if marker == 0xDB {
        let length, ok = binary::read_u32be(text, offset + 1);
        if !ok { return 0, 0, false; }
        let start = offset + 5;
        let length_i64 = length as! i64;
        return start, length_i64, start <= text.len && length_i64 <= text.len - start;
    }
    return 0, 0, false;
}

fn a_json_msgp_binary_span(text: const u8[:], offset: i64) -> i64, i64, bool {
    if offset < 0 || offset >= text.len { return 0, 0, false; }
    let marker = text[offset];
    var start = offset + 2;
    var length: i64 = -1;
    if marker == 0xC4 {
        let value, ok = binary::read_u8(text, offset + 1);
        if !ok { return 0, 0, false; }
        length = value;
    } else if marker == 0xC5 {
        let value, ok = binary::read_u16be(text, offset + 1);
        if !ok { return 0, 0, false; }
        length = value;
        start += 1;
    } else if marker == 0xC6 {
        let value, ok = binary::read_u32be(text, offset + 1);
        if !ok { return 0, 0, false; }
        length = value;
        start += 3;
    }
    if length < 0 || start > text.len || length > text.len - start { return 0, 0, false; }
    return start, length, true;
}

fn a_json_msgp_value(text: const u8[:], offset: i64) -> AJsonMsgpValue, bool {
    if offset < 0 || offset >= text.len { return AJsonMsgpValue { .. }, false; }
    let marker = text[offset];
    var value = AJsonMsgpValue { next: offset + 1, .. };
    if marker <= 0x7F {
        value.kind = A_JSON_MSGP_UINT;
        value.unsigned = marker;
        return value, true;
    }
    if marker >= 0xE0 {
        value.kind = A_JSON_MSGP_INT;
        value.signed = (marker as! i64) - 256;
        return value, true;
    }
    if marker == 0xC0 { return value, true; }
    if marker == 0xC2 || marker == 0xC3 {
        value.kind = A_JSON_MSGP_BOOL;
        value.boolean = marker == 0xC3;
        return value, true;
    }
    if marker == 0xCA {
        let number, ok = binary::read_f32be(text, offset + 1);
        if !ok { return AJsonMsgpValue { .. }, false; }
        value.kind = A_JSON_MSGP_FLOAT;
        value.floating = number;
        value.float32 = true;
        value.next = offset + 5;
        return value, true;
    }
    if marker == 0xCB {
        let number, ok = binary::read_f64be(text, offset + 1);
        if !ok { return AJsonMsgpValue { .. }, false; }
        value.kind = A_JSON_MSGP_FLOAT;
        value.floating = number;
        value.next = offset + 9;
        return value, true;
    }
    if marker == 0xCC || marker == 0xCD || marker == 0xCE || marker == 0xCF {
        var number: u64 = 0;
        var ok = false;
        if marker == 0xCC {
            let item, item_ok = binary::read_u8(text, offset + 1);
            number = item;
            ok = item_ok;
        } else if marker == 0xCD {
            let item, item_ok = binary::read_u16be(text, offset + 1);
            number = item;
            ok = item_ok;
        } else if marker == 0xCE {
            let item, item_ok = binary::read_u32be(text, offset + 1);
            number = item;
            ok = item_ok;
        } else { number, ok = binary::read_u64be(text, offset + 1); }
        if !ok { return AJsonMsgpValue { .. }, false; }
        value.kind = A_JSON_MSGP_UINT;
        value.unsigned = number;
        var width: i64 = 9;
        if marker == 0xCC { width = 2; }
        else if marker == 0xCD { width = 3; }
        else if marker == 0xCE { width = 5; }
        value.next = offset + width;
        return value, true;
    }
    if marker == 0xD0 || marker == 0xD1 || marker == 0xD2 || marker == 0xD3 {
        var number: i64 = 0;
        var ok = false;
        if marker == 0xD0 { number, ok = binary::read_i8(text, offset + 1); }
        else if marker == 0xD1 { number, ok = binary::read_i16be(text, offset + 1); }
        else if marker == 0xD2 { number, ok = binary::read_i32be(text, offset + 1); }
        else { number, ok = binary::read_i64be(text, offset + 1); }
        if !ok { return AJsonMsgpValue { .. }, false; }
        value.kind = A_JSON_MSGP_INT;
        value.signed = number;
        var width: i64 = 9;
        if marker == 0xD0 { width = 2; }
        else if marker == 0xD1 { width = 3; }
        else if marker == 0xD2 { width = 5; }
        value.next = offset + width;
        return value, true;
    }
    if (marker >= 0xA0 && marker <= 0xBF) || marker == 0xD9 || marker == 0xDA || marker == 0xDB {
        let start, length, ok = a_json_msgp_string_span(text, offset);
        if !ok { return AJsonMsgpValue { .. }, false; }
        value.kind = A_JSON_MSGP_STRING;
        value.bytes_start = start;
        value.bytes_len = length;
        value.next = start + length;
        return value, true;
    }
    if marker == 0xC4 || marker == 0xC5 || marker == 0xC6 {
        let start, length, ok = a_json_msgp_binary_span(text, offset);
        if !ok { return AJsonMsgpValue { .. }, false; }
        value.kind = A_JSON_MSGP_BINARY;
        value.bytes_start = start;
        value.bytes_len = length;
        value.next = start + length;
        return value, true;
    }
    if (marker >= 0x90 && marker <= 0x9F) || marker == 0xDC || marker == 0xDD {
        if marker >= 0x90 && marker <= 0x9F {
            value.count = marker & 0x0F;
            value.next = offset + 1;
        } else if marker == 0xDC {
            let count, ok = binary::read_u16be(text, offset + 1);
            if !ok { return AJsonMsgpValue { .. }, false; }
            value.count = count;
            value.next = offset + 3;
        } else {
            let count, ok = binary::read_u32be(text, offset + 1);
            if !ok { return AJsonMsgpValue { .. }, false; }
            value.count = count;
            value.next = offset + 5;
        }
        if value.count > text.len { return AJsonMsgpValue { .. }, false; }
        value.kind = A_JSON_MSGP_ARRAY;
        return value, true;
    }
    if (marker >= 0x80 && marker <= 0x8F) || marker == 0xDE || marker == 0xDF {
        if marker >= 0x80 && marker <= 0x8F {
            value.count = marker & 0x0F;
            value.next = offset + 1;
        } else if marker == 0xDE {
            let count, ok = binary::read_u16be(text, offset + 1);
            if !ok { return AJsonMsgpValue { .. }, false; }
            value.count = count;
            value.next = offset + 3;
        } else {
            let count, ok = binary::read_u32be(text, offset + 1);
            if !ok { return AJsonMsgpValue { .. }, false; }
            value.count = count;
            value.next = offset + 5;
        }
        if value.count > text.len { return AJsonMsgpValue { .. }, false; }
        value.kind = A_JSON_MSGP_MAP;
        return value, true;
    }
    if marker == 0xD4 || marker == 0xD5 || marker == 0xD6 || marker == 0xD7 || marker == 0xD8
        || marker == 0xC7 || marker == 0xC8 || marker == 0xC9 {
        var length: i64 = 0;
        var type_offset = offset + 1;
        var start = offset + 2;
        if marker == 0xD4 { length = 1; }
        else if marker == 0xD5 { length = 2; }
        else if marker == 0xD6 { length = 4; }
        else if marker == 0xD7 { length = 8; }
        else if marker == 0xD8 { length = 16; }
        else if marker == 0xC7 {
            let extension_length, length_ok = binary::read_u8(text, offset + 1);
            if !length_ok { return AJsonMsgpValue { .. }, false; }
            length = extension_length;
            type_offset = offset + 2;
            start = offset + 3;
        } else if marker == 0xC8 {
            let extension_length, length_ok = binary::read_u16be(text, offset + 1);
            if !length_ok { return AJsonMsgpValue { .. }, false; }
            length = extension_length;
            type_offset = offset + 3;
            start = offset + 4;
        } else {
            let extension_length, length_ok = binary::read_u32be(text, offset + 1);
            if !length_ok { return AJsonMsgpValue { .. }, false; }
            length = extension_length;
            type_offset = offset + 5;
            start = offset + 6;
        }
        if start > text.len || length > text.len - start { return AJsonMsgpValue { .. }, false; }
        let extension_type, type_ok = binary::read_i8(text, type_offset);
        if !type_ok { return AJsonMsgpValue { .. }, false; }
        value.kind = A_JSON_MSGP_EXTENSION;
        value.extension_type = extension_type;
        value.bytes_start = start;
        value.bytes_len = length;
        value.next = start + length;
        return value, true;
    }
    return AJsonMsgpValue { .. }, false;
}

struct AJsonMsgpKey {
    kind:        i64 = A_JSON_MSGP_NIL,
    signed:      i64 = 0,
    unsigned:    u64 = 0,
    bytes_start: i64 = 0,
    bytes_len:   i64 = 0,
}

struct AJsonMsgpFrame {
    kind:               i64          = 0,
    container_end:      i64          = 0,
    remaining:          i64          = 0,
    map_body_start:     i64          = 0,
    map_count:          i64          = 0,
    map_written:        i64          = 0,
    previous_key:       AJsonMsgpKey = AJsonMsgpKey { .. },
    previous_key_valid: bool         = false,
    pending_key:        AJsonMsgpKey = AJsonMsgpKey { .. },
}

fn a_json_msgp_key(value: AJsonMsgpValue) -> AJsonMsgpKey, bool {
    if value.kind == A_JSON_MSGP_STRING {
        return AJsonMsgpKey {
            kind: A_JSON_MSGP_STRING, bytes_start: value.bytes_start, bytes_len: value.bytes_len, ..
        }, true;
    }
    if value.kind == A_JSON_MSGP_INT { return AJsonMsgpKey { kind: A_JSON_MSGP_INT, signed: value.signed, .. }, true; }
    if value.kind == A_JSON_MSGP_UINT { return AJsonMsgpKey { kind: A_JSON_MSGP_UINT, unsigned: value.unsigned, .. }, true; }
    return AJsonMsgpKey { .. }, false;
}

fn a_json_msgp_key_text(source: const u8[:], key: AJsonMsgpKey) -> u8[>..], bool {
    if key.kind == A_JSON_MSGP_STRING {
        if key.bytes_start < 0 || key.bytes_len < 0 || key.bytes_start > source.len
            || key.bytes_len > source.len - key.bytes_start { return [], false; }
        return str(source[key.bytes_start..key.bytes_start + key.bytes_len]), true;
    }
    var text: u8[>..] = [];
    if key.kind == A_JSON_MSGP_INT { format_int(text, key.signed); return text, true; }
    if key.kind == A_JSON_MSGP_UINT { format_uint(text, key.unsigned); return text, true; }
    return [], false;
}

fn a_json_msgp_key_compare(source: const u8[:], left: AJsonMsgpKey, right: AJsonMsgpKey) -> i64 {
    let left_text, left_ok = a_json_msgp_key_text(source, left);
    let right_text, right_ok = a_json_msgp_key_text(source, right);
    if !left_ok || !right_ok { return 0; }
    let common = min(left_text.len, right_text.len);
    for index in common {
        if left_text[index] < right_text[index] { return -1; }
        if left_text[index] > right_text[index] { return 1; }
    }
    if left_text.len < right_text.len { return -1; }
    if left_text.len > right_text.len { return 1; }
    return 0;
}

fn a_json_append_msgp_key(output: u8[>..]&, source: const u8[:], key: AJsonMsgpKey) -> bool {
    let text, ok = a_json_msgp_key_text(source, key);
    if !ok { return false; }
    json_append_go_string(output, text);
    return true;
}

fn a_json_append_two_digits(output: u8[>..]&, value: i64) {
    output.push((48 + value / 10) as! u8);
    output.push((48 + value % 10) as! u8);
}

fn a_json_floor_div(value: i64, divisor: i64) -> i64 {
    let quotient = value / divisor;
    let remainder = value % divisor;
    if value < 0 && remainder != 0 { return quotient - 1; }
    return quotient;
}

fn a_json_read_be(value: const u8[:], start: i64, count: i64) -> u64 {
    var result: u64 = 0;
    for index in count { result = (result << 8) | value[start + index]; }
    return result;
}

fn a_json_number_text_valid(value: const u8[:]) -> bool {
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

fn a_json_append_msgp_timestamp(output: u8[>..]&, source: const u8[:], value: AJsonMsgpValue) -> bool {
    if value.extension_type != -1 || value.bytes_start < 0 || value.bytes_len < 0
        || value.bytes_start > source.len || value.bytes_len > source.len - value.bytes_start { return false; }
    let payload = source[value.bytes_start..value.bytes_start + value.bytes_len];
    var unix_seconds: i64 = 0;
    var nanoseconds:  i64 = 0;
    if payload.len == 4 {
        unix_seconds = a_json_read_be(payload, 0, 4) as! i64;
    } else if payload.len == 8 {
        let packed = a_json_read_be(payload, 0, 8);
        nanoseconds = (packed >> 34) as! i64;
        unix_seconds = (packed & 0x3FFFFFFFF) as! i64;
    } else if payload.len == 12 {
        unix_seconds = a_json_read_be(payload, 4, 8) as! i64;
        nanoseconds = a_json_read_be(payload, 0, 4) as! i64;
    } else { return false; }
    if nanoseconds < 0 || nanoseconds >= 1000000000 { return false; }

    let days = a_json_floor_div(unix_seconds, 86400);
    let day_seconds = unix_seconds - days * 86400;
    let shifted_days = days + 719468;
    let era = a_json_floor_div(shifted_days, 146097);
    let day_of_era = shifted_days - era * 146097;
    let year_of_era = (day_of_era - day_of_era / 1460 + day_of_era / 36524 - day_of_era / 146096) / 365;
    var year = year_of_era + era * 400;
    let day_of_year = day_of_era - (365 * year_of_era + year_of_era / 4 - year_of_era / 100);
    let month_prime = (5 * day_of_year + 2) / 153;
    let day = day_of_year - (153 * month_prime + 2) / 5 + 1;
    let month_offset: i64 = if month_prime < 10 { 3 } else { -9 };
    let month = month_prime + month_offset;
    if month <= 2 { year++; }
    if year < 0 || year > 9999 { return false; }

    output.push('"');
    output.push((48 + year / 1000) as! u8);
    output.push((48 + (year / 100) % 10) as! u8);
    output.push((48 + (year / 10) % 10) as! u8);
    output.push((48 + year % 10) as! u8);
    output.push('-');
    a_json_append_two_digits(output, month);
    output.push('-');
    a_json_append_two_digits(output, day);
    output.push('T');
    a_json_append_two_digits(output, day_seconds / 3600);
    output.push(':');
    a_json_append_two_digits(output, (day_seconds / 60) % 60);
    output.push(':');
    a_json_append_two_digits(output, day_seconds % 60);
    if nanoseconds > 0 {
        var fraction: u8[>..] = [];
        var digits:   u8[>..] = [];
        format_uint(digits, nanoseconds as! u64);
        for _ in (9 - digits.len) { fraction.push('0'); }
        fraction.append(digits);
        var end = fraction.len;
        while end > 0 && fraction[end - 1] == '0' { end--; }
        output.push('.');
        output.append(fraction[..end]);
    }
    output.append("Z\"");
    return true;
}

fn a_json_next_msgp_map_entry(
    source:       const u8[:], map_body_start: i64, map_count: i64,
    previous_key: AJsonMsgpKey, previous_key_valid: bool,
) -> AJsonMsgpKey, i64, i64, bool {
    var scan = map_body_start;
    var candidate_key = AJsonMsgpKey { .. };
    var candidate_value_offset: i64 = 0;
    var candidate_index:        i64 = -1;
    var candidate_valid = false;
    for input_index in map_count {
        let encoded_key, key_ok = a_json_msgp_value(source, scan);
        if !key_ok { return AJsonMsgpKey { .. }, 0, scan, false; }
        let key, key_supported = a_json_msgp_key(encoded_key);
        if !key_supported { return AJsonMsgpKey { .. }, 0, scan, false; }
        let item_offset = encoded_key.next;
        let item_end, item_end_ok = MsgpValueEnd(source, item_offset);
        if !item_end_ok || item_end <= item_offset { return AJsonMsgpKey { .. }, 0, scan, false; }
        let after_previous = !previous_key_valid || a_json_msgp_key_compare(source, key, previous_key) > 0;
        if after_previous {
            let key_order = if candidate_valid { a_json_msgp_key_compare(source, key, candidate_key) } else { -1 };
            if !candidate_valid || key_order < 0 || (key_order == 0 && input_index > candidate_index) {
                candidate_key = key;
                candidate_value_offset = item_offset;
                candidate_index = input_index;
                candidate_valid = true;
            }
        }
        scan = item_end;
    }
    return candidate_key, candidate_value_offset, scan, candidate_valid;
}

fn a_json_append_msgp(source: const u8[:], offset: i64, output: u8[>..]&) -> i64, bool {
    var frames: AJsonMsgpFrame[>..] = [];
    var cursor = offset;
    var value_complete = false;
    while true {
        if !value_complete {
            let value, ok = a_json_msgp_value(source, cursor);
            if !ok { return offset, false; }
            if value.kind == A_JSON_MSGP_NIL {
                output.append("null"); cursor = value.next; value_complete = true;
            } else if value.kind == A_JSON_MSGP_BOOL {
                json::format_bool(output, value.boolean); cursor = value.next; value_complete = true;
            } else if value.kind == A_JSON_MSGP_INT {
                json::format_int(output, value.signed); cursor = value.next; value_complete = true;
            } else if value.kind == A_JSON_MSGP_UINT {
                format_uint(output, value.unsigned); cursor = value.next; value_complete = true;
            } else if value.kind == A_JSON_MSGP_FLOAT {
                if !is_finite(value.floating) { return offset, false; }
                if value.float32 {
                    let float32_text = str(value.floating as! f32);
                    let float32_value, parsed = parse_flt(float32_text);
                    if !parsed { return offset, false; }
                    json_append_go_float(output, float32_value);
                } else { json_append_go_float(output, value.floating); }
                cursor = value.next; value_complete = true;
            } else if value.kind == A_JSON_MSGP_STRING {
                json_append_go_string(output, source[value.bytes_start..value.bytes_start + value.bytes_len]);
                cursor = value.next; value_complete = true;
            } else if value.kind == A_JSON_MSGP_BINARY {
                var encoded: u8[>..] = [];
                base64::encode(encoded, source[value.bytes_start..value.bytes_start + value.bytes_len]);
                json_append_go_string(output, encoded);
                cursor = value.next; value_complete = true;
            } else if value.kind == A_JSON_MSGP_ARRAY {
                if frames.len >= A_JSON_MSGP_MAX_DEPTH { return offset, false; }
                output.push('[');
                if value.count == 0 { output.push(']'); cursor = value.next; value_complete = true; }
                else {
                    frames.push(AJsonMsgpFrame {
                        kind:               A_JSON_MSGP_FRAME_ARRAY,
                        container_end:      0,
                        remaining:          value.count,
                        map_body_start:     0,
                        map_count:          0,
                        map_written:        0,
                        previous_key:       AJsonMsgpKey { .. },
                        previous_key_valid: false,
                        pending_key:        AJsonMsgpKey { .. },
                    });
                    cursor = value.next;
                }
            } else if value.kind == A_JSON_MSGP_MAP {
                if frames.len >= A_JSON_MSGP_MAX_DEPTH { return offset, false; }
                output.push('{');
                if value.count == 0 { output.push('}'); cursor = value.next; value_complete = true; }
                else {
                    let first_key, first_value_offset, map_end, first_ok = a_json_next_msgp_map_entry(
                        source, value.next, value.count, AJsonMsgpKey { .. }, false,
                    );
                    if !first_ok { return offset, false; }
                    frames.push(AJsonMsgpFrame {
                        kind:               A_JSON_MSGP_FRAME_MAP,
                        container_end:      map_end,
                        remaining:          0,
                        map_body_start:     value.next,
                        map_count:          value.count,
                        map_written:        0,
                        previous_key:       AJsonMsgpKey { .. },
                        previous_key_valid: false,
                        pending_key:        first_key,
                    });
                    if !a_json_append_msgp_key(output, source, first_key) { return offset, false; }
                    output.push(':');
                    cursor = first_value_offset;
                }
            } else if value.kind == A_JSON_MSGP_EXTENSION {
                if value.extension_type == A_JSON_MSGP_JSON_NUMBER {
                    if value.bytes_start < 0 || value.bytes_len < 0 || value.bytes_start > source.len
                        || value.bytes_len > source.len - value.bytes_start { return offset, false; }
                    let number_text = source[value.bytes_start..value.bytes_start + value.bytes_len];
                    if !a_json_number_text_valid(number_text) { return offset, false; }
                    output.append(number_text);
                    cursor = value.next; value_complete = true;
                } else {
                    if !a_json_append_msgp_timestamp(output, source, value) { return offset, false; }
                    cursor = value.next; value_complete = true;
                }
            } else { return offset, false; }
        } else {
            if frames.len == 0 { return cursor, true; }
            let frame_index = frames.len - 1;
            var frame = frames[frame_index];
            if frame.kind == A_JSON_MSGP_FRAME_ARRAY {
                frame.remaining--;
                if frame.remaining == 0 { output.push(']'); frames.pop(); }
                else { output.push(','); frames[frame_index] = frame; value_complete = false; }
            } else if frame.kind == A_JSON_MSGP_FRAME_MAP {
                frame.previous_key = frame.pending_key;
                frame.previous_key_valid = true;
                frame.map_written++;
                if frame.map_written == frame.map_count {
                    output.push('}'); cursor = frame.container_end; frames.pop();
                } else {
                    let next_key, next_value_offset, _, next_ok = a_json_next_msgp_map_entry(
                        source, frame.map_body_start, frame.map_count, frame.previous_key, frame.previous_key_valid,
                    );
                    if !next_ok { return offset, false; }
                    frame.pending_key = next_key;
                    frames[frame_index] = frame;
                    output.push(',');
                    if !a_json_append_msgp_key(output, source, next_key) { return offset, false; }
                    output.push(':');
                    cursor = next_value_offset;
                    value_complete = false;
                }
            } else { return offset, false; }
        }
    }
    return offset, false;
}

// XToJsonChecked is the checked JSON counterpart of Go's ToJson([]any).
// Nested MessagePack values must be JSON-compatible; binary values use base64,
// timestamp extensions use RFC3339Nano, the private exact-number extension
// preserves its validated token, and unsupported extensions/non-finite floats
// return valid=false without exposing partial output.
fn XToJsonChecked(values: X&) -> u8[>..], bool {
    var output: u8[>..] = [];
    if values.is_null {
        if values.items.len != 0 || values.payloads.len != 0 { return [], false; }
        output.append("null");
        return output, true;
    }
    output.push('[');
    for index in values.items.len {
        if index > 0 { output.push(','); }
        match values.items[index] {
            Null => { output.append("null"); },
            Bool item => { json::format_bool(output, item.value); },
            Int item => { json::format_int(output, item.value); },
            UInt item => { format_uint(output, item.value); },
            Float item => {
                if !is_finite(item.value) { return [], false; }
                json_append_go_float(output, item.value);
            },
            String item => {
                let text, text_ok = XPayloadAt(values, item.start, item.end);
                if !text_ok { return [], false; }
                json_append_go_string(output, text);
            },
            Binary item => {
                let bytes, bytes_ok = XPayloadAt(values, item.start, item.end);
                if !bytes_ok { return [], false; }
                var encoded: u8[>..] = [];
                base64::encode(encoded, bytes);
                json_append_go_string(output, encoded);
            },
            MessagePack item => {
                let encoded, encoded_ok = XPayloadAt(values, item.start, item.end);
                if !encoded_ok { return [], false; }
                let encoded_end, complete = MsgpValueEnd(encoded, 0);
                if !complete || encoded_end != encoded.len { return [], false; }
                let item_end, item_ok = a_json_append_msgp(encoded, 0, output);
                if !item_ok || item_end != encoded.len { return [], false; }
            },
        }
    }
    output.push(']');
    return output, true;
}

fn ToJsonChecked(values: X&) -> u8[>..], bool { return XToJsonChecked(values); }
fn ToJson(values: X&) -> u8[>..] {
    let output, ok = XToJsonChecked(values);
    if !ok { return []; }
    return output;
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

// msgpack_dynamic_int matches vmihailenco/msgpack's fixed-width encoding for
// Go int64 values stored inside []any.
fn msgpack_dynamic_int(out: u8[>..]&, value: i64) {
    out.push(0xD3);
    binary::write_i64be(out, value);
}

// msgpack_dynamic_uint matches vmihailenco/msgpack's fixed-width encoding for
// Go uint64 values stored inside []any.
fn msgpack_dynamic_uint(out: u8[>..]&, value: u64) {
    out.push(0xCF);
    binary::write_u64be(out, value);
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
    if offset < 0 || offset >= text.len { return offset, false; }
    var remaining_children: i64[>..] = [];
    var cursor = offset;
    var value_complete = false;
    while true {
        if !value_complete {
            if cursor < 0 || cursor >= text.len { return offset, false; }
            let marker = text[cursor];
            var next = cursor;
            var child_count: i64 = -1;
            if marker <= 0x7F || marker >= 0xE0 || marker == 0xC0 || marker == 0xC2 || marker == 0xC3 {
                next = cursor + 1;
            } else if marker >= 0xA0 && marker <= 0xBF {
                let value_end, ok = msgp_checked_end(text, cursor + 1, marker & 0x1F);
                if !ok { return offset, false; }
                next = value_end;
            } else if marker >= 0x90 && marker <= 0x9F {
                child_count = marker & 0x0F;
                next = cursor + 1;
            } else if marker >= 0x80 && marker <= 0x8F {
                child_count = (marker & 0x0F) * 2;
                next = cursor + 1;
            } else if marker == 0xCC || marker == 0xD0 {
                let value_end, ok = msgp_checked_end(text, cursor + 1, 1);
                if !ok { return offset, false; }
                next = value_end;
            } else if marker == 0xCD || marker == 0xD1 {
                let value_end, ok = msgp_checked_end(text, cursor + 1, 2);
                if !ok { return offset, false; }
                next = value_end;
            } else if marker == 0xCE || marker == 0xD2 || marker == 0xCA {
                let value_end, ok = msgp_checked_end(text, cursor + 1, 4);
                if !ok { return offset, false; }
                next = value_end;
            } else if marker == 0xCF || marker == 0xD3 || marker == 0xCB {
                let value_end, ok = msgp_checked_end(text, cursor + 1, 8);
                if !ok { return offset, false; }
                next = value_end;
            } else if marker == 0xC4 || marker == 0xD9 {
                let length, ok = binary::read_u8(text, cursor + 1);
                if !ok { return offset, false; }
                let value_end, value_ok = msgp_checked_end(text, cursor + 2, length);
                if !value_ok { return offset, false; }
                next = value_end;
            } else if marker == 0xC5 || marker == 0xDA || marker == 0xDC || marker == 0xDE {
                let length, ok = binary::read_u16be(text, cursor + 1);
                if !ok { return offset, false; }
                if marker == 0xDC { child_count = length; next = cursor + 3; }
                else if marker == 0xDE { child_count = length * 2; next = cursor + 3; }
                else {
                    let value_end, value_ok = msgp_checked_end(text, cursor + 3, length);
                    if !value_ok { return offset, false; }
                    next = value_end;
                }
            } else if marker == 0xC6 || marker == 0xDB || marker == 0xDD || marker == 0xDF {
                let length, ok = binary::read_u32be(text, cursor + 1);
                if !ok { return offset, false; }
                if marker == 0xDD { child_count = length; next = cursor + 5; }
                else if marker == 0xDF { child_count = (length as! i64) * 2; next = cursor + 5; }
                else {
                    let value_end, value_ok = msgp_checked_end(text, cursor + 5, length);
                    if !value_ok { return offset, false; }
                    next = value_end;
                }
            } else if marker == 0xD4 || marker == 0xD5 || marker == 0xD6 || marker == 0xD7 || marker == 0xD8 {
                let length, start, ok = msgp_extension_length(text, cursor, marker);
                if !ok { return offset, false; }
                let value_end, value_ok = msgp_checked_end(text, start, length);
                if !value_ok { return offset, false; }
                next = value_end;
            } else if marker == 0xC7 {
                let length, ok = binary::read_u8(text, cursor + 1);
                if !ok { return offset, false; }
                let value_end, value_ok = msgp_checked_end(text, cursor + 3, length);
                if !value_ok { return offset, false; }
                next = value_end;
            } else if marker == 0xC8 {
                let length, ok = binary::read_u16be(text, cursor + 1);
                if !ok { return offset, false; }
                let value_end, value_ok = msgp_checked_end(text, cursor + 4, length);
                if !value_ok { return offset, false; }
                next = value_end;
            } else if marker == 0xC9 {
                let length, ok = binary::read_u32be(text, cursor + 1);
                if !ok { return offset, false; }
                let value_end, value_ok = msgp_checked_end(text, cursor + 6, length);
                if !value_ok { return offset, false; }
                next = value_end;
            } else { return offset, false; }

            cursor = next;
            if child_count >= 0 {
                if remaining_children.len >= A_JSON_MSGP_MAX_DEPTH { return offset, false; }
                if child_count > 0 {
                    remaining_children.push(child_count);
                    value_complete = false;
                } else { value_complete = true; }
            } else { value_complete = true; }
        } else {
            if remaining_children.len == 0 { return cursor, true; }
            let parent = remaining_children.len - 1;
            remaining_children[parent]--;
            if remaining_children[parent] == 0 { remaining_children.pop(); }
            else { value_complete = false; }
        }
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
