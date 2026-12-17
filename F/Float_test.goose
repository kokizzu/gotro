import std;
import F from "../F";

fn main() {
    assert(F::If(true, 1.5) == 1.5 && F::If(false, 1.5) == 0.0);
    assert(F::IfElse(true, 1.5, 2.5) == 1.5 && F::IfElse(false, 1.5, 2.5) == 2.5);
    assert(F::ToS(3.1284) == "3.1284");
    assert(F::ToS(1.0) == "1");
    assert(F::ToS(1e20) == "100000000000000000000");
    assert(F::ToS(1e-7) == "0.0000001");
    assert(F::ToS(1.7e308) != "+Inf");
    assert(F::ToS(-1.7e308) != "-Inf");
    let large_positive = F::ToStr(1.7e308);
    let parsed_positive, positive_ok = parse_flt(large_positive);
    assert(positive_ok && parsed_positive == 1.7e308);
    let large_negative = F::ToStr(-1.7e308);
    let parsed_negative, negative_ok = parse_flt(large_negative);
    assert(negative_ok && parsed_negative == -1.7e308);
    let positive_infinity = 1.7e308 + 1.7e308;
    let negative_infinity = -1.7e308 - 1.7e308;
    assert(F::ToStr(positive_infinity) == "+Inf");
    assert(F::ToStr(negative_infinity) == "-Inf");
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
    print("Gotro Goose F tests: ok");
}
