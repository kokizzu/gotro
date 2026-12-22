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
    string_i64.insert("k", 7);
    assert(X::ToMsgp(string_i64) == "\x81\xA1k\xD3\x00\x00\x00\x00\x00\x00\x00\x07");

    var bool_i64 = dictionary<bool, i64> {};
    bool_i64.insert(true, 7);
    assert(X::ToMsgp(bool_i64) == "\x81\xC3\xD3\x00\x00\x00\x00\x00\x00\x00\x07");

    var f32_string = dictionary<f32, const u8[:]> {};
    f32_string.insert(1.5, "f32");
    assert(X::ToMsgp(f32_string) == "\x81\xCA\x3F\xC0\x00\x00\xA3f32");

    var f64_bool = dictionary<f64, bool> {};
    f64_bool.insert(-2.5, true);
    assert(X::ToMsgp(f64_bool) == "\x81\xCB\xC0\x04\x00\x00\x00\x00\x00\x00\xC3");

    var i8_bool = dictionary<i8, bool> {};
    i8_bool.insert(-2, true);
    assert(X::ToMsgp(i8_bool) == "\x81\xD0\xFE\xC3");

    var i16_string = dictionary<i16, const u8[:]> {};
    i16_string.insert(3, "x");
    assert(X::ToMsgp(i16_string) == "\x81\xD1\x00\x03\xA1x");

    var i32_f32 = dictionary<i32, f32> {};
    i32_f32.insert(2, 0.1);
    assert(X::ToMsgp(i32_f32) == "\x81\xD2\x00\x00\x00\x02\xCA\x3D\xCC\xCC\xCD");

    var i64_u64 = dictionary<i64, u64> {};
    i64_u64.insert(10, 0xFFFFFFFFFFFFFFFF);
    assert(X::ToMsgp(i64_u64) == "\x81\xD3\x00\x00\x00\x00\x00\x00\x00\x0A\xCF\xFF\xFF\xFF\xFF\xFF\xFF\xFF\xFF");

    var u8_string = dictionary<u8, const u8[:]> {};
    u8_string.insert(5, "five");
    assert(X::ToMsgp(u8_string) == "\x81\xCC\x05\xA4five");

    var u16_i32 = dictionary<u16, i32> {};
    u16_i32.insert(4, 7);
    assert(X::ToMsgp(u16_i32) == "\x81\xCD\x00\x04\xD2\x00\x00\x00\x07");

    var u32_string = dictionary<u32, const u8[:]> {};
    u32_string.insert(0xFFFFFFFF, "max32");
    assert(X::ToMsgp(u32_string) == "\x81\xCE\xFF\xFF\xFF\xFF\xA5max32");

    var u64_i64 = dictionary<u64, i64> {};
    u64_i64.insert(0xFFFFFFFFFFFFFFFF, -7);
    assert(X::ToMsgp(u64_i64) == "\x81\xCF\xFF\xFF\xFF\xFF\xFF\xFF\xFF\xFF\xD3\xFF\xFF\xFF\xFF\xFF\xFF\xFF\xF9");

    var multiple = dictionary<const u8[:], i64> {};
    multiple.insert("z", 2);
    multiple.insert("a", 1);
    let decoded, valid = X::AnyFromMsgp(X::ToMsgp(multiple));
    assert(valid && X::AnyToJson(decoded) == "{\"a\":1,\"z\":2}");
}
