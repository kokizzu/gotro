import std;
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import L from "../L";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import S from "../S";
import X from "../X";

fn any_json_fixture_value(name: const u8[:]) -> X::Any {
    if name == "null" { return X::AnyNull(); }
    if name == "bool" { return X::AnyBool(true); }
    if name == "int" { return X::AnyInt(-7); }
    if name == "uint" { return X::AnyUInt(0xFFFFFFFFFFFFFFFF); }
    if name == "float" { return X::AnyFloat(12.5); }
    if name == "float32" { return X::AnyFloat32(0.1); }
    if name == "string" { return X::AnyString("quote\" slash\\ line\n"); }
    if name == "binary" { return X::AnyBinary("bytes"); }
    if name == "invalid-utf8" { return X::AnyString("\xFF"); }
    if name == "unicode-separators" { return X::AnyString("\xE2\x80\xA8\xE2\x80\xA9"); }
    if name == "empty-array" || name == "empty-map" || name == "array" || name == "string-map" || name == "nested-string-map" || name == "html-map" {
        let source: const u8[:] = if name == "empty-array" { "[]" }
            else if name == "empty-map" { "{}" }
            else if name == "array" { "[1,\"two\",null]" }
            else if name == "string-map" { "{\"z\":true,\"a\":\"value\"}" }
            else if name == "nested-string-map" { "{\"z\":{\"b\":2,\"a\":1},\"a\":[null,\"x\"]}" }
            else { "{\"<x>&\":\"<y>\"}" };
        let value, valid = X::AnyFromJson(source);
        assert(valid);
        return value;
    }
    if name == "integer-map" {
        var builder = X::AnyMapBegin();
        let value = X::AnyString("seven");
        assert(X::AnyMapAppendInt(builder, 7, value));
        return X::AnyMapFinish(builder);
    }
    if name == "integer-key-order" {
        var builder = X::AnyMapBegin();
        let two = X::AnyString("two");
        let ten = X::AnyString("ten");
        assert(X::AnyMapAppendInt(builder, 2, two));
        assert(X::AnyMapAppendInt(builder, 10, ten));
        return X::AnyMapFinish(builder);
    }
    if name == "uint-key-map" {
        var builder = X::AnyMapBegin();
        let value = X::AnyString("eight");
        assert(X::AnyMapAppendUInt(builder, 8, value));
        return X::AnyMapFinish(builder);
    }
    if name == "nested-integer-map" {
        var inner_builder = X::AnyMapBegin();
        let inner_value = X::AnyString("two");
        assert(X::AnyMapAppendInt(inner_builder, 2, inner_value));
        let inner = X::AnyMapFinish(inner_builder);
        var outer_builder = X::AnyMapBegin();
        let key = X::AnyString("x");
        assert(X::AnyMapAppend(outer_builder, key, inner));
        return X::AnyMapFinish(outer_builder);
    }
    assert(false);
    return X::AnyInvalid();
}

fn main() {
    let fixture = L::ReadFile("X/testdata/any_json_parity.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var case_count = 0;
    var failed_cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "\t");
        assert(fields.len == 2);
        let expected_value, expected_valid = X::AnyFromJson(fields[1]);
        assert(expected_valid);
        let expected_text, expected_text_valid = X::AnyAsString(expected_value);
        assert(expected_text_valid);
        let value = any_json_fixture_value(fields[0]);
        let actual_text, actual_valid = X::AnyToJson(value);
        if !actual_valid || actual_text != expected_text {
            print("JSON fixture ", fields[0], " actual=", actual_text, " expected=", expected_text);
            failed_cases++;
        }
        case_count++;
    }
    assert(case_count == 20);
    assert(failed_cases == 0);

    var integer_bool_map = dictionary<i64, bool> {};
    integer_bool_map.insert(7, true);
    assert(X::ToJson(integer_bool_map) == "{\"7\":true}");

    var string_int_map = dictionary<const u8[:], i64> {};
    string_int_map.insert("identifier", 7);
    assert(X::ToJson(string_int_map) == "{\"identifier\":7}");

    var integer_int_map = dictionary<i64, i64> {};
    integer_int_map.insert(2, 2);
    integer_int_map.insert(10, 10);
    assert(X::ToJson(integer_int_map) == "{\"10\":10,\"2\":2}");

    var integer_string_map = dictionary<i64, const u8[:]> {};
    integer_string_map.insert(7, "seven");
    assert(X::ToJson(integer_string_map) == "{\"7\":\"seven\"}");

    var string_string_map = dictionary<const u8[:], const u8[:]> {};
    string_string_map.insert("z", "last");
    string_string_map.insert("a", "first");
    assert(X::ToJson(string_string_map) == "{\"a\":\"first\",\"z\":\"last\"}");

    var string_bool_map = dictionary<const u8[:], bool> {};
    string_bool_map.insert("enabled", true);
    assert(X::ToJson(string_bool_map) == "{\"enabled\":true}");

    var string_float_map = dictionary<const u8[:], f64> {};
    string_float_map.insert("rate", 1.5);
    assert(X::ToJson(string_float_map) == "{\"rate\":1.5}");

    var integer_float32_map = dictionary<i64, f32> {};
    integer_float32_map.insert(7, 0.1);
    assert(X::ToJson(integer_float32_map) == "{\"7\":0.1}");

    var unsigned_string_map = dictionary<u64, const u8[:]> {};
    unsigned_string_map.insert(0xFFFFFFFFFFFFFFFF, "max");
    assert(X::ToJson(unsigned_string_map) == "{\"18446744073709551615\":\"max\"}");

    var string_int8_map = dictionary<const u8[:], i8> {};
    string_int8_map.insert("small", -8);
    assert(X::ToJson(string_int8_map) == "{\"small\":-8}");

    let signed_byte: i8 = -8;
    assert(X::ToJson(signed_byte) == "-8");
    let signed_short: i16 = -16;
    assert(X::ToJson(signed_short) == "-16");
    let signed_i32: i32 = -32;
    assert(X::ToJson(signed_i32) == "-32");

    var signed_i32_key_map = dictionary<i32, bool> {};
    signed_i32_key_map.insert(2, true);
    assert(X::ToJson(signed_i32_key_map) == "{\"2\":true}");

    var unsigned_u8_key_map = dictionary<u8, const u8[:]> {};
    unsigned_u8_key_map.insert(5, "five");
    assert(X::ToJson(unsigned_u8_key_map) == "{\"5\":\"five\"}");

    var signed_i8_key_map = dictionary<i8, bool> {};
    signed_i8_key_map.insert(-2, true);
    assert(X::ToJson(signed_i8_key_map) == "{\"-2\":true}");

    var signed_i16_key_map = dictionary<i16, const u8[:]> {};
    signed_i16_key_map.insert(3, "short");
    assert(X::ToJson(signed_i16_key_map) == "{\"3\":\"short\"}");

    var unsigned_u16_key_map = dictionary<u16, i32> {};
    unsigned_u16_key_map.insert(4, 4);
    assert(X::ToJson(unsigned_u16_key_map) == "{\"4\":4}");

    var unsigned_u32_key_map = dictionary<u32, const u8[:]> {};
    unsigned_u32_key_map.insert(0xFFFFFFFF, "max32");
    assert(X::ToJson(unsigned_u32_key_map) == "{\"4294967295\":\"max32\"}");

    var int8_values: i8[>..] = [-7, 2];
    assert(X::ToJson(int8_values[..]) == "[-7,2]");

    var int16_values: i16[>..] = [-256, 3];
    assert(X::ToJson(int16_values[..]) == "[-256,3]");

    var int32_values: i32[>..] = [-257, 4];
    assert(X::ToJson(int32_values[..]) == "[-257,4]");

    var int64_values: i64[>..] = [1, -2];
    assert(X::ToJson(int64_values[..]) == "[1,-2]");

    var uint16_values: u16[>..] = [256, 6];
    assert(X::ToJson(uint16_values[..]) == "[256,6]");

    var uint32_values: u32[>..] = [65536, 7];
    assert(X::ToJson(uint32_values[..]) == "[65536,7]");

    var uint64_values: u64[>..] = [0, 18446744073709551615];
    assert(X::ToJson(uint64_values[..]) == "[0,18446744073709551615]");

    var float32_values: f32[>..] = [0.1, 12.0];
    assert(X::ToJson(float32_values[..]) == "[0.1,12]");
    var non_finite_float32_values: f32[>..] = [NAN];
    assert(X::ToJson(non_finite_float32_values[..]) == "[NaN]");

    var float64_values: f64[>..] = [1.5, -2.25];
    assert(X::ToJson(float64_values[..]) == "[1.5,-2.25]");
    var non_finite_float64_values: f64[>..] = [NAN];
    assert(X::ToJson(non_finite_float64_values[..]) == "");

    var bool_values: bool[>..] = [true, false];
    assert(X::ToJson(bool_values[..]) == "[true,false]");

    var string_values: const u8[:][>..] = [];
    string_values.push("quote\"");
    string_values.push("line\n");
    string_values.push("<tag>&\xE2\x80\xA8");
    string_values.push("\xFF");
    let expected_strings = "[\"quote\\\"\",\"line\\n\",\"\\u003ctag\\u003e\\u0026\\u2028\",\"\\ufffd\"]";
    assert(X::ToJson(string_values[..]) == expected_strings);
    var string_list = A::StringListFrom(string_values[..]);
    assert(X::ToJson(string_list) == expected_strings);

    var empty_values: i64[>..] = [];
    assert(X::ToJson(empty_values[..]) == "[]");

    let binary_value = X::AnyBinary("hi");
    assert(X::ToJson(binary_value) == "\"aGk=\"");
}
