import std;
import A from "../A";
import D from "../D";
import S from "../S";
import json;
import os;

fn main() {
    assert(D::WhereIn(["a", "b"]) == " IN ('a','b')");
    assert(D::WhereIn(["O'Brien"]) == " IN ('O&apos;Brien')");
    assert(D::WhereInStrIds(["1", "2"]) == " IN ('1','2')");
    assert(D::WhereInIds([1, 2]) == " IN ('1','2')");

    var no_strings:  const u8[:][>..] = [];
    var no_integers: i64[>..]         = [];
    assert(D::WhereIn(no_strings) == " IN ('')");
    assert(D::WhereInStrIds(no_strings) == " IN ('0')");
    assert(D::WhereInIds(no_integers) == " IN ('0')");
    print("Gotro Goose D query helper tests: ok");
}
