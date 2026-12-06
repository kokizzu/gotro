import std;
import binary;
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import http.socket;
import S from "../../S";

namespace Tt;

// A blocking Tarantool binary-protocol connection. The first Goose version
// deliberately returns the response body as MessagePack bytes: decoding the
// Go driver's arbitrary any/map result types needs a separate dynamic-value
// layer in S.
root struct Client {
    socket:     http::Socket,
    host:       u8[>..] = [],
    port:       i64     = 0,
    username:   u8[>..] = [],
    password:   u8[>..] = [],
    timeout_ms: i64     = 5000,
    sync:       u64     = 0,
    connected:  bool    = false,
    closed:     bool    = false,
}

let IPROTO_AUTH:       u64 = 7;
let IPROTO_SELECT:     u64 = 1;
let IPROTO_INSERT:     u64 = 2;
let IPROTO_REPLACE:    u64 = 3;
let IPROTO_UPDATE:     u64 = 4;
let IPROTO_DELETE:     u64 = 5;
let IPROTO_UPSERT:     u64 = 9;
let IPROTO_EXECUTE:    u64 = 11;
let IPROTO_PING:       u64 = 64;
let IPROTO_SPACE_ID:   u8  = 0x10;
let IPROTO_INDEX_ID:   u8  = 0x11;
let IPROTO_LIMIT:      u8  = 0x12;
let IPROTO_OFFSET:     u8  = 0x13;
let IPROTO_ITERATOR:   u8  = 0x14;
let IPROTO_KEY:        u8  = 0x20;
let IPROTO_TUPLE:      u8  = 0x21;
let IPROTO_OPS:        u8  = 0x28;
let IPROTO_SQL_TEXT:   u8  = 0x40;
let IPROTO_SQL_BIND:   u8  = 0x41;
let IPROTO_SPACE_NAME: u8  = 0x5E;
let IPROTO_INDEX_NAME: u8  = 0x5F;
let IPROTO_DATA:       i64 = 0x30;
let IPROTO_METADATA:   i64 = 0x32;
const TarantoolConnectAttempts: i64 = 3;

struct TarantoolSpaceRef {
    id:      u32,
    name:    const u8[:],
    is_name: bool,
}

struct TarantoolIndexRef {
    id:      u32,
    name:    const u8[:],
    is_name: bool,
}

fn TarantoolSpaceID(id: u32) -> TarantoolSpaceRef {
    return TarantoolSpaceRef { id: id, .. };
}

fn TarantoolSpaceName(name: const u8[:]) -> TarantoolSpaceRef {
    return TarantoolSpaceRef { name: name, is_name: true, .. };
}

fn TarantoolIndexID(id: u32) -> TarantoolIndexRef {
    return TarantoolIndexRef { id: id, .. };
}

fn TarantoolIndexName(name: const u8[:]) -> TarantoolIndexRef {
    return TarantoolIndexRef { name: name, is_name: true, .. };
}

fn no_error() -> http::Error { return http::Error { call: "", code: 0 }; }

fn protocol_error(call: const u8[:]) -> http::Error {
    return http::Error { call: call, code: 22 };
}

fn append_u32(out: u8[>..]&, value: u32) {
    out.push(0xCE);
    binary::write_u32be(out, value);
}

fn append_msgpack_uint(out: u8[>..]&, value: u64) {
    if value <= 0x7F { out.push(value as! u8); }
    else if value <= 0xFF { out.push(0xCC); out.push(value as! u8); }
    else if value <= 0xFFFF { out.push(0xCD); binary::write_u16be(out, value as! u16); }
    else if value <= 0xFFFFFFFF { out.push(0xCE); binary::write_u32be(out, value as! u32); }
    else { out.push(0xCF); binary::write_u64be(out, value); }
}

fn append_msgpack_array_header(out: u8[>..]&, count: i64) {
    assert(count >= 0 && count <= 0xFFFFFFFF);
    if count <= 15 { out.push(0x90 | (count as! u8)); }
    else if count <= 0xFFFF {
        out.push(0xDC);
        binary::write_u16be(out, count as! u16);
    } else {
        out.push(0xDD);
        binary::write_u32be(out, count as! u32);
    }
}

fn append_msgpack_map_header(out: u8[>..]&, count: i64) {
    assert(count >= 0 && count <= 0xFFFFFFFF);
    if count <= 15 { out.push(0x80 | (count as! u8)); }
    else if count <= 0xFFFF {
        out.push(0xDE);
        binary::write_u16be(out, count as! u16);
    } else {
        out.push(0xDF);
        binary::write_u32be(out, count as! u32);
    }
}

fn append_msgpack_string(out: u8[>..]&, value: const u8[:]) {
    let length = value.len;
    if length <= 31 { out.push(0xA0 | (length as! u8)); }
    else if length <= 0xFF { out.push(0xD9); out.push(length as! u8); }
    else if length <= 0xFFFF {
        out.push(0xDA);
        binary::write_u16be(out, length as! u16);
    } else {
        if length > 0xFFFFFFFF { abort("Tt: MessagePack string is too large"); }
        out.push(0xDB);
        binary::write_u32be(out, length as! u32);
    }
    out.append(value);
}

fn append_msgpack_bin(out: u8[>..]&, value: const u8[:]) {
    let length = value.len;
    if length <= 0xFF { out.push(0xC4); out.push(length as! u8); }
    else if length <= 0xFFFF {
        out.push(0xC5);
        binary::write_u16be(out, length as! u16);
    } else {
        if length > 0xFFFFFFFF { abort("Tt: MessagePack binary is too large"); }
        out.push(0xC6);
        binary::write_u32be(out, length as! u32);
    }
    out.append(value);
}

fn TarantoolFrame(request_type: u64, sync: u32, body: const u8[:]) -> u8[>..], bool {
    if request_type > 0x7F { return [], false; }
    let body_end, body_ok = S::MsgpValueEnd(body, 0);
    let _, _, is_map = S::MsgpMapHeaderAt(body, 0);
    if !body_ok || !is_map || body_end != body.len { return [], false; }
    var payload: u8[>..] = [];
    payload.push(0x82);
    payload.push(0x00);
    payload.push(request_type as! u8);
    payload.push(0x01);
    append_u32(payload, sync);
    payload.append(body);
    if payload.len > 0xFFFFFFFF { return [], false; }
    var frame: u8[>..] = [];
    append_u32(frame, payload.len as! u32);
    frame.append(payload);
    return frame, true;
}

fn TarantoolPingFrame(sync: u32) -> u8[>..] {
    let frame, ok = TarantoolFrame(IPROTO_PING, sync, "\x80");
    assert(ok);
    return frame;
}

fn TarantoolSQLBody(query: const u8[:]) -> u8[>..] {
    return TarantoolSQLBodyWithBinds(query, "\x90");
}

// bind_array is one complete MessagePack array. This keeps the wire layer
// independent of Go's interface{} and lets callers use a typed encoder.
fn TarantoolSQLBodyWithBinds(query: const u8[:], bind_array: const u8[:]) -> u8[>..] {
    let end, valid = S::MsgpValueEnd(bind_array, 0);
    let _, _, is_array = S::MsgpArrayHeaderAt(bind_array, 0);
    if !valid || !is_array || end != bind_array.len { return []; }
    var body: u8[>..] = [];
    body.push(0x82);
    body.push(IPROTO_SQL_TEXT);
    append_msgpack_string(body, query);
    body.push(IPROTO_SQL_BIND);
    body.append(bind_array);
    return body;
}

fn append_tarantool_space(out: u8[>..]&, space: TarantoolSpaceRef) {
    if space.is_name {
        append_msgpack_uint(out, IPROTO_SPACE_NAME);
        append_msgpack_string(out, space.name);
    } else {
        append_msgpack_uint(out, IPROTO_SPACE_ID);
        append_msgpack_uint(out, space.id);
    }
}

fn append_tarantool_index(out: u8[>..]&, index: TarantoolIndexRef) {
    if index.is_name {
        append_msgpack_uint(out, IPROTO_INDEX_NAME);
        append_msgpack_string(out, index.name);
    } else {
        append_msgpack_uint(out, IPROTO_INDEX_ID);
        append_msgpack_uint(out, index.id);
    }
}

fn tarantool_msgpack_array(value: const u8[:]) -> bool {
    let end, valid = S::MsgpValueEnd(value, 0);
    let _, _, is_array = S::MsgpArrayHeaderAt(value, 0);
    return valid && is_array && end == value.len;
}

fn TarantoolInsertBody(space: TarantoolSpaceRef, tuple: const u8[:]) -> u8[>..], bool {
    if !tarantool_msgpack_array(tuple) { return [], false; }
    var body: u8[>..] = [];
    append_msgpack_map_header(body, 2);
    append_tarantool_space(body, space);
    append_msgpack_uint(body, IPROTO_TUPLE);
    body.append(tuple);
    return body, true;
}

fn TarantoolReplaceBody(space: TarantoolSpaceRef, tuple: const u8[:]) -> u8[>..], bool {
    return TarantoolInsertBody(space, tuple);
}

fn TarantoolSelectBody(
    space:  TarantoolSpaceRef, index: TarantoolIndexRef,
    offset: u32, limit: u32, iterator: u32, key_array: const u8[:],
) -> u8[>..], bool {
    if !tarantool_msgpack_array(key_array) { return [], false; }
    var body: u8[>..] = [];
    append_msgpack_map_header(body, 6);
    append_msgpack_uint(body, IPROTO_ITERATOR);
    append_msgpack_uint(body, iterator);
    append_msgpack_uint(body, IPROTO_OFFSET);
    append_msgpack_uint(body, offset);
    append_msgpack_uint(body, IPROTO_LIMIT);
    append_msgpack_uint(body, limit);
    append_tarantool_space(body, space);
    append_tarantool_index(body, index);
    append_msgpack_uint(body, IPROTO_KEY);
    body.append(key_array);
    return body, true;
}

fn TarantoolDeleteBody(space: TarantoolSpaceRef, index: TarantoolIndexRef, key_array: const u8[:]) -> u8[>..], bool {
    if !tarantool_msgpack_array(key_array) { return [], false; }
    var body: u8[>..] = [];
    append_msgpack_map_header(body, 3);
    append_tarantool_space(body, space);
    append_tarantool_index(body, index);
    append_msgpack_uint(body, IPROTO_KEY);
    body.append(key_array);
    return body, true;
}

fn TarantoolUpdateBody(
    space:     TarantoolSpaceRef, index: TarantoolIndexRef,
    key_array: const u8[:], operations: const u8[:],
) -> u8[>..], bool {
    if !tarantool_msgpack_array(key_array) || !tarantool_msgpack_array(operations) { return [], false; }
    var body: u8[>..] = [];
    append_msgpack_map_header(body, 4);
    append_tarantool_space(body, space);
    append_tarantool_index(body, index);
    append_msgpack_uint(body, IPROTO_KEY);
    body.append(key_array);
    append_msgpack_uint(body, IPROTO_TUPLE);
    body.append(operations);
    return body, true;
}

fn TarantoolUpsertBody(space: TarantoolSpaceRef, tuple: const u8[:], operations: const u8[:]) -> u8[>..], bool {
    if !tarantool_msgpack_array(tuple) || !tarantool_msgpack_array(operations) { return [], false; }
    var body: u8[>..] = [];
    append_msgpack_map_header(body, 3);
    append_tarantool_space(body, space);
    append_msgpack_uint(body, IPROTO_TUPLE);
    body.append(tuple);
    append_msgpack_uint(body, IPROTO_OPS);
    body.append(operations);
    return body, true;
}

fn TarantoolChapScramble(password: const u8[:], encoded_salt: const u8[:]) -> u8[20], bool {
    let salt, ok = decode_salt(encoded_salt);
    if !ok || salt.len < 20 { return [0; 20], false; }
    let step1 = hash::sha1(password);
    let step2 = hash::sha1(step1);
    var input: u8[40] = [0; 40];
    for i in 20 { input[i] = salt[i]; input[20 + i] = step2[i]; }
    let step3 = hash::sha1(input);
    var result: u8[20] = [0; 20];
    for i in 20 { result[i] = step1[i] ^ step3[i]; }
    return result, true;
}

fn decode_salt(encoded: const u8[:]) -> u8[>..], bool {
    var decoded: u8[>..] = [];
    if encoded.len == 0 || encoded.len % 4 != 0 { return decoded, false; }
    var offset = 0;
    while offset < encoded.len {
        let a, a_ok = base64_value(encoded[offset]);
        let b, b_ok = base64_value(encoded[offset + 1]);
        if !a_ok || !b_ok { return [], false; }
        let c_pad = encoded[offset + 2] == '=';
        let d_pad = encoded[offset + 3] == '=';
        var c = 0;
        var c_ok = true;
        var d = 0;
        var d_ok = true;
        if !c_pad { c, c_ok = base64_value(encoded[offset + 2]); }
        if !d_pad { d, d_ok = base64_value(encoded[offset + 3]); }
        if !c_ok || !d_ok || c_pad && !d_pad { return [], false; }
        let word = (a << 18) | (b << 12) | (c << 6) | d;
        decoded.push((word >> 16) as! u8);
        if !c_pad { decoded.push((word >> 8) as! u8); }
        if !d_pad { decoded.push(word as! u8); }
        if (c_pad || d_pad) && offset + 4 != encoded.len { return [], false; }
        offset += 4;
    }
    return decoded, decoded.len >= 20;
}

fn base64_value(byte: u8) -> i64, bool {
    if byte >= 'A' && byte <= 'Z' { return byte - 'A', true; }
    if byte >= 'a' && byte <= 'z' { return byte - 'a' + 26, true; }
    if byte >= '0' && byte <= '9' { return byte - '0' + 52, true; }
    if byte == '+' { return 62, true; }
    if byte == '/' { return 63, true; }
    return 0, false;
}

fn TarantoolAuthBody(username: const u8[:], scramble: u8[20]) -> u8[>..] {
    var body: u8[>..] = [];
    body.push(0x82);
    body.push(0x23);
    append_msgpack_string(body, username);
    body.push(0x21);
    body.push(0x92);
    append_msgpack_string(body, "chap-sha1");
    append_msgpack_bin(body, scramble);
    return body;
}

fn TarantoolResponseParts(payload: const u8[:]) -> i64, i64, u8[>..], bool {
    let count, start, header_ok = S::MsgpMapHeaderAt(payload, 0);
    if !header_ok { return 0, 0, [], false; }
    var offset = start;
    var status = -1;
    var found_status = false;
    var sync = -1;
    var found_sync = false;
    for _ in count {
        let key, next_key, key_ok = S::MsgpIntAt(payload, offset);
        if !key_ok { return 0, 0, [], false; }
        let next_value, value_ok = S::MsgpValueEnd(payload, next_key);
        if !value_ok { return 0, 0, [], false; }
        if key == 0 {
            let value, _, integer_ok = S::MsgpIntAt(payload, next_key);
            if !integer_ok { return 0, 0, [], false; }
            status = value;
            found_status = true;
        } else if key == 1 {
            let value, _, integer_ok = S::MsgpIntAt(payload, next_key);
            if !integer_ok { return 0, 0, [], false; }
            sync = value;
            found_sync = true;
        }
        offset = next_value;
    }
    let body_end, body_ok = S::MsgpValueEnd(payload, offset);
    if !found_status || !found_sync || !body_ok || body_end != payload.len { return 0, 0, [], false; }
    var body: u8[>..] = [];
    body.append(payload[offset..body_end]);
    return status, sync, body, true;
}

// TarantoolResponseRowsOffset returns IPROTO_DATA row offsets from the raw
// response body so callers can decode each tuple with S::MsgpReadValue.
fn TarantoolResponseRowsOffset(body: const u8[:]) -> i64, i64, bool {
    let rows_offset, found = S::MsgpMapIntValueOffset(body, 0, IPROTO_DATA);
    if !found { return 0, 0, false; }
    let count, _, is_array = S::MsgpArrayHeaderAt(body, rows_offset);
    if !is_array { return 0, 0, false; }
    return rows_offset, count, true;
}

// SQL-specific aliases retain compatibility with the earlier API.
fn TarantoolSQLRows(body: const u8[:]) -> i64, i64, bool {
    return TarantoolResponseRowsOffset(body);
}

fn TarantoolResponseRowOffset(body: const u8[:], row_index: i64) -> i64, bool {
    let rows_offset, _, rows_ok = TarantoolResponseRowsOffset(body);
    if !rows_ok { return 0, false; }
    return S::MsgpArrayItemOffset(body, rows_offset, row_index);
}

fn TarantoolSQLRowOffset(body: const u8[:], row_index: i64) -> i64, bool {
    return TarantoolResponseRowOffset(body, row_index);
}

fn TarantoolResponseColumnOffset(body: const u8[:], row_offset: i64, column_index: i64) -> i64, bool {
    return S::MsgpArrayItemOffset(body, row_offset, column_index);
}

fn TarantoolSQLColumnOffset(body: const u8[:], row_offset: i64, column_index: i64) -> i64, bool {
    return TarantoolResponseColumnOffset(body, row_offset, column_index);
}

fn TarantoolResponseMetadataOffset(body: const u8[:]) -> i64, i64, bool {
    let metadata_offset, found = S::MsgpMapIntValueOffset(body, 0, IPROTO_METADATA);
    if !found { return 0, 0, false; }
    let count, _, is_array = S::MsgpArrayHeaderAt(body, metadata_offset);
    if !is_array { return 0, 0, false; }
    return metadata_offset, count, true;
}

fn TarantoolSQLMetadataOffset(body: const u8[:]) -> i64, i64, bool {
    return TarantoolResponseMetadataOffset(body);
}

// TarantoolResponseTree materializes a Tarantool MessagePack response body
// into S's bounded depth-first node arena. The tree owns its node index and
// borrows body bytes, which must remain alive while the tree is used.
fn TarantoolResponseTree(body: const u8[:]) -> S::MsgpTree, bool {
    let tree, valid = S::MsgpDecodeTree(body);
    if !valid || tree.nodes.len == 0 || tree.nodes[0].value.kind != S::MSGP_MAP {
        return S::MsgpTree { .. }, false;
    }
    return tree, true;
}

fn TarantoolSQLResponseTree(body: const u8[:]) -> S::MsgpTree, bool {
    return TarantoolResponseTree(body);
}

// TarantoolResponseData returns the IPROTO_DATA node for tuple or SQL
// responses. The returned node can be decoded with S::MsgpTreeAs* helpers.
fn TarantoolResponseData(tree: S::MsgpTree&) -> i64, bool {
    let rows, found = S::MsgpTreeMapIntValue(tree, 0, IPROTO_DATA);
    if !found || rows < 0 || rows >= tree.nodes.len { return 0, false; }
    return rows, true;
}

// TarantoolResponseRows validates that IPROTO_DATA contains an array, as it
// does for SELECT and SQL result responses.
fn TarantoolResponseRows(tree: S::MsgpTree&) -> i64, bool {
    let rows, found = TarantoolResponseData(tree);
    if !found || tree.nodes[rows].value.kind != S::MSGP_ARRAY {
        return 0, false;
    }
    return rows, true;
}

fn TarantoolResponseRow(tree: S::MsgpTree&, row_index: i64) -> i64, bool {
    let rows, found = TarantoolResponseRows(tree);
    if !found { return 0, false; }
    let row, row_ok = S::MsgpTreeChild(tree, rows, row_index);
    if !row_ok || (tree.nodes[row].value.kind != S::MSGP_ARRAY && tree.nodes[row].value.kind != S::MSGP_MAP) {
        return 0, false;
    }
    return row, true;
}

fn TarantoolResponseColumn(tree: S::MsgpTree&, row_index: i64, column_index: i64) -> i64, bool {
    let row, found = TarantoolResponseRow(tree, row_index);
    if !found || tree.nodes[row].value.kind != S::MSGP_ARRAY { return 0, false; }
    return S::MsgpTreeChild(tree, row, column_index);
}

// TarantoolResponseRowField reads a named field from a map-encoded tuple.
// Array-encoded tuples use TarantoolResponseColumn instead.
fn TarantoolResponseRowField(tree: S::MsgpTree&, row_index: i64, name: const u8[:]) -> i64, bool {
    let row, found = TarantoolResponseRow(tree, row_index);
    if !found || tree.nodes[row].value.kind != S::MSGP_MAP { return 0, false; }
    return S::MsgpTreeMapValue(tree, row, name);
}

fn TarantoolResponseMetadata(tree: S::MsgpTree&) -> i64, bool {
    let metadata, found = S::MsgpTreeMapIntValue(tree, 0, IPROTO_METADATA);
    if !found || metadata < 0 || metadata >= tree.nodes.len || tree.nodes[metadata].value.kind != S::MSGP_ARRAY {
        return 0, false;
    }
    return metadata, true;
}

fn TarantoolSQLResponseRows(tree: S::MsgpTree&) -> i64, bool {
    return TarantoolResponseRows(tree);
}

fn TarantoolSQLResponseRow(tree: S::MsgpTree&, row_index: i64) -> i64, bool {
    return TarantoolResponseRow(tree, row_index);
}

fn TarantoolSQLResponseColumn(tree: S::MsgpTree&, row_index: i64, column_index: i64) -> i64, bool {
    return TarantoolResponseColumn(tree, row_index, column_index);
}

fn TarantoolSQLResponseMetadata(tree: S::MsgpTree&) -> i64, bool {
    return TarantoolResponseMetadata(tree);
}

fn read_exact(socket: http::Socket, length: i64, timeout_ms: i64) -> u8[>..], i64 {
    if length < 0 || length > 67108864 { return [], -22; }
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

fn read_response(socket: http::Socket, timeout_ms: i64, expected_sync: u32) -> i64, u8[>..], http::Error {
    let prefix, read_code = read_exact(socket, 5, timeout_ms);
    if read_code != 0 { return 0, [], http::Error { call: "Tarantool response prefix", code: -read_code }; }
    if prefix[0] != 0xCE { return 0, [], protocol_error("Tarantool response length marker"); }
    let length, length_ok = binary::read_u32be(prefix, 1);
    if !length_ok || length == 0 || length > 67108864 { return 0, [], protocol_error("Tarantool response length"); }
    let payload, payload_code = read_exact(socket, length, timeout_ms);
    if payload_code != 0 { return 0, [], http::Error { call: "Tarantool response body", code: -payload_code }; }
    let status, sync, body, valid = TarantoolResponseParts(payload);
    if !valid { return 0, [], protocol_error("Tarantool MessagePack response"); }
    if sync != expected_sync { return 0, [], protocol_error("Tarantool response sync"); }
    if status != 0 { return status, body, http::Error { call: "Tarantool server", code: status as! i32 }; }
    return status, body, no_error();
}

fn TarantoolConnect(client: Client&, host: const u8[:], port: i64, username: const u8[:], password: const u8[:], timeout_ms: i64) -> http::Error {
    if username.len == 0 && password.len > 0 { return protocol_error("Tarantool username required"); }
    TarantoolDisconnect(client);
    client.host.clear();
    client.username.clear();
    client.password.clear();
    client.port = port;
    client.timeout_ms = timeout_ms;
    client.sync = 0;
    client.closed = false;
    client.host.append(host);
    client.username.append(username);
    client.password.append(password);
    return TarantoolOpen(client);
}

fn TarantoolOpen(client: Client&) -> http::Error {
    let socket, connect_error = http::connect(client.host, client.port, client.timeout_ms);
    if connect_error.code != 0 { return connect_error; }
    let greeting, greeting_code = read_exact(socket, 128, client.timeout_ms);
    if greeting_code != 0 {
        http::hangup(socket);
        return http::Error { call: "Tarantool greeting", code: -greeting_code };
    }
    var next_sync: u64 = 0;
    if client.username.len > 0 {
        let scramble, scramble_ok = TarantoolChapScramble(client.password, greeting[64..108]);
        if !scramble_ok {
            http::hangup(socket);
            return protocol_error("Tarantool greeting salt");
        }
        let auth_body = TarantoolAuthBody(client.username, scramble);
        let auth_frame, auth_frame_ok = TarantoolFrame(IPROTO_AUTH, 1, auth_body);
        if !auth_frame_ok {
            http::hangup(socket);
            return protocol_error("Tarantool auth request");
        }
        let send_error = http::send_all(socket, auth_frame, client.timeout_ms);
        if send_error.code != 0 {
            http::hangup(socket);
            return send_error;
        }
        let _, _, auth_error = read_response(socket, client.timeout_ms, 1);
        if auth_error.code != 0 {
            http::hangup(socket);
            return auth_error;
        }
        next_sync = 1;
    }
    client.socket = socket;
    client.sync = next_sync;
    client.connected = true;
    return no_error();
}

fn TarantoolReconnect(client: Client&) -> http::Error {
    if client.connected { http::hangup(client.socket); }
    client.connected = false;
    client.sync = 0;
    return TarantoolOpen(client);
}

fn TarantoolEnsureConnected(client: Client&) -> http::Error {
    if client.closed { return protocol_error("Tarantool client is closed"); }
    if client.connected { return no_error(); }
    // Retry only connection setup: the SQL/Ping frame has not been written yet,
    // so another handshake cannot duplicate a database operation. Once a frame
    // is passed to send_all, its error may be ambiguous and must not be replayed.
    var last_error = no_error();
    for _ in TarantoolConnectAttempts {
        last_error = TarantoolReconnect(client);
        if last_error.code == 0 { return last_error; }
    }
    return last_error;
}

fn TarantoolShouldDisconnect(error: http::Error) -> bool {
    return error.code != 0 && error.call != "Tarantool server";
}

fn TarantoolDisconnect(client: Client&) {
    if client.connected { http::hangup(client.socket); }
    client.connected = false;
}

// TarantoolRequest retries only connection setup. Once send_all starts, an
// error is ambiguous, so the operation is not replayed on a new connection.
fn TarantoolRequest(client: Client&, request_type: u64, body: const u8[:]) -> i64, u8[>..], http::Error {
    let body_end, body_ok = S::MsgpValueEnd(body, 0);
    let _, _, is_map = S::MsgpMapHeaderAt(body, 0);
    if request_type > 0x7F || !body_ok || !is_map || body_end != body.len {
        return 0, [], protocol_error("Tarantool request body");
    }
    let connect_error = TarantoolEnsureConnected(client);
    if connect_error.code != 0 { return 0, [], connect_error; }
    client.sync += 1;
    let frame, frame_ok = TarantoolFrame(request_type, client.sync as! u32, body);
    if !frame_ok { return 0, [], protocol_error("Tarantool request frame"); }
    let send_error = http::send_all(client.socket, frame, client.timeout_ms);
    if send_error.code != 0 {
        TarantoolDisconnect(client);
        return 0, [], send_error;
    }
    let status, response, response_error = read_response(client.socket, client.timeout_ms, client.sync as! u32);
    if TarantoolShouldDisconnect(response_error) { TarantoolDisconnect(client); }
    return status, response, response_error;
}

fn TarantoolExecute(client: Client&, query: const u8[:], bind_array: const u8[:]) -> i64, u8[>..], http::Error {
    let body = TarantoolSQLBodyWithBinds(query, bind_array);
    if body.len == 0 { return 0, [], protocol_error("Tarantool SQL bind array"); }
    return TarantoolRequest(client, IPROTO_EXECUTE, body);
}

fn TarantoolSelect(
    client: Client&, space: TarantoolSpaceRef, index: TarantoolIndexRef,
    offset: u32, limit: u32, iterator: u32, key_array: const u8[:],
) -> i64, u8[>..], http::Error {
    let body, valid = TarantoolSelectBody(space, index, offset, limit, iterator, key_array);
    if !valid { return 0, [], protocol_error("Tarantool select key array"); }
    return TarantoolRequest(client, IPROTO_SELECT, body);
}

fn TarantoolInsert(client: Client&, space: TarantoolSpaceRef, tuple: const u8[:]) -> i64, u8[>..], http::Error {
    let body, valid = TarantoolInsertBody(space, tuple);
    if !valid { return 0, [], protocol_error("Tarantool insert tuple"); }
    return TarantoolRequest(client, IPROTO_INSERT, body);
}

fn TarantoolReplace(client: Client&, space: TarantoolSpaceRef, tuple: const u8[:]) -> i64, u8[>..], http::Error {
    let body, valid = TarantoolReplaceBody(space, tuple);
    if !valid { return 0, [], protocol_error("Tarantool replace tuple"); }
    return TarantoolRequest(client, IPROTO_REPLACE, body);
}

fn TarantoolDelete(client: Client&, space: TarantoolSpaceRef, index: TarantoolIndexRef, key_array: const u8[:]) -> i64, u8[>..], http::Error {
    let body, valid = TarantoolDeleteBody(space, index, key_array);
    if !valid { return 0, [], protocol_error("Tarantool delete key array"); }
    return TarantoolRequest(client, IPROTO_DELETE, body);
}

fn TarantoolUpdate(
    client:    Client&, space: TarantoolSpaceRef, index: TarantoolIndexRef,
    key_array: const u8[:], operations: const u8[:],
) -> i64, u8[>..], http::Error {
    let body, valid = TarantoolUpdateBody(space, index, key_array, operations);
    if !valid { return 0, [], protocol_error("Tarantool update arrays"); }
    return TarantoolRequest(client, IPROTO_UPDATE, body);
}

fn TarantoolUpsert(
    client: Client&, space: TarantoolSpaceRef,
    tuple:  const u8[:], operations: const u8[:],
) -> i64, u8[>..], http::Error {
    let body, valid = TarantoolUpsertBody(space, tuple, operations);
    if !valid { return 0, [], protocol_error("Tarantool upsert arrays"); }
    return TarantoolRequest(client, IPROTO_UPSERT, body);
}

fn TarantoolExec(client: Client&, query: const u8[:]) -> i64, u8[>..], http::Error {
    return TarantoolExecute(client, query, "\x90");
}

fn TarantoolPing(client: Client&) -> http::Error {
    let _, _, response_error = TarantoolRequest(client, IPROTO_PING, "\x80");
    return response_error;
}

fn TarantoolClose(client: Client&) {
    TarantoolDisconnect(client);
    client.closed = true;
    client.host.clear();
    client.username.clear();
    client.password.clear();
}
