import std;
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import L from "../L";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import S from "../S";
import X from "../X";

fn any_json_pretty_float32(value: f32) -> X::Any {
    return X::AnyFloat32(value);
}

fn any_json_pretty_fixture_value(name: const u8[:]) -> X::Any {
    if name == "null" { return X::AnyNull(); }
    if name == "bool" { return X::AnyBool(true); }
    if name == "int" { return X::AnyInt(-7); }
    if name == "float" { return X::AnyFloat(12.5); }
    if name == "float-small" { return X::AnyFloat(0.0000001); }
    if name == "float-large" { return X::AnyFloat(1.0e21); }
    if name == "float-integral" { return X::AnyFloat(1000.0); }
    if name == "float-negative-zero" { return X::AnyFloat(-0.0); }
    if name == "float-small-boundary" { return X::AnyFloat(1e-6); }
    if name == "float-small-exponent" { return X::AnyFloat(1e-7); }
    if name == "float-large-fixed" { return X::AnyFloat(1e20); }
    if name == "float32-decimal" { return any_json_pretty_float32(0.1); }
    if name == "float32-small-cutoff" { return any_json_pretty_float32(1e-6); }
    if name == "float32-large-cutoff" { return any_json_pretty_float32(1e21); }
    if name == "float32-negative-zero" { return any_json_pretty_float32(-0.0); }
    if name == "float32-large-fixed" { return any_json_pretty_float32(1e20); }
    if name == "float32-small-exponent" { return any_json_pretty_float32(1e-7); }
    if name == "float32-maximum" { return any_json_pretty_float32(3.4028234663852886e38); }
    if name == "uint" { return X::AnyUInt(0xFFFFFFFFFFFFFFFF); }
    if name == "html-string" { return X::AnyString("<tag>&\xE2\x80\xA8>"); }
    if name == "escaped-string" { return X::AnyString("quote\" slash\\ tab\t nul\x00"); }
    if name == "invalid-utf8" { return X::AnyString("\xFFx"); }
    if name == "binary" { return X::AnyBinary("\x00\xFFA"); }
    if name == "empty-array" || name == "empty-map" || name == "array" || name == "nested" {
        let source: const u8[:] = if name == "empty-array" { "[]" }
            else if name == "empty-map" { "{}" }
            else if name == "array" { "[1,\"two\",null]" }
            else { "{\"z\":[true,3.5],\"a\":{\"b\":\"value\"}}" };
        let value, valid = X::AnyFromJson(source);
        assert(valid);
        return value;
    }
    if name == "integer-map" {
        var builder = X::AnyMapBegin();
        let seven_key = X::AnyInt(7);
        let seven_value = X::AnyString("seven");
        let negative_key = X::AnyInt(-2);
        let negative_value = X::AnyString("negative");
        assert(X::AnyMapAppend(builder, seven_key, seven_value));
        assert(X::AnyMapAppend(builder, negative_key, negative_value));
        return X::AnyMapFinish(builder);
    }
    if name == "binary-key-map" {
        var builder = X::AnyMapBegin();
        let key = X::AnyBinary("bin");
        let value = X::AnyBool(true);
        assert(X::AnyMapAppend(builder, key, value));
        return X::AnyMapFinish(builder);
    }
    if name == "nested-float32" {
        var builder = X::AnyMapBegin();
        let key = X::AnyString("f");
        let value = any_json_pretty_float32(0.1);
        assert(X::AnyMapAppend(builder, key, value));
        return X::AnyMapFinish(builder);
    }
    assert(false);
    return X::AnyInvalid();
}

fn main() {
    let fixture = L::ReadFile("X/testdata/any_json_pretty_parity.tsv");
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
        let value = any_json_pretty_fixture_value(fields[0]);
        let actual_text, actual_valid = X::AnyToJsonPretty(value);
        if !actual_valid || actual_text != expected_text {
            print("pretty JSON fixture ", fields[0], " actual=", actual_text, " expected=", expected_text);
            assert(false);
        }
        case_count++;
    }
    assert(case_count == 30);

    let extension = X::AnyExtension(2, "opaque");
    let _, extension_ok = X::AnyToJsonPretty(extension);
    assert(!extension_ok);
    let nonfinite, nonfinite_ok = X::AnyFromMsgp("\xCB\x7F\xF0\x00\x00\x00\x00\x00\x00");
    assert(nonfinite_ok);
    let _, nonfinite_json_ok = X::AnyToJsonPretty(nonfinite);
    assert(!nonfinite_json_ok);

    var unsupported_key_map = X::AnyMapBegin();
    let bool_key = X::AnyBool(true);
    let bool_value = X::AnyString("value");
    assert(X::AnyMapAppend(unsupported_key_map, bool_key, bool_value));
    let unsupported_key_value = X::AnyMapFinish(unsupported_key_map);
    let _, unsupported_key_ok = X::AnyToJsonPretty(unsupported_key_value);
    assert(!unsupported_key_ok);

    var string_map = dictionary<const u8[:], i64> {};
    string_map.insert("z", 2);
    string_map.insert("a", 1);
    assert(X::ToJsonPretty(string_map) == "{\n  \"a\": 1,\n  \"z\": 2\n}");

    var signed_i8_map = dictionary<i8, const u8[:]> {};
    signed_i8_map.insert(-2, "negative");
    assert(X::ToJsonPretty(signed_i8_map) == "{\n  \"-2\": \"negative\"\n}");

    var signed_i16_map = dictionary<i16, bool> {};
    signed_i16_map.insert(3, true);
    assert(X::ToJsonPretty(signed_i16_map) == "{\n  \"3\": true\n}");

    var signed_i32_map = dictionary<i32, f32> {};
    signed_i32_map.insert(2, 0.1);
    assert(X::ToJsonPretty(signed_i32_map) == "{\n  \"2\": 0.1\n}");

    var signed_i64_map = dictionary<i64, i64> {};
    signed_i64_map.insert(2, 2);
    signed_i64_map.insert(10, 10);
    assert(X::ToJsonPretty(signed_i64_map) == "{\n  \"10\": 10,\n  \"2\": 2\n}");

    var unsigned_u8_map = dictionary<u8, const u8[:]> {};
    unsigned_u8_map.insert(5, "five");
    assert(X::ToJsonPretty(unsigned_u8_map) == "{\n  \"5\": \"five\"\n}");

    var unsigned_u16_map = dictionary<u16, i32> {};
    unsigned_u16_map.insert(4, 4);
    assert(X::ToJsonPretty(unsigned_u16_map) == "{\n  \"4\": 4\n}");

    var unsigned_u32_map = dictionary<u32, const u8[:]> {};
    unsigned_u32_map.insert(0xFFFFFFFF, "max32");
    assert(X::ToJsonPretty(unsigned_u32_map) == "{\n  \"4294967295\": \"max32\"\n}");

    var unsigned_u64_map = dictionary<u64, const u8[:]> {};
    unsigned_u64_map.insert(0xFFFFFFFFFFFFFFFF, "max64");
    assert(X::ToJsonPretty(unsigned_u64_map) == "{\n  \"18446744073709551615\": \"max64\"\n}");

    var empty_map = dictionary<const u8[:], i64> {};
    assert(X::ToJsonPretty(empty_map) == "{}");

    var int8_values: i8[>..] = [-7, 2];
    assert(X::ToJsonPretty(int8_values[..]) == "[\n  -7,\n  2\n]");

    var int16_values: i16[>..] = [-256, 3];
    assert(X::ToJsonPretty(int16_values[..]) == "[\n  -256,\n  3\n]");

    var int32_values: i32[>..] = [-257, 4];
    assert(X::ToJsonPretty(int32_values[..]) == "[\n  -257,\n  4\n]");

    var int64_values: i64[>..] = [1, -2];
    assert(X::ToJsonPretty(int64_values[..]) == "[\n  1,\n  -2\n]");

    var uint16_values: u16[>..] = [256, 6];
    assert(X::ToJsonPretty(uint16_values[..]) == "[\n  256,\n  6\n]");

    var uint32_values: u32[>..] = [65536, 7];
    assert(X::ToJsonPretty(uint32_values[..]) == "[\n  65536,\n  7\n]");

    var uint64_values: u64[>..] = [0, 18446744073709551615];
    assert(X::ToJsonPretty(uint64_values[..]) == "[\n  0,\n  18446744073709551615\n]");

    var float32_values: f32[>..] = [0.1, 12.0, 1e-7, 1e20];
    assert(X::ToJsonPretty(float32_values[..]) == "[\n  0.1,\n  12,\n  1e-07,\n  100000000000000000000\n]");

    var float64_values: f64[>..] = [1.5, -2.25, 1e-7, 1e21];
    assert(X::ToJsonPretty(float64_values[..]) == "[\n  1.5,\n  -2.25,\n  1e-07,\n  1e+21\n]");

    var bool_values: bool[>..] = [true, false];
    assert(X::ToJsonPretty(bool_values[..]) == "[\n  true,\n  false\n]");

    var string_values: const u8[:][>..] = [];
    string_values.push("quote\"");
    string_values.push("line\n");
    string_values.push("<tag>&\xE2\x80\xA8");
    string_values.push("\xFF");
    let expected_strings = "[\n  \"quote\\\"\",\n  \"line\\n\",\n  \"\\u003ctag\\u003e\\u0026\\u2028\",\n  \"\\ufffd\"\n]";
    assert(X::ToJsonPretty(string_values[..]) == expected_strings);
    var string_list = A::StringListFrom(string_values[..]);
    assert(X::ToJsonPretty(string_list) == expected_strings);

    var empty_values: i64[>..] = [];
    assert(X::ToJsonPretty(empty_values[..]) == "[]");
    let nil_slice_value = X::AnyNull();
    let nil_slice_json, nil_slice_json_ok = X::ToJsonPretty(nil_slice_value);
    assert(nil_slice_json_ok && nil_slice_json == "null");

    var non_finite_float32_values: f32[>..] = [NAN];
    assert(X::ToJsonPretty(non_finite_float32_values[..]) == "[\n  NaN\n]");
    var positive_infinity_float32_values: f32[>..] = [INF];
    assert(X::ToJsonPretty(positive_infinity_float32_values[..]) == "[\n  +Inf\n]");
    var negative_infinity_float32_values: f32[>..] = [-INF];
    assert(X::ToJsonPretty(negative_infinity_float32_values[..]) == "[\n  -Inf\n]");
    var non_finite_float64_values: f64[>..] = [NAN];
    assert(X::ToJsonPretty(non_finite_float64_values[..]) == "");
    var positive_infinity_float64_values: f64[>..] = [INF];
    assert(X::ToJsonPretty(positive_infinity_float64_values[..]) == "");
    var negative_infinity_float64_values: f64[>..] = [-INF];
    assert(X::ToJsonPretty(negative_infinity_float64_values[..]) == "");

    assert(X::ToJsonPretty("hi") == "\"hi\"");
    let binary_value = X::AnyBinary("hi");
    let binary_pretty, binary_pretty_ok = X::ToJsonPretty(binary_value);
    assert(binary_pretty_ok && binary_pretty == "\"aGk=\"");
}
