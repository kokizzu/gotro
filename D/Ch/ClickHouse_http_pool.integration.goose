import std;
import A from "../../A";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import tls from "github.com/kaitk/goose-tls@v0.0.6";
import http.client;
import S from "../../S";
import Ch from "../Ch";

struct ClickHousePoolHTTPState {
    ticket:     Ch::ClickHouseHTTPPoolTicket = Ch::ClickHouseHTTPPoolTicket { .. },
    active:     bool                         = false,
    query_kind: i32                          = 0,
}

fn clickhouse_pool_http_route(
    ev: http::Event, st: ClickHousePoolHTTPState&, out: http::Reply, pool: http::Lane,
) {
    if ev.kind == http::REQUEST {
        st.active = false;
        if ev.req.target == "/health" {
            http::respond(out, 200, "text/plain", "ready");
            return;
        }
        if ev.req.target == "/db" { st.query_kind = 0; }
        else if ev.req.target == "/http-error" { st.query_kind = 1; }
        else if ev.req.target == "/sql-error" { st.query_kind = 2; }
        else {
            http::respond(out, 404, "text/plain", "not found");
            return;
        }
        st.active = true;
    }
    if !st.active { return; }

    let query = if ev.kind != http::REQUEST { "" }
        else if st.query_kind == 1 { "SELECT http_error" }
        else if st.query_kind == 2 { "SELECT sql_error" }
        else { "SELECT 42" };
    let response = Ch::ClickHouseHTTPPoolQuery(pool, ev, out, st.ticket, query, 10000);
    if response.error.code != 0 {
        st.active = false;
        if ev.kind != http::CLOSED {
            http::respond(out, response.error.code as i32, "text/plain", response.body);
        }
        return;
    }
    if response.complete {
        st.active = false;
        let response_error = Ch::ClickHouseHTTPPoolResponseError(response);
        if response_error.code != 0 {
            http::respond(out, 502, "text/plain", response_error.call);
            return;
        }
        http::respond(out, response.status, "text/plain", response.body);
    }
}

thread_fn clickhouse_pool_http_worker(cfg: http::Config, pool: http::Lane) {
    let err = http::serve(cfg, ClickHousePoolHTTPState { .. }) { ev, st, out =>
        clickhouse_pool_http_route(ev, st, out, pool);
    };
    http::report(err);
}

fn main() {
    var database_port_text: u8[>..] = [];
    assert(env("GOTRO_CLICKHOUSE_POOL_DB_PORT", database_port_text));
    var database_port: i64 = 0;
    for byte in database_port_text {
        assert(byte >= '0' && byte <= '9');
        database_port = database_port * 10 + (byte - '0');
    }
    assert(database_port > 0 && database_port < 65536);

    var http_port_text: u8[>..] = [];
    assert(env("GOTRO_CLICKHOUSE_POOL_HTTP_PORT", http_port_text));
    var http_port: i64 = 0;
    for byte in http_port_text {
        assert(byte >= '0' && byte <= '9');
        http_port = http_port * 10 + (byte - '0');
    }
    assert(http_port > 0 && http_port < 65536);

    let pool, pool_ok = Ch::ClickHouseHTTPPoolOpen(
        false, "127.0.0.1", database_port, "analytics", "tester", "secret", 2, 8, 5000,
    );
    assert(pool_ok);
    var cfg = http::Config {
        port:        http_port as i32,
        workers:     1,
        mail_slots:  64,
        mail_size:   Ch::ClickHouseHTTPPoolMaxReplyBytes as i32,
        max_waiting: 32,
        ..
    };
    http::stop_on_signals();
    http::run(cfg, pool, clickhouse_pool_http_worker);
    Ch::ClickHouseHTTPPoolClose(pool);
}
