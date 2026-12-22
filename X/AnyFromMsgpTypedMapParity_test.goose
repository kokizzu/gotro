import std;
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import S from "../S";
import X from "../X";

fn main() {
    var string_i64 = dictionary<const u8[:], i64> {};
    string_i64.insert("keep", 9);
    assert(X::FromMsgp("\x81\xA1k\xD3\x00\x00\x00\x00\x00\x00\x00\x07", string_i64));
    let string_i64_value = string_i64.get("k");
    let string_i64_keep = string_i64.get("keep");
    assert(string_i64_value && string_i64_value == 7 && string_i64_keep && string_i64_keep == 9);

    var bool_i64 = dictionary<bool, i64> {};
    assert(X::FromMsgp("\x81\xC3\xD3\x00\x00\x00\x00\x00\x00\x00\x07", bool_i64));
    let bool_i64_value = bool_i64.get(true);
    assert(bool_i64_value && bool_i64_value == 7);

    var f32_string = dictionary<f32, const u8[:]> {};
    assert(X::FromMsgp("\x81\xCA\x3F\xC0\x00\x00\xA3f32", f32_string));
    let f32_string_value = f32_string.get(1.5);
    assert(f32_string_value && f32_string_value == "f32");

    var f64_bool = dictionary<f64, bool> {};
    assert(X::FromMsgp("\x81\xCB\xC0\x04\x00\x00\x00\x00\x00\x00\xC3", f64_bool));
    let f64_bool_value = f64_bool.get(-2.5);
    assert(f64_bool_value && f64_bool_value);

    var duplicate_float = dictionary<f64, i64> {};
    assert(X::FromMsgp("\x82\xCB\x3F\xF8\x00\x00\x00\x00\x00\x00\x01\xCB\x3F\xF8\x00\x00\x00\x00\x00\x00\x02", duplicate_float));
    let duplicate_float_value = duplicate_float.get(1.5);
    assert(duplicate_float_value && duplicate_float_value == 2);

    var i8_bool = dictionary<i8, bool> {};
    assert(X::FromMsgp("\x81\xD0\xFE\xC3", i8_bool));
    let i8_bool_value = i8_bool.get(-2);
    assert(i8_bool_value && i8_bool_value);

    var i16_string = dictionary<i16, const u8[:]> {};
    assert(X::FromMsgp("\x81\xD1\x00\x03\xA1x", i16_string));
    let i16_string_value = i16_string.get(3);
    assert(i16_string_value && i16_string_value == "x");

    var i32_f32 = dictionary<i32, f32> {};
    assert(X::FromMsgp("\x81\xD2\x00\x00\x00\x02\xCA\x3D\xCC\xCC\xCD", i32_f32));
    let i32_f32_value = i32_f32.get(2);
    assert(i32_f32_value && i32_f32_value == 0.1);

    var i64_u64 = dictionary<i64, u64> {};
    assert(X::FromMsgp("\x81\xD3\x00\x00\x00\x00\x00\x00\x00\x0A\xCF\xFF\xFF\xFF\xFF\xFF\xFF\xFF\xFF", i64_u64));
    let i64_u64_value = i64_u64.get(10);
    assert(i64_u64_value && i64_u64_value == 0xFFFFFFFFFFFFFFFF);

    var u8_string = dictionary<u8, const u8[:]> {};
    assert(X::FromMsgp("\x81\xCC\x05\xA4five", u8_string));
    let u8_string_value = u8_string.get(5);
    assert(u8_string_value && u8_string_value == "five");

    var u16_i32 = dictionary<u16, i32> {};
    assert(X::FromMsgp("\x81\xCD\x00\x04\xD2\x00\x00\x00\x07", u16_i32));
    let u16_i32_value = u16_i32.get(4);
    assert(u16_i32_value && u16_i32_value == 7);

    var u32_string = dictionary<u32, const u8[:]> {};
    assert(X::FromMsgp("\x81\xCE\xFF\xFF\xFF\xFF\xA5max32", u32_string));
    let u32_string_value = u32_string.get(0xFFFFFFFF);
    assert(u32_string_value && u32_string_value == "max32");

    var u64_i64 = dictionary<u64, i64> {};
    assert(X::FromMsgp("\x81\xCF\xFF\xFF\xFF\xFF\xFF\xFF\xFF\xFF\xD3\xFF\xFF\xFF\xFF\xFF\xFF\xFF\xF9", u64_i64));
    let u64_i64_value = u64_i64.get(0xFFFFFFFFFFFFFFFF);
    assert(u64_i64_value && u64_i64_value == -7);

    var duplicate = dictionary<const u8[:], i64> {};
    assert(X::FromMsgp("\x82\xA1x\x01\xA1x\x02", duplicate));
    let duplicate_value = duplicate.get("x");
    assert(duplicate_value && duplicate_value == 2);

    var partial = dictionary<const u8[:], i64> {};
    partial.insert("keep", 9);
    assert(!X::FromMsgp("\x82\xA1a\x01\xA1b\xD9", partial));
    let partial_first = partial.get("a");
    let partial_keep = partial.get("keep");
    assert(partial_first && partial_first == 1 && partial_keep && partial_keep == 9);
    assert(!partial.get("b"));

    var nil_clears = dictionary<const u8[:], i64> {};
    nil_clears.insert("keep", 9);
    assert(X::FromMsgp("\xC0", nil_clears));
    assert(!nil_clears.get("keep"));

    var wrong_root = dictionary<const u8[:], i64> {};
    wrong_root.insert("keep", 9);
    assert(!X::FromMsgp("\x91\x01", wrong_root));
    let preserved = wrong_root.get("keep");
    assert(preserved && preserved == 9);

    var nil_value = dictionary<const u8[:], i64> {};
    nil_value.insert("keep", 9);
    assert(X::FromMsgp("\x81\xA1k\xC0", nil_value));
    let decoded_nil_value = nil_value.get("k");
    let preserved_nil_value = nil_value.get("keep");
    assert(decoded_nil_value && decoded_nil_value == 0 && preserved_nil_value && preserved_nil_value == 9);

    var nil_key = dictionary<i64, i64> {};
    nil_key.insert(9, 9);
    assert(X::FromMsgp("\x81\xC0\x07", nil_key));
    let decoded_nil_key = nil_key.get(0);
    let preserved_nil_key = nil_key.get(9);
    assert(decoded_nil_key && decoded_nil_key == 7 && preserved_nil_key && preserved_nil_key == 9);
}
