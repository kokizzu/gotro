import std;
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.16";
import pg from "github.com/kaitk/goose-postgres@v0.0.10";
import pg.pool;

struct PgPoolHTTPState {
    ticket: pg::Ticket = pg::Ticket { .. },
}

fn pg_pool_http_route(ev: http::Event, st: PgPoolHTTPState&, out: http::Reply, db: pg::Pool&) {
    if ev.kind == http::REQUEST && ev.req.target == "/health" {
        http::respond(out, 200, "text/plain", "ready");
        return;
    }

    var answer: i64 = 0;
    let rows = pg::query(db, st.ticket, out, ev.kind, ev.data, 5000, "SELECT $1::bigint", 42) { row =>
        answer = pg::int(row, 0);
    };
    if rows == pg::WAITS { return; }
    if rows == pg::FAILS {
        http::respond(out, 503, "text/plain", db.reason);
        return;
    }
    var body: u8[>..] = [];
    format(body, answer);
    http::respond(out, 200, "text/plain", body);
}

thread_fn pg_pool_http_worker(cfg: http::Config, db_cfg: pg::Config) {
    var db = pg::pool(db_cfg, 1);
    let err = http::serve(cfg, PgPoolHTTPState { .. }) { ev, st, out =>
        pg_pool_http_route(ev, st, out, db);
    };
    pg::close(db);
    http::report(err);
}

fn main() {
    var db_url: u8[>..] = [];
    assert(env("GOTRO_PG_POOL_URL", db_url));
    let db_cfg, db_valid = pg::parse_url(db_url);
    assert(db_valid);

    var port_text: u8[>..] = [];
    assert(env("GOTRO_PG_POOL_HTTP_PORT", port_text));
    var port: i64 = 0;
    for byte in port_text {
        assert(byte >= '0' && byte <= '9');
        port = port * 10 + (byte - '0');
    }
    assert(port > 0 && port < 65536);

    var cfg = http::Config {
        port:        port as i32,
        workers:     1,
        mail_slots:  16,
        max_waiting: 16,
        ..
    };
    http::stop_on_signals();
    http::run(cfg, db_cfg, pg_pool_http_worker);
}
