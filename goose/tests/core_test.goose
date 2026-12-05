import std;
import B from "../B";
import C from "../C";
import F from "../F";
import I from "../I";

fn main() {
    assert(B::ToS(true) == "true");
    assert(B::ToS(false) == "false");

    let byte_digit:  u8  = '9';
    let rune_letter: i32 = 'Z';
    assert(C::IsDigit(byte_digit));
    assert(!C::IsDigit('x'));
    assert(C::IsAlpha(rune_letter));
    assert(C::IsAlpha('a'));
    assert(!C::IsAlpha('7'));
    assert(C::IsIdentStart('_'));
    assert(!C::IsIdentStart('-'));
    assert(C::IsIdent('9') && C::IsIdent('_'));
    assert(!C::IsIdent('!'));
    assert(C::IsValidFilename(' ') && C::IsValidFilename('-'));
    assert(!C::IsValidFilename('/'));

    assert(F::If(true, 1.5) == 1.5 && F::If(false, 1.5) == 0.0);
    assert(F::IfElse(true, 1.5, 2.5) == 1.5 && F::IfElse(false, 1.5, 2.5) == 2.5);
    assert(F::ToS(3.1284) == "3.1284");
    assert(F::ToS(1.0) == "1");
    assert(F::ToS(1e20) == "100000000000000000000");
    assert(F::ToS(1e-7) == "0.0000001");
    assert(F::ToStr(123.456) == "123.46");
    assert(F::ToStr(3.125) == "3.12");
    assert(F::ToStr(3.375) == "3.38");
    assert(F::ToStr(2.675) == "2.67");
    assert(F::ToStr(1.005) == "1.00");
    assert(F::ToStr(-3.125) == "-3.12");
    assert(F::ToStr(-0.0) == "-0.00");
    assert(F::ToIsoDateStr(0.0) == "1970-01-01T00:00:00Z");
    assert(F::ToIsoDateStr(-1.0) == "1969-12-31T23:59:59Z");
    assert(F::ToIsoDateStr(951782400.0) == "2000-02-29T00:00:00Z");
    assert(F::ToDateStr(86400.0) == "1970-01-02");
    assert(F::ToDateStr(-1.0) == "1969-12-31");

    assert(I::If(true, 7) == 7 && I::If(false, 7) == 0);
    assert(I::IfElse(true, 7, 8) == 7 && I::IfElse(false, 7, 8) == 8);
    assert(I::IfZero(0, 4) == 4 && I::IsZero(5, 4) == 5);
    assert(I::UIf(true, 7) == 7 && I::UIf(false, 7) == 0);
    assert(I::UIfElse(true, 7, 8) == 7 && I::UIfElse(false, 7, 8) == 8);
    assert(I::UIfZero(0, 4) == 4 && I::UIsZero(5, 4) == 5);
    assert(I::ToS(-123) == "-123" && I::ToStr(456) == "456");
    assert(I::UToS(123) == "123" && I::UToStr(456) == "456");
    assert(I::Min(2, 3) == 2 && I::Max(2, 3) == 3);
    assert(I::UMin(2, 3) == 2 && I::UMax(2, 3) == 3);
    assert(I::MinOf(2, 3) == 2 && I::MaxOf(2, 3) == 3);
    assert(I::UMinOf(2, 3) == 2 && I::UMaxOf(2, 3) == 3);
    assert(I::PadZero(123, 5) == "00123");
    assert(I::PadZero(123, 2) == "123");
    assert(I::ToEnglishNum(-1) == "");
    assert(I::ToEnglishNum(1) == "1st" && I::ToEnglishNum(2) == "2nd");
    assert(I::ToEnglishNum(3) == "3rd" && I::ToEnglishNum(4) == "4th");
    assert(I::ToEnglishNum(11) == "11th" && I::ToEnglishNum(12) == "12th");
    assert(I::ToEnglishNum(13) == "13th" && I::ToEnglishNum(21) == "21st");
    assert(I::ToEnglishNum(112) == "112th");
    assert(I::Roman(0) == "");
    assert(I::Roman(4) == "IV" && I::Roman(9) == "IX");
    assert(I::Roman(16) == "XVI" && I::Roman(944) == "CMXLIV");
    print("Gotro Goose B/C/F/I tests: ok");
}
