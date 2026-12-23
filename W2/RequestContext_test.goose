import std;
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import L from "../L";
import M from "../M";
import S from "../S";
import W2 from "../W2";
import X from "../X";
import W2Http from "./http";

fn main() {
    let fixture = L::ReadFile("W2/testdata/request_context_cookie.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "\t");
        assert(fields.len == 4);
        let request_text = S::Replace(S::Replace(S::Replace(fields[1], "\\r\\n", "\r\n"), "\\t", "\t"), "@TAB", "\t");
        let req, status = http::parse(request_text);
        assert(status == 200);
        let value, found = W2::RequestCookie(req, fields[2]);
        if fields[3] == "@none" {
            assert(!found);
        } else {
            let expected = S::Replace(fields[3], "@TAB", "\t");
            assert(found && value == expected);
        }
        cases++;
    }
    assert(cases == 5);
    print("Gotro request cookie parity: ", cases, " cases ok");
}
