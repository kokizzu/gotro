import std;
import binary;
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import http.socket;
import A from "../../A";
import S from "../../S";
import X from "../../X";

namespace Tt;

// A blocking Tarantool binary-protocol connection. Response bodies stay
// caller-owned MessagePack bytes and can be traversed with S::MsgpTree.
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

// TarantoolPipelineRequest is one MessagePack request body. The body must
// remain alive until TarantoolPipeline returns.
struct TarantoolPipelineRequest {
    request_type: u64,
    body:         const u8[:],
}

const TarantoolBindNil:           u8 = 0;
const TarantoolBindBool:          u8 = 1;
const TarantoolBindInt:           u8 = 2;
const TarantoolBindUInt:          u8 = 3;
const TarantoolBindFloat32:       u8 = 4;
const TarantoolBindFloat64:       u8 = 5;
const TarantoolBindString:        u8 = 6;
const TarantoolBindBinary:        u8 = 7;
const TarantoolBindJson:          u8 = 8;
const TarantoolBindMessagePack:   u8 = 9;
const TarantoolBindArrayKind:     u8 = 10;
const TarantoolBindMapKind:       u8 = 11;
const TarantoolBindTimestampKind: u8 = 12;

// TarantoolBindValue represents one Goose value in Go's interface{}-backed
// SQL bind maps. Arrays/maps can be composed from typed children, and raw
// MessagePack remains available for caller-defined extension values.
struct TarantoolBindValue {
    kind:                  u8          = TarantoolBindNil,
    boolean:               bool        = false,
    signed_value:          i64         = 0,
    unsigned_value:        u64         = 0,
    float32_value:         f32         = 0.0,
    float64_value:         f64         = 0.0,
    bytes_value:           const u8[:] = "",
    timestamp_seconds:     i64         = 0,
    timestamp_nanoseconds: u32         = 0,
}

struct TarantoolBindMapEntry {
    key:   const u8[:],
    value: TarantoolBindValue,
}

struct TarantoolBindMap {
    entries: const TarantoolBindMapEntry[:],
}

fn TarantoolBindNull() -> TarantoolBindValue {
    return TarantoolBindValue { kind: TarantoolBindNil };
}

fn TarantoolBindBoolean(value: bool) -> TarantoolBindValue {
    return TarantoolBindValue { kind: TarantoolBindBool, boolean: value };
}

fn TarantoolBindSigned(value: i64) -> TarantoolBindValue {
    return TarantoolBindValue { kind: TarantoolBindInt, signed_value: value };
}

fn TarantoolBindUnsigned(value: u64) -> TarantoolBindValue {
    return TarantoolBindValue { kind: TarantoolBindUInt, unsigned_value: value };
}

fn TarantoolBindFloat(value: f64) -> TarantoolBindValue {
    return TarantoolBindValue { kind: TarantoolBindFloat64, float64_value: value };
}

fn TarantoolBindFloat32Value(value: f32) -> TarantoolBindValue {
    return TarantoolBindValue { kind: TarantoolBindFloat32, float32_value: value };
}

fn TarantoolBindText(value: const u8[:]) -> TarantoolBindValue {
    return TarantoolBindValue { kind: TarantoolBindString, bytes_value: value };
}

fn TarantoolBindBytes(value: const u8[:]) -> TarantoolBindValue {
    return TarantoolBindValue { kind: TarantoolBindBinary, bytes_value: value };
}

fn TarantoolBindJsonText(value: const u8[:]) -> TarantoolBindValue {
    return TarantoolBindValue { kind: TarantoolBindJson, bytes_value: value };
}

fn TarantoolBindMessagePackValue(value: const u8[:]) -> TarantoolBindValue {
    return TarantoolBindValue { kind: TarantoolBindMessagePack, bytes_value: value };
}

// TarantoolBindAny serializes one dynamic X::Any value into caller-owned
// backing. Keep backing alive through SQL bind serialization and the request.
fn TarantoolBindAny(value: X::Any&, backing: u8[>..]&) -> TarantoolBindValue, bool {
    backing.clear();
    if !X::AnyIsValid(value) { return TarantoolBindNull(), false; }

    let encoded = X::AnyToMsgp(value);
    let end, valid = S::MsgpValueEnd(encoded, 0);
    if !valid || end != encoded.len { return TarantoolBindNull(), false; }

    backing.append(encoded);
    return TarantoolBindMessagePackValue(backing), true;
}

let IPROTO_AUTH:          u64 = 7;
let IPROTO_SELECT:        u64 = 1;
let IPROTO_INSERT:        u64 = 2;
let IPROTO_REPLACE:       u64 = 3;
let IPROTO_UPDATE:        u64 = 4;
let IPROTO_DELETE:        u64 = 5;
let IPROTO_UPSERT:        u64 = 9;
let IPROTO_CALL:          u64 = 10;
let IPROTO_EXECUTE:       u64 = 11;
let IPROTO_PING:          u64 = 64;
let IPROTO_SPACE_ID:      u8  = 0x10;
let IPROTO_INDEX_ID:      u8  = 0x11;
let IPROTO_LIMIT:         u8  = 0x12;
let IPROTO_OFFSET:        u8  = 0x13;
let IPROTO_ITERATOR:      u8  = 0x14;
let IPROTO_KEY:           u8  = 0x20;
let IPROTO_TUPLE:         u8  = 0x21;
let IPROTO_OPS:           u8  = 0x28;
let IPROTO_SQL_TEXT:      u8  = 0x40;
let IPROTO_SQL_BIND:      u8  = 0x41;
let IPROTO_FUNCTION_NAME: u8  = 0x22;
let IPROTO_SPACE_NAME:    u8  = 0x5E;
let IPROTO_INDEX_NAME:    u8  = 0x5F;
let IPROTO_DATA:          i64 = 0x30;
let IPROTO_METADATA:      i64 = 0x32;
let IPROTO_SQL_INFO:      i64 = 0x42;
const TarantoolConnectAttempts:       i64            = 3;
const TarantoolEmptyStrings:          const u8[:][0] = [];
const TarantoolMigrationBatchSize:    u64            = 20000;
const TarantoolMigrationWorkerCount:  i64            = 8;
const TarantoolMigrationQueueSize:    i64            = 1000;
const TarantoolNoSuchIndexStatus:     i64            = 32768 + 35;
const TarantoolNoSuchProcedureStatus: i64            = 32768 + 33;
const TarantoolHookBeforeReformat:    u8             = 1;
const TarantoolHookBeforeUnique1:     u8             = 2;
const TarantoolHookBeforeUnique2:     u8             = 3;
const TarantoolHookBeforeUnique3:     u8             = 4;
const TarantoolHookBeforeUniques:     u8             = 5;
const TarantoolHookBeforeSpatial:     u8             = 6;

// Goose workers have isolated memory, so each backfill worker receives a flat
// connection/query config and opens its own Tarantool socket. Long settings
// fall back to the sequential path instead of being truncated.
struct TarantoolMigrationWorkerConfig {
    host:            u8[256],
    username:        u8[256],
    password:        u8[1024],
    space_name:      u8[256],
    assignments:     u8[4096],
    id_field:        u8[256],
    host_len:        i64,
    username_len:    i64,
    password_len:    i64,
    space_name_len:  i64,
    assignments_len: i64,
    id_field_len:    i64,
    port:            i64,
    timeout_ms:      i64,
}

struct TarantoolMigrationBackfillJob {
    stop:           bool = false,
    signed_id:      bool = false,
    has_upper:      bool = false,
    lower_unsigned: u64  = 0,
    upper_unsigned: u64  = 0,
    lower_signed:   i64  = 0,
    upper_signed:   i64  = 0,
}

struct TarantoolMigrationBackfillProgress {
    finished:   bool,
    error_code: i64,
}

struct TarantoolSchemaField {
    name:      const u8[:],
    type_name: const u8[:],
}

struct TarantoolTableProp {
    fields:  const TarantoolSchemaField[:],
    engine:  const u8[:] = "vinyl",
    unique1: const u8[:] = "",
    unique2: const u8[:] = "",
    unique3: const u8[:] = "",
    const uniques: const u8[:][:] = TarantoolEmptyStrings,
    const indexes: const u8[:][:] = TarantoolEmptyStrings,
    spatial:           const u8[:] = "",
    auto_increment_id: bool        = false,
}

struct TarantoolSchemaIndexSpec {
    name: const u8[:] = "",
    part: const u8[:] = "",
    const parts: const u8[:][:] = TarantoolEmptyStrings,
    unique:            bool        = false,
    sequence:          const u8[:] = "",
    index_type:        const u8[:] = "",
    auto_increment_id: bool        = false,
}

struct TarantoolSchemaIndexPlan {
    name_start:   i64,
    name_len:     i64,
    create_start: i64,
    create_len:   i64,
    alter_start:  i64,
    alter_len:    i64,
}

struct TarantoolTableMigration {
    name:  const u8[:],
    props: TarantoolTableProp,
}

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

// TarantoolColumnMetadata mirrors the column descriptors exposed by Go's
// tarantool.ExecuteResponse.MetaData(). String fields borrow tree.source.
struct TarantoolColumnMetadata {
    field_name:             const u8[:] = "",
    field_type:             const u8[:] = "",
    field_collation:        const u8[:] = "",
    field_is_nullable:      bool        = false,
    field_is_autoincrement: bool        = false,
    field_span:             const u8[:] = "",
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

// TarantoolKeyInt64 encodes a signed 64-bit single-part primary key as the
// one-element MessagePack array accepted by IPROTO_SELECT. The caller owns and
// may reuse backing storage.
fn TarantoolKeyInt64(value: i64, backing: u8[>..]&) {
    backing.clear();
    S::MsgpAppendArrayHeader(backing, 1);
    S::MsgpAppendInt(backing, value);
}

// TarantoolKeyUInt64 is the unsigned counterpart to TarantoolKeyInt64; it
// preserves the full uint64 range in the MessagePack key array.
fn TarantoolKeyUInt64(value: u64, backing: u8[>..]&) {
    backing.clear();
    S::MsgpAppendArrayHeader(backing, 1);
    S::MsgpAppendUInt(backing, value);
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

fn append_tarantool_frame_bytes(
    out: u8[>..]&, request_type: u64, sync: u32, body: const u8[:],
) -> bool {
    if request_type > 0x7F || body.len > 0xFFFFFFFF - 9 { return false; }
    append_u32(out, (body.len + 9) as! u32);
    out.push(0x82);
    out.push(0x00);
    out.push(request_type as! u8);
    out.push(0x01);
    append_u32(out, sync);
    out.append(body);
    return true;
}

fn append_tarantool_frame(
    out: u8[>..]&, request_type: u64, sync: u32, body: const u8[:],
) -> bool {
    if request_type > 0x7F { return false; }
    let body_end, body_ok = S::MsgpValueEnd(body, 0);
    let _, _, is_map = S::MsgpMapHeaderAt(body, 0);
    if !body_ok || !is_map || body_end != body.len { return false; }
    return append_tarantool_frame_bytes(out, request_type, sync, body);
}

fn TarantoolFrame(request_type: u64, sync: u32, body: const u8[:]) -> u8[>..], bool {
    var frame: u8[>..] = [];
    if !append_tarantool_frame(frame, request_type, sync, body) { return [], false; }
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

fn append_tarantool_bind_value(output: u8[>..]&, value: TarantoolBindValue) -> bool {
    if value.kind == TarantoolBindNil { S::MsgpAppendNil(output); }
    else if value.kind == TarantoolBindBool { S::MsgpAppendBool(output, value.boolean); }
    else if value.kind == TarantoolBindInt { S::MsgpAppendInt(output, value.signed_value); }
    else if value.kind == TarantoolBindUInt { S::MsgpAppendUInt(output, value.unsigned_value); }
    else if value.kind == TarantoolBindFloat32 { S::MsgpAppendFloat32(output, value.float32_value); }
    else if value.kind == TarantoolBindFloat64 { S::MsgpAppendFloat64(output, value.float64_value); }
    else if value.kind == TarantoolBindString { S::MsgpAppendString(output, value.bytes_value); }
    else if value.kind == TarantoolBindBinary { S::MsgpAppendBinary(output, value.bytes_value); }
    else if value.kind == TarantoolBindJson {
        var tree = S::JsonTree { .. };
        if !S::JsonParseTree(tree, value.bytes_value) { return false; }
        let encoded, valid = S::JsonTreeToMsgp(tree);
        if !valid { return false; }
        output.append(encoded);
    }
    else if value.kind == TarantoolBindMessagePack {
        let end, valid = S::MsgpValueEnd(value.bytes_value, 0);
        if !valid || end != value.bytes_value.len { return false; }
        output.append(value.bytes_value);
    }
    else if value.kind == TarantoolBindArrayKind || value.kind == TarantoolBindMapKind {
        let end, valid = S::MsgpValueEnd(value.bytes_value, 0);
        if !valid || end != value.bytes_value.len { return false; }
        if value.kind == TarantoolBindArrayKind {
            let _, _, is_array = S::MsgpArrayHeaderAt(value.bytes_value, 0);
            if !is_array { return false; }
        } else {
            let _, _, is_map = S::MsgpMapHeaderAt(value.bytes_value, 0);
            if !is_map { return false; }
        }
        output.append(value.bytes_value);
    }
    else if value.kind == TarantoolBindTimestampKind {
        if value.timestamp_nanoseconds >= 1000000000 { return false; }
        var payload: u8[>..] = [];
        if value.timestamp_nanoseconds == 0 && value.timestamp_seconds >= 0 && value.timestamp_seconds <= 0xFFFFFFFF {
            binary::write_u32be(payload, value.timestamp_seconds as! u32);
        } else if value.timestamp_seconds >= 0 && (value.timestamp_seconds as! u64) < 0x400000000 {
            let packed = ((value.timestamp_nanoseconds as! u64) << 34) | (value.timestamp_seconds as! u64);
            binary::write_u64be(payload, packed);
        } else {
            binary::write_u32be(payload, value.timestamp_nanoseconds);
            binary::write_u64be(payload, value.timestamp_seconds as! u64);
        }
        S::MsgpAppendExtension(output, -1, payload);
    }
    else { return false; }
    return true;
}

fn TarantoolBindArrayValue(
    values: const TarantoolBindValue[:], backing: u8[>..]&,
) -> TarantoolBindValue, bool {
    backing.clear();
    S::MsgpAppendArrayHeader(backing, values.len);
    for value in values {
        if !append_tarantool_bind_value(backing, value) { return TarantoolBindNull(), false; }
    }
    return TarantoolBindValue { kind: TarantoolBindArrayKind, bytes_value: backing }, true;
}

fn TarantoolBindMapValue(
    entries: const TarantoolBindMapEntry[:], backing: u8[>..]&,
) -> TarantoolBindValue, bool {
    backing.clear();
    S::MsgpAppendMapHeader(backing, entries.len);
    for entry_index in entries.len {
        let entry = entries[entry_index];
        for previous_index in entry_index {
            if entries[previous_index].key == entry.key { return TarantoolBindNull(), false; }
        }
        S::MsgpAppendString(backing, entry.key);
        if !append_tarantool_bind_value(backing, entry.value) { return TarantoolBindNull(), false; }
    }
    return TarantoolBindValue { kind: TarantoolBindMapKind, bytes_value: backing }, true;
}

fn TarantoolBindTimestamp(seconds: i64, nanoseconds: u32) -> TarantoolBindValue, bool {
    if nanoseconds >= 1000000000 { return TarantoolBindNull(), false; }
    return TarantoolBindValue {
        kind:                  TarantoolBindTimestampKind,
        timestamp_seconds:     seconds,
        timestamp_nanoseconds: nanoseconds,
    }, true;
}

// TarantoolSQLBindMaps encodes variadic Go-style MSX parameters as one
// MessagePack array of string-keyed maps. It rejects duplicate keys and
// unsupported value tags before returning a bind array.
fn TarantoolSQLBindMaps(bind_maps: const TarantoolBindMap[:]) -> u8[>..], bool {
    var output: u8[>..] = [];
    S::MsgpAppendArrayHeader(output, bind_maps.len);
    for map_index in bind_maps.len {
        let bind_map = bind_maps[map_index];
        S::MsgpAppendMapHeader(output, bind_map.entries.len);
        for entry_index in bind_map.entries.len {
            let entry = bind_map.entries[entry_index];
            for previous_index in entry_index {
                if bind_map.entries[previous_index].key == entry.key { return [], false; }
            }
            S::MsgpAppendString(output, entry.key);
            if !append_tarantool_bind_value(output, entry.value) { return [], false; }
        }
    }
    return output, true;
}

fn TarantoolSQLBodyWithMaps(
    query: const u8[:], bind_maps: const TarantoolBindMap[:],
) -> u8[>..], bool {
    let bind_array, valid = TarantoolSQLBindMaps(bind_maps);
    if !valid { return [], false; }
    let body = TarantoolSQLBodyWithBinds(query, bind_array);
    return body, body.len > 0;
}

// TarantoolCallBody encodes an IPROTO_CALL body. args is one complete
// MessagePack array, allowing callers to keep schema values statically typed.
fn TarantoolCallBody(function_name: const u8[:], args: const u8[:]) -> u8[>..], bool {
    if !tarantool_msgpack_array(args) { return [], false; }
    var body: u8[>..] = [];
    append_msgpack_map_header(body, 2);
    append_msgpack_uint(body, IPROTO_FUNCTION_NAME);
    append_msgpack_string(body, function_name);
    append_msgpack_uint(body, IPROTO_TUPLE);
    body.append(args);
    return body, true;
}

// TarantoolCallAnyBody adapts one caller-owned X::Any array to the dynamic
// argument list accepted by Go's Tarantool CallRequest.Args.
fn TarantoolCallAnyBody(function_name: const u8[:], args: X::Any&) -> u8[>..], bool {
    if !X::AnyIsValid(args) || X::AnyKind(args) != X::AnyKindArray { return [], false; }
    let encoded_args = X::AnyToMsgp(args);
    return TarantoolCallBody(function_name, encoded_args);
}

fn TarantoolSchemaCreateSpaceArgs(space_name: const u8[:], engine: const u8[:]) -> u8[>..] {
    var args: u8[>..] = [];
    S::MsgpAppendArrayHeader(args, 2);
    S::MsgpAppendString(args, space_name);
    S::MsgpAppendMapHeader(args, 2);
    S::MsgpAppendString(args, "engine");
    S::MsgpAppendString(args, engine);
    S::MsgpAppendString(args, "if_not_exists");
    S::MsgpAppendBool(args, true);
    return args;
}

fn append_tarantool_schema_index_options_using_sequence(
    out:                   u8[>..]&, spec: TarantoolSchemaIndexSpec, sequence: const u8[:],
    include_if_not_exists: bool, if_not_exists: bool,
) {
    var option_count = 2;
    if include_if_not_exists { option_count += 1; }
    if sequence.len > 0 { option_count += 1; }
    if spec.index_type.len > 0 { option_count += 1; }
    S::MsgpAppendMapHeader(out, option_count);
    S::MsgpAppendString(out, "parts");
    if spec.parts.len > 0 {
        S::MsgpAppendArrayHeader(out, spec.parts.len);
        for part in spec.parts { S::MsgpAppendString(out, part); }
    } else {
        S::MsgpAppendArrayHeader(out, 1);
        S::MsgpAppendString(out, spec.part);
    }
    if include_if_not_exists {
        S::MsgpAppendString(out, "if_not_exists");
        S::MsgpAppendBool(out, if_not_exists);
    }
    S::MsgpAppendString(out, "unique");
    S::MsgpAppendBool(out, spec.unique);
    if sequence.len > 0 {
        S::MsgpAppendString(out, "sequence");
        S::MsgpAppendString(out, sequence);
    }
    if spec.index_type.len > 0 {
        S::MsgpAppendString(out, "type");
        S::MsgpAppendString(out, spec.index_type);
    }
}

fn append_tarantool_schema_index_options(
    out:                   u8[>..]&, spec: TarantoolSchemaIndexSpec, space_name: const u8[:],
    include_if_not_exists: bool, if_not_exists: bool,
) {
    if spec.auto_increment_id {
        var generated_sequence: u8[>..] = [];
        generated_sequence.append(space_name);
        generated_sequence.append("_id");
        append_tarantool_schema_index_options_using_sequence(
            out, spec, generated_sequence, include_if_not_exists, if_not_exists,
        );
    } else {
        append_tarantool_schema_index_options_using_sequence(
            out, spec, spec.sequence, include_if_not_exists, if_not_exists,
        );
    }
}

fn TarantoolSchemaIndexArgsWithIfNotExists(
    index_name: const u8[:], parts: const u8[:][:], unique: bool,
    sequence:   const u8[:], index_type: const u8[:], if_not_exists: bool,
) -> u8[>..] {
    var args: u8[>..] = [];
    S::MsgpAppendArrayHeader(args, 2);
    S::MsgpAppendString(args, index_name);
    let spec = TarantoolSchemaIndexSpec {
        name:       index_name, parts: parts, unique: unique, sequence: sequence,
        index_type: index_type,
    };
    append_tarantool_schema_index_options(args, spec, "", true, if_not_exists);
    return args;
}

fn TarantoolSchemaIndexArgs(
    index_name: const u8[:], parts: const u8[:][:], unique: bool,
    sequence:   const u8[:], index_type: const u8[:],
) -> u8[>..] {
    return TarantoolSchemaIndexArgsWithIfNotExists(index_name, parts, unique, sequence, index_type, true);
}

fn TarantoolSchemaAlterIndexArgs(
    parts: const u8[:][:], unique: bool, sequence: const u8[:], index_type: const u8[:],
) -> u8[>..] {
    var args: u8[>..] = [];
    S::MsgpAppendArrayHeader(args, 1);
    let spec = TarantoolSchemaIndexSpec {
        name: "", parts: parts, unique: unique, sequence: sequence, index_type: index_type,
    };
    append_tarantool_schema_index_options(args, spec, "", false, false);
    return args;
}

fn TarantoolSchemaSequenceArgs(sequence_name: const u8[:]) -> u8[>..] {
    var args: u8[>..] = [];
    S::MsgpAppendArrayHeader(args, 2);
    S::MsgpAppendString(args, sequence_name);
    S::MsgpAppendMapHeader(args, 1);
    S::MsgpAppendString(args, "if_not_exists");
    S::MsgpAppendBool(args, true);
    return args;
}

fn TarantoolSchemaIndexFunction(space_name: const u8[:]) -> u8[>..] {
    var function_name: u8[>..] = [];
    function_name.append("box.space.");
    function_name.append(space_name);
    function_name.append(":create_index");
    return function_name;
}

fn TarantoolSchemaCreateSequence(client: Client&, sequence_name: const u8[:]) -> http::Error {
    let args = TarantoolSchemaSequenceArgs(sequence_name);
    let _, _, call_error = TarantoolCall(client, "box.schema.sequence.create", args);
    return call_error;
}

fn TarantoolSchemaCreateIndex(
    client: Client&, space_name: const u8[:], index_name: const u8[:],
    parts:  const u8[:][:], unique: bool, sequence: const u8[:], index_type: const u8[:],
) -> http::Error {
    let args = TarantoolSchemaIndexArgs(index_name, parts, unique, sequence, index_type);
    let _, _, call_error = TarantoolCall(client, TarantoolSchemaIndexFunction(space_name), args);
    return call_error;
}

fn tarantool_schema_index_spec_args(
    spec:          TarantoolSchemaIndexSpec, space_name: const u8[:], include_if_not_exists: bool,
    if_not_exists: bool,
) -> u8[>..] {
    var args: u8[>..] = [];
    S::MsgpAppendArrayHeader(args, if include_if_not_exists { 2 } else { 1 });
    if include_if_not_exists { S::MsgpAppendString(args, spec.name); }
    append_tarantool_schema_index_options(args, spec, space_name, include_if_not_exists, if_not_exists);
    return args;
}

fn tarantool_schema_index_object_function(
    space_name: const u8[:], index_name: const u8[:], method: const u8[:],
) -> u8[>..] {
    var function_name: u8[>..] = [];
    function_name.append("box.space.");
    function_name.append(space_name);
    function_name.append(".index.");
    function_name.append(index_name);
    function_name.push(':');
    function_name.append(method);
    return function_name;
}

fn tarantool_schema_drop_index(client: Client&, space_name: const u8[:], index_name: const u8[:]) -> http::Error {
    let function_name = tarantool_schema_index_object_function(space_name, index_name, "drop");
    let _, _, call_error = TarantoolCall(client, function_name, "\x90");
    if call_error.code == TarantoolNoSuchIndexStatus || call_error.code == TarantoolNoSuchProcedureStatus {
        return tarantool_schema_ok();
    }
    return call_error;
}

fn append_tarantool_schema_field(out: u8[>..]&, field: TarantoolSchemaField, nullable: bool) {
    S::MsgpAppendMapHeader(out, if nullable { 3 } else { 2 });
    S::MsgpAppendString(out, "name");
    S::MsgpAppendString(out, field.name);
    S::MsgpAppendString(out, "type");
    S::MsgpAppendString(out, field.type_name);
    if nullable {
        S::MsgpAppendString(out, "is_nullable");
        S::MsgpAppendBool(out, true);
    }
}

fn TarantoolSchemaFormatArgs(fields: const TarantoolSchemaField[:], nullable_from: i64) -> u8[>..] {
    var args: u8[>..] = [];
    S::MsgpAppendArrayHeader(args, 1);
    S::MsgpAppendArrayHeader(args, fields.len);
    for index in fields.len {
        append_tarantool_schema_field(args, fields[index], index >= nullable_from);
    }
    return args;
}

fn TarantoolSchemaMigrationFormatArgs(
    fields: const TarantoolSchemaField[:], existing: A::StringList&, existing_count: i64,
) -> u8[>..] {
    var args: u8[>..] = [];
    S::MsgpAppendArrayHeader(args, 1);
    S::MsgpAppendArrayHeader(args, fields.len);
    for index in fields.len {
        var nullable = index >= existing_count;
        if !nullable {
            nullable = A::StringListAt(existing, index * 2 + 1) != fields[index].type_name;
        }
        append_tarantool_schema_field(args, fields[index], nullable);
    }
    return args;
}

fn TarantoolSchemaFormatFunction(space_name: const u8[:]) -> u8[>..] {
    var function_name: u8[>..] = [];
    function_name.append("box.space.");
    function_name.append(space_name);
    function_name.append(":format");
    return function_name;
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

// TarantoolResponseColumnMetadata decodes one metadata map using the same
// field keys and types as Go's tarantool.ColumnMetaData. String fields borrow
// tree.source and are valid for as long as the tree's response bytes remain
// alive. Unknown keys and values with the wrong type are rejected.
fn TarantoolResponseColumnMetadata(
    tree: S::MsgpTree&, column_index: i64,
) -> TarantoolColumnMetadata, bool {
    let metadata, found = TarantoolResponseMetadata(tree);
    if !found { return TarantoolColumnMetadata { .. }, false; }
    let column, column_ok = S::MsgpTreeChild(tree, metadata, column_index);
    if !column_ok || tree.nodes[column].value.kind != S::MSGP_MAP || tree.nodes[column].value.count == 0 {
        return TarantoolColumnMetadata { .. }, false;
    }

    var result = TarantoolColumnMetadata { .. };
    var key_index = tree.nodes[column].first_child;
    for _ in tree.nodes[column].value.count {
        if key_index < 0 || key_index >= tree.nodes.len { return TarantoolColumnMetadata { .. }, false; }
        let value_index = tree.nodes[key_index].after_subtree;
        if value_index < 0 || value_index >= tree.nodes.len { return TarantoolColumnMetadata { .. }, false; }
        let key, key_ok = S::MsgpTreeAsInt(tree, key_index);
        if !key_ok { return TarantoolColumnMetadata { .. }, false; }
        if key == 0 {
            let value, value_ok = S::MsgpTreeAsString(tree, value_index);
            if !value_ok { return TarantoolColumnMetadata { .. }, false; }
            result.field_name = value;
        } else if key == 1 {
            let value, value_ok = S::MsgpTreeAsString(tree, value_index);
            if !value_ok { return TarantoolColumnMetadata { .. }, false; }
            result.field_type = value;
        } else if key == 2 {
            let value, value_ok = S::MsgpTreeAsString(tree, value_index);
            if !value_ok { return TarantoolColumnMetadata { .. }, false; }
            result.field_collation = value;
        } else if key == 3 {
            let value, value_ok = S::MsgpTreeAsBool(tree, value_index);
            if !value_ok { return TarantoolColumnMetadata { .. }, false; }
            result.field_is_nullable = value;
        } else if key == 4 {
            let value, value_ok = S::MsgpTreeAsBool(tree, value_index);
            if !value_ok { return TarantoolColumnMetadata { .. }, false; }
            result.field_is_autoincrement = value;
        } else if key == 5 {
            let value, value_ok = S::MsgpTreeAsString(tree, value_index);
            if !value_ok { return TarantoolColumnMetadata { .. }, false; }
            result.field_span = value;
        } else {
            return TarantoolColumnMetadata { .. }, false;
        }
        key_index = tree.nodes[value_index].after_subtree;
    }
    return result, true;
}

// TarantoolSQLInfo returns the IPROTO_SQL_INFO map when the response includes
// one. The map can be queried with TarantoolSQLAffectedCount and
// TarantoolSQLAutoincrementIDs.
fn TarantoolSQLInfo(tree: S::MsgpTree&) -> i64, bool {
    let info, found = S::MsgpTreeMapIntValue(tree, 0, IPROTO_SQL_INFO);
    if !found || info < 0 || info >= tree.nodes.len || tree.nodes[info].value.kind != S::MSGP_MAP {
        return 0, false;
    }
    return info, true;
}

// TarantoolSQLAffectedCount mirrors SQLInfo.AffectedCount from Go's driver.
fn TarantoolSQLAffectedCount(tree: S::MsgpTree&) -> u64, bool {
    let info, found = TarantoolSQLInfo(tree);
    if !found { return 0, false; }
    let count, count_found = S::MsgpTreeMapIntValue(tree, info, 0);
    if !count_found { return 0, false; }
    return S::MsgpTreeAsUInt(tree, count);
}

// TarantoolSQLAutoincrementIDs mirrors SQLInfo.InfoAutoincrementIds from Go's
// driver. The returned array owns its values, independent of the response tree.
fn TarantoolSQLAutoincrementIDs(tree: S::MsgpTree&) -> u64[>..], bool {
    let info, found = TarantoolSQLInfo(tree);
    if !found { return [], false; }
    let ids, ids_found = S::MsgpTreeMapIntValue(tree, info, 1);
    if !ids_found || tree.nodes[ids].value.kind != S::MSGP_ARRAY { return [], false; }
    var result: u64[>..] = [];
    for index in tree.nodes[ids].value.count {
        let id, id_ok = S::MsgpTreeChild(tree, ids, index);
        if !id_ok { return [], false; }
        let value, value_ok = S::MsgpTreeAsUInt(tree, id);
        if !value_ok { return [], false; }
        result.push(value);
    }
    return result, true;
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

fn read_response_message(socket: http::Socket, timeout_ms: i64) -> i64, i64, u8[>..], http::Error {
    let prefix, read_code = read_exact(socket, 5, timeout_ms);
    if read_code != 0 { return 0, 0, [], http::Error { call: "Tarantool response prefix", code: -read_code }; }
    if prefix[0] != 0xCE { return 0, 0, [], protocol_error("Tarantool response length marker"); }
    let length, length_ok = binary::read_u32be(prefix, 1);
    if !length_ok || length == 0 || length > 67108864 { return 0, 0, [], protocol_error("Tarantool response length"); }
    let payload, payload_code = read_exact(socket, length, timeout_ms);
    if payload_code != 0 { return 0, 0, [], http::Error { call: "Tarantool response body", code: -payload_code }; }
    let status, sync, body, valid = TarantoolResponseParts(payload);
    if !valid || sync < 0 || sync > 0xFFFFFFFF {
        return 0, 0, [], protocol_error("Tarantool MessagePack response");
    }
    return status, sync, body, no_error();
}

fn read_response(socket: http::Socket, timeout_ms: i64, expected_sync: u32) -> i64, u8[>..], http::Error {
    let status, sync, body, read_error = read_response_message(socket, timeout_ms);
    if read_error.code != 0 { return 0, [], read_error; }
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
    return error.code != 0 && (error.call != "Tarantool server" || error.code == 16385);
}

fn TarantoolDisconnect(client: Client&) {
    if client.connected { http::hangup(client.socket); }
    client.connected = false;
}

// TarantoolRequestWithAttempts retries connection setup and explicit
// ER_CONNECTION_CLOSED responses (0x4001), which say Tarantool did not execute
// the request. A transport error after send_all starts remains ambiguous and
// is never replayed. max_attempts counts total request attempts and must be
// positive.
fn TarantoolRequestWithAttempts(
    client: Client&, request_type: u64, body: const u8[:], max_attempts: i64,
) -> i64, u8[>..], http::Error {
    if max_attempts <= 0 { return 0, [], protocol_error("Tarantool request attempts"); }
    let body_end, body_ok = S::MsgpValueEnd(body, 0);
    let _, _, is_map = S::MsgpMapHeaderAt(body, 0);
    if request_type > 0x7F || !body_ok || !is_map || body_end != body.len {
        return 0, [], protocol_error("Tarantool request body");
    }
    var request_attempts = 0;
    while true {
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
        if response_error.call == "Tarantool server" && response_error.code == 16385 {
            TarantoolDisconnect(client);
            request_attempts++;
            if request_attempts < max_attempts { continue; }
            return status, response, response_error;
        }
        if TarantoolShouldDisconnect(response_error) { TarantoolDisconnect(client); }
        return status, response, response_error;
    }
    return 0, [], protocol_error("Tarantool connection retry exhausted");
}

// TarantoolRequest preserves the Go adapter's default of three total attempts.
fn TarantoolRequest(client: Client&, request_type: u64, body: const u8[:]) -> i64, u8[>..], http::Error {
    return TarantoolRequestWithAttempts(client, request_type, body, TarantoolConnectAttempts);
}

// TarantoolPipeline sends several requests in one write, then dispatches
// replies by their sync IDs, which may arrive in any order. One caller must
// own the client during the call; the callback must not issue a nested request
// on it. The callback's response bytes are valid only until it returns. Server
// errors are reported after every reply is drained; transport or protocol
// errors disconnect the client and are never retried because some requests may
// already have executed.
fn TarantoolPipeline<F: fn(u32, i64, const u8[:])>(
    client: Client&, requests: const TarantoolPipelineRequest[:],
) -> http::Error {
    if requests.len == 0 { return no_error(); }
    for request in requests {
        let body_end, body_ok = S::MsgpValueEnd(request.body, 0);
        let _, _, is_map = S::MsgpMapHeaderAt(request.body, 0);
        if request.request_type > 0x7F || !body_ok || !is_map || body_end != request.body.len {
            return protocol_error("Tarantool pipeline request body");
        }
    }
    let connect_error = TarantoolEnsureConnected(client);
    if connect_error.code != 0 { return connect_error; }
    let request_count = requests.len as! u64;
    if request_count > 0xFFFFFFFF { return protocol_error("Tarantool pipeline sync range"); }
    if client.sync > 0xFFFFFFFF - request_count {
        return protocol_error("Tarantool pipeline sync range");
    }

    let first_sync = client.sync + 1;
    var next_sync = client.sync;
    var frames: u8[>..] = [];
    for request in requests {
        if request.body.len > 67108864 - 14 {
            return protocol_error("Tarantool pipeline size");
        }
        let frame_length = request.body.len + 14;
        if frames.len > 67108864 - frame_length {
            return protocol_error("Tarantool pipeline size");
        }
        next_sync += 1;
        if !append_tarantool_frame_bytes(frames, request.request_type, next_sync as! u32, request.body) {
            return protocol_error("Tarantool pipeline frame");
        }
    }
    client.sync = next_sync;
    let send_error = http::send_all(client.socket, frames, client.timeout_ms);
    if send_error.code != 0 {
        TarantoolDisconnect(client);
        return send_error;
    }

    var seen_syncs: bool[>..] = [];
    for _ in requests { seen_syncs.push(false); }
    var first_server_error = no_error();
    var must_disconnect = false;
    for _ in requests {
        let status, sync, body, response_error = read_response_message(client.socket, client.timeout_ms);
        if response_error.code != 0 {
            TarantoolDisconnect(client);
            return response_error;
        }
        if sync < first_sync as! i64 || sync > next_sync as! i64 {
            TarantoolDisconnect(client);
            return protocol_error("Tarantool pipeline response sync");
        }
        let request_index = (sync - first_sync as! i64) as! i64;
        if seen_syncs[request_index] {
            TarantoolDisconnect(client);
            return protocol_error("Tarantool duplicate pipeline response sync");
        }
        seen_syncs[request_index] = true;
        if status != 0 {
            let server_error = http::Error { call: "Tarantool server", code: status as! i32 };
            if first_server_error.code == 0 { first_server_error = server_error; }
            if TarantoolShouldDisconnect(server_error) { must_disconnect = true; }
        }
        F(sync as! u32, status, body);
    }
    if must_disconnect { TarantoolDisconnect(client); }
    return first_server_error;
}

fn TarantoolCall(client: Client&, function_name: const u8[:], args: const u8[:]) -> i64, u8[>..], http::Error {
    let body, valid = TarantoolCallBody(function_name, args);
    if !valid { return 0, [], protocol_error("Tarantool call arguments"); }
    return TarantoolRequest(client, IPROTO_CALL, body);
}

// TarantoolCallAny accepts dynamic arguments as one caller-owned X::Any array;
// keep TarantoolCall for callers that already have encoded MessagePack.
fn TarantoolCallAny(client: Client&, function_name: const u8[:], args: X::Any&) -> i64, u8[>..], http::Error {
    let body, valid = TarantoolCallAnyBody(function_name, args);
    if !valid { return 0, [], protocol_error("Tarantool call arguments"); }
    return TarantoolRequest(client, IPROTO_CALL, body);
}

fn TarantoolExecute(client: Client&, query: const u8[:], bind_array: const u8[:]) -> i64, u8[>..], http::Error {
    let body = TarantoolSQLBodyWithBinds(query, bind_array);
    if body.len == 0 { return 0, [], protocol_error("Tarantool SQL bind array"); }
    return TarantoolRequest(client, IPROTO_EXECUTE, body);
}

fn TarantoolExecuteWithAttempts(
    client: Client&, query: const u8[:], bind_array: const u8[:], max_attempts: i64,
) -> i64, u8[>..], http::Error {
    let body = TarantoolSQLBodyWithBinds(query, bind_array);
    if body.len == 0 { return 0, [], protocol_error("Tarantool SQL bind array"); }
    return TarantoolRequestWithAttempts(client, IPROTO_EXECUTE, body, max_attempts);
}

fn TarantoolExecuteWithMaps(
    client: Client&, query: const u8[:], bind_maps: const TarantoolBindMap[:],
) -> i64, u8[>..], http::Error {
    let body, valid = TarantoolSQLBodyWithMaps(query, bind_maps);
    if !valid { return 0, [], protocol_error("Tarantool SQL bind maps"); }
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

fn TarantoolExecWithMaps(
    client: Client&, query: const u8[:], bind_maps: const TarantoolBindMap[:],
) -> i64, u8[>..], http::Error {
    return TarantoolExecuteWithMaps(client, query, bind_maps);
}

// TarantoolQuerySQLWithBinds visits array- or map-encoded rows from a SQL
// response. The tree and its byte source are borrowed for the callback only.
fn TarantoolQuerySQLWithBinds<F: fn(S::MsgpTree&, i64)>(
    client: Client&, query: const u8[:], bind_array: const u8[:],
) -> i64, http::Error {
    let _, body, query_error = TarantoolExecute(client, query, bind_array);
    if query_error.code != 0 { return 0, query_error; }
    let tree, tree_ok = TarantoolSQLResponseTree(body);
    if !tree_ok { return 0, protocol_error("Tarantool SQL response tree"); }
    let rows, rows_ok = TarantoolSQLResponseRows(tree);
    if !rows_ok { return 0, no_error(); }
    let row_count = tree.nodes[rows].child_count;
    for row_index in row_count {
        let _, row_ok = TarantoolSQLResponseRow(tree, row_index);
        if !row_ok { return row_index, protocol_error("Tarantool SQL result row"); }
        F(tree, row_index);
    }
    return row_count, no_error();
}

fn TarantoolQuerySQL<F: fn(S::MsgpTree&, i64)>(client: Client&, query: const u8[:]) -> i64, http::Error {
    return TarantoolQuerySQLWithBinds(client, query, "\x90") { tree, row_index => F(tree, row_index); };
}

fn TarantoolQuerySQLWithMaps<F: fn(S::MsgpTree&, i64)>(
    client: Client&, query: const u8[:], bind_maps: const TarantoolBindMap[:],
) -> i64, http::Error {
    let _, body, query_error = TarantoolExecuteWithMaps(client, query, bind_maps);
    if query_error.code != 0 { return 0, query_error; }
    let tree, tree_ok = TarantoolSQLResponseTree(body);
    if !tree_ok { return 0, protocol_error("Tarantool SQL response tree"); }
    let rows, rows_ok = TarantoolSQLResponseRows(tree);
    if !rows_ok { return 0, no_error(); }
    let row_count = tree.nodes[rows].child_count;
    for row_index in row_count {
        let _, row_ok = TarantoolSQLResponseRow(tree, row_index);
        if !row_ok { return row_index, protocol_error("Tarantool SQL result row"); }
        F(tree, row_index);
    }
    return row_count, no_error();
}

fn tarantool_schema_error(call: const u8[:], code: i64) -> http::Error {
    return http::Error { call: call, code: code as! i32 };
}

fn tarantool_schema_ok() -> http::Error { return no_error(); }

fn TarantoolSchemaReadFormat(body: const u8[:]) -> A::StringList, bool {
    var fields = A::NewStringList();
    let tree, tree_ok = TarantoolResponseTree(body);
    if !tree_ok { return fields, false; }
    let rows, rows_ok = TarantoolResponseRows(tree);
    if !rows_ok || tree.nodes[rows].child_count != 1 { return fields, false; }
    let format, format_ok = S::MsgpTreeChild(tree, rows, 0);
    if !format_ok || tree.nodes[format].value.kind != S::MSGP_ARRAY { return fields, false; }
    for index in tree.nodes[format].child_count {
        let field, field_ok = S::MsgpTreeChild(tree, format, index);
        if !field_ok || tree.nodes[field].value.kind != S::MSGP_MAP { return A::NewStringList(), false; }
        let name_node, name_found = S::MsgpTreeMapValue(tree, field, "name");
        let type_node, type_found = S::MsgpTreeMapValue(tree, field, "type");
        if !name_found || !type_found { return A::NewStringList(), false; }
        let name, name_ok = S::MsgpTreeAsString(tree, name_node);
        let type_name, type_ok = S::MsgpTreeAsString(tree, type_node);
        if !name_ok || !type_ok || name.len == 0 || type_name.len == 0 {
            return A::NewStringList(), false;
        }
        A::StringListPush(fields, name);
        A::StringListPush(fields, type_name);
    }
    return fields, true;
}

fn TarantoolSchemaGetFormat(client: Client&, space_name: const u8[:]) -> A::StringList, http::Error {
    let _, body, call_error = TarantoolCall(client, TarantoolSchemaFormatFunction(space_name), "\x90");
    if call_error.code != 0 { return A::NewStringList(), call_error; }
    let fields, parsed = TarantoolSchemaReadFormat(body);
    if !parsed { return A::NewStringList(), protocol_error("Tarantool schema format response"); }
    return fields, tarantool_schema_ok();
}

fn TarantoolSchemaSetFormat(
    client: Client&, space_name: const u8[:], fields: const TarantoolSchemaField[:], nullable_from: i64,
) -> http::Error {
    let args = TarantoolSchemaFormatArgs(fields, nullable_from);
    let _, _, call_error = TarantoolCall(client, TarantoolSchemaFormatFunction(space_name), args);
    return call_error;
}

fn TarantoolSchemaSetFormatArgs(client: Client&, space_name: const u8[:], args: const u8[:]) -> http::Error {
    let _, _, call_error = TarantoolCall(client, TarantoolSchemaFormatFunction(space_name), args);
    return call_error;
}

fn TarantoolSchemaCreateSpace(client: Client&, space_name: const u8[:], engine: const u8[:]) -> http::Error {
    let args = TarantoolSchemaCreateSpaceArgs(space_name, engine);
    let _, _, call_error = TarantoolCall(client, "box.schema.space.create", args);
    return call_error;
}

fn tarantool_schema_call_space_method(
    client: Client&, space_name: const u8[:], method: const u8[:],
) -> http::Error {
    if !tarantool_schema_identifier(space_name) {
        return tarantool_schema_error("Tarantool space name must be a Lua identifier", 22);
    }
    var function_name: u8[>..] = [];
    function_name.append("box.space.");
    function_name.append(space_name);
    function_name.push(':');
    function_name.append(method);
    let _, _, call_error = TarantoolCall(client, function_name, "\x90");
    return call_error;
}

fn TarantoolDropTable(client: Client&, space_name: const u8[:]) -> http::Error {
    return tarantool_schema_call_space_method(client, space_name, "drop");
}

fn TarantoolTruncateTable(client: Client&, space_name: const u8[:]) -> http::Error {
    return tarantool_schema_call_space_method(client, space_name, "truncate");
}

fn TarantoolSchemaDefault(type_name: const u8[:]) -> const u8[:], bool {
    if type_name == "unsigned" || type_name == "integer" || type_name == "double" { return "0", true; }
    if type_name == "string" { return "''", true; }
    if type_name == "boolean" { return "false", true; }
    if type_name == "array" { return "[]", true; }
    return "", false;
}

fn TarantoolQuoteIdentifier(identifier: const u8[:]) -> u8[>..] {
    var quoted: u8[>..] = [];
    quoted.push('"');
    for byte in identifier {
        if byte == '"' { quoted.append("\"\""); }
        else { quoted.push(byte); }
    }
    quoted.push('"');
    return quoted;
}

fn TarantoolSchemaMigrationDefaults(
    fields:   const TarantoolSchemaField[:],
    existing: A::StringList&, existing_count: i64,
) -> u8[>..], i64, bool {
    var assignments:      u8[>..] = [];
    var assignment_count: i64     = 0;
    var first_changed = fields.len;
    for index in fields.len {
        var changed = index >= existing_count;
        if !changed {
            changed = A::StringListAt(existing, index * 2 + 1) != fields[index].type_name;
        }
        if !changed { continue; }
        let default_value, default_ok = TarantoolSchemaDefault(fields[index].type_name);
        if !default_ok { return [], first_changed, false; }
        if assignment_count > 0 { assignments.append(", "); }
        assignments.append(TarantoolQuoteIdentifier(fields[index].name));
        assignments.append(" = ");
        assignments.append(default_value);
        assignment_count += 1;
        if first_changed == fields.len { first_changed = index; }
    }
    return assignments, first_changed, true;
}

fn TarantoolSchemaUpdateQuery(
    space_name:  const u8[:], assignments: const u8[:], id_field: const u8[:],
    lower_bound: const u8[:], upper_bound: const u8[:],
) -> u8[>..] {
    if assignments.len == 0 { return []; }
    var query: u8[>..] = [];
    query.append("UPDATE ");
    query.append(TarantoolQuoteIdentifier(space_name));
    query.append(" SET ");
    query.append(assignments);
    if id_field.len > 0 {
        query.append(" WHERE ");
        query.append(TarantoolQuoteIdentifier(id_field));
        query.append(" >= ");
        query.append(lower_bound);
        if upper_bound.len > 0 {
            query.append(" AND ");
            query.append(TarantoolQuoteIdentifier(id_field));
            query.append(" < ");
            query.append(upper_bound);
        }
    }
    return query;
}

fn TarantoolSchemaIDBoundsQuery(space_name: const u8[:], id_field: const u8[:]) -> u8[>..] {
    var query: u8[>..] = [];
    query.append("SELECT MIN(");
    query.append(TarantoolQuoteIdentifier(id_field));
    query.append("), MAX(");
    query.append(TarantoolQuoteIdentifier(id_field));
    query.append(") FROM ");
    query.append(TarantoolQuoteIdentifier(space_name));
    return query;
}

fn TarantoolSchemaReadIDBoundsUnsigned(body: const u8[:]) -> u64, u64, bool, bool {
    let tree, tree_ok = TarantoolSQLResponseTree(body);
    if !tree_ok { return 0, 0, false, false; }
    let rows, rows_ok = TarantoolSQLResponseRows(tree);
    if !rows_ok || tree.nodes[rows].child_count != 1 { return 0, 0, false, false; }
    let minimum_node, minimum_ok = TarantoolSQLResponseColumn(tree, 0, 0);
    let maximum_node, maximum_ok = TarantoolSQLResponseColumn(tree, 0, 1);
    if !minimum_ok || !maximum_ok { return 0, 0, false, false; }
    if tree.nodes[minimum_node].value.kind == S::MSGP_NIL && tree.nodes[maximum_node].value.kind == S::MSGP_NIL {
        return 0, 0, false, true;
    }
    if tree.nodes[minimum_node].value.kind == S::MSGP_NIL || tree.nodes[maximum_node].value.kind == S::MSGP_NIL {
        return 0, 0, false, false;
    }
    let minimum, minimum_value_ok = S::MsgpTreeAsUInt(tree, minimum_node);
    let maximum, maximum_value_ok = S::MsgpTreeAsUInt(tree, maximum_node);
    if !minimum_value_ok || !maximum_value_ok || minimum > maximum { return 0, 0, false, false; }
    return minimum, maximum, true, true;
}

fn TarantoolSchemaReadIDBoundsSigned(body: const u8[:]) -> i64, i64, bool, bool {
    let tree, tree_ok = TarantoolSQLResponseTree(body);
    if !tree_ok { return 0, 0, false, false; }
    let rows, rows_ok = TarantoolSQLResponseRows(tree);
    if !rows_ok || tree.nodes[rows].child_count != 1 { return 0, 0, false, false; }
    let minimum_node, minimum_ok = TarantoolSQLResponseColumn(tree, 0, 0);
    let maximum_node, maximum_ok = TarantoolSQLResponseColumn(tree, 0, 1);
    if !minimum_ok || !maximum_ok { return 0, 0, false, false; }
    if tree.nodes[minimum_node].value.kind == S::MSGP_NIL && tree.nodes[maximum_node].value.kind == S::MSGP_NIL {
        return 0, 0, false, true;
    }
    if tree.nodes[minimum_node].value.kind == S::MSGP_NIL || tree.nodes[maximum_node].value.kind == S::MSGP_NIL {
        return 0, 0, false, false;
    }
    let minimum, minimum_value_ok = S::MsgpTreeAsInt(tree, minimum_node);
    let maximum, maximum_value_ok = S::MsgpTreeAsInt(tree, maximum_node);
    if !minimum_value_ok || !maximum_value_ok || minimum > maximum { return 0, 0, false, false; }
    return minimum, maximum, true, true;
}

fn TarantoolSchemaExecuteUpdate(
    client:   Client&, space_name: const u8[:], assignments: const u8[:],
    id_field: const u8[:], lower_bound: const u8[:], upper_bound: const u8[:],
) -> http::Error {
    let query = TarantoolSchemaUpdateQuery(space_name, assignments, id_field, lower_bound, upper_bound);
    let _, _, update_error = TarantoolExec(client, query);
    return update_error;
}

fn TarantoolMigrationBackfillEmit(progress: TarantoolMigrationBackfillProgress) {
    while !qput(progress) {}
}

thread_fn TarantoolMigrationBackfillWorker(config: TarantoolMigrationWorkerConfig) {
    var host:        u8[>..] = [];
    var username:    u8[>..] = [];
    var password:    u8[>..] = [];
    var space_name:  u8[>..] = [];
    var assignments: u8[>..] = [];
    var id_field:    u8[>..] = [];
    for index in config.host_len { host.push(config.host[index]); }
    for index in config.username_len { username.push(config.username[index]); }
    for index in config.password_len { password.push(config.password[index]); }
    for index in config.space_name_len { space_name.push(config.space_name[index]); }
    for index in config.assignments_len { assignments.push(config.assignments[index]); }
    for index in config.id_field_len { id_field.push(config.id_field[index]); }

    var client = Client { .. };
    let connect_error = TarantoolConnect(client, host, config.port, username, password, config.timeout_ms);
    var first_error: i64 = connect_error.code;
    loop {
        let job = qget<TarantoolMigrationBackfillJob>();
        if job.stop {
            TarantoolDisconnect(client);
            TarantoolMigrationBackfillEmit(TarantoolMigrationBackfillProgress { finished: true, error_code: first_error });
            break;
        }
        if first_error == 0 {
            var lower_text: u8[>..] = [];
            var upper_text: u8[>..] = [];
            if job.signed_id {
                format_int(lower_text, job.lower_signed);
                if job.has_upper { format_int(upper_text, job.upper_signed); }
            } else {
                format_uint(lower_text, job.lower_unsigned);
                if job.has_upper { format_uint(upper_text, job.upper_unsigned); }
            }
            let update_error = TarantoolSchemaExecuteUpdate(
                client, space_name, assignments, id_field, lower_text, upper_text,
            );
            if update_error.code != 0 { first_error = update_error.code; }
        }
        TarantoolMigrationBackfillEmit(TarantoolMigrationBackfillProgress { finished: false, error_code: first_error });
    }
}

fn TarantoolMigrationBackfillQueueJob(
    job: TarantoolMigrationBackfillJob, first_error: i64&, finished_workers: i64&,
) {
    while !qput(job) {
        let progress = qget<TarantoolMigrationBackfillProgress>();
        if first_error == 0 && progress.error_code != 0 { first_error = progress.error_code; }
        if progress.finished { finished_workers += 1; }
    }
}

fn TarantoolSchemaBackfillParallel(
    client:           Client&, space_name: const u8[:], assignments: const u8[:], id_field: const u8[:],
    minimum_unsigned: u64, maximum_unsigned: u64, minimum_signed: i64, maximum_signed: i64,
    signed_id:        bool,
) -> http::Error, bool {
    var span: u64 = 0;
    if signed_id {
        if minimum_signed < 0 && maximum_signed >= 0 {
            span = (maximum_signed as! u64) + ((-(minimum_signed + 1)) as! u64) + 1;
        } else {
            span = (maximum_signed - minimum_signed) as! u64;
        }
    } else {
        span = maximum_unsigned - minimum_unsigned;
    }
    let job_count = span / TarantoolMigrationBatchSize + 1;
    if job_count < 2 { return no_error(), false; }

    var config = default<TarantoolMigrationWorkerConfig>();
    if client.host.len > config.host.len || client.username.len > config.username.len ||
        client.password.len > config.password.len || space_name.len > config.space_name.len ||
        assignments.len > config.assignments.len || id_field.len > config.id_field.len {
        return no_error(), false;
    }
    for index in client.host.len { config.host[index] = client.host[index]; }
    for index in client.username.len { config.username[index] = client.username[index]; }
    for index in client.password.len { config.password[index] = client.password[index]; }
    for index in space_name.len { config.space_name[index] = space_name[index]; }
    for index in assignments.len { config.assignments[index] = assignments[index]; }
    for index in id_field.len { config.id_field[index] = id_field[index]; }
    config.host_len = client.host.len;
    config.username_len = client.username.len;
    config.password_len = client.password.len;
    config.space_name_len = space_name.len;
    config.assignments_len = assignments.len;
    config.id_field_len = id_field.len;
    config.port = client.port;
    config.timeout_ms = client.timeout_ms;

    var worker_count = TarantoolMigrationWorkerCount;
    if job_count < worker_count as! u64 { worker_count = job_count as! i64; }
    qlimit<TarantoolMigrationBackfillJob>(TarantoolMigrationQueueSize);
    qlimit<TarantoolMigrationBackfillProgress>(TarantoolMigrationQueueSize);
    var workers: i64[>..] = [];
    for _ in worker_count { workers.push(thread_spawn(TarantoolMigrationBackfillWorker, config)); }

    var first_error:      i64 = 0;
    var finished_workers: i64 = 0;
    if signed_id {
        let batch_size = TarantoolMigrationBatchSize as! i64;
        var start = minimum_signed;
        while true {
            var job = TarantoolMigrationBackfillJob { signed_id: true, lower_signed: start };
            if start > 0x7FFFFFFFFFFFFFFF - batch_size {
                TarantoolMigrationBackfillQueueJob(job, first_error, finished_workers);
                break;
            }
            let end = start + batch_size;
            if end > maximum_signed {
                TarantoolMigrationBackfillQueueJob(job, first_error, finished_workers);
                break;
            }
            job.has_upper = true;
            job.upper_signed = end;
            TarantoolMigrationBackfillQueueJob(job, first_error, finished_workers);
            start = end;
        }
    } else {
        var start = minimum_unsigned;
        while true {
            var job = TarantoolMigrationBackfillJob { lower_unsigned: start };
            if maximum_unsigned - start < TarantoolMigrationBatchSize {
                TarantoolMigrationBackfillQueueJob(job, first_error, finished_workers);
                break;
            }
            let end = start + TarantoolMigrationBatchSize;
            job.has_upper = true;
            job.upper_unsigned = end;
            TarantoolMigrationBackfillQueueJob(job, first_error, finished_workers);
            start = end;
        }
    }

    for _ in worker_count {
        TarantoolMigrationBackfillQueueJob(
            TarantoolMigrationBackfillJob { stop: true }, first_error, finished_workers,
        );
    }
    while finished_workers < worker_count {
        let progress = qget<TarantoolMigrationBackfillProgress>();
        if first_error == 0 && progress.error_code != 0 { first_error = progress.error_code; }
        if progress.finished { finished_workers += 1; }
    }
    for worker in workers { thread_wait(worker); }
    if first_error != 0 {
        return http::Error { call: "Tarantool migration backfill worker", code: first_error }, true;
    }
    return no_error(), true;
}

fn TarantoolSchemaBackfillUnsigned(
    client:  Client&, space_name: const u8[:], assignments: const u8[:], id_field: const u8[:],
    minimum: u64, maximum: u64,
) -> http::Error {
    let parallel_error, parallel_handled = TarantoolSchemaBackfillParallel(
        client, space_name, assignments, id_field, minimum, maximum, 0, 0, false,
    );
    if parallel_handled { return parallel_error; }
    var start = minimum;
    while true {
        var lower_text: u8[>..] = [];
        format_uint(lower_text, start);
        if maximum - start < TarantoolMigrationBatchSize {
            return TarantoolSchemaExecuteUpdate(client, space_name, assignments, id_field, lower_text, "");
        }
        let end = start + TarantoolMigrationBatchSize;
        var upper_text: u8[>..] = [];
        format_uint(upper_text, end);
        let update_error = TarantoolSchemaExecuteUpdate(client, space_name, assignments, id_field, lower_text, upper_text);
        if update_error.code != 0 { return update_error; }
        start = end;
    }
    return tarantool_schema_ok();
}

fn TarantoolSchemaBackfillSigned(
    client:  Client&, space_name: const u8[:], assignments: const u8[:], id_field: const u8[:],
    minimum: i64, maximum: i64,
) -> http::Error {
    let parallel_error, parallel_handled = TarantoolSchemaBackfillParallel(
        client, space_name, assignments, id_field, 0, 0, minimum, maximum, true,
    );
    if parallel_handled { return parallel_error; }
    let batch_size = TarantoolMigrationBatchSize as! i64;
    var start = minimum;
    while true {
        var lower_text: u8[>..] = [];
        format_int(lower_text, start);
        if start > 0x7FFFFFFFFFFFFFFF - batch_size {
            return TarantoolSchemaExecuteUpdate(client, space_name, assignments, id_field, lower_text, "");
        }
        let end = start + batch_size;
        if end > maximum {
            return TarantoolSchemaExecuteUpdate(client, space_name, assignments, id_field, lower_text, "");
        }
        var upper_text: u8[>..] = [];
        format_int(upper_text, end);
        let update_error = TarantoolSchemaExecuteUpdate(client, space_name, assignments, id_field, lower_text, upper_text);
        if update_error.code != 0 { return update_error; }
        start = end;
    }
    return tarantool_schema_ok();
}

fn TarantoolSchemaBackfill(
    client:   Client&, space_name: const u8[:], fields: const TarantoolSchemaField[:],
    existing: A::StringList&, existing_count: i64, assignments: const u8[:],
) -> http::Error {
    var id_field: u8[>..] = [];
    var id_type:  u8[>..] = [];
    var id_index: i64     = -1;
    for index in fields.len {
        if fields[index].name == "id" {
            id_field.append(fields[index].name);
            id_type.append(fields[index].type_name);
            id_index = index;
            break;
        }
    }
    if id_field.len == 0 || (id_type != "unsigned" && id_type != "integer") {
        return TarantoolSchemaExecuteUpdate(client, space_name, assignments, "", "", "");
    }
    if id_index >= existing_count {
        return TarantoolSchemaExecuteUpdate(client, space_name, assignments, "", "", "");
    }
    if A::StringListAt(existing, id_index * 2) != id_field ||
        A::StringListAt(existing, id_index * 2 + 1) != id_type {
        return TarantoolSchemaExecuteUpdate(client, space_name, assignments, "", "", "");
    }
    let bounds_query = TarantoolSchemaIDBoundsQuery(space_name, id_field);
    let _, bounds_body, bounds_error = TarantoolExec(client, bounds_query);
    if bounds_error.code != 0 { return bounds_error; }
    if id_type == "unsigned" {
        let minimum, maximum, has_rows, bounds_ok = TarantoolSchemaReadIDBoundsUnsigned(bounds_body);
        if !bounds_ok { return protocol_error("Tarantool ID range response"); }
        if !has_rows { return tarantool_schema_ok(); }
        return TarantoolSchemaBackfillUnsigned(client, space_name, assignments, id_field, minimum, maximum);
    }
    let minimum, maximum, has_rows, bounds_ok = TarantoolSchemaReadIDBoundsSigned(bounds_body);
    if !bounds_ok { return protocol_error("Tarantool ID range response"); }
    if !has_rows { return tarantool_schema_ok(); }
    return TarantoolSchemaBackfillSigned(client, space_name, assignments, id_field, minimum, maximum);
}

fn tarantool_schema_field_exists(fields: const TarantoolSchemaField[:], name: const u8[:]) -> bool {
    for field in fields {
        if field.name == name { return true; }
    }
    return false;
}

fn tarantool_schema_validate_index_fields(props: TarantoolTableProp) -> http::Error {
    if props.auto_increment_id && (props.fields.len == 0 || props.fields[0].name != "id" || props.fields[0].type_name != "unsigned") {
        return tarantool_schema_error("Tarantool auto-increment requires unsigned id as the first field", 22);
    }
    if props.spatial.len > 0 && props.engine != "memtx" {
        return tarantool_schema_error("Tarantool spatial indexes require memtx", 22);
    }
    let unique1_is_id = props.auto_increment_id && props.unique1 == "id";
    let unique2_is_id = props.auto_increment_id && props.unique2 == "id";
    let unique3_is_id = props.auto_increment_id && props.unique3 == "id";
    if props.unique1.len > 0 && !unique1_is_id && props.unique1 == props.unique2 ||
        props.unique1.len > 0 && !unique1_is_id && props.unique1 == props.unique3 ||
        props.unique2.len > 0 && !unique2_is_id && props.unique2 == props.unique3 {
        return tarantool_schema_error("Tarantool unique indexes must have distinct fields", 22);
    }
    if props.unique1.len > 0 && !tarantool_schema_field_exists(props.fields, props.unique1) ||
        props.unique2.len > 0 && !tarantool_schema_field_exists(props.fields, props.unique2) ||
        props.unique3.len > 0 && !tarantool_schema_field_exists(props.fields, props.unique3) ||
        props.spatial.len > 0 && !tarantool_schema_field_exists(props.fields, props.spatial) {
        return tarantool_schema_error("Tarantool index references an unknown field", 22);
    }
    for field_name in props.uniques {
        if !tarantool_schema_field_exists(props.fields, field_name) {
            return tarantool_schema_error("Tarantool compound index references an unknown field", 22);
        }
    }
    for field_name in props.indexes {
        if !tarantool_schema_field_exists(props.fields, field_name) {
            return tarantool_schema_error("Tarantool index references an unknown field", 22);
        }
    }
    return tarantool_schema_ok();
}

fn tarantool_schema_identifier(value: const u8[:]) -> bool {
    if value.len == 0 { return false; }
    for index in value.len {
        let byte = value[index];
        let is_letter = byte >= 'A' && byte <= 'Z' || byte >= 'a' && byte <= 'z';
        if index == 0 {
            if !is_letter && byte != '_' { return false; }
        } else if !is_letter && (byte < '0' || byte > '9') && byte != '_' {
            return false;
        }
    }
    return true;
}

fn append_tarantool_plan_u32(out: u8[>..]&, value: i64) {
    out.push(((value >> 24) & 0xFF) as! u8);
    out.push(((value >> 16) & 0xFF) as! u8);
    out.push(((value >> 8) & 0xFF) as! u8);
    out.push((value & 0xFF) as! u8);
}

fn read_tarantool_index_plan(data: const u8[:], offset: i64) -> TarantoolSchemaIndexPlan, i64, bool {
    if offset < 0 || offset + 4 > data.len { return TarantoolSchemaIndexPlan { .. }, offset, false; }
    let name_len = (((data[offset] as i64) << 24) | ((data[offset + 1] as i64) << 16) |
        ((data[offset + 2] as i64) << 8) | data[offset + 3]);
    let name_start = offset + 4;
    let create_len_offset = name_start + name_len;
    if name_len <= 0 || create_len_offset + 4 > data.len { return TarantoolSchemaIndexPlan { .. }, offset, false; }
    let create_len = (((data[create_len_offset] as i64) << 24) | ((data[create_len_offset + 1] as i64) << 16) |
        ((data[create_len_offset + 2] as i64) << 8) | data[create_len_offset + 3]);
    let create_start = create_len_offset + 4;
    let alter_len_offset = create_start + create_len;
    if create_len <= 0 || alter_len_offset + 4 > data.len { return TarantoolSchemaIndexPlan { .. }, offset, false; }
    let alter_len = (((data[alter_len_offset] as i64) << 24) | ((data[alter_len_offset + 1] as i64) << 16) |
        ((data[alter_len_offset + 2] as i64) << 8) | data[alter_len_offset + 3]);
    let alter_start = alter_len_offset + 4;
    let next_offset = alter_start + alter_len;
    if alter_len <= 0 || next_offset > data.len { return TarantoolSchemaIndexPlan { .. }, offset, false; }
    return TarantoolSchemaIndexPlan {
        name_start:   name_start, name_len: name_len,
        create_start: create_start, create_len: create_len,
        alter_start:  alter_start, alter_len: alter_len,
    }, next_offset, true;
}

fn tarantool_index_plan_name(data: const u8[:], plan: TarantoolSchemaIndexPlan) -> const u8[:] {
    return data[plan.name_start..plan.name_start + plan.name_len];
}

fn tarantool_index_plan_create_args(data: const u8[:], plan: TarantoolSchemaIndexPlan) -> const u8[:] {
    return data[plan.create_start..plan.create_start + plan.create_len];
}

fn tarantool_index_plan_alter_args(data: const u8[:], plan: TarantoolSchemaIndexPlan) -> const u8[:] {
    return data[plan.alter_start..plan.alter_start + plan.alter_len];
}

fn append_tarantool_index_plan(
    plans: u8[>..]&, definition: TarantoolSchemaIndexSpec, space_name: const u8[:],
) -> bool {
    if !tarantool_schema_identifier(definition.name) { return false; }
    var offset: i64 = 0;
    while offset < plans.len {
        let existing, next_offset, valid = read_tarantool_index_plan(plans, offset);
        if !valid || tarantool_index_plan_name(plans, existing) == definition.name { return false; }
        offset = next_offset;
    }
    let create_args = tarantool_schema_index_spec_args(definition, space_name, true, false);
    let alter_args = tarantool_schema_index_spec_args(definition, space_name, false, false);
    append_tarantool_plan_u32(plans, definition.name.len);
    plans.append(definition.name);
    append_tarantool_plan_u32(plans, create_args.len);
    plans.append(create_args);
    append_tarantool_plan_u32(plans, alter_args.len);
    plans.append(alter_args);
    return true;
}

fn tarantool_schema_index_specs(
    props: TarantoolTableProp, space_name: const u8[:],
) -> u8[>..], bool {
    var plans: u8[>..] = [];
    if props.auto_increment_id {
        if !append_tarantool_index_plan(plans, TarantoolSchemaIndexSpec {
            name: "id", part: "id", unique: true, auto_increment_id: true,
        }, space_name) { return plans, false; }
    }
    if props.unique1.len > 0 && !(props.auto_increment_id && props.unique1 == "id") {
        if !append_tarantool_index_plan(plans, TarantoolSchemaIndexSpec {
            name: props.unique1, part: props.unique1, unique: true,
        }, space_name) { return plans, false; }
    }
    if props.unique2.len > 0 && !(props.auto_increment_id && props.unique2 == "id") {
        if !append_tarantool_index_plan(plans, TarantoolSchemaIndexSpec {
            name: props.unique2, part: props.unique2, unique: true,
        }, space_name) { return plans, false; }
    }
    if props.unique3.len > 0 && !(props.auto_increment_id && props.unique3 == "id") {
        if !append_tarantool_index_plan(plans, TarantoolSchemaIndexSpec {
            name: props.unique3, part: props.unique3, unique: true,
        }, space_name) { return plans, false; }
    }
    if props.uniques.len > 1 {
        let index_name = A::StrJoin(props.uniques, "__");
        if !append_tarantool_index_plan(plans, TarantoolSchemaIndexSpec {
            name: index_name, parts: props.uniques, unique: true,
        }, space_name) { return plans, false; }
    }
    if props.spatial.len > 0 {
        if !append_tarantool_index_plan(plans, TarantoolSchemaIndexSpec {
            name: props.spatial, part: props.spatial, index_type: "RTREE",
        }, space_name) { return plans, false; }
    }
    for field_name in props.indexes {
        if !append_tarantool_index_plan(plans, TarantoolSchemaIndexSpec {
            name: field_name, part: field_name,
        }, space_name) { return plans, false; }
    }
    return plans, true;
}

fn tarantool_schema_index_plan_equal(
    left_data:  const u8[:], left: TarantoolSchemaIndexPlan,
    right_data: const u8[:], right: TarantoolSchemaIndexPlan,
) -> bool {
    return tarantool_index_plan_name(left_data, left) == tarantool_index_plan_name(right_data, right) &&
        tarantool_index_plan_create_args(left_data, left) == tarantool_index_plan_create_args(right_data, right);
}

fn tarantool_schema_find_index_plan(
    plans: const u8[:], index_name: const u8[:],
) -> TarantoolSchemaIndexPlan, bool {
    var offset: i64 = 0;
    while offset < plans.len {
        let plan, next_offset, valid = read_tarantool_index_plan(plans, offset);
        if !valid { return TarantoolSchemaIndexPlan { .. }, false; }
        if tarantool_index_plan_name(plans, plan) == index_name { return plan, true; }
        offset = next_offset;
    }
    return TarantoolSchemaIndexPlan { .. }, false;
}

fn tarantool_schema_primary_index_name(props: TarantoolTableProp) -> u8[>..] {
    var name: u8[>..] = [];
    if props.auto_increment_id { name.append("id"); return name; }
    if props.unique1.len > 0 { name.append(props.unique1); return name; }
    if props.unique2.len > 0 { name.append(props.unique2); return name; }
    if props.unique3.len > 0 { name.append(props.unique3); return name; }
    if props.uniques.len > 1 { name.append(A::StrJoin(props.uniques, "__")); return name; }
    if props.spatial.len > 0 { name.append(props.spatial); return name; }
    if props.indexes.len > 0 { name.append(props.indexes[0]); return name; }
    return name;
}

fn tarantool_schema_fields_equal(
    left: const TarantoolSchemaField[:], right: const TarantoolSchemaField[:],
) -> bool {
    if left.len != right.len { return false; }
    for index in left.len {
        if left[index].name != right[index].name || left[index].type_name != right[index].type_name {
            return false;
        }
    }
    return true;
}

fn TarantoolValidateIndexReconcile(
    previous: TarantoolTableProp, desired: TarantoolTableProp,
) -> http::Error {
    let previous_error = tarantool_schema_validate_index_fields(previous);
    if previous_error.code != 0 { return previous_error; }
    let desired_error = tarantool_schema_validate_index_fields(desired);
    if desired_error.code != 0 { return desired_error; }
    if !tarantool_schema_fields_equal(previous.fields, desired.fields) {
        return tarantool_schema_error("Tarantool index reconciliation requires unchanged fields", 22);
    }
    let previous_engine = if previous.engine.len == 0 { "vinyl" } else { previous.engine };
    let desired_engine = if desired.engine.len == 0 { "vinyl" } else { desired.engine };
    if previous_engine != desired_engine {
        return tarantool_schema_error("Tarantool index reconciliation requires an unchanged engine", 22);
    }
    let previous_plans, previous_plans_ok = tarantool_schema_index_specs(previous, "gotro_validation");
    let desired_plans, desired_plans_ok = tarantool_schema_index_specs(desired, "gotro_validation");
    if !previous_plans_ok || !desired_plans_ok {
        return tarantool_schema_error("Tarantool index names must be unique Lua identifiers", 22);
    }
    let previous_primary = tarantool_schema_primary_index_name(previous);
    let desired_primary = tarantool_schema_primary_index_name(desired);
    if previous_primary != desired_primary {
        return tarantool_schema_error("Tarantool primary index changes require a manual migration", 22);
    }
    if previous_primary.len > 0 {
        let previous_primary_plan, previous_primary_found = tarantool_schema_find_index_plan(previous_plans, previous_primary);
        let desired_primary_plan, desired_primary_found = tarantool_schema_find_index_plan(desired_plans, desired_primary);
        if !previous_primary_found || !desired_primary_found ||
            !tarantool_schema_index_plan_equal(previous_plans, previous_primary_plan, desired_plans, desired_primary_plan) {
            return tarantool_schema_error("Tarantool primary index changes require a manual migration", 22);
        }
    }
    return tarantool_schema_ok();
}

fn TarantoolReconcileIndexes(
    client: Client&, space_name: const u8[:], previous: TarantoolTableProp, desired: TarantoolTableProp,
) -> http::Error {
    if !tarantool_schema_identifier(space_name) {
        return tarantool_schema_error("Tarantool space name must be a Lua identifier", 22);
    }
    let validation_error = TarantoolValidateIndexReconcile(previous, desired);
    if validation_error.code != 0 { return validation_error; }
    let previous_plans, _ = tarantool_schema_index_specs(previous, space_name);
    let desired_plans, _ = tarantool_schema_index_specs(desired, space_name);
    var desired_offset: i64 = 0;
    while desired_offset < desired_plans.len {
        let desired_plan, next_desired_offset, desired_plan_ok = read_tarantool_index_plan(desired_plans, desired_offset);
        if !desired_plan_ok { return protocol_error("Tarantool desired index plan"); }
        let desired_name = tarantool_index_plan_name(desired_plans, desired_plan);
        let previous_plan, previous_found = tarantool_schema_find_index_plan(previous_plans, desired_name);
        if !previous_found {
            let _, _, create_error = TarantoolCall(
                client, TarantoolSchemaIndexFunction(space_name),
                tarantool_index_plan_create_args(desired_plans, desired_plan),
            );
            if create_error.code != 0 { return create_error; }
        } else if !tarantool_schema_index_plan_equal(previous_plans, previous_plan, desired_plans, desired_plan) {
            let alter_function = tarantool_schema_index_object_function(space_name, desired_name, "alter");
            let _, _, alter_error = TarantoolCall(
                client, alter_function, tarantool_index_plan_alter_args(desired_plans, desired_plan),
            );
            if alter_error.code == TarantoolNoSuchIndexStatus || alter_error.code == TarantoolNoSuchProcedureStatus {
                let _, _, create_error = TarantoolCall(
                    client, TarantoolSchemaIndexFunction(space_name),
                    tarantool_index_plan_create_args(desired_plans, desired_plan),
                );
                if create_error.code != 0 { return create_error; }
            } else if alter_error.code != 0 {
                return alter_error;
            }
        }
        desired_offset = next_desired_offset;
    }
    var previous_offset: i64 = 0;
    while previous_offset < previous_plans.len {
        let previous_plan, next_previous_offset, previous_plan_ok = read_tarantool_index_plan(previous_plans, previous_offset);
        if !previous_plan_ok { return protocol_error("Tarantool previous index plan"); }
        let previous_name = tarantool_index_plan_name(previous_plans, previous_plan);
        let _, desired_found = tarantool_schema_find_index_plan(desired_plans, previous_name);
        if !desired_found {
            let drop_error = tarantool_schema_drop_index(client, space_name, previous_name);
            if drop_error.code != 0 { return drop_error; }
        }
        previous_offset = next_previous_offset;
    }
    return tarantool_schema_ok();
}

fn tarantool_schema_create_indexes_with_hooks<Hook: fn(u8, const u8[:], Client&)>(
    client: Client&, space_name: const u8[:], props: TarantoolTableProp,
) -> http::Error {
    if props.auto_increment_id {
        var sequence_name: u8[>..] = [];
        sequence_name.append(space_name);
        sequence_name.append("_id");
        let sequence_error = TarantoolSchemaCreateSequence(client, sequence_name);
        if sequence_error.code != 0 { return sequence_error; }
        const id_part: const u8[:][1] = ["id"];
        let index_error = TarantoolSchemaCreateIndex(client, space_name, "id", id_part, true, sequence_name, "");
        if index_error.code != 0 { return index_error; }
    }
    Hook(TarantoolHookBeforeUnique1, space_name, client);
    if props.unique1.len > 0 && !(props.auto_increment_id && props.unique1 == "id") {
        const parts: const u8[:][1] = [props.unique1];
        let index_error = TarantoolSchemaCreateIndex(client, space_name, props.unique1, parts, true, "", "");
        if index_error.code != 0 { return index_error; }
    }
    Hook(TarantoolHookBeforeUnique2, space_name, client);
    if props.unique2.len > 0 && !(props.auto_increment_id && props.unique2 == "id") {
        const parts: const u8[:][1] = [props.unique2];
        let index_error = TarantoolSchemaCreateIndex(client, space_name, props.unique2, parts, true, "", "");
        if index_error.code != 0 { return index_error; }
    }
    Hook(TarantoolHookBeforeUnique3, space_name, client);
    if props.unique3.len > 0 && !(props.auto_increment_id && props.unique3 == "id") {
        const parts: const u8[:][1] = [props.unique3];
        let index_error = TarantoolSchemaCreateIndex(client, space_name, props.unique3, parts, true, "", "");
        if index_error.code != 0 { return index_error; }
    }
    Hook(TarantoolHookBeforeUniques, space_name, client);
    if props.uniques.len > 1 {
        let index_name = A::StrJoin(props.uniques, "__");
        let index_error = TarantoolSchemaCreateIndex(client, space_name, index_name, props.uniques, true, "", "");
        if index_error.code != 0 { return index_error; }
    }
    Hook(TarantoolHookBeforeSpatial, space_name, client);
    if props.spatial.len > 0 {
        const parts: const u8[:][1] = [props.spatial];
        let index_error = TarantoolSchemaCreateIndex(client, space_name, props.spatial, parts, false, "", "RTREE");
        if index_error.code != 0 { return index_error; }
    }
    for field_name in props.indexes {
        const parts: const u8[:][1] = [field_name];
        let index_error = TarantoolSchemaCreateIndex(client, space_name, field_name, parts, false, "", "");
        if index_error.code != 0 { return index_error; }
    }
    return tarantool_schema_ok();
}

fn TarantoolUpsertTableWithHooks<Hook: fn(u8, const u8[:], Client&)>(
    client: Client&, space_name: const u8[:], props: TarantoolTableProp,
) -> http::Error {
    let validation_error = tarantool_schema_validate_index_fields(props);
    if validation_error.code != 0 { return validation_error; }
    let engine = if props.engine.len == 0 { "vinyl" } else { props.engine };
    let create_error = TarantoolSchemaCreateSpace(client, space_name, engine);
    if create_error.code != 0 { return create_error; }
    Hook(TarantoolHookBeforeReformat, space_name, client);
    let existing, schema_error = TarantoolSchemaGetFormat(client, space_name);
    if schema_error.code != 0 { return schema_error; }
    let existing_count = A::StringListLen(existing) / 2;
    if existing_count == 0 {
        let format_error = TarantoolSchemaSetFormat(client, space_name, props.fields, props.fields.len);
        if format_error.code != 0 { return format_error; }
    } else {
        let assignments, _, update_ok = TarantoolSchemaMigrationDefaults(props.fields, existing, existing_count);
        if !update_ok { return tarantool_schema_error("Tarantool schema field default is unsupported", 22); }
        if assignments.len > 0 {
            let nullable_args = TarantoolSchemaMigrationFormatArgs(props.fields, existing, existing_count);
            let nullable_error = TarantoolSchemaSetFormatArgs(client, space_name, nullable_args);
            if nullable_error.code != 0 { return nullable_error; }
            let update_error = TarantoolSchemaBackfill(client, space_name, props.fields, existing, existing_count, assignments);
            if update_error.code != 0 { return update_error; }
        }
        let final_format_error = TarantoolSchemaSetFormat(client, space_name, props.fields, props.fields.len);
        if final_format_error.code != 0 { return final_format_error; }
    }
    return tarantool_schema_create_indexes_with_hooks(client, space_name, props) { stage, name, hook_client =>
        Hook(stage, name, hook_client);
    };
}

fn TarantoolUpsertTable(client: Client&, space_name: const u8[:], props: TarantoolTableProp) -> http::Error {
    return TarantoolUpsertTableWithHooks(client, space_name, props) { _stage, _name, _hook_client => };
}

fn TarantoolMigrateTablesWithHooks<Hook: fn(u8, const u8[:], Client&)>(
    client: Client&, tables: const TarantoolTableMigration[:],
) -> http::Error {
    for table in tables {
        let migration_error = TarantoolUpsertTableWithHooks(client, table.name, table.props) { stage, name, hook_client =>
            Hook(stage, name, hook_client);
        };
        if migration_error.code != 0 { return migration_error; }
    }
    return tarantool_schema_ok();
}

fn TarantoolMigrateTables(client: Client&, tables: const TarantoolTableMigration[:]) -> http::Error {
    return TarantoolMigrateTablesWithHooks(client, tables) { _stage, _name, _hook_client => };
}

fn TarantoolCheckTable(client: Client&, space_name: const u8[:], props: TarantoolTableProp) -> http::Error {
    let existing, schema_error = TarantoolSchemaGetFormat(client, space_name);
    if schema_error.code != 0 { return schema_error; }
    let existing_count = A::StringListLen(existing) / 2;
    for field in props.fields {
        var found = false;
        for index in existing_count {
            if A::StringListAt(existing, index * 2) == field.name {
                found = true;
                if A::StringListAt(existing, index * 2 + 1) != field.type_name {
                    return tarantool_schema_error("Tarantool schema field type mismatch", 22);
                }
                break;
            }
        }
        if !found { return tarantool_schema_error("Tarantool schema field missing", 22); }
    }
    return tarantool_schema_ok();
}

fn TarantoolCheckTables(client: Client&, tables: const TarantoolTableMigration[:]) -> http::Error {
    for table in tables {
        let check_error = TarantoolCheckTable(client, table.name, table.props);
        if check_error.code != 0 { return check_error; }
    }
    return tarantool_schema_ok();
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
