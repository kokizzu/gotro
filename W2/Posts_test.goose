import std;
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import json;
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import L from "../L";
import M from "../M";
import S from "../S";
import X from "../X";
import W2 from "../W2";
import W2Http from "./http";

fn main() {
    let fixture = L::ReadFile("W/posts_bool_parity.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line in lines {
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 2);
        let value = if fields[0] == "@empty@" { "" } else { fields[0] };
        assert(W2::PostsGetBool(value) == (fields[1] == "true"));
        cases++;
    }
    assert(cases == 9);
    print("Gotro Goose W.Posts.GetBool parity: ok");
}
