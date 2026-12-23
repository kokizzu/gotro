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

const ROUTE_MOVED:       u8 = 1;
const ROUTE_AFTER_MOVED: u8 = 2;
const ROUTE_ASK:         u8 = 3;
const ROUTE_AFTER_ASK:   u8 = 4;
const ROUTE_DELAY_A:     u8 = 5;
const ROUTE_DELAY_B:     u8 = 6;
const ROUTE_DELAY_C:     u8 = 7;
const ROUTE_OVERFLOW:    u8 = 8;
const ROUTE_TIMEOUT:     u8 = 9;
const ROUTE_RECOVER:     u8 = 10;
const ROUTE_PING:        u8 = 11;
const ROUTE_MGET:        u8 = 12;
const ROUTE_CROSSSLOT:   u8 = 13;

struct RedisClusterPoolHTTPState {
    ticket: Rd::RedisPoolTicket = Rd::RedisPoolTicket { .. },
    route:  u8                  = 0,
}

struct RedisClusterPoolWorkerConfig {
    seed_port:   i64,
    pool_size:   i64,
    max_waiters: i64,
}

fn redis_cluster_pool_http_route(
    ev:   http::Event, state: RedisClusterPoolHTTPState&, out: http::Reply,
    pool: Rd::RedisEventPool&,
) {
    if ev.kind == http::REQUEST && ev.req.target == "/health" {
        http::respond(out, 200, "text/plain", "ready");
        return;
    }
    if ev.kind == http::REQUEST && ev.req.target == "/stats" {
        var waiting: u8[>..] = [];
        format_int(waiting, pool.waiting);
        http::respond(out, 200, "text/plain", waiting);
        return;
    }
    if ev.kind == http::REQUEST {
        if ev.req.target == "/moved" { state.route = ROUTE_MOVED; }
        else if ev.req.target == "/after-moved" { state.route = ROUTE_AFTER_MOVED; }
        else if ev.req.target == "/ask" { state.route = ROUTE_ASK; }
        else if ev.req.target == "/after-ask" { state.route = ROUTE_AFTER_ASK; }
        else if ev.req.target == "/delay-a" { state.route = ROUTE_DELAY_A; }
        else if ev.req.target == "/delay-b" { state.route = ROUTE_DELAY_B; }
        else if ev.req.target == "/delay-c" { state.route = ROUTE_DELAY_C; }
        else if ev.req.target == "/overflow" { state.route = ROUTE_OVERFLOW; }
        else if ev.req.target == "/timeout" { state.route = ROUTE_TIMEOUT; }
        else if ev.req.target == "/recover" { state.route = ROUTE_RECOVER; }
        else if ev.req.target == "/ping" { state.route = ROUTE_PING; }
        else if ev.req.target == "/mget" { state.route = ROUTE_MGET; }
        else if ev.req.target == "/crossslot" { state.route = ROUTE_CROSSSLOT; }
        else {
            http::respond(out, 404, "text/plain", "not found");
            return;
        }
    }
    var args:    const u8[:][>..] = [];
    var wait_ms: i64              = 3000;
    if state.route == ROUTE_MOVED || state.route == ROUTE_AFTER_MOVED {
        args = ["GET", "pool:{moved}:value"];
    } else if state.route == ROUTE_ASK || state.route == ROUTE_AFTER_ASK {
        args = ["GET", "pool:{ask}:value"];
    } else if state.route == ROUTE_DELAY_A {
        args = ["GET", "delay-a"];
    } else if state.route == ROUTE_DELAY_B {
        args = ["GET", "delay-b"];
    } else if state.route == ROUTE_DELAY_C {
        args = ["GET", "delay-c"];
    } else if state.route == ROUTE_OVERFLOW {
        args = ["GET", "overflow"];
    } else if state.route == ROUTE_TIMEOUT {
        args = ["GET", "timeout"];
        wait_ms = 200;
    } else if state.route == ROUTE_RECOVER {
        args = ["GET", "recover"];
    } else if state.route == ROUTE_PING {
        args = ["PING"];
    } else if state.route == ROUTE_MGET {
        args = ["MGET", "multi:{same}:left", "multi:{same}:right"];
    } else if state.route == ROUTE_CROSSSLOT {
        args = ["MGET", "multi:{left}:value", "multi:{right}:value"];
    } else {
        http::respond(out, 500, "text/plain", "Redis Cluster pool route state is invalid");
        return;
    }
    var result = Rd::RedisPoolResponse { .. };
    if state.route == ROUTE_PING {
        var no_keys: i64[>..] = [];
        result = Rd::RedisClusterPoolRequestKeys(pool, state.ticket, ev, out, args, no_keys, wait_ms);
    } else if state.route == ROUTE_MGET || state.route == ROUTE_CROSSSLOT {
        var key_indexes: i64[>..] = [1, 2];
        result = Rd::RedisClusterPoolRequestKeys(pool, state.ticket, ev, out, args, key_indexes, wait_ms);
    } else {
        result = Rd::RedisClusterPoolRequest(pool, state.ticket, ev, out, args, 1, wait_ms);
    }
    if result.waiting { return; }
    if !result.complete {
        http::respond(out, 500, "text/plain", "Redis Cluster pool returned an incomplete ticket");
        return;
    }
    if result.error.code != 0 {
        let status = if result.error.code >= 400 && result.error.code <= 599 { result.error.code as! i32 } else { 502 };
        http::respond(out, status, "text/plain", result.error.call);
        return;
    }
    http::respond(out, 200, "application/octet-stream", result.reply);
}

thread_fn redis_cluster_pool_http_worker(cfg: http::Config, worker_cfg: RedisClusterPoolWorkerConfig) {
    var pool = Rd::RedisEventPool { .. };
    let open_error = Rd::RedisClusterPoolOpen(
        pool, "127.0.0.1", worker_cfg.seed_port, "cluster-pass",
        worker_cfg.pool_size, worker_cfg.max_waiters, 1000,
    );
    assert(open_error.code == 0 && pool.cluster && pool.nodes.len > 0 && pool.ranges.len > 0);
    var retry_node_index: i64 = -1;
    for index in pool.nodes.len {
        let _, is_literal = http::literal(pool.nodes[index].host[..pool.nodes[index].host_len]);
        if !is_literal && pool.nodes[index].resolved_count > 0 {
            retry_node_index = index;
            break;
        }
    }
    assert(retry_node_index >= 0 && pool.nodes[retry_node_index].resolved_count <= Rd::RedisPoolResolvedMax);
    var unreachable_address: u8[16] = [0; 16];
    assert(http::net_resolve("127.0.0.2", unreachable_address) == 1);
    let node .= pool.nodes[retry_node_index];
    let retained_addresses = if node.resolved_count < Rd::RedisPoolResolvedMax {
        node.resolved_count
    } else { Rd::RedisPoolResolvedMax - 1 };
    var address_index = retained_addresses;
    while address_index > 0 {
        let source = (address_index - 1) * 16;
        let destination = address_index * 16;
        for byte in 16 { node.resolved[destination + byte] = node.resolved[source + byte]; }
        address_index--;
    }
    for byte in 16 { node.resolved[byte] = unreachable_address[byte]; }
    if node.resolved_count < Rd::RedisPoolResolvedMax { node.resolved_count++; }
    let error = http::serve(cfg, RedisClusterPoolHTTPState { .. }) { ev, state, out =>
        redis_cluster_pool_http_route(ev, state, out, pool);
    };
    Rd::RedisPoolClose(pool);
    http::report(error);
}

fn main() {
    var seed_port_text:   u8[>..] = [];
    var http_port_text:   u8[>..] = [];
    var pool_size_text:   u8[>..] = [];
    var max_waiters_text: u8[>..] = [];
    assert(env("GOTRO_REDIS_CLUSTER_POOL_SEED_PORT", seed_port_text));
    assert(env("GOTRO_REDIS_CLUSTER_POOL_HTTP_PORT", http_port_text));
    assert(env("GOTRO_REDIS_CLUSTER_POOL_SIZE", pool_size_text));
    assert(env("GOTRO_REDIS_CLUSTER_POOL_WAITERS", max_waiters_text));
    let seed_port, seed_ok = S::AsI(seed_port_text);
    let http_port, http_ok = S::AsI(http_port_text);
    let pool_size, pool_ok = S::AsI(pool_size_text);
    let max_waiters, waiters_ok = S::AsI(max_waiters_text);
    assert(seed_ok && seed_port > 0 && seed_port < 65536);
    assert(http_ok && http_port > 0 && http_port < 65536);
    assert(pool_ok && pool_size > 0 && pool_size <= Rd::RedisPoolMaxConnections);
    assert(waiters_ok && max_waiters > 0 && max_waiters <= Rd::RedisPoolMaxWaiters);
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
    http::run(cfg, RedisClusterPoolWorkerConfig {
        seed_port:   seed_port,
        pool_size:   pool_size,
        max_waiters: max_waiters,
        ..
    }, redis_cluster_pool_http_worker);
}
