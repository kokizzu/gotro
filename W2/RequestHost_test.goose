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

fn main() {
    let fixture = L::ReadFile("W2/testdata/net_http_valid_request_host.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 3);
        assert(fields[2] == "true" || fields[2] == "false");
        let host = S::Replace(S::Replace(fields[1], "\\r", "\r"), "\\n", "\n");
        let want = fields[2] == "true";
        let got = W2Http::ValidRequestHost(host);
        if got != want {
            print("ValidRequestHost mismatch for ", fields[0], ": ", host, " got=", got, " want=", want);
            assert(false);
        }

        var proxy_wire: u8[>..] = [];
        let proxy_ok = W2Http::WriteProxyRequest(
            proxy_wire, "GET", "http", "/path", host, "Go-http-client/1.1", [], "", false, false,
        );
        assert(proxy_ok == want);
        if want { assert(proxy_wire.len > 0); }
        else { assert(proxy_wire.len == 0); }
        cases++;
    }
    assert(cases == 18);
    print("Gotro Goose net/http request host parity: ", cases, " cases ok");
}
