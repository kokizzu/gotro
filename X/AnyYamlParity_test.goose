import std;
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import L from "../L";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import S from "../S";
import X from "../X";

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
    assert(case_count == 31);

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
}
