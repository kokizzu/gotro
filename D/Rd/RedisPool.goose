// A worker-local, event-loop-driven RESP2 pool for standalone or Cluster Redis.
// Use one pool per Goose HTTP worker; the existing RedisSession keeps its
// blocking standalone and Cluster APIs.
import std;
import http from "github.com/kaitk/goose-http@v0.5.10";
import http.socket;
import S from "../../S";

namespace Rd;

// Pool tickets are stored inline in HTTP request state, so cap each request
// and reply at 64 KiB rather than reserving RedisSession's 64 MiB maximum per
// concurrent HTTP exchange.
const RedisPoolMaxFrameBytes: i64 = 65536;
const RedisPoolWireBytes:     i64 = 4096;
const RedisPoolMaxArrayItems: i64 = 1000000;
const RedisPoolMaxDepth:      i64 = 64;

// RedisPoolReplyFrameEnd returns the byte after one complete RESP2 value,
// zero when more input is needed, and -1 for malformed or over-limit input.
fn RedisPoolReplyFrameEnd(data: const u8[:], offset: i64) -> i64 {
    return redis_pool_reply_frame_end(data, offset, 0);
}

recursive fn redis_pool_reply_frame_end(data: const u8[:], offset: i64, depth: i64) -> i64 {
    if offset < 0 || offset >= data.len { return if offset == data.len { 0 } else { -1 }; }
    if depth > RedisPoolMaxDepth { return -1; }
    let marker = data[offset];
    if marker != '+' && marker != '-' && marker != ':' && marker != '$' && marker != '*' {
        return -1;
    }
    let line_end = redis_pool_line_end(data, offset + 1);
    if line_end == 0 { return 0; }
    if line_end < 0 { return -1; }
    let line = data[offset + 1..line_end];
    if marker == '+' || marker == '-' { return line_end + 2; }
    let count, valid = S::AsI(line);
    if !valid { return -1; }
    if marker == ':' { return line_end + 2; }
    if marker == '$' {
        if count == -1 { return line_end + 2; }
        if count < 0 || count > RedisPoolMaxFrameBytes { return -1; }
        let value_start = line_end + 2;
        let frame_end = value_start + count + 2;
        if frame_end > data.len { return 0; }
        if data[value_start + count] != '\r' || data[value_start + count + 1] != '\n' {
            return -1;
        }
        return frame_end;
    }
    if count == -1 { return line_end + 2; }
    if count < 0 || count > RedisPoolMaxArrayItems { return -1; }
    var child = line_end + 2;
    for _ in count {
        let next = redis_pool_reply_frame_end(data, child, depth + 1);
        if next <= 0 { return next; }
        child = next;
    }
    return child;
}

// Returns the CR position, zero for an incomplete line, and -1 for a bare LF
// or a CR followed by a non-LF byte.
fn redis_pool_line_end(data: const u8[:], start: i64) -> i64 {
    if start > data.len { return 0; }
    for index in start..data.len {
        if data[index] == '\n' {
            if index == start || data[index - 1] != '\r' { return -1; }
            return index - 1;
        }
        if data[index] == '\r' && index + 1 < data.len && data[index + 1] != '\n' {
            return -1;
        }
    }
    return 0;
}

const RedisPoolMaxConnections: i64 = 128;
const RedisPoolMaxWaiters:     i64 = 65536;
const RedisPoolResolvedMax:    i64 = 8;

let REDIS_POOL_CLOSED:     u8 = 0;
let REDIS_POOL_CONNECTING: u8 = 1;
let REDIS_POOL_READY:      u8 = 2;
let REDIS_POOL_WRITING:    u8 = 3;
let REDIS_POOL_READING:    u8 = 4;

let REDIS_POOL_TICKET_NEW:      u8 = 0;
let REDIS_POOL_TICKET_QUEUED:   u8 = 1;
let REDIS_POOL_TICKET_OWNED:    u8 = 2;
let REDIS_POOL_TICKET_FINISHED: u8 = 3;

let REDIS_POOL_STAGE_NONE:    u8 = 0;
let REDIS_POOL_STAGE_AUTH:    u8 = 1;
let REDIS_POOL_STAGE_SELECT:  u8 = 2;
let REDIS_POOL_STAGE_COMMAND: u8 = 3;
let REDIS_POOL_STAGE_ASKING:  u8 = 4;

let REDIS_POOL_MAIL_TAG: i32 = 0x7264;
const RedisPoolMaxRedirects: i64 = 8;

struct RedisPoolSlot {
    socket:         http::Socket      = http::Socket { .. },
    phase:          u8                = REDIS_POOL_CLOSED,
    address_index:  i64               = 0,
    owner:          http::MailAddress = http::MailAddress { .. },
    host:           u8[256]           = [0; 256],
    length:         i64               = 0,
    port:           i64               = 0,
    resolved:       u8[16 * RedisPoolResolvedMax],
    resolved_count: i64 = 0,
    resolve_error:  i32 = 0,
}

struct RedisPoolNode {
    port:           i64     = 0,
    host:           u8[256] = [0; 256],
    host_len:       i64     = 0,
    resolved:       u8[16 * RedisPoolResolvedMax],
    resolved_count: i64 = 0,
    resolve_error:  i32 = 0,
}

// One pool belongs to one Goose HTTP worker. Each active command owns a
// separate connection; requests beyond pool_size wait in a bounded FIFO.
root struct RedisEventPool {
    host:           u8[>..] = [],
    port:           i64     = 0,
    password:       u8[>..] = [],
    database:       i64     = 0,
    resolved:       u8[16 * RedisPoolResolvedMax],
    resolved_count: i64                    = 0,
    resolve_error:  i32                    = 0,
    waiting:        i64                    = 0,
    wait_head:      i64                    = 0,
    waiters:        http::MailAddress[>..] = [],
    slots:          RedisPoolSlot[>..]     = [],
    cluster:        bool                   = false,
    nodes:          RedisPoolNode[>..]     = [],
    ranges:         RedisSlotRange[>..]    = [],
    routes:         i64[>..]               = [],
}

// Keep this ticket in the request's HTTP state until it finishes. Its RESP
// request can stay queued, and its reply bytes remain valid for the caller.
struct RedisPoolTicket {
    state:        u8                         = REDIS_POOL_TICKET_NEW,
    connection:   i64                        = -1,
    address:      http::MailAddress          = http::MailAddress { .. },
    wait_ms:      i64                        = 0,
    target_host:  u8[256]                    = [0; 256],
    target_len:   i64                        = 0,
    target_port:  i64                        = 0,
    cluster_slot: i64                        = -1,
    redirects:    i64                        = 0,
    ask_pending:  bool                       = false,
    stage:        u8                         = REDIS_POOL_STAGE_NONE,
    sent:         i64                        = 0,
    request_len:  i64                        = 0,
    response_len: i64                        = 0,
    error:        http::Error                = http::Error { .. },
    send_len:     i64                        = 0,
    reply_len:    i64                        = 0,
    request:      u8[RedisPoolMaxFrameBytes] = [0; RedisPoolMaxFrameBytes],
    reply:        u8[RedisPoolMaxFrameBytes] = [0; RedisPoolMaxFrameBytes],
    wire:         u8[RedisPoolWireBytes]     = [0; RedisPoolWireBytes],
}

struct RedisPoolResponse {
    complete: bool        = false,
    waiting:  bool        = false,
    reply:    const u8[:] = "",
    error:    http::Error = http::Error { .. },
}

// RedisPoolOpen creates a worker-local standalone RESP2 pool. A connection is
// authenticated and SELECTed once when first opened, then reused.
fn RedisPoolOpen(
    pool:     RedisEventPool&, host: const u8[:], port: i64, password: const u8[:],
    database: i64, pool_size: i64, max_waiters: i64,
) -> bool {
    if pool.port != 0 || pool.slots.len != 0 || port <= 0 || port >= 65536
        || database < 0 || pool_size <= 0 || pool_size > RedisPoolMaxConnections
        || max_waiters <= 0 || max_waiters > RedisPoolMaxWaiters {
        return false;
    }
    pool.host.append(if host.len == 0 { RedisDefaultHost } else { host });
    pool.port = port;
    let _, is_literal = http::literal(pool.host);
    if !is_literal {
        let count = http::net_resolve(pool.host, pool.resolved);
        if count > 0 { pool.resolved_count = count; }
        else { pool.resolve_error = -count; }
    }
    pool.password.append(password);
    pool.database = database;
    pool.waiting = 0;
    pool.wait_head = 0;
    for _ in pool_size { pool.slots.push(RedisPoolSlot { .. }); }
    for _ in max_waiters { pool.waiters.push(http::MailAddress { .. }); }
    return true;
}

// RedisClusterPoolOpen performs blocking topology discovery once, then keeps
// the slot ranges in the worker-local event-loop pool. Topology sockets close
// before return; command sockets are opened lazily. MOVED replies update the
// cached slot, while ASK is applied to one command only.
fn RedisClusterPoolOpen(
    pool:      RedisEventPool&, host: const u8[:], port: i64, password: const u8[:],
    pool_size: i64, max_waiters: i64, timeout_ms: i64,
) -> http::Error {
    var topology = RedisSession { .. };
    let topology_error = RedisClusterConnect(topology, host, port, password, 0, "", timeout_ms);
    if topology_error.code != 0 {
        RedisClose(topology);
        return topology_error;
    }
    let opened = RedisPoolOpen(
        pool, topology.seed_host, topology.seed_port, password, 0, pool_size, max_waiters,
    );
    if !opened {
        RedisClose(topology);
        return http::Error { call: "Redis Cluster pool options", code: 22 };
    }
    pool.cluster = true;
    for index in topology.node_connections.len {
        let source = topology.node_connections[index];
        var node = RedisPoolNode { port: source.port, host_len: source.host_len, .. };
        for byte_index in source.host_len { node.host[byte_index] = source.host[byte_index]; }
        redis_pool_resolve_node(node);
        pool.nodes.push(node);
    }
    pool.ranges = copy(topology.slot_ranges);
    pool.routes = copy(topology.slot_routes);
    RedisClose(topology);
    return http::Error { .. };
}

// RedisPoolClose hangs up worker-owned sockets after its event loop exits.
fn RedisPoolClose(pool: RedisEventPool&) {
    for index in pool.slots.len { redis_pool_hangup(pool.slots[index]); }
    pool.waiting = 0;
    pool.wait_head = 0;
    pool.waiters.clear();
    pool.slots.clear();
    pool.nodes.clear();
    pool.ranges.clear();
    pool.routes.clear();
    pool.cluster = false;
    pool.host.clear();
    pool.password.clear();
    pool.port = 0;
    pool.database = 0;
    pool.resolved_count = 0;
    pool.resolve_error = 0;
}

// RedisPoolRequest starts on REQUEST and resumes on WAKE. It sends one RESP2
// command and returns one complete raw RESP2 reply frame. It never retries a
// command after a transport failure; the Cluster API separately retries only
// explicit MOVED/ASK replies, which Redis returns before executing that command.
fn RedisPoolRequest(
    pool: RedisEventPool&, ticket: RedisPoolTicket&, ev: http::Event,
    out:  http::Reply, args: const u8[:][:], wait_ms: i64,
) -> RedisPoolResponse {
    if pool.cluster { return redis_pool_error(ticket, "Use RedisClusterPoolRequest for Cluster commands", 409); }
    return redis_pool_request_at(pool, ticket, ev, out, args, wait_ms, pool.host, pool.port, -1);
}

// RedisClusterPoolRequest sends a single-key Cluster command. key_index
// identifies the key argument in args so the pool can route it without
// guessing command key specifications. The caller passes the effective key,
// including any application prefix, in that argument.
fn RedisClusterPoolRequest(
    pool: RedisEventPool&, ticket: RedisPoolTicket&, ev: http::Event,
    out:  http::Reply, args: const u8[:][:], key_index: i64, wait_ms: i64,
) -> RedisPoolResponse {
    var key_indexes: i64[1] = [key_index];
    return RedisClusterPoolRequestKeys(pool, ticket, ev, out, args, key_indexes, wait_ms);
}

// RedisClusterPoolRequestKeys routes keyless commands to the seed endpoint,
// or routes a command using explicit key argument indexes. Multi-key requests
// are accepted only when every supplied key hashes to the same Cluster slot.
fn RedisClusterPoolRequestKeys(
    pool: RedisEventPool&, ticket: RedisPoolTicket&, ev: http::Event,
    out:  http::Reply, args: const u8[:][:], key_indexes: const i64[:], wait_ms: i64,
) -> RedisPoolResponse {
    if !pool.cluster { return redis_pool_error(ticket, "Redis Cluster pool is not open", 409); }
    if ev.kind == http::REQUEST {
        var slot: i64 = -1;
        if key_indexes.len > 0 {
            for index in key_indexes {
                if index < 0 || index >= args.len {
                    return redis_pool_error(ticket, "Redis Cluster key argument index", 400);
                }
                let key_slot = RedisHashSlot(args[index]);
                if slot >= 0 && slot != key_slot {
                    return redis_pool_error(ticket, "Redis Cluster CROSSSLOT keys hash to different slots", 400);
                }
                slot = key_slot;
            }
        }
        var host: const u8[:] = pool.host;
        var port = pool.port;
        if slot >= 0 {
            let node_index = redis_pool_cluster_route(pool, slot);
            if node_index < 0 || node_index >= pool.nodes.len {
                return redis_pool_error(ticket, "Redis Cluster slot has no owner", 502);
            }
            host = pool.nodes[node_index].host[..pool.nodes[node_index].host_len];
            port = pool.nodes[node_index].port;
        }
        return redis_pool_request_at(
            pool, ticket, ev, out, args, wait_ms, host, port, slot,
        );
    }
    return redis_pool_request_at(pool, ticket, ev, out, args, wait_ms, "", 0, ticket.cluster_slot);
}

fn redis_pool_request_at(
    pool: RedisEventPool&, ticket: RedisPoolTicket&, ev: http::Event,
    out:  http::Reply, args: const u8[:][:], wait_ms: i64,
    host: const u8[:], port: i64, cluster_slot: i64,
) -> RedisPoolResponse {
    if ev.kind == http::REQUEST {
        if ticket.state != REDIS_POOL_TICKET_NEW && ticket.state != REDIS_POOL_TICKET_FINISHED {
            return redis_pool_error(ticket, "Redis pool ticket is already active", 409);
        }
        redis_pool_ticket_reset(ticket);
        if wait_ms <= 0 || wait_ms > 2147483647 {
            return redis_pool_error(ticket, "Redis pool timeout argument", 400);
        }
        let request, valid = RedisCommandRequest(args);
        if !valid || request.len > RedisPoolMaxFrameBytes {
            return redis_pool_error(ticket, "Redis pool command arguments", 400);
        }
        for index in request.len { ticket.request[index] = request[index]; }
        ticket.request_len = request.len;
        ticket.wait_ms = wait_ms;
        ticket.cluster_slot = cluster_slot;
        ticket.redirects = 0;
        ticket.ask_pending = false;
        if !redis_pool_set_target(ticket, host, port) {
            return redis_pool_error(ticket, "Redis pool endpoint", 400);
        }
    } else if ticket.state == REDIS_POOL_TICKET_NEW || ticket.state == REDIS_POOL_TICKET_FINISHED {
        return redis_pool_response(ticket);
    }

    if ev.kind == http::TIMEOUT {
        return redis_pool_down(pool, ticket, "Redis pool timeout", 504);
    }
    if ev.kind == http::CLOSED {
        return redis_pool_down(pool, ticket, "Redis pool client closed", 499);
    }

    if ticket.state == REDIS_POOL_TICKET_QUEUED {
        if ev.kind != http::WAKE { return redis_pool_response(ticket); }
        if ev.tag != REDIS_POOL_MAIL_TAG {
            http::later(out, ticket.wait_ms as i32);
            return redis_pool_response(ticket);
        }
        let connection = redis_pool_handed(ev.data);
        if connection < 0 || connection >= pool.slots.len
            || pool.slots[connection].owner.key != ticket.address.key {
            return redis_pool_response(ticket);
        }
        ticket.connection = connection;
        ticket.state = REDIS_POOL_TICKET_OWNED;
    }

    if ticket.state == REDIS_POOL_TICKET_NEW {
        if !redis_pool_acquire(pool, ticket, out) { return redis_pool_response(ticket); }
    }
    if ticket.state != REDIS_POOL_TICKET_OWNED || !redis_pool_owns(pool, ticket) {
        return redis_pool_error(ticket, "Redis pool ticket lost its connection", 500);
    }
    return redis_pool_drive(pool, ticket, out);
}

fn redis_pool_ticket_reset(ticket: RedisPoolTicket&) {
    ticket.state = REDIS_POOL_TICKET_NEW;
    ticket.connection = -1;
    ticket.address = http::MailAddress { .. };
    ticket.wait_ms = 0;
    ticket.target_len = 0;
    ticket.target_port = 0;
    ticket.cluster_slot = -1;
    ticket.redirects = 0;
    ticket.ask_pending = false;
    ticket.stage = REDIS_POOL_STAGE_NONE;
    ticket.sent = 0;
    ticket.request_len = 0;
    ticket.send_len = 0;
    ticket.reply_len = 0;
    ticket.response_len = 0;
    ticket.error = http::Error { .. };
}

fn redis_pool_set_target(ticket: RedisPoolTicket&, host: const u8[:], port: i64) -> bool {
    if host.len == 0 || host.len > ticket.target_host.len || port <= 0 || port >= 65536 { return false; }
    for index in host.len { ticket.target_host[index] = host[index]; }
    ticket.target_len = host.len;
    ticket.target_port = port;
    return true;
}

fn redis_pool_same_host(node: const RedisPoolNode&, host: const u8[:], port: i64) -> bool {
    if node.port != port || node.host_len != host.len { return false; }
    for index in host.len { if node.host[index] != host[index] { return false; } }
    return true;
}

fn redis_pool_cluster_add_node(pool: RedisEventPool&, host: const u8[:], port: i64) -> i64 {
    for index in pool.nodes.len {
        let node .= pool.nodes[index];
        if redis_pool_same_host(node, host, port) { return index; }
    }
    if host.len == 0 || host.len > RedisMaxNodeHostBytes || port <= 0 || port >= 65536
        || pool.nodes.len >= RedisMaxKnownNodes {
        return -1;
    }
    var node = RedisPoolNode { port: port, host_len: host.len, .. };
    for index in host.len { node.host[index] = host[index]; }
    redis_pool_resolve_node(node);
    pool.nodes.push(node);
    return pool.nodes.len - 1;
}

fn redis_pool_cluster_route(pool: RedisEventPool&, slot: i64) -> i64 {
    for index in 0..(pool.routes.len / 2) {
        if pool.routes[index * 2] == slot { return pool.routes[index * 2 + 1]; }
    }
    for index in pool.ranges.len {
        let range = pool.ranges[index];
        if slot >= range.first_slot && slot <= range.last_slot { return range.node_index; }
    }
    return -1;
}

fn redis_pool_cluster_set_route(pool: RedisEventPool&, slot: i64, node: i64) {
    for index in 0..(pool.routes.len / 2) {
        if pool.routes[index * 2] == slot {
            pool.routes[index * 2 + 1] = node;
            return;
        }
    }
    pool.routes.push(slot);
    pool.routes.push(node);
}

fn redis_pool_response(ticket: RedisPoolTicket&) -> RedisPoolResponse {
    let reply = if ticket.state == REDIS_POOL_TICKET_FINISHED && ticket.response_len > 0 {
        ticket.reply[..ticket.response_len]
    } else { "" };
    return RedisPoolResponse {
        complete: ticket.state == REDIS_POOL_TICKET_FINISHED,
        waiting:  ticket.state == REDIS_POOL_TICKET_QUEUED || ticket.state == REDIS_POOL_TICKET_OWNED,
        reply:    reply,
        error:    ticket.error,
    };
}

fn redis_pool_error(ticket: RedisPoolTicket&, call: const u8[:], code: i32) -> RedisPoolResponse {
    ticket.request_len = 0;
    ticket.reply_len = 0;
    ticket.send_len = 0;
    ticket.response_len = 0;
    ticket.error = http::Error { call: call, code: code };
    ticket.state = REDIS_POOL_TICKET_FINISHED;
    return redis_pool_response(ticket);
}

fn redis_pool_owns(pool: RedisEventPool&, ticket: RedisPoolTicket&) -> bool {
    return ticket.connection >= 0 && ticket.connection < pool.slots.len
        && pool.slots[ticket.connection].owner.key == ticket.address.key;
}

fn redis_pool_acquire(
    pool: RedisEventPool&, ticket: RedisPoolTicket&, out: http::Reply,
) -> bool {
    if ticket.address.key == 0 { ticket.address = http::later(out, ticket.wait_ms as i32); }
    loop {
        var ready = -1;
        var available = -1;
        var abandoned = -1;
        for index in pool.slots.len {
            let slot .= pool.slots[index];
            if slot.owner.key == 0 {
                if slot.phase == REDIS_POOL_READY { ready = index; break; }
                if available < 0 { available = index; }
            } else if abandoned < 0 && !http::mail_live(slot.owner) {
                abandoned = index;
            }
        }
        if abandoned >= 0 {
            redis_pool_hangup(pool.slots[abandoned]);
            pool.slots[abandoned].owner = http::MailAddress { .. };
            continue;
        }
        if ready >= 0 && pool.waiting > 0 {
            redis_pool_release(pool, ready);
            if pool.slots[ready].owner.key != 0 { continue; }
        }
        let connection = if ready >= 0 { ready } else { available };
        if connection >= 0 {
            pool.slots[connection].owner = ticket.address;
            ticket.connection = connection;
            ticket.state = REDIS_POOL_TICKET_OWNED;
            return true;
        }
        break;
    }
    if pool.waiting == pool.waiters.len { redis_pool_forget_gone(pool); }
    if pool.waiting >= pool.waiters.len {
        redis_pool_error(ticket, "Redis pool waiter queue is full", 503);
        return false;
    }
    pool.waiters[(pool.wait_head + pool.waiting) % pool.waiters.len] = ticket.address;
    pool.waiting++;
    ticket.state = REDIS_POOL_TICKET_QUEUED;
    return false;
}

fn redis_pool_forget_gone(pool: RedisEventPool&) {
    var kept = 0;
    for offset in pool.waiting {
        let waiter = pool.waiters[(pool.wait_head + offset) % pool.waiters.len];
        if http::mail_live(waiter) {
            pool.waiters[(pool.wait_head + kept) % pool.waiters.len] = waiter;
            kept++;
        }
    }
    pool.waiting = kept;
}

fn redis_pool_release(pool: RedisEventPool&, connection: i64) {
    let slot .= pool.slots[connection];
    slot.owner = http::MailAddress { .. };
    var number: u8[8] = [0; 8];
    for index in 8 { number[index] = (connection >> (index * 8)) as! u8; }
    while pool.waiting > 0 {
        let waiter = pool.waiters[pool.wait_head];
        let sent = http::mail_send(waiter, REDIS_POOL_MAIL_TAG, number);
        if sent == http::FULL { return; }
        pool.wait_head = (pool.wait_head + 1) % pool.waiters.len;
        pool.waiting--;
        if sent == http::SENT {
            slot.owner = waiter;
            return;
        }
    }
}

fn redis_pool_handed(data: const u8[:]) -> i64 {
    if data.len != 8 { return -1; }
    var connection = 0;
    for index in 8 { connection |= (data[index] as i64) << (index * 8); }
    return connection;
}

fn redis_pool_hangup(slot: RedisPoolSlot&) {
    if slot.phase != REDIS_POOL_CLOSED { http::hangup(slot.socket); }
    slot.socket = http::Socket { .. };
    slot.phase = REDIS_POOL_CLOSED;
}

fn redis_pool_ensure_endpoint(pool: RedisEventPool&, slot: RedisPoolSlot&, ticket: RedisPoolTicket&) {
    var same = slot.length == ticket.target_len && slot.port == ticket.target_port;
    if same {
        for index in ticket.target_len {
            if slot.host[index] != ticket.target_host[index] { same = false; break; }
        }
    }
    if same { return; }
    redis_pool_hangup(slot);
    for index in ticket.target_len { slot.host[index] = ticket.target_host[index]; }
    slot.length = ticket.target_len;
    slot.port = ticket.target_port;
    slot.address_index = 0;
    slot.resolved_count = 0;
    slot.resolve_error = 0;
    if slot.port == pool.port && slot.length == pool.host.len {
        var same_seed = true;
        for index in slot.length {
            if slot.host[index] != pool.host[index] { same_seed = false; break; }
        }
        if same_seed {
            for index in slot.resolved.len { slot.resolved[index] = pool.resolved[index]; }
            slot.resolved_count = pool.resolved_count;
            slot.resolve_error = pool.resolve_error;
            return;
        }
    }
    for index in pool.nodes.len {
        let node .= pool.nodes[index];
        if redis_pool_same_host(node, slot.host[..slot.length], slot.port) {
            for byte_index in slot.resolved.len { slot.resolved[byte_index] = node.resolved[byte_index]; }
            slot.resolved_count = node.resolved_count;
            slot.resolve_error = node.resolve_error;
            return;
        }
    }
    redis_pool_resolve_slot(slot);
}

fn redis_pool_resolve_slot(slot: RedisPoolSlot&) {
    let _, is_literal = http::literal(slot.host[..slot.length]);
    if is_literal { return; }
    let count = http::net_resolve(slot.host[..slot.length], slot.resolved);
    if count > 0 { slot.resolved_count = count; }
    else { slot.resolve_error = -count; }
}

fn redis_pool_resolve_node(node: RedisPoolNode&) {
    let _, is_literal = http::literal(node.host[..node.host_len]);
    if is_literal { return; }
    let count = http::net_resolve(node.host[..node.host_len], node.resolved);
    if count > 0 { node.resolved_count = count; }
    else { node.resolve_error = -count; }
}

fn redis_pool_wait(
    pool: RedisEventPool&, ticket: RedisPoolTicket&, out: http::Reply, events: u32,
) -> RedisPoolResponse {
    let error = http::wait_socket(out, pool.slots[ticket.connection].socket, events, ticket.wait_ms);
    if error.code != 0 { return redis_pool_down(pool, ticket, "Redis pool socket wait failed", 502); }
    return redis_pool_response(ticket);
}

fn redis_pool_connect_resolved(slot: RedisPoolSlot&, previous_error: i64) -> http::Error {
    var code = previous_error;
    while slot.address_index < slot.resolved_count {
        let start = slot.address_index * 16;
        let fd = http::net_connect(slot.resolved[start..start + 16], slot.port as i32, 0);
        if fd < 0 {
            code = -fd;
            slot.address_index++;
            continue;
        }
        slot.socket = http::Socket { fd: fd };
        slot.phase = REDIS_POOL_CONNECTING;
        return http::Error { call: "connect", code: 0 };
    }
    return http::Error { call: "connect", code: code };
}

fn redis_pool_drive(
    pool: RedisEventPool&, ticket: RedisPoolTicket&, out: http::Reply,
) -> RedisPoolResponse {
    loop {
        let slot .= pool.slots[ticket.connection];
        redis_pool_ensure_endpoint(pool, slot, ticket);
        if slot.phase == REDIS_POOL_CLOSED {
            if slot.resolve_error != 0 {
                return redis_pool_down(pool, ticket, "Redis pool hostname resolution failed", 502);
            }
            if slot.resolved_count > 0 {
                slot.address_index = 0;
                let error = redis_pool_connect_resolved(slot, http::ECONNREFUSED);
                if error.code != 0 { return redis_pool_down(pool, ticket, "Redis pool connect failed", 502); }
            } else {
                let socket, error = http::connect_start(slot.host[..slot.length], slot.port);
                if error.code != 0 { return redis_pool_down(pool, ticket, "Redis pool connect failed", 502); }
                slot.socket = socket;
                slot.phase = REDIS_POOL_CONNECTING;
            }
        }
        if slot.phase == REDIS_POOL_CONNECTING {
            let error = http::connected(slot.socket);
            if error.code == http::EINPROGRESS {
                return redis_pool_wait(pool, ticket, out, http::WRITABLE);
            }
            if error.code != 0 && slot.resolved_count > 0 {
                http::hangup(slot.socket);
                slot.phase = REDIS_POOL_CLOSED;
                slot.address_index++;
                let next = redis_pool_connect_resolved(slot, error.code);
                if next.code != 0 { return redis_pool_down(pool, ticket, "Redis pool connect failed", 502); }
                continue;
            }
            if error.code != 0 { return redis_pool_down(pool, ticket, "Redis pool connect failed", 502); }
            if pool.password.len > 0 {
                var args: const u8[:][>..] = ["AUTH", pool.password];
                if !redis_pool_start_wire(slot, ticket, args, REDIS_POOL_STAGE_AUTH) {
                    return redis_pool_down(pool, ticket, "Redis AUTH request is invalid", 502);
                }
            } else if pool.database != 0 {
                var database: u8[>..] = [];
                format_int(database, pool.database);
                var args: const u8[:][>..] = ["SELECT", database];
                if !redis_pool_start_wire(slot, ticket, args, REDIS_POOL_STAGE_SELECT) {
                    return redis_pool_down(pool, ticket, "Redis SELECT request is invalid", 502);
                }
            } else if !redis_pool_start_command(slot, ticket) {
                return redis_pool_down(pool, ticket, "Redis command request is invalid", 502);
            }
            continue;
        }
        if slot.phase == REDIS_POOL_READY {
            if !redis_pool_start_command(slot, ticket) {
                return redis_pool_down(pool, ticket, "Redis command request is invalid", 502);
            }
            continue;
        }
        if slot.phase == REDIS_POOL_WRITING {
            while ticket.sent < ticket.send_len {
                let pending = if ticket.stage == REDIS_POOL_STAGE_COMMAND {
                    ticket.request[ticket.sent..ticket.send_len]
                } else { ticket.wire[ticket.sent..ticket.send_len] };
                let sent = http::send(slot.socket, pending);
                if sent == -http::EAGAIN { return redis_pool_wait(pool, ticket, out, http::WRITABLE); }
                if sent <= 0 { return redis_pool_down(pool, ticket, "Redis command write failed", 502); }
                ticket.sent += sent;
            }
            ticket.sent = 0;
            ticket.send_len = 0;
            ticket.reply_len = 0;
            slot.phase = REDIS_POOL_READING;
        }
        if slot.phase == REDIS_POOL_READING {
            let frame_end = RedisPoolReplyFrameEnd(ticket.reply[..ticket.reply_len], 0);
            if frame_end > 0 {
                if frame_end != ticket.reply_len {
                    return redis_pool_down(pool, ticket, "Redis reply has trailing bytes", 502);
                }
                if ticket.stage == REDIS_POOL_STAGE_AUTH {
                    if ticket.reply[..frame_end] != "+OK\r\n" {
                        return redis_pool_down(pool, ticket, "Redis AUTH response was not OK", 502);
                    }
                    ticket.reply_len = 0;
                    if pool.database != 0 {
                        var database: u8[>..] = [];
                        format_int(database, pool.database);
                        var args: const u8[:][>..] = ["SELECT", database];
                        if !redis_pool_start_wire(slot, ticket, args, REDIS_POOL_STAGE_SELECT) {
                            return redis_pool_down(pool, ticket, "Redis SELECT request is invalid", 502);
                        }
                    } else if !redis_pool_start_command(slot, ticket) {
                        return redis_pool_down(pool, ticket, "Redis command request is invalid", 502);
                    }
                    continue;
                }
                if ticket.stage == REDIS_POOL_STAGE_SELECT {
                    if ticket.reply[..frame_end] != "+OK\r\n" {
                        return redis_pool_down(pool, ticket, "Redis SELECT response was not OK", 502);
                    }
                    ticket.reply_len = 0;
                    if !redis_pool_start_command(slot, ticket) {
                        return redis_pool_down(pool, ticket, "Redis command request is invalid", 502);
                    }
                    continue;
                }
                if ticket.stage == REDIS_POOL_STAGE_ASKING {
                    if ticket.reply[..frame_end] != "+OK\r\n" {
                        return redis_pool_down(pool, ticket, "Redis ASKING response was not OK", 502);
                    }
                    ticket.reply_len = 0;
                    if !redis_pool_start_request(slot, ticket) {
                        return redis_pool_down(pool, ticket, "Redis command request is invalid", 502);
                    }
                    continue;
                }
                if pool.cluster && ticket.stage == REDIS_POOL_STAGE_COMMAND
                    && redis_pool_follow_redirect(pool, ticket) {
                    slot.phase = REDIS_POOL_READY;
                    redis_pool_release(pool, ticket.connection);
                    ticket.connection = -1;
                    ticket.state = REDIS_POOL_TICKET_NEW;
                    ticket.stage = REDIS_POOL_STAGE_NONE;
                    ticket.sent = 0;
                    ticket.send_len = 0;
                    ticket.reply_len = 0;
                    ticket.response_len = 0;
                    ticket.error = http::Error { .. };
                    if !redis_pool_acquire(pool, ticket, out) { return redis_pool_response(ticket); }
                    continue;
                }
                ticket.response_len = frame_end;
                ticket.error = http::Error { .. };
                ticket.state = REDIS_POOL_TICKET_FINISHED;
                slot.phase = REDIS_POOL_READY;
                redis_pool_release(pool, ticket.connection);
                return redis_pool_response(ticket);
            }
            if frame_end < 0 { return redis_pool_down(pool, ticket, "Redis RESP2 reply is malformed", 502); }
            var scratch: u8[16384] = [0; 16384];
            let received = http::recv(slot.socket, scratch);
            if received == -http::EAGAIN { return redis_pool_wait(pool, ticket, out, http::READABLE); }
            if received <= 0 { return redis_pool_down(pool, ticket, "Redis reply read failed", 502); }
            if ticket.reply_len > RedisPoolMaxFrameBytes - received {
                return redis_pool_down(pool, ticket, "Redis reply exceeds the RESP2 frame limit", 502);
            }
            for index in received { ticket.reply[ticket.reply_len + index] = scratch[index]; }
            ticket.reply_len += received;
        }
    }
}

fn redis_pool_start_command(slot: RedisPoolSlot&, ticket: RedisPoolTicket&) -> bool {
    if ticket.ask_pending {
        var args: const u8[:][>..] = ["ASKING"];
        if !redis_pool_start_wire(slot, ticket, args, REDIS_POOL_STAGE_ASKING) { return false; }
        ticket.ask_pending = false;
        return true;
    }
    return redis_pool_start_request(slot, ticket);
}

fn redis_pool_follow_redirect(pool: RedisEventPool&, ticket: RedisPoolTicket&) -> bool {
    if ticket.reply_len < 5 || ticket.reply[0] != '-' || ticket.redirects >= RedisPoolMaxRedirects {
        return false;
    }
    let error_text = ticket.reply[1..ticket.reply_len - 2];
    let kind, slot, host, port, valid = RedisParseRedirection(
        error_text, ticket.target_host[..ticket.target_len],
    );
    if !valid || slot != ticket.cluster_slot { return false; }
    let node = redis_pool_cluster_add_node(pool, host, port);
    if node < 0 { return false; }
    if kind == RedisRedirectMoved {
        redis_pool_cluster_set_route(pool, slot, node);
        ticket.ask_pending = false;
    } else if kind == RedisRedirectAsk {
        ticket.ask_pending = true;
    } else {
        return false;
    }
    if !redis_pool_set_target(ticket, host, port) { return false; }
    ticket.redirects++;
    return true;
}

fn redis_pool_start_request(slot: RedisPoolSlot&, ticket: RedisPoolTicket&) -> bool {
    if ticket.request_len <= 0 || ticket.request_len > RedisPoolMaxFrameBytes { return false; }
    ticket.send_len = ticket.request_len;
    ticket.sent = 0;
    ticket.stage = REDIS_POOL_STAGE_COMMAND;
    slot.phase = REDIS_POOL_WRITING;
    return true;
}

fn redis_pool_start_wire(
    slot: RedisPoolSlot&, ticket: RedisPoolTicket&, args: const u8[:][:], stage: u8,
) -> bool {
    let wire, valid = RedisCommandRequest(args);
    if !valid || wire.len == 0 || wire.len > RedisPoolMaxFrameBytes { return false; }
    if wire.len > ticket.wire.len { return false; }
    for index in wire.len { ticket.wire[index] = wire[index]; }
    ticket.send_len = wire.len;
    ticket.sent = 0;
    ticket.stage = stage;
    slot.phase = REDIS_POOL_WRITING;
    return true;
}

fn redis_pool_down(
    pool: RedisEventPool&, ticket: RedisPoolTicket&, call: const u8[:], code: i32,
) -> RedisPoolResponse {
    if redis_pool_owns(pool, ticket) {
        redis_pool_hangup(pool.slots[ticket.connection]);
        redis_pool_release(pool, ticket.connection);
    }
    return redis_pool_error(ticket, call, code);
}

import std;
import http from "github.com/kaitk/goose-http@v0.5.10";
import http.socket;
