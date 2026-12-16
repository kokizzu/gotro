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
    var msgpack: u8[>..] = [];
    msgpack.push(0xCA);
    binary::write_f32be(msgpack, value);
    let encoded, valid = X::AnyFromMsgp(msgpack);
    assert(valid);
    return encoded;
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
}
