import std;
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import json;
import B from "../B";
import F from "../F";
import I from "../I";
import L from "../L";
import A from "../A";
import M from "../M";
import S from "../S";
import X from "../X";
import http from "github.com/kaitk/goose-http@v0.5.10";
import W2Http from "./http";
import W2 from "../W2";

fn main() {
    let fixture = L::ReadFile("W2/testdata/fiber_route_constraint_parity.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line in lines {
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 4);
        let request_text = str("GET /constraint/", fields[2], " HTTP/1.1\r\nHost: example.test\r\n\r\n");
        let request, status = http::parse(request_text);
        assert(status == 200);
        let route = str("/constraint/:value<", fields[1], ">");
        let want = fields[3] == "true";
        var compiled_route = W2::CompileFiberRoute(route);
        assert(compiled_route.Valid);
        let got = W2::RouteMatchesCompiled(request, "GET", compiled_route);
        if got != want { print("Fiber route constraint mismatch: ", fields[0], " constraint=", fields[1], " value=", fields[2], " got=", got, " want=", want); }
        assert(got == want);
        cases++;
    }
    assert(cases == 119);

    let nested_alternative = W2::CompileFiberRoute("/constraint/:value<regex(foo(a|ab)\\b-bar)>");
    assert(!nested_alternative.Valid);
    assert(find(nested_alternative.Error, "nested alternatives") >= 0);
    let nested_alternative_at_edge = W2::CompileFiberRoute("/constraint/:value<regex((a|ab)\\b-c)>");
    assert(!nested_alternative_at_edge.Valid);
    assert(find(nested_alternative_at_edge.Error, "nested alternatives") >= 0);

    let inline_flag_route = W2::CompileFiberRoute("/constraint/:value<regex((?i)^ab$|cd)>");
    assert(inline_flag_route.Valid);
    for value in ["Ab", "CD"] {
        let request_text = str("GET /constraint/", value, " HTTP/1.1\r\nHost: example.test\r\n\r\n");
        let request, status = http::parse(request_text);
        assert(status == 200);
        assert(W2::RouteMatchesCompiled(request, "GET", inline_flag_route));
    }
}
