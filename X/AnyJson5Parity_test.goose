import std;
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import L from "../L";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import S from "../S";
import X from "../X";

fn any_json5_fixture_value(name: const u8[:]) -> X::Any {
    if name == "null" { return X::AnyNull(); }
    if name == "bool" { return X::AnyBool(true); }
    if name == "int" { return X::AnyInt(-7); }
    if name == "uint" { return X::AnyUInt(0xFFFFFFFFFFFFFFFF); }
    if name == "float" { return X::AnyFloat(12.5); }
    if name == "large-float" { return X::AnyFloat(1.0e20); }
    if name == "integral-float" { return X::AnyFloat(1000.0); }
    if name == "negative-zero-float" { return X::AnyFloat(-0.0); }
    if name == "small-float" { return X::AnyFloat(1e-7); }
    if name == "float32-decimal" { return X::AnyFloat32(0.1); }
    if name == "nan" {
        let value, valid = X::AnyFromMsgp("\xCB\x7F\xF8\x00\x00\x00\x00\x00\x00");
        assert(valid);
        return value;
    }
    if name == "positive-infinity" {
        let value, valid = X::AnyFromMsgp("\xCB\x7F\xF0\x00\x00\x00\x00\x00\x00");
        assert(valid);
        return value;
    }
    if name == "negative-infinity" {
        let value, valid = X::AnyFromMsgp("\xCB\xFF\xF0\x00\x00\x00\x00\x00\x00");
        assert(valid);
        return value;
    }
    if name == "string" { return X::AnyString("quote\" slash\\ line\n"); }
    if name == "binary" { return X::AnyBinary("bytes"); }
    if name == "timestamp" {
        return X::AnyTimestamp(X::Timestamp { UnixSeconds: 1709258584, Nanoseconds: 123456789 });
    }
    if name == "empty-array" || name == "empty-map" || name == "array" || name == "string-map" || name == "nested-string-map" || name == "html-map" {
        let source: const u8[:] = if name == "empty-array" { "[]" }
            else if name == "empty-map" { "{}" }
            else if name == "array" { "[1,\"two\",null]" }
            else if name == "string-map" { "{\"z\":true,\"a\":\"value\"}" }
            else if name == "nested-string-map" { "{\"z\":[null,\"x\"],\"a\":true}" }
            else { "{\"<x>&\":\"<y>\"}" };
        let value, valid = X::AnyFromJson(source);
        assert(valid);
        return value;
    }
    if name == "integer-map" {
        var builder = X::AnyMapBegin();
        let key = X::AnyInt(7);
        let value = X::AnyString("seven");
        assert(X::AnyMapAppend(builder, key, value));
        return X::AnyMapFinish(builder);
    }
    if name == "uint-key-map" {
        var builder = X::AnyMapBegin();
        let key = X::AnyUInt(8);
        let value = X::AnyString("eight");
        assert(X::AnyMapAppend(builder, key, value));
        return X::AnyMapFinish(builder);
    }
    if name == "integer-map-array" {
        var builder = X::AnyMapBegin();
        let key = X::AnyInt(1);
        let value, valid = X::AnyFromJson("[null,\"x\"]");
        assert(valid && X::AnyMapAppend(builder, key, value));
        return X::AnyMapFinish(builder);
    }
    if name == "nested-integer-map" {
        var inner_builder = X::AnyMapBegin();
        let inner_key = X::AnyInt(2);
        let inner_value = X::AnyString("x");
        assert(X::AnyMapAppend(inner_builder, inner_key, inner_value));
        let inner = X::AnyMapFinish(inner_builder);
        var outer_builder = X::AnyMapBegin();
        let outer_key = X::AnyInt(1);
        assert(X::AnyMapAppend(outer_builder, outer_key, inner));
        return X::AnyMapFinish(outer_builder);
    }
    if name == "integer-map-float" {
        var builder = X::AnyMapBegin();
        let key = X::AnyInt(7);
        let value = X::AnyFloat(-0.0);
        assert(X::AnyMapAppend(builder, key, value));
        return X::AnyMapFinish(builder);
    }
    if name == "nested-integer-map-float" {
        var inner_builder = X::AnyMapBegin();
        let inner_key = X::AnyInt(2);
        let inner_value = X::AnyFloat(1e-7);
        assert(X::AnyMapAppend(inner_builder, inner_key, inner_value));
        let inner = X::AnyMapFinish(inner_builder);
        var outer_builder = X::AnyMapBegin();
        let outer_key = X::AnyInt(1);
        assert(X::AnyMapAppend(outer_builder, outer_key, inner));
        return X::AnyMapFinish(outer_builder);
    }
    if name == "string-map-float" {
        let value, valid = X::AnyFromJson("{\"number\":1e20}");
        assert(valid);
        return value;
    }
    assert(false);
    return X::AnyInvalid();
}

fn main() {
    let fixture = L::ReadFile("X/testdata/any_json5_parity.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var case_count = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "\t");
        assert(fields.len == 2);
        let expected_value, expected_valid = X::AnyFromJson(fields[1]);
        assert(expected_valid);
        let expected_text, expected_text_valid = X::AnyAsString(expected_value);
        assert(expected_text_valid);
        let value = any_json5_fixture_value(fields[0]);
        let actual_text, actual_valid = X::AnyToJson5(value);
        if !actual_valid || actual_text != expected_text {
            print("JSON5 fixture ", fields[0], " actual=", actual_text, " expected=", expected_text);
            assert(false);
        }
        case_count++;
    }
    assert(case_count == 29);

    var signed_map_builder = X::AnyMapBegin();
    let signed_value = X::AnyString("seven");
    assert(X::AnyMapAppendInt(signed_map_builder, 7, signed_value));
    let signed_map = X::AnyMapFinish(signed_map_builder);
    let signed_json5, signed_json5_valid = X::AnyToJson5(signed_map);
    assert(signed_json5_valid && signed_json5 == "{7:\"seven\"}");

    var unsigned_map_builder = X::AnyMapBegin();
    assert(X::AnyMapAppendUInt(unsigned_map_builder, 7, signed_value));
    let unsigned_map = X::AnyMapFinish(unsigned_map_builder);
    let unsigned_json5, unsigned_json5_valid = X::AnyToJson5(unsigned_map);
    assert(unsigned_json5_valid && unsigned_json5 == "{\"7\":\"seven\"}");

    let extension = X::AnyExtension(2, "opaque");
    let _, extension_ok = X::AnyToJson5(extension);
    assert(!extension_ok);

    var mixed_map_builder = X::AnyMapBegin();
    let integer_key = X::AnyInt(1);
    let string_key = X::AnyString("a");
    let value = X::AnyBool(true);
    assert(X::AnyMapAppend(mixed_map_builder, integer_key, value));
    assert(X::AnyMapAppend(mixed_map_builder, string_key, value));
    let mixed_map = X::AnyMapFinish(mixed_map_builder);
    let _, mixed_map_ok = X::AnyToJson5(mixed_map);
    assert(!mixed_map_ok);

    var unsupported_key_builder = X::AnyMapBegin();
    let bool_key = X::AnyBool(true);
    assert(X::AnyMapAppend(unsupported_key_builder, bool_key, value));
    let unsupported_key_map = X::AnyMapFinish(unsupported_key_builder);
    let _, unsupported_key_ok = X::AnyToJson5(unsupported_key_map);
    assert(!unsupported_key_ok);

    var integer_bool_map = dictionary<i64, bool> {};
    integer_bool_map.insert(7, true);
    let integer_bool_json5, integer_bool_ok = X::ToJson5(integer_bool_map);
    assert(integer_bool_ok && integer_bool_json5 == "{7:true}");

    var string_int_map = dictionary<const u8[:], i64> {};
    string_int_map.insert("identifier", 7);
    let string_int_json5, string_int_ok = X::ToJson5(string_int_map);
    assert(string_int_ok && string_int_json5 == "{'identifier':7}");

    var integer_int_map = dictionary<i64, i64> {};
    integer_int_map.insert(2, 2);
    integer_int_map.insert(10, 10);
    let integer_int_json5, integer_int_ok = X::ToJson5(integer_int_map);
    assert(integer_int_ok && integer_int_json5 == "{\"10\":10,\"2\":2}");

    var integer_string_map = dictionary<i64, const u8[:]> {};
    integer_string_map.insert(7, "seven");
    let integer_string_json5, integer_string_ok = X::ToJson5(integer_string_map);
    assert(integer_string_ok && integer_string_json5 == "{\"7\":\"seven\"}");

    var string_string_map = dictionary<const u8[:], const u8[:]> {};
    string_string_map.insert("z", "last");
    string_string_map.insert("a", "first");
    let string_string_json5, string_string_ok = X::ToJson5(string_string_map);
    assert(string_string_ok && string_string_json5 == "{\"a\":\"first\",\"z\":\"last\"}");

    var string_bool_map = dictionary<const u8[:], bool> {};
    string_bool_map.insert("enabled", true);
    let string_bool_json5, string_bool_ok = X::ToJson5(string_bool_map);
    assert(string_bool_ok && string_bool_json5 == "{\"enabled\":true}");

    var string_float_map = dictionary<const u8[:], f64> {};
    string_float_map.insert("rate", 1.5);
    let string_float_json5, string_float_ok = X::ToJson5(string_float_map);
    assert(string_float_ok && string_float_json5 == "{\"rate\":1.5}");

    var integer_float32_map = dictionary<i64, f32> {};
    integer_float32_map.insert(7, 0.1);
    let integer_float32_json5, integer_float32_ok = X::ToJson5(integer_float32_map);
    assert(integer_float32_ok && integer_float32_json5 == "{\"7\":0.1}");

    var unsigned_string_map = dictionary<u64, const u8[:]> {};
    unsigned_string_map.insert(0xFFFFFFFFFFFFFFFF, "max");
    let unsigned_string_json5, unsigned_string_ok = X::ToJson5(unsigned_string_map);
    assert(unsigned_string_ok && unsigned_string_json5 == "{\"18446744073709551615\":\"max\"}");

    var string_int8_map = dictionary<const u8[:], i8> {};
    string_int8_map.insert("small", -8);
    let string_int8_json5, string_int8_ok = X::ToJson5(string_int8_map);
    assert(string_int8_ok && string_int8_json5 == "{\"small\":-8}");

    let signed_byte: i8 = -8;
    assert(X::ToJson5(signed_byte) == "-8");
    let signed_short: i16 = -16;
    assert(X::ToJson5(signed_short) == "-16");
    let signed_i32: i32 = -32;
    assert(X::ToJson5(signed_i32) == "-32");

    var signed_i32_key_map = dictionary<i32, bool> {};
    signed_i32_key_map.insert(2, true);
    let signed_i32_key_json5, signed_i32_key_ok = X::ToJson5(signed_i32_key_map);
    assert(signed_i32_key_ok && signed_i32_key_json5 == "{\"2\":true}");

    var unsigned_u8_key_map = dictionary<u8, const u8[:]> {};
    unsigned_u8_key_map.insert(5, "five");
    let unsigned_u8_key_json5, unsigned_u8_key_ok = X::ToJson5(unsigned_u8_key_map);
    assert(unsigned_u8_key_ok && unsigned_u8_key_json5 == "{\"5\":\"five\"}");

    var signed_i8_key_map = dictionary<i8, bool> {};
    signed_i8_key_map.insert(-2, true);
    let signed_i8_key_json5, signed_i8_key_ok = X::ToJson5(signed_i8_key_map);
    assert(signed_i8_key_ok && signed_i8_key_json5 == "{\"-2\":true}");

    var signed_i16_key_map = dictionary<i16, const u8[:]> {};
    signed_i16_key_map.insert(3, "short");
    let signed_i16_key_json5, signed_i16_key_ok = X::ToJson5(signed_i16_key_map);
    assert(signed_i16_key_ok && signed_i16_key_json5 == "{\"3\":\"short\"}");

    var unsigned_u16_key_map = dictionary<u16, i32> {};
    unsigned_u16_key_map.insert(4, 4);
    let unsigned_u16_key_json5, unsigned_u16_key_ok = X::ToJson5(unsigned_u16_key_map);
    assert(unsigned_u16_key_ok && unsigned_u16_key_json5 == "{\"4\":4}");

    var unsigned_u32_key_map = dictionary<u32, const u8[:]> {};
    unsigned_u32_key_map.insert(0xFFFFFFFF, "max32");
    let unsigned_u32_key_json5, unsigned_u32_key_ok = X::ToJson5(unsigned_u32_key_map);
    assert(unsigned_u32_key_ok && unsigned_u32_key_json5 == "{\"4294967295\":\"max32\"}");

    var int8_values: i8[>..] = [-7, 2];
    let int8_values_json5, int8_values_ok = X::ToJson5(int8_values[..]);
    assert(int8_values_ok && int8_values_json5 == "[-7,2]");

    var int16_values: i16[>..] = [-256, 3];
    let int16_values_json5, int16_values_ok = X::ToJson5(int16_values[..]);
    assert(int16_values_ok && int16_values_json5 == "[-256,3]");

    var int32_values: i32[>..] = [-257, 4];
    let int32_values_json5, int32_values_ok = X::ToJson5(int32_values[..]);
    assert(int32_values_ok && int32_values_json5 == "[-257,4]");

    var integer_values: i64[>..] = [1, -2];
    let integer_values_json5, integer_values_ok = X::ToJson5(integer_values[..]);
    assert(integer_values_ok && integer_values_json5 == "[1,-2]");

    var uint16_values: u16[>..] = [256, 6];
    let uint16_values_json5, uint16_values_ok = X::ToJson5(uint16_values[..]);
    assert(uint16_values_ok && uint16_values_json5 == "[256,6]");

    var uint32_values: u32[>..] = [65536, 7];
    let uint32_values_json5, uint32_values_ok = X::ToJson5(uint32_values[..]);
    assert(uint32_values_ok && uint32_values_json5 == "[65536,7]");

    var unsigned_values: u64[>..] = [0, 18446744073709551615];
    let unsigned_values_json5, unsigned_values_ok = X::ToJson5(unsigned_values[..]);
    assert(unsigned_values_ok && unsigned_values_json5 == "[0,18446744073709551615]");

    var float_values: f64[>..] = [1.5, -2.25];
    let float_values_json5, float_values_ok = X::ToJson5(float_values[..]);
    assert(float_values_ok && float_values_json5 == "[1.5,-2.25]");
    var float32_values: f32[>..] = [0.1, 12.0];
    let float32_values_json5, float32_values_ok = X::ToJson5(float32_values[..]);
    assert(float32_values_ok && float32_values_json5 == "[0.1,12]");
    var non_finite_float32_values: f32[>..] = [NAN];
    let non_finite_float32_json5, non_finite_float32_values_ok = X::ToJson5(non_finite_float32_values[..]);
    assert(non_finite_float32_values_ok && non_finite_float32_json5 == "[NaN]");
    var non_finite_values: f64[>..] = [NAN];
    let _, non_finite_values_ok = X::ToJson5(non_finite_values[..]);
    assert(!non_finite_values_ok);

    var bool_values: bool[>..] = [true, false];
    let bool_values_json5, bool_values_ok = X::ToJson5(bool_values[..]);
    assert(bool_values_ok && bool_values_json5 == "[true,false]");

    var string_values: const u8[:][>..] = [];
    string_values.push("quote\"");
    string_values.push("line\n");
    let string_values_json5, string_values_ok = X::ToJson5(string_values[..]);
    assert(string_values_ok && string_values_json5 == "[\"quote\\\"\",\"line\\n\"]");
    var string_list = A::StringListFrom(string_values[..]);
    let string_list_json5, string_list_ok = X::ToJson5(string_list);
    assert(string_list_ok && string_list_json5 == "[\"quote\\\"\",\"line\\n\"]");

    var empty_values: i64[>..] = [];
    let empty_values_json5, empty_values_ok = X::ToJson5(empty_values[..]);
    assert(empty_values_ok && empty_values_json5 == "[]");

    var byte_values: u8[>..] = [0x68, 0x69];
    assert(X::ToJson5(byte_values[..]) == "\"hi\"");
}
