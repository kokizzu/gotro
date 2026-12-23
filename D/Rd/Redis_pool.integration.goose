import std;
import A from "../../A";
import B from "../../B";
import base64;
import binary;
import dictionary;
import F from "../../F";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import http.socket;
import I from "../../I";
import json;
import M from "../../M";
import os;
import S from "../../S";
import X from "../../X";
import .RedisPool;
import Rd from "../Rd";

struct RedisPoolHTTPState {
    ticket: Rd::RedisPoolTicket = Rd::RedisPoolTicket { .. },
}

struct RedisPoolWorkerConfig {
    database_port: i64,
    pool_size:     i64,
    max_waiters:   i64,
}

fn redis_pool_http_route(
    ev: http::Event, state: RedisPoolHTTPState&, out: http::Reply, pool: Rd::RedisEventPool&,
) {
    let target = ev.req.target;
    if ev.kind == http::REQUEST && target == "/health" {
        http::respond(out, 200, "text/plain", "ready");
        return;
    }
    if ev.kind == http::REQUEST && target == "/stats" {
        var waiting: u8[>..] = [];
        format_int(waiting, pool.waiting);
        http::respond(out, 200, "text/plain", waiting);
        return;
    }
    var args:    const u8[:][>..] = [];
    var wait_ms: i64              = 3000;
    if target == "/simple" {
        args = ["PING"];
    } else if target == "/nested" {
        args = ["LRANGE", "items", "0", "-1"];
    } else if starts_with(target, "/delay/") {
        args.push("PING");
        args.push(target[7..]);
    } else if target == "/timeout" {
        args = ["PING", "timeout"];
        wait_ms = 200;
    } else if target == "/malformed" {
        args = ["PING", "malformed"];
    } else if target == "/recover" {
        args = ["PING", "recovered"];
    } else {
        if ev.kind == http::REQUEST {
            http::respond(out, 404, "text/plain", "not found");
            return;
        }
    }
    let result = Rd::RedisPoolRequest(pool, state.ticket, ev, out, args, wait_ms);
    if result.waiting { return; }
    if !result.complete {
        http::respond(out, 500, "text/plain", "Redis pool returned an incomplete non-waiting ticket");
        return;
    }
    if result.error.code != 0 {
        let status = if result.error.code >= 400 && result.error.code <= 599 { result.error.code as! i32 } else { 502 };
        http::respond(out, status, "text/plain", result.error.call);
        return;
    }
    http::respond(out, 200, "application/octet-stream", result.reply);
}

thread_fn redis_pool_http_worker(cfg: http::Config, worker_cfg: RedisPoolWorkerConfig) {
    var database_host: u8[>..] = [];
    assert(env("GOTRO_REDIS_POOL_DB_HOST", database_host));
    var pool = Rd::RedisEventPool { .. };
    let opened = Rd::RedisPoolOpen(
        pool, database_host, worker_cfg.database_port, "pool-pass", 3,
        worker_cfg.pool_size, worker_cfg.max_waiters,
    );
    assert(opened);
    assert(pool.resolved_count > 0 && pool.resolved_count <= Rd::RedisPoolResolvedMax);
    var unreachable_address: u8[16] = [0; 16];
    assert(http::net_resolve("127.0.0.2", unreachable_address) == 1);
    let retained_addresses = if pool.resolved_count < Rd::RedisPoolResolvedMax {
        pool.resolved_count
    } else { Rd::RedisPoolResolvedMax - 1 };
    var address_index = retained_addresses;
    while address_index > 0 {
        let source = (address_index - 1) * 16;
        let destination = address_index * 16;
        for byte in 16 { pool.resolved[destination + byte] = pool.resolved[source + byte]; }
        address_index--;
    }
    for byte in 16 { pool.resolved[byte] = unreachable_address[byte]; }
    if pool.resolved_count < Rd::RedisPoolResolvedMax { pool.resolved_count++; }
    let error = http::serve(cfg, RedisPoolHTTPState { .. }) { ev, state, out =>
        redis_pool_http_route(ev, state, out, pool);
    };
    Rd::RedisPoolClose(pool);
    http::report(error);
}

fn main() {
    var database_port_text: u8[>..] = [];
    var http_port_text:     u8[>..] = [];
    var pool_size_text:     u8[>..] = [];
    var max_waiters_text:   u8[>..] = [];
    assert(env("GOTRO_REDIS_POOL_DB_PORT", database_port_text));
    assert(env("GOTRO_REDIS_POOL_HTTP_PORT", http_port_text));
    assert(env("GOTRO_REDIS_POOL_SIZE", pool_size_text));
    assert(env("GOTRO_REDIS_POOL_WAITERS", max_waiters_text));
    let database_port, database_ok = S::AsI(database_port_text);
    let http_port, http_ok = S::AsI(http_port_text);
    let pool_size, pool_size_ok = S::AsI(pool_size_text);
    let max_waiters, max_waiters_ok = S::AsI(max_waiters_text);
    assert(database_ok && database_port > 0 && database_port < 65536);
    assert(http_ok && http_port > 0 && http_port < 65536);
    assert(pool_size_ok && pool_size > 0 && pool_size <= Rd::RedisPoolMaxConnections);
    assert(max_waiters_ok && max_waiters > 0 && max_waiters <= Rd::RedisPoolMaxWaiters);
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
    http::run(cfg, RedisPoolWorkerConfig {
        database_port: database_port,
        pool_size:     pool_size,
        max_waiters:   max_waiters,
        ..
    }, redis_pool_http_worker);
}
