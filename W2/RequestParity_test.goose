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

fn main() {
    let fixture = L::ReadFile("W2/testdata/request_metadata_parity.txt");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var case_count = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 4);
        let want_first_path = if fields[2] == "-" { "" } else { fields[2] };
        let request_text = str(fields[0], " ", fields[1], " HTTP/1.1\r\nHost: example.test\r\n\r\n");
        let req, status = http::parse(request_text);
        assert(status == 200);
        assert(W2::RequestURL(req) == fields[1]);
        assert(W2::RequestFirstPath(req) == want_first_path);
        assert(W2::RequestIsAjax(req) == (fields[3] == "true"));
        case_count++;
    }
    assert(case_count == 8);
}
