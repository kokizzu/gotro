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

    let json_fixture = L::ReadFile("W/posts_json_parity.tsv");
    assert(json_fixture.len > 0);
    let json_lines = S::Split(json_fixture, "\n");
    var json_cases = 0;
    for line in json_lines {
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 4);
        let source: u8[>..] = if fields[1] == "@empty@" { "" } else { fields[1] };
        let want_valid = fields[2] == "true";
        var encoded: u8[>..] = [];
        var valid = false;
        if fields[0] == "map" {
            let value, ok = W2::PostsGetJsonMap(source);
            valid = ok;
            let json_value, json_ok = X::AnyToJson(value);
            if json_ok { encoded.append(json_value); }
            assert(json_ok);
        } else if fields[0] == "strarr" {
            let value, ok = W2::PostsGetJsonStrArr(source);
            valid = ok;
            encoded.append(A::ToJson(value));
        } else if fields[0] == "intarr" {
            let value, ok = W2::PostsGetJsonIntArr(source);
            valid = ok;
            encoded.append(A::ToJson(value));
        } else if fields[0] == "objarr" {
            let value, ok = W2::PostsGetJsonObjArr(source);
            valid = ok;
            let json_value, json_ok = X::AnyToJson(value);
            if json_ok { encoded.append(json_value); }
            assert(json_ok);
        } else { assert(false); }
        assert(valid == want_valid);
        if encoded != fields[3] {
            print("W.Posts JSON fixture mismatch: helper=", fields[0], " input=", source, " actual=", encoded, " expected=", fields[3]);
        }
        assert(encoded == fields[3]);
        json_cases++;
    }
    assert(json_cases == 32);
    print("Gotro Goose W.Posts JSON helper parity: ok");

    let fields_fixture = L::ReadFile("W/posts_fields_parity.tsv");
    assert(fields_fixture.len > 0);
    let fields_lines = S::Split(fields_fixture, "\n");
    var fields_cases = 0;
    for line in fields_lines {
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 5);
        let content_type = fields[1];
        let content_header: u8[>..] = if content_type.len == 0 { "" } else { str("Content-Type: ", content_type, "\r\n") };
        let req_text = str(
            fields[0], " /posts HTTP/1.1\r\nHost: example.test\r\n", content_header, "\r\n",
        );
        let req, status = http::parse(req_text);
        assert(status == 200);
        let body = S::Replace(fields[2], "\\r\\n", "\r\n");
        let value, valid = W2Http::RequestPostFields(req, body);
        assert(valid == (fields[3] == "true"));
        let encoded, encoded_valid = X::AnyToJson(value);
        assert(encoded_valid && encoded == fields[4]);
        fields_cases++;
    }
    assert(fields_cases == 6);
    print("Gotro Goose W.Posts.FromContext parity: ok");
}
