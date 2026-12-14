import std;
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.16";
import pg from "github.com/kaitk/goose-postgres@v0.0.10";
import tls from "github.com/kaitk/goose-tls@v0.0.6";
import .PgPool;

struct PoolTestState {
    ticket: pg::Ticket = pg::Ticket { .. },
}

// pool_test_route is an event-loop handler that keeps all response rows in the
// current exchange. The pool owns one set of sockets per worker, while each
// request owns its Ticket in the HTTP connection slot.
fn pool_test_route(ev: http::Event, st: PoolTestState&, out: http::Reply, db: pg::Pool&) {
    var body: u8[>..] = [];
    let count = pg::query(db, st.ticket, out, ev.kind, ev.data, 5000, "SELECT $1::bigint", 42) { row =>
        format(body, pg::int(row, 0), "\n");
    };
    if count == pg::WAITS { return; }
    if count == pg::FAILS {
        http::respond(out, 503, "text/plain", db.reason);
        return;
    }
    http::respond(out, 200, "text/plain", body);
}

fn main() {
    let config, valid = pg::parse_url("postgres://gotro@127.0.0.1:5432/gotro?sslmode=disable");
    assert(valid);
    var db = pg::pool(config, 2);
    pg::close(db);
    print("Gotro Goose PostgreSQL pool API tests: ok");
}
