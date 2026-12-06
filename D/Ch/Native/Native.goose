import std;
import http from "github.com/kaitk/goose-http@v0.5.10";
import http.socket;

namespace Native;

const ClickHouseNativeProtocolRevision:          u64 = 54460;
const ClickHouseNativeMinClientInfoRevision:     u64 = 54032;
const ClickHouseNativeServerTimezoneRevision:    u64 = 54058;
const ClickHouseNativeQuotaKeyRevision:          u64 = 54060;
const ClickHouseNativeDisplayNameRevision:       u64 = 54372;
const ClickHouseNativeVersionPatchRevision:      u64 = 54401;
const ClickHouseNativeInterserverSecretRevision: u64 = 54441;
const ClickHouseNativeOpenTelemetryRevision:     u64 = 54442;
const ClickHouseNativeDistributedDepthRevision:  u64 = 54448;
const ClickHouseNativeQueryStartTimeRevision:    u64 = 54449;
const ClickHouseNativeParallelReplicasRevision:  u64 = 54453;
const ClickHouseNativeAddendumRevision:          u64 = 54458;
const ClickHouseNativeParametersRevision:        u64 = 54459;

struct ClickHouseNativeClient {
    socket:     http::Socket,
    timeout_ms: i64 = 5000,
    revision:   u64 = 0,
}

fn ClickHouseVarUInt(value: u64) -> u8[>..] {
    var output: u8[>..] = [];
    var remaining = value;
    while remaining >= 0x80 {
        output.push(((remaining & 0x7F) | 0x80) as! u8);
        remaining >>= 7;
    }
    output.push(remaining as! u8);
    return output;
}

fn ClickHouseReadVarUInt(input: const u8[:], offset: i64) -> u64, i64, bool {
    if offset < 0 || offset >= input.len { return 0, offset, false; }
    var value: u64 = 0;
    var shift = 0;
    var cursor = offset;
    while cursor < input.len && shift < 70 {
        let byte = input[cursor];
        let part = (byte & 0x7F) as! u64;
        if shift == 63 && part > 1 { return 0, cursor, false; }
        value |= part << shift;
        cursor += 1;
        if (byte & 0x80) == 0 { return value, cursor, true; }
        shift += 7;
    }
    return 0, cursor, false;
}

fn clickhouse_native_append_string(output: u8[>..]&, value: const u8[:]) {
    output.append(ClickHouseVarUInt(value.len as! u64));
    output.append(value);
}

fn clickhouse_native_read_string(input: const u8[:], offset: i64) -> const u8[:], i64, bool {
    let length, start, length_ok = ClickHouseReadVarUInt(input, offset);
    if !length_ok || length > 16777216 { return "", offset, false; }
    let end = start + (length as! i64);
    if end < start || end > input.len { return "", offset, false; }
    return input[start..end], end, true;
}

// ClickHouseNativeHello encodes the native TCP client hello and credentials.
fn ClickHouseNativeHello(database: const u8[:], username: const u8[:], password: const u8[:]) -> u8[>..] {
    var output: u8[>..] = [];
    output.append(ClickHouseVarUInt(0));
    clickhouse_native_append_string(output, "gotro-goose/1.0.0");
    output.append(ClickHouseVarUInt(1));
    output.append(ClickHouseVarUInt(0));
    output.append(ClickHouseVarUInt(ClickHouseNativeProtocolRevision));
    clickhouse_native_append_string(output, database);
    clickhouse_native_append_string(output, username);
    clickhouse_native_append_string(output, password);
    return output;
}

// ClickHouseNativeServerRevision validates a complete server Hello packet.
fn ClickHouseNativeServerRevision(input: const u8[:]) -> u64, bool {
    let packet_type, packet_end, packet_ok = ClickHouseReadVarUInt(input, 0);
    if !packet_ok || packet_type != 0 { return 0, false; }
    let _, name_end, name_ok = clickhouse_native_read_string(input, packet_end);
    if !name_ok { return 0, false; }
    let _, major_end, major_ok = ClickHouseReadVarUInt(input, name_end);
    if !major_ok { return 0, false; }
    let _, minor_end, minor_ok = ClickHouseReadVarUInt(input, major_end);
    if !minor_ok { return 0, false; }
    let revision, revision_end, revision_ok = ClickHouseReadVarUInt(input, minor_end);
    if !revision_ok { return 0, false; }
    var cursor = revision_end;
    if revision >= ClickHouseNativeServerTimezoneRevision {
        let _, next, valid = clickhouse_native_read_string(input, cursor);
        if !valid { return 0, false; }
        cursor = next;
    }
    if revision >= ClickHouseNativeDisplayNameRevision {
        let _, next, valid = clickhouse_native_read_string(input, cursor);
        if !valid { return 0, false; }
        cursor = next;
    }
    if revision >= ClickHouseNativeVersionPatchRevision {
        let _, next, valid = ClickHouseReadVarUInt(input, cursor);
        if !valid { return 0, false; }
        cursor = next;
    }
    return revision, cursor == input.len;
}

fn ClickHouseNativeAddendum(revision: u64) -> u8[>..] {
    if revision >= ClickHouseNativeAddendumRevision { return ClickHouseVarUInt(0); }
    return [];
}

// ClickHouseNativeQueryRequest builds an uncompressed, parameter-free native
// query packet compatible with the negotiated server revision.
fn ClickHouseNativeQueryRequest(query: const u8[:], revision: u64) -> u8[>..] {
    var output: u8[>..] = [];
    output.append(ClickHouseVarUInt(1));
    clickhouse_native_append_string(output, ""); // query id

    output.push(1); // initial query
    clickhouse_native_append_string(output, ""); // initial user
    clickhouse_native_append_string(output, ""); // initial query id
    clickhouse_native_append_string(output, ""); // initial address
    if revision >= ClickHouseNativeQueryStartTimeRevision {
        for _ in 8 { output.push(0); } // little-endian start time in microseconds
    }
    output.push(1); // TCP interface
    clickhouse_native_append_string(output, ""); // OS user
    clickhouse_native_append_string(output, ""); // hostname
    clickhouse_native_append_string(output, "gotro-goose");
    output.append(ClickHouseVarUInt(1)); // client major
    output.append(ClickHouseVarUInt(0)); // client minor
    output.append(ClickHouseVarUInt(ClickHouseNativeProtocolRevision));
    if revision >= ClickHouseNativeQuotaKeyRevision { clickhouse_native_append_string(output, ""); }
    if revision >= ClickHouseNativeDistributedDepthRevision { output.append(ClickHouseVarUInt(0)); }
    if revision >= ClickHouseNativeVersionPatchRevision { output.append(ClickHouseVarUInt(0)); }
    if revision >= ClickHouseNativeOpenTelemetryRevision { output.push(0); }
    if revision >= ClickHouseNativeParallelReplicasRevision {
        output.append(ClickHouseVarUInt(0));
        output.append(ClickHouseVarUInt(0));
        output.append(ClickHouseVarUInt(0));
    }

    clickhouse_native_append_string(output, ""); // settings terminator
    if revision >= ClickHouseNativeInterserverSecretRevision { clickhouse_native_append_string(output, ""); }
    output.push(2); // complete query stage
    output.push(0); // compression disabled
    clickhouse_native_append_string(output, query);
    if revision >= ClickHouseNativeParametersRevision { clickhouse_native_append_string(output, ""); }
    return output;
}

fn clickhouse_native_error(call: const u8[:]) -> http::Error {
    return http::Error { call: call, code: 22 };
}

fn clickhouse_native_read_exact(socket: http::Socket, length: i64, timeout_ms: i64) -> u8[>..], i64 {
    if length < 0 || length > 16777216 { return [], -22; }
    var output:  u8[>..]  = [];
    var scratch: u8[4096] = [0; 4096];
    while output.len < length {
        let remaining = length - output.len;
        let request_size = if remaining > scratch.len { scratch.len } else { remaining };
        let received = http::recv(socket, scratch[..request_size], timeout_ms);
        if received <= 0 { return [], received; }
        output.append(scratch[..received]);
    }
    return output, 0;
}

fn clickhouse_native_read_varuint(socket: http::Socket, timeout_ms: i64) -> u64, bool {
    var value: u64 = 0;
    var shift = 0;
    for _ in 10 {
        let byte, code = clickhouse_native_read_exact(socket, 1, timeout_ms);
        if code != 0 { return 0, false; }
        let part = (byte[0] & 0x7F) as! u64;
        if shift == 63 && part > 1 { return 0, false; }
        value |= part << shift;
        if (byte[0] & 0x80) == 0 { return value, true; }
        shift += 7;
    }
    return 0, false;
}

fn clickhouse_native_read_string(socket: http::Socket, timeout_ms: i64) -> bool {
    let length, length_ok = clickhouse_native_read_varuint(socket, timeout_ms);
    if !length_ok || length > 16777216 { return false; }
    let _, code = clickhouse_native_read_exact(socket, length as! i64, timeout_ms);
    return code == 0;
}

// ClickHouseNativeConnect opens a plaintext ClickHouse native TCP connection
// and completes the client/server Hello exchange.
fn ClickHouseNativeConnect(host: const u8[:], port: i64, database: const u8[:], username: const u8[:], password: const u8[:], timeout_ms: i64) -> ClickHouseNativeClient, http::Error {
    if host.len == 0 || port <= 0 || port > 65535 || timeout_ms <= 0 {
        return ClickHouseNativeClient { .. }, clickhouse_native_error("ClickHouse native arguments");
    }
    let socket, connect_error = http::connect(host, port, timeout_ms);
    if connect_error.code != 0 { return ClickHouseNativeClient { .. }, connect_error; }
    let client_hello = ClickHouseNativeHello(database, username, password);
    let send_error = http::send_all(socket, client_hello, timeout_ms);
    if send_error.code != 0 {
        http::hangup(socket);
        return ClickHouseNativeClient { .. }, send_error;
    }
    let packet_type, packet_ok = clickhouse_native_read_varuint(socket, timeout_ms);
    if !packet_ok || packet_type != 0 {
        http::hangup(socket);
        return ClickHouseNativeClient { .. }, clickhouse_native_error("ClickHouse native server Hello");
    }
    if !clickhouse_native_read_string(socket, timeout_ms) {
        http::hangup(socket);
        return ClickHouseNativeClient { .. }, clickhouse_native_error("ClickHouse native server name");
    }
    let _, major_ok = clickhouse_native_read_varuint(socket, timeout_ms);
    let _, minor_ok = clickhouse_native_read_varuint(socket, timeout_ms);
    let server_revision, revision_ok = clickhouse_native_read_varuint(socket, timeout_ms);
    if !major_ok || !minor_ok || !revision_ok {
        http::hangup(socket);
        return ClickHouseNativeClient { .. }, clickhouse_native_error("ClickHouse native server version");
    }
    if server_revision >= ClickHouseNativeServerTimezoneRevision && !clickhouse_native_read_string(socket, timeout_ms) {
        http::hangup(socket);
        return ClickHouseNativeClient { .. }, clickhouse_native_error("ClickHouse native server timezone");
    }
    if server_revision >= ClickHouseNativeDisplayNameRevision && !clickhouse_native_read_string(socket, timeout_ms) {
        http::hangup(socket);
        return ClickHouseNativeClient { .. }, clickhouse_native_error("ClickHouse native server display name");
    }
    if server_revision >= ClickHouseNativeVersionPatchRevision {
        let _, patch_ok = clickhouse_native_read_varuint(socket, timeout_ms);
        if !patch_ok {
            http::hangup(socket);
            return ClickHouseNativeClient { .. }, clickhouse_native_error("ClickHouse native server patch version");
        }
    }
    if server_revision < ClickHouseNativeMinClientInfoRevision {
        http::hangup(socket);
        return ClickHouseNativeClient { .. }, clickhouse_native_error("ClickHouse native server revision is too old");
    }
    let revision = if server_revision < ClickHouseNativeProtocolRevision { server_revision } else { ClickHouseNativeProtocolRevision };
    let addendum = ClickHouseNativeAddendum(revision);
    if addendum.len > 0 {
        let addendum_error = http::send_all(socket, addendum, timeout_ms);
        if addendum_error.code != 0 {
            http::hangup(socket);
            return ClickHouseNativeClient { .. }, addendum_error;
        }
    }
    return ClickHouseNativeClient { socket: socket, timeout_ms: timeout_ms, revision: revision }, http::Error { call: "", code: 0 };
}

fn ClickHouseNativePing(client: ClickHouseNativeClient&) -> http::Error {
    let request = ClickHouseVarUInt(4);
    let send_error = http::send_all(client.socket, request, client.timeout_ms);
    if send_error.code != 0 {
        http::hangup(client.socket);
        return send_error;
    }
    let packet_type, packet_ok = clickhouse_native_read_varuint(client.socket, client.timeout_ms);
    if !packet_ok || packet_type != 4 {
        http::hangup(client.socket);
        return clickhouse_native_error("ClickHouse native Pong");
    }
    return http::Error { call: "", code: 0 };
}

fn ClickHouseNativeClose(client: ClickHouseNativeClient&) {
    http::hangup(client.socket);
}
