// A Gotro-owned pool of connections on goose-http's loop, for a route that
// runs one query and answers from its rows. It preserves pg.pool's event API
// while adding nonblocking TLS. Each worker keeps a Pool of its own:
// the worker whose exchange waits on a socket owns it. A request that finds
// no idle connection opens one, up to the pool's size, or waits in a queue
// until one is handed back. A program imports .PgPool and declares
// goose-http, goose-postgres, goose-hash, and goose-tls in its root file at
// the references this file names.
//
//   import http from "github.com/kaitk/goose-http@v0.5.16";
//   import tls from "github.com/kaitk/goose-tls@v0.0.6";
//   import .PgPool;
//
//   var db = pg::pool(cfg, per_worker);        // in the worker, before serve
//   // the request's state holds a pg::Ticket { .. }, and at each of the
//   // route's events, REQUEST, WAKE, TIMEOUT, and CLOSED:
//   let n = pg::query(db, st.ticket, out, ev.kind, ev.data, 5000, sql, lo, hi) { r =>
//       ... pg::int(r, 0), pg::text(r, 1) ...
//   };
//   if n == pg::WAITS { return; }              // called again at the next event
//   if n == pg::FAILS { ... }                  // st.ticket.code, db.reason
//
// pool_tls accepts disable, prefer, allow, require, verify-ca, or verify-full.
// The TLS modes verify the certificate chain and host, using system roots or
// ca_path's PEM trust bundle. prefer falls back only on an explicit SSLRequest
// refusal; allow tries plaintext first and retries TLS after a startup failure.
// The whole query answer is read into the connection's POOL_INPUT-byte buffer
// before the row block runs, so the route answers in that call.
namespace pg;

import std;
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.16";
import pg from "github.com/kaitk/goose-postgres@v0.0.10";
import tls from "github.com/kaitk/goose-tls@v0.0.6";

// Each connection's buffer: the most one query's answer may take, and so
// the longest message a pooled connection accepts.
let POOL_INPUT = 65536;
// The most requests that wait for a connection on one worker at once.
let POOL_WAITERS = 1024;
// goose-http's resolver returns up to eight 16-byte addresses.
let POOL_RESOLVED_MAX = 8;
// The tag of the mail that hands a connection to a request that waits for
// one; its bytes are the connection's number.
let POOL_TAG: i32 = 0x7067;

// What query returns, besides a count of rows.
let WAITS = -1;   // the exchange waits: return from the handler
let FAILS = -2;   // no answer: Ticket.code and Pool.reason say why

// The code of a request that found every connection busy and the queue full,
// Postgres's too_many_connections.
let TOO_MANY_CONNECTIONS = "53300";

// A connection's phases.
let SLOT_CLOSED:        u8 = 0;
let SLOT_CONNECTING:    u8 = 1; // connect_start's connect going on
let SLOT_STARTING:      u8 = 2; // the startup message sent; authenticating
let SLOT_OPEN:          u8 = 3;
let SLOT_SSL_REQUEST:   u8 = 4;
let SLOT_SSL_RESPONSE:  u8 = 5;
let SLOT_TLS_HANDSHAKE: u8 = 6;

let POOL_TLS_DISABLED: u8 = 0;
let POOL_TLS_PREFER:   u8 = 1;
let POOL_TLS_REQUIRED: u8 = 2;
let POOL_TLS_ALLOW:    u8 = 3;

// A request's place with the pool, in the request's state.
let TICKET_NEW:    u8 = 0;
let TICKET_QUEUED: u8 = 1;     // waits for a connection to be handed over
let TICKET_HAVE:   u8 = 2;     // owns connection `conn`
let TICKET_DONE:   u8 = 3;

fn socket_address(cfg: pg::Config) -> u8[>..] {
    var where: u8[>..] = [];
    if cfg.host.len > 0 && cfg.host[0] == '/' {
        format(where, "unix:", cfg.host, if cfg.host[cfg.host.len - 1] == '/' { "" } else { "/" },
               ".s.PGSQL.", cfg.port);
    } else {
        where.append(cfg.host);
    }
    return where;
}

fn cant_connect(where: const u8[:], port: i64, e: http::Error) -> u8[] {
    var message: u8[>..] = [];
    format(message, "can't connect to ", where);
    if !starts_with(where, "unix:") { format(message, " port ", port); }
    format(message, ": ", e.call, " ", if e.code == http::ECONNREFUSED { "ECONNREFUSED" } else { "error" });
    return str(message);
}

struct Ticket {
    state: u8  = TICKET_NEW,
    conn:  i64 = -1,
    // The first entry of the request's query once sent, and its Parse's
    // entry and statement when it sent one; -1 for none.
    first:     i64 = -1,
    parse:     i64 = -1,
    statement: i64 = -1,
    // The exchange's address, which owns the connection or waits in the queue.
    addr: http::MailAddress = http::MailAddress { .. },
    // Why query returned FAILS: a SQLSTATE, the server's or one of the
    // facade's codes.
    code: u8[..5],
}

// A connection of the pool. owner is the address of the exchange that drives
// it, key 0 for none: idle when open, free to connect when closed. A
// connection whose owner no longer waits, as after a TIMEOUT or CLOSED the
// program didn't pass on, is adopted by the next request that finds none
// idle, which reads and drops the answers to queries it didn't send.
struct Slot {
    s:             http::Socket      = http::Socket { .. },
    phase:         u8                = SLOT_CLOSED,
    address_index: i64               = 0,
    tls_attempted: bool              = false,
    tls_conn:      tls::Conn         = tls::Conn { .. },
    tls_status:    i64               = -4,
    wire_at:       i64               = 0,
    wire_len:      i64               = 0,
    owner:         http::MailAddress = http::MailAddress { .. },
    // Bit k: the pool's statement k is prepared on this connection.
    prepared: u64 = 0,
    // input[at..len] holds what has arrived and step hasn't read.
    at:       i64 = 0,
    len:      i64 = 0,
    c:        pg::Conn,
    input:    u8[POOL_INPUT],
    wire_out: u8[POOL_INPUT + 4096],
}

// A worker's connections, with the settings to open them, the statements
// prepared on them by name, and the requests waiting for one. Build it in
// the worker that serves, with pool, and keep it last in the worker's state:
// the connections end it.
struct Pool {
    cfg: pg::Config,
    // Names are resolved while the worker constructs its pool, before the
    // event loop starts. Each connection still uses nonblocking net_connect.
    resolved:       u8[16 * POOL_RESOLVED_MAX],
    resolved_count: i64          = 0,
    resolve_error:  i32          = 0,
    tls_mode:       u8           = POOL_TLS_DISABLED,
    tls_ctx:        tls::Context = tls::Context { .. },
    tls_error:      u8[..256],
    // Statement k is named "gp<k>"; its SQL is sql[ends[k - 1]..ends[k]].
    statements: i64 = 0,
    ends:       i32[STATEMENTS],
    sql:        u8[..STATEMENT_TEXT],
    // A ring of the addresses of the requests waiting, from waiters[head].
    head:    i64 = 0,
    waiting: i64 = 0,
    waiters: http::MailAddress[POOL_WAITERS],
    // Why the last query that failed did.
    reason: u8[..120],
    slots:  Slot[>..],
}

// Starts the next already-resolved address without blocking. address_index
// stays on the in-flight address until connected() succeeds or fails.
fn connect_resolved(p: const Pool&, s: Slot&, previous_error: i64) -> http::Error {
    guard p.cfg.port > 0 && p.cfg.port < 65536 else {
        return http::Error { call: "connect_start", code: http::EINVAL };
    }
    var code = previous_error;
    while s.address_index < p.resolved_count {
        let index = s.address_index;
        let start = index * 16;
        let fd = http::net_connect(p.resolved[start..start + 16], p.cfg.port as i32, 0);
        if fd < 0 {
            code = -fd;
            s.address_index++;
            continue;
        }
        s.s = http::Socket { fd: fd };
        s.phase = SLOT_CONNECTING;
        return http::Error { call: "connect", code: 0 };
    }
    return http::Error { call: "connect", code: code };
}

// A pool of size connections, at least one, to cfg's server, none open yet:
// each opens when a request needs it. A pooled connection takes messages up
// to POOL_INPUT - 1 bytes, or cfg.max_message if lower. A host that starts
// with / is the directory of the server's Unix socket, as for pg::open. A
// hostname is resolved once here, before the pool's worker enters its loop.
fn pool(cfg: pg::Config, size: i64) -> Pool {
    return pool_tls(cfg, size, "disable", "");
}

// pool_tls is the local Gotro-owned pool variant. TLS modes are disable,
// prefer, allow, and require; verify-ca and verify-full use the same
// verified-host behavior as Pg::Adapter. ca_path names an optional PEM bundle.
fn pool_tls(cfg: pg::Config, size: i64, mode: const u8[:], ca_path: const u8[:]) -> Pool {
    var p = Pool { cfg: cfg, .. };
    p.cfg.max_message = min(cfg.max_message, POOL_INPUT - 1);
    if cfg.host.len > 0 && cfg.host[0] != '/' {
        let _, is_literal = http::literal(cfg.host);
        if !is_literal {
            let count = http::net_resolve(cfg.host, p.resolved);
            if count > 0 { p.resolved_count = count; }
            else { p.resolve_error = -count; }
        }
    }
    if mode == "disable" || mode.len == 0 {
        p.tls_mode = POOL_TLS_DISABLED;
    } else if mode == "prefer" {
        p.tls_mode = POOL_TLS_PREFER;
    } else if mode == "allow" {
        p.tls_mode = POOL_TLS_ALLOW;
    } else if mode == "require" || mode == "verify-ca" || mode == "verify-full" {
        p.tls_mode = POOL_TLS_REQUIRED;
    } else {
        p.tls_error.append("unsupported PostgreSQL pool sslmode");
    }
    if p.tls_mode != POOL_TLS_DISABLED && p.tls_error.len == 0 {
        if ca_path.len > 0 {
            var ca_pem: u8[>..] = [];
            if !read_file(ca_path, ca_pem) {
                p.tls_error.append(str("PostgreSQL TLS CA file could not be read: ", ca_path));
            } else {
                let context, ok = tls::client_trusting(ca_pem, []);
                if ok { p.tls_ctx = context; }
                else { p.tls_error.append(str("PostgreSQL TLS CA file is invalid: ", tls::error_text())); }
            }
        } else {
            let context, ok = tls::client([]);
            if ok { p.tls_ctx = context; }
            else { p.tls_error.append(str("PostgreSQL TLS client initialization failed: ", tls::error_text())); }
        }
    }
    for i in max(size, 1) { p.slots.push(Slot { c: pg::Conn { .. }, .. }); }
    return p;
}

// Ends each open session and closes every socket, when the worker's loop has
// returned.
fn close(p: Pool&) {
    for k in p.slots.len {
        let s .= p.slots[k];
        if s.phase == SLOT_OPEN {
            var out: u8[>..] = [];
            pg::terminate(out);
            let n = pool_send(s, out);
        }
        hang_up(s);
        s.owner = http::MailAddress { .. };
    }
    if tls::ok(p.tls_ctx) {
        tls::free(p.tls_ctx);
        p.tls_ctx = tls::Context { .. };
    }
}

// Runs sql on a connection of p for the request t belongs to, with up to
// eight parameters as the facade's query takes them, and calls F with each
// row, in the text format. Call it at the route's request and at each of
// its later events, kind and data being the event's (http::Event.kind and
// .data): it connects, waits for a connection, sends, and reads as each
// event allows, and returns WAITS while the exchange waits, the count of
// rows once F has seen them all, or FAILS. ms limits each wait. At TIMEOUT
// or CLOSED it gives up the connection and returns FAILS.
fn query<F>(p: Pool&, t: Ticket&, out: http::Reply, kind: u8, data: const u8[:], ms: i64,
            sql: const u8[:]) -> i64 {
    return pooled(p, t, out, kind, data, ms, sql, F) { w => };
}

fn query<F>(p: Pool&, t: Ticket&, out: http::Reply, kind: u8, data: const u8[:], ms: i64,
            sql: const u8[:], p1) -> i64 {
    return pooled(p, t, out, kind, data, ms, sql, F) { w => param(w, p1); };
}

fn query<F>(p: Pool&, t: Ticket&, out: http::Reply, kind: u8, data: const u8[:], ms: i64,
            sql: const u8[:], p1, p2) -> i64 {
    return pooled(p, t, out, kind, data, ms, sql, F) { w =>
        param(w, p1);
        param(w, p2);
    };
}

fn query<F>(p: Pool&, t: Ticket&, out: http::Reply, kind: u8, data: const u8[:], ms: i64,
            sql: const u8[:], p1, p2, p3) -> i64 {
    return pooled(p, t, out, kind, data, ms, sql, F) { w =>
        param(w, p1);
        param(w, p2);
        param(w, p3);
    };
}

fn query<F>(p: Pool&, t: Ticket&, out: http::Reply, kind: u8, data: const u8[:], ms: i64,
            sql: const u8[:], p1, p2, p3, p4) -> i64 {
    return pooled(p, t, out, kind, data, ms, sql, F) { w =>
        param(w, p1);
        param(w, p2);
        param(w, p3);
        param(w, p4);
    };
}

fn query<F>(p: Pool&, t: Ticket&, out: http::Reply, kind: u8, data: const u8[:], ms: i64,
            sql: const u8[:], p1, p2, p3, p4, p5) -> i64 {
    return pooled(p, t, out, kind, data, ms, sql, F) { w =>
        param(w, p1);
        param(w, p2);
        param(w, p3);
        param(w, p4);
        param(w, p5);
    };
}

fn query<F>(p: Pool&, t: Ticket&, out: http::Reply, kind: u8, data: const u8[:], ms: i64,
            sql: const u8[:], p1, p2, p3, p4, p5, p6) -> i64 {
    return pooled(p, t, out, kind, data, ms, sql, F) { w =>
        param(w, p1);
        param(w, p2);
        param(w, p3);
        param(w, p4);
        param(w, p5);
        param(w, p6);
    };
}

fn query<F>(p: Pool&, t: Ticket&, out: http::Reply, kind: u8, data: const u8[:], ms: i64,
            sql: const u8[:], p1, p2, p3, p4, p5, p6, p7) -> i64 {
    return pooled(p, t, out, kind, data, ms, sql, F) { w =>
        param(w, p1);
        param(w, p2);
        param(w, p3);
        param(w, p4);
        param(w, p5);
        param(w, p6);
        param(w, p7);
    };
}

fn query<F>(p: Pool&, t: Ticket&, out: http::Reply, kind: u8, data: const u8[:], ms: i64,
            sql: const u8[:], p1, p2, p3, p4, p5, p6, p7, p8) -> i64 {
    return pooled(p, t, out, kind, data, ms, sql, F) { w =>
        param(w, p1);
        param(w, p2);
        param(w, p3);
        param(w, p4);
        param(w, p5);
        param(w, p6);
        param(w, p7);
        param(w, p8);
    };
}

// The Bind a query's parameters go into, for the block that writes them.
struct Binding { out: u8[>..]&, b: pg::Bind }

fn param(w: Binding, v) { pg::param(w.out, w.b, v); }

// query's work, with R the rows' block and W the writer of the parameters.
fn pooled<R, W>(p: Pool&, t: Ticket&, out: http::Reply, kind: u8, data: const u8[:], ms: i64,
                sql: const u8[:]) -> i64 {
    if kind == http::TIMEOUT || kind == http::CLOSED {
        if t.state == TICKET_HAVE && owns(p, t) {
            // A server that doesn't answer in time may not answer at all;
            // a client that went leaves a connection the next owner reads on.
            if kind == http::TIMEOUT { hang_up(p.slots[t.conn]); }
            release(p, t.conn);
        }
        let timed_out = kind == http::TIMEOUT;
        return fails(p, t, pg::CONNECTION_FAILURE,
                     if timed_out { "the database didn't answer in time" } else { "the client went" });
    }
    if p.tls_error.len > 0 {
        return fails(p, t, pg::SQLCLIENT_UNABLE_TO_ESTABLISH_SQLCONNECTION, p.tls_error);
    }
    if p.resolve_error != 0 {
        let where = socket_address(p.cfg);
        return fails(p, t, pg::SQLCLIENT_UNABLE_TO_ESTABLISH_SQLCONNECTION,
                     cant_connect(where, p.cfg.port,
                                  http::Error { call: "resolve", code: p.resolve_error }));
    }
    if t.state == TICKET_QUEUED {
        guard kind == http::WAKE else { return WAITS; }
        let k = handed(data);
        // Other mail leaves t in the queue, where it is.
        guard k >= 0 && k < p.slots.len && p.slots[k].owner.key == t.addr.key else {
            http::later(out, ms);
            return WAITS;
        }
        t.state = TICKET_HAVE;
        t.conn = k;
    }
    if t.state == TICKET_NEW {
        guard !has_nul(sql) else { return fails(p, t, pg::CHARACTER_NOT_IN_REPERTOIRE, "the SQL holds a NUL byte"); }
        let r = acquire(p, t, out, ms);
        guard r == 0 else { return r; }
    }
    guard t.state == TICKET_HAVE else { return fails(p, t, pg::CONNECTION_DOES_NOT_EXIST, "the query has ended"); }
    return drive(p, t, out, ms, sql, R, W);
}

// Gives t a connection: an idle open one, then one without an owner to open
// or to go on opening, then one whose owner no longer waits, which goes to
// the queue's first request when there is one; or queues t, or fails when
// the queue is full. 0 when t has one.
fn acquire(p: Pool&, t: Ticket&, out: http::Reply, ms: i64) -> i64 {
    let me = http::later(out, ms);
    t.addr = me;
    loop {
        var idle = -1;
        var unowned = -1;
        var abandoned = -1;
        for k in p.slots.len {
            let s .= p.slots[k];
            if s.owner.key == 0 {
                if s.phase == SLOT_OPEN {
                    idle = k;
                    break;
                }
                if unowned < 0 { unowned = k; }
            } else if abandoned < 0 && !http::mail_live(s.owner) {
                abandoned = k;
            }
        }
        if idle < 0 && unowned < 0 && abandoned >= 0 && p.waiting > 0 {
            // Leaves it with a waiter, or with no owner if none still waits.
            release(p, abandoned);
            continue;
        }
        // An idle connection while requests wait is one a full box kept from
        // the first of them: it goes to the queue, unless the box is still full.
        if idle >= 0 && p.waiting > 0 {
            release(p, idle);
            if p.slots[idle].owner.key != 0 { continue; }
        }
        let k = if idle >= 0 { idle } else if unowned >= 0 { unowned } else { abandoned };
        guard k < 0 else {
            p.slots[k].owner = me;
            t.state = TICKET_HAVE;
            t.conn = k;
            return 0;
        }
        break;
    }
    if p.waiting == POOL_WAITERS { forget_gone_waiters(p); }
    guard p.waiting < POOL_WAITERS else {
        return fails(p, t, TOO_MANY_CONNECTIONS, "every connection is busy, and POOL_WAITERS requests wait");
    }
    p.waiters[(p.head + p.waiting) % POOL_WAITERS] = me;
    p.waiting++;
    t.state = TICKET_QUEUED;
    return WAITS;
}

// Drops the waiters that no longer wait from p's queue, keeping the order.
fn forget_gone_waiters(p: Pool&) {
    var kept = 0;
    for i in p.waiting {
        let w = p.waiters[(p.head + i) % POOL_WAITERS];
        if http::mail_live(w) {
            p.waiters[(p.head + kept) % POOL_WAITERS] = w;
            kept++;
        }
    }
    p.waiting = kept;
}

// Whether t's exchange still owns its connection.
fn owns(p: const Pool&, t: const Ticket&) -> bool {
    return t.conn >= 0 && t.conn < p.slots.len && p.slots[t.conn].owner.key == t.addr.key;
}

// Hands connection k to the first request in the queue that still waits, or
// leaves it idle.
fn release(p: Pool&, k: i64) {
    let s .= p.slots[k];
    s.owner = http::MailAddress { .. };
    var number: u8[8] = [0; 8];
    for i in 8 { number[i] = (k >> (i * 8)) as! u8; }
    while p.waiting > 0 {
        let w = p.waiters[p.head];
        let sent = http::mail_send(w, POOL_TAG, number);
        // A full box may take the mail later: w stays first.
        guard sent != http::FULL else { return; }
        p.head = (p.head + 1) % POOL_WAITERS;
        p.waiting--;
        if sent == http::SENT {
            s.owner = w;
            return;
        }
    }
}

// The connection's number in the mail that handed it over, or -1.
fn handed(data: const u8[:]) -> i64 {
    guard data.len == 8 else { return -1; }
    var k = 0;
    for i in 8 { k |= (data[i] as i64) << (i * 8); }
    return k;
}

// Sends queued bytes until the nonblocking socket would wait. 1 is complete,
// 0 needs WRITABLE, and -1 is a transport failure.
fn flush_wire(s: Slot&) -> i64 {
    while s.wire_at < s.wire_len {
        let sent = http::send(s.s, s.wire_out[s.wire_at..s.wire_len]);
        if sent == -http::EAGAIN { return 0; }
        if sent <= 0 { return -1; }
        s.wire_at += sent;
    }
    s.wire_at = 0;
    s.wire_len = 0;
    return 1;
}

// Moves all TLS output from the TLS engine to the socket's pending buffer.
fn drain_tls(s: Slot&) -> bool {
    var wire: u8[16384] = [0; 16384];
    loop {
        let room = s.wire_out.len - s.wire_len;
        if room <= 0 { return false; }
        let count = tls::drain(s.tls_conn, s.wire_out[s.wire_len..min(s.wire_len + wire.len, s.wire_out.len)]);
        if count == 0 { return true; }
        if count < 0 { return false; }
        s.wire_len += count;
    }
}

// Encrypts and queues one PostgreSQL message, or copies it directly for a
// plaintext pool. The caller waits for WRITABLE when this returns zero.
fn pool_send(s: Slot&, bytes: const u8[:]) -> i64 {
    guard s.wire_len == 0 && s.wire_at == 0 else { return -1; }
    if tls::ok(s.tls_conn) {
        let count = tls::write(s.tls_conn, bytes);
        guard count == bytes.len && drain_tls(s) else { return -1; }
    } else {
        guard bytes.len <= s.wire_out.len else { return -1; }
        for i in bytes.len { s.wire_out[i] = bytes[i]; }
        s.wire_len = bytes.len;
    }
    return flush_wire(s);
}

// Begins a PostgreSQL session after a plaintext connect or TLS handshake.
fn start_postgres_session(p: Pool&, t: Ticket&, out: http::Reply, ms: i64) -> i64 {
    let s .= p.slots[t.conn];
    var nonce: u8[18] = [0; 18];
    hash::random_bytes(nonce);
    var message: u8[>..] = [];
    pg::start(s.c, message, p.cfg, nonce);
    s.at = 0;
    s.len = 0;
    s.prepared = 0;
    guard s.c.state != pg::BROKEN else { return down(p, t, pg::SQLCLIENT_UNABLE_TO_ESTABLISH_SQLCONNECTION, s.c.reason); }
    s.phase = SLOT_STARTING;
    let sent = pool_send(s, message);
    if sent < 0 { return down(p, t, pg::CONNECTION_FAILURE, "sending to the server failed"); }
    return wait(p, t, out, if sent == 0 { http::WRITABLE } else { http::READABLE }, ms);
}

// Drives t's connection as far as it can go without waiting: connects,
// authenticates, sends the query, and reads its answer.
fn drive<R, W>(p: Pool&, t: Ticket&, out: http::Reply, ms: i64, sql: const u8[:]) -> i64 {
    let s .= p.slots[t.conn];
    loop {
        if s.wire_len > 0 {
            let flushed = flush_wire(s);
            if flushed == 0 { return wait(p, t, out, http::WRITABLE, ms); }
            if flushed < 0 { return down(p, t, pg::CONNECTION_FAILURE, "sending to the server failed"); }
        }
        if s.phase == SLOT_SSL_REQUEST {
            s.phase = SLOT_SSL_RESPONSE;
            return wait(p, t, out, http::READABLE, ms);
        }
        if s.phase == SLOT_SSL_RESPONSE {
            var response: u8[1] = [0];
            let count = http::recv(s.s, response);
            if count == -http::EAGAIN { return wait(p, t, out, http::READABLE, ms); }
            guard count == 1 else { return down(p, t, pg::CONNECTION_FAILURE, "PostgreSQL SSLRequest response was not received"); }
            if response[0] == 'N' {
                if p.tls_mode == POOL_TLS_PREFER { return start_postgres_session(p, t, out, ms); }
                return down(p, t, pg::SQLCLIENT_UNABLE_TO_ESTABLISH_SQLCONNECTION, "PostgreSQL server refused TLS");
            }
            guard response[0] == 'S' else { return down(p, t, pg::CONNECTION_FAILURE, "PostgreSQL SSLRequest returned an invalid response"); }
            s.tls_conn = tls::connect(p.tls_ctx, p.cfg.host);
            guard tls::ok(s.tls_conn) else {
                return down(p, t, pg::SQLCLIENT_UNABLE_TO_ESTABLISH_SQLCONNECTION, str("PostgreSQL TLS connection initialization failed: ", tls::error_text()));
            }
            s.phase = SLOT_TLS_HANDSHAKE;
            s.tls_status = tls::handshake(s.tls_conn);
            guard s.tls_status != tls::FAILED && drain_tls(s) else {
                return down(p, t, pg::SQLCLIENT_UNABLE_TO_ESTABLISH_SQLCONNECTION, str("PostgreSQL TLS handshake failed: ", tls::error_text()));
            }
            continue;
        }
        if s.phase == SLOT_TLS_HANDSHAKE {
            if s.tls_status == 0 {
                s.tls_status = -4;
                return start_postgres_session(p, t, out, ms);
            }
            guard s.tls_status == tls::WANT_INPUT else {
                return down(p, t, pg::SQLCLIENT_UNABLE_TO_ESTABLISH_SQLCONNECTION, str("PostgreSQL TLS handshake failed: ", tls::error_text()));
            }
            var wire: u8[16384] = [0; 16384];
            let count = http::recv(s.s, wire);
            if count == -http::EAGAIN { return wait(p, t, out, http::READABLE, ms); }
            guard count > 0 && tls::feed(s.tls_conn, wire[..count]) == count else {
                return down(p, t, pg::SQLCLIENT_UNABLE_TO_ESTABLISH_SQLCONNECTION, "PostgreSQL TLS handshake input failed");
            }
            s.tls_status = tls::handshake(s.tls_conn);
            guard s.tls_status != tls::FAILED && drain_tls(s) else {
                return down(p, t, pg::SQLCLIENT_UNABLE_TO_ESTABLISH_SQLCONNECTION, str("PostgreSQL TLS handshake failed: ", tls::error_text()));
            }
            continue;
        }
        if s.phase == SLOT_CLOSED {
            let where = socket_address(p.cfg);
            if p.resolved_count > 0 {
                s.address_index = 0;
                let e = connect_resolved(p, s, http::ECONNREFUSED);
                guard e.code == 0 else {
                    return down(p, t, pg::SQLCLIENT_UNABLE_TO_ESTABLISH_SQLCONNECTION,
                                cant_connect(where, p.cfg.port, e));
                }
                return wait(p, t, out, http::WRITABLE, ms);
            }
            let sock, e = http::connect_start(where, p.cfg.port);
            guard e.code == 0 else { return down(p, t, pg::SQLCLIENT_UNABLE_TO_ESTABLISH_SQLCONNECTION, cant_connect(where, p.cfg.port, e)); }
            s.s = sock;
            s.phase = SLOT_CONNECTING;
            return wait(p, t, out, http::WRITABLE, ms);
        }
        if s.phase == SLOT_CONNECTING {
            let e = http::connected(s.s);
            if e.code == http::EINPROGRESS { return wait(p, t, out, http::WRITABLE, ms); }
            if e.code != 0 && p.resolved_count > 0 {
                http::hangup(s.s);
                s.address_index++;
                let next = connect_resolved(p, s, e.code);
                guard next.code == 0 else {
                    let where = socket_address(p.cfg);
                    return down(p, t, pg::SQLCLIENT_UNABLE_TO_ESTABLISH_SQLCONNECTION,
                                cant_connect(where, p.cfg.port, next));
                }
                continue;
            }
            guard e.code == 0 else {
                let where = socket_address(p.cfg);
                return down(p, t, pg::SQLCLIENT_UNABLE_TO_ESTABLISH_SQLCONNECTION, cant_connect(where, p.cfg.port, e));
            }
            if p.tls_mode == POOL_TLS_REQUIRED || p.tls_mode == POOL_TLS_PREFER
                || (p.tls_mode == POOL_TLS_ALLOW && s.tls_attempted) {
                let ssl_request: u8[8] = [0, 0, 0, 8, 4, 210, 22, 47];
                for i in ssl_request.len { s.wire_out[i] = ssl_request[i]; }
                s.wire_len = ssl_request.len;
                s.phase = SLOT_SSL_REQUEST;
                continue;
            }
            return start_postgres_session(p, t, out, ms);
        }
        let open = pull(s);
        if s.phase == SLOT_OPEN && t.first < 0 {
            // A connection the server ended while it was idle is opened
            // again for this query.
            if !open || pg::room(s.c) < 3 || !idle_ok(s) {
                hang_up(s);
                continue;
            }
            return send_query(p, t, out, ms, sql, W);
        }
        // What arrived before the server closed may say why it did.
        if s.phase == SLOT_STARTING {
            var o: u8[>..] = [];
            let e, body = pg::step(s.c, s.input[s.at..s.len], o);
            s.at += s.c.used;
            if o.len > 0 {
                let sent = pool_send(s, o);
                if sent < 0 { return down(p, t, pg::CONNECTION_FAILURE, "sending to the server failed"); }
                if sent == 0 { return wait(p, t, out, http::WRITABLE, ms); }
            }
            if e == pg::READY {
                s.phase = SLOT_OPEN;
                continue;
            }
            if e == pg::FAILED {
                if p.tls_mode == POOL_TLS_ALLOW && !s.tls_attempted {
                    // libpq's allow mode retries with TLS after a plaintext
                    // startup failure, using a fresh connection.
                    hang_up(s);
                    s.tls_attempted = true;
                    s.c = pg::Conn { .. };
                    s.prepared = 0;
                    t.first = -1;
                    t.parse = -1;
                    t.statement = -1;
                    continue;
                }
                return lost_slot(p, t, body);
            }
            if e == pg::WANT_INPUT { return more(p, t, out, ms, open); }
            continue;
        }
        return answer(p, t, out, ms, open, R);
    }
}

// Writes t's query, a Parse first when the connection hasn't prepared sql,
// sends it, and waits for the answer.
fn send_query<W>(p: Pool&, t: Ticket&, out: http::Reply, ms: i64, sql: const u8[:]) -> i64 {
    let s .= p.slots[t.conn];
    var o:    u8[>..]  = [];
    var name: u8[..24] = [];
    let k = pool_statement(p, sql);
    if k >= 0 { format(name, "gp", k); }
    if k < 0 || (s.prepared & bit(k)) == 0 {
        t.parse = pg::parse(s.c, o, name, sql);
        t.first = t.parse;
        if k >= 0 {
            // Set before the answer, so a query sent behind this one on the
            // connection binds the name rather than parse it again.
            s.prepared |= bit(k);
            t.statement = k;
        }
    }
    let b = pg::bind(o, name);
    W(Binding { out: o, b: b });
    let q = pg::execute(s.c, o, b);
    let y = pg::sync(s.c, o);
    // A message longer than MAX_MESSAGE broke the connection: none is sent.
    guard s.c.state != pg::BROKEN else { return down(p, t, pg::CONNECTION_FAILURE, s.c.reason); }
    if t.first < 0 { t.first = if q >= 0 { q } else { y }; }
    // More than 65535 parameters: the Bind is dropped, and the query fails
    // with this code once the server has answered the rest.
    if q < 0 { t.code.append("54023"); }
    let sent = pool_send(s, o);
    if sent < 0 { return down(p, t, pg::CONNECTION_FAILURE, "sending to the server failed"); }
    return wait(p, t, out, if sent == 0 { http::WRITABLE } else { http::READABLE }, ms);
}

fn bit(k: i64) -> u64 { (1 as u64) << k }

// The number of p's statement for sql, kept from now on if it's new, or -1
// when STATEMENTS or STATEMENT_TEXT has no room for it.
fn pool_statement(p: Pool&, sql: const u8[:]) -> i64 {
    var from = 0;
    for k in p.statements {
        let to = p.ends[k] as i64;
        if p.sql[from..to] == sql { return k; }
        from = to;
    }
    guard p.statements < STATEMENTS && p.sql.len + sql.len <= STATEMENT_TEXT else { return -1; }
    p.sql.append(sql);
    p.ends[p.statements] = p.sql.len as! i32;
    p.statements++;
    return p.statements - 1;
}

// Reads the answers on t's connection: those to queries sent before t's,
// dropped, then, once t's answer has arrived whole, each of its rows to R.
fn answer<R>(p: Pool&, t: Ticket&, out: http::Reply, ms: i64, open: bool) -> i64 {
    let s .= p.slots[t.conn];
    var count = 0;
    var failed = false;
    var code:    u8[..5] = [];
    var message: u8[>..] = [];
    loop {
        guard s.c.count > 0 else { return down(p, t, pg::CONNECTION_FAILURE, "the connection lost track of the query"); }
        if s.c.next - s.c.count >= t.first && !whole_answer(s) {
            guard s.at > 0 || s.len < POOL_INPUT else {
                return down(p, t, pg::CONNECTION_FAILURE, "the answer is longer than POOL_INPUT");
            }
            return more(p, t, out, ms, open);
        }
        var o: u8[>..] = [];
        let e, body = pg::step(s.c, s.input[s.at..s.len], o);
        s.at += s.c.used;
        if e == pg::WANT_INPUT { return more(p, t, out, ms, open); }
        if e == pg::FAILED { return lost_slot(p, t, body); }
        if e == pg::ERROR && pg::field(body, 'C') == pg::INVALID_SQL_STATEMENT_NAME { s.prepared = 0; }
        guard s.c.seq >= t.first else { continue; }
        if e == pg::ROW {
            R(Row { c: s.c, body: body });
        } else if e == pg::DONE {
            count = rows(body);
        } else if e == pg::ERROR {
            // 42P05 says the connection has the statement, which the mask may
            // have lost to a 26000 after a gone request's Parse failed.
            if s.c.seq == t.parse && t.statement >= 0 && pg::field(body, 'C') != "42P05" {
                s.prepared &= ~bit(t.statement);
            }
            if !failed {
                failed = true;
                code.append(pg::field(body, 'C')[..min(pg::field(body, 'C').len, 5)]);
                message.append(pg::field(body, 'M'));
            }
        } else if e == pg::READY {
            compact(s);
            release(p, t.conn);
            if failed { return fails(p, t, code, message); }
            guard t.code.len == 0 else { return fails(p, t, "54023", "more than 65535 parameters, Postgres's limit"); }
            t.state = TICKET_DONE;
            return count;
        }
    }
}

// Reads what arrived on s with no query waiting, such as a notice, or the
// FATAL error of a server that ends the session: false for that.
fn idle_ok(s: Slot&) -> bool {
    guard s.c.count == 0 else { return true; }
    loop {
        var o: u8[>..] = [];
        let e, body = pg::step(s.c, s.input[s.at..s.len], o);
        s.at += s.c.used;
        if e == pg::FAILED { return false; }
        if e == pg::WANT_INPUT { return true; }
    }
}

// Waits for more of the answer on t's connection, or, once the server has
// closed it, fails with the error it sent before, if any.
fn more(p: Pool&, t: Ticket&, out: http::Reply, ms: i64, open: bool) -> i64 {
    let s .= p.slots[t.conn];
    if open {
        compact(s);
        return wait(p, t, out, http::READABLE, ms);
    }
    loop {
        var o: u8[>..] = [];
        let e, body = pg::step(s.c, s.input[s.at..s.len], o);
        s.at += s.c.used;
        if e == pg::FAILED { return lost_slot(p, t, body); }
        if e == pg::WANT_INPUT { return down(p, t, pg::CONNECTION_FAILURE, "the server closed the connection, or receiving failed"); }
    }
}

// Whether s's input holds a whole ReadyForQuery: the end of the answer to
// the last query sent, when no other is waiting before it.
fn whole_answer(s: const Slot&) -> bool {
    var at = s.at;
    while at + 5 <= s.len {
        let size = get32(s.input, at + 1);
        guard size >= 4 && at + 1 + size <= s.len else { return false; }
        if s.input[at] == 'Z' { return true; }
        at += 1 + size;
    }
    return false;
}

// Reads what the socket holds into s's input, while there is room: false
// once the server has closed it, or it failed.
fn pull(s: Slot&) -> bool {
    loop {
        if s.len == POOL_INPUT {
            guard s.at > 0 else { return true; }
            compact(s);
        }
        if tls::ok(s.tls_conn) {
            var clear: u8[16384] = [0; 16384];
            let clear_size = min(clear.len, POOL_INPUT - s.len);
            let clear_count = tls::read(s.tls_conn, clear[..clear_size]);
            if clear_count > 0 {
                for i in clear_count { s.input[s.len + i] = clear[i]; }
                s.len += clear_count;
                continue;
            }
            if clear_count != tls::WANT_INPUT { return false; }
            var wire: u8[16384] = [0; 16384];
            let wire_count = http::recv(s.s, wire);
            if wire_count == -http::EAGAIN { return true; }
            guard wire_count > 0 && tls::feed(s.tls_conn, wire[..wire_count]) == wire_count else { return false; }
            continue;
        }
        let n = http::recv(s.s, s.input[s.len..]);
        if n == -http::EAGAIN { return true; }
        guard n > 0 else { return false; }
        s.len += n;
    }
}

// Moves what step hasn't read to the front of s's input.
fn compact(s: Slot&) {
    guard s.at > 0 else { return; }
    let keep = s.len - s.at;
    for i in keep { s.input[i] = s.input[s.at + i]; }
    s.at = 0;
    s.len = keep;
}

// Waits for t's connection to be ready for events.
fn wait(p: Pool&, t: Ticket&, out: http::Reply, events: u32, ms: i64) -> i64 {
    let e = http::wait_socket(out, p.slots[t.conn].s, events, ms);
    guard e.code == 0 else {
        var why: u8[>..] = [];
        format(why, "wait_socket fails with ", e.code, ": the loop must be serve_epoll's, or serve's on io_uring");
        return down(p, t, pg::CONNECTION_FAILURE, why);
    }
    return WAITS;
}

// Closes s's socket, which the next request to take it connects again.
fn hang_up(s: Slot&) {
    if tls::ok(s.tls_conn) {
        tls::free(s.tls_conn);
        s.tls_conn = tls::Conn { .. };
    }
    http::hangup(s.s);
    s.phase = SLOT_CLOSED;
    s.tls_attempted = false;
    s.tls_status = -4;
    s.wire_at = 0;
    s.wire_len = 0;
    s.at = 0;
    s.len = 0;
    s.prepared = 0;
}

// t's connection failed: closes it, hands it on, and fails t.
fn down(p: Pool&, t: Ticket&, code: const u8[:], why: const u8[:]) -> i64 {
    hang_up(p.slots[t.conn]);
    release(p, t.conn);
    return fails(p, t, code, why);
}

// t's connection broke in step: with the server's error, when it sent one.
fn lost_slot(p: Pool&, t: Ticket&, body: const u8[:]) -> i64 {
    var why: u8[>..] = [];
    let code = pg::field(body, 'C');
    why.append(if code.len > 0 { pg::field(body, 'M') } else { p.slots[t.conn].c.reason });
    return down(p, t, if code.len > 0 { code } else { pg::CONNECTION_FAILURE }, why);
}

// Ends t with code and why.
fn fails(p: Pool&, t: Ticket&, code: const u8[:], why: const u8[:]) -> i64 {
    t.state = TICKET_DONE;
    t.code.clear();
    t.code.append(code[..min(code.len, 5)]);
    p.reason.clear();
    p.reason.append(why[..min(why.len, 120)]);
    return FAILS;
}
