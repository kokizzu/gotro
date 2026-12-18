import std;
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import L from "../L";
import S from "../S";
import X from "../X";
import W2Http from "./http";
import W2HttpServer from "./http/server";
import W2HttpServeContent from "./http/server/servecontent";

fn main() {
    let fixture = L::ReadFile("W2/testdata/net_http_parse_form.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line in lines {
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 8);
        let content_type: u8[>..] = if fields[3] == "-" { "" } else { str("Content-Type: ", fields[3], "\r\n") };
        let request_text = str(
            fields[1], " ", fields[2], " HTTP/1.1\r\nHost: example.test\r\n",
            content_type, "\r\n",
        );
        var req = http::Request { .. };
        var status: i64 = 0;
        if fields[0] == "partial-malformed-query" {
            req, status = W2HttpServer::ParseRequest(request_text);
        } else {
            let parsed, parse_status = http::parse(request_text);
            req = parsed;
            status = parse_status;
        }
        if status != 200 {
            print("ParseForm request failed to parse: ", fields[0], " status=", status);
            assert(false);
        }
        let body: u8[>..] = if fields[4] == "-" { "" } else { fields[4] };
        let form, post_form, valid = W2Http::RequestParseForm(req, body);
        let form_json, form_json_valid = X::AnyToJson(form);
        let post_form_json, post_form_json_valid = X::AnyToJson(post_form);
        assert(form_json_valid && post_form_json_valid);
        if valid != (fields[7] == "true") || form_json != fields[5] || post_form_json != fields[6] {
            print(
                "ParseForm mismatch for ", fields[0], ": valid=", valid,
                " Form=", form_json, " PostForm=", post_form_json,
            );
        }
        assert(valid == (fields[7] == "true"));
        assert(form_json == fields[5]);
        assert(post_form_json == fields[6]);
        cases++;
    }
    assert(cases == 15);
    print("Gotro Goose net/http Request.ParseForm parity: ok");
}
