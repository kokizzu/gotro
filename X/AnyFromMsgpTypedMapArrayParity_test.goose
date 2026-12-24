import std;
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import L from "../L";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import S from "../S";
import X from "../X";

fn msgp_typed_map_decode_hex_value(byte: u8) -> i64 {
    if byte >= '0' && byte <= '9' { return byte - '0'; }
    if byte >= 'a' && byte <= 'f' { return byte - 'a' + 10; }
    if byte >= 'A' && byte <= 'F' { return byte - 'A' + 10; }
    return -1;
}

fn msgp_typed_map_decode_hex(value: const u8[:]) -> u8[>..] {
    if value.len % 2 != 0 { return []; }
    var output: u8[>..] = [];
    var offset = 0;
    while offset < value.len {
        let high = msgp_typed_map_decode_hex_value(value[offset]);
        let low = msgp_typed_map_decode_hex_value(value[offset + 1]);
        if high < 0 || low < 0 { return []; }
        output.push((high * 16 + low) as u8);
        offset += 2;
    }
    return output;
}

fn msgp_typed_map_array_fixture(name: const u8[:]) -> u8[>..] {
    let fixture = L::ReadFile("X/testdata/typed_map_array_msgp.tsv");
    let lines = S::Split(fixture, "\n");
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "\t");
        assert(fields.len == 2);
        if fields[0] == name { return msgp_typed_map_decode_hex(fields[1]); }
    }
    assert(false);
    return [];
}

fn main() {
    var i64_keep: i64[2] = [9, 8];
    var i64_values = dictionary<const u8[:], i64[2]> {};
    i64_values.insert("keep", i64_keep);
    let i64_wire = msgp_typed_map_array_fixture("fixed-int64-array");
    assert(X::FromMsgp(i64_wire, i64_values));
    let i64_decoded = i64_values.get("values");
    let i64_preserved = i64_values.get("keep");
    assert(i64_decoded && i64_decoded[0] == 2 && i64_decoded[1] == 10);
    assert(i64_preserved && i64_preserved[0] == 9 && i64_preserved[1] == 8);

    var bool_keep: bool[2] = [false, true];
    var bool_values = dictionary<const u8[:], bool[2]> {};
    bool_values.insert("keep", bool_keep);
    let bool_wire = msgp_typed_map_array_fixture("fixed-bool-array");
    assert(X::FromMsgp(bool_wire, bool_values));
    let bool_decoded = bool_values.get("values");
    let bool_preserved = bool_values.get("keep");
    assert(bool_decoded && bool_decoded[0] && !bool_decoded[1]);
    assert(bool_preserved && !bool_preserved[0] && bool_preserved[1]);

    var f32_keep: f32[2] = [3.5, 4.5];
    var f32_values = dictionary<const u8[:], f32[2]> {};
    f32_values.insert("keep", f32_keep);
    let f32_wire = msgp_typed_map_array_fixture("fixed-float32-array");
    assert(X::FromMsgp(f32_wire, f32_values));
    let f32_decoded = f32_values.get("values");
    let f32_preserved = f32_values.get("keep");
    assert(f32_decoded && f32_decoded[0] == 0.1 && f32_decoded[1] == 12.0);
    assert(f32_preserved && f32_preserved[0] == 3.5 && f32_preserved[1] == 4.5);

    var f64_values = dictionary<const u8[:], f64[2]> {};
    let f64_wire = msgp_typed_map_array_fixture("fixed-float64-array");
    assert(X::FromMsgp(f64_wire, f64_values));
    let f64_decoded = f64_values.get("values");
    assert(f64_decoded && f64_decoded[0] == 1e-8 && f64_decoded[1] == 12.5);

    var string_keep: const u8[:][2] = ["old", "value"];
    var string_values = dictionary<const u8[:], const u8[:][2]> {};
    string_values.insert("keep", string_keep);
    let string_wire = msgp_typed_map_array_fixture("fixed-string-array");
    assert(X::FromMsgp(string_wire, string_values));
    let string_decoded = string_values.get("values");
    let string_preserved = string_values.get("keep");
    assert(string_decoded && string_decoded[0] == "alpha" && string_decoded[1] == "beta");
    assert(string_preserved && string_preserved[0] == "old" && string_preserved[1] == "value");

    var signed_keep: const u8[:][2] = ["old", "value"];
    var signed_values = dictionary<i64, const u8[:][2]> {};
    signed_values.insert(9, signed_keep);
    let signed_wire = msgp_typed_map_array_fixture("signed-key-fixed-array");
    assert(X::FromMsgp(signed_wire, signed_values));
    let signed_decoded = signed_values.get(2);
    let signed_preserved = signed_values.get(9);
    assert(signed_decoded && signed_decoded[0] == "one" && signed_decoded[1] == "two");
    assert(signed_preserved && signed_preserved[0] == "old" && signed_preserved[1] == "value");

    var nested_keep: i64[3][3] = [[9, 8, 7], [6, 5, 4], [3, 2, 1]];
    var nested_values = dictionary<const u8[:], i64[3][3]> {};
    nested_values.insert("keep", nested_keep);
    let nested_wire = "\x81\xA6values\x93\x93\xD3\x00\x00\x00\x00\x00\x00\x00\x01\xD3\x00\x00\x00\x00\x00\x00\x00\x02\xD3\x00\x00\x00\x00\x00\x00\x00\x03\x93\xD3\x00\x00\x00\x00\x00\x00\x00\x04\xD3\x00\x00\x00\x00\x00\x00\x00\x05\xD3\x00\x00\x00\x00\x00\x00\x00\x06\x93\xD3\x00\x00\x00\x00\x00\x00\x00\x07\xD3\x00\x00\x00\x00\x00\x00\x00\x08\xD3\x00\x00\x00\x00\x00\x00\x00\x09";
    assert(X::FromMsgp(nested_wire, nested_values));
    let nested_decoded = nested_values.get("values");
    let nested_preserved = nested_values.get("keep");
    assert(nested_decoded && nested_decoded[0][0] == 1 && nested_decoded[0][1] == 2 && nested_decoded[0][2] == 3);
    assert(nested_decoded && nested_decoded[1][0] == 4 && nested_decoded[1][1] == 5 && nested_decoded[1][2] == 6);
    assert(nested_decoded && nested_decoded[2][0] == 7 && nested_decoded[2][1] == 8 && nested_decoded[2][2] == 9);
    assert(nested_preserved && nested_preserved[0][0] == 9 && nested_preserved[0][1] == 8 && nested_preserved[0][2] == 7);
    assert(nested_preserved && nested_preserved[1][0] == 6 && nested_preserved[1][1] == 5 && nested_preserved[1][2] == 4);
    assert(nested_preserved && nested_preserved[2][0] == 3 && nested_preserved[2][1] == 2 && nested_preserved[2][2] == 1);

    var short_values = dictionary<const u8[:], i64[2]> {};
    assert(X::FromMsgp("\x81\xA6values\x91\xD3\x00\x00\x00\x00\x00\x00\x00\x02", short_values));
    let short_decoded = short_values.get("values");
    assert(short_decoded && short_decoded[0] == 2 && short_decoded[1] == 0);

    var long_values = dictionary<const u8[:], i64[2]> {};
    assert(X::FromMsgp("\x81\xA6values\x93\xD3\x00\x00\x00\x00\x00\x00\x00\x02\xD3\x00\x00\x00\x00\x00\x00\x00\x0A\xD3\x00\x00\x00\x00\x00\x00\x00\x63", long_values));
    let long_decoded = long_values.get("values");
    assert(long_decoded && long_decoded[0] == 2 && long_decoded[1] == 10);

    var nil_values = dictionary<const u8[:], i64[2]> {};
    assert(X::FromMsgp("\x81\xA6values\xC0", nil_values));
    let nil_decoded = nil_values.get("values");
    assert(nil_decoded && nil_decoded[0] == 0 && nil_decoded[1] == 0);

    var malformed = dictionary<const u8[:], i64[2]> {};
    malformed.insert("keep", [9, 8]);
    assert(!X::FromMsgp("\x81\xA6values\x92\xD3\x00\x00\x00\x00\x00\x00\x00\x01\xD9", malformed));
    let malformed_keep = malformed.get("keep");
    assert(malformed_keep && malformed_keep[0] == 9 && malformed_keep[1] == 8);
    assert(!malformed.get("values"));

    var trailing_wire = msgp_typed_map_array_fixture("fixed-int64-array");
    trailing_wire.push(0x01);
    var trailing_values = dictionary<const u8[:], i64[2]> {};
    assert(X::FromMsgp(trailing_wire, trailing_values));
    let trailing_decoded = trailing_values.get("values");
    assert(trailing_decoded && trailing_decoded[0] == 2 && trailing_decoded[1] == 10);
}
