import std;
import I from "../I";

fn main() {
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
    let roman_400000 = I::Roman(400000);
    assert(roman_400000.len == 4 && roman_400000[0..3] == "ↈ" && roman_400000[3] == 0);
    let roman_400001 = I::Roman(400001);
    assert(roman_400001.len == 5 && roman_400001[0..3] == "ↈ" && roman_400001[3] == 0 && roman_400001[4] == 'I');
    print("Gotro Goose I tests: ok");
}
