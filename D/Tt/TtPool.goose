// A worker-local, event-loop-driven pool for concurrent Tarantool requests.
// Each active request owns one connection; excess requests wait in a bounded
// queue. Import this file beside Tt.goose and create one pool inside each
// goose-http worker. Response bytes belong to the request ticket.
namespace Tt;

import binary;
import http from "github.com/kaitk/goose-http@v0.5.10";
import http.socket;
import S from "../../S";

const TarantoolPoolMaxMessage:     i64 = 65536;
const TarantoolPoolBufferSize:     i64 = 65664;
const TarantoolPoolMaxConnections: i64 = 128;
const TarantoolPoolMaxWaiters:     i64 = 65536;
const TarantoolPoolResolvedMax:    i64 = 8;

let TARANTOOL_POOL_CLOSED:           u8 = 0;
let TARANTOOL_POOL_CONNECTING:       u8 = 1;
let TARANTOOL_POOL_GREETING:         u8 = 2;
let TARANTOOL_POOL_AUTH_WRITING:     u8 = 3;
let TARANTOOL_POOL_AUTH_READING:     u8 = 4;
let TARANTOOL_POOL_READY:            u8 = 5;
let TARANTOOL_POOL_REQUEST_WRITING:  u8 = 6;
let TARANTOOL_POOL_RESPONSE_READING: u8 = 7;

let TARANTOOL_TICKET_NEW:      u8 = 0;
let TARANTOOL_TICKET_QUEUED:   u8 = 1;
let TARANTOOL_TICKET_OWNED:    u8 = 2;
let TARANTOOL_TICKET_FINISHED: u8 = 3;

let TARANTOOL_POOL_MAIL_TAG: i32 = 0x7474;

struct TarantoolPoolSlot {
    socket:        http::Socket      = http::Socket { .. },
    phase:         u8                = TARANTOOL_POOL_CLOSED,
    address_index: i64               = 0,
    sync:          u64               = 0,
    owner:         http::MailAddress = http::MailAddress { .. },
}

// TarantoolPool belongs to one HTTP worker. Never share it between Goose
// threads; each thread has its own sockets and request mailboxes.
root struct TarantoolPool {
    host:           u8[>..] = [],
    port:           i64     = 0,
    username:       u8[>..] = [],
    password:       u8[>..] = [],
    resolved:       u8[16 * TarantoolPoolResolvedMax],
    resolved_count: i64                    = 0,
    resolve_error:  i32                    = 0,
    waiting:        i64                    = 0,
    wait_head:      i64                    = 0,
    waiters:        http::MailAddress[>..] = [],
    slots:          TarantoolPoolSlot[>..] = [],
}

// A ticket lives in the request's HTTP state until its response or failure.
// The request frame and response body are owned here across asynchronous
// events. Reset it on the next HTTP REQUEST event before reuse.
struct TarantoolPoolTicket {
    state:            u8                          = TARANTOOL_TICKET_NEW,
    connection:       i64                         = -1,
    address:          http::MailAddress           = http::MailAddress { .. },
    wait_ms:          i64                         = 0,
    request_type:     u64                         = 0,
    request_body_len: i64                         = 0,
    tx_offset:        i64                         = 0,
    tx_len:           i64                         = 0,
    sent:             i64                         = 0,
    input_offset:     i64                         = 0,
    input_len:        i64                         = 0,
    response_code:    i64                         = 0,
    response_offset:  i64                         = 0,
    response_len:     i64                         = 0,
    error:            http::Error                 = http::Error { .. },
    storage_len:      i64                         = 0,
    storage:          u8[TarantoolPoolBufferSize] = [0; TarantoolPoolBufferSize],
}

// body borrows ticket storage and remains valid until that ticket is reused.
struct TarantoolPoolResponse {
    complete: bool        = false,
    waiting:  bool        = false,
    status:   i64         = 0,
    body:     const u8[:] = "",
    error:    http::Error = http::Error { .. },
}

// TarantoolPoolOpen creates a worker-local pool. pool_size is capped at 128
// sockets and max_waiters at 65,536 request tickets.
fn TarantoolPoolOpen(
    pool:      TarantoolPool&, host: const u8[:], port: i64, username: const u8[:], password: const u8[:],
    pool_size: i64, max_waiters: i64,
) -> bool {
    if host.len == 0 || port <= 0 || port >= 65536 || pool_size <= 0
        || pool_size > TarantoolPoolMaxConnections || max_waiters <= 0
        || max_waiters > TarantoolPoolMaxWaiters || (username.len == 0 && password.len > 0)
        || pool.port != 0 || pool.slots.len != 0 {
        return false;
    }
    pool.port = port;
    pool.waiting = 0;
    pool.wait_head = 0;
    pool.host.append(host);
    pool.username.append(username);
    pool.password.append(password);
    let _, is_literal = http::literal(host);
    if !is_literal {
        let count = http::net_resolve(host, pool.resolved);
        if count > 0 { pool.resolved_count = count; }
        else { pool.resolve_error = -count; }
    }
    for _ in pool_size { pool.slots.push(TarantoolPoolSlot { .. }); }
    for _ in max_waiters { pool.waiters.push(http::MailAddress { .. }); }
    return true;
}

// TarantoolPoolClose hangs up the worker's sockets after its event loop exits.
fn TarantoolPoolClose(pool: TarantoolPool&) {
    for index in pool.slots.len {
        tarantool_pool_hangup(pool.slots[index]);
        pool.slots[index].owner = http::MailAddress { .. };
    }
    pool.waiting = 0;
    pool.wait_head = 0;
    pool.slots.clear();
    pool.waiters.clear();
    pool.host.clear();
    pool.username.clear();
    pool.password.clear();
    pool.port = 0;
    pool.resolved_count = 0;
    pool.resolve_error = 0;
}

// TarantoolPoolRequest starts one request on REQUEST and resumes it on WAKE.
// The body must be one complete MessagePack map. Concurrent route exchanges
// use separate tickets and can occupy different pool connections.
fn TarantoolPoolRequest(
    pool: TarantoolPool&, ticket: TarantoolPoolTicket&, ev: http::Event,
    out:  http::Reply, request_type: u64, body: const u8[:], wait_ms: i64,
) -> TarantoolPoolResponse {
    if ev.kind == http::REQUEST {
        if ticket.state != TARANTOOL_TICKET_NEW && ticket.state != TARANTOOL_TICKET_FINISHED {
            return tarantool_pool_error(ticket, "Tarantool pool ticket already active", 409);
        }
        tarantool_pool_ticket_reset(ticket);
        let body_end, body_ok = S::MsgpValueEnd(body, 0);
        let _, _, is_map = S::MsgpMapHeaderAt(body, 0);
        if request_type > 0x7F || !body_ok || !is_map || body_end != body.len
            || body.len > TarantoolPoolMaxMessage - 14 || wait_ms <= 0 || wait_ms > 2147483647 {
            return tarantool_pool_error(ticket, "Tarantool pool request arguments", 400);
        }
        ticket.request_type = request_type;
        if !tarantool_pool_append(ticket, body) {
            return tarantool_pool_error(ticket, "Tarantool pool request exceeds buffer limit", 413);
        }
        ticket.request_body_len = body.len;
        ticket.wait_ms = wait_ms;
    } else if ticket.state == TARANTOOL_TICKET_NEW || ticket.state == TARANTOOL_TICKET_FINISHED {
        return tarantool_pool_response(ticket);
    }

    if ev.kind == http::TIMEOUT {
        if ticket.state == TARANTOOL_TICKET_OWNED && tarantool_pool_owns(pool, ticket) {
            tarantool_pool_hangup(pool.slots[ticket.connection]);
            tarantool_pool_release(pool, ticket.connection);
        }
        return tarantool_pool_error(
            ticket,
            if ev.tag == http::NO_ROOM { "Tarantool pool waiting limit" } else { "Tarantool pool timeout" },
            if ev.tag == http::NO_ROOM { 503 } else { 504 },
        );
    }
    if ev.kind == http::CLOSED {
        if ticket.state == TARANTOOL_TICKET_OWNED && tarantool_pool_owns(pool, ticket) {
            tarantool_pool_hangup(pool.slots[ticket.connection]);
            tarantool_pool_release(pool, ticket.connection);
        }
        return tarantool_pool_error(ticket, "Tarantool pool client closed", 499);
    }

    if ticket.state == TARANTOOL_TICKET_QUEUED {
        if ev.kind != http::WAKE { return tarantool_pool_response(ticket); }
        if ev.tag != TARANTOOL_POOL_MAIL_TAG {
            http::later(out, ticket.wait_ms as i32);
            return tarantool_pool_response(ticket);
        }
        let connection = tarantool_pool_handed(ev.data);
        if connection < 0 || connection >= pool.slots.len
            || pool.slots[connection].owner.key != ticket.address.key {
            return tarantool_pool_response(ticket);
        }
        ticket.connection = connection;
        ticket.state = TARANTOOL_TICKET_OWNED;
    }

    if ticket.state == TARANTOOL_TICKET_NEW {
        let acquired = tarantool_pool_acquire(pool, ticket, out);
        if !acquired { return tarantool_pool_response(ticket); }
    }
    if ticket.state != TARANTOOL_TICKET_OWNED || !tarantool_pool_owns(pool, ticket) {
        return tarantool_pool_error(ticket, "Tarantool pool ticket lost its connection", 500);
    }
    return tarantool_pool_drive(pool, ticket, out);
}

fn tarantool_pool_ticket_reset(ticket: TarantoolPoolTicket&) {
    ticket.state = TARANTOOL_TICKET_NEW;
    ticket.connection = -1;
    ticket.address = http::MailAddress { .. };
    ticket.wait_ms = 0;
    ticket.request_type = 0;
    ticket.request_body_len = 0;
    ticket.tx_offset = 0;
    ticket.tx_len = 0;
    ticket.sent = 0;
    ticket.input_offset = 0;
    ticket.input_len = 0;
    ticket.response_code = 0;
    ticket.response_offset = 0;
    ticket.response_len = 0;
    ticket.error = http::Error { .. };
    ticket.storage_len = 0;
}

fn tarantool_pool_response(ticket: TarantoolPoolTicket&) -> TarantoolPoolResponse {
    let body = if ticket.state == TARANTOOL_TICKET_FINISHED
        && ticket.response_len > 0 {
        ticket.storage[ticket.response_offset..ticket.response_offset + ticket.response_len]
    } else { "" };
    return TarantoolPoolResponse {
        complete: ticket.state == TARANTOOL_TICKET_FINISHED,
        waiting:  ticket.state == TARANTOOL_TICKET_QUEUED || ticket.state == TARANTOOL_TICKET_OWNED,
        status:   ticket.response_code,
        body:     body,
        error:    ticket.error,
    };
}

fn tarantool_pool_error(ticket: TarantoolPoolTicket&, call: const u8[:], code: i32) -> TarantoolPoolResponse {
    ticket.storage_len = 0;
    ticket.request_body_len = 0;
    ticket.tx_offset = 0;
    ticket.tx_len = 0;
    ticket.input_offset = 0;
    ticket.input_len = 0;
    ticket.response_offset = 0;
    ticket.response_len = 0;
    ticket.error = http::Error { call: call, code: code };
    ticket.state = TARANTOOL_TICKET_FINISHED;
    return tarantool_pool_response(ticket);
}

fn tarantool_pool_owns(pool: TarantoolPool&, ticket: TarantoolPoolTicket&) -> bool {
    return ticket.connection >= 0 && ticket.connection < pool.slots.len
        && pool.slots[ticket.connection].owner.key == ticket.address.key;
}

fn tarantool_pool_acquire(
    pool: TarantoolPool&, ticket: TarantoolPoolTicket&, out: http::Reply,
) -> bool {
    ticket.address = http::later(out, ticket.wait_ms as i32);
    loop {
        var ready = -1;
        var available = -1;
        var abandoned = -1;
        for index in pool.slots.len {
            let slot .= pool.slots[index];
            if slot.owner.key == 0 {
                if slot.phase == TARANTOOL_POOL_READY {
                    ready = index;
                    break;
                }
                if available < 0 { available = index; }
            } else if abandoned < 0 && !http::mail_live(slot.owner) {
                abandoned = index;
            }
        }
        if abandoned >= 0 {
            tarantool_pool_hangup(pool.slots[abandoned]);
            pool.slots[abandoned].owner = http::MailAddress { .. };
            continue;
        }
        if ready >= 0 && pool.waiting > 0 {
            tarantool_pool_release(pool, ready);
            if pool.slots[ready].owner.key != 0 { continue; }
        }
        let connection = if ready >= 0 { ready } else { available };
        if connection >= 0 {
            pool.slots[connection].owner = ticket.address;
            ticket.connection = connection;
            ticket.state = TARANTOOL_TICKET_OWNED;
            return true;
        }
        break;
    }

    if pool.waiting == pool.waiters.len { tarantool_pool_forget_gone(pool); }
    if pool.waiting >= pool.waiters.len {
        tarantool_pool_error(ticket, "Tarantool pool waiter queue is full", 503);
        return false;
    }
    pool.waiters[(pool.wait_head + pool.waiting) % pool.waiters.len] = ticket.address;
    pool.waiting++;
    ticket.state = TARANTOOL_TICKET_QUEUED;
    return false;
}

fn tarantool_pool_forget_gone(pool: TarantoolPool&) {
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

fn tarantool_pool_release(pool: TarantoolPool&, connection: i64) {
    let slot .= pool.slots[connection];
    slot.owner = http::MailAddress { .. };
    var number: u8[4] = [0; 4];
    number[0] = connection as! u8;
    number[1] = (connection >> 8) as! u8;
    number[2] = (connection >> 16) as! u8;
    number[3] = (connection >> 24) as! u8;
    while pool.waiting > 0 {
        let waiter = pool.waiters[pool.wait_head];
        let sent = http::mail_send(waiter, TARANTOOL_POOL_MAIL_TAG, number);
        if sent == http::FULL { return; }
        pool.wait_head = (pool.wait_head + 1) % pool.waiters.len;
        pool.waiting--;
        if sent == http::SENT {
            slot.owner = waiter;
            return;
        }
    }
}

fn tarantool_pool_handed(data: const u8[:]) -> i64 {
    if data.len != 4 { return -1; }
    return data[0] | ((data[1] as i64) << 8) | ((data[2] as i64) << 16)
        | ((data[3] as i64) << 24);
}

fn tarantool_pool_wait(
    pool: TarantoolPool&, ticket: TarantoolPoolTicket&, out: http::Reply, events: u32,
) -> TarantoolPoolResponse {
    let err = http::wait_socket(out, pool.slots[ticket.connection].socket, events, ticket.wait_ms);
    if err.code != 0 { return tarantool_pool_fail(pool, ticket, err); }
    return tarantool_pool_response(ticket);
}

// Starts the next address resolved before the worker entered its event loop.
fn tarantool_pool_connect_resolved(
    pool: TarantoolPool&, slot: TarantoolPoolSlot&, previous_error: i64,
) -> http::Error {
    var code = previous_error;
    while slot.address_index < pool.resolved_count {
        let start = slot.address_index * 16;
        let fd = http::net_connect(
            pool.resolved[start..start + 16], pool.port as i32, 0,
        );
        if fd < 0 {
            code = -fd;
            slot.address_index++;
            continue;
        }
        slot.socket = http::Socket { fd: fd };
        slot.phase = TARANTOOL_POOL_CONNECTING;
        return http::Error { call: "connect", code: 0 };
    }
    return http::Error { call: "connect", code: code };
}

fn tarantool_pool_drive(
    pool: TarantoolPool&, ticket: TarantoolPoolTicket&, out: http::Reply,
) -> TarantoolPoolResponse {
    while true {
        let connection = ticket.connection;
        let slot .= pool.slots[connection];
        if slot.phase == TARANTOOL_POOL_CLOSED {
            if pool.resolve_error != 0 {
                return tarantool_pool_fail(
                    pool, ticket, http::Error { call: "resolve", code: pool.resolve_error },
                );
            }
            if pool.resolved_count > 0 {
                slot.address_index = 0;
                let err = tarantool_pool_connect_resolved(pool, slot, http::ECONNREFUSED);
                if err.code != 0 { return tarantool_pool_fail(pool, ticket, err); }
                ticket.input_offset = ticket.request_body_len;
                ticket.input_len = 0;
                return tarantool_pool_wait(pool, ticket, out, http::WRITABLE);
            }
            let socket, err = http::connect_start(pool.host, pool.port);
            if err.code != 0 { return tarantool_pool_fail(pool, ticket, err); }
            slot.socket = socket;
            slot.phase = TARANTOOL_POOL_CONNECTING;
            ticket.input_offset = ticket.request_body_len;
            ticket.input_len = 0;
        }
        if slot.phase == TARANTOOL_POOL_CONNECTING {
            let err = http::connected(slot.socket);
            if err.code == http::EINPROGRESS {
                return tarantool_pool_wait(pool, ticket, out, http::WRITABLE);
            }
            if err.code != 0 && pool.resolved_count > 0 {
                http::hangup(slot.socket);
                slot.phase = TARANTOOL_POOL_CLOSED;
                slot.address_index++;
                let next = tarantool_pool_connect_resolved(pool, slot, err.code);
                if next.code != 0 { return tarantool_pool_fail(pool, ticket, next); }
                continue;
            }
            if err.code != 0 { return tarantool_pool_fail(pool, ticket, err); }
            slot.phase = TARANTOOL_POOL_GREETING;
        }
        if slot.phase == TARANTOOL_POOL_GREETING {
            let read = tarantool_pool_read_to(ticket, slot.socket, 128);
            if read == 0 { return tarantool_pool_wait(pool, ticket, out, http::READABLE); }
            if read < 0 { return tarantool_pool_fail_text(pool, ticket, "Tarantool greeting read failed", 502); }
            if pool.username.len > 0 {
                let greeting_offset = ticket.input_offset;
                let scramble, valid = TarantoolChapScramble(
                    pool.password, ticket.storage[greeting_offset + 64..greeting_offset + 108],
                );
                if !valid { return tarantool_pool_fail_text(pool, ticket, "Tarantool greeting salt", 502); }
                let auth_body = TarantoolAuthBody(pool.username, scramble);
                let auth_frame, frame_ok = TarantoolFrame(IPROTO_AUTH, 1, auth_body);
                if !frame_ok { return tarantool_pool_fail_text(pool, ticket, "Tarantool auth frame", 502); }
                ticket.storage_len = ticket.request_body_len;
                ticket.tx_offset = ticket.storage_len;
                ticket.tx_len = auth_frame.len;
                if !tarantool_pool_append(ticket, auth_frame) {
                    return tarantool_pool_fail_text(pool, ticket, "Tarantool auth frame exceeds buffer limit", 502);
                }
                ticket.sent = 0;
                ticket.input_offset = ticket.storage_len;
                ticket.input_len = 0;
                slot.phase = TARANTOOL_POOL_AUTH_WRITING;
                continue;
            }
            slot.sync = 0;
            ticket.storage_len = ticket.request_body_len;
            ticket.input_offset = ticket.request_body_len;
            ticket.input_len = 0;
            slot.phase = TARANTOOL_POOL_READY;
        }
        if slot.phase == TARANTOOL_POOL_AUTH_WRITING || slot.phase == TARANTOOL_POOL_REQUEST_WRITING {
            let sent = tarantool_pool_flush(ticket, slot.socket);
            if sent == 0 { return tarantool_pool_wait(pool, ticket, out, http::WRITABLE); }
            if sent < 0 { return tarantool_pool_fail_text(pool, ticket, "Tarantool request write failed", 502); }
            ticket.sent = 0;
            slot.phase = if slot.phase == TARANTOOL_POOL_AUTH_WRITING {
                ticket.storage_len = ticket.request_body_len;
                ticket.input_offset = ticket.request_body_len;
                ticket.input_len = 0;
                TARANTOOL_POOL_AUTH_READING
            } else {
                ticket.storage_len = 0;
                ticket.request_body_len = 0;
                ticket.input_offset = 0;
                ticket.input_len = 0;
                TARANTOOL_POOL_RESPONSE_READING
            };
        }
        if slot.phase == TARANTOOL_POOL_AUTH_READING || slot.phase == TARANTOOL_POOL_RESPONSE_READING {
            let read = tarantool_pool_read_frame(ticket, slot.socket);
            if read == 0 { return tarantool_pool_wait(pool, ticket, out, http::READABLE); }
            if read < 0 { return tarantool_pool_fail_text(pool, ticket, "Tarantool response frame invalid or incomplete", 502); }
            let input_start = ticket.input_offset;
            let status, sync, response_body, valid = TarantoolResponseParts(
                ticket.storage[input_start + 5..input_start + ticket.input_len],
            );
            if !valid { return tarantool_pool_fail_text(pool, ticket, "Tarantool response MessagePack invalid", 502); }
            if slot.phase == TARANTOOL_POOL_AUTH_READING {
                if sync != 1 || status != 0 {
                    return tarantool_pool_fail(pool, ticket, http::Error { call: "Tarantool auth", code: if status != 0 { status as! i32 } else { 502 } });
                }
                slot.sync = 1;
                slot.phase = TARANTOOL_POOL_READY;
                ticket.storage_len = ticket.request_body_len;
                ticket.input_offset = ticket.request_body_len;
                ticket.input_len = 0;
                ticket.tx_offset = 0;
                ticket.tx_len = 0;
                continue;
            }
            if sync != (slot.sync as i64) {
                return tarantool_pool_fail_text(pool, ticket, "Tarantool response sync mismatch", 502);
            }
            ticket.response_code = status;
            ticket.storage_len = 0;
            if !tarantool_pool_append(ticket, response_body) {
                return tarantool_pool_fail_text(pool, ticket, "Tarantool response exceeds buffer limit", 502);
            }
            ticket.response_offset = 0;
            ticket.response_len = response_body.len;
            if status != 0 {
                ticket.error = http::Error { call: "Tarantool server", code: status as! i32 };
                if TarantoolShouldDisconnect(ticket.error) { tarantool_pool_hangup(slot); }
                else { slot.phase = TARANTOOL_POOL_READY; }
            } else {
                slot.phase = TARANTOOL_POOL_READY;
            }
            ticket.state = TARANTOOL_TICKET_FINISHED;
            ticket.request_body_len = 0;
            ticket.input_offset = 0;
            ticket.input_len = 0;
            ticket.tx_offset = 0;
            ticket.tx_len = 0;
            tarantool_pool_release(pool, connection);
            return tarantool_pool_response(ticket);
        }
        if slot.phase == TARANTOOL_POOL_READY {
            if slot.sync >= 0xFFFFFFFF { return tarantool_pool_fail_text(pool, ticket, "Tarantool sync range exhausted", 502); }
            slot.sync++;
            let frame, frame_ok = TarantoolFrame(
                ticket.request_type, slot.sync as! u32, ticket.storage[..ticket.request_body_len],
            );
            if !frame_ok { return tarantool_pool_fail_text(pool, ticket, "Tarantool request frame invalid", 400); }
            ticket.storage_len = 0;
            ticket.tx_offset = 0;
            ticket.tx_len = frame.len;
            if !tarantool_pool_append(ticket, frame) {
                return tarantool_pool_fail_text(pool, ticket, "Tarantool request frame exceeds buffer limit", 400);
            }
            ticket.sent = 0;
            slot.phase = TARANTOOL_POOL_REQUEST_WRITING;
            continue;
        }
        return tarantool_pool_fail_text(pool, ticket, "Tarantool pool connection phase invalid", 500);
    }
    return tarantool_pool_error(ticket, "Tarantool pool drive stopped", 500);
}

fn tarantool_pool_read_to(
    ticket: TarantoolPoolTicket&, socket: http::Socket, target: i64,
) -> i64 {
    if target < ticket.input_len || target > TarantoolPoolMaxMessage + 128
        || ticket.input_offset + target > ticket.storage.len { return -1; }
    var scratch: u8[4096] = [0; 4096];
    while ticket.input_len < target {
        let size = min(scratch.len, target - ticket.input_len);
        let received = http::recv(socket, scratch[..size]);
        if received == -http::EAGAIN { return 0; }
        if received <= 0 { return -1; }
        if !tarantool_pool_append(ticket, scratch[..received]) { return -1; }
        ticket.input_len += received;
    }
    return 1;
}

fn tarantool_pool_read_frame(ticket: TarantoolPoolTicket&, socket: http::Socket) -> i64 {
    let prefix = tarantool_pool_read_to(ticket, socket, 5);
    if prefix != 1 { return prefix; }
    let start = ticket.input_offset;
    if ticket.storage[start] != 0xCE { return -1; }
    let length, valid = binary::read_u32be(ticket.storage, start + 1);
    if !valid || length == 0 || length > TarantoolPoolMaxMessage { return -1; }
    return tarantool_pool_read_to(ticket, socket, length + 5);
}

fn tarantool_pool_flush(ticket: TarantoolPoolTicket&, socket: http::Socket) -> i64 {
    while ticket.sent < ticket.tx_len {
        let start = ticket.tx_offset + ticket.sent;
        let sent = http::send(socket, ticket.storage[start..ticket.tx_offset + ticket.tx_len]);
        if sent == -http::EAGAIN { return 0; }
        if sent <= 0 { return -1; }
        ticket.sent += sent;
    }
    return 1;
}

fn tarantool_pool_append(ticket: TarantoolPoolTicket&, bytes: const u8[:]) -> bool {
    if bytes.len > ticket.storage.len - ticket.storage_len { return false; }
    for index in bytes.len { ticket.storage[ticket.storage_len + index] = bytes[index]; }
    ticket.storage_len += bytes.len;
    return true;
}

fn tarantool_pool_fail_text(
    pool: TarantoolPool&, ticket: TarantoolPoolTicket&, call: const u8[:], code: i32,
) -> TarantoolPoolResponse {
    return tarantool_pool_fail(pool, ticket, http::Error { call: call, code: code });
}

fn tarantool_pool_fail(
    pool: TarantoolPool&, ticket: TarantoolPoolTicket&, err: http::Error,
) -> TarantoolPoolResponse {
    if tarantool_pool_owns(pool, ticket) {
        tarantool_pool_hangup(pool.slots[ticket.connection]);
        tarantool_pool_release(pool, ticket.connection);
    }
    ticket.storage_len = 0;
    ticket.request_body_len = 0;
    ticket.tx_offset = 0;
    ticket.tx_len = 0;
    ticket.input_offset = 0;
    ticket.input_len = 0;
    ticket.response_offset = 0;
    ticket.response_len = 0;
    ticket.error = err;
    ticket.state = TARANTOOL_TICKET_FINISHED;
    return tarantool_pool_response(ticket);
}

fn tarantool_pool_hangup(slot: TarantoolPoolSlot&) {
    if slot.phase != TARANTOOL_POOL_CLOSED { http::hangup(slot.socket); }
    slot.socket = http::Socket { .. };
    slot.phase = TARANTOOL_POOL_CLOSED;
    slot.sync = 0;
}
