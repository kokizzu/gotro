import std;
import A from "../../A";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import tls from "github.com/kaitk/goose-tls@v0.0.6";
import http.client;
import json;
import os;
import B from "../../B";
import F from "../../F";
import I from "../../I";
import S from "../../S";
import X from "../../X";
import Es from ".";

fn main() {
    var port_text: u8[>..] = [];
    assert(env("GOTRO_ES_TEST_PORT", port_text));
    var port: i64 = 0;
    for byte in port_text {
        assert(byte >= '0' && byte <= '9');
        port = port * 10 + (byte - '0');
    }
    assert(port > 0 && port < 65536);
    let base_url = str("http://127.0.0.1:", port);

    var session = http::session(2000);
    let ping, ping_error = Es::EsPing(session, base_url);
    assert(ping_error.code == 0 && ping.status == 200);
    let invalid_ping, invalid_ping_error = Es::EsPing(session, str(base_url, "/invalid"));
    assert(invalid_ping_error.call == "Elasticsearch ping JSON" && invalid_ping.status == 200);
    let status_ping, status_ping_error = Es::EsPing(session, str(base_url, "/status"));
    assert(status_ping_error.code == 0 && status_ping.status == 503);
    var search_request, search_request_ok = X::AnyMapFromJson("{\"size\":10,\"query\":{\"match\":{\"title\":\"goose\"}}}");
    assert(search_request_ok);
    var ids = A::NewStringList();
    var sources = A::NewStringList();
    let response, error = Es::EsQueryAny(session, base_url, "catalog", search_request) { id, source =>
        A::StringListPush(ids, id);
        A::StringListPush(sources, source);
        false
    };
    assert(error.code == 0 && response.status == 200);
    assert(A::StringListLen(ids) == 2 && A::StringListAt(ids, 0) == "1" && A::StringListAt(ids, 1) == "2");
    assert(A::StringListAt(sources, 0) == "{\"title\":\"Goose\",\"active\":true,\"nested\":{\"score\":2.5},\"tags\":[\"jazz\",\"search\"]}");
    assert(A::StringListAt(sources, 1) == "{\"quote\":\"a\\nb\",\"unicode\":\"世界\"}");

    var stopped = 0;
    let stopped_response, stopped_error = Es::EsQueryRaw(session, base_url, "catalog", "{\"query\":{\"match\":{\"title\":\"goose\"}}}") { id, source =>
        stopped++;
        true
    };
    assert(stopped_error.code == 0 && stopped_response.status == 200 && stopped == 1);

    Es::EsClose(session);
    print("Gotro Goose Elasticsearch local HTTP integration test: ok");
}
