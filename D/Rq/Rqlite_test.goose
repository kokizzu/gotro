import std;
import A from "../../A";
import base64;
import http from "github.com/kaitk/goose-http@v0.5.10";
import tls from "github.com/kaitk/goose-tls@v0.0.6";
import http.client;
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import S from "../../S";
import Rq from ".";

fn main() {
    assert(Rq::RqliteURL("http://127.0.0.1:4001/", "/db/query") == "http://127.0.0.1:4001/db/query");
    assert(Rq::RqliteURL("http://db.example/prefix", "/db/execute") == "http://db.example/prefix/db/execute");
    assert(Rq::RqliteURL("http://db.example?token=x", "/db/query").len == 0);
    assert(Rq::RqliteURL("http://db.example/#fragment", "/db/query").len == 0);

    let authorization, auth_ok = Rq::RqliteBasicAuthorization("tester", "p@ss");
    assert(auth_ok && authorization == "Basic dGVzdGVyOnBAc3M=");
    let _, bad_auth_ok = Rq::RqliteBasicAuthorization("user:name", "password");
    assert(!bad_auth_ok);

    assert(Rq::RqliteStatementsJSONValid("[\"SELECT 1\"]"));
    assert(Rq::RqliteStatementsJSONValid("[]"));
    assert(!Rq::RqliteStatementsJSONValid("{\"sql\":\"SELECT 1\"}"));
    assert(!Rq::RqliteStatementsJSONValid("[\"SELECT 1\""));

    assert(Rq::RqliteResponseError(200, "{\"results\":[{\"columns\":[\"n\"],\"values\":[[1]]}]}", "query").code == 0);
    assert(Rq::RqliteResponseError(200, "{\"results\":[{\"error\":\"incomplete input\"}]}", "execute").code != 0);
    assert(Rq::RqliteResponseError(200, "{\"results\":[{\"error_v2\":{\"message\":\"no such table\"}}]}", "execute").code != 0);
    assert(Rq::RqliteResponseError(401, "{}", "query").code == 401);
    assert(Rq::RqliteResponseError(200, "not json", "query").code != 0);

    print("Gotro Goose rqlite REST tests: ok");
}
