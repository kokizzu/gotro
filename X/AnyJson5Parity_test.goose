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
    if name == "float32-decimal" {
        let value, valid = X::AnyFromMsgp("\xCA\x3D\xCC\xCC\xCD");
        assert(valid);
        return value;
    }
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
}
