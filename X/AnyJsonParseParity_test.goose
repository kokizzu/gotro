import std;
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import L from "../L";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import S from "../S";
import X from "../X";

fn any_json_parse_fixture_input(name: const u8[:]) -> const u8[:] {
    if name == "duplicate-key" { return "{\"count\":1,\"count\":2}"; }
    if name == "nested-duplicate-key" { return "{\"nested\":{\"a\":1,\"a\":2}}"; }
    if name == "invalid-utf8-value" { return "{\"x\":\"\xFF\"}"; }
    if name == "invalid-utf8-key" { return "{\"\xFF\":1}"; }
    if name == "normalized-key-collision" { return "{\"\xFF\":1,\"\xEF\xBF\xBD\":2}"; }
    if name == "fraction-trailing-zero" { return "1.2300"; }
    if name == "exponent-integral" { return "1e+03"; }
    if name == "negative-zero-integer" { return "-0"; }
    if name == "negative-zero-fraction" { return "-0.0"; }
    if name == "smallest-subnormal" { return "5e-324"; }
    if name == "overflowing-exponent" { return "1e400"; }
    if name == "underflowing-exponent" { return "1e-4000"; }
    if name == "negative-underflowing-exponent" { return "-1e-4000"; }
    if name == "small-exponent-boundary" { return "1e-6"; }
    if name == "small-exponent-scientific" { return "1e-7"; }
    if name == "large-exponent-scientific" { return "1e21"; }
    if name == "fraction-rounding" { return "1.234567890123456789"; }
    if name == "maximum-finite-float" { return "1.7976931348623157e308"; }
    if name == "fixed-large-fraction" { return "1.23e20"; }
    if name == "fixed-small-fraction" { return "1.23e-6"; }
    if name == "nested-numeric-edges" { return "{\"values\":[-0,1e-6,1e-21,1e21,1.23e20,-1e-4000]}"; }
    return "";
}

fn main() {
    let fixture = L::ReadFile("X/testdata/any_json_parse_parity.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var case_count = 0;
    var failed_cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "\t");
        assert(fields.len == 2);
        let input = any_json_parse_fixture_input(fields[0]);
        let value, valid = X::AnyFromJson(input);
        if fields[1] == "!invalid-json-number" {
            if valid { print("JSON parse fixture ", fields[0], " accepted invalid number"); failed_cases++; }
        } else {
            let expected_value, expected_valid = X::AnyFromJson(fields[1]);
            assert(expected_valid);
            let expected_text, expected_text_valid = X::AnyAsString(expected_value);
            assert(expected_text_valid);
            if !valid {
                print("JSON parse fixture ", fields[0], " rejected input");
                failed_cases++;
            }
            let actual_text, actual_valid = X::AnyToJson(value);
            if valid && (!actual_valid || actual_text != expected_text) {
                print("JSON parse fixture ", fields[0], " actual=", actual_text, " expected=", expected_text);
                failed_cases++;
            }
            if fields[0] == "duplicate-key" {
                let count, count_valid = X::AnyMapLen(value);
                if !count_valid || count != 1 { print("duplicate map length=", count); failed_cases++; }
            }
        }
        case_count++;
    }
    assert(case_count == 21);
    assert(failed_cases == 0);
}
