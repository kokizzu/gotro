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
        let expected_value, expected_valid = X::AnyFromJson(fields[1]);
        assert(expected_valid);
        let expected_text, expected_text_valid = X::AnyAsString(expected_value);
        assert(expected_text_valid);
        let input = any_json_parse_fixture_input(fields[0]);
        let value, valid = X::AnyFromJson(input);
        if !valid {
            print("JSON parse fixture ", fields[0], " rejected input");
            failed_cases++;
        } else {
            let actual_text, actual_valid = X::AnyToJson(value);
            if !actual_valid || actual_text != expected_text {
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
    assert(case_count == 5);
    assert(failed_cases == 0);
}
