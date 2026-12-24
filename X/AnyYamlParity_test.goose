import std;
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import L from "../L";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import S from "../S";
import X from "../X";

fn yaml_typed_slice_map<T>(values: const T[:]) -> u8[>..] {
    var typed_map = dictionary<const u8[:], const T[:]> {};
    typed_map.insert("values", values);
    return X::ToYaml(typed_map);
}

fn yaml_typed_fixed_array_map<T>(values: T[2]) -> u8[>..] {
    var typed_map = dictionary<const u8[:], T[2]> {};
    typed_map.insert("values", values);
    return X::ToYaml(typed_map);
}

fn yaml_typed_map_array_fixture_value(name: const u8[:]) -> u8[>..] {
    if name == "fixed-bool-array" {
        var fixed: bool[2] = [true, false];
        return yaml_typed_fixed_array_map(fixed);
    }
    if name == "bool-slice" {
        var values: bool[>..] = [];
        values.push(true);
        values.push(false);
        return yaml_typed_slice_map(values[..]);
    }
    if name == "int8-slice" {
        var values: i8[>..] = [];
        values.push(-7);
        values.push(2);
        return yaml_typed_slice_map(values[..]);
    }
    if name == "int16-slice" {
        var values: i16[>..] = [];
        values.push(-256);
        values.push(3);
        return yaml_typed_slice_map(values[..]);
    }
    if name == "int32-slice" {
        var values: i32[>..] = [];
        values.push(-257);
        values.push(4);
        return yaml_typed_slice_map(values[..]);
    }
    if name == "int64-empty-and-numbers" {
        var empty_values: i64[>..] = [];
        var values:       i64[>..] = [];
        values.push(2);
        values.push(10);
        var typed_map = dictionary<const u8[:], const i64[:]> {};
        typed_map.insert("empty", empty_values[..]);
        typed_map.insert("numbers", values[..]);
        return X::ToYaml(typed_map);
    }
    if name == "uint16-slice" {
        var values: u16[>..] = [];
        values.push(256);
        values.push(6);
        return yaml_typed_slice_map(values[..]);
    }
    if name == "uint32-slice" {
        var values: u32[>..] = [];
        values.push(65536);
        values.push(7);
        return yaml_typed_slice_map(values[..]);
    }
    if name == "uint64-slice" {
        var values: u64[>..] = [];
        values.push(18446744073709551615);
        values.push(8);
        return yaml_typed_slice_map(values[..]);
    }
    if name == "float32-slice" || name == "fixed-float32-array" {
        if name == "fixed-float32-array" {
            var fixed: f32[2] = [1.2, 12.0];
            return yaml_typed_fixed_array_map(fixed);
        }
        var values: f32[>..] = [];
        values.push(1.2);
        values.push(12.0);
        return yaml_typed_slice_map(values[..]);
    }
    if name == "float64-slice" || name == "fixed-float64-array" {
        if name == "fixed-float64-array" {
            var fixed: f64[2] = [1e-8, 12.5];
            return yaml_typed_fixed_array_map(fixed);
        }
        var values: f64[>..] = [];
        values.push(1e-8);
        values.push(12.5);
        return yaml_typed_slice_map(values[..]);
    }
    if name == "string-slice" || name == "fixed-string-array" {
        if name == "fixed-string-array" {
            var fixed: const u8[:][2] = ["alpha", "beta"];
            return yaml_typed_fixed_array_map(fixed);
        }
        var values: const u8[:][>..] = [];
        values.push("alpha");
        values.push("beta");
        return yaml_typed_slice_map(values[..]);
    }
    if name == "nested-int64-slice" {
        var first_row: i64[>..] = [];
        first_row.push(1);
        first_row.push(2);
        var second_row: i64[>..] = [];
        second_row.push(3);
        var values: const i64[:][>..] = [];
        values.push(first_row[..]);
        values.push(second_row[..]);
        return yaml_typed_slice_map(values[..]);
    }
    if name == "empty-string-slice" {
        var values: const u8[:][>..] = [];
        return yaml_typed_slice_map(values[..]);
    }
    if name == "nil-int64-slice" {
        var values: i64[>..] = [];
        return yaml_typed_slice_map(values[..]);
    }
    if name == "non-finite-float-slice" {
        var values: f64[>..] = [];
        values.push(X::ToF("-Inf"));
        values.push(X::ToF("NaN"));
        values.push(X::ToF("Inf"));
        return yaml_typed_slice_map(values[..]);
    }
    if name == "non-finite-float32-slice" {
        var values: f32[>..] = [];
        values.push(X::ToF("-Inf") as! f32);
        values.push(X::ToF("NaN") as! f32);
        values.push(X::ToF("Inf") as! f32);
        return yaml_typed_slice_map(values[..]);
    }
    if name == "fixed-int64-array" {
        var fixed: i64[2] = [2, 10];
        return yaml_typed_fixed_array_map(fixed);
    }
    assert(false);
    return [];
}

fn any_yaml_fixture_value(name: const u8[:]) -> X::Any {
    if name == "null" { return X::AnyNull(); }
    if name == "bool" { return X::AnyBool(true); }
    if name == "int" { return X::AnyInt(-7); }
    if name == "uint" { return X::AnyUInt(18446744073709551615); }
    if name == "float" { return X::AnyFloat(12.5); }
    if name == "float32" { return X::AnyFloat32(1.2); }
    if name == "float32-integral" { return X::AnyFloat32(12.0); }
    if name == "float32-array" {
        var builder = X::AnyArrayBegin();
        let first = X::AnyFloat32(1.2);
        let second = X::AnyFloat32(12.0);
        assert(X::AnyArrayAppend(builder, first));
        assert(X::AnyArrayAppend(builder, second));
        return X::AnyArrayFinish(builder);
    }
    if name == "float32-key-map" {
        var builder = X::AnyMapBegin();
        let key = X::AnyFloat32(1.2);
        let value = X::AnyString("float32");
        assert(X::AnyMapAppend(builder, key, value));
        return X::AnyMapFinish(builder);
    }
    if name == "float-nan-key-map" {
        var builder = X::AnyMapBegin();
        let key = X::AnyFloat(X::ToF("NaN"));
        let value = X::AnyString("nan");
        assert(X::AnyMapAppend(builder, key, value));
        return X::AnyMapFinish(builder);
    }
    if name == "plain-string" { return X::AnyString("hello"); }
    if name == "empty-string" { return X::AnyString(""); }
    if name == "keyword-string" { return X::AnyString("true"); }
    if name == "special-string" { return X::AnyString("hello: # quoted \"text\""); }
    if name == "float-integral" { return X::AnyFloat(12.0); }
    if name == "float-exponent" { return X::AnyFloat(1e20); }
    if name == "float-small" { return X::AnyFloat(1e-8); }
    if name == "yes-string" { return X::AnyString("yes"); }
    if name == "colon-string" { return X::AnyString("a:b"); }
    if name == "time-string" { return X::AnyString("12:34"); }
    if name == "hyphen-string" { return X::AnyString("-hello"); }
    if name == "exponent-string" { return X::AnyString("1e+20"); }
    if name == "tilde-string" { return X::AnyString("~"); }
    if name == "inf-string" { return X::AnyString(".inf"); }
    if name == "binary" { return X::AnyBinary("\x00\xFFA"); }
    if name == "empty-array" || name == "array" || name == "nested" ||
        name == "nested-array" || name == "nested-map" {
        let source: const u8[:] = if name == "empty-array" { "[]" }
            else if name == "array" { "[-3, true, \"two\"]" }
            else if name == "nested-array" { "[[1,2],[3,4]]" }
            else if name == "nested-map" { "{\"outer\":{\"value\":\"nested\"}}" }
            else { "{\"title\":\"demo\",\"items\":[\"alpha\",2,{\"name\":\"first\",\"active\":true}]}" };
        let value, valid = X::AnyFromJson(source);
        assert(valid);
        return value;
    }
    if name == "mixed-key-map" {
        var builder = X::AnyMapBegin();
        let negative_key = X::AnyInt(-2);
        let negative_value = X::AnyString("negative");
        let float_key = X::AnyFloat(1.5);
        let float_value = X::AnyString("half");
        let large_float_key = X::AnyFloat(1e20);
        let large_float_value = X::AnyString("huge");
        let unsigned_key = X::AnyUInt(7);
        let unsigned_value = X::AnyString("seven");
        let false_key = X::AnyBool(false);
        let false_value = X::AnyString("disabled");
        let string_value = X::AnyString("mixed");
        let true_key = X::AnyBool(true);
        let true_value = X::AnyString("enabled");
        assert(X::AnyMapAppend(builder, negative_key, negative_value));
        assert(X::AnyMapAppend(builder, float_key, float_value));
        assert(X::AnyMapAppend(builder, large_float_key, large_float_value));
        assert(X::AnyMapAppend(builder, unsigned_key, unsigned_value));
        assert(X::AnyMapAppend(builder, false_key, false_value));
        assert(X::AnyMapAppendString(builder, "name", string_value));
        assert(X::AnyMapAppend(builder, true_key, true_value));
        return X::AnyMapFinish(builder);
    }
    if name == "empty-map" {
        let value, valid = X::AnyFromJson("{}");
        assert(valid);
        return value;
    }
    assert(false);
    return X::AnyInvalid();
}

fn main() {
    let fixture = L::ReadFile("X/testdata/any_yaml_parity.tsv");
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
        let expected_yaml, expected_yaml_valid = X::AnyAsString(expected_value);
        assert(expected_yaml_valid);
        let value = any_yaml_fixture_value(fields[0]);
        let actual_yaml, actual_valid = X::AnyToYaml(value);
        if !actual_valid || actual_yaml != expected_yaml {
            print("YAML fixture ", fields[0], " actual=", actual_yaml, " expected=", expected_yaml);
            assert(false);
        }
        case_count++;
    }
    assert(case_count == 32);

    let signed8:    i8  = -7;
    let signed16:   i16 = -256;
    let signed32:   i32 = -257;
    let signed64:   i64 = -9223372036854775808;
    let unsigned8:  u8  = 255;
    let unsigned16: u16 = 256;
    let unsigned32: u32 = 65536;
    let max_uint64: u64 = 18446744073709551615;
    let scalar_bool_yaml = X::ToYaml(true);
    let scalar_i8_yaml = X::ToYaml(signed8);
    let scalar_i16_yaml = X::ToYaml(signed16);
    let scalar_i32_yaml = X::ToYaml(signed32);
    let scalar_i64_yaml = X::ToYaml(signed64);
    let scalar_u8_yaml = X::ToYaml(unsigned8);
    let scalar_u16_yaml = X::ToYaml(unsigned16);
    let scalar_u32_yaml = X::ToYaml(unsigned32);
    let scalar_u64_yaml = X::ToYaml(max_uint64);
    let scalar_float_yaml = X::ToYaml(12.5);
    let scalar_float32_yaml = X::ToYaml(1.2 as! f32);
    let scalar_string_yaml = X::ToYaml("hello");
    assert(scalar_bool_yaml == "true\n");
    assert(scalar_i8_yaml == "-7\n");
    assert(scalar_i16_yaml == "-256\n");
    assert(scalar_i32_yaml == "-257\n");
    assert(scalar_i64_yaml == "-9223372036854775808\n");
    assert(scalar_u8_yaml == "255\n");
    assert(scalar_u16_yaml == "256\n");
    assert(scalar_u32_yaml == "65536\n");
    assert(scalar_u64_yaml == "18446744073709551615\n");
    assert(scalar_float_yaml == "12.5\n");
    assert(scalar_float32_yaml == "1.2\n");
    assert(scalar_string_yaml == "hello\n");

    var bool_values: bool[>..] = [true, false];
    assert(X::ToYaml(bool_values[..]) == "- true\n- false\n");

    var int8_values: i8[>..] = [-7, 2];
    assert(X::ToYaml(int8_values[..]) == "- -7\n- 2\n");

    var int64_values: i64[>..] = [-7, 2];
    assert(X::ToYaml(int64_values[..]) == "- -7\n- 2\n");

    var uint64_values: u64[>..] = [0, 18446744073709551615];
    assert(X::ToYaml(uint64_values[..]) == "- 0\n- 18446744073709551615\n");

    var float32_values: f32[>..] = [1.2, 12.0];
    assert(X::ToYaml(float32_values[..]) == "- 1.2\n- 12.0\n");

    var float64_values: f64[>..] = [1e-8, 12.5];
    assert(X::ToYaml(float64_values[..]) == "- 1e-08\n- 12.5\n");

    var string_values: const u8[:][3] = ["alpha", "true", "a:b"];
    assert(X::ToYaml(string_values[..]) == "- alpha\n- \"true\"\n- a:b\n");

    var byte_string: const u8[:] = "true";
    assert(X::ToYaml(byte_string) == "\"true\"\n");

    var empty_values: i64[>..] = [];
    assert(X::ToYaml(empty_values[..]) == "[]\n");

    var nested_values: i64[2][2] = [[1, 2], [3, 4]];
    assert(X::ToYaml(nested_values[..]) == "- - 1\n  - 2\n- - 3\n  - 4\n");

    var first_row:     i64[>..]          = [1, 2];
    var second_row:    i64[>..]          = [3, 4];
    var nested_slices: const i64[:][>..] = [];
    nested_slices.push(first_row[..]);
    nested_slices.push(second_row[..]);
    assert(X::ToYaml(nested_slices[..]) == "- - 1\n  - 2\n- - 3\n  - 4\n");

    var binary_value = X::AnyBinary("\x00\xFFA");
    let binary_yaml, binary_valid = X::ToYaml(binary_value);
    assert(binary_valid && binary_yaml == "- 0\n- 255\n- 65\n");

    var packed_strings = A::StringListFrom(["alpha", "true", "a:b"]);
    let packed_yaml, packed_valid = X::ToYaml(packed_strings);
    assert(packed_valid && packed_yaml == "- alpha\n- \"true\"\n- a:b\n");

    var empty_packed_strings = A::NewStringList();
    let empty_packed_yaml, empty_packed_valid = X::ToYaml(empty_packed_strings);
    assert(empty_packed_valid && empty_packed_yaml == "[]\n");

    var string_map = dictionary<const u8[:], i64> {};
    string_map.insert("z", 2);
    string_map.insert("a", 1);
    assert(X::ToYaml(string_map) == "a: 1\nz: 2\n");

    let typed_array_fixture = L::ReadFile("X/testdata/any_yaml_typed_map_array_values.tsv");
    assert(typed_array_fixture.len > 0);
    let typed_array_lines = S::Split(typed_array_fixture, "\n");
    var typed_array_case_count = 0;
    for line_index in typed_array_lines.len {
        let line = typed_array_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "\t");
        assert(fields.len == 2);
        let expected_value, expected_valid = X::AnyFromJson(fields[1]);
        assert(expected_valid);
        let expected_yaml, expected_yaml_valid = X::AnyAsString(expected_value);
        assert(expected_yaml_valid);
        let actual_yaml = yaml_typed_map_array_fixture_value(fields[0]);
        if actual_yaml != expected_yaml {
            print("typed YAML map fixture ", fields[0], " actual=", actual_yaml, " expected=", expected_yaml);
            assert(false);
        }
        typed_array_case_count++;
    }
    assert(typed_array_case_count == 21);

    var boolean_key_map = dictionary<bool, const u8[:]> {};
    boolean_key_map.insert(true, "enabled");
    assert(X::ToYaml(boolean_key_map) == "\"true\": enabled\n");

    var boolean_keys_sorted = dictionary<bool, const u8[:]> {};
    boolean_keys_sorted.insert(true, "enabled");
    boolean_keys_sorted.insert(false, "disabled");
    assert(X::ToYaml(boolean_keys_sorted) == "\"false\": disabled\n\"true\": enabled\n");

    var float32_key_map = dictionary<f32, const u8[:]> {};
    float32_key_map.insert(1.5, "f32");
    assert(X::ToYaml(float32_key_map) == "\"1.5\": f32\n");

    var float32_integral_keys_sorted = dictionary<f32, const u8[:]> {};
    float32_integral_keys_sorted.insert(10.0, "ten");
    float32_integral_keys_sorted.insert(2.0, "two");
    let float32_integral_yaml = X::ToYaml(float32_integral_keys_sorted);
    if float32_integral_yaml != "\"10\": ten\n\"2\": two\n" {
        print("float32 integral key YAML=", float32_integral_yaml);
        assert(false);
    }

    var float64_decimal_key_map = dictionary<f64, const u8[:]> {};
    float64_decimal_key_map.insert(1.5, "f64");
    assert(X::ToYaml(float64_decimal_key_map) == "\"1.5\": f64\n");

    var float64_exponent_key_map = dictionary<f64, const u8[:]> {};
    float64_exponent_key_map.insert(1e20, "huge");
    assert(X::ToYaml(float64_exponent_key_map) == "1e+20: huge\n");

    var float64_keys_sorted = dictionary<f64, const u8[:]> {};
    float64_keys_sorted.insert(10.0, "ten");
    float64_keys_sorted.insert(2.0, "two");
    assert(X::ToYaml(float64_keys_sorted) == "\"10\": ten\n\"2\": two\n");

    var float32_nan_key = dictionary<f32, const u8[:]> {};
    float32_nan_key.insert(X::ToF("NaN") as! f32, "nan");
    assert(X::ToYaml(float32_nan_key) == "NaN: null\n");

    var float32_positive_infinity_key = dictionary<f32, const u8[:]> {};
    float32_positive_infinity_key.insert(X::ToF("Inf") as! f32, "positive");
    assert(X::ToYaml(float32_positive_infinity_key) == "+Inf: positive\n");

    var float32_negative_infinity_key = dictionary<f32, const u8[:]> {};
    float32_negative_infinity_key.insert(X::ToF("-Inf") as! f32, "negative");
    assert(X::ToYaml(float32_negative_infinity_key) == "-Inf: negative\n");

    var float64_nan_key = dictionary<f64, const u8[:]> {};
    float64_nan_key.insert(X::ToF("NaN"), "nan");
    assert(X::ToYaml(float64_nan_key) == "NaN: null\n");

    var float64_positive_infinity_key = dictionary<f64, const u8[:]> {};
    float64_positive_infinity_key.insert(X::ToF("Inf"), "positive");
    assert(X::ToYaml(float64_positive_infinity_key) == "+Inf: positive\n");

    var float64_negative_infinity_key = dictionary<f64, const u8[:]> {};
    float64_negative_infinity_key.insert(X::ToF("-Inf"), "negative");
    assert(X::ToYaml(float64_negative_infinity_key) == "-Inf: negative\n");

    var signed_i8_map = dictionary<i8, const u8[:]> {};
    signed_i8_map.insert(-2, "negative");
    assert(X::ToYaml(signed_i8_map) == "\"-2\": negative\n");

    var signed_i16_map = dictionary<i16, bool> {};
    signed_i16_map.insert(3, true);
    assert(X::ToYaml(signed_i16_map) == "\"3\": true\n");

    var signed_i32_map = dictionary<i32, f32> {};
    signed_i32_map.insert(2, 0.1);
    assert(X::ToYaml(signed_i32_map) == "\"2\": 0.1\n");

    var signed_i64_map = dictionary<i64, const u8[:]> {};
    signed_i64_map.insert(2, "two");
    signed_i64_map.insert(10, "ten");
    assert(X::ToYaml(signed_i64_map) == "\"10\": ten\n\"2\": two\n");

    var unsigned_u8_map = dictionary<u8, const u8[:]> {};
    unsigned_u8_map.insert(5, "five");
    assert(X::ToYaml(unsigned_u8_map) == "\"5\": five\n");

    var unsigned_u16_map = dictionary<u16, i32> {};
    unsigned_u16_map.insert(4, 4);
    assert(X::ToYaml(unsigned_u16_map) == "\"4\": 4\n");

    var unsigned_u32_map = dictionary<u32, const u8[:]> {};
    unsigned_u32_map.insert(0xFFFFFFFF, "max32");
    assert(X::ToYaml(unsigned_u32_map) == "\"4294967295\": max32\n");

    var unsigned_u64_map = dictionary<u64, const u8[:]> {};
    unsigned_u64_map.insert(0xFFFFFFFFFFFFFFFF, "max64");
    assert(X::ToYaml(unsigned_u64_map) == "\"18446744073709551615\": max64\n");

    var keyword_map = dictionary<const u8[:], bool> {};
    keyword_map.insert("true", true);
    assert(X::ToYaml(keyword_map) == "\"true\": true\n");

    var non_finite_map = dictionary<const u8[:], f64> {};
    non_finite_map.insert("negative", X::ToF("-Inf"));
    non_finite_map.insert("positive", X::ToF("Inf"));
    non_finite_map.insert("weird", X::ToF("NaN"));
    assert(X::ToYaml(non_finite_map) == "negative: -.inf\npositive: .inf\nweird: .nan\n");

    var empty_map = dictionary<const u8[:], i64> {};
    assert(X::ToYaml(empty_map) == "{}\n");

    let invalid = X::AnyInvalid();
    let _, invalid_ok = X::AnyToYaml(invalid);
    assert(!invalid_ok);
    let extension = X::AnyExtension(2, "opaque");
    let _, extension_ok = X::AnyToYaml(extension);
    assert(!extension_ok);
    var unsupported_key_builder = X::AnyMapBegin();
    let binary_key = X::AnyBinary("key");
    let map_value = X::AnyString("value");
    assert(X::AnyMapAppend(unsupported_key_builder, binary_key, map_value));
    let unsupported_key_map = X::AnyMapFinish(unsupported_key_builder);
    let _, unsupported_key_ok = X::AnyToYaml(unsupported_key_map);
    assert(!unsupported_key_ok);
    var null_key_builder = X::AnyMapBegin();
    let null_key = X::AnyNull();
    assert(X::AnyMapAppend(null_key_builder, null_key, map_value));
    let null_key_map = X::AnyMapFinish(null_key_builder);
    let _, null_key_ok = X::AnyToYaml(null_key_map);
    assert(!null_key_ok);
    let compound_key, compound_key_valid = X::AnyFromJson("[1,2]");
    assert(compound_key_valid);
    var compound_key_builder = X::AnyMapBegin();
    assert(X::AnyMapAppend(compound_key_builder, compound_key, map_value));
    let compound_key_map = X::AnyMapFinish(compound_key_builder);
    let _, compound_key_ok = X::AnyToYaml(compound_key_map);
    assert(!compound_key_ok);

    var packed_nil = A::X { .. };
    A::XSetNull(packed_nil);
    let packed_nil_yaml, packed_nil_valid = X::ToYaml(packed_nil);
    assert(packed_nil_valid && packed_nil_yaml == "[]\n");

    var packed_empty = A::X { .. };
    let packed_empty_yaml, packed_empty_valid = X::ToYaml(packed_empty);
    assert(packed_empty_valid && packed_empty_yaml == "[]\n");

    var packed_mixed = A::X { .. };
    assert(X::AnyArrayFromJson(packed_mixed, "[-3,true,\"two\",[1,2],{\"name\":\"first\"}]"));
    let packed_mixed_yaml, packed_mixed_valid = X::ToYaml(packed_mixed);
    assert(packed_mixed_valid && packed_mixed_yaml == "- -3\n- true\n- two\n- - 1\n  - 2\n- name: first\n");

    var msx_nil = A::MSX { .. };
    X::MSXSetNull(msx_nil);
    let msx_nil_yaml, msx_nil_valid = X::ToYaml(msx_nil);
    assert(msx_nil_valid && msx_nil_yaml == "[]\n");

    var msx_empty = A::MSX { .. };
    let msx_empty_yaml, msx_empty_valid = X::ToYaml(msx_empty);
    assert(msx_empty_valid && msx_empty_yaml == "[]\n");

    var msx_mixed = A::MSX { .. };
    assert(X::MSXFromJson(msx_mixed, "[null,{\"id\":7,\"tags\":[\"a\",2]}]"));
    let msx_mixed_yaml, msx_mixed_valid = X::ToYaml(msx_mixed);
    assert(msx_mixed_valid && msx_mixed_yaml == "- {}\n- id: 7\n  tags:\n  - a\n  - 2\n");
}
