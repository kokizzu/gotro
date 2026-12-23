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
}
