import std;
import A from "../A";
import B from "../B";
import binary;
import F from "../F";
import I from "../I";
import json;
import math;
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import S from "../S";
import X from "../X";

fn main() {
    let u: u64 = 123;
    let i: i64 = -123;
    let f: f64 = 12.75;
    assert(X::ToU(u) == 123 && X::ToU(i) == (i as! u64));
    assert(X::ToU(12.75) == 12 && X::ToU(" 123 ") == 123 && X::ToU("1.25e2") == 125);
    assert(X::ToByte(258) == 2 && X::ToByte("258") == 2 && X::ToByte(true) == 1);
    assert(X::ToI(i) == -123 && X::ToI(u) == 123 && X::ToI(12.75) == 12);
    assert(X::ToI("-12.75") == -12 && X::ToI("bad") == 0);
    assert(X::ToF(f) == 12.75 && X::ToF(i) == -123.0 && X::ToF(".5") == 0.5);
    assert(X::ToS("word") == "word" && X::ToS(i) == "-123");
    assert(X::ToS(u) == "123" && X::ToS(f) == "12.75" && X::ToS(true) == "true");
    assert(X::ToBool(true) && !X::ToBool(0) && X::ToBool(1.5));
    assert(!X::ToBool(" FALSE ") && !X::ToBool("n") && !X::ToBool("0"));
    assert(X::ToBool("off") && X::ToBool("yes"));

    assert(X::ToJson("a\"b") == "\"a\\\"b\"");
    assert(X::ToJson(i) == "-123" && X::ToJson(f) == "12.75");
    assert(X::ToJson(true) == "true");
    let infinity: f64 = INF;
    assert(X::ToJson(infinity) == "");

    print("Gotro Goose X conversion tests: ok");
}
