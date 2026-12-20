import std;
import C from "../C";

fn main() {
    let byte_digit:           u8  = '9';
    let rune_letter:          i32 = 'Z';
    let unicode_letter:       i32 = 0xE9;
    let unicode_greek_letter: i32 = 0x3A9;
    assert(C::IsDigit(byte_digit));
    assert(!C::IsDigit('x'));
    assert(C::IsDigit('0') && C::IsDigit('9'));
    assert(!C::IsDigit('/') && !C::IsDigit(':'));
    assert(C::IsAlpha(rune_letter));
    assert(C::IsAlpha('a'));
    assert(!C::IsAlpha('7'));
    assert(!C::IsAlpha(unicode_letter) && !C::IsAlpha(unicode_greek_letter));
    assert(C::IsIdentStart('_'));
    assert(!C::IsIdentStart('-'));
    assert(C::IsIdent('9') && C::IsIdent('_'));
    assert(!C::IsIdent('!'));
    assert(C::IsValidFilename(' ') && C::IsValidFilename('-'));
    assert(C::IsValidFilename(',') && C::IsValidFilename('.'));
    assert(!C::IsValidFilename(unicode_letter));
    assert(!C::IsValidFilename('/'));
    print("Gotro Goose C tests: ok");
}
