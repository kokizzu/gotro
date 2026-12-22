import std;
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import L from "../L";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import S from "../S";
import X from "../X";

fn msgp_typed_map_array_hex_value(byte: u8) -> i64 {
    if byte >= '0' && byte <= '9' { return byte - '0'; }
    if byte >= 'a' && byte <= 'f' { return byte - 'a' + 10; }
    if byte >= 'A' && byte <= 'F' { return byte - 'A' + 10; }
    return -1;
}

fn msgp_typed_map_array_decode_hex(value: const u8[:]) -> u8[>..] {
    if value.len % 2 != 0 { return []; }
    var output: u8[>..] = [];
    var offset = 0;
    while offset < value.len {
        let high = msgp_typed_map_array_hex_value(value[offset]);
        let low = msgp_typed_map_array_hex_value(value[offset + 1]);
        if high < 0 || low < 0 { return []; }
        output.push(((high * 16 + low) as u8));
        offset += 2;
    }
    return output;
}

fn assert_msgp_typed_map_array_parity<K, V>(values: dictionary<K, V>&, expected: const u8[:]) {
    assert(X::ToMsgp(values) == expected);
}

fn msgp_typed_slice_map<T>(values: const T[:], expected: const u8[:]) {
    var typed_map = dictionary<const u8[:], const T[:]> {};
    typed_map.insert("values", values);
    assert_msgp_typed_map_array_parity(typed_map, expected);
}

fn msgp_typed_fixed_array_map<T>(values: T[2], expected: const u8[:]) {
    var typed_map = dictionary<const u8[:], T[2]> {};
    typed_map.insert("values", values);
    assert_msgp_typed_map_array_parity(typed_map, expected);
}

fn msgp_typed_map_array_fixture_case(name: const u8[:], expected: const u8[:]) {
    if name == "bool-slice" {
        var values: bool[>..] = [true, false];
        msgp_typed_slice_map(values[..], expected);
    } else if name == "int8-slice" {
        var values: i8[>..] = [-7, 2];
        msgp_typed_slice_map(values[..], expected);
    } else if name == "int16-slice" {
        var values: i16[>..] = [-256, 3];
        msgp_typed_slice_map(values[..], expected);
    } else if name == "int32-slice" {
        var values: i32[>..] = [-257, 4];
        msgp_typed_slice_map(values[..], expected);
    } else if name == "int64-slice" {
        var values: i64[>..] = [-9223372036854775808, 10];
        msgp_typed_slice_map(values[..], expected);
    } else if name == "uint16-slice" {
        var values: u16[>..] = [256, 6];
        msgp_typed_slice_map(values[..], expected);
    } else if name == "uint32-slice" {
        var values: u32[>..] = [65536, 7];
        msgp_typed_slice_map(values[..], expected);
    } else if name == "uint64-slice" {
        var values: u64[>..] = [18446744073709551615, 8];
        msgp_typed_slice_map(values[..], expected);
    } else if name == "float32-slice" {
        var values: f32[>..] = [0.1, 12.0];
        msgp_typed_slice_map(values[..], expected);
    } else if name == "float64-slice" {
        var values: f64[>..] = [1e-8, 12.5];
        msgp_typed_slice_map(values[..], expected);
    } else if name == "string-slice" {
        var values: const u8[:][>..] = ["alpha", "beta"];
        msgp_typed_slice_map(values[..], expected);
    } else if name == "nested-int64-slice" {
        var first_row:  i64[>..]          = [1, 2];
        var second_row: i64[>..]          = [3];
        var values:     const i64[:][>..] = [];
        values.push(first_row[..]);
        values.push(second_row[..]);
        msgp_typed_slice_map(values[..], expected);
    } else if name == "empty-int64-slice" {
        var values: i64[>..] = [];
        msgp_typed_slice_map(values[..], expected);
    } else if name == "fixed-int64-array" {
        var values: i64[2] = [2, 10];
        msgp_typed_fixed_array_map(values, expected);
    } else if name == "fixed-bool-array" {
        var values: bool[2] = [true, false];
        msgp_typed_fixed_array_map(values, expected);
    } else if name == "fixed-float32-array" {
        var values: f32[2] = [0.1, 12.0];
        msgp_typed_fixed_array_map(values, expected);
    } else if name == "fixed-float64-array" {
        var values: f64[2] = [1e-8, 12.5];
        msgp_typed_fixed_array_map(values, expected);
    } else if name == "fixed-string-array" {
        var values: const u8[:][2] = ["alpha", "beta"];
        msgp_typed_fixed_array_map(values, expected);
    } else if name == "signed-key-fixed-array" {
        var values: const u8[:][2] = ["one", "two"];
        var typed_map = dictionary<i64, const u8[:][2]> {};
        typed_map.insert(2, values);
        assert_msgp_typed_map_array_parity(typed_map, expected);
    } else if name == "byte-slice-dynamic-any" {
        var typed_map = X::AnyMapBegin();
        var binary = X::AnyBinary("\x00\xFF");
        assert(X::AnyMapAppendString(typed_map, "values", binary));
        let value = X::AnyMapFinish(typed_map);
        assert(X::AnyToMsgp(value) == expected);
    } else if name == "nil-slice-dynamic-any" {
        var typed_map = X::AnyMapBegin();
        var null_value = X::AnyNull();
        assert(X::AnyMapAppendString(typed_map, "values", null_value));
        let value = X::AnyMapFinish(typed_map);
        assert(X::AnyToMsgp(value) == expected);
    } else {
        assert(false);
    }
}

fn main() {
    let fixture = L::ReadFile("X/testdata/typed_map_array_msgp.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var case_count = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "\t");
        assert(fields.len == 2);
        let expected = msgp_typed_map_array_decode_hex(fields[1]);
        assert(expected.len > 0);
        msgp_typed_map_array_fixture_case(fields[0], expected);
        case_count++;
    }
    assert(case_count == 21);
}
