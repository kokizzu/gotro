import std;
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import S from "../S";
import X from "../X";

fn main() {
    var integers: i64[2] = [9, 8];
    assert(X::FromMsgp("\x92\x01\x02", integers));
    assert(integers[0] == 1 && integers[1] == 2);

    var strings: const u8[:][2] = ["old", "value"];
    assert(X::FromMsgp("\x92\xA1x\xA1y", strings));
    assert(strings[0] == "x" && strings[1] == "y");

    var booleans: bool[2] = [false, true];
    assert(X::FromMsgp("\x92\xC3\xC2", booleans));
    assert(booleans[0] && !booleans[1]);

    var nested: i64[2][2] = [[9, 8], [7, 6]];
    assert(X::FromMsgp("\x92\x92\x01\x02\x92\x03\x04", nested));
    assert(nested[0][0] == 1 && nested[0][1] == 2 && nested[1][0] == 3 && nested[1][1] == 4);

    var short: i64[2] = [9, 8];
    assert(X::FromMsgp("\x91\x02", short));
    assert(short[0] == 2 && short[1] == 8);

    var long: i64[2] = [9, 8];
    assert(!X::FromMsgp("\x93\x02\x0A\x63", long));
    assert(long[0] == 9 && long[1] == 8);

    var nil: i64[2] = [9, 8];
    assert(X::FromMsgp("\xC0", nil));
    assert(nil[0] == 9 && nil[1] == 8);

    var unchanged: i64[2] = [9, 8];
    assert(!X::FromMsgp("\x01", unchanged));
    assert(unchanged[0] == 9 && unchanged[1] == 8);

    var malformed: i64[2] = [9, 8];
    assert(!X::FromMsgp("\x92\x01\xD9", malformed));
    assert(malformed[0] == 1 && malformed[1] == 8);

    var trailing: i64[2] = [9, 8];
    assert(X::FromMsgp("\x92\x02\x03\x01", trailing));
    assert(trailing[0] == 2 && trailing[1] == 3);

    var three: i64[3] = [9, 8, 7];
    assert(X::FromMsgp("\x93\x01\x02\x03", three));
    assert(three[0] == 1 && three[1] == 2 && three[2] == 3);

    var short_three: i64[3] = [9, 8, 7];
    assert(X::FromMsgp("\x92\x02\x03", short_three));
    assert(short_three[0] == 2 && short_three[1] == 3 && short_three[2] == 7);

    var long_three: i64[3] = [9, 8, 7];
    assert(!X::FromMsgp("\x94\x02\x03\x04\x05", long_three));
    assert(long_three[0] == 9 && long_three[1] == 8 && long_three[2] == 7);

    var nested_three: i64[3][3] = [[9, 8, 7], [6, 5, 4], [3, 2, 1]];
    assert(X::FromMsgp("\x93\x93\x01\x02\x03\x93\x04\x05\x06\x93\x07\x08\x09", nested_three));
    assert(nested_three[0][0] == 1 && nested_three[0][1] == 2 && nested_three[0][2] == 3);
    assert(nested_three[1][0] == 4 && nested_three[1][1] == 5 && nested_three[1][2] == 6);
    assert(nested_three[2][0] == 7 && nested_three[2][1] == 8 && nested_three[2][2] == 9);

    var four: i64[4] = [9, 8, 7, 6];
    assert(X::FromMsgp("\x94\x01\x02\x03\x04", four));
    assert(four[0] == 1 && four[1] == 2 && four[2] == 3 && four[3] == 4);
}
