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
import W2 from "../W2";
import W2Http from "./http";
import W2HttpServer from "./http/server";
import W2HttpServeContent from "./http/server/servecontent";
import X from "../X";

fn main() {
    let fixture = L::ReadFile("W/query_params_parity.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line in lines {
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 5);
        let request_text = str("GET ", fields[0], " HTTP/1.1\r\nHost: example.test\r\n\r\n");
        let req, status = W2HttpServer::ParseRequest(request_text);
        assert(status == 200);
        let got = W2::RequestQuery(req, fields[1]);
        let want: u8[>..] = if fields[2] == "@empty@" || fields[2] == "@absent@" { "" } else { fields[2] };
        if got != want {
            print("W.QueryParams fixture mismatch: target=", fields[0], " name=", fields[1], " actual=", got, " expected=", want);
        }
        assert(got == want);
        assert(W2::RequestQueryHas(req, fields[1]) == (fields[4] == "true"));
        let values = W2::RequestQueryValues(req, fields[1]);
        if fields[3] == "-" {
            assert(A::StringListLen(values) == 0);
        } else {
            let expected_values = S::Split(fields[3], ",");
            assert(A::StringListLen(values) == expected_values.len);
            for value_index in expected_values.len {
                let expected = if expected_values[value_index] == "@empty@" { "" } else { expected_values[value_index] };
                assert(A::StringListAt(values, value_index) == expected);
            }
        }
        cases++;
    }
    assert(cases == 20);
    print("Gotro Goose W.QueryParams parity: ok");
}
