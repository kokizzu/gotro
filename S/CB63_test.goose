import std;
import A from "../A";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import S from "../S";

fn main() {
    assert(S::MaxStrLenCB63 == 11);
    assert(S::ModCB63[0] == 0);
    assert(S::ModCB63[1] == 64);
    assert(S::ModCB63[10] == 1152921504606846976);
    assert(S::ModCB63[11] == 9223372036854775808);
    assert(S::EncodeCB63(0, 1) == "-");
    assert(S::EncodeCB63(11, 1) == "A");
    assert(S::EncodeCB63(1, 3) == "--0");
    assert(S::EncodeCB63(63, 1) == "z");
    assert(S::EncodeCB63(64, 1) == "0-");
    assert(S::EncodeCB63(64, 0) == "0-");
    assert(S::EncodeCB63(18446744073709551615, 11) == "Ezzzzzzzzzz");
    assert(S::EncodeCB63Int64(-1, 3) == "---");

    let one, one_ok = S::DecodeCB63("0");
    let max_digit, max_digit_ok = S::DecodeCB63("z");
    let wide, wide_ok = S::DecodeCB63("Ezzzzzzzzzz");
    let wrapped, wrapped_ok = S::DecodeCB63("zzzzzzzzzzz");
    let signed_max, signed_max_ok = S::DecodeCB63Int64("6zzzzzzzzzz");
    let signed_wrapped, signed_wrapped_ok = S::DecodeCB63Int64("Ezzzzzzzzzz");
    assert(one_ok && one == 1);
    assert(max_digit_ok && max_digit == 63);
    assert(wide_ok && wide == 18446744073709551615);
    assert(wrapped_ok && wrapped == 18446744073709551615);
    assert(signed_max_ok && signed_max == 9223372036854775807);
    assert(signed_wrapped_ok && signed_wrapped == -1);

    let empty, empty_ok = S::DecodeCB63("");
    let padded, padded_ok = S::DecodeCB63("--0");
    let invalid, invalid_ok = S::DecodeCB63("*");
    assert(empty_ok && empty == 0);
    assert(padded_ok && padded == 1);
    assert(!invalid_ok && invalid == 0);

    let round_trip, round_trip_ok = S::DecodeCB63(S::EncodeCB63(9223372036854775807, 1));
    assert(round_trip_ok && round_trip == 9223372036854775807);
    assert(S::RandomCB63(0).len == S::MaxStrLenCB63);
    let random_cb63 = S::RandomCB63(3);
    assert(random_cb63.len == 3 * S::MaxStrLenCB63);
    for index in 3 {
        let _, random_chunk_ok = S::DecodeCB63(random_cb63[index * S::MaxStrLenCB63..index * S::MaxStrLenCB63 + S::MaxStrLenCB63]);
        assert(random_chunk_ok);
    }
    var generator = S::CB63Generator { .. };
    S::InitCB63Generator(generator, 100);
    let generated_first = S::RandomCB63WithGenerator(generator, 3);
    let generated_second = S::RandomCB63WithGenerator(generator, 3);
    assert(generated_first.len == 3 * S::MaxStrLenCB63 && generated_second.len == generated_first.len);
    let first_suffix, first_suffix_ok = S::DecodeCB63(generated_first[2 * S::MaxStrLenCB63..]);
    let second_suffix, second_suffix_ok = S::DecodeCB63(generated_second[2 * S::MaxStrLenCB63..]);
    assert(first_suffix_ok && second_suffix_ok && first_suffix == 101 && second_suffix == 102);
    let random_only = S::RandomCB63WithGenerator(generator, 1);
    assert(random_only.len == S::MaxStrLenCB63);
    let generated_zero_count = S::RandomCB63WithGenerator(generator, 0);
    let zero_count_suffix, zero_count_suffix_ok = S::DecodeCB63(generated_zero_count);
    assert(zero_count_suffix_ok && zero_count_suffix == 103);
    var overflow_generator = S::CB63Generator { .. };
    S::InitCB63Generator(overflow_generator, 9223372036854775806);
    let max_counter_id = S::RandomCB63WithGenerator(overflow_generator, 2);
    let max_counter_suffix, max_counter_ok = S::DecodeCB63(max_counter_id[S::MaxStrLenCB63..]);
    assert(max_counter_ok && max_counter_suffix == 9223372036854775807);
    let wrapped_counter_id = S::RandomCB63WithGenerator(overflow_generator, 2);
    assert(wrapped_counter_id[S::MaxStrLenCB63..] == "-----------");
    var negative_seed_generator = S::CB63Generator { .. };
    S::InitCB63Generator(negative_seed_generator, -7);
    let negative_seed_id = S::RandomCB63WithGenerator(negative_seed_generator, 0);
    let negative_seed_suffix, negative_seed_ok = S::DecodeCB63(negative_seed_id);
    assert(negative_seed_ok && negative_seed_suffix == 1);
    print("Gotro Goose S CB63 tests: ok");
}
