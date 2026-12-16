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
    if name == "float32" {
        let value, valid = X::AnyFromMsgp("\xCA\x3D\xCC\xCC\xCD");
        assert(valid);
        return value;
    }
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
}
