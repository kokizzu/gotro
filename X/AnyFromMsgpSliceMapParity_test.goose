import std;
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import S from "../S";
import X from "../X";

fn main() {
    var values = dictionary<const u8[:], const i64[:]> {};
    var backing: i64[>..] = [9, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
    var backing_used = 1;
    values.insert("keep", backing[0..1]);

    let basic = "\x82\xA1a\x92\x01\x02\xA1b\x91\x03\x01";
    let basic_length, basic_length_valid = X::MsgpSliceMapFlatLen<const u8[:], i64>(basic);
    assert(basic_length_valid && basic_length == 3);
    assert(X::FromMsgpSliceMap(basic, values, backing[..], backing_used));
    let keep = values.get("keep");
    let first = values.get("a");
    let second = values.get("b");
    assert(keep && keep.len == 1 && keep[0] == 9);
    assert(first && first.len == 2 && first[0] == 1 && first[1] == 2);
    assert(second && second.len == 1 && second[0] == 3);
    assert(backing_used == 4);

    let duplicate = "\x82\xA1a\x91\x01\xA1a\x91\x02";
    let duplicate_length, duplicate_length_valid = X::MsgpSliceMapFlatLen<const u8[:], i64>(duplicate);
    assert(duplicate_length_valid && duplicate_length == 2);
    assert(X::FromMsgpSliceMap(duplicate, values, backing[..], backing_used));
    let latest = values.get("a");
    assert(latest && latest.len == 1 && latest[0] == 2 && backing_used == 6);

    let nil_and_empty = "\x82\xA1n\xC0\xA1e\x90";
    let empty_length, empty_length_valid = X::MsgpSliceMapFlatLen<const u8[:], i64>(nil_and_empty);
    assert(empty_length_valid && empty_length == 0);
    assert(X::FromMsgpSliceMap(nil_and_empty, values, backing[..], backing_used));
    let nil_value = values.get("n");
    let empty_value = values.get("e");
    assert(nil_value && nil_value.len == 0 && empty_value && empty_value.len == 0);
    let keep_after_empty = values.get("keep");
    let a_after_empty = values.get("a");
    assert(keep_after_empty && a_after_empty);

    assert(X::FromMsgpSliceMap("\x80", values, backing[..], backing_used));
    let keep_after_empty_map = values.get("keep");
    let a_after_empty_map = values.get("a");
    assert(keep_after_empty_map && a_after_empty_map);

    var integer_values = dictionary<i64, const i64[:]> {};
    var integer_backing: i64[>..] = [0, 0];
    var integer_used = 0;
    let integer_wire = "\x81\x02\x92\x01\x02";
    let integer_length, integer_length_valid = X::MsgpSliceMapFlatLen<i64, i64>(integer_wire);
    assert(integer_length_valid && integer_length == 2);
    assert(X::FromMsgpSliceMap(integer_wire, integer_values, integer_backing[..], integer_used));
    let integer_value = integer_values.get(2);
    assert(integer_value && integer_value.len == 2 && integer_value[0] == 1 && integer_value[1] == 2);

    var small_values = dictionary<const u8[:], const i64[:]> {};
    var small_backing: i64[>..] = [9];
    var small_used = 1;
    small_values.insert("keep", small_backing[0..1]);
    assert(!X::FromMsgpSliceMap(basic, small_values, small_backing[..], small_used));
    let small_keep_after_capacity = small_values.get("keep");
    assert(small_keep_after_capacity && small_keep_after_capacity[0] == 9 && small_backing[0] == 9 && small_used == 1);
    assert(!X::FromMsgpSliceMap("\x82\xA1a\x91\x01\xA1b\x92\x01\xD9", small_values, small_backing[..], small_used));
    let small_keep_after_malformed = small_values.get("keep");
    assert(small_keep_after_malformed && small_keep_after_malformed[0] == 9 && small_backing[0] == 9 && small_used == 1);
    assert(!X::FromMsgpSliceMap("\x81\xA1a\x92\x01\xA1x", small_values, small_backing[..], small_used));
    let small_keep_after_bad_value = small_values.get("keep");
    assert(small_keep_after_bad_value && small_keep_after_bad_value[0] == 9 && small_backing[0] == 9 && small_used == 1);
    assert(!X::FromMsgpSliceMap("\x81\x01\x91\x01", small_values, small_backing[..], small_used));
    let small_keep_after_bad_key = small_values.get("keep");
    assert(small_keep_after_bad_key && small_keep_after_bad_key[0] == 9 && small_backing[0] == 9 && small_used == 1);

    assert(X::FromMsgpSliceMap("\xC0", values, backing[..], backing_used));
    let keep_after_nil = values.get("keep");
    let a_after_nil = values.get("a");
    assert(!keep_after_nil && !a_after_nil && backing_used == 0);
}
