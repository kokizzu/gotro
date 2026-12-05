import std;
import A from "../A";
import S from "../S";

fn main() {
    assert(S::EncodeCB63(0, 1) == "-");
    assert(S::EncodeCB63(11, 1) == "A");
    assert(S::EncodeCB63(1, 3) == "--0");
    assert(S::EncodeCB63(63, 1) == "z");
    assert(S::EncodeCB63(64, 1) == "0-");
    assert(S::EncodeCB63(64, 0) == "0-");
    assert(S::EncodeCB63(18446744073709551615, 11) == "Ezzzzzzzzzz");

    let one, one_ok = S::DecodeCB63("0");
    let max_digit, max_digit_ok = S::DecodeCB63("z");
    let wide, wide_ok = S::DecodeCB63("Ezzzzzzzzzz");
    let wrapped, wrapped_ok = S::DecodeCB63("zzzzzzzzzzz");
    assert(one_ok && one == 1);
    assert(max_digit_ok && max_digit == 63);
    assert(wide_ok && wide == 18446744073709551615);
    assert(wrapped_ok && wrapped == 18446744073709551615);

    let empty, empty_ok = S::DecodeCB63("");
    let padded, padded_ok = S::DecodeCB63("--0");
    let invalid, invalid_ok = S::DecodeCB63("*");
    assert(empty_ok && empty == 0);
    assert(padded_ok && padded == 1);
    assert(!invalid_ok && invalid == 0);

    let round_trip, round_trip_ok = S::DecodeCB63(S::EncodeCB63(9223372036854775807, 1));
    assert(round_trip_ok && round_trip == 9223372036854775807);
    print("Gotro Goose S CB63 tests: ok");
}
