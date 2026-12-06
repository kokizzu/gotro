import std;
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import pg from "github.com/kaitk/goose-postgres@v0.0.10";
import Pg from ".";
import os;

fn main() {
    var port_text: u8[>..] = [];
    assert(env("GOTRO_PG_TEST_PORT", port_text));
    var port: i64 = 0;
    for byte in port_text {
        assert(byte >= '0' && byte <= '9');
        port = port * 10 + (byte - '0');
    }
    assert(port > 0 && port < 65536);

    var adapter = Pg::Adapter { .. };
    let url = str("postgres://gotro@127.0.0.1:", port, "/gotro?sslmode=disable");
    let connect_errors = Pg::Connect(adapter, url, 2000);
    assert(connect_errors.len == 0);

    var params = pg::Params { .. };
    pg::param(params, 42);
    var rows_seen = 0;
    var answer = 0;
    let row_count, query_errors = Pg::Query(adapter, "SELECT $1::bigint AS answer", params) { row =>
        assert(Pg::FieldCount(row) == 1);
        assert(!Pg::IsNull(row, 0));
        answer = Pg::Int(row, 0);
        rows_seen++;
    };
    assert(query_errors.len == 0 && row_count == 1 && rows_seen == 1 && answer == 42);
    assert(!Pg::InTransaction(adapter));

    let exec_count, exec_errors = Pg::Exec(adapter, "SELECT $1::bigint AS answer", params);
    assert(exec_errors.len == 0 && exec_count == 1);
    Pg::Close(adapter);
    print("Gotro Goose PostgreSQL local peer integration test: ok");
}
