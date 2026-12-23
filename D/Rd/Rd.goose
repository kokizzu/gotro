import std;
import A from "../../A";
import http from "github.com/kaitk/goose-http@v0.5.10";
import http.socket;
import json;
import M from "../../M";
import S from "../../S";
import X from "../../X";

namespace Rd;

const RedisDefaultHost:          u8[:] = "127.0.0.1";
const RedisDefaultPort:          i64   = 6379;
const RedisMaxReplyBytes:        i64   = 67108864;
const RedisMaxReplyItems:        i64   = 1000000;
const RedisMaxCachedConnections: i64   = 64;
const RedisMaxKnownNodes:        i64   = 16385;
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

struct RedisSlotRange {
    first_slot: i64 = 0,
    last_slot:  i64 = 0,
    node_index: i64 = -1,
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
    slot_ranges:        RedisSlotRange[>..]      = [],
    topology_loaded:    bool                     = false,
    last_error:         u8[>..]                  = [],
}

struct RedisReply {
    kind:    u8      = RedisReplyInvalid,
    integer: i64     = 0,
    text:    u8[>..] = [],
}

// Product is the Redis backend identifier returned by Go's RedisSession.Product.
fn Product() -> const u8[:] { return "Rd"; }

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

fn redis_connected_node_count(session: RedisSession&) -> i64 {
    var count: i64 = 0;
    for index in session.node_connections.len {
        if session.node_connections[index].connected { count++; }
    }
    return count;
}

fn redis_evict_connected_node(session: RedisSession&) -> bool {
    if session.node_connections.len == 0 { return false; }
    for step in session.node_connections.len {
        let index = (session.next_node_to_evict + step) % session.node_connections.len;
        if session.node_connections[index].connected {
            http::hangup(session.node_connections[index].socket);
            session.node_connections[index].socket = http::Socket { .. };
            session.node_connections[index].connected = false;
            session.next_node_to_evict = (index + 1) % session.node_connections.len;
            return true;
        }
    }
    return false;
}

fn redis_cache_node(session: RedisSession&, socket: http::Socket) -> i64 {
    let existing = redis_find_node(session, session.host, session.port);
    if existing >= 0 {
        if !session.node_connections[existing].connected
            && redis_connected_node_count(session) >= RedisMaxCachedConnections
            && !redis_evict_connected_node(session) {
            return -1;
        }
        if session.node_connections[existing].connected {
            http::hangup(session.node_connections[existing].socket);
        }
        session.node_connections[existing].socket = socket;
        session.node_connections[existing].connected = true;
        return existing;
    }

    if session.node_connections.len >= RedisMaxKnownNodes { return -1; }
    if redis_connected_node_count(session) >= RedisMaxCachedConnections
        && !redis_evict_connected_node(session) {
        return -1;
    }
    var connection = RedisNodeConnection { .. };
    for byte_index in session.host.len { connection.host[byte_index] = session.host[byte_index]; }
    connection.host_len = session.host.len;
    connection.port = session.port;
    connection.socket = socket;
    connection.connected = true;
    session.node_connections.push(connection);
    return session.node_connections.len - 1;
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

fn redis_topology_slot_route(session: RedisSession&, slot: i64) -> i64 {
    for index in session.slot_ranges.len {
        let route = session.slot_ranges[index];
        if slot >= route.first_slot && slot <= route.last_slot { return route.node_index; }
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
    let moved_route = redis_slot_route(session, slot);
    let topology_route = redis_topology_slot_route(session, slot);
    let route = if moved_route >= 0 { moved_route } else { topology_route };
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

fn redis_read_cluster_array_length(session: RedisSession&) -> i64, http::Error {
    let marker, marker_code = read_exact(session.socket, 1, session.timeout_ms);
    if marker_code != 0 { return -1, http::Error { call: "Redis Cluster array marker", code: -marker_code }; }
    if marker[0] == '-' {
        let error_text, line_code = read_line(session.socket, session.timeout_ms);
        if line_code != 0 { return -1, http::Error { call: "Redis Cluster error reply", code: -line_code }; }
        session.last_error.clear();
        session.last_error.append(error_text);
        return -1, http::Error { call: "Redis server", code: 1 };
    }
    if marker[0] != '*' { return -1, protocol_error("Redis Cluster array response"); }
    let line, line_code = read_line(session.socket, session.timeout_ms);
    if line_code != 0 { return -1, http::Error { call: "Redis Cluster array length", code: -line_code }; }
    let count, valid = S::AsI(line);
    if !valid || count < 0 || count > RedisMaxReplyItems {
        return -1, protocol_error("Redis Cluster array length");
    }
    return count, no_error();
}

fn redis_read_cluster_map_pair_count(session: RedisSession&) -> i64, http::Error {
    let marker, marker_code = read_exact(session.socket, 1, session.timeout_ms);
    if marker_code != 0 { return -1, http::Error { call: "Redis Cluster map marker", code: -marker_code }; }
    if marker[0] == '-' {
        let error_text, line_code = read_line(session.socket, session.timeout_ms);
        if line_code != 0 { return -1, http::Error { call: "Redis Cluster error reply", code: -line_code }; }
        session.last_error.clear();
        session.last_error.append(error_text);
        return -1, http::Error { call: "Redis server", code: 1 };
    }
    if marker[0] != '*' && marker[0] != '%' { return -1, protocol_error("Redis Cluster map response"); }
    let line, line_code = read_line(session.socket, session.timeout_ms);
    if line_code != 0 { return -1, http::Error { call: "Redis Cluster map length", code: -line_code }; }
    let count, valid = S::AsI(line);
    if !valid || count < 0 || count > RedisMaxReplyItems { return -1, protocol_error("Redis Cluster map length"); }
    if marker[0] == '%' { return count, no_error(); }
    if (count & 1) != 0 { return -1, protocol_error("Redis Cluster map pair count"); }
    return count / 2, no_error();
}

recursive fn redis_skip_resp_value(socket: http::Socket, timeout_ms: i64, depth: i64) -> bool {
    if depth > 32 { return false; }
    var kind: u8 = 0;
    {
        let marker, marker_code = read_exact(socket, 1, timeout_ms);
        if marker_code != 0 { return false; }
        kind = marker[0];
    }
    if kind == '$' || kind == '!' || kind == '=' {
        var length: i64 = 0;
        {
            let line, line_code = read_line(socket, timeout_ms);
            if line_code != 0 { return false; }
            let value, valid = S::AsI(line);
            if !valid { return false; }
            length = value;
        }
        if length < -1 || length > RedisMaxReplyBytes { return false; }
        if length == -1 { return kind == '$'; }
        let _, value_code = read_exact(socket, length, timeout_ms);
        if value_code != 0 { return false; }
        let suffix, suffix_code = read_exact(socket, 2, timeout_ms);
        return suffix_code == 0 && suffix[0] == '\r' && suffix[1] == '\n';
    }
    if kind == '*' || kind == '~' || kind == '>' || kind == '%' || kind == '|' {
        var count: i64 = 0;
        {
            let line, line_code = read_line(socket, timeout_ms);
            if line_code != 0 { return false; }
            let value, valid = S::AsI(line);
            if !valid { return false; }
            count = value;
        }
        if count < -1 || count > RedisMaxReplyItems { return false; }
        if count == -1 { return kind == '*'; }
        let value_count = if kind == '%' || kind == '|' { count * 2 } else { count };
        for _ in value_count {
            if !redis_skip_resp_value(socket, timeout_ms, depth + 1) { return false; }
        }
        if kind == '|' { return redis_skip_resp_value(socket, timeout_ms, depth + 1); }
        return true;
    }
    if kind == '+' || kind == '-' || kind == ':' || kind == ','
        || kind == '#' || kind == '(' || kind == '_' {
        let _, line_code = read_line(socket, timeout_ms);
        return line_code == 0;
    }
    return false;
}

fn redis_register_topology_node(session: RedisSession&, host: const u8[:], port: i64) -> i64 {
    if host.len == 0 || host.len > RedisMaxNodeHostBytes || port < 1 || port > 65535 { return -1; }
    let existing = redis_find_node(session, host, port);
    if existing >= 0 { return existing; }
    if session.node_connections.len >= RedisMaxKnownNodes { return -1; }
    var connection = RedisNodeConnection { .. };
    for byte_index in host.len { connection.host[byte_index] = host[byte_index]; }
    connection.host_len = host.len;
    connection.port = port;
    session.node_connections.push(connection);
    return session.node_connections.len - 1;
}

fn redis_read_cluster_node(session: RedisSession&) -> i64, bool {
    let field_count, count_error = redis_read_cluster_array_length(session);
    if count_error.code != 0 || field_count < 2 { return -1, false; }
    let host_reply, host_error = RedisReadReply(session.socket, session.timeout_ms);
    if host_error.code != 0 { return -1, false; }
    let port_reply, port_error = RedisReadReply(session.socket, session.timeout_ms);
    if port_error.code != 0 || port_reply.kind != RedisReplyInteger || port_reply.integer < 1 || port_reply.integer > 65535 {
        return -1, false;
    }
    for _ in 2..field_count {
        if !redis_skip_resp_value(session.socket, session.timeout_ms, 0) { return -1, false; }
    }

    var host: u8[>..] = [];
    if host_reply.kind == RedisReplyNil || host_reply.text.len == 0 {
        host.append(session.seed_host);
    } else if host_reply.kind == RedisReplyBulk || host_reply.kind == RedisReplySimple {
        host.append(host_reply.text);
    } else {
        return -1, false;
    }
    if host.len == 0 || host.len > RedisMaxNodeHostBytes || host == "?" { return -1, false; }
    for byte in host { if byte <= ' ' || byte == '\x7F' || byte == '/' { return -1, false; } }
    return redis_register_topology_node(session, host, port_reply.integer), true;
}

fn redis_install_cluster_ranges(session: RedisSession&, ranges: RedisSlotRange[>..]) -> http::Error {
    if ranges.len == 0 { return protocol_error("Redis Cluster empty topology"); }
    var claimed_slots: bool[16384] = [false; 16384];
    for index in ranges.len {
        let range = ranges[index];
        if range.first_slot < 0 || range.last_slot < range.first_slot || range.last_slot >= 16384
            || range.node_index < 0 || range.node_index >= session.node_connections.len {
            return protocol_error("Redis Cluster slot range");
        }
        for slot in range.first_slot..(range.last_slot + 1) {
            if claimed_slots[slot] {
                return protocol_error("Redis Cluster overlapping slots");
            }
            claimed_slots[slot] = true;
        }
    }
    session.slot_ranges = copy(ranges);
    session.slot_routes.clear();
    session.topology_loaded = true;
    return no_error();
}

fn redis_read_cluster_shard_node(session: RedisSession&) -> i64, bool {
    let field_count, count_error = redis_read_cluster_map_pair_count(session);
    if count_error.code != 0 || field_count < 3 { return -1, false; }
    var endpoint: u8[>..] = [];
    var ip:       u8[>..] = [];
    var endpoint_seen = false;
    var ip_seen = false;
    var port: i64 = 0;
    var port_seen = false;
    var role: u8[>..] = [];
    var role_seen = false;
    for _ in field_count {
        let key, key_error = RedisReadReply(session.socket, session.timeout_ms);
        if key_error.code != 0 || (key.kind != RedisReplyBulk && key.kind != RedisReplySimple) { return -1, false; }
        if key.text == "endpoint" || key.text == "ip" {
            let value, value_error = RedisReadReply(session.socket, session.timeout_ms);
            if value_error.code != 0 || (value.kind != RedisReplyBulk && value.kind != RedisReplySimple && value.kind != RedisReplyNil) {
                return -1, false;
            }
            if key.text == "endpoint" {
                endpoint.clear();
                if value.kind != RedisReplyNil { endpoint.append(value.text); }
                endpoint_seen = true;
            } else {
                ip.clear();
                if value.kind != RedisReplyNil { ip.append(value.text); }
                ip_seen = true;
            }
        } else if key.text == "port" {
            let value, value_error = RedisReadReply(session.socket, session.timeout_ms);
            if value_error.code != 0 { return -1, false; }
            if value.kind == RedisReplyInteger {
                port = value.integer;
            } else if value.kind == RedisReplyBulk || value.kind == RedisReplySimple {
                let parsed_port, valid = S::AsI(value.text);
                if !valid { return -1, false; }
                port = parsed_port;
            } else { return -1, false; }
            port_seen = true;
        } else if key.text == "role" {
            let value, value_error = RedisReadReply(session.socket, session.timeout_ms);
            if value_error.code != 0 || (value.kind != RedisReplyBulk && value.kind != RedisReplySimple) { return -1, false; }
            role.clear();
            role.append(value.text);
            role_seen = true;
        } else if !redis_skip_resp_value(session.socket, session.timeout_ms, 0) {
            return -1, false;
        }
    }
    if !role_seen || !port_seen || port < 1 || port > 65535 { return -1, false; }
    if role != "master" { return -2, true; }

    var host: u8[>..] = [];
    if endpoint_seen && endpoint.len > 0 && endpoint != "?" {
        host.append(endpoint);
    } else if ip_seen && ip.len > 0 && ip != "?" {
        host.append(ip);
    } else if (!endpoint_seen || endpoint.len == 0) && (!ip_seen || ip.len == 0) {
        host.append(session.seed_host);
    } else {
        return -1, false;
    }
    if host.len == 0 || host.len > RedisMaxNodeHostBytes { return -1, false; }
    for byte in host { if byte <= ' ' || byte == '\x7F' || byte == '/' { return -1, false; } }
    return redis_register_topology_node(session, host, port), true;
}

fn redis_read_cluster_shard(session: RedisSession&, ranges: RedisSlotRange[>..]&) -> bool {
    let field_count, count_error = redis_read_cluster_map_pair_count(session);
    if count_error.code != 0 || field_count < 2 { return false; }
    var master_node: i64      = -1;
    var slots:       i64[>..] = [];
    var slots_seen = false;
    var nodes_seen = false;
    for _ in field_count {
        let key, key_error = RedisReadReply(session.socket, session.timeout_ms);
        if key_error.code != 0 || (key.kind != RedisReplyBulk && key.kind != RedisReplySimple) { return false; }
        if key.text == "slots" {
            let slot_count, slot_error = redis_read_cluster_array_length(session);
            if slot_error.code != 0 || (slot_count & 1) != 0 { return false; }
            for _ in slot_count {
                let slot_reply, slot_reply_error = RedisReadReply(session.socket, session.timeout_ms);
                if slot_reply_error.code != 0 || slot_reply.kind != RedisReplyInteger { return false; }
                slots.push(slot_reply.integer);
            }
            slots_seen = true;
        } else if key.text == "nodes" {
            let node_count, node_error = redis_read_cluster_array_length(session);
            if node_error.code != 0 { return false; }
            for _ in node_count {
                let node_index, node_ok = redis_read_cluster_shard_node(session);
                if !node_ok { return false; }
                if node_index >= 0 {
                    if master_node >= 0 { return false; }
                    master_node = node_index;
                }
            }
            nodes_seen = true;
        } else if !redis_skip_resp_value(session.socket, session.timeout_ms, 0) {
            return false;
        }
    }
    if !slots_seen || !nodes_seen || master_node < 0 || slots.len == 0 { return false; }
    for index in 0..(slots.len / 2) {
        let first_slot = slots[index * 2];
        let last_slot = slots[index * 2 + 1];
        if first_slot < 0 || last_slot < first_slot || last_slot >= 16384 { return false; }
        ranges.push(RedisSlotRange { first_slot: first_slot, last_slot: last_slot, node_index: master_node });
    }
    return true;
}

fn redis_cluster_discover_shards(session: RedisSession&) -> http::Error {
    var args: const u8[:][>..] = ["CLUSTER", "SHARDS"];
    let request, request_ok = RedisCommandRequest(args);
    if !request_ok { return protocol_error("Redis Cluster shards request"); }
    let send_error = http::send_all(session.socket, request, session.timeout_ms);
    if send_error.code != 0 { RedisDisconnect(session); return send_error; }
    let shard_count, response_error = redis_read_cluster_array_length(session);
    if response_error.code != 0 { return response_error; }
    var ranges: RedisSlotRange[>..] = [];
    for _ in shard_count {
        if !redis_read_cluster_shard(session, ranges) { return protocol_error("Redis Cluster shard metadata"); }
    }
    return redis_install_cluster_ranges(session, copy(ranges));
}

fn redis_cluster_discover_slots(session: RedisSession&) -> http::Error {
    var args: const u8[:][>..] = ["CLUSTER", "SLOTS"];
    let request, request_ok = RedisCommandRequest(args);
    if !request_ok { return protocol_error("Redis Cluster slots request"); }
    let send_error = http::send_all(session.socket, request, session.timeout_ms);
    if send_error.code != 0 { RedisDisconnect(session); return send_error; }

    let range_count, response_error = redis_read_cluster_array_length(session);
    if response_error.code != 0 { return response_error; }
    var ranges:       RedisSlotRange[>..] = [];
    var previous_end: i64                 = -1;
    for _ in range_count {
        let range_length, range_error = redis_read_cluster_array_length(session);
        if range_error.code != 0 || range_length < 3 { return protocol_error("Redis Cluster slot range"); }
        let first_reply, first_error = RedisReadReply(session.socket, session.timeout_ms);
        let last_reply, last_error = RedisReadReply(session.socket, session.timeout_ms);
        if first_error.code != 0 || last_error.code != 0
            || first_reply.kind != RedisReplyInteger || last_reply.kind != RedisReplyInteger
            || first_reply.integer < 0 || last_reply.integer < first_reply.integer || last_reply.integer >= 16384
            || first_reply.integer <= previous_end {
            return protocol_error("Redis Cluster slot bounds");
        }
        let node_index, node_ok = redis_read_cluster_node(session);
        if !node_ok || node_index < 0 { return protocol_error("Redis Cluster master node"); }
        for _ in 3..range_length {
            if !redis_skip_resp_value(session.socket, session.timeout_ms, 0) {
                return protocol_error("Redis Cluster replica node");
            }
        }
        ranges.push(RedisSlotRange {
            first_slot: first_reply.integer, last_slot: last_reply.integer, node_index: node_index,
        });
        previous_end = last_reply.integer;
    }
    return redis_install_cluster_ranges(session, copy(ranges));
}

fn redis_cluster_discover(session: RedisSession&) -> http::Error {
    if !session.cluster_mode || !session.connected { return protocol_error("Redis Cluster connection"); }
    let shards_error = redis_cluster_discover_shards(session);
    if shards_error.code == 0 { return no_error(); }
    if shards_error.call == "Redis server" && starts_with(session.last_error, "ERR Unknown subcommand") {
        session.last_error.clear();
        return redis_cluster_discover_slots(session);
    }
    return shards_error;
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
    session.slot_ranges.clear();
    session.topology_loaded = false;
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
    if node < 0 {
        http::hangup(socket);
        session.socket = http::Socket { .. };
        session.connected = false;
        session.active_node = -1;
        return protocol_error("Redis node cache capacity");
    }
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
    let connect_error = redis_connect(session, host, port, password, 0, prefix, timeout_ms, true);
    if connect_error.code != 0 { return connect_error; }
    let topology_error = redis_cluster_discover(session);
    if topology_error.code != 0 {
        RedisCloseConnections(session);
        session.closed = true;
        return topology_error;
    }
    return no_error();
}

fn redis_endpoint_parts(address: const u8[:], host: u8[>..]&, port: i64&) -> bool {
    let endpoint = if address.len == 0 { "127.0.0.1:6379" } else { address };
    if endpoint.len == 0 { return false; }

    var host_start = 0;
    var host_end = endpoint.len;
    var port_start = -1;
    if endpoint[0] == '[' {
        var close_bracket = -1;
        for index in endpoint.len {
            if endpoint[index] == ']' { close_bracket = index; break; }
        }
        if close_bracket <= 1 || close_bracket + 1 >= endpoint.len { return false; }
        if endpoint[close_bracket + 1] != ':' { return false; }
        host_start = 1;
        host_end = close_bracket;
        port_start = close_bracket + 2;
    } else {
        var colon = -1;
        for index in endpoint.len {
            if endpoint[index] == ':' {
                if colon >= 0 { return false; }
                colon = index;
            }
        }
        if colon <= 0 || colon + 1 >= endpoint.len { return false; }
        host_end = colon;
        port_start = colon + 1;
    }

    if host_end <= host_start || host_end - host_start > RedisMaxNodeHostBytes { return false; }
    var parsed_port: i64 = RedisDefaultPort;
    if port_start >= 0 {
        if port_start >= endpoint.len { return false; }
        parsed_port = 0;
        for index in port_start..endpoint.len {
            let digit = endpoint[index];
            if digit < '0' || digit > '9' { return false; }
            let number = (digit - '0') as i64;
            if parsed_port > (65535 - number) / 10 { return false; }
            parsed_port = parsed_port * 10 + number;
        }
        if parsed_port < 1 || parsed_port > 65535 { return false; }
    }

    host.clear();
    host.append(endpoint[host_start..host_end]);
    port = parsed_port;
    return true;
}

// TryRedisSession mirrors Go's non-panicking constructor while storing the
// session in caller-owned root storage. The address accepts host:port and
// [IPv6]:port forms; an empty address uses Go's default endpoint.
fn TryRedisSession(
    session:  RedisSession&,
    address:  const u8[:],
    password: const u8[:],
    database: i64,
    prefix:   const u8[:],
) -> http::Error {
    var host: u8[>..] = [];
    var port: i64     = RedisDefaultPort;
    if !redis_endpoint_parts(address, host, port) { return protocol_error("Redis connection address"); }
    return RedisConnect(session, host, port, password, database, prefix, 5000);
}

// NewRedisSession preserves the Go constructor name with caller-owned root
// storage and an explicit error result. Use TryRedisSession for the same
// non-panicking behavior under the Go helper's checked name.
fn NewRedisSession(
    session:  RedisSession&,
    address:  const u8[:],
    password: const u8[:],
    database: i64,
    prefix:   const u8[:],
) -> http::Error {
    return TryRedisSession(session, address, password, database, prefix);
}

fn RedisCommand(session: RedisSession&, args: const u8[:][:]) -> RedisReply, http::Error {
    if session.cluster_mode && !session.topology_loaded {
        let connect_error = RedisEnsureConnected(session);
        if connect_error.code != 0 { return RedisReply { .. }, connect_error; }
        let topology_error = redis_cluster_discover(session);
        if topology_error.code != 0 {
            RedisDisconnect(session);
            return RedisReply { .. }, topology_error;
        }
    }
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

// RedisFadeAnyMap serializes an owned dynamic map to JSON before setting its TTL.
fn RedisFadeAnyMap(session: RedisSession&, key: const u8[:], value: X::Any&, seconds: i64) -> http::Error {
    if !redis_any_map_string_keys(value) { return protocol_error("Redis JSON object"); }
    let value_json, valid = X::AnyMapToJson(value);
    if !valid { return protocol_error("Redis JSON object"); }
    return RedisFadeStr(session, key, value_json, seconds);
}

// RedisFadeMSX is the expiring Go-named X::Any overload for map[string]any.
fn RedisFadeMSX(session: RedisSession&, key: const u8[:], value: X::Any&, seconds: i64) -> http::Error {
    return RedisFadeAnyMap(session, key, value, seconds);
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
    // Match Go's RedisSession.GetInt/S.ToI: malformed or empty text becomes 0.
    return S::ToI(text), no_error();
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

// RedisGetAnyMap parses JSON into owned X::Any storage with Go's
// map[string]any numeric decoding semantics. A missing or empty value returns
// an empty map, matching Go's S.JsonToMap behavior.
fn RedisGetAnyMap(session: RedisSession&, key: const u8[:]) -> X::Any, http::Error {
    let text, error = RedisGetStr(session, key);
    if error.code != 0 { return X::AnyInvalid(), error; }
    if text.len == 0 {
        let empty, valid = X::AnyMapFromJson("{}");
        if !valid { return X::AnyInvalid(), protocol_error("Redis JSON object"); }
        return empty, no_error();
    }
    let value, valid = X::AnyStringMapFromJson(text);
    if !valid { return X::AnyInvalid(), protocol_error("Redis JSON object"); }
    return value, no_error();
}

// RedisGetMSX matches Go's map-valued getter name over owned X::Any storage.
fn RedisGetMSX(session: RedisSession&, key: const u8[:]) -> X::Any, http::Error {
    return RedisGetAnyMap(session, key);
}

fn redis_any_map_string_keys(value: X::Any&) -> bool {
    let encoded = X::AnyToMsgp(value);
    let count, start, valid = S::MsgpMapHeaderAt(encoded, 0);
    if !valid { return false; }
    var cursor = start;
    for _ in count {
        let key, key_valid = S::MsgpReadValue(encoded, cursor);
        if !key_valid || key.kind != S::MSGP_STRING { return false; }
        let next, value_valid = S::MsgpValueEnd(encoded, key.next);
        if !value_valid { return false; }
        cursor = next;
    }
    return cursor == encoded.len;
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

// RedisSetAnyMap serializes a dynamic map to JSON. Its root keys must be
// strings, matching Go's map[string]any contract; nested values may be mixed.
fn RedisSetAnyMap(session: RedisSession&, key: const u8[:], value: X::Any&) -> http::Error {
    if !redis_any_map_string_keys(value) { return protocol_error("Redis JSON object"); }
    let value_json, valid = X::AnyMapToJson(value);
    if !valid { return protocol_error("Redis JSON object"); }
    return RedisSetStr(session, key, value_json);
}

// RedisSetMSX is the Go-named X::Any overload for map[string]any values.
fn RedisSetMSX(session: RedisSession&, key: const u8[:], value: X::Any&) -> http::Error {
    return RedisSetAnyMap(session, key, value);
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

// Close matches Go RedisSession.Close while preserving RedisClose as an alias.
fn Close(session: RedisSession&) {
    RedisClose(session);
}

fn redis_log_error(session: RedisSession&, error: http::Error, message: const u8[:]) {
    if error.code == 0 { return; }
    if error.call == "Redis server" && session.last_error.len > 0 {
        write_stderr(str(message, ": ", session.last_error, "\n"));
        return;
    }
    write_stderr(str(message, ": ", error.call, "\n"));
}

// The following adapters match Go's unchecked RedisSession method names and
// return behavior. Use the *Checked variants or Redis-prefixed helpers when a
// caller needs the underlying Redis/transport error.
fn Del(session: RedisSession&, key: const u8[:]) {
    let error = RedisDel(session, key);
    redis_log_error(session, error, str("failed to DEL: ", key));
}

fn DelChecked(session: RedisSession&, key: const u8[:]) -> http::Error {
    return RedisDel(session, key);
}

fn Expiry(session: RedisSession&, key: const u8[:]) -> i64 {
    let value, _ = RedisExpiry(session, key);
    return value;
}

fn ExpiryChecked(session: RedisSession&, key: const u8[:]) -> i64, http::Error {
    return RedisExpiry(session, key);
}

fn FadeStr(session: RedisSession&, key: const u8[:], value: const u8[:], seconds: i64) {
    let error = RedisFadeStr(session, key, value, seconds);
    redis_log_error(session, error, str("failed to SETEX: ", key));
}

fn FadeStrChecked(session: RedisSession&, key: const u8[:], value: const u8[:], seconds: i64) -> http::Error {
    return RedisFadeStr(session, key, value, seconds);
}

fn FadeInt(session: RedisSession&, key: const u8[:], value: i64, seconds: i64) {
    let error = RedisFadeInt(session, key, value, seconds);
    redis_log_error(session, error, str("failed to SETEX: ", key));
}

fn FadeIntChecked(session: RedisSession&, key: const u8[:], value: i64, seconds: i64) -> http::Error {
    return RedisFadeInt(session, key, value, seconds);
}

fn FadeMSX(session: RedisSession&, key: const u8[:], value: const u8[:], seconds: i64) {
    let error = RedisFadeMSX(session, key, value, seconds);
    redis_log_error(session, error, str("failed to SETEX: ", key));
}

fn FadeMSX(session: RedisSession&, key: const u8[:], value: X::Any&, seconds: i64) {
    let error = RedisFadeMSX(session, key, value, seconds);
    redis_log_error(session, error, str("failed to SETEX: ", key));
}

fn FadeMSXChecked(session: RedisSession&, key: const u8[:], value: const u8[:], seconds: i64) -> http::Error {
    return RedisFadeMSX(session, key, value, seconds);
}

fn FadeMSXChecked(session: RedisSession&, key: const u8[:], value: X::Any&, seconds: i64) -> http::Error {
    return RedisFadeMSX(session, key, value, seconds);
}

fn GetStr(session: RedisSession&, key: const u8[:]) -> u8[>..] {
    let value, error = RedisGetStr(session, key);
    if error.code != 0 {
        redis_log_error(session, error, str("failed to GET: ", key));
        return [];
    }
    return value;
}

fn GetStrChecked(session: RedisSession&, key: const u8[:]) -> u8[>..], http::Error {
    return RedisGetStr(session, key);
}

fn GetInt(session: RedisSession&, key: const u8[:]) -> i64 {
    return S::ToI(GetStr(session, key));
}

fn GetIntChecked(session: RedisSession&, key: const u8[:]) -> i64, http::Error {
    return RedisGetInt(session, key);
}

fn GetMSX(session: RedisSession&, key: const u8[:]) -> X::Any {
    let value, error = RedisGetMSX(session, key);
    if error.code != 0 {
        redis_log_error(session, error, str("failed to GET JSON map: ", key));
        let empty, valid = X::AnyMapFromJson("{}");
        if valid { return empty; }
        return X::AnyInvalid();
    }
    return value;
}

fn GetMSXChecked(session: RedisSession&, key: const u8[:]) -> X::Any, http::Error {
    return RedisGetMSX(session, key);
}

fn Inc(session: RedisSession&, key: const u8[:]) -> i64 {
    let value, error = RedisInc(session, key);
    redis_log_error(session, error, str("failed to INCR: ", key));
    return value;
}

fn IncChecked(session: RedisSession&, key: const u8[:]) -> i64, http::Error {
    return RedisInc(session, key);
}

fn Dec(session: RedisSession&, key: const u8[:]) -> i64 {
    let value, error = RedisDec(session, key);
    redis_log_error(session, error, str("failed to DECR: ", key));
    return value;
}

fn DecChecked(session: RedisSession&, key: const u8[:]) -> i64, http::Error {
    return RedisDec(session, key);
}

fn SetStr(session: RedisSession&, key: const u8[:], value: const u8[:]) {
    let error = RedisSetStr(session, key, value);
    redis_log_error(session, error, str("failed to SET: ", key));
}

fn SetStrChecked(session: RedisSession&, key: const u8[:], value: const u8[:]) -> http::Error {
    return RedisSetStr(session, key, value);
}

fn SetInt(session: RedisSession&, key: const u8[:], value: i64) {
    let error = RedisSetInt(session, key, value);
    redis_log_error(session, error, str("failed to SET integer: ", key));
}

fn SetIntChecked(session: RedisSession&, key: const u8[:], value: i64) -> http::Error {
    return RedisSetInt(session, key, value);
}

fn SetMSX(session: RedisSession&, key: const u8[:], value: const u8[:]) {
    let error = RedisSetMSX(session, key, value);
    redis_log_error(session, error, str("failed to SET JSON map: ", key));
}

fn SetMSX(session: RedisSession&, key: const u8[:], value: X::Any&) {
    let error = RedisSetMSX(session, key, value);
    redis_log_error(session, error, str("failed to SET JSON map: ", key));
}

fn SetMSXChecked(session: RedisSession&, key: const u8[:], value: const u8[:]) -> http::Error {
    return RedisSetMSX(session, key, value);
}

fn SetMSXChecked(session: RedisSession&, key: const u8[:], value: X::Any&) -> http::Error {
    return RedisSetMSX(session, key, value);
}

fn SetMSS(session: RedisSession&, key: const u8[:], value: dictionary<const u8[:], const u8[:]>&) {
    let error = RedisSetMSS(session, key, value);
    redis_log_error(session, error, str("failed to SET string map: ", key));
}

fn SetMSSChecked(session: RedisSession&, key: const u8[:], value: dictionary<const u8[:], const u8[:]>&) -> http::Error {
    return RedisSetMSS(session, key, value);
}

fn Lpush(session: RedisSession&, key: const u8[:], value: const u8[:]) {
    let _ = RedisLpush(session, key, value);
}

fn LpushChecked(session: RedisSession&, key: const u8[:], value: const u8[:]) -> http::Error {
    return RedisLpush(session, key, value);
}

fn Rpush(session: RedisSession&, key: const u8[:], value: const u8[:]) {
    let _ = RedisRpush(session, key, value);
}

fn RpushChecked(session: RedisSession&, key: const u8[:], value: const u8[:]) -> http::Error {
    return RedisRpush(session, key, value);
}

fn Lrange(session: RedisSession&, key: const u8[:], start: i64, stop: i64) -> A::StringList {
    let value, _ = RedisLrange(session, key, start, stop);
    return value;
}

fn LrangeChecked(session: RedisSession&, key: const u8[:], start: i64, stop: i64) -> A::StringList, http::Error {
    return RedisLrange(session, key, start, stop);
}
