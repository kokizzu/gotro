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
    if name == "plain-string" { return X::AnyString("hello"); }
    if name == "empty-string" { return X::AnyString(""); }
    if name == "keyword-string" { return X::AnyString("true"); }
    if name == "special-string" { return X::AnyString("hello: # quoted \"text\""); }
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
    assert(case_count == 16);

    let invalid = X::AnyInvalid();
    let _, invalid_ok = X::AnyToYaml(invalid);
    assert(!invalid_ok);
    let extension = X::AnyExtension(2, "opaque");
    let _, extension_ok = X::AnyToYaml(extension);
    assert(!extension_ok);
    var non_string_key_builder = X::AnyMapBegin();
    let integer_key = X::AnyInt(1);
    let map_value = X::AnyString("value");
    assert(X::AnyMapAppend(non_string_key_builder, integer_key, map_value));
    let non_string_key_map = X::AnyMapFinish(non_string_key_builder);
    let _, non_string_key_ok = X::AnyToYaml(non_string_key_map);
    assert(!non_string_key_ok);
}
