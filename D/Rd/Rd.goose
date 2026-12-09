import std;
import A from "../../A";
import http from "github.com/kaitk/goose-http@v0.5.10";
import http.socket;
import json;
import M from "../../M";
import S from "../../S";

namespace Rd;

const RedisDefaultHost:          u8[:] = "127.0.0.1";
const RedisDefaultPort:          i64   = 6379;
const RedisMaxReplyBytes:        i64   = 67108864;
const RedisMaxReplyItems:        i64   = 1000000;
const RedisMaxCachedConnections: i64   = 64;
const RedisMaxNodeHostBytes:     i64   = 256;

const RedisReplyInvalid:  u8  = 0;
const RedisReplySimple:   u8  = 1;
const RedisReplyBulk:     u8  = 2;
const RedisReplyInteger:  u8  = 3;
const RedisReplyNil:      u8  = 5;
const RedisReplyError:    u8  = 6;
const RedisRedirectMoved: u8  = 1;
const RedisRedirectAsk:   u8  = 2;
const RedisMaxRedirects:  i64 = 8;

struct RedisNodeConnection {
    port:      i64          = 0,
    socket:    http::Socket = http::Socket { .. },
    connected: bool         = false,
    host:      u8[256]      = [0; 256],
    host_len:  i64          = 0,
}

root struct RedisSession {
    socket:             http::Socket,
    host:               u8[>..]                  = [],
    password:           u8[>..]                  = [],
    prefix:             u8[>..]                  = [],
    port:               i64                      = RedisDefaultPort,
    database:           i64                      = 0,
    timeout_ms:         i64                      = 5000,
    connected:          bool                     = false,
    closed:             bool                     = false,
    cluster_mode:       bool                     = false,
    seed_host:          u8[>..]                  = [],
    seed_port:          i64                      = RedisDefaultPort,
    active_node:        i64                      = -1,
    next_node_to_evict: i64                      = 0,
    node_connections:   RedisNodeConnection[>..] = [],
    slot_routes:        i64[>..]                 = [],
    last_error:         u8[>..]                  = [],
}

struct RedisReply {
    kind:    u8      = RedisReplyInvalid,
    integer: i64     = 0,
    text:    u8[>..] = [],
}

fn no_error() -> http::Error { return http::Error { call: "", code: 0 }; }

fn protocol_error(call: const u8[:]) -> http::Error {
    return http::Error { call: call, code: 22 };
}

fn RedisCommandRequest(args: const u8[:][:]) -> u8[>..], bool {
    if args.len == 0 || args.len > RedisMaxReplyItems { return [], false; }
    var output: u8[>..] = [];
    output.push('*');
    format_int(output, args.len);
    output.append("\r\n");
    for value in args {
        if value.len > RedisMaxReplyBytes { return [], false; }
        if output.len > RedisMaxReplyBytes - value.len { return [], false; }
        output.push('$');
        format_int(output, value.len);
        output.append("\r\n");
        output.append(value);
        output.append("\r\n");
    }
    return output, true;
}

// RedisHashSlot applies Redis Cluster's CRC16 and first-nonempty hash-tag rules.
fn RedisHashSlot(key: const u8[:]) -> i64 {
    var hash_key = key;
    let open = find(key, "{");
    if open >= 0 {
        let close_relative = find(key[open + 1..], "}");
        if close_relative > 0 { hash_key = key[open + 1..open + 1 + close_relative]; }
    }
    var crc: i64 = 0;
    for byte in hash_key {
        crc = crc ^ ((byte as i64) << 8);
        for _ in 8 {
            if (crc & 0x8000) != 0 { crc = ((crc << 1) ^ 0x1021) & 0xffff; }
            else { crc = (crc << 1) & 0xffff; }
        }
    }
    return crc & 0x3fff;
}

fn RedisParseRedirection(error_text: const u8[:], fallback_host: const u8[:]) -> u8, i64, u8[>..], i64, bool {
    let command_end = find(error_text, " ");
    if command_end <= 0 { return 0, -1, [], 0, false; }
    let kind = if error_text[..command_end] == "MOVED" { RedisRedirectMoved }
        else if error_text[..command_end] == "ASK" { RedisRedirectAsk }
        else { return 0, -1, [], 0, false; };

    let slot_start = command_end + 1;
    let slot_end_relative = find(error_text[slot_start..], " ");
    if slot_end_relative <= 0 { return 0, -1, [], 0, false; }
    let slot_end = slot_start + slot_end_relative;
    let slot, slot_ok = S::AsI(error_text[slot_start..slot_end]);
    if !slot_ok || slot < 0 || slot >= 16384 { return 0, -1, [], 0, false; }

    let address_start = slot_end + 1;
    if address_start >= error_text.len { return 0, -1, [], 0, false; }
    let address = error_text[address_start..];
    if find(address, " ") >= 0 || find(address, "\t") >= 0 { return 0, -1, [], 0, false; }

    var host: u8[>..] = [];
    var port_start = 0;
    if address[0] == '[' {
        let closing = find(address, "]");
        if closing <= 1 || closing + 2 >= address.len || address[closing + 1] != ':' {
            return 0, -1, [], 0, false;
        }
        host.append(address[1..closing]);
        port_start = closing + 2;
    } else {
        let colon = find(address, ":");
        if colon < 0 || colon + 1 >= address.len || find(address[colon + 1..], ":") >= 0 {
            return 0, -1, [], 0, false;
        }
        if colon == 0 { host.append(fallback_host); }
        else { host.append(address[..colon]); }
        port_start = colon + 1;
    }
    if host.len == 0 || host.len > RedisMaxNodeHostBytes || find(host, " ") >= 0 || find(host, "/") >= 0 {
        return 0, -1, [], 0, false;
    }
    let port, port_ok = S::AsI(address[port_start..]);
    if !port_ok || port < 1 || port > 65535 { return 0, -1, [], 0, false; }
    return kind, slot, host, port, true;
}

fn redis_command_slot(session: RedisSession&, args: const u8[:][:]) -> i64 {
    if !session.cluster_mode || args.len < 2 { return -1; }
    // The public Redis helpers below are all single-key commands with key at args[1].
    if args[0] != "GET" && args[0] != "SET" && args[0] != "DEL" && args[0] != "TTL"
        && args[0] != "SETEX" && args[0] != "INCR" && args[0] != "DECR"
        && args[0] != "LPUSH" && args[0] != "RPUSH" && args[0] != "LRANGE" {
        return -1;
    }
    return RedisHashSlot(args[1]);
}

fn redis_find_node(session: RedisSession&, host: const u8[:], port: i64) -> i64 {
    if host.len > RedisMaxNodeHostBytes { return -1; }
    for index in session.node_connections.len {
        if session.node_connections[index].port == port && session.node_connections[index].host_len == host.len {
            var same_host = true;
            for byte_index in host.len {
                if session.node_connections[index].host[byte_index] != host[byte_index] { same_host = false; }
            }
            if same_host { return index; }
        }
    }
    return -1;
}

fn redis_cache_node(session: RedisSession&, socket: http::Socket) -> i64 {
    let existing = redis_find_node(session, session.host, session.port);
    if existing >= 0 {
        session.node_connections[existing].socket = socket;
        session.node_connections[existing].connected = true;
        return existing;
    }

    var connection = RedisNodeConnection { .. };
    for byte_index in session.host.len { connection.host[byte_index] = session.host[byte_index]; }
    connection.host_len = session.host.len;
    connection.port = session.port;
    connection.socket = socket;
    connection.connected = true;
    if session.node_connections.len < RedisMaxCachedConnections {
        session.node_connections.push(connection);
        return session.node_connections.len - 1;
    }

    let index = session.next_node_to_evict;
    if session.node_connections[index].connected {
        http::hangup(session.node_connections[index].socket);
    }
    session.slot_routes.clear();
    session.node_connections[index].port = connection.port;
    session.node_connections[index].socket = connection.socket;
    session.node_connections[index].connected = connection.connected;
    session.node_connections[index].host_len = connection.host_len;
    for byte_index in connection.host_len { session.node_connections[index].host[byte_index] = connection.host[byte_index]; }
    session.next_node_to_evict = (index + 1) % RedisMaxCachedConnections;
    return index;
}

fn redis_set_endpoint(session: RedisSession&, host: const u8[:], port: i64) {
    session.host.clear();
    session.host.append(host);
    session.port = port;
    let node = redis_find_node(session, host, port);
    session.active_node = node;
    if node >= 0 && session.node_connections[node].connected {
        session.socket = session.node_connections[node].socket;
        session.connected = true;
    } else {
        session.socket = http::Socket { .. };
        session.connected = false;
    }
}

fn redis_slot_route(session: RedisSession&, slot: i64) -> i64 {
    for index in 0..(session.slot_routes.len / 2) {
        if session.slot_routes[index * 2] == slot { return session.slot_routes[index * 2 + 1]; }
    }
    return -1;
}

fn redis_set_slot_route(session: RedisSession&, slot: i64, node: i64) {
    for index in 0..(session.slot_routes.len / 2) {
        if session.slot_routes[index * 2] == slot {
            session.slot_routes[index * 2 + 1] = node;
            return;
        }
    }
    session.slot_routes.push(slot);
    session.slot_routes.push(node);
}

fn redis_route_cluster_key(session: RedisSession&, slot: i64) {
    if !session.cluster_mode || slot < 0 { return; }
    let route = redis_slot_route(session, slot);
    var host: u8[>..] = [];
    var port = session.seed_port;
    if route >= 0 && route < session.node_connections.len {
        let node = session.node_connections[route];
        host.append(node.host[..node.host_len]);
        port = node.port;
    } else { host.append(session.seed_host); }
    redis_set_endpoint(session, host, port);
}

fn redis_restore_ask_endpoint(session: RedisSession&, host: const u8[:], port: i64) {
    redis_set_endpoint(session, host, port);
}

fn read_exact(socket: http::Socket, length: i64, timeout_ms: i64) -> u8[>..], i64 {
    if length < 0 || length > RedisMaxReplyBytes { return [], -22; }
    var output:  u8[>..]  = [];
    var scratch: u8[4096] = [0; 4096];
    while output.len < length {
        let remaining = length - output.len;
        let request_size = if remaining > scratch.len { scratch.len } else { remaining };
        let received = http::recv(socket, scratch[..request_size], timeout_ms);
        if received == 0 { return [], -1; }
        if received < 0 { return [], received; }
        output.append(scratch[..received]);
    }
    return output, 0;
}

fn read_line(socket: http::Socket, timeout_ms: i64) -> u8[>..], i64 {
    var output: u8[>..] = [];
    var byte:   u8[1]   = [0];
    for _ in 1048576 {
        let received = http::recv(socket, byte, timeout_ms);
        if received == 0 { return [], -1; }
        if received < 0 { return [], received; }
        if byte[0] == '\r' {
            let received_lf = http::recv(socket, byte, timeout_ms);
            if received_lf == 0 { return [], -1; }
            if received_lf < 0 { return [], received_lf; }
            if byte[0] != '\n' { return [], -22; }
            return output, 0;
        }
        output.push(byte[0]);
    }
    return [], -22;
}

fn RedisReadReply(socket: http::Socket, timeout_ms: i64) -> RedisReply, http::Error {
    let marker, marker_code = read_exact(socket, 1, timeout_ms);
    if marker_code != 0 { return RedisReply { .. }, http::Error { call: "Redis reply marker", code: -marker_code }; }
    let line, line_code = read_line(socket, timeout_ms);
    if line_code != 0 { return RedisReply { .. }, http::Error { call: "Redis reply line", code: -line_code }; }
    if marker[0] == '+' { return RedisReply { kind: RedisReplySimple, text: line }, no_error(); }
    if marker[0] == '-' { return RedisReply { kind: RedisReplyError, text: line }, http::Error { call: "Redis server", code: 1 }; }
    if marker[0] == ':' {
        let value, valid = S::AsI(line);
        if !valid { return RedisReply { .. }, protocol_error("Redis integer reply"); }
        return RedisReply { kind: RedisReplyInteger, integer: value }, no_error();
    }
    if marker[0] == '$' {
        let length, valid = S::AsI(line);
        if !valid || length < -1 || length > RedisMaxReplyBytes { return RedisReply { .. }, protocol_error("Redis bulk reply length"); }
        if length == -1 { return RedisReply { kind: RedisReplyNil }, no_error(); }
        let value, value_code = read_exact(socket, length, timeout_ms);
        if value_code != 0 { return RedisReply { .. }, http::Error { call: "Redis bulk reply", code: -value_code }; }
        let suffix, suffix_code = read_exact(socket, 2, timeout_ms);
        if suffix_code != 0 || suffix[0] != '\r' || suffix[1] != '\n' {
            return RedisReply { .. }, protocol_error("Redis bulk reply terminator");
        }
        return RedisReply { kind: RedisReplyBulk, text: value }, no_error();
    }
    if marker[0] == '*' {
        let count, valid = S::AsI(line);
        if !valid || count < -1 || count > RedisMaxReplyItems { return RedisReply { .. }, protocol_error("Redis array reply length"); }
        if count == -1 { return RedisReply { kind: RedisReplyNil }, no_error(); }
        return RedisReply { .. }, protocol_error("Redis array requires a string-array command");
    }
    return RedisReply { .. }, protocol_error("Redis reply type");
}

fn RedisCloseConnections(session: RedisSession&) {
    for index in session.node_connections.len {
        if session.node_connections[index].connected {
            http::hangup(session.node_connections[index].socket);
            session.node_connections[index].connected = false;
        }
    }
    session.node_connections.clear();
    session.socket = http::Socket { .. };
    session.connected = false;
    session.active_node = -1;
    session.next_node_to_evict = 0;
    session.slot_routes.clear();
}

fn RedisDisconnect(session: RedisSession&) {
    if session.connected {
        if session.active_node >= 0 && session.active_node < session.node_connections.len {
            if session.node_connections[session.active_node].connected {
                http::hangup(session.node_connections[session.active_node].socket);
                session.node_connections[session.active_node].connected = false;
            }
        } else {
            http::hangup(session.socket);
        }
    }
    session.socket = http::Socket { .. };
    session.connected = false;
    session.active_node = -1;
}

fn redis_send_command(session: RedisSession&, args: const u8[:][:]) -> RedisReply, http::Error {
    let request, valid = RedisCommandRequest(args);
    if !valid { return RedisReply { .. }, protocol_error("Redis command arguments"); }
    let send_error = http::send_all(session.socket, request, session.timeout_ms);
    if send_error.code != 0 {
        RedisDisconnect(session);
        return RedisReply { .. }, send_error;
    }
    let reply, reply_error = RedisReadReply(session.socket, session.timeout_ms);
    if reply_error.code != 0 {
        session.last_error.clear();
        session.last_error.append(reply.text);
        if reply_error.call != "Redis server" { RedisDisconnect(session); }
        return reply, reply_error;
    }
    session.last_error.clear();
    return reply, no_error();
}

fn expect_ok(reply: RedisReply&) -> bool {
    return reply.kind == RedisReplySimple && reply.text == "OK";
}

fn RedisEnsureConnected(session: RedisSession&) -> http::Error {
    if session.closed { return protocol_error("Redis session is closed"); }
    if session.cluster_mode && session.database != 0 { return protocol_error("Redis Cluster database"); }
    let existing = redis_find_node(session, session.host, session.port);
    if existing >= 0 && session.node_connections[existing].connected {
        session.active_node = existing;
        session.socket = session.node_connections[existing].socket;
        session.connected = true;
        return no_error();
    }
    let socket, connect_error = http::connect(session.host, session.port, session.timeout_ms);
    if connect_error.code != 0 { return connect_error; }
    let node = redis_cache_node(session, socket);
    session.active_node = node;
    session.socket = socket;
    session.connected = true;
    if session.password.len > 0 {
        var auth_args: const u8[:][>..] = ["AUTH", session.password];
        let auth_reply, auth_error = redis_send_command(session, auth_args);
        if auth_error.code != 0 { RedisDisconnect(session); return auth_error; }
        if !expect_ok(auth_reply) { RedisDisconnect(session); return protocol_error("Redis AUTH response"); }
    }
    if session.database != 0 {
        var db_text: u8[>..] = [];
        format_int(db_text, session.database);
        var select_args: const u8[:][>..] = ["SELECT", db_text];
        let select_reply, select_error = redis_send_command(session, select_args);
        if select_error.code != 0 { RedisDisconnect(session); return select_error; }
        if !expect_ok(select_reply) { RedisDisconnect(session); return protocol_error("Redis SELECT response"); }
    }
    return no_error();
}

fn redis_connect(session: RedisSession&, host: const u8[:], port: i64, password: const u8[:], database: i64, prefix: const u8[:], timeout_ms: i64, cluster_mode: bool) -> http::Error {
    if database < 0 || host.len > RedisMaxNodeHostBytes { return protocol_error("Redis connection options"); }
    RedisCloseConnections(session);
    session.host.clear();
    session.password.clear();
    session.prefix.clear();
    session.host.append(if host.len == 0 { RedisDefaultHost } else { host });
    session.password.append(password);
    session.prefix.append(prefix);
    session.port = if port <= 0 { RedisDefaultPort } else { port };
    session.database = database;
    session.seed_host.clear();
    session.seed_host.append(session.host);
    session.seed_port = session.port;
    session.cluster_mode = cluster_mode;
    session.timeout_ms = if timeout_ms <= 0 { 5000 } else { timeout_ms };
    session.closed = false;
    session.last_error.clear();
    return RedisEnsureConnected(session);
}

fn RedisConnect(session: RedisSession&, host: const u8[:], port: i64, password: const u8[:], database: i64, prefix: const u8[:], timeout_ms: i64) -> http::Error {
    return redis_connect(session, host, port, password, database, prefix, timeout_ms, false);
}

// Redis Cluster has only database zero. Reusing the standalone constructor's
// SELECT behavior would otherwise open a session that cannot route correctly.
fn RedisClusterConnect(session: RedisSession&, host: const u8[:], port: i64, password: const u8[:], database: i64, prefix: const u8[:], timeout_ms: i64) -> http::Error {
    if database != 0 { return protocol_error("Redis Cluster database"); }
    return redis_connect(session, host, port, password, 0, prefix, timeout_ms, true);
}

fn RedisCommand(session: RedisSession&, args: const u8[:][:]) -> RedisReply, http::Error {
    let command_slot = redis_command_slot(session, args);
    redis_route_cluster_key(session, command_slot);
    var ask_origin_host: u8[>..] = [];
    var ask_origin_port: i64     = 0;
    var restore_after_ask = false;
    var send_asking = false;
    var redirects:  i64 = 0;
    var moved_slot: i64 = -1;
    while true {
        let connect_error = RedisEnsureConnected(session);
        if connect_error.code != 0 {
            if restore_after_ask { redis_restore_ask_endpoint(session, ask_origin_host, ask_origin_port); }
            return RedisReply { .. }, connect_error;
        }
        if send_asking {
            var asking_args: const u8[:][>..] = ["ASKING"];
            let asking_reply, asking_error = redis_send_command(session, asking_args);
            if asking_error.code != 0 || !expect_ok(asking_reply) {
                if restore_after_ask { redis_restore_ask_endpoint(session, ask_origin_host, ask_origin_port); }
                if asking_error.code != 0 { return RedisReply { .. }, asking_error; }
                return RedisReply { .. }, protocol_error("Redis ASKING response");
            }
            send_asking = false;
        }

        let reply, command_error = redis_send_command(session, args);
        if command_error.code == 0 {
            if moved_slot >= 0 && session.active_node >= 0 { redis_set_slot_route(session, moved_slot, session.active_node); }
            if restore_after_ask { redis_restore_ask_endpoint(session, ask_origin_host, ask_origin_port); }
            return reply, no_error();
        }
        if command_error.call != "Redis server" {
            if restore_after_ask { redis_restore_ask_endpoint(session, ask_origin_host, ask_origin_port); }
            return reply, command_error;
        }

        let redirect_kind, redirect_slot, redirect_host, redirect_port, redirect_ok =
            RedisParseRedirection(session.last_error, session.host);
        if !redirect_ok || redirects >= RedisMaxRedirects {
            if restore_after_ask { redis_restore_ask_endpoint(session, ask_origin_host, ask_origin_port); }
            return reply, command_error;
        }
        redirects++;
        if redirect_kind == RedisRedirectMoved {
            restore_after_ask = false;
            send_asking = false;
            moved_slot = if redirect_slot == command_slot { redirect_slot } else { -1 };
            redis_set_endpoint(session, redirect_host, redirect_port);
            continue;
        }

        moved_slot = -1;
        if !restore_after_ask {
            ask_origin_host.clear();
            ask_origin_host.append(session.host);
            ask_origin_port = session.port;
            restore_after_ask = true;
        }
        redis_set_endpoint(session, redirect_host, redirect_port);
        send_asking = true;
    }
    return RedisReply { .. }, protocol_error("Redis redirect loop");
}

fn RedisReadStringArray(session: RedisSession&) -> A::StringList, http::Error {
    let marker, marker_code = read_exact(session.socket, 1, session.timeout_ms);
    if marker_code != 0 { return A::NewStringList(), http::Error { call: "Redis array marker", code: -marker_code }; }
    if marker[0] == '-' {
        let error_text, line_code = read_line(session.socket, session.timeout_ms);
        if line_code != 0 { return A::NewStringList(), http::Error { call: "Redis error reply", code: -line_code }; }
        session.last_error.clear();
        session.last_error.append(error_text);
        return A::NewStringList(), http::Error { call: "Redis server", code: 1 };
    }
    if marker[0] != '*' { return A::NewStringList(), protocol_error("Redis array marker"); }
    let line, line_code = read_line(session.socket, session.timeout_ms);
    if line_code != 0 { return A::NewStringList(), http::Error { call: "Redis array length", code: -line_code }; }
    let count, valid = S::AsI(line);
    if !valid || count < -1 || count > RedisMaxReplyItems { return A::NewStringList(), protocol_error("Redis array length"); }
    var items = A::NewStringList();
    if count == -1 { return items, no_error(); }
    var total_bytes: i64 = 0;
    for _ in count {
        let item, item_error = RedisReadReply(session.socket, session.timeout_ms);
        if item_error.code != 0 { return A::NewStringList(), item_error; }
        if item.kind == RedisReplyBulk || item.kind == RedisReplySimple {
            if total_bytes > RedisMaxReplyBytes - item.text.len { return A::NewStringList(), protocol_error("Redis array reply is too large"); }
            total_bytes += item.text.len;
            A::StringListPush(items, item.text);
        }
        else { return A::NewStringList(), protocol_error("Redis array element type"); }
    }
    return items, no_error();
}

fn redis_send_string_array_command(session: RedisSession&, args: const u8[:][:]) -> A::StringList, http::Error {
    let connect_error = RedisEnsureConnected(session);
    if connect_error.code != 0 { return A::NewStringList(), connect_error; }
    let request, valid = RedisCommandRequest(args);
    if !valid { return A::NewStringList(), protocol_error("Redis command arguments"); }
    let send_error = http::send_all(session.socket, request, session.timeout_ms);
    if send_error.code != 0 {
        RedisDisconnect(session);
        return A::NewStringList(), send_error;
    }
    let items, read_error = RedisReadStringArray(session);
    if read_error.code != 0 {
        if read_error.call != "Redis server" {
            session.last_error.clear();
            RedisDisconnect(session);
        }
        return A::NewStringList(), read_error;
    }
    session.last_error.clear();
    return items, no_error();
}

fn RedisCommandStringArray(session: RedisSession&, args: const u8[:][:]) -> A::StringList, http::Error {
    let command_slot = redis_command_slot(session, args);
    redis_route_cluster_key(session, command_slot);
    var ask_origin_host: u8[>..] = [];
    var ask_origin_port: i64     = 0;
    var restore_after_ask = false;
    var send_asking = false;
    var redirects:  i64 = 0;
    var moved_slot: i64 = -1;
    while true {
        let connect_error = RedisEnsureConnected(session);
        if connect_error.code != 0 {
            if restore_after_ask { redis_restore_ask_endpoint(session, ask_origin_host, ask_origin_port); }
            return A::NewStringList(), connect_error;
        }
        if send_asking {
            var asking_args: const u8[:][>..] = ["ASKING"];
            let asking_reply, asking_error = redis_send_command(session, asking_args);
            if asking_error.code != 0 || !expect_ok(asking_reply) {
                if restore_after_ask { redis_restore_ask_endpoint(session, ask_origin_host, ask_origin_port); }
                if asking_error.code != 0 { return A::NewStringList(), asking_error; }
                return A::NewStringList(), protocol_error("Redis ASKING response");
            }
            send_asking = false;
        }

        let items, command_error = redis_send_string_array_command(session, args);
        if command_error.code == 0 {
            if moved_slot >= 0 && session.active_node >= 0 { redis_set_slot_route(session, moved_slot, session.active_node); }
            if restore_after_ask { redis_restore_ask_endpoint(session, ask_origin_host, ask_origin_port); }
            return items, no_error();
        }
        if command_error.call != "Redis server" {
            if restore_after_ask { redis_restore_ask_endpoint(session, ask_origin_host, ask_origin_port); }
            return A::NewStringList(), command_error;
        }

        let redirect_kind, redirect_slot, redirect_host, redirect_port, redirect_ok =
            RedisParseRedirection(session.last_error, session.host);
        if !redirect_ok || redirects >= RedisMaxRedirects {
            if restore_after_ask { redis_restore_ask_endpoint(session, ask_origin_host, ask_origin_port); }
            return A::NewStringList(), command_error;
        }
        redirects++;
        if redirect_kind == RedisRedirectMoved {
            restore_after_ask = false;
            send_asking = false;
            moved_slot = if redirect_slot == command_slot { redirect_slot } else { -1 };
            redis_set_endpoint(session, redirect_host, redirect_port);
            continue;
        }

        moved_slot = -1;
        if !restore_after_ask {
            ask_origin_host.clear();
            ask_origin_host.append(session.host);
            ask_origin_port = session.port;
            restore_after_ask = true;
        }
        redis_set_endpoint(session, redirect_host, redirect_port);
        send_asking = true;
    }
    return A::NewStringList(), protocol_error("Redis redirect loop");
}

fn RedisKey(session: RedisSession&, key: const u8[:]) -> u8[>..] {
    var result: u8[>..] = [];
    result.append(session.prefix);
    result.append(key);
    return result;
}

fn RedisDel(session: RedisSession&, key: const u8[:]) -> http::Error {
    let full_key = RedisKey(session, key);
    var args: const u8[:][>..] = ["DEL", full_key];
    let reply, error = RedisCommand(session, args);
    if error.code != 0 { return error; }
    if reply.kind != RedisReplyInteger { return protocol_error("Redis DEL response"); }
    return no_error();
}

fn RedisExpiry(session: RedisSession&, key: const u8[:]) -> i64, http::Error {
    let full_key = RedisKey(session, key);
    var args: const u8[:][>..] = ["TTL", full_key];
    let reply, error = RedisCommand(session, args);
    if error.code != 0 { return -1, error; }
    if reply.kind != RedisReplyInteger { return -1, protocol_error("Redis TTL response"); }
    return reply.integer, no_error();
}

fn RedisFadeStr(session: RedisSession&, key: const u8[:], value: const u8[:], seconds: i64) -> http::Error {
    let full_key = RedisKey(session, key);
    var expiry: u8[>..] = [];
    format_int(expiry, seconds);
    var args: const u8[:][>..] = ["SETEX", full_key, expiry, value];
    let reply, error = RedisCommand(session, args);
    if error.code != 0 { return error; }
    if !expect_ok(reply) { return protocol_error("Redis SETEX response"); }
    return no_error();
}

fn RedisFadeInt(session: RedisSession&, key: const u8[:], value: i64, seconds: i64) -> http::Error {
    var text: u8[>..] = [];
    format_int(text, value);
    return RedisFadeStr(session, key, text, seconds);
}

// RedisFadeMap stores a JSON-encoded homogeneous primitive map with a TTL.
// Supported key/value pairs are the same typed dictionaries accepted by M::ToJson.
fn RedisFadeMap<V>(session: RedisSession&, key: const u8[:], value: dictionary<const u8[:], V>&, seconds: i64) -> http::Error {
    return RedisFadeStr(session, key, M::ToJson(value), seconds);
}

// RedisFadeMSX stores an object JSON value with a TTL. JSON text is the typed
// Goose substitute for Go's dynamic M.SX value.
fn RedisFadeMSX(session: RedisSession&, key: const u8[:], value_json: const u8[:], seconds: i64) -> http::Error {
    if !redis_json_object_valid(value_json) { return protocol_error("Redis JSON object"); }
    return RedisFadeStr(session, key, value_json, seconds);
}

fn RedisGetStr(session: RedisSession&, key: const u8[:]) -> u8[>..], http::Error {
    let full_key = RedisKey(session, key);
    var args: const u8[:][>..] = ["GET", full_key];
    let reply, error = RedisCommand(session, args);
    if error.code != 0 { return [], error; }
    if reply.kind == RedisReplyNil { return [], no_error(); }
    if reply.kind != RedisReplyBulk { return [], protocol_error("Redis GET response"); }
    // Match Go's RedisSession.GetStr, which uses strings.Trim(value, `"`).
    var start = 0;
    var end = reply.text.len;
    while start < end && reply.text[start] == '"' { start++; }
    while end > start && reply.text[end - 1] == '"' { end--; }
    var value: u8[>..] = [];
    value.append(reply.text[start..end]);
    return value, no_error();
}

fn RedisGetInt(session: RedisSession&, key: const u8[:]) -> i64, http::Error {
    let text, error = RedisGetStr(session, key);
    if error.code != 0 { return 0, error; }
    let value, valid = S::AsI(text);
    if !valid && text.len > 0 { return 0, protocol_error("Redis integer value"); }
    return value, no_error();
}

fn RedisGetMSS(session: RedisSession&, key: const u8[:], backing: u8[>..]&) -> dictionary<const u8[:], const u8[:]>, http::Error {
    let text, error = RedisGetStr(session, key);
    if error.code != 0 { return dictionary<const u8[:], const u8[:]> {}, error; }
    let value, valid = S::JsonAsStrStrMap(text, backing);
    if !valid { return dictionary<const u8[:], const u8[:]> {}, protocol_error("Redis JSON string map"); }
    return value, no_error();
}

fn RedisGetMSI(session: RedisSession&, key: const u8[:], backing: u8[>..]&) -> dictionary<const u8[:], i64>, http::Error {
    let text, error = RedisGetStr(session, key);
    if error.code != 0 { return dictionary<const u8[:], i64> {}, error; }
    let value, valid = S::JsonAsStrIntMap(text, backing);
    if !valid { return dictionary<const u8[:], i64> {}, protocol_error("Redis JSON integer map"); }
    return value, no_error();
}

fn RedisGetMSF(session: RedisSession&, key: const u8[:], backing: u8[>..]&) -> dictionary<const u8[:], f64>, http::Error {
    let text, error = RedisGetStr(session, key);
    if error.code != 0 { return dictionary<const u8[:], f64> {}, error; }
    let value, valid = S::JsonAsStrFloatMap(text, backing);
    if !valid { return dictionary<const u8[:], f64> {}, protocol_error("Redis JSON float map"); }
    return value, no_error();
}

fn RedisGetMSB(session: RedisSession&, key: const u8[:], backing: u8[>..]&) -> dictionary<const u8[:], bool>, http::Error {
    let text, error = RedisGetStr(session, key);
    if error.code != 0 { return dictionary<const u8[:], bool> {}, error; }
    let value, valid = S::JsonAsStrBoolMap(text, backing);
    if !valid { return dictionary<const u8[:], bool> {}, protocol_error("Redis JSON boolean map"); }
    return value, no_error();
}

// RedisGetMSXTree parses a JSON object into Goose's typed JSON tree so callers
// can read nested dynamic values without converting them to a homogeneous map.
// Pass a fresh tree and empty backing buffer. The returned nodes and string
// spans borrow both; keep them alive and unchanged for as long as a node is used.
fn RedisGetMSXTree(
    session: RedisSession&, key: const u8[:], tree: S::JsonTree&,
    backing: u8[>..]&,
) -> json::Node?, http::Error {
    let text, error = RedisGetStr(session, key);
    if error.code != 0 { return null, error; }
    if backing.len != 0 { return null, protocol_error("Redis JSON backing must be empty"); }
    if text.len == 0 { backing.append("{}"); }
    else { backing.append(text); }
    if !S::JsonParseTree(tree, backing) { return null, protocol_error("Redis JSON object"); }
    let root = S::JsonTreeRoot(tree);
    if S::JsonTreeKind(root) != S::JSON_KIND_OBJECT { return null, protocol_error("Redis JSON object"); }
    return root, no_error();
}

fn redis_json_object_valid(text: const u8[:]) -> bool {
    var tree = S::JsonTree { .. };
    if !S::JsonParseTree(tree, text) { return false; }
    return S::JsonTreeKind(S::JsonTreeRoot(tree)) == S::JSON_KIND_OBJECT;
}

fn RedisInc(session: RedisSession&, key: const u8[:]) -> i64, http::Error {
    let full_key = RedisKey(session, key);
    var args: const u8[:][>..] = ["INCR", full_key];
    let reply, error = RedisCommand(session, args);
    if error.code != 0 { return 0, error; }
    if reply.kind != RedisReplyInteger { return 0, protocol_error("Redis INCR response"); }
    return reply.integer, no_error();
}

fn RedisDec(session: RedisSession&, key: const u8[:]) -> i64, http::Error {
    let full_key = RedisKey(session, key);
    var args: const u8[:][>..] = ["DECR", full_key];
    let reply, error = RedisCommand(session, args);
    if error.code != 0 { return 0, error; }
    if reply.kind != RedisReplyInteger { return 0, protocol_error("Redis DECR response"); }
    return reply.integer, no_error();
}

fn RedisSetStr(session: RedisSession&, key: const u8[:], value: const u8[:]) -> http::Error {
    let full_key = RedisKey(session, key);
    var args: const u8[:][>..] = ["SET", full_key, value];
    let reply, error = RedisCommand(session, args);
    if error.code != 0 { return error; }
    if !expect_ok(reply) { return protocol_error("Redis SET response"); }
    return no_error();
}

fn RedisSetInt(session: RedisSession&, key: const u8[:], value: i64) -> http::Error {
    var text: u8[>..] = [];
    format_int(text, value);
    return RedisSetStr(session, key, text);
}

fn RedisSetMSS(session: RedisSession&, key: const u8[:], value: dictionary<const u8[:], const u8[:]>&) -> http::Error {
    return RedisSetStr(session, key, M::ToJson(value));
}

// RedisSetMSX stores an object JSON value. Goose accepts caller-encoded JSON
// rather than Go's reflection-backed dynamic M.SX map.
fn RedisSetMSX(session: RedisSession&, key: const u8[:], value_json: const u8[:]) -> http::Error {
    if !redis_json_object_valid(value_json) { return protocol_error("Redis JSON object"); }
    return RedisSetStr(session, key, value_json);
}

// RedisSetMap stores a JSON-encoded homogeneous primitive map. Supported
// key/value pairs are the same typed dictionaries accepted by M::ToJson.
fn RedisSetMap<V>(session: RedisSession&, key: const u8[:], value: dictionary<const u8[:], V>&) -> http::Error {
    return RedisSetStr(session, key, M::ToJson(value));
}

fn RedisLpush(session: RedisSession&, key: const u8[:], value: const u8[:]) -> http::Error {
    let full_key = RedisKey(session, key);
    var args: const u8[:][>..] = ["LPUSH", full_key, value];
    let reply, error = RedisCommand(session, args);
    if error.code != 0 { return error; }
    if reply.kind != RedisReplyInteger { return protocol_error("Redis LPUSH response"); }
    return no_error();
}

fn RedisRpush(session: RedisSession&, key: const u8[:], value: const u8[:]) -> http::Error {
    let full_key = RedisKey(session, key);
    var args: const u8[:][>..] = ["RPUSH", full_key, value];
    let reply, error = RedisCommand(session, args);
    if error.code != 0 { return error; }
    if reply.kind != RedisReplyInteger { return protocol_error("Redis RPUSH response"); }
    return no_error();
}

fn RedisLrange(session: RedisSession&, key: const u8[:], start: i64, stop: i64) -> A::StringList, http::Error {
    let full_key = RedisKey(session, key);
    var start_text: u8[>..] = [];
    var stop_text:  u8[>..] = [];
    format_int(start_text, start);
    format_int(stop_text, stop);
    var args: const u8[:][>..] = ["LRANGE", full_key, start_text, stop_text];
    return RedisCommandStringArray(session, args);
}

fn RedisClose(session: RedisSession&) {
    RedisCloseConnections(session);
    session.closed = true;
    session.host.clear();
    session.password.clear();
}
