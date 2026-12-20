import std;
import A from "../../A";
import http from "github.com/kaitk/goose-http@v0.5.10";
import tls from "github.com/kaitk/goose-tls@v0.0.6";
import http.client;
import json;
import Es from ".";

fn main() {
    assert(Es::EsIndexExpressionValid("catalog"));
    assert(Es::EsIndexExpressionValid("catalog-2026,archive_1,logs.*"));
    assert(Es::EsIndexExpressionValid(""));
    assert(!Es::EsIndexExpressionValid("catalog/_search"));
    assert(!Es::EsIndexExpressionValid("catalog?pretty=true"));

    let index_url, index_url_ok = Es::EsSearchURL("http://127.0.0.1:9200", "catalog");
    let wildcard_url, wildcard_url_ok = Es::EsSearchURL("http://127.0.0.1:9200/", "catalog*,archive");
    let all_url, all_url_ok = Es::EsSearchURL("https://search.example", "");
    let _, invalid_url_ok = Es::EsSearchURL("http://127.0.0.1:9200", "bad/name");
    assert(index_url_ok && index_url == "http://127.0.0.1:9200/catalog/_search");
    assert(wildcard_url_ok && wildcard_url == "http://127.0.0.1:9200/catalog*,archive/_search");
    assert(all_url_ok && all_url == "https://search.example/_search" && !invalid_url_ok);
    let ping_url, ping_url_ok = Es::es_ping_url("http://127.0.0.1:9200/");
    let _, invalid_ping_url_ok = Es::es_ping_url("");
    assert(ping_url_ok && ping_url == "http://127.0.0.1:9200/" && !invalid_ping_url_ok);

    var fields:  u8[>..] = [];
    var payload: u8[>..] = [];
    var request = http::ClientRequest { lines: fields, payload: payload };
    http::body(request, "application/json", "{\"query\":{\"match\":{\"title\":\"goose\"}}}");
    let url, url_ok = http::parse_url(index_url);
    assert(url_ok);
    var wire: u8[>..] = [];
    http::write_request(wire, "POST", url, request);
    assert(find(wire, "POST /catalog/_search HTTP/1.1\r\n") == 0);
    assert(find(wire, "Content-Type: application/json\r\n") >= 0);
    assert(find(wire, "\r\n\r\n{\"query\":{\"match\":{\"title\":\"goose\"}}}") >= 0);

    var session = http::session(1000);
    let failed, error = Es::EsSearchRaw(session, "http://bad host:9200", "catalog", "{}");
    assert(error.call == "url" && failed.status == 0);
    let failed_ping, ping_error = Es::EsPing(session, "http://bad host:9200");
    assert(ping_error.call == "url" && failed_ping.status == 0);
    Es::EsClose(session);
    print("Gotro Goose Elasticsearch REST tests: ok");
}
