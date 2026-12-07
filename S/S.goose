import std;
import binary;
import dictionary;
import os;
import base64;
import A from "../A";
import json;
import hash from "github.com/kaitk/goose-hash@v0.0.4";

namespace S;

let WebBR:         const u8[:] = "\n<br/>";
let MaxStrLenCB63: i64         = 11;
let ModCB63: u64[12] = [
    0,
    64,
    4096,
    262144,
    16777216,
    1073741824,
    68719476736,
    4398046511104,
    281474976710656,
    18014398509481984,
    1152921504606846976,
    9223372036854775808,
];

let MSGP_NIL:       i64 = 0;
let MSGP_BOOL:      i64 = 1;
let MSGP_INT:       i64 = 2;
let MSGP_UINT:      i64 = 3;
let MSGP_FLOAT:     i64 = 4;
let MSGP_STRING:    i64 = 5;
let MSGP_BINARY:    i64 = 6;
let MSGP_ARRAY:     i64 = 7;
let MSGP_MAP:       i64 = 8;
let MSGP_EXTENSION: i64 = 9;

let JSON_KIND_MISSING: i64 = 0;
let JSON_KIND_NULL:    i64 = 1;
let JSON_KIND_BOOL:    i64 = 2;
let JSON_KIND_INT:     i64 = 3;
let JSON_KIND_NUMBER:  i64 = 4;
let JSON_KIND_STRING:  i64 = 5;
let JSON_KIND_ARRAY:   i64 = 6;
let JSON_KIND_OBJECT:  i64 = 7;

// The scalar implementation below is a Goose port of github.com/zeebo/xxh3.
// Its upstream BSD 2-Clause notice is preserved in S/XXH3-LICENSE.
let XXH3_DEFAULT_SECRET: u8[192] = [
    0xb8, 0xfe, 0x6c, 0x39, 0x23, 0xa4, 0x4b, 0xbe, 0x7c, 0x01, 0x81, 0x2c, 0xf7, 0x21, 0xad, 0x1c,
    0xde, 0xd4, 0x6d, 0xe9, 0x83, 0x90, 0x97, 0xdb, 0x72, 0x40, 0xa4, 0xa4, 0xb7, 0xb3, 0x67, 0x1f,
    0xcb, 0x79, 0xe6, 0x4e, 0xcc, 0xc0, 0xe5, 0x78, 0x82, 0x5a, 0xd0, 0x7d, 0xcc, 0xff, 0x72, 0x21,
    0xb8, 0x08, 0x46, 0x74, 0xf7, 0x43, 0x24, 0x8e, 0xe0, 0x35, 0x90, 0xe6, 0x81, 0x3a, 0x26, 0x4c,
    0x3c, 0x28, 0x52, 0xbb, 0x91, 0xc3, 0x00, 0xcb, 0x88, 0xd0, 0x65, 0x8b, 0x1b, 0x53, 0x2e, 0xa3,
    0x71, 0x64, 0x48, 0x97, 0xa2, 0x0d, 0xf9, 0x4e, 0x38, 0x19, 0xef, 0x46, 0xa9, 0xde, 0xac, 0xd8,
    0xa8, 0xfa, 0x76, 0x3f, 0xe3, 0x9c, 0x34, 0x3f, 0xf9, 0xdc, 0xbb, 0xc7, 0xc7, 0x0b, 0x4f, 0x1d,
    0x8a, 0x51, 0xe0, 0x4b, 0xcd, 0xb4, 0x59, 0x31, 0xc8, 0x9f, 0x7e, 0xc9, 0xd9, 0x78, 0x73, 0x64,
    0xea, 0xc5, 0xac, 0x83, 0x34, 0xd3, 0xeb, 0xc3, 0xc5, 0x81, 0xa0, 0xff, 0xfa, 0x13, 0x63, 0xeb,
    0x17, 0x0d, 0xdd, 0x51, 0xb7, 0xf0, 0xda, 0x49, 0xd3, 0x16, 0x55, 0x26, 0x29, 0xd4, 0x68, 0x9e,
    0x2b, 0x16, 0xbe, 0x58, 0x7d, 0x47, 0xa1, 0xfc, 0x8f, 0xf8, 0xb8, 0xd1, 0x7a, 0xd0, 0x31, 0xce,
    0x45, 0xcb, 0x3a, 0x8f, 0x95, 0x16, 0x04, 0x28, 0xaf, 0xd7, 0xfb, 0xca, 0xbb, 0x4b, 0x40, 0x7e,
];

// XXH3 returns the unseeded 64-bit hash used by the Go S package.
fn XXH3(value: const u8[:]) -> u64 {
    let length = value.len;
    if length <= 16 { return xxh3_hash_0_to_16(value); }
    if length <= 128 { return xxh3_hash_17_to_128(value); }
    if length <= 240 { return xxh3_hash_129_to_240(value); }
    return xxh3_hash_long(value);
}

fn xxh3_read16(input: const u8[:], offset: i64) -> u64 {
    return input[offset] | ((input[offset + 1] as! u64) << 8);
}

fn xxh3_read32(input: const u8[:], offset: i64) -> u64 {
    var value: u64 = 0;
    for index in 4 { value |= (input[offset + index] as! u64) << (index * 8); }
    return value;
}

fn xxh3_read64(input: const u8[:], offset: i64) -> u64 {
    var value: u64 = 0;
    for index in 8 { value |= (input[offset + index] as! u64) << (index * 8); }
    return value;
}

fn xxh3_read_secret64(offset: i64) -> u64 {
    return xxh3_read64(XXH3_DEFAULT_SECRET, offset);
}

fn xxh3_reverse_bytes(value: u64) -> u64 {
    var result: u64 = 0;
    for index in 8 { result = (result << 8) | ((value >> (index * 8)) & 0xff); }
    return result;
}

fn xxh3_avalanche(value: u64) -> u64 {
    var result = value;
    result ^= result >> 37;
    result *= 0x165667919e3779f9;
    result ^= result >> 32;
    return result;
}

fn xxh3_avalanche_small(value: u64) -> u64 {
    var result = value;
    result ^= result >> 33;
    result *= 14029467366897019727;
    result ^= result >> 29;
    result *= 1609587929392839161;
    result ^= result >> 32;
    return result;
}

fn xxh3_rrmxmx(value: u64, length: u64) -> u64 {
    var result = value ^ (((value << 49) | (value >> 15)) ^ ((value << 24) | (value >> 40)));
    result *= 0x9fb21c651e98df25;
    result ^= (result >> 35) + length;
    result *= 0x9fb21c651e98df25;
    result ^= result >> 28;
    return result;
}

fn xxh3_mul_fold64(left: u64, right: u64) -> u64 {
    let left_low = left & 0xffffffff;
    let left_high = left >> 32;
    let right_low = right & 0xffffffff;
    let right_high = right >> 32;
    let low_product = left_low * right_low;
    let carry = left_high * right_low + (low_product >> 32);
    let middle = (carry & 0xffffffff) + left_low * right_high;
    let high = left_high * right_high + (carry >> 32) + (middle >> 32);
    let low = (middle << 32) | (low_product & 0xffffffff);
    return high ^ low;
}

fn xxh3_hash_0_to_16(input: const u8[:]) -> u64 {
    let length = input.len;
    if length > 8 {
        let input_low = xxh3_read64(input, 0) ^ (xxh3_read_secret64(24) ^ xxh3_read_secret64(32));
        let input_high = xxh3_read64(input, length - 8) ^ (xxh3_read_secret64(40) ^ xxh3_read_secret64(48));
        return xxh3_avalanche((length as! u64) + xxh3_reverse_bytes(input_low) + input_high + xxh3_mul_fold64(input_low, input_high));
    }
    if length > 3 {
        let input64 = xxh3_read32(input, length - 4) + (xxh3_read32(input, 0) << 32);
        let keyed = input64 ^ (xxh3_read_secret64(8) ^ xxh3_read_secret64(16));
        return xxh3_rrmxmx(keyed, length as! u64);
    }
    var accumulator: u64 = 0;
    if length == 3 {
        accumulator = (xxh3_read16(input, 0) << 16) + input[2] + (3 << 8);
    } else if length == 2 {
        accumulator = ((xxh3_read16(input, 0) * 16777217) >> 8) + 512;
    } else if length == 1 {
        accumulator = (input[0] as! u64) * 16842753 + 256;
    } else {
        return 0x2d06800538d394c2;
    }
    accumulator ^= 0x87275a9b;
    return xxh3_avalanche_small(accumulator);
}

fn xxh3_hash_17_to_128(input: const u8[:]) -> u64 {
    let length = input.len;
    var accumulator = (length as! u64) * 11400714785074694791;
    if length > 96 {
        accumulator += xxh3_mul_fold64(xxh3_read64(input, 48) ^ xxh3_read_secret64(96), xxh3_read64(input, 56) ^ xxh3_read_secret64(104));
        accumulator += xxh3_mul_fold64(xxh3_read64(input, length - 64) ^ xxh3_read_secret64(112), xxh3_read64(input, length - 56) ^ xxh3_read_secret64(120));
    }
    if length > 64 {
        accumulator += xxh3_mul_fold64(xxh3_read64(input, 32) ^ xxh3_read_secret64(64), xxh3_read64(input, 40) ^ xxh3_read_secret64(72));
        accumulator += xxh3_mul_fold64(xxh3_read64(input, length - 48) ^ xxh3_read_secret64(80), xxh3_read64(input, length - 40) ^ xxh3_read_secret64(88));
    }
    if length > 32 {
        accumulator += xxh3_mul_fold64(xxh3_read64(input, 16) ^ xxh3_read_secret64(32), xxh3_read64(input, 24) ^ xxh3_read_secret64(40));
        accumulator += xxh3_mul_fold64(xxh3_read64(input, length - 32) ^ xxh3_read_secret64(48), xxh3_read64(input, length - 24) ^ xxh3_read_secret64(56));
    }
    accumulator += xxh3_mul_fold64(xxh3_read64(input, 0) ^ xxh3_read_secret64(0), xxh3_read64(input, 8) ^ xxh3_read_secret64(8));
    accumulator += xxh3_mul_fold64(xxh3_read64(input, length - 16) ^ xxh3_read_secret64(16), xxh3_read64(input, length - 8) ^ xxh3_read_secret64(24));
    return xxh3_avalanche(accumulator);
}

fn xxh3_hash_129_to_240(input: const u8[:]) -> u64 {
    let length = input.len;
    var accumulator = (length as! u64) * 11400714785074694791;
    for chunk in 8 {
        let input_offset = chunk * 16;
        let secret_offset = chunk * 16;
        accumulator += xxh3_mul_fold64(xxh3_read64(input, input_offset) ^ xxh3_read_secret64(secret_offset), xxh3_read64(input, input_offset + 8) ^ xxh3_read_secret64(secret_offset + 8));
    }
    accumulator = xxh3_avalanche(accumulator);
    let top = (length / 16) * 16;
    var offset = 128;
    while offset < top {
        accumulator += xxh3_mul_fold64(xxh3_read64(input, offset) ^ xxh3_read_secret64(offset - 125), xxh3_read64(input, offset + 8) ^ xxh3_read_secret64(offset - 117));
        offset += 16;
    }
    accumulator += xxh3_mul_fold64(xxh3_read64(input, length - 16) ^ xxh3_read_secret64(119), xxh3_read64(input, length - 8) ^ xxh3_read_secret64(127));
    return xxh3_avalanche(accumulator);
}

fn xxh3_accumulate_stripe(accumulators: u64[>..]&, input: const u8[:], input_offset: i64, secret_offset: i64) {
    for pair in 4 {
        let lane = pair * 2;
        let data0 = xxh3_read64(input, input_offset + lane * 8);
        let keyed0 = data0 ^ xxh3_read_secret64(secret_offset + lane * 8);
        let data1 = xxh3_read64(input, input_offset + (lane + 1) * 8);
        let keyed1 = data1 ^ xxh3_read_secret64(secret_offset + (lane + 1) * 8);
        accumulators[lane + 1] += data0;
        accumulators[lane] += (keyed0 & 0xffffffff) * (keyed0 >> 32);
        accumulators[lane] += data1;
        accumulators[lane + 1] += (keyed1 & 0xffffffff) * (keyed1 >> 32);
    }
}

fn xxh3_scramble(accumulators: u64[>..]&) {
    for lane in 8 {
        accumulators[lane] ^= accumulators[lane] >> 47;
        accumulators[lane] ^= xxh3_read_secret64(128 + lane * 8);
        accumulators[lane] *= 2654435761;
    }
}

fn xxh3_hash_long(input: const u8[:]) -> u64 {
    var accumulators: u64[>..] = [];
    accumulators.push(3266489917);
    accumulators.push(11400714785074694791);
    accumulators.push(14029467366897019727);
    accumulators.push(1609587929392839161);
    accumulators.push(9650029242287828579);
    accumulators.push(2246822519);
    accumulators.push(2870177450012600261);
    accumulators.push(2654435761);

    var accumulator: u64 = (input.len as! u64) * 11400714785074694791;
    var input_offset = 0;
    var remaining = input.len;
    while remaining > 1024 {
        for stripe in 16 { xxh3_accumulate_stripe(accumulators, input, input_offset + stripe * 64, stripe * 8); }
        xxh3_scramble(accumulators);
        input_offset += 1024;
        remaining -= 1024;
    }
    let stripes = (remaining - 1) / 64;
    for stripe in stripes { xxh3_accumulate_stripe(accumulators, input, input_offset + stripe * 64, stripe * 8); }
    xxh3_accumulate_stripe(accumulators, input, input.len - 64, 121);

    accumulator += xxh3_mul_fold64(accumulators[0] ^ xxh3_read_secret64(11), accumulators[1] ^ xxh3_read_secret64(19));
    accumulator += xxh3_mul_fold64(accumulators[2] ^ xxh3_read_secret64(27), accumulators[3] ^ xxh3_read_secret64(35));
    accumulator += xxh3_mul_fold64(accumulators[4] ^ xxh3_read_secret64(43), accumulators[5] ^ xxh3_read_secret64(51));
    accumulator += xxh3_mul_fold64(accumulators[6] ^ xxh3_read_secret64(59), accumulators[7] ^ xxh3_read_secret64(67));
    return xxh3_avalanche(accumulator);
}

// A non-owning view of one MessagePack value. Byte payloads are a span in the
// caller's input; arrays and maps expose their count for lazy traversal.
struct MsgpValue {
    kind:           i64  = MSGP_NIL,
    next:           i64  = 0,
    signed:         i64  = 0,
    unsigned:       u64  = 0,
    floating:       f64  = 0.0,
    boolean:        bool = false,
    bytes_start:    i64  = 0,
    bytes_len:      i64  = 0,
    extension_type: i8   = 0,
    count:          i64  = 0,
}

// MsgpNode is one value in a flattened depth-first MessagePack tree. Scalar
// and byte spans borrow from MsgpTree.source; child nodes occupy contiguous
// ranges and after_subtree allows constant-time subtree skipping.
struct MsgpNode {
    value:         MsgpValue,
    first_child:   i64 = 0,
    child_count:   i64 = 0,
    after_subtree: i64 = 0,
}

// MsgpTree owns its node index but borrows the encoded source bytes.
struct MsgpTree {
    source: const u8[:],
    nodes:  MsgpNode[>..],
}

// JsonTree owns Goose's parsed JSON node arena and decoded escape storage;
// unescaped string spans continue to borrow from source.
root struct JsonTree {
    source:  const u8[:]     = "",
    nodes:   json::Node[>..] = [],
    decoded: u8[>..]         = [],
    error:   u8[>..]         = [],
}

fn StartsWith(value: u8[:], prefix: u8[:]) -> bool {
    return starts_with(value, prefix);
}

fn EndsWith(value: u8[:], suffix: u8[:]) -> bool {
    return ends_with(value, suffix);
}

fn Contains(value: u8[:], part: u8[:]) -> bool {
    return find(value, part) >= 0;
}

fn Equals(left: u8[:], right: u8[:]) -> bool {
    return left == right;
}

fn ToLower(value: u8[:]) -> u8[>..] {
    var result: u8[>..] = [];
    for byte in value {
        if byte >= 'A' && byte <= 'Z' { result.push(byte + ('a' - 'A')); }
        else { result.push(byte); }
    }
    return result;
}

fn ToUpper(value: u8[:]) -> u8[>..] {
    var result: u8[>..] = [];
    for byte in value {
        if byte >= 'a' && byte <= 'z' { result.push(byte - ('a' - 'A')); }
        else { result.push(byte); }
    }
    return result;
}

fn EqualsIgnoreCase(left: u8[:], right: u8[:]) -> bool {
    return ToLower(left) == ToLower(right);
}

fn Count(value: u8[:], part: u8[:]) -> i64 {
    if part.len == 0 {
        var count = 1;
        for byte in value { if (byte & 0xC0) != 0x80 { count += 1; } }
        return count;
    }
    var count = 0;
    var offset = 0;
    while offset <= value.len - part.len {
        let found = find(value[offset..], part);
        if found < 0 { break; }
        count += 1;
        offset += found + part.len;
    }
    return count;
}

fn Trim(value: u8[:]) -> u8[>..] {
    return str(trim(value));
}

fn TrimChars(value: u8[:], cutset: u8[:]) -> u8[>..] {
    var start = 0;
    var end = value.len;
    while start < end && byte_in_set(value[start], cutset) { start += 1; }
    while end > start && byte_in_set(value[end - 1], cutset) { end -= 1; }
    return str(value[start..end]);
}

fn IndexOf(value: u8[:], part: u8[:]) -> i64 {
    return find(value, part);
}

fn LastIndexOf(value: u8[:], part: u8[:]) -> i64 {
    return rfind(value, part);
}

fn Replace(value: u8[:], old: u8[:], replacement: u8[:]) -> u8[>..] {
    var result: u8[>..] = [];
    format_replaced(result, value, old, replacement);
    return result;
}

fn If(condition: bool, yes: u8[:]) -> u8[>..] {
    if condition { return str(yes); }
    return [];
}

fn IfElse(condition: bool, yes: u8[:], no: u8[:]) -> u8[>..] {
    if condition { return str(yes); }
    return str(no);
}

fn IfEmpty(value: u8[:], fallback: u8[:]) -> u8[>..] {
    if value.len > 0 { return str(value); }
    return str(fallback);
}

fn Coalesce(values: const u8[:][:]) -> u8[>..] {
    for value in values {
        if value.len > 0 { return str(value); }
    }
    return [];
}

fn ToU(value: u8[:]) -> u64 {
    let parsed, ok = parse_uint(value, 10);
    if ok { return parsed; }
    return 0;
}

fn ToI(value: u8[:]) -> i64 {
    let parsed, ok = parse_int(value, 10);
    if ok { return parsed; }
    return 0;
}

fn AsI(value: u8[:]) -> i64, bool {
    return parse_int(value, 10);
}

fn ToF(value: u8[:]) -> f64 {
    let parsed, ok = parse_flt(value);
    if ok { return parsed; }
    return 0.0;
}

fn AsF(value: u8[:]) -> f64, bool {
    return parse_flt(value);
}

fn Repeat(value: u8[:], count: i64) -> u8[>..] {
    var result: u8[>..] = [];
    for _ in count { result.append(value); }
    return result;
}

fn Split(value: u8[:], separator: u8[:]) -> const u8[:][>..] {
    var result: const u8[:][>..] = [];
    if separator.len == 0 {
        var offset = 0;
        while offset < value.len {
            let length = utf8_length(value, offset);
            result.push(value[offset..offset + length]);
            offset += length;
        }
        return result;
    }
    var start = 0;
    while start <= value.len {
        let found = find(value[start..], separator);
        if found < 0 {
            result.push(value[start..]);
            break;
        }
        result.push(value[start..start + found]);
        start += found + separator.len;
    }
    return result;
}

fn SplitFunc<F: fn(i64) -> bool>(value: u8[:]) -> A::StringList {
    var result = A::NewStringList();
    var segment: u8[>..] = [];
    var offset = 0;
    while offset < value.len {
        let length = utf8_length(value, offset);
        let codepoint = utf8_codepoint(value, offset, length);
        if F(codepoint) {
            if segment.len > 0 {
                A::StringListPush(result, segment);
                segment = [];
            }
        } else {
            segment.append(value[offset..offset + length]);
        }
        offset += length;
    }
    if segment.len > 0 { A::StringListPush(result, segment); }
    return result;
}

fn SplitN(value: u8[:], chunk_size: i64) -> A::StringList {
    assert(chunk_size > 0);
    var result = A::NewStringList();
    var chunk: u8[>..] = [];
    var offset = 0;
    var count = 0;
    while offset < value.len {
        let length = utf8_length(value, offset);
        chunk.append(value[offset..offset + length]);
        offset += length;
        count += 1;
        if count == chunk_size {
            A::StringListPush(result, chunk);
            chunk = [];
            count = 0;
        }
    }
    if chunk.len > 0 { A::StringListPush(result, chunk); }
    return result;
}

fn CharAt(value: u8[:], index: i64) -> u8[>..] {
    if index < 0 || index >= value.len { return []; }
    if index > 0 && (value[index] & 0xC0) == 0x80 { return []; }
    let length = utf8_length(value, index);
    return str(value[index..index + length]);
}

fn RemoveCharAt(value: u8[:], index: i64) -> u8[>..] {
    if index < 0 || index >= value.len { return str(value); }
    if index > 0 && (value[index] & 0xC0) == 0x80 { return str(value); }
    let length = utf8_length(value, index);
    return str(value[..index], value[index + length..]);
}

fn LeftN(value: u8[:], count: i64) -> u8[>..] {
    if value.len < count { return str(value); }
    return str(value[..max(count, 0)], "...");
}

fn ToInt(value: u8[:]) -> i64 {
    return ToI(value);
}

fn AsU(value: u8[:]) -> u64, bool {
    let parsed, ok = parse_int(value, 10);
    if !ok { return 0, false; }
    return parsed as! u64, true;
}

// JsonParseTree parses RFC 8259 JSON into Goose's dynamic document tree. Parse
// once per JsonTree; the caller keeps the owner alive while using node spans.
fn JsonParseTree(tree: JsonTree&, text: const u8[:]) -> bool {
    if tree.nodes.len > 0 || tree.decoded.len > 0 || tree.error.len > 0 {
        tree.error.append("JsonTree can only be parsed once");
        return false;
    }
    tree.source = text;
    let root, parse_error = json::parse(text, tree.nodes, tree.decoded);
    if !root || parse_error.len > 0 {
        tree.error.append(parse_error);
        return false;
    }
    return true;
}

fn JsonTreeRoot(tree: JsonTree&) -> json::Node? {
    if tree.error.len > 0 || tree.nodes.len == 0 { return null; }
    return tree.nodes[0];
}

fn JsonTreeMember(parent: json::Node?, key: const u8[:]) -> json::Node? {
    return json::member(parent, key);
}

// JsonTreeKind returns a stable tag for a JSON node. Integer and fractional
// numbers remain distinct because Goose's parser preserves that distinction.
fn JsonTreeKind(value: json::Node?) -> i64 {
    guard value else { return JSON_KIND_MISSING; }
    match value.val {
        Null => { return JSON_KIND_NULL; },
        Bool => { return JSON_KIND_BOOL; },
        Int => { return JSON_KIND_INT; },
        Num => { return JSON_KIND_NUMBER; },
        Str => { return JSON_KIND_STRING; },
        Arr => { return JSON_KIND_ARRAY; },
        Obj => { return JSON_KIND_OBJECT; },
    }
}

// JsonTreeCount returns the number of array elements or object members, or -1
// for a missing node and scalar values.
fn JsonTreeCount(value: json::Node?) -> i64 {
    guard value else { return -1; }
    match value.val {
        Arr array => { return array.count; },
        Obj object => { return object.count; },
        _ => { return -1; },
    }
}

// JsonTreeElement returns an array item by zero-based index. Object keys can
// be read from any child with JsonTreeKey while iterating JsonTreeEach.
fn JsonTreeElement(value: json::Node?, index: i64) -> json::Node? {
    guard value else { return null; }
    if index < 0 { return null; }
    match value.val { Arr => {}, _ => { return null; } }
    var item: json::Node? = value.first;
    for step in index {
        let current = item;
        guard current else { return null; }
        let next_item = current.next;
        item .= next_item;
    }
    return item;
}

// JsonTreeKey returns the decoded member name for object children and an empty
// slice for array elements. Returned text borrows the JsonTree source/arena.
fn JsonTreeKey(value: json::Node?) -> const u8[:] {
    guard value else { return ""; }
    return value.key;
}

// JsonTreeEach visits array elements or object values in source order. For an
// object, JsonTreeKey(child) supplies each member name. Scalars return false.
fn JsonTreeEach<F: fn(json::Node)>(value: json::Node?) -> bool {
    guard value else { return false; }
    match value.val { Arr => {}, Obj => {}, _ => { return false; } }
    json::each(value) { child => F(child); };
    return true;
}

fn JsonTreeAsString(value: json::Node?) -> const u8[:], bool {
    return json::as_string(value);
}

fn JsonTreeAsInt(value: json::Node?) -> i64, bool {
    return json::as_i64(value);
}

fn JsonTreeAsFloat(value: json::Node?) -> f64, bool {
    return json::as_f64(value);
}

fn JsonTreeAsBool(value: json::Node?) -> bool, bool {
    return json::as_bool(value);
}

fn JsonTreeError(tree: JsonTree&) -> const u8[:] {
    return tree.error;
}

fn JsonAsIntArr(text: u8[:]) -> i64[>..], bool {
    var reader = json::reader(text);
    var result: i64[>..] = [];
    json::each_element(reader) { result.push(json::read_int(reader)); };
    return result, json::finish(reader);
}

fn JsonAsFloatArr(text: u8[:]) -> f64[>..], bool {
    var reader = json::reader(text);
    var result: f64[>..] = [];
    json::each_element(reader) { result.push(json::read_number(reader)); };
    return result, json::finish(reader);
}

fn JsonAsStrArr(text: u8[:]) -> A::StringList, bool {
    var reader = json::reader(text);
    var result = A::NewStringList();
    var scratch: u8[>..] = [];
    json::each_element(reader) {
        let value = json::read_string(reader, scratch);
        A::StringListPush(result, value);
    };
    return result, json::finish(reader);
}

fn JsonAsStrStrMap(text: u8[:], backing: u8[>..]&) -> dictionary<const u8[:], const u8[:]>, bool {
    var result = dictionary<const u8[:], const u8[:]> {};
    var reader = json::reader(text);
    var scratch: u8[>..] = [];
    json::each_member(reader) { key =>
        let value = json::read_string(reader, scratch);
        var key_text: u8[>..] = [];
        key_text.push('"');
        key_text.append(key);
        key_text.push('"');
        var key_reader = json::reader(key_text);
        var key_scratch: u8[>..] = [];
        let decoded_key = json::read_string(key_reader, key_scratch);
        let key_start = backing.len;
        for byte in decoded_key { backing.push(byte); }
        let key_end = backing.len;
        let value_start = backing.len;
        for byte in value { backing.push(byte); }
        let value_end = backing.len;
        result.insert(backing[key_start..key_end], backing[value_start..value_end]);
    };
    if !json::finish(reader) {
        result = dictionary<const u8[:], const u8[:]> {};
        return result, false;
    }
    return result, true;
}

fn primitive_map_copy_key(key: const u8[:], backing: u8[>..]&) -> const u8[:] {
    let start = backing.len;
    for byte in key { backing.push(byte); }
    return backing[start..backing.len];
}

fn JsonAsStrIntMap(text: const u8[:], backing: u8[>..]&) -> dictionary<const u8[:], i64>, bool {
    var result = dictionary<const u8[:], i64> {};
    var tree = JsonTree { .. };
    var valid = JsonParseTree(tree, text);
    let root = JsonTreeRoot(tree);
    if valid { valid = JsonTreeKind(root) == JSON_KIND_OBJECT; }
    if valid {
        JsonTreeEach(root) { child =>
            let _, ok = JsonTreeAsInt(child);
            if !ok { valid = false; }
        };
    }
    if valid {
        JsonTreeEach(root) { child =>
            let value, _ = JsonTreeAsInt(child);
            result.insert(primitive_map_copy_key(JsonTreeKey(child), backing), value);
        };
    }
    return result, valid;
}

// JsonAsStrUIntMap reads unsigned decimal integer tokens directly from the
// input. This preserves the exact u64 range that the generic JSON tree maps to
// f64 once an integer exceeds i64.
fn JsonAsStrUIntMap(text: const u8[:], backing: u8[>..]&) -> dictionary<const u8[:], u64>, bool {
    var result = dictionary<const u8[:], u64> {};
    var valid = true;
    var reader = json::reader(text);
    json::each_member(reader) { _ =>
        let _, value_ok = json_read_uint64_exact(reader);
        if !value_ok { valid = false; }
    };
    if !json::finish(reader) { valid = false; }
    if !valid { return result, false; }

    var decoded_reader = json::reader(text);
    var key_scratch: u8[>..] = [];
    json::each_member(decoded_reader) { raw_key =>
        let value, value_ok = json_read_uint64_exact(decoded_reader);
        if !value_ok { valid = false; }
        else {
            var encoded_key: u8[>..] = [];
            encoded_key.push('"');
            encoded_key.append(raw_key);
            encoded_key.push('"');
            var key_reader = json::reader(encoded_key);
            let decoded_key = json::read_string(key_reader, key_scratch);
            let owned_key = primitive_map_copy_key(decoded_key, backing);
            result.insert(owned_key, value);
        }
    };
    if !json::finish(decoded_reader) { valid = false; }
    if !valid { result.clear(); return result, false; }
    return result, true;
}

fn json_read_uint64_exact(reader: json::Reader&) -> u64, bool {
    let first = json::peek(reader);
    if first < '0' || first > '9' {
        json::skip(reader);
        return 0, false;
    }

    var leading_zero = false;
    if first == '0' && reader.pos + 1 < reader.text.len {
        let next = reader.text[reader.pos + 1];
        leading_zero = next >= '0' && next <= '9';
    }
    var value: u64 = 0;
    var overflow = false;
    while reader.pos < reader.text.len {
        let byte = reader.text[reader.pos];
        if byte < '0' || byte > '9' { break; }
        let digit = (byte - '0') as! u64;
        if !overflow {
            if value > 1844674407370955161 || (value == 1844674407370955161 && digit > 5) {
                overflow = true;
            } else {
                value = value * 10 + digit;
            }
        }
        reader.pos++;
    }
    return value, !overflow && !leading_zero;
}

fn JsonAsStrFloatMap(text: const u8[:], backing: u8[>..]&) -> dictionary<const u8[:], f64>, bool {
    var result = dictionary<const u8[:], f64> {};
    var tree = JsonTree { .. };
    var valid = JsonParseTree(tree, text);
    let root = JsonTreeRoot(tree);
    if valid { valid = JsonTreeKind(root) == JSON_KIND_OBJECT; }
    if valid {
        JsonTreeEach(root) { child =>
            let _, ok = JsonTreeAsFloat(child);
            if !ok { valid = false; }
        };
    }
    if valid {
        JsonTreeEach(root) { child =>
            let value, _ = JsonTreeAsFloat(child);
            result.insert(primitive_map_copy_key(JsonTreeKey(child), backing), value);
        };
    }
    return result, valid;
}

fn JsonAsStrBoolMap(text: const u8[:], backing: u8[>..]&) -> dictionary<const u8[:], bool>, bool {
    var result = dictionary<const u8[:], bool> {};
    var tree = JsonTree { .. };
    var valid = JsonParseTree(tree, text);
    let root = JsonTreeRoot(tree);
    if valid { valid = JsonTreeKind(root) == JSON_KIND_OBJECT; }
    if valid {
        JsonTreeEach(root) { child =>
            let _, ok = JsonTreeAsBool(child);
            if !ok { valid = false; }
        };
    }
    if valid {
        JsonTreeEach(root) { child =>
            let value, _ = JsonTreeAsBool(child);
            result.insert(primitive_map_copy_key(JsonTreeKey(child), backing), value);
        };
    }
    return result, valid;
}

fn JsonToIntArr(text: u8[:]) -> i64[>..] {
    let result, ok = JsonAsIntArr(text);
    if !ok { return []; }
    return result;
}

fn JsonToStrArr(text: u8[:]) -> A::StringList {
    let result, ok = JsonAsStrArr(text);
    if !ok { return A::NewStringList(); }
    return result;
}

fn JsonToStrStrMap(text: u8[:], backing: u8[>..]&) -> dictionary<const u8[:], const u8[:]> {
    let result, ok = JsonAsStrStrMap(text, backing);
    if !ok { return dictionary<const u8[:], const u8[:]> {}; }
    return result;
}

fn JsonToStrIntMap(text: const u8[:], backing: u8[>..]&) -> dictionary<const u8[:], i64> {
    let result, ok = JsonAsStrIntMap(text, backing);
    if !ok { return dictionary<const u8[:], i64> {}; }
    return result;
}

fn JsonToStrUIntMap(text: const u8[:], backing: u8[>..]&) -> dictionary<const u8[:], u64> {
    let result, ok = JsonAsStrUIntMap(text, backing);
    if !ok { return dictionary<const u8[:], u64> {}; }
    return result;
}

fn JsonToStrFloatMap(text: const u8[:], backing: u8[>..]&) -> dictionary<const u8[:], f64> {
    let result, ok = JsonAsStrFloatMap(text, backing);
    if !ok { return dictionary<const u8[:], f64> {}; }
    return result;
}

fn JsonToStrBoolMap(text: const u8[:], backing: u8[>..]&) -> dictionary<const u8[:], bool> {
    let result, ok = JsonAsStrBoolMap(text, backing);
    if !ok { return dictionary<const u8[:], bool> {}; }
    return result;
}

// MessagePack append helpers build nested values from statically typed data.
// The destination remains caller-owned so arrays and maps can be composed.
fn MsgpAppendArrayHeader(out: u8[>..]&, count: i64) {
    A::msgpack_array_header(out, count);
}

fn MsgpAppendMapHeader(out: u8[>..]&, count: i64) {
    msgp_append_map_header(out, count);
}

fn MsgpAppendNil(out: u8[>..]&) { out.push(0xC0); }

fn MsgpAppendBool(out: u8[>..]&, value: bool) {
    out.push(if value { 0xC3 } else { 0xC2 });
}

fn MsgpAppendInt(out: u8[>..]&, value: i64) {
    A::msgpack_int(out, value);
}

fn MsgpAppendUInt(out: u8[>..]&, value: u64) {
    A::msgpack_uint(out, value);
}

fn MsgpAppendFloat64(out: u8[>..]&, value: f64) {
    out.push(0xCB);
    binary::write_f64be(out, value);
}

fn MsgpAppendString(out: u8[>..]&, value: const u8[:]) {
    A::msgpack_string(out, value);
}

fn MsgpAppendBinary(out: u8[>..]&, value: const u8[:]) {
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

fn MsgpAppendExtension(out: u8[>..]&, extension_type: i8, value: const u8[:]) {
    let length = value.len;
    assert(length <= 0xFFFFFFFF);
    if length == 1 {
        out.push(0xD4);
    } else if length == 2 {
        out.push(0xD5);
    } else if length == 4 {
        out.push(0xD6);
    } else if length == 8 {
        out.push(0xD7);
    } else if length == 16 {
        out.push(0xD8);
    } else if length <= 0xFF {
        out.push(0xC7);
        out.push(length as! u8);
    } else if length <= 0xFFFF {
        out.push(0xC8);
        binary::write_u16be(out, length as! u16);
    } else {
        out.push(0xC9);
        binary::write_u32be(out, length as! u32);
    }
    out.push(extension_type as! u8);
    out.append(value);
}

// JsonTreeToMsgp encodes one parsed JSON value as a complete MessagePack value.
// JSON integers remain MessagePack integers; fractional/exponent values become
// Float64. Object members retain source order and keys are encoded as strings.
fn JsonTreeToMsgp(tree: JsonTree&) -> u8[>..], bool {
    let root = JsonTreeRoot(tree);
    guard root else { return [], false; }
    var output: u8[>..] = [];
    if !json_tree_append_msgp(output, root, 0) { return [], false; }
    return output, true;
}

recursive fn json_tree_append_msgp(output: u8[>..]&, node: json::Node?, depth: i64) -> bool {
    guard node else { return false; }
    if depth > 64 { return false; }
    match node.val {
        Null => { MsgpAppendNil(output); },
        Bool value => { MsgpAppendBool(output, value.v); },
        Int value => { MsgpAppendInt(output, value.v); },
        Num value => { MsgpAppendFloat64(output, value.v); },
        Str value => { MsgpAppendString(output, value.s); },
        Arr value => {
            MsgpAppendArrayHeader(output, value.count);
            var child = node.first;
            var count: i64 = 0;
            while child {
                if count >= value.count || !json_tree_append_msgp(output, child, depth + 1) { return false; }
                child .= child.next;
                count++;
            }
            if count != value.count { return false; }
        },
        Obj value => {
            MsgpAppendMapHeader(output, value.count);
            var child = node.first;
            var count: i64 = 0;
            while child {
                if count >= value.count { return false; }
                MsgpAppendString(output, child.key);
                if !json_tree_append_msgp(output, child, depth + 1) { return false; }
                child .= child.next;
                count++;
            }
            if count != value.count { return false; }
        },
    }
    return true;
}

fn msgp_append_map_header(out: u8[>..]&, count: i64) {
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

fn MsgpAsIntArr(text: u8[:]) -> i64[>..], bool {
    let count, start, header_ok = msgp_array_header(text);
    if !header_ok || count > text.len - start { return [], false; }
    var result: i64[>..] = [];
    var offset = start;
    for _ in count {
        let value, next, ok = msgp_read_int(text, offset);
        if !ok { return [], false; }
        result.push(value);
        offset = next;
    }
    if offset != text.len { return [], false; }
    return result, true;
}

fn MsgpAsFloatArr(text: u8[:]) -> f64[>..], bool {
    let count, start, header_ok = msgp_array_header(text);
    if !header_ok || count > text.len - start { return [], false; }
    var result: f64[>..] = [];
    var offset = start;
    for _ in count {
        let value, next, ok = msgp_read_float(text, offset);
        if !ok { return [], false; }
        result.push(value);
        offset = next;
    }
    if offset != text.len { return [], false; }
    return result, true;
}

fn MsgpAsStrArr(text: u8[:]) -> A::StringList, bool {
    let count, start, header_ok = msgp_array_header(text);
    if !header_ok || count > text.len - start { return A::NewStringList(), false; }
    var result = A::NewStringList();
    var offset = start;
    for _ in count {
        let value, next, ok = msgp_read_string(text, offset);
        if !ok { return A::NewStringList(), false; }
        A::StringListPush(result, value);
        offset = next;
    }
    if offset != text.len { return A::NewStringList(), false; }
    return result, true;
}

fn MsgpAsStrStrMap(text: u8[:], backing: u8[>..]&) -> dictionary<const u8[:], const u8[:]>, bool {
    let count, start, header_ok = msgp_map_header(text);
    if !header_ok || count > (text.len - start) / 2 {
        return dictionary<const u8[:], const u8[:]> {}, false;
    }
    var result = dictionary<const u8[:], const u8[:]> {};
    var offset = start;
    for _ in count {
        let key, next_key, key_ok = msgp_read_string(text, offset);
        if !key_ok { return dictionary<const u8[:], const u8[:]> {}, false; }
        let value, next_value, value_ok = msgp_read_string(text, next_key);
        if !value_ok { return dictionary<const u8[:], const u8[:]> {}, false; }
        let key_start = backing.len;
        for byte in key { backing.push(byte); }
        let key_end = backing.len;
        let value_start = backing.len;
        for byte in value { backing.push(byte); }
        let value_end = backing.len;
        result.insert(backing[key_start..key_end], backing[value_start..value_end]);
        offset = next_value;
    }
    if offset != text.len { return dictionary<const u8[:], const u8[:]> {}, false; }
    return result, true;
}

fn MsgpAsStrIntMap(text: u8[:], backing: u8[>..]&) -> dictionary<const u8[:], i64>, bool {
    var result = dictionary<const u8[:], i64> {};
    let count, start, header_ok = msgp_map_header(text);
    var valid = header_ok && count <= (text.len - start) / 2;
    var offset = start;
    if valid {
        for _ in count {
            if valid {
                let _, next_key, key_ok = msgp_read_string(text, offset);
                if !key_ok { valid = false; }
                else {
                    let _, next_value, value_ok = msgp_read_int(text, next_key);
                    if !value_ok { valid = false; }
                    else { offset = next_value; }
                }
            }
        }
    }
    if valid { valid = offset == text.len; }
    if valid {
        offset = start;
        for _ in count {
            let key, next_key, _ = msgp_read_string(text, offset);
            let value, next_value, _ = msgp_read_int(text, next_key);
            result.insert(primitive_map_copy_key(key, backing), value);
            offset = next_value;
        }
    }
    return result, valid;
}

fn MsgpAsStrFloatMap(text: u8[:], backing: u8[>..]&) -> dictionary<const u8[:], f64>, bool {
    var result = dictionary<const u8[:], f64> {};
    let count, start, header_ok = msgp_map_header(text);
    var valid = header_ok && count <= (text.len - start) / 2;
    var offset = start;
    if valid {
        for _ in count {
            if valid {
                let _, next_key, key_ok = msgp_read_string(text, offset);
                if !key_ok { valid = false; }
                else {
                    let _, next_value, value_ok = msgp_read_float(text, next_key);
                    if !value_ok { valid = false; }
                    else { offset = next_value; }
                }
            }
        }
    }
    if valid { valid = offset == text.len; }
    if valid {
        offset = start;
        for _ in count {
            let key, next_key, _ = msgp_read_string(text, offset);
            let value, next_value, _ = msgp_read_float(text, next_key);
            result.insert(primitive_map_copy_key(key, backing), value);
            offset = next_value;
        }
    }
    return result, valid;
}

fn MsgpAsStrBoolMap(text: u8[:], backing: u8[>..]&) -> dictionary<const u8[:], bool>, bool {
    var result = dictionary<const u8[:], bool> {};
    let count, start, header_ok = msgp_map_header(text);
    var valid = header_ok && count <= (text.len - start) / 2;
    var offset = start;
    if valid {
        for _ in count {
            if valid {
                let _, next_key, key_ok = msgp_read_string(text, offset);
                if !key_ok { valid = false; }
                else {
                    let _, next_value, value_ok = msgp_read_bool_value(text, next_key);
                    if !value_ok { valid = false; }
                    else { offset = next_value; }
                }
            }
        }
    }
    if valid { valid = offset == text.len; }
    if valid {
        offset = start;
        for _ in count {
            let key, next_key, _ = msgp_read_string(text, offset);
            let value, next_value, _ = msgp_read_bool_value(text, next_key);
            result.insert(primitive_map_copy_key(key, backing), value);
            offset = next_value;
        }
    }
    return result, valid;
}

fn MsgpAsStrUIntMap(text: u8[:], backing: u8[>..]&) -> dictionary<const u8[:], u64>, bool {
    var result = dictionary<const u8[:], u64> {};
    let count, start, header_ok = msgp_map_header(text);
    var valid = header_ok && count <= (text.len - start) / 2;
    var offset = start;
    if valid {
        for _ in count {
            if valid {
                let _, next_key, key_ok = msgp_read_string(text, offset);
                if !key_ok { valid = false; }
                else {
                    let _, next_value, value_ok = msgp_read_uint_value(text, next_key);
                    if !value_ok { valid = false; }
                    else { offset = next_value; }
                }
            }
        }
    }
    if valid { valid = offset == text.len; }
    if valid {
        offset = start;
        for _ in count {
            let key, next_key, _ = msgp_read_string(text, offset);
            let value, next_value, _ = msgp_read_uint_value(text, next_key);
            result.insert(primitive_map_copy_key(key, backing), value);
            offset = next_value;
        }
    }
    return result, valid;
}

fn MsgpToIntArr(text: u8[:]) -> i64[>..] {
    let result, ok = MsgpAsIntArr(text);
    if !ok { return []; }
    return result;
}

fn MsgpToStrArr(text: u8[:]) -> A::StringList {
    let result, ok = MsgpAsStrArr(text);
    if !ok { return A::NewStringList(); }
    return result;
}

fn MsgpToStrStrMap(text: u8[:], backing: u8[>..]&) -> dictionary<const u8[:], const u8[:]> {
    let result, ok = MsgpAsStrStrMap(text, backing);
    if !ok { return dictionary<const u8[:], const u8[:]> {}; }
    return result;
}

fn MsgpToStrIntMap(text: u8[:], backing: u8[>..]&) -> dictionary<const u8[:], i64> {
    let result, ok = MsgpAsStrIntMap(text, backing);
    if !ok { return dictionary<const u8[:], i64> {}; }
    return result;
}

fn MsgpToStrFloatMap(text: u8[:], backing: u8[>..]&) -> dictionary<const u8[:], f64> {
    let result, ok = MsgpAsStrFloatMap(text, backing);
    if !ok { return dictionary<const u8[:], f64> {}; }
    return result;
}

fn MsgpToStrBoolMap(text: u8[:], backing: u8[>..]&) -> dictionary<const u8[:], bool> {
    let result, ok = MsgpAsStrBoolMap(text, backing);
    if !ok { return dictionary<const u8[:], bool> {}; }
    return result;
}

fn MsgpToStrUIntMap(text: u8[:], backing: u8[>..]&) -> dictionary<const u8[:], u64> {
    let result, ok = MsgpAsStrUIntMap(text, backing);
    if !ok { return dictionary<const u8[:], u64> {}; }
    return result;
}

fn msgp_map_header(text: u8[:]) -> i64, i64, bool {
    let marker, marker_ok = binary::read_u8(text, 0);
    if !marker_ok { return 0, 0, false; }
    if marker >= 0x80 && marker <= 0x8F { return marker & 0x0F, 1, true; }
    if marker == 0xDE {
        let count, ok = binary::read_u16be(text, 1);
        if !ok { return 0, 0, false; }
        return count, 3, true;
    }
    if marker == 0xDF {
        let count, ok = binary::read_u32be(text, 1);
        if !ok { return 0, 0, false; }
        return count, 5, true;
    }
    return 0, 0, false;
}

fn msgp_array_header(text: u8[:]) -> i64, i64, bool {
    let marker, marker_ok = binary::read_u8(text, 0);
    if !marker_ok { return 0, 0, false; }
    if marker >= 0x90 && marker <= 0x9F { return marker & 0x0F, 1, true; }
    if marker == 0xDC {
        let count, ok = binary::read_u16be(text, 1);
        if !ok { return 0, 0, false; }
        return count, 3, true;
    }
    if marker == 0xDD {
        let count, ok = binary::read_u32be(text, 1);
        if !ok { return 0, 0, false; }
        return count, 5, true;
    }
    return 0, 0, false;
}

fn msgp_read_int(text: u8[:], offset: i64) -> i64, i64, bool {
    let marker, marker_ok = binary::read_u8(text, offset);
    if !marker_ok { return 0, offset, false; }
    if marker <= 0x7F { return marker, offset + 1, true; }
    if marker >= 0xE0 { return (marker as! i64) - 256, offset + 1, true; }
    if marker == 0xCC {
        let value, ok = binary::read_u8(text, offset + 1);
        if !ok { return 0, offset, false; }
        return value, offset + 2, true;
    }
    if marker == 0xCD {
        let value, ok = binary::read_u16be(text, offset + 1);
        if !ok { return 0, offset, false; }
        return value, offset + 3, true;
    }
    if marker == 0xCE {
        let value, ok = binary::read_u32be(text, offset + 1);
        if !ok { return 0, offset, false; }
        return value, offset + 5, true;
    }
    if marker == 0xCF {
        let value, ok = binary::read_u64be(text, offset + 1);
        if !ok || value > 9223372036854775807 { return 0, offset, false; }
        return value as! i64, offset + 9, true;
    }
    if marker == 0xD0 {
        let value, ok = binary::read_i8(text, offset + 1);
        if !ok { return 0, offset, false; }
        return value, offset + 2, true;
    }
    if marker == 0xD1 {
        let value, ok = binary::read_i16be(text, offset + 1);
        if !ok { return 0, offset, false; }
        return value, offset + 3, true;
    }
    if marker == 0xD2 {
        let value, ok = binary::read_i32be(text, offset + 1);
        if !ok { return 0, offset, false; }
        return value, offset + 5, true;
    }
    if marker == 0xD3 {
        let value, ok = binary::read_i64be(text, offset + 1);
        if !ok { return 0, offset, false; }
        return value, offset + 9, true;
    }
    return 0, offset, false;
}

fn msgp_read_float(text: u8[:], offset: i64) -> f64, i64, bool {
    let marker, marker_ok = binary::read_u8(text, offset);
    if !marker_ok { return 0.0, offset, false; }
    if marker == 0xCA {
        let value, ok = binary::read_f32be(text, offset + 1);
        if !ok { return 0.0, offset, false; }
        return value, offset + 5, true;
    }
    if marker == 0xCB {
        let value, ok = binary::read_f64be(text, offset + 1);
        if !ok { return 0.0, offset, false; }
        return value, offset + 9, true;
    }
    if marker == 0xCF {
        let value, ok = binary::read_u64be(text, offset + 1);
        if !ok { return 0.0, offset, false; }
        return value, offset + 9, true;
    }
    let integer, next, ok = msgp_read_int(text, offset);
    if !ok { return 0.0, offset, false; }
    return integer, next, true;
}

fn msgp_read_string(text: u8[:], offset: i64) -> const u8[:], i64, bool {
    let marker, marker_ok = binary::read_u8(text, offset);
    if !marker_ok { return text[..0], offset, false; }
    var size: i64 = -1;
    var start = offset + 1;
    if marker >= 0xA0 && marker <= 0xBF { size = marker & 0x1F; }
    else if marker == 0xD9 {
        let value, ok = binary::read_u8(text, start);
        if !ok { return text[..0], offset, false; }
        size = value;
        start += 1;
    } else if marker == 0xDA {
        let value, ok = binary::read_u16be(text, start);
        if !ok { return text[..0], offset, false; }
        size = value;
        start += 2;
    } else if marker == 0xDB {
        let value, ok = binary::read_u32be(text, start);
        if !ok { return text[..0], offset, false; }
        size = value;
        start += 4;
    }
    if size < 0 || size > text.len - start { return text[..0], offset, false; }
    let value, ok = binary::read_bytes(text, start, size);
    if !ok { return text[..0], offset, false; }
    return value, start + size, true;
}

// MsgpMapHeaderAt reads a MessagePack map header at offset and returns its
// entry count and the absolute offset immediately after the header.
fn MsgpMapHeaderAt(text: const u8[:], offset: i64) -> i64, i64, bool {
    if offset < 0 || offset > text.len { return 0, offset, false; }
    let count, next, ok = msgp_map_header(text[offset..]);
    if !ok { return 0, offset, false; }
    return count, offset + next, true;
}

// MsgpArrayHeaderAt reads a MessagePack array header at offset and returns its
// item count and the absolute offset immediately after the header.
fn MsgpArrayHeaderAt(text: const u8[:], offset: i64) -> i64, i64, bool {
    if offset < 0 || offset > text.len { return 0, offset, false; }
    let count, next, ok = msgp_array_header(text[offset..]);
    if !ok { return 0, offset, false; }
    return count, offset + next, true;
}

// MsgpIntAt reads an integer at offset using the existing signed/unsigned
// MessagePack integer rules and returns the absolute next offset.
fn MsgpIntAt(text: const u8[:], offset: i64) -> i64, i64, bool {
    return msgp_read_int(text, offset);
}

// MsgpValueEnd returns the absolute offset after one complete MessagePack
// value. It skips arrays, maps, binary values and extensions without
// materializing dynamic values; this lets protocol clients safely retain or
// inspect raw values that have no static Goose type yet.
fn MsgpValueEnd(text: const u8[:], offset: i64) -> i64, bool {
    return msgp_value_end(text, offset, 0);
}

// MsgpReadValue decodes one scalar or describes one container without copying
// its children. String, binary and extension bytes borrow from text.
fn MsgpReadValue(text: const u8[:], offset: i64) -> MsgpValue, bool {
    let end, valid = MsgpValueEnd(text, offset);
    if !valid { return MsgpValue { .. }, false; }
    let marker = text[offset];
    var value = MsgpValue { next: end };
    if marker <= 0x7F {
        value.kind = MSGP_UINT;
        value.unsigned = marker;
        return value, true;
    }
    if marker >= 0xE0 {
        value.kind = MSGP_INT;
        value.signed = marker as! i8;
        return value, true;
    }
    if marker == 0xC0 { value.kind = MSGP_NIL; return value, true; }
    if marker == 0xC2 || marker == 0xC3 {
        value.kind = MSGP_BOOL;
        value.boolean = marker == 0xC3;
        return value, true;
    }
    if marker == 0xCA {
        let number, ok = binary::read_f32be(text, offset + 1);
        if !ok { return MsgpValue { .. }, false; }
        value.kind = MSGP_FLOAT;
        value.floating = number;
        return value, true;
    }
    if marker == 0xCB {
        let number, ok = binary::read_f64be(text, offset + 1);
        if !ok { return MsgpValue { .. }, false; }
        value.kind = MSGP_FLOAT;
        value.floating = number;
        return value, true;
    }
    if marker == 0xCC || marker == 0xCD || marker == 0xCE || marker == 0xCF {
        let number, _, ok = msgp_read_uint(text, offset);
        if !ok { return MsgpValue { .. }, false; }
        value.kind = MSGP_UINT;
        value.unsigned = number;
        return value, true;
    }
    if marker == 0xD0 || marker == 0xD1 || marker == 0xD2 || marker == 0xD3 {
        let number, _, ok = msgp_read_int(text, offset);
        if !ok { return MsgpValue { .. }, false; }
        value.kind = MSGP_INT;
        value.signed = number;
        return value, true;
    }
    if (marker >= 0xA0 && marker <= 0xBF) || marker == 0xD9 || marker == 0xDA || marker == 0xDB {
        let start, length, ok = msgp_string_span(text, offset);
        if !ok { return MsgpValue { .. }, false; }
        value.kind = MSGP_STRING;
        value.bytes_start = start;
        value.bytes_len = length;
        return value, true;
    }
    if marker == 0xC4 || marker == 0xC5 || marker == 0xC6 {
        let start, length, ok = msgp_read_binary(text, offset);
        if !ok { return MsgpValue { .. }, false; }
        value.kind = MSGP_BINARY;
        value.bytes_start = start;
        value.bytes_len = length;
        return value, true;
    }
    if (marker >= 0x90 && marker <= 0x9F) || marker == 0xDC || marker == 0xDD {
        let count, _, ok = MsgpArrayHeaderAt(text, offset);
        if !ok { return MsgpValue { .. }, false; }
        value.kind = MSGP_ARRAY;
        value.count = count;
        return value, true;
    }
    if (marker >= 0x80 && marker <= 0x8F) || marker == 0xDE || marker == 0xDF {
        let count, _, ok = MsgpMapHeaderAt(text, offset);
        if !ok { return MsgpValue { .. }, false; }
        value.kind = MSGP_MAP;
        value.count = count;
        return value, true;
    }
    if marker == 0xC7 || marker == 0xC8 || marker == 0xC9 || (marker >= 0xD4 && marker <= 0xD8) {
        let extension_type, start, length, ok = msgp_read_extension(text, offset);
        if !ok { return MsgpValue { .. }, false; }
        value.kind = MSGP_EXTENSION;
        value.extension_type = extension_type;
        value.bytes_start = start;
        value.bytes_len = length;
        return value, true;
    }
    return MsgpValue { .. }, false;
}

fn msgp_read_bool_value(text: const u8[:], offset: i64) -> bool, i64, bool {
    let value, ok = MsgpReadValue(text, offset);
    if !ok || value.kind != MSGP_BOOL { return false, offset, false; }
    return value.boolean, value.next, true;
}

fn msgp_read_uint_value(text: const u8[:], offset: i64) -> u64, i64, bool {
    let value, ok = MsgpReadValue(text, offset);
    if !ok { return 0, offset, false; }
    if value.kind == MSGP_UINT { return value.unsigned, value.next, true; }
    if value.kind == MSGP_INT && value.signed >= 0 { return value.signed as! u64, value.next, true; }
    return 0, offset, false;
}

// MsgpDecodeTree materializes node relationships for one complete MessagePack
// value while keeping byte payloads as borrowed spans. Nesting is capped at
// 64 levels and the tree at one million nodes to bound hostile inputs.
fn MsgpDecodeTree(text: const u8[:]) -> MsgpTree, bool {
    if text.len == 0 { return MsgpTree { .. }, false; }
    var nodes: MsgpNode[>..] = [];
    let end, ok = msgp_tree_append(text, 0, 0, nodes);
    if !ok || end != text.len { return MsgpTree { .. }, false; }
    return MsgpTree { source: text, nodes: nodes }, true;
}

// MsgpTreeRoot returns the root node index. The tree borrows all byte/string
// spans from the source passed to MsgpDecodeTree, so keep that source alive.
fn MsgpTreeRoot(tree: MsgpTree&) -> i64, bool {
    if tree.nodes.len == 0 { return 0, false; }
    return 0, true;
}

// MsgpTreeValue returns one decoded scalar/container descriptor.
fn MsgpTreeValue(tree: MsgpTree&, node_index: i64) -> MsgpValue, bool {
    if node_index < 0 || node_index >= tree.nodes.len { return MsgpValue { .. }, false; }
    return tree.nodes[node_index].value, true;
}

fn MsgpTreeAsString(tree: MsgpTree&, node_index: i64) -> const u8[:], bool {
    let value, ok = MsgpTreeValue(tree, node_index);
    if !ok || value.kind != MSGP_STRING { return "", false; }
    return tree.source[value.bytes_start..value.bytes_start + value.bytes_len], true;
}

fn MsgpTreeAsBytes(tree: MsgpTree&, node_index: i64) -> const u8[:], bool {
    let value, ok = MsgpTreeValue(tree, node_index);
    if !ok || value.kind != MSGP_BINARY { return "", false; }
    return tree.source[value.bytes_start..value.bytes_start + value.bytes_len], true;
}

fn MsgpTreeAsInt(tree: MsgpTree&, node_index: i64) -> i64, bool {
    let value, ok = MsgpTreeValue(tree, node_index);
    if !ok { return 0, false; }
    if value.kind == MSGP_INT { return value.signed, true; }
    if value.kind == MSGP_UINT && value.unsigned <= 0x7FFFFFFFFFFFFFFF { return value.unsigned as! i64, true; }
    return 0, false;
}

fn MsgpTreeAsUInt(tree: MsgpTree&, node_index: i64) -> u64, bool {
    let value, ok = MsgpTreeValue(tree, node_index);
    if !ok { return 0, false; }
    if value.kind == MSGP_UINT { return value.unsigned, true; }
    if value.kind == MSGP_INT && value.signed >= 0 { return value.signed as! u64, true; }
    return 0, false;
}

fn MsgpTreeAsFloat(tree: MsgpTree&, node_index: i64) -> f64, bool {
    let value, ok = MsgpTreeValue(tree, node_index);
    if !ok { return 0.0, false; }
    if value.kind == MSGP_FLOAT { return value.floating, true; }
    if value.kind == MSGP_INT { return value.signed, true; }
    if value.kind == MSGP_UINT { return value.unsigned, true; }
    return 0.0, false;
}

fn MsgpTreeAsBool(tree: MsgpTree&, node_index: i64) -> bool, bool {
    let value, ok = MsgpTreeValue(tree, node_index);
    if !ok || value.kind != MSGP_BOOL { return false, false; }
    return value.boolean, true;
}

fn MsgpTreeIsNil(tree: MsgpTree&, node_index: i64) -> bool {
    let value, ok = MsgpTreeValue(tree, node_index);
    return ok && value.kind == MSGP_NIL;
}

// MsgpTreeToJson serializes a MessagePack tree when every value can be
// represented by JSON. Binary payloads use Go's JSON []byte convention and
// become base64 strings. Non-string map keys, extensions, non-finite floats,
// and invalid UTF-8 strings are rejected instead of producing invalid JSON.
fn MsgpTreeToJson(tree: MsgpTree&) -> u8[>..], bool {
    let root, ok = MsgpTreeRoot(tree);
    if !ok { return [], false; }
    var output: u8[>..] = [];
    if !msgp_tree_append_json(tree, root, output, 0) { return [], false; }
    return output, true;
}

recursive fn msgp_tree_append_json(tree: MsgpTree&, node_index: i64, output: u8[>..]&, depth: i64) -> bool {
    if depth > 64 { return false; }
    let value, value_ok = MsgpTreeValue(tree, node_index);
    if !value_ok { return false; }

    if value.kind == MSGP_NIL {
        output.append("null");
    } else if value.kind == MSGP_BOOL {
        json::format_bool(output, value.boolean);
    } else if value.kind == MSGP_INT {
        json::format_int(output, value.signed);
    } else if value.kind == MSGP_UINT {
        format_uint(output, value.unsigned);
    } else if value.kind == MSGP_FLOAT {
        if value.floating != value.floating
            || value.floating > 1.7976931348623157e308
            || value.floating < -1.7976931348623157e308 { return false; }
        json::format_number(output, value.floating);
    } else if value.kind == MSGP_STRING {
        let text, text_ok = msgp_tree_json_text(tree, value);
        if !text_ok || !msgp_json_utf8_valid(text) { return false; }
        json::format_string(output, text);
    } else if value.kind == MSGP_BINARY {
        let bytes, bytes_ok = msgp_tree_json_text(tree, value);
        if !bytes_ok { return false; }
        var encoded: u8[>..] = [];
        base64::encode(encoded, bytes);
        json::format_string(output, encoded);
    } else if value.kind == MSGP_ARRAY {
        if value.count < 0 || value.count > tree.nodes.len
            || tree.nodes[node_index].child_count != value.count { return false; }
        output.push('[');
        for index in value.count {
            if index > 0 { output.push(','); }
            let child, child_ok = MsgpTreeChild(tree, node_index, index);
            if !child_ok || !msgp_tree_append_json(tree, child, output, depth + 1) { return false; }
        }
        output.push(']');
    } else if value.kind == MSGP_MAP {
        if value.count < 0 || value.count > tree.nodes.len / 2
            || tree.nodes[node_index].child_count != value.count * 2 { return false; }
        output.push('{');
        for index in value.count {
            if index > 0 { output.push(','); }
            let key_index, key_ok = MsgpTreeChild(tree, node_index, index * 2);
            let value_index, item_ok = MsgpTreeChild(tree, node_index, index * 2 + 1);
            if !key_ok || !item_ok { return false; }
            let key, key_value_ok = MsgpTreeValue(tree, key_index);
            if !key_value_ok || key.kind != MSGP_STRING { return false; }
            let key_text, key_text_ok = msgp_tree_json_text(tree, key);
            if !key_text_ok || !msgp_json_utf8_valid(key_text) { return false; }
            json::format_key(output, key_text);
            if !msgp_tree_append_json(tree, value_index, output, depth + 1) { return false; }
        }
        output.push('}');
    } else {
        return false;
    }
    return true;
}

fn msgp_tree_json_text(tree: MsgpTree&, value: MsgpValue) -> const u8[:], bool {
    if value.bytes_start < 0 || value.bytes_len < 0 || value.bytes_start > tree.source.len
        || value.bytes_len > tree.source.len - value.bytes_start { return "", false; }
    return tree.source[value.bytes_start..value.bytes_start + value.bytes_len], true;
}

fn msgp_json_utf8_valid(text: const u8[:]) -> bool {
    var offset = 0;
    while offset < text.len {
        let first = text[offset];
        if first <= 0x7F { offset++; }
        else if first >= 0xC2 && first <= 0xDF {
            if offset + 1 >= text.len || !msgp_json_utf8_continuation(text[offset + 1]) { return false; }
            offset += 2;
        } else if first == 0xE0 {
            if offset + 2 >= text.len || text[offset + 1] < 0xA0 || text[offset + 1] > 0xBF
                || !msgp_json_utf8_continuation(text[offset + 2]) { return false; }
            offset += 3;
        } else if (first >= 0xE1 && first <= 0xEC) || (first >= 0xEE && first <= 0xEF) {
            if offset + 2 >= text.len || !msgp_json_utf8_continuation(text[offset + 1])
                || !msgp_json_utf8_continuation(text[offset + 2]) { return false; }
            offset += 3;
        } else if first == 0xED {
            if offset + 2 >= text.len || text[offset + 1] < 0x80 || text[offset + 1] > 0x9F
                || !msgp_json_utf8_continuation(text[offset + 2]) { return false; }
            offset += 3;
        } else if first == 0xF0 {
            if offset + 3 >= text.len || text[offset + 1] < 0x90 || text[offset + 1] > 0xBF
                || !msgp_json_utf8_continuation(text[offset + 2])
                || !msgp_json_utf8_continuation(text[offset + 3]) { return false; }
            offset += 4;
        } else if first >= 0xF1 && first <= 0xF3 {
            if offset + 3 >= text.len || !msgp_json_utf8_continuation(text[offset + 1])
                || !msgp_json_utf8_continuation(text[offset + 2])
                || !msgp_json_utf8_continuation(text[offset + 3]) { return false; }
            offset += 4;
        } else if first == 0xF4 {
            if offset + 3 >= text.len || text[offset + 1] < 0x80 || text[offset + 1] > 0x8F
                || !msgp_json_utf8_continuation(text[offset + 2])
                || !msgp_json_utf8_continuation(text[offset + 3]) { return false; }
            offset += 4;
        } else {
            return false;
        }
    }
    return true;
}

fn msgp_json_utf8_continuation(value: u8) -> bool {
    return value >= 0x80 && value <= 0xBF;
}

recursive fn msgp_tree_append(text: const u8[:], offset: i64, depth: i64, nodes: MsgpNode[>..]&) -> i64, bool {
    if depth > 64 || nodes.len >= 1000000 { return offset, false; }
    let value, valid = MsgpReadValue(text, offset);
    if !valid { return offset, false; }
    if value.kind == MSGP_ARRAY && value.count > 1000000 { return offset, false; }
    if value.kind == MSGP_MAP && value.count > 500000 { return offset, false; }

    let node_index = nodes.len;
    let child_count = if value.kind == MSGP_MAP { value.count * 2 }
        else if value.kind == MSGP_ARRAY { value.count }
        else { 0 };
    nodes.push(MsgpNode {
        value:         value,
        first_child:   node_index + 1,
        child_count:   child_count,
        after_subtree: 0,
    });

    if value.kind == MSGP_ARRAY {
        let _, header_end, header_ok = MsgpArrayHeaderAt(text, offset);
        if !header_ok { return offset, false; }
        var cursor = header_end;
        for _ in value.count {
            let child_end, child_ok = msgp_tree_append(text, cursor, depth + 1, nodes);
            if !child_ok { return offset, false; }
            cursor = child_end;
        }
        if cursor != value.next { return offset, false; }
    } else if value.kind == MSGP_MAP {
        let _, header_end, header_ok = MsgpMapHeaderAt(text, offset);
        if !header_ok { return offset, false; }
        var cursor = header_end;
        for _ in value.count {
            let key_end, key_ok = msgp_tree_append(text, cursor, depth + 1, nodes);
            if !key_ok { return offset, false; }
            let value_end, value_ok = msgp_tree_append(text, key_end, depth + 1, nodes);
            if !value_ok { return offset, false; }
            cursor = value_end;
        }
        if cursor != value.next { return offset, false; }
    }
    nodes[node_index].after_subtree = nodes.len;
    return value.next, true;
}

// MsgpTreeChild returns a direct array child, or a map child where each entry
// is represented by its key followed by its value.
fn MsgpTreeChild(tree: MsgpTree&, node_index: i64, child_index: i64) -> i64, bool {
    if node_index < 0 || node_index >= tree.nodes.len { return 0, false; }
    let parent = tree.nodes[node_index];
    if child_index < 0 || child_index >= parent.child_count { return 0, false; }
    var cursor = parent.first_child;
    for _ in child_index {
        if cursor < 0 || cursor >= tree.nodes.len { return 0, false; }
        cursor = tree.nodes[cursor].after_subtree;
    }
    if cursor < 0 || cursor >= tree.nodes.len || cursor >= parent.after_subtree { return 0, false; }
    return cursor, true;
}

// MsgpTreeMapValue looks up a string key and returns the corresponding node.
// Other MessagePack key types remain available through MsgpTreeChild.
fn MsgpTreeMapValue(tree: MsgpTree&, node_index: i64, wanted: const u8[:]) -> i64, bool {
    if node_index < 0 || node_index >= tree.nodes.len { return 0, false; }
    let parent = tree.nodes[node_index];
    if parent.value.kind != MSGP_MAP { return 0, false; }
    var key_index = parent.first_child;
    for _ in parent.value.count {
        if key_index < 0 || key_index >= tree.nodes.len { return 0, false; }
        let value_index = tree.nodes[key_index].after_subtree;
        if value_index < 0 || value_index >= tree.nodes.len { return 0, false; }
        let key = tree.nodes[key_index].value;
        if key.kind == MSGP_STRING
            && tree.source[key.bytes_start..key.bytes_start + key.bytes_len] == wanted { return value_index, true; }
        key_index = tree.nodes[value_index].after_subtree;
    }
    return 0, false;
}

// MsgpTreeMapIntValue looks up a signed or unsigned integer map key. Positive
// MessagePack fixints are decoded as unsigned values, while negative fixints
// are signed, so both representations are accepted where they have the same
// mathematical value.
fn MsgpTreeMapIntValue(tree: MsgpTree&, node_index: i64, wanted: i64) -> i64, bool {
    if node_index < 0 || node_index >= tree.nodes.len { return 0, false; }
    let parent = tree.nodes[node_index];
    if parent.value.kind != MSGP_MAP { return 0, false; }
    var key_index = parent.first_child;
    for _ in parent.value.count {
        if key_index < 0 || key_index >= tree.nodes.len { return 0, false; }
        let value_index = tree.nodes[key_index].after_subtree;
        if value_index < 0 || value_index >= tree.nodes.len { return 0, false; }
        let key = tree.nodes[key_index].value;
        if key.kind == MSGP_INT && key.signed == wanted { return value_index, true; }
        if key.kind == MSGP_UINT && wanted >= 0 && key.unsigned == wanted as! u64 { return value_index, true; }
        key_index = tree.nodes[value_index].after_subtree;
    }
    return 0, false;
}

// MsgpArrayItemOffset returns the encoded value offset of one array item.
fn MsgpArrayItemOffset(text: const u8[:], offset: i64, index: i64) -> i64, bool {
    let count, next, ok = MsgpArrayHeaderAt(text, offset);
    if !ok || index < 0 || index >= count { return offset, false; }
    var item_offset = next;
    for _ in index {
        let next_item, item_ok = MsgpValueEnd(text, item_offset);
        if !item_ok { return offset, false; }
        item_offset = next_item;
    }
    return item_offset, true;
}

// MsgpMapValueOffset looks up a string key and returns its encoded value
// offset. Non-string keys are valid MessagePack but are skipped by this helper.
fn MsgpMapValueOffset(text: const u8[:], offset: i64, wanted: const u8[:]) -> i64, bool {
    let count, next, ok = MsgpMapHeaderAt(text, offset);
    if !ok { return offset, false; }
    var item_offset = next;
    for _ in count {
        let key, key_ok = MsgpReadValue(text, item_offset);
        if !key_ok { return offset, false; }
        let value_offset = key.next;
        let value_end, value_ok = MsgpValueEnd(text, value_offset);
        if !value_ok { return offset, false; }
        if key.kind == MSGP_STRING && text[key.bytes_start..key.bytes_start + key.bytes_len] == wanted { return value_offset, true; }
        item_offset = value_end;
    }
    return offset, false;
}

// MsgpMapIntValueOffset looks up a signed or unsigned integer map key and
// returns its encoded value offset.
fn MsgpMapIntValueOffset(text: const u8[:], offset: i64, wanted: i64) -> i64, bool {
    let count, next, ok = MsgpMapHeaderAt(text, offset);
    if !ok { return offset, false; }
    var item_offset = next;
    for _ in count {
        let key, key_ok = MsgpReadValue(text, item_offset);
        if !key_ok { return offset, false; }
        let value_offset = key.next;
        let value_end, value_ok = MsgpValueEnd(text, value_offset);
        if !value_ok { return offset, false; }
        if key.kind == MSGP_INT && key.signed == wanted { return value_offset, true; }
        if key.kind == MSGP_UINT && wanted >= 0 && key.unsigned == wanted as! u64 { return value_offset, true; }
        item_offset = value_end;
    }
    return offset, false;
}

fn msgp_read_uint(text: const u8[:], offset: i64) -> u64, i64, bool {
    let marker, marker_ok = binary::read_u8(text, offset);
    if !marker_ok { return 0, offset, false; }
    if marker <= 0x7F { return marker, offset + 1, true; }
    if marker == 0xCC {
        let value, ok = binary::read_u8(text, offset + 1);
        return value, offset + 2, ok;
    }
    if marker == 0xCD {
        let value, ok = binary::read_u16be(text, offset + 1);
        return value, offset + 3, ok;
    }
    if marker == 0xCE {
        let value, ok = binary::read_u32be(text, offset + 1);
        return value, offset + 5, ok;
    }
    if marker == 0xCF {
        let value, ok = binary::read_u64be(text, offset + 1);
        return value, offset + 9, ok;
    }
    return 0, offset, false;
}

fn msgp_string_span(text: const u8[:], offset: i64) -> i64, i64, bool {
    let marker, marker_ok = binary::read_u8(text, offset);
    if !marker_ok { return 0, 0, false; }
    if marker >= 0xA0 && marker <= 0xBF {
        let start = offset + 1;
        let length = marker & 0x1F;
        return start, length, start <= text.len && length <= text.len - start;
    }
    if marker == 0xD9 {
        let length, ok = binary::read_u8(text, offset + 1);
        if !ok { return 0, 0, false; }
        let start = offset + 2;
        return start, length, length <= text.len - start;
    }
    if marker == 0xDA {
        let length, ok = binary::read_u16be(text, offset + 1);
        if !ok { return 0, 0, false; }
        let start = offset + 3;
        return start, length, length <= text.len - start;
    }
    if marker == 0xDB {
        let length, ok = binary::read_u32be(text, offset + 1);
        if !ok { return 0, 0, false; }
        let start = offset + 5;
        return start, length, start <= text.len && length <= text.len - start;
    }
    return 0, 0, false;
}

fn msgp_read_binary(text: const u8[:], offset: i64) -> i64, i64, bool {
    let marker, marker_ok = binary::read_u8(text, offset);
    if !marker_ok { return 0, 0, false; }
    var length: i64 = -1;
    var start = offset + 2;
    if marker == 0xC4 {
        let n, ok = binary::read_u8(text, offset + 1);
        if !ok { return 0, 0, false; }
        length = n;
    } else if marker == 0xC5 {
        let n, ok = binary::read_u16be(text, offset + 1);
        if !ok { return 0, 0, false; }
        length = n;
        start += 1;
    } else if marker == 0xC6 {
        let n, ok = binary::read_u32be(text, offset + 1);
        if !ok { return 0, 0, false; }
        length = n;
        start += 3;
    }
    if length < 0 || start > text.len || length > text.len - start { return 0, 0, false; }
    return start, length, true;
}

fn msgp_read_extension(text: const u8[:], offset: i64) -> i8, i64, i64, bool {
    let marker, marker_ok = binary::read_u8(text, offset);
    if !marker_ok { return 0, 0, 0, false; }
    var length: i64 = -1;
    var type_offset = offset + 1;
    var start = offset + 2;
    if marker == 0xD4 { length = 1; }
    else if marker == 0xD5 { length = 2; }
    else if marker == 0xD6 { length = 4; }
    else if marker == 0xD7 { length = 8; }
    else if marker == 0xD8 { length = 16; }
    else if marker == 0xC7 {
        let n, ok = binary::read_u8(text, offset + 1);
        if !ok { return 0, 0, 0, false; }
        length = n;
        type_offset += 1;
        start += 1;
    } else if marker == 0xC8 {
        let n, ok = binary::read_u16be(text, offset + 1);
        if !ok { return 0, 0, 0, false; }
        length = n;
        type_offset += 2;
        start += 2;
    } else if marker == 0xC9 {
        let n, ok = binary::read_u32be(text, offset + 1);
        if !ok { return 0, 0, 0, false; }
        length = n;
        type_offset += 4;
        start += 4;
    }
    if length < 0 || type_offset >= text.len || start > text.len || length > text.len - start {
        return 0, 0, 0, false;
    }
    let ext_type, type_ok = binary::read_i8(text, type_offset);
    if !type_ok { return 0, 0, 0, false; }
    return ext_type, start, length, true;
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

fn PadLeft(value: u8[:], padding: u8[:], target_len: i64) -> u8[>..] {
    if padding.len == 0 { return str(value); }
    let repeats = max(target_len - value.len, 0);
    var result: u8[>..] = [];
    for _ in repeats { result.append(padding); }
    result.append(value);
    return result;
}

fn PadRight(value: u8[:], padding: u8[:], target_len: i64) -> u8[>..] {
    if padding.len == 0 { return str(value); }
    let repeats = max(target_len - value.len, 0);
    var result: u8[>..] = [];
    result.append(value);
    for _ in repeats { result.append(padding); }
    return result;
}

fn LeftOf(value: u8[:], part: u8[:]) -> u8[>..] {
    let index = find(value, part);
    if index < 0 { return str(value); }
    return str(value[..index]);
}

fn RightOf(value: u8[:], part: u8[:]) -> u8[>..] {
    let index = find(value, part);
    if index < 0 { return str(value); }
    return str(value[index + part.len..]);
}

fn LeftOfLast(value: u8[:], part: u8[:]) -> u8[>..] {
    let index = rfind(value, part);
    if index < 0 { return str(value); }
    return str(value[..index]);
}

fn RightOfLast(value: u8[:], part: u8[:]) -> u8[>..] {
    let index = rfind(value, part);
    if index < 0 { return str(value); }
    return str(value[index + part.len..]);
}

fn Left(value: u8[:], count: i64) -> u8[>..] {
    let length = min(max(count, 0), value.len);
    return str(value[..length]);
}

fn Right(value: u8[:], count: i64) -> u8[>..] {
    let length = min(max(count, 0), value.len);
    return str(value[value.len - length..]);
}

fn DelLeft(value: u8[:], count: i64) -> u8[>..] {
    if count <= 0 { return str(value); }
    if count >= value.len { return []; }
    return str(value[count..]);
}

fn DelRight(value: u8[:], count: i64) -> u8[>..] {
    if count <= 0 { return str(value); }
    if count >= value.len { return []; }
    return str(value[..value.len - count]);
}

fn RemoveLastN(value: u8[:], count: i64) -> u8[>..] {
    if count <= 0 { return str(value); }
    if count >= value.len { return []; }
    return str(value[..value.len - count]);
}

fn Mid(value: u8[:], start: i64, count: i64) -> u8[>..] {
    let left = max(start, 0);
    if left >= value.len || count < 0 { return []; }
    let right = min(left + count, value.len);
    return str(value[left..right]);
}

fn ConcatIfNotEmpty(value: u8[:], separator: u8[:]) -> u8[>..] {
    if value.len == 0 { return []; }
    return str(value, separator);
}

fn Q(value: u8[:]) -> u8[>..] {
    return str("'", value, "'");
}

fn LowerFirst(value: u8[:]) -> u8[>..] {
    if value.len == 0 { return []; }
    let first = value[0];
    if first >= 'A' && first <= 'Z' {
        var result: u8[>..] = [];
        result.push(first + ('a' - 'A'));
        result.append(value[1..]);
        return result;
    }
    return str(value);
}

fn UpperFirst(value: u8[:]) -> u8[>..] {
    if value.len == 0 { return []; }
    let first = value[0];
    if first >= 'a' && first <= 'z' {
        var result: u8[>..] = [];
        result.push(first - ('a' - 'A'));
        result.append(value[1..]);
        return result;
    }
    return str(value);
}

fn FirstIsLower(value: u8[:]) -> bool {
    if value.len == 0 { return false; }
    return value[0] >= 'a' && value[0] <= 'z';
}

fn ToTitle(value: u8[:]) -> u8[>..] {
    var result: u8[>..] = [];
    var capitalize = true;
    for byte in value {
        if is_ascii_space(byte) { result.push(byte); capitalize = true; }
        else if byte >= 'A' && byte <= 'Z' {
            if capitalize { result.push(byte); }
            else { result.push(byte + ('a' - 'A')); }
            capitalize = false;
        } else if byte >= 'a' && byte <= 'z' {
            if capitalize { result.push(byte - ('a' - 'A')); }
            else { result.push(byte); }
            capitalize = false;
        } else { result.push(byte); }
    }
    return result;
}

fn RandomPassword(length: i64) -> u8[>..] {
    assert(length >= 0);
    let characters = "abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ123456789";
    let limit = 256 - (256 % characters.len);
    var result: u8[>..] = [];
    while result.len < length {
        var entropy: u8[32] = [0; 32];
        if !random_bytes(entropy) { abort("operating system did not provide secure random bytes"); }
        for byte in entropy {
            if byte < limit {
                result.push(characters[byte % characters.len]);
                if result.len == length { return result; }
            }
        }
    }
    return result;
}

fn HashPassword(password: const u8[:]) -> u8[>..] {
    let digest = hash::sha256(password);
    var encoded: u8[>..] = [];
    base64::encode(encoded, digest);
    return encoded;
}

fn PascalCase(value: u8[:]) -> u8[>..] {
    let input = trim(value);
    var result: u8[>..] = [];
    var capitalize = true;
    for index in input.len {
        var byte = input[index];
        let is_upper = byte >= 'A' && byte <= 'Z';
        let is_lower = byte >= 'a' && byte <= 'z';
        if capitalize && is_lower { byte -= 'a' - 'A'; }
        if is_upper || is_lower {
            result.push(byte);
            capitalize = false;
        } else if byte >= '0' && byte <= '9' {
            result.push(byte);
            capitalize = true;
        } else {
            capitalize = byte == '_' || byte == ' ' || byte == '-' || byte == '.';
        }
    }
    return result;
}

fn CamelCase(value: u8[:]) -> u8[>..] {
    let input = trim(value);
    var result: u8[>..] = [];
    var capitalize = false;
    for index in input.len {
        var byte = input[index];
        let is_upper = byte >= 'A' && byte <= 'Z';
        let is_lower = byte >= 'a' && byte <= 'z';
        if capitalize && is_lower { byte -= 'a' - 'A'; }
        else if index == 0 && is_upper { byte += 'a' - 'A'; }
        if is_upper || is_lower {
            result.push(byte);
            capitalize = false;
        } else if byte >= '0' && byte <= '9' {
            result.push(byte);
            capitalize = true;
        } else {
            capitalize = byte == '_' || byte == ' ' || byte == '-' || byte == '.';
        }
    }
    return result;
}

fn SnakeCase(value: u8[:]) -> u8[>..] {
    let input = trim(value);
    var result: u8[>..] = [];
    for index in input.len {
        var byte = input[index];
        let is_upper = byte >= 'A' && byte <= 'Z';
        let is_lower = byte >= 'a' && byte <= 'z';
        if is_upper { byte += 'a' - 'A'; }
        if index + 1 < input.len {
            let next = input[index + 1];
            let current_is_digit = byte >= '0' && byte <= '9';
            let next_is_upper = next >= 'A' && next <= 'Z';
            let next_is_lower = next >= 'a' && next <= 'z';
            let next_is_digit = next >= '0' && next <= '9';
            if (is_upper && (next_is_lower || next_is_digit)) || (is_lower && (next_is_upper || next_is_digit)) || (current_is_digit && (next_is_upper || next_is_lower)) {
                if index == 0 || (input[index - 1] != ' ' && input[index - 1] != '_' && input[index - 1] != '-') {
                    if is_upper && next_is_lower && index > 0 && input[index - 1] >= 'A' && input[index - 1] <= 'Z' {
                        result.push('_');
                    }
                    result.push(byte);
                    if is_lower || current_is_digit || next_is_digit { result.push('_'); }
                    continue;
                }
            }
        }
        if byte == ' ' || byte == '_' || byte == '-' { result.push('_'); }
        else { result.push(byte); }
    }
    return result;
}

fn ValidateFilename(value: u8[:]) -> u8[>..] {
    var result: u8[>..] = [];
    for byte in value {
        if (byte >= 'a' && byte <= 'z') || (byte >= 'A' && byte <= 'Z') || (byte >= '0' && byte <= '9') || byte == '_' || byte == ' ' || byte == ',' || byte == '.' || byte == '-' {
            result.push(byte);
        }
    }
    return result;
}

fn ValidateMailContact(value: u8[:]) -> u8[>..] {
    var result: u8[>..] = [];
    for byte in value {
        if byte == ',' || byte == '.' || byte == '<' || byte == '>' || byte == '(' || byte == ')' || byte == '@' {
            result.push('_');
        } else { result.push(byte); }
    }
    return result;
}

fn MergeMailContactEmails(name: u8[:], addresses: u8[:]) -> A::StringList {
    let safe_name = ValidateMailContact(name);
    let parts = Split(addresses, ",");
    var result = A::NewStringList();
    for address in parts {
        let trimmed = trim(address);
        if trimmed.len > 0 { A::StringListPush(result, str(safe_name, "<", trimmed, ">")); }
    }
    return result;
}

fn ValidateEmail(value: u8[:]) -> u8[>..] {
    let at, domain, found = split_once(value, '@');
    if !found || find(domain, "@") >= 0 { return []; }
    if !all_email_local(at) || !all_email_domain(domain) { return []; }
    return str(value);
}

fn ValidatePhone(value: u8[:]) -> u8[>..] {
    var result: u8[>..] = [];
    for byte in value {
        if (byte >= '0' && byte <= '9') || byte == '+' || byte == ' ' || byte == '-' { result.push(byte); }
    }
    return result;
}

fn ValidateIdent(value: u8[:]) -> u8[>..] {
    var result: u8[>..] = [];
    for index in value.len {
        let byte = value[index];
        if (byte >= 'a' && byte <= 'z') || (byte >= 'A' && byte <= 'Z') || byte == '_' || (byte >= '0' && byte <= '9') {
            result.push(byte);
        }
    }
    return result;
}

fn byte_in_set(value: u8, set: u8[:]) -> bool {
    for byte in set { if byte == value { return true; } }
    return false;
}

fn utf8_length(value: u8[:], offset: i64) -> i64 {
    let first = value[offset];
    if first < 0x80 { return 1; }
    var length = 1;
    if first >= 0xC2 && first <= 0xDF { length = 2; }
    else if first >= 0xE0 && first <= 0xEF { length = 3; }
    else if first >= 0xF0 && first <= 0xF4 { length = 4; }
    if offset + length > value.len { return 1; }
    for index in 1..length {
        if (value[offset + index] & 0xC0) != 0x80 { return 1; }
    }
    if length == 3 && first == 0xE0 && value[offset + 1] < 0xA0 { return 1; }
    if length == 3 && first == 0xED && value[offset + 1] >= 0xA0 { return 1; }
    if length == 4 && first == 0xF0 && value[offset + 1] < 0x90 { return 1; }
    if length == 4 && first == 0xF4 && value[offset + 1] > 0x8F { return 1; }
    return length;
}

fn utf8_codepoint(value: u8[:], offset: i64, length: i64) -> i64 {
    let first = value[offset];
    if length == 1 { return first; }
    var result: i64 = 0;
    if length == 2 { result = first & 0x1F; }
    else if length == 3 { result = first & 0x0F; }
    else { result = first & 0x07; }
    for index in 1..length {
        result = (result << 6) | (value[offset + index] & 0x3F);
    }
    return result;
}

fn all_email_local(value: u8[:]) -> bool {
    for byte in value {
        if !((byte >= 'a' && byte <= 'z') || (byte >= 'A' && byte <= 'Z') || (byte >= '0' && byte <= '9') || byte_in_set(byte, "!#$%&'*+-/=?^_{|}~.")) { return false; }
    }
    return true;
}

fn all_email_domain(value: u8[:]) -> bool {
    for byte in value {
        if !((byte >= 'a' && byte <= 'z') || (byte >= 'A' && byte <= 'Z') || (byte >= '0' && byte <= '9') || byte == '-' || byte == '.') { return false; }
    }
    return true;
}

fn is_ascii_space(value: u8) -> bool {
    return value == ' ' || value == '\t' || value == '\n' || value == '\r' || value == 11 || value == 12;
}

fn QQ(value: u8[:]) -> u8[>..] {
    return str("\"", value, "\"");
}

fn BT(value: u8[:]) -> u8[>..] {
    return str("`", value, "`");
}

fn ZB(value: bool) -> u8[>..] {
    return str("'", value, "'");
}

fn ZI(value: i64) -> u8[>..] {
    return str("'", value, "'");
}

fn ZU(value: u64) -> u8[>..] {
    return str("'", value, "'");
}

fn ZZ(value: u8[:]) -> u8[>..] {
    return str("\"", Replace(Trim(value), "\"", "&quot;"), "\"");
}

fn Z(value: u8[:]) -> u8[>..] {
    let step1 = Replace(Trim(value), "<", "&lt;");
    let step2 = Replace(step1, ">", "&gt;");
    let step3 = Replace(step2, "'", "&apos;");
    let step4 = Replace(step3, "\"", "&quot;");
    let step5 = Replace(step4, "\\", "\\\\");
    return str("'", step5, "'");
}

fn ZS(value: u8[:]) -> u8[>..] {
    let step1 = Replace(value, "<", "&lt;");
    let step2 = Replace(step1, ">", "&gt;");
    let step3 = Replace(step2, "'", "&apos;");
    let step4 = Replace(step3, "\"", "&quot;");
    let step5 = Replace(step4, "\\", "\\\\");
    return str("'", step5, "'");
}

fn ZLIKE(value: u8[:]) -> u8[>..] {
    let step1 = Replace(Trim(value), "<", "&lt;");
    let step2 = Replace(step1, ">", "&gt;");
    let step3 = Replace(step2, "'", "&apos;");
    let step4 = Replace(step3, "\"", "&quot;");
    let step5 = Replace(step4, "\\", "\\\\");
    let step6 = Replace(step5, "%", "\\%");
    return str("'%", step6, "%'");
}

fn ZJLIKE(value: u8[:]) -> u8[>..] {
    let step1 = Replace(Trim(value), "<", "&lt;");
    let step2 = Replace(step1, ">", "&gt;");
    let step3 = Replace(step2, "'", "&apos;");
    let step4 = Replace(step3, "\\", "\\\\");
    let step5 = Replace(step4, "%", "\\%");
    return str("'%", step5, "%'");
}

fn XSS(value: u8[:]) -> u8[>..] {
    let step1 = Replace(Trim(value), "<", "&lt;");
    let step2 = Replace(step1, ">", "&gt;");
    let step3 = Replace(step2, "'", "&apos;");
    return Replace(step3, "\"", "&quot;");
}

fn ZJ(value: u8[:]) -> u8[>..] {
    let step1 = Replace(value, "\\", "\\\\");
    let step2 = Replace(step1, "\r", "\\r");
    let step3 = Replace(step2, "\n", "\\n");
    let step4 = Replace(step3, "'", "\\'");
    return str("'", step4, "'");
}

fn ZJJ(value: u8[:]) -> u8[>..] {
    let step1 = Replace(value, "\\", "\\\\");
    let step2 = Replace(step1, "\r", "\\r");
    let step3 = Replace(step2, "\n", "\\n");
    let step4 = Replace(step3, "\"", "\\\"");
    return str("\"", step4, "\"");
}

fn UZ(value: u8[:]) -> u8[>..] {
    let step1 = Replace(value, "&apos;", "‘");
    let step2 = Replace(step1, "&quot;", "ʺ");
    let step3 = Replace(step2, "&lt;", "<");
    let step4 = Replace(step3, "&gt;", ">");
    return Replace(step4, "&amp;", "&");
}

fn UZRAW(value: u8[:]) -> u8[>..] {
    let step1 = Replace(value, "&apos;", "'");
    let step2 = Replace(step1, "&quot;", "\"");
    let step3 = Replace(step2, "&lt;", "<");
    let step4 = Replace(step3, "&gt;", ">");
    return Replace(step4, "&amp;", "&");
}

fn EncodeCB63(id: u64, min_length: i64) -> u8[>..] {
    let alphabet = cb63_alphabet();
    var remaining = id;
    var result: u8[>..] = [];
    while remaining > 0 {
        result.push(alphabet[(remaining % 64) as! i64]);
        remaining /= 64;
    }
    var minimum = min_length;
    if minimum < 1 { minimum = 1; }
    while result.len < minimum { result.push(alphabet[0]); }
    var left = 0;
    var right = result.len - 1;
    while left < right {
        let byte = result[left];
        result[left] = result[right];
        result[right] = byte;
        left += 1;
        right -= 1;
    }
    return result;
}

// EncodeCB63Int64 matches Go's signed CB63 encoding; negative input encodes as zero.
fn EncodeCB63Int64(id: i64, min_length: i64) -> u8[>..] {
    if id < 0 { return EncodeCB63(0, min_length); }
    return EncodeCB63(id as! u64, min_length);
}

fn DecodeCB63(value: u8[:]) -> u64, bool {
    let alphabet = cb63_alphabet();
    var result: u64 = 0;
    for byte in value {
        var digit = -1;
        for index in alphabet.len {
            if alphabet[index] == byte { digit = index; }
        }
        if digit < 0 { return 0, false; }
        result = result * 64 + (digit as! u64);
    }
    return result, true;
}

// DecodeCB63Int64 returns the same two's-complement result as Go's int64 specialization.
fn DecodeCB63Int64(value: u8[:]) -> i64, bool {
    let result, ok = DecodeCB63(value);
    return result as! i64, ok;
}

fn RandomCB63(count: i64) -> u8[>..] {
    var chunks = max(count, 1);
    var result: u8[>..] = [];
    for _ in chunks { result.append(EncodeCB63(random_seed(), MaxStrLenCB63)); }
    return result;
}

// CB63Generator provides the monotonic suffix used by Go's multi-chunk
// RandomCB63. Callers serialize access to one initialized instance to preserve
// one process-wide sequence without package-global mutable state.
struct CB63Generator {
    counter: i64 = 0,
}

// InitCB63Generator seeds the counter from the current nanosecond clock.
fn InitCB63Generator(generator: CB63Generator&) {
    generator.counter = time_ns();
}

// InitCB63Generator accepts an explicit positive seed for deterministic
// callers and tests.
fn InitCB63Generator(generator: CB63Generator&, initial_counter: i64) {
    generator.counter = max(initial_counter, 0);
}

// RandomCB63WithGenerator uses random chunks except for the final monotonic
// chunk when count differs from one, matching Go's uniqueness suffix rule.
// Concurrent calls on one generator need caller synchronization.
fn RandomCB63WithGenerator(generator: CB63Generator&, count: i64) -> u8[>..] {
    if count == 1 { return RandomCB63(1); }
    var chunks = max(count, 1);
    var result: u8[>..] = [];
    for _ in chunks - 1 { result.append(EncodeCB63(random_seed(), MaxStrLenCB63)); }
    if generator.counter == 9223372036854775807 {
        generator.counter = -9223372036854775808;
    } else {
        generator.counter += 1;
    }
    result.append(EncodeCB63Int64(generator.counter, MaxStrLenCB63));
    return result;
}

fn cb63_alphabet() -> u8[:] {
    return "-0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ_abcdefghijklmnopqrstuvwxyz";
}
