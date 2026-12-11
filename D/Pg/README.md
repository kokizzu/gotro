# PostgreSQL pools in Goose

`Pg::Adapter` is the existing blocking, single-connection interface. For
asynchronous Goose HTTP handlers, `goose-postgres` v0.0.10 provides `pg.pool`,
a connection pool owned by one `goose-http` worker. Keep one `pg::Ticket` in
each request's state and call `pg::query` on every event; it returns
`pg::WAITS` while the exchange waits and resumes the same request on `WAKE`.

```goose
import http from "github.com/kaitk/goose-http@v0.5.16";
import pg from "github.com/kaitk/goose-postgres@v0.0.10";
import pg.pool;

struct RequestState {
    ticket: pg::Ticket = pg::Ticket { .. },
}

fn query_route(ev: http::Event, st: RequestState&, out: http::Reply, db: pg::Pool&) {
    var value: i64 = 0;
    let rows = pg::query(db, st.ticket, out, ev.kind, ev.data, 5000, "SELECT $1::bigint", 42) { row =>
        value = pg::int(row, 0);
    };
    if rows == pg::WAITS { return; }
    if rows == pg::FAILS {
        http::respond(out, 503, "text/plain", db.reason);
        return;
    }
    var body: u8[>..] = [];
    format(body, value);
    http::respond(out, 200, "text/plain", body);
}

thread_fn worker(cfg: http::Config, db_cfg: pg::Config) {
    var db = pg::pool(db_cfg, 4); // per worker; account for workers × pool size
    let err = http::serve(cfg, RequestState { .. }) { ev, st, out =>
        query_route(ev, st, out, db);
    };
    pg::close(db);
    http::report(err);
}
```

Set `http::Config.mail_slots` and `max_waiting` to nonzero values. Size the
pool per worker so `workers × pool size` stays within the database's connection
budget. The pool opens connections as requests need them, queues requests when
all slots are busy, and reconnects when an idle connection has been closed.
Close it after `http::serve` returns. The local integration test covers two
concurrent requests on one connection, reuse, reconnect after an idle peer
close, and clean shutdown.

This pool handles one query per route, with up to eight parameters and text
rows. The upstream implementation caps each query response at 64 KiB, does not
resolve hostnames on the event loop, and currently has no TLS support; use an
IP address or Unix socket. The blocking `Pg::Adapter` remains the option for
transactions, TLS, and the existing synchronous query/session helpers.
