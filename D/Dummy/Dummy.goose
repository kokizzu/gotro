import std;
import json;
import os;
import X from "../../X";

namespace Dummy;

const ValueKindMissing: u8 = 0;
const ValueKindString:  u8 = 1;
const ValueKindInt:     u8 = 2;
const ValueKindFloat:   u8 = 3;
const ValueKindBool:    u8 = 4;
const ValueKindJson:    u8 = 5;
const ValueKindAny:     u8 = 6;
const ValueKindMSX:     u8 = 7;

// Value stores typed session values and owned MessagePack bytes for X::Any.
// JSON is validated and preserved as its original text. The text field is last
// so a Value remains a legal owner of a resizable byte array in Goose.
struct Value {
    kind:    u8      = ValueKindMissing,
    integer: i64     = 0,
    float:   f64     = 0.0,
    boolean: bool    = false,
    text:    u8[>..] = [],
}

// Session is caller-owned and single-threaded. Flat byte arenas keep string
// keys and values without storing references into resizable arrays.
root struct Session {
    key_bytes:        u8[>..]   = [],
    key_offsets:      i64[>..]  = [],
    key_lengths:      i64[>..]  = [],
    value_bytes:      u8[>..]   = [],
    value_offsets:    i64[>..]  = [],
    value_lengths:    i64[>..]  = [],
    kinds:            u8[>..]   = [],
    integers:         i64[>..]  = [],
    floats:           f64[>..]  = [],
    booleans:         bool[>..] = [],
    expires_at:       i64[>..]  = [],
    has_expiry:       bool[>..] = [],
    live_key_bytes:   i64       = 0,
    live_value_bytes: i64       = 0,
}

fn String(value: const u8[:]) -> Value {
    return Value { kind: ValueKindString, text: str(value) };
}

fn Int(value: i64) -> Value {
    return Value { kind: ValueKindInt, integer: value };
}

fn Float(value: f64) -> Value {
    return Value { kind: ValueKindFloat, float: value };
}

fn Bool(value: bool) -> Value {
    return Value { kind: ValueKindBool, boolean: value };
}

fn AnyValue(value: X::Any&) -> Value {
    return Value { kind: ValueKindAny, text: X::AnyMessagePack(value) };
}

fn dummy_msx_valid(value: X::Any&) -> bool {
    if !X::AnyIsValid(value) { return false; }
    if X::AnyKind(value) == X::AnyKindNil { return true; }
    if X::AnyKind(value) != X::AnyKindMap { return false; }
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

fn dummy_msx_payload_valid(payload: const u8[:]) -> bool {
    if payload.len == 0 { return true; }
    let value, valid = X::AnyFromMsgp(payload);
    return valid && dummy_msx_valid(value);
}

fn Json(value: const u8[:]) -> Value, bool {
    var nodes:   json::Node[>..] = [];
    var decoded: u8[>..]         = [];
    let parsed, parse_error = json::parse(value, nodes, decoded);
    if !parsed || parse_error.len > 0 { return Value { .. }, false; }
    return Value { kind: ValueKindJson, text: str(value) }, true;
}

fn Product(session: Session&) -> const u8[:] {
    return "Du";
}

// Product has no session dependency and matches Go DummySession.Product.
fn Product() -> const u8[:] {
    return "Du";
}

fn epoch() -> i64 {
    return time_ns() / 1000000000;
}

fn key_equals(session: Session&, index: i64, key: const u8[:]) -> bool {
    if session.kinds[index] == ValueKindMissing || session.key_lengths[index] != key.len { return false; }
    let start = session.key_offsets[index];
    for offset in key.len {
        if session.key_bytes[start + offset] != key[offset] { return false; }
    }
    return true;
}

fn find(session: Session&, key: const u8[:]) -> i64 {
    for index in session.kinds.len {
        if key_equals(session, index, key) { return index; }
    }
    return -1;
}

fn free_slot(session: Session&) -> i64 {
    for index in session.kinds.len {
        if session.kinds[index] == ValueKindMissing { return index; }
    }
    return -1;
}

fn compact(session: Session&) {
    var keys:       u8[>..] = [];
    var values:     u8[>..] = [];
    var key_live:   i64     = 0;
    var value_live: i64     = 0;
    for index in session.kinds.len {
        if session.kinds[index] == ValueKindMissing { continue; }
        let key_start = session.key_offsets[index];
        let key_len = session.key_lengths[index];
        session.key_offsets[index] = keys.len;
        keys.append(session.key_bytes[key_start..key_start + key_len]);
        key_live += key_len;
        let value_start = session.value_offsets[index];
        let value_len = session.value_lengths[index];
        session.value_offsets[index] = values.len;
        values.append(session.value_bytes[value_start..value_start + value_len]);
        value_live += value_len;
    }
    session.key_bytes = copy(keys);
    session.value_bytes = copy(values);
    session.live_key_bytes = key_live;
    session.live_value_bytes = value_live;
}

fn maybe_compact(session: Session&) {
    if session.key_bytes.len > session.live_key_bytes * 2 + 4096
        || session.value_bytes.len > session.live_value_bytes * 2 + 4096 {
        compact(session);
    }
}

fn clear_slot(session: Session&, index: i64) {
    if session.kinds[index] == ValueKindMissing { return; }
    session.live_key_bytes -= session.key_lengths[index];
    session.live_value_bytes -= session.value_lengths[index];
    session.key_lengths[index] = 0;
    session.value_lengths[index] = 0;
    session.kinds[index] = ValueKindMissing;
    session.integers[index] = 0;
    session.floats[index] = 0.0;
    session.booleans[index] = false;
    session.expires_at[index] = 0;
    session.has_expiry[index] = false;
    maybe_compact(session);
}

fn store(session: Session&, key: const u8[:], value: const Value&, expires_at: i64, has_expiry: bool) {
    var index = find(session, key);
    if index < 0 { index = free_slot(session); }
    let is_new = index < 0;
    if is_new {
        index = session.kinds.len;
        session.key_offsets.push(session.key_bytes.len);
        session.key_lengths.push(key.len);
        session.value_offsets.push(0);
        session.value_lengths.push(0);
        session.kinds.push(ValueKindMissing);
        session.integers.push(0);
        session.floats.push(0.0);
        session.booleans.push(false);
        session.expires_at.push(0);
        session.has_expiry.push(false);
        session.key_bytes.append(key);
        session.live_key_bytes += key.len;
    } else if session.kinds[index] == ValueKindMissing {
        session.key_offsets[index] = session.key_bytes.len;
        session.key_lengths[index] = key.len;
        session.key_bytes.append(key);
        session.live_key_bytes += key.len;
    }
    session.live_value_bytes -= session.value_lengths[index];
    session.value_offsets[index] = session.value_bytes.len;
    session.value_lengths[index] = value.text.len;
    session.value_bytes.append(value.text);
    session.live_value_bytes += value.text.len;
    session.kinds[index] = value.kind;
    session.integers[index] = value.integer;
    session.floats[index] = value.float;
    session.booleans[index] = value.boolean;
    session.expires_at[index] = expires_at;
    session.has_expiry[index] = has_expiry;
    maybe_compact(session);
}

// Expired reads stay stored, matching Go DummySession until overwrite or delete.
fn is_expired(session: Session&, index: i64, now: i64) -> bool {
    if index < 0 || session.kinds[index] == ValueKindMissing { return true; }
    return session.has_expiry[index] && session.expires_at[index] <= now;
}

fn Delete(session: Session&, key: const u8[:]) {
    let index = find(session, key);
    if index >= 0 { clear_slot(session, index); }
}

fn Del(session: Session&, key: const u8[:]) {
    Delete(session, key);
}

fn ClearAll(session: Session&) {
    session.key_bytes = [];
    session.key_offsets = [];
    session.key_lengths = [];
    session.value_bytes = [];
    session.value_offsets = [];
    session.value_lengths = [];
    session.kinds = [];
    session.integers = [];
    session.floats = [];
    session.booleans = [];
    session.expires_at = [];
    session.has_expiry = [];
    session.live_key_bytes = 0;
    session.live_value_bytes = 0;
}

// NewDummy resets caller-owned storage as the Goose equivalent of Go's factory.
fn NewDummy(session: Session&) {
    ClearAll(session);
}

fn Expiry(session: Session&, key: const u8[:]) -> i64 {
    let index = find(session, key);
    if index < 0 || session.kinds[index] == ValueKindMissing || !session.has_expiry[index] { return 0; }
    return session.expires_at[index] - epoch();
}

fn FadeValue(session: Session&, key: const u8[:], value: Value, seconds: i64) {
    if value.kind == ValueKindAny {
        let _, valid = X::AnyFromMsgp(value.text);
        if !valid { return; }
    }
    if value.kind == ValueKindMSX && !dummy_msx_payload_valid(value.text) { return; }
    store(session, key, value, epoch() + seconds, true);
}

// FadeVal mirrors Go's API name for callers that use the common operations.
fn FadeVal(session: Session&, key: const u8[:], value: Value, seconds: i64) {
    FadeValue(session, key, copy(value), seconds);
}

fn FadeVal(session: Session&, key: const u8[:], value: const u8[:], seconds: i64) {
    FadeValue(session, key, String(value), seconds);
}

fn FadeVal(session: Session&, key: const u8[:], value: i64, seconds: i64) {
    FadeValue(session, key, Int(value), seconds);
}

fn FadeVal(session: Session&, key: const u8[:], value: f64, seconds: i64) {
    FadeValue(session, key, Float(value), seconds);
}

fn FadeVal(session: Session&, key: const u8[:], value: bool, seconds: i64) {
    FadeValue(session, key, Bool(value), seconds);
}

fn FadeVal(session: Session&, key: const u8[:], value: X::Any&, seconds: i64) -> bool {
    if !X::AnyIsValid(value) { return false; }
    FadeValue(session, key, AnyValue(value), seconds);
    return true;
}

fn FadeString(session: Session&, key: const u8[:], value: const u8[:], seconds: i64) {
    FadeValue(session, key, String(value), seconds);
}

fn FadeStr(session: Session&, key: const u8[:], value: const u8[:], seconds: i64) {
    FadeString(session, key, value, seconds);
}

fn FadeInt(session: Session&, key: const u8[:], value: i64, seconds: i64) {
    FadeValue(session, key, Int(value), seconds);
}

fn FadeFloat(session: Session&, key: const u8[:], value: f64, seconds: i64) {
    FadeValue(session, key, Float(value), seconds);
}

fn FadeBool(session: Session&, key: const u8[:], value: bool, seconds: i64) {
    FadeValue(session, key, Bool(value), seconds);
}

fn FadeAny(session: Session&, key: const u8[:], value: X::Any&, seconds: i64) -> bool {
    if !X::AnyIsValid(value) { return false; }
    FadeValue(session, key, AnyValue(value), seconds);
    return true;
}

fn FadeMSX(session: Session&, key: const u8[:], value: X::Any&, seconds: i64) -> bool {
    if !dummy_msx_valid(value) { return false; }
    var stored = Value { kind: ValueKindMSX, .. };
    if X::AnyKind(value) != X::AnyKindNil { stored.text = X::AnyToMsgp(value); }
    FadeValue(session, key, copy(stored), seconds);
    return true;
}

fn FadeJson(session: Session&, key: const u8[:], value: const u8[:], seconds: i64) -> bool {
    let typed_value, valid = Json(value);
    if !valid { return false; }
    FadeValue(session, key, copy(typed_value), seconds);
    return true;
}

fn GetValue(session: Session&, key: const u8[:]) -> Value {
    let index = find(session, key);
    if is_expired(session, index, epoch()) { return Value { .. }; }
    var text: u8[>..] = [];
    let start = session.value_offsets[index];
    let length = session.value_lengths[index];
    text.append(session.value_bytes[start..start + length]);
    return Value {
        kind:    session.kinds[index], integer: session.integers[index], float: session.floats[index],
        boolean: session.booleans[index], text: text,
    };
}

fn GetVal(session: Session&, key: const u8[:]) -> Value {
    return GetValue(session, key);
}

fn GetAny(session: Session&, key: const u8[:]) -> X::Any, bool {
    let value = GetValue(session, key);
    if value.kind != ValueKindAny { return X::AnyNull(), false; }
    return X::AnyFromMsgp(value.text);
}

fn GetMSX(session: Session&, key: const u8[:]) -> X::Any, bool {
    let value = GetValue(session, key);
    if value.kind == ValueKindMSX && value.text.len == 0 { return X::AnyNull(), true; }
    if value.kind != ValueKindMSX && value.kind != ValueKindAny { return X::AnyNull(), false; }
    let result, valid = X::AnyFromMsgp(value.text);
    if !valid || !dummy_msx_valid(result) { return X::AnyNull(), false; }
    return result, true;
}

fn GetString(session: Session&, key: const u8[:]) -> u8[>..] {
    let value = GetValue(session, key);
    if value.kind == ValueKindString || value.kind == ValueKindJson { return str(value.text); }
    if value.kind == ValueKindInt { return str(value.integer); }
    if value.kind == ValueKindFloat { return str(value.float); }
    if value.kind == ValueKindBool { return str(value.boolean); }
    if value.kind == ValueKindAny {
        let dynamic, valid = X::AnyFromMsgp(value.text);
        if valid { return X::ToS(dynamic); }
    }
    return [];
}

fn GetStr(session: Session&, key: const u8[:]) -> u8[>..] {
    return GetString(session, key);
}

fn GetInt(session: Session&, key: const u8[:]) -> i64 {
    let value = GetValue(session, key);
    if value.kind == ValueKindInt { return value.integer; }
    if value.kind == ValueKindFloat { return value.float as! i64; }
    if value.kind == ValueKindBool { if value.boolean { return 1; } return 0; }
    if value.kind == ValueKindString || value.kind == ValueKindJson {
        let integer, integer_ok = parse_int(value.text, 10);
        if integer_ok { return integer; }
        let decimal, decimal_ok = parse_flt(value.text);
        if decimal_ok { return decimal as! i64; }
    }
    if value.kind == ValueKindAny {
        let dynamic, valid = X::AnyFromMsgp(value.text);
        if valid { return X::ToI(dynamic); }
    }
    return 0;
}

fn GetFloat(session: Session&, key: const u8[:]) -> f64 {
    let value = GetValue(session, key);
    if value.kind == ValueKindFloat { return value.float; }
    if value.kind == ValueKindInt { return value.integer; }
    if value.kind == ValueKindBool { if value.boolean { return 1.0; } return 0.0; }
    if value.kind == ValueKindString || value.kind == ValueKindJson {
        let decimal, valid = parse_flt(value.text);
        if valid { return decimal; }
    }
    if value.kind == ValueKindAny {
        let dynamic, valid = X::AnyFromMsgp(value.text);
        if valid { return X::ToF(dynamic); }
    }
    return 0.0;
}

fn GetBool(session: Session&, key: const u8[:]) -> bool {
    let value = GetValue(session, key);
    if value.kind == ValueKindBool { return value.boolean; }
    if value.kind == ValueKindInt { return value.integer != 0; }
    if value.kind == ValueKindFloat { return value.float != 0.0; }
    if value.kind == ValueKindString || value.kind == ValueKindJson {
        let text = trim(value.text);
        if text.len == 0 || text == "0" { return false; }
        var normalized: u8[>..] = [];
        for byte in text {
            if byte >= 'A' && byte <= 'Z' { normalized.push(byte + ('a' - 'A')); }
            else { normalized.push(byte); }
        }
        return !(normalized == "false" || normalized == "f" || normalized == "no" || normalized == "n");
    }
    if value.kind == ValueKindAny {
        let dynamic, valid = X::AnyFromMsgp(value.text);
        if valid { return X::ToBool(dynamic); }
    }
    return false;
}

fn GetJson(session: Session&, key: const u8[:]) -> u8[>..] {
    let value = GetValue(session, key);
    if value.kind == ValueKindJson { return str(value.text); }
    if value.kind == ValueKindAny {
        let dynamic, valid = X::AnyFromMsgp(value.text);
        if valid {
            let text, json_ok = X::AnyToJson(dynamic);
            if json_ok { return text; }
        }
    }
    return [];
}

fn SetValue(session: Session&, key: const u8[:], value: Value) {
    if value.kind == ValueKindAny {
        let _, valid = X::AnyFromMsgp(value.text);
        if !valid { return; }
    }
    if value.kind == ValueKindMSX && !dummy_msx_payload_valid(value.text) { return; }
    store(session, key, value, 0, false);
}

fn SetVal(session: Session&, key: const u8[:], value: Value) {
    SetValue(session, key, copy(value));
}

fn SetVal(session: Session&, key: const u8[:], value: const u8[:]) {
    SetValue(session, key, String(value));
}

fn SetVal(session: Session&, key: const u8[:], value: i64) {
    SetValue(session, key, Int(value));
}

fn SetVal(session: Session&, key: const u8[:], value: f64) {
    SetValue(session, key, Float(value));
}

fn SetVal(session: Session&, key: const u8[:], value: bool) {
    SetValue(session, key, Bool(value));
}

fn SetVal(session: Session&, key: const u8[:], value: X::Any&) -> bool {
    if !X::AnyIsValid(value) { return false; }
    SetValue(session, key, AnyValue(value));
    return true;
}

fn SetString(session: Session&, key: const u8[:], value: const u8[:]) {
    SetValue(session, key, String(value));
}

fn SetStr(session: Session&, key: const u8[:], value: const u8[:]) {
    SetString(session, key, value);
}

fn SetInt(session: Session&, key: const u8[:], value: i64) {
    SetValue(session, key, Int(value));
}

fn SetFloat(session: Session&, key: const u8[:], value: f64) {
    SetValue(session, key, Float(value));
}

fn SetBool(session: Session&, key: const u8[:], value: bool) {
    SetValue(session, key, Bool(value));
}

fn SetAny(session: Session&, key: const u8[:], value: X::Any&) -> bool {
    if !X::AnyIsValid(value) { return false; }
    SetValue(session, key, AnyValue(value));
    return true;
}

fn SetMSX(session: Session&, key: const u8[:], value: X::Any&) -> bool {
    if !dummy_msx_valid(value) { return false; }
    var stored = Value { kind: ValueKindMSX, .. };
    if X::AnyKind(value) != X::AnyKindNil { stored.text = X::AnyToMsgp(value); }
    SetValue(session, key, copy(stored));
    return true;
}

fn SetJsonChecked(session: Session&, key: const u8[:], value: const u8[:]) -> bool {
    let typed_value, valid = Json(value);
    if !valid { return false; }
    SetValue(session, key, copy(typed_value));
    return true;
}

fn SetJson(session: Session&, key: const u8[:], value: const u8[:]) {
    SetJsonChecked(session, key, value);
}

fn Inc(session: Session&, key: const u8[:]) -> i64 {
    let value = GetInt(session, key) + 1;
    SetInt(session, key, value);
    return value;
}
