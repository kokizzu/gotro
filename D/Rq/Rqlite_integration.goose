import std;
import A from "../../A";
import base64;
import http from "github.com/kaitk/goose-http@v0.5.10";
import tls from "github.com/kaitk/goose-tls@v0.0.6";
import http.client;
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import os;
import Rq from ".";
import S from "../../S";

fn main() {
    var port_text: u8[>..] = [];
    assert(env("GOTRO_RQLITE_TEST_PORT", port_text));
    var port: i64 = 0;
    for byte in port_text {
        assert(byte >= '0' && byte <= '9');
        port = port * 10 + (byte - '0');
    }
    assert(port > 0 && port < 65536);
    let base_url = str("http://127.0.0.1:", port);
    var session = http::session(2000);

    let created, create_error = Rq::RqliteExecuteRaw(session, base_url,
        "[\"CREATE TABLE songs(id INTEGER PRIMARY KEY, name TEXT)\",\"INSERT INTO songs(name) VALUES(?)\"]",
        "tester", "p@ss");
    assert(create_error.code == 0 && created.status == 200 && created.body == "{\"results\":[{\"rows_affected\":0},{\"last_insert_id\":7,\"rows_affected\":1}]}");

    let query, query_error = Rq::RqliteQueryRaw(session, base_url,
        "[[\"SELECT id,name FROM songs WHERE id=?\",7]]");
    assert(query_error.code == 0 && query.status == 200);

    let failed_query, sql_error = Rq::RqliteQueryRaw(session, base_url, "[\"SELECT * FROM missing\"]");
    assert(failed_query.status == 200 && sql_error.code != 0 && sql_error.call == "rqlite database result");

    let unauthorized, auth_error = Rq::RqliteExecuteRaw(session, base_url, "[\"SELECT 1\"]", "tester", "p@ss");
    assert(unauthorized.status == 401 && auth_error.code == 401);

    let rejected, invalid_error = Rq::RqliteExecuteRaw(session, base_url, "not json");
    assert(rejected.status == 0 && invalid_error.call == "rqlite statements JSON");

    Rq::RqliteClose(session);
    print("Gotro Goose rqlite local HTTP integration test: ok");
}
