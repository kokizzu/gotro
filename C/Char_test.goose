import std;
import C from "../C";

fn main() {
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
    print("Gotro Goose C tests: ok");
}
