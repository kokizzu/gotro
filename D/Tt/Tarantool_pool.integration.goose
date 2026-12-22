import std;
import A from "../../A";
import B from "../../B";
import F from "../../F";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import I from "../../I";
import S from "../../S";
import .TtPool;
import Tt from "../Tt";
import X from "../../X";

struct TarantoolPoolWorkerConfig {
    database_port: i64,
}

struct TarantoolPoolHTTPState {
    ticket: Tt::TarantoolPoolTicket = Tt::TarantoolPoolTicket { .. },
}

fn tarantool_pool_http_route(
    ev: http::Event, state: TarantoolPoolHTTPState&, out: http::Reply, pool: Tt::TarantoolPool&,
) {
    if ev.kind == http::REQUEST && ev.req.target == "/health" {
        http::respond(out, 200, "text/plain", "ready");
        return;
    }
    if ev.kind == http::REQUEST && ev.req.target != "/ping"
        && ev.req.target != "/timeout" && ev.req.target != "/bad-sync"
        && ev.req.target != "/disconnect" && ev.req.target != "/value" {
        http::respond(out, 404, "text/plain", "not found");
        return;
    }
    let timeout_ms = if ev.kind == http::REQUEST && ev.req.target == "/timeout" { 100 } else { 5000 };
    let response = Tt::TarantoolPoolRequest(
        pool, state.ticket, ev, out, if ev.kind == http::REQUEST { 0x40 } else { 0 },
        if ev.kind == http::REQUEST { "\x80" } else { "" }, timeout_ms,
    );
    if response.waiting { return; }
    if !response.complete { return; }
    if response.error.code != 0 {
        let status = if response.error.code >= 400 && response.error.code <= 599 {
            response.error.code as! i32
        } else { 502 };
        http::respond(out, status, "text/plain", response.error.call);
        return;
    }
    if ev.req.target == "/value" && response.body != "\x80" {
        http::respond(out, 502, "text/plain", "Tarantool response body was not retained");
        return;
    }
    http::respond(out, 200, "text/plain", "ok");
}

thread_fn tarantool_pool_http_worker(cfg: http::Config, worker_cfg: TarantoolPoolWorkerConfig) {
    var database_host: u8[>..] = [];
    assert(env("GOTRO_TARANTOOL_POOL_DB_HOST", database_host));
    var pool = Tt::TarantoolPool { .. };
    let pool_ok = Tt::TarantoolPoolOpen(
        pool, database_host, worker_cfg.database_port, "pool-user", "pool-password", 2, 2,
    );
    assert(pool_ok);
    assert(pool.resolved_count > 0 && pool.resolved_count < 8);
    var unreachable_address: u8[16] = [0; 16];
    assert(http::net_resolve("127.0.0.2", unreachable_address) == 1);
    var address_index = pool.resolved_count;
    while address_index > 0 {
        let source = (address_index - 1) * 16;
        let destination = address_index * 16;
        for byte in 16 { pool.resolved[destination + byte] = pool.resolved[source + byte]; }
        address_index--;
    }
    for byte in 16 { pool.resolved[byte] = unreachable_address[byte]; }
    pool.resolved_count++;
    let err = http::serve(cfg, TarantoolPoolHTTPState { .. }) { ev, state, out =>
        tarantool_pool_http_route(ev, state, out, pool);
    };
    Tt::TarantoolPoolClose(pool);
    http::report(err);
}

fn main() {
    var database_port_text: u8[>..] = [];
    var http_port_text:     u8[>..] = [];
    assert(env("GOTRO_TARANTOOL_POOL_DB_PORT", database_port_text));
    assert(env("GOTRO_TARANTOOL_POOL_HTTP_PORT", http_port_text));
    var database_port: i64 = 0;
    var http_port:     i64 = 0;
    for byte in database_port_text {
        assert(byte >= '0' && byte <= '9');
        database_port = database_port * 10 + (byte - '0');
    }
    for byte in http_port_text {
        assert(byte >= '0' && byte <= '9');
        http_port = http_port * 10 + (byte - '0');
    }
    assert(database_port > 0 && database_port < 65536);
    assert(http_port > 0 && http_port < 65536);

    var cfg = http::Config {
        port:        http_port as i32,
        workers:     1,
        mail_slots:  64,
        mail_size:   32,
        max_waiting: 32,
        max_conns:   16,
        ..
    };
    http::stop_on_signals();
    http::run(cfg, TarantoolPoolWorkerConfig { database_port: database_port, .. }, tarantool_pool_http_worker);
}
