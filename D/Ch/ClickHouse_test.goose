import std;
import http from "github.com/kaitk/goose-http@v0.5.10";
import tls from "github.com/kaitk/goose-tls@v0.0.6";
import http.client;
import Ch from "../Ch";

fn main() {
    assert(Ch::ClickHouseURL(false, "localhost", 8123, "") == "http://localhost:8123/");
    assert(Ch::ClickHouseURL(false, "localhost", 8123, "analytics") == "http://localhost:8123/?database=analytics");
    assert(Ch::ClickHouseURL(false, "localhost", 8123, "metrics zone") == "http://localhost:8123/?database=metrics+zone");
    assert(Ch::ClickHouseURL(false, "localhost", 8123, "db/a&b") == "http://localhost:8123/?database=db%2Fa%26b");
    assert(Ch::ClickHouseURL(true, "::1", 8443, "analytics") == "https://[::1]:8443/?database=analytics");
    assert(Ch::ClickHouseURL(true, "[::1]", 8443, "analytics") == "https://[::1]:8443/?database=analytics");

    var fields:  u8[>..] = [];
    var payload: u8[>..] = [];
    var req = http::ClientRequest { lines: fields, payload: payload };
    Ch::ClickHouseRequest(req, "default", "key", "SELECT 1");
    assert(req.refused.len == 0);
    assert(req.media == "text/plain");
    assert(req.payload == "SELECT 1");
    assert(find(req.lines, "X-ClickHouse-User: default\r\n") >= 0);
    assert(find(req.lines, "X-ClickHouse-Key: key\r\n") >= 0);

    let url_text = Ch::ClickHouseURL(false, "127.0.0.1", 8123, "analytics");
    let url, valid = http::parse_url(url_text);
    assert(valid);
    var wire: u8[>..] = [];
    http::write_request(wire, "POST", url, req);
    assert(find(wire, "POST /?database=analytics HTTP/1.1\r\n") == 0);
    assert(find(wire, "\r\n\r\nSELECT 1") >= 0);

    var bad_fields:  u8[>..] = [];
    var bad_payload: u8[>..] = [];
    var bad_req = http::ClientRequest { lines: bad_fields, payload: bad_payload };
    Ch::ClickHouseRequest(bad_req, "bad\r\nuser", "", "SELECT 1");
    assert(bad_req.refused == "header");

    var ok_response = http::ClientResponse { status: 200, .. };
    var failed_response = http::ClientResponse { status: 500, .. };
    // The helper reports HTTP status only; ClickHouse may put SQL errors in a 200 body.
    ok_response.body.append("Code: syntax error");
    assert(Ch::ClickHouseHTTPStatusOk(ok_response));
    assert(!Ch::ClickHouseHTTPStatusOk(failed_response));

    var session = http::session(1000);
    let failed_query, query_error = Ch::ClickHouseQuery(session, false, "bad host", 8123, "analytics", "default", "key", "SELECT 1");
    assert(query_error.call == "url" && query_error.code != 0);
    assert(failed_query.status == 0);
    Ch::ClickHouseClose(session);
    print("Gotro Goose ClickHouse HTTP request tests: ok");
}
