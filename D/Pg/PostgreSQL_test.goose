import std;
import A from "../../A";
import F from "../../F";
import L from "../../L";
import T from "../../T";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import pg from "github.com/kaitk/goose-postgres@v0.0.10";
import Pg from ".";
import os;

fn main() {
    let config, valid = pg::parse_url("postgres://gotro:secret@127.0.0.1:5432/gotro?sslmode=disable");
    assert(valid);
    assert(config.host == "127.0.0.1");
    assert(config.port == 5432);
    assert(config.user == "gotro");
    assert(config.password == "secret");
    assert(config.database == "gotro");

    let _, tls_unsupported = pg::parse_url("postgres://gotro:secret@127.0.0.1:5432/gotro?sslmode=require");
    assert(!tls_unsupported);

    var adapter = Pg::Adapter { .. };
    assert(!Pg::InTransaction(adapter));
    let connect_errors = Pg::Connect(adapter, "postgres://gotro:secret@127.0.0.1:1/gotro?sslmode=disable", 50);
    assert(connect_errors.len > 0);

    let _, exec_errors = Pg::Exec(adapter, "SELECT 1");
    assert(exec_errors.len > 0);

    var rows_seen = 0;
    let _, query_errors = Pg::Query(adapter, "SELECT 1") { row => rows_seen++; };
    assert(query_errors.len > 0 && rows_seen == 0);

    var params = pg::Params { .. };
    pg::param(params, 7);
    pg::param(params, "seven");
    let _, parameter_errors = Pg::Exec(adapter, "SELECT $1::bigint, $2::text", params);
    assert(parameter_errors.len > 0);
    Pg::Close(adapter);

    print("Gotro Goose PostgreSQL URL tests: ok");
}
