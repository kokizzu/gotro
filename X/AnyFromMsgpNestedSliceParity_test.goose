import std;
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import S from "../S";
import X from "../X";

fn main() {
    var rows:    const i64[:][>..] = [];
    var backing: i64[>..]          = [99, 99, 99, 99];
    let first_wire = "\x93\x93\x01\x02\x03\x90\x91\x04\x01";
    let first_length, first_length_valid = X::MsgpNestedSlicesFlatLen<i64>(first_wire);
    assert(first_length_valid && first_length == 4);
    assert(X::FromMsgpNestedSlices(first_wire, rows, backing[..]));
    assert(backing[0] == 1 && backing[1] == 2 && backing[2] == 3 && backing[3] == 4);
    assert(rows.len == 3);
    assert(rows[0].len == 3 && rows[0][0] == 1 && rows[0][1] == 2 && rows[0][2] == 3);
    assert(rows[1].len == 0);
    assert(rows[2].len == 1 && rows[2][0] == 4);

    rows.clear();
    let second_wire = "\x93\x91\x01\xC0\x91\x02";
    let second_length, second_length_valid = X::MsgpNestedSlicesFlatLen<i64>(second_wire);
    assert(second_length_valid && second_length == 2);
    assert(X::FromMsgpNestedSlices(second_wire, rows, backing[..]));
    assert(backing[0] == 1 && backing[1] == 2);
    assert(rows.len == 3 && rows[0].len == 1 && rows[0][0] == 1);
    assert(rows[1].len == 0 && rows[2].len == 1 && rows[2][0] == 2);

    rows.clear();
    assert(X::FromMsgpNestedSlices("\x90", rows, backing[..]));
    assert(rows.len == 0);
    assert(X::FromMsgpNestedSlices("\xC0", rows, backing[..]));
    assert(rows.len == 0);

    var empty_rows:    const i64[:][>..] = [];
    var empty_backing: i64[>..]          = [];
    let empty_length, empty_length_valid = X::MsgpNestedSlicesFlatLen<i64>("\x92\x90\xC0");
    assert(empty_length_valid && empty_length == 0);
    assert(X::FromMsgpNestedSlices("\x92\x90\xC0", empty_rows, empty_backing[..]));
    assert(empty_rows.len == 2 && empty_rows[0].len == 0 && empty_rows[1].len == 0);

    var invalid_rows:  const i64[:][>..] = [];
    var small_backing: i64[>..]          = [7];
    assert(!X::FromMsgpNestedSlices("\x93\x93\x01\x02\x03\x90\x91\x04", invalid_rows, small_backing[..]));
    assert(invalid_rows.len == 0 && small_backing[0] == 7);
    assert(!X::FromMsgpNestedSlices("\x92\x91\x01\x91\xD9", invalid_rows, small_backing[..]));
    assert(invalid_rows.len == 0 && small_backing[0] == 7);
    assert(!X::FromMsgpNestedSlices("\x91\x01", invalid_rows, small_backing[..]));
    assert(invalid_rows.len == 0 && small_backing[0] == 7);
}
