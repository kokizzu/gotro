import std;
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import L from "../L";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import S from "../S";
import X from "../X";

fn assert_json_typed_map_array_parity<K, V>(values: dictionary<K, V>&, expected: const u8[:]) {
    let compact = X::ToJson(values);
    assert(compact == expected);
    let json5, json5_valid = X::ToJson5(values);
    assert(json5_valid && json5 == expected);
    let expected_value, expected_valid = X::AnyFromJson(expected);
    assert(expected_valid);
    let expected_pretty, expected_pretty_valid = X::AnyToJsonPretty(expected_value);
    assert(expected_pretty_valid);
    assert(X::ToJsonPretty(values) == expected_pretty);
}

fn assert_json_dynamic_map_array_parity(value: X::Any&, expected: const u8[:]) {
    let compact, compact_valid = X::AnyToJson(value);
    assert(compact_valid && compact == expected);
    let json5, json5_valid = X::AnyToJson5(value);
    assert(json5_valid && json5 == expected);
    let expected_value, expected_valid = X::AnyFromJson(expected);
    assert(expected_valid);
    let expected_pretty, expected_pretty_valid = X::AnyToJsonPretty(expected_value);
    let actual_pretty, actual_pretty_valid = X::AnyToJsonPretty(value);
    assert(expected_pretty_valid && actual_pretty_valid && actual_pretty == expected_pretty);
}

fn json_typed_slice_map<T>(values: const T[:], expected: const u8[:]) {
    var typed_map = dictionary<const u8[:], const T[:]> {};
    typed_map.insert("values", values);
    assert_json_typed_map_array_parity(typed_map, expected);
}

fn json_typed_fixed_array_map<T>(values: T[2], expected: const u8[:]) {
    var typed_map = dictionary<const u8[:], T[2]> {};
    typed_map.insert("values", values);
    assert_json_typed_map_array_parity(typed_map, expected);
}

fn json_typed_map_array_fixture_value(name: const u8[:], expected: const u8[:]) {
    if name == "bool-slice" {
        var values: bool[>..] = [true, false];
        json_typed_slice_map(values[..], expected);
    } else if name == "int8-slice" {
        var values: i8[>..] = [-7, 2];
        json_typed_slice_map(values[..], expected);
    } else if name == "int16-slice" {
        var values: i16[>..] = [-256, 3];
        json_typed_slice_map(values[..], expected);
    } else if name == "int32-slice" {
        var values: i32[>..] = [-257, 4];
        json_typed_slice_map(values[..], expected);
    } else if name == "int64-slice" {
        var values: i64[>..] = [-9223372036854775808, 10];
        json_typed_slice_map(values[..], expected);
    } else if name == "int64-empty-and-numbers" {
        var empty_values: i64[>..] = [];
        var values:       i64[>..] = [2, 10];
        var typed_map = dictionary<const u8[:], const i64[:]> {};
        typed_map.insert("empty", empty_values[..]);
        typed_map.insert("numbers", values[..]);
        assert_json_typed_map_array_parity(typed_map, expected);
    } else if name == "uint16-slice" {
        var values: u16[>..] = [256, 6];
        json_typed_slice_map(values[..], expected);
    } else if name == "uint32-slice" {
        var values: u32[>..] = [65536, 7];
        json_typed_slice_map(values[..], expected);
    } else if name == "uint64-slice" {
        var values: u64[>..] = [18446744073709551615, 8];
        json_typed_slice_map(values[..], expected);
    } else if name == "float32-slice" {
        var values: f32[>..] = [0.1, 12.0];
        json_typed_slice_map(values[..], expected);
    } else if name == "float64-slice" {
        var values: f64[>..] = [1e-8, 12.5];
        json_typed_slice_map(values[..], expected);
    } else if name == "string-slice" {
        var values: const u8[:][>..] = ["alpha", "beta"];
        json_typed_slice_map(values[..], expected);
    } else if name == "nested-int64-slice" {
        var first_row:  i64[>..]          = [1, 2];
        var second_row: i64[>..]          = [3];
        var values:     const i64[:][>..] = [];
        values.push(first_row[..]);
        values.push(second_row[..]);
        json_typed_slice_map(values[..], expected);
    } else if name == "empty-int64-slice" {
        var values: i64[>..] = [];
        json_typed_slice_map(values[..], expected);
    } else if name == "fixed-int64-array" {
        var values: i64[2] = [2, 10];
        json_typed_fixed_array_map(values, expected);
    } else if name == "fixed-bool-array" {
        var values: bool[2] = [true, false];
        json_typed_fixed_array_map(values, expected);
    } else if name == "fixed-float32-array" {
        var values: f32[2] = [0.1, 12.0];
        json_typed_fixed_array_map(values, expected);
    } else if name == "fixed-float64-array" {
        var values: f64[2] = [1e-8, 12.5];
        json_typed_fixed_array_map(values, expected);
    } else if name == "fixed-string-array" {
        var values: const u8[:][2] = ["alpha", "beta"];
        json_typed_fixed_array_map(values, expected);
    } else if name == "fixed-byte-array" {
        var array_builder = X::AnyArrayBegin();
        let zero = X::AnyUInt(0);
        let maximum = X::AnyUInt(255);
        assert(X::AnyArrayAppend(array_builder, zero));
        assert(X::AnyArrayAppend(array_builder, maximum));
        let array_value = X::AnyArrayFinish(array_builder);
        var map_builder = X::AnyMapBegin();
        assert(X::AnyMapAppendString(map_builder, "values", array_value));
        let value = X::AnyMapFinish(map_builder);
        assert_json_dynamic_map_array_parity(value, expected);
    } else if name == "signed-key-fixed-array" {
        var values: const u8[:][2] = ["one", "two"];
        var typed_map = dictionary<i64, const u8[:][2]> {};
        typed_map.insert(2, values);
        assert_json_typed_map_array_parity(typed_map, expected);
    } else if name == "byte-slice-dynamic-any" {
        var binary = X::AnyBinary("\x00\xFF");
        var typed_map = X::AnyMapBegin();
        assert(X::AnyMapAppendString(typed_map, "bytes", binary));
        let value = X::AnyMapFinish(typed_map);
        assert_json_dynamic_map_array_parity(value, expected);
    } else if name == "nil-slice-dynamic-any" {
        var null_value = X::AnyNull();
        var typed_map = X::AnyMapBegin();
        assert(X::AnyMapAppendString(typed_map, "values", null_value));
        let value = X::AnyMapFinish(typed_map);
        assert_json_dynamic_map_array_parity(value, expected);
    } else {
        assert(false);
    }
}

fn main() {
    let fixture = L::ReadFile("X/testdata/typed_map_array_json.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var case_count = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "\t");
        assert(fields.len == 2);
        let expected, expected_valid = X::AnyFromJson(fields[1]);
        assert(expected_valid);
        let expected_text, expected_text_valid = X::AnyAsString(expected);
        assert(expected_text_valid);
        json_typed_map_array_fixture_value(fields[0], expected_text);
        case_count++;
    }
    assert(case_count == 23);

    var non_finite_values: f64[>..] = [X::ToF("NaN")];
    var non_finite_map = dictionary<const u8[:], const f64[:]> {};
    non_finite_map.insert("values", non_finite_values[..]);
    assert(X::ToJson(non_finite_map).len == 0);
    let _, non_finite_json5_valid = X::ToJson5(non_finite_map);
    assert(!non_finite_json5_valid);
    assert(X::ToJsonPretty(non_finite_map).len == 0);
}
