import std;
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import S from "../S";
import X from "../X";

fn main() {
    var bool_values: bool[>..] = [false, true, true];
    assert(X::FromMsgp("\x92\xC3\xC2", bool_values));
    assert(bool_values.len == 2 && bool_values[0] && !bool_values[1]);

    var i8_values: i8[>..] = [9];
    assert(X::FromMsgp("\x92\xD0\xFE\x01", i8_values));
    assert(i8_values.len == 2 && i8_values[0] == -2 && i8_values[1] == 1);
    assert(X::FromMsgp("\x91\xD1\x00\x80", i8_values));
    assert(i8_values.len == 1 && i8_values[0] == -128);

    var i16_values: i16[>..] = [9];
    assert(X::FromMsgp("\x92\xD1\xFF\x00\xD1\x00\x03", i16_values));
    assert(i16_values.len == 2 && i16_values[0] == -256 && i16_values[1] == 3);

    var i32_values: i32[>..] = [9];
    assert(X::FromMsgp("\x92\xD2\xFF\xFF\xFE\xFF\xD2\x00\x00\x00\x04", i32_values));
    assert(i32_values.len == 2 && i32_values[0] == -257 && i32_values[1] == 4);

    var i64_values: i64[>..] = [9, 8, 7];
    assert(X::FromMsgp("\x93\x01\xD3\x00\x00\x00\x00\x00\x00\x00\x02\xFF", i64_values));
    assert(i64_values.len == 3 && i64_values[0] == 1 && i64_values[1] == 2 && i64_values[2] == -1);

    var u8_values: u8[>..] = [9];
    assert(X::FromMsgp("\x92\x01\xCC\xFF", u8_values));
    assert(u8_values.len == 2 && u8_values[0] == 1 && u8_values[1] == 255);
    assert(X::FromMsgp("\x91\xFF", u8_values));
    assert(u8_values.len == 1 && u8_values[0] == 255);
    assert(X::FromMsgp("\x91\xCF\xFF\xFF\xFF\xFF\xFF\xFF\xFF\xFF", u8_values));
    assert(u8_values.len == 1 && u8_values[0] == 255);
    assert(X::FromMsgp("\xC4\x02\x01\xFF", u8_values));
    assert(u8_values.len == 2 && u8_values[0] == 1 && u8_values[1] == 255);
    assert(X::FromMsgp("\xA2ok", u8_values));
    assert(u8_values.len == 2 && u8_values[0] == 'o' && u8_values[1] == 'k');

    var u16_values: u16[>..] = [9];
    assert(X::FromMsgp("\x92\xCD\x01\x00\xCD\x00\x06", u16_values));
    assert(u16_values.len == 2 && u16_values[0] == 256 && u16_values[1] == 6);

    var u32_values: u32[>..] = [9];
    assert(X::FromMsgp("\x92\xCE\x00\x01\x00\x00\xCE\x00\x00\x00\x07", u32_values));
    assert(u32_values.len == 2 && u32_values[0] == 65536 && u32_values[1] == 7);

    var u64_values: u64[>..] = [9];
    assert(X::FromMsgp("\x92\xCF\xFF\xFF\xFF\xFF\xFF\xFF\xFF\xFF\xCF\x00\x00\x00\x00\x00\x00\x00\x08", u64_values));
    assert(u64_values.len == 2 && u64_values[0] == 0xFFFFFFFFFFFFFFFF && u64_values[1] == 8);

    var f32_values: f32[>..] = [9.0];
    assert(X::FromMsgp("\x92\xCA\x3D\xCC\xCC\xCD\xCA\x41\x40\x00\x00", f32_values));
    assert(f32_values.len == 2 && f32_values[0] == 0.1 && f32_values[1] == 12.0);

    var f64_values: f64[>..] = [9.0];
    assert(X::FromMsgp("\x92\xCB\x3F\xF8\x00\x00\x00\x00\x00\x00\xCB\x40\x04\x00\x00\x00\x00\x00\x00", f64_values));
    assert(f64_values.len == 2 && f64_values[0] == 1.5 && f64_values[1] == 2.5);

    var strings: const u8[:][>..] = ["old"];
    assert(X::FromMsgp("\x92\xA1x\xA1y", strings));
    assert(strings.len == 2 && strings[0] == "x" && strings[1] == "y");

    var fixed_values: i64[2][>..] = [[9, 8]];
    assert(X::FromMsgp("\x91\x92\x01\x02", fixed_values));
    assert(fixed_values.len == 1 && fixed_values[0][0] == 1 && fixed_values[0][1] == 2);

    var empty_values: i64[>..] = [9];
    assert(X::FromMsgp("\x90", empty_values) && empty_values.len == 0);
    empty_values.push(9);
    assert(X::FromMsgp("\xC0", empty_values) && empty_values.len == 0);

    var unchanged: i64[>..] = [7, 8];
    assert(!X::FromMsgp("\x01", unchanged));
    assert(unchanged.len == 2 && unchanged[0] == 7 && unchanged[1] == 8);

    var partial: i64[>..] = [9, 8];
    assert(!X::FromMsgp("\x92\x01\xD9", partial));
    assert(partial.len == 2 && partial[0] == 1 && partial[1] == 8);

    var trailing: i64[>..] = [9];
    assert(X::FromMsgp("\x91\x02\x01", trailing));
    assert(trailing.len == 1 && trailing[0] == 2);

    var nil_element: i64[>..] = [9];
    assert(X::FromMsgp("\x92\xC0\x02", nil_element));
    assert(nil_element.len == 2 && nil_element[0] == 0 && nil_element[1] == 2);
}
