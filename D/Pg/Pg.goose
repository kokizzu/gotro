import std;
import F from "../../F";
import T from "../../T";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import pg from "github.com/kaitk/goose-postgres@v0.0.10";

namespace Pg;

// Adapter is one blocking PostgreSQL connection. Keep it caller-owned so
// callers can choose connection lifetime and error boundaries explicitly.
root struct Adapter {
    db:        pg::Db<Transport> = pg::Db { t: Transport { .. }, .. },
    connected: bool              = false,
}

struct Transport {
    socket:     http::Socket,
    timeout_ms: i64 = -1,
}

// Connect opens a postgres:// URL and returns SQLSTATE errors from the driver.
// The driver supports SCRAM-SHA-256 and refuses TLS-required URLs until TLS is
// implemented upstream.
fn Connect(adapter: Adapter&, url: const u8[:], timeout_ms: i64) -> pg::Error[] {
    if adapter.connected { Close(adapter); }
    let errors = pg::run() {
        let config, valid = pg::parse_url(url);
        guard valid else { pg::fail(pg::SQLCLIENT_UNABLE_TO_ESTABLISH_SQLCONNECTION, "invalid PostgreSQL URL"); }
        let socket, connect_error = http::connect(config.host, config.port, timeout_ms);
        guard connect_error.code == 0 else {
            pg::fail(pg::SQLCLIENT_UNABLE_TO_ESTABLISH_SQLCONNECTION, str("PostgreSQL socket: ", connect_error.call));
        }
        adapter.db.t = Transport { socket: socket, timeout_ms: timeout_ms };
        adapter.connected = true;
        pg::connect(adapter.db, config);
    };
    if errors.len > 0 { Close(adapter); }
    return errors;
}

fn Close(adapter: Adapter&) {
    if adapter.connected {
        pg::close(adapter.db);
        adapter.connected = false;
    }
}

fn InTransaction(adapter: const Adapter&) -> bool {
    return pg::in_transaction(adapter.db);
}

fn Begin(adapter: Adapter&) -> pg::Error[] {
    let _, errors = Exec(adapter, "BEGIN");
    return errors;
}

fn Commit(adapter: Adapter&) -> pg::Error[] {
    let _, errors = Exec(adapter, "COMMIT");
    return errors;
}

fn Rollback(adapter: Adapter&) -> pg::Error[] {
    let _, errors = Exec(adapter, "ROLLBACK");
    return errors;
}

// Query gives each decoded PostgreSQL row to the caller while the row buffer
// is live. Use Pg::Exec for commands that do not need row callbacks.
fn Query<F: fn(pg::Row)>(adapter: Adapter&, sql: const u8[:]) -> i64, pg::Error[] {
    var rows = 0;
    let errors = pg::run() {
        rows = pg::query(adapter.db, sql) { row => F(row) };
    };
    return rows, errors;
}

fn Query<F: fn(pg::Row)>(adapter: Adapter&, sql: const u8[:], params: const pg::Params&) -> i64, pg::Error[] {
    var rows = 0;
    let errors = pg::run() {
        rows = pg::query(adapter.db, sql, params) { row => F(row) };
    };
    return rows, errors;
}

fn Exec(adapter: Adapter&, sql: const u8[:]) -> i64, pg::Error[] {
    var rows = 0;
    let errors = pg::run() {
        rows = pg::exec(adapter.db, sql);
    };
    return rows, errors;
}

fn Exec(adapter: Adapter&, sql: const u8[:], params: const pg::Params&) -> i64, pg::Error[] {
    var rows = 0;
    let errors = pg::run() {
        rows = pg::exec(adapter.db, sql, params);
    };
    return rows, errors;
}

fn FieldCount(row: pg::Row) -> i64 { return pg::field_count(row); }
fn IsNull(row: pg::Row, index: i64) -> bool { return pg::is_null(row, index); }
fn Int(row: pg::Row, index: i64) -> i64 { return pg::int(row, index); }
// Uint64 reads a non-negative integer from PostgreSQL's text result format.
// It returns false for NULL, negative values, malformed text, or overflow.
fn Uint64(row: pg::Row, index: i64) -> u64, bool {
    if pg::is_null(row, index) { return 0, false; }
    return parse_uint(pg::text(row, index), 10);
}
// Int64 reads a signed integer from PostgreSQL's text result format. It
// returns false for NULL, malformed text, or overflow.
fn Int64(row: pg::Row, index: i64) -> i64, bool {
    if pg::is_null(row, index) { return 0, false; }
    return parse_int(pg::text(row, index));
}
fn Bool(row: pg::Row, index: i64) -> bool { return pg::boolean(row, index); }
fn Text(row: pg::Row, index: i64) -> const u8[:] { return pg::text(row, index); }
fn Bytes(row: pg::Row, index: i64) -> const u8[:] { return pg::bytes(row, index); }

// DateUnix parses PostgreSQL's ISO date text as midnight UTC. It returns
// false for NULL, malformed dates, and dates outside Goose T's four-digit AD
// calendar range; use Text when the database date must remain a civil date.
fn DateUnix(row: pg::Row, index: i64) -> i64, bool {
    if pg::is_null(row, index) { return 0, false; }
    return DateUnixText(pg::text(row, index));
}

fn DateUnixText(text: const u8[:]) -> i64, bool {
    if text.len != 10 { return 0, false; }
    for index in 10 {
        if index == 4 || index == 7 { continue; }
        if text[index] < '0' || text[index] > '9' { return 0, false; }
    }
    let year, year_ok = parse_int(text[0..4]);
    if !year_ok || year < 1 { return 0, false; }
    let unix_seconds = T::ToEpoch(text);
    if unix_seconds == 0 && text != "1970-01-01" { return 0, false; }
    return unix_seconds, true;
}

fn timestamp_two_digits(text: const u8[:], offset: i64) -> i64, bool {
    if offset < 0 || offset + 2 > text.len { return 0, false; }
    let first = text[offset];
    let second = text[offset + 1];
    if first < '0' || first > '9' || second < '0' || second > '9' { return 0, false; }
    return (first - '0') * 10 + (second - '0'), true;
}

// TimestampUnixMicros reads PostgreSQL timestamp text as Unix microseconds.
// Values without a zone are interpreted as UTC. ISO offsets (+HH, +HHMM, or
// +HH:MM) and Z are supported; BC, infinity, and named zones are not.
fn TimestampUnixMicros(row: pg::Row, index: i64) -> i64, bool {
    if pg::is_null(row, index) { return 0, false; }
    return TimestampTextUnixMicros(pg::text(row, index));
}

fn TimestampTextUnixMicros(text: const u8[:]) -> i64, bool {
    if text.len < 19 || (text[10] != ' ' && text[10] != 'T') || text[13] != ':' || text[16] != ':' {
        return 0, false;
    }
    let date_seconds, date_ok = DateUnixText(text[0..10]);
    if !date_ok { return 0, false; }
    let hour, hour_ok = timestamp_two_digits(text, 11);
    let minute, minute_ok = timestamp_two_digits(text, 14);
    let second, second_ok = timestamp_two_digits(text, 17);
    if !hour_ok || !minute_ok || !second_ok || hour > 23 || minute > 59 || second > 59 {
        return 0, false;
    }

    var position:        i64 = 19;
    var fraction_micros: i64 = 0;
    if position < text.len && text[position] == '.' {
        position++;
        var fraction_digits: i64 = 0;
        while position < text.len && text[position] >= '0' && text[position] <= '9' {
            if fraction_digits >= 6 { return 0, false; }
            fraction_micros = fraction_micros * 10 + (text[position] - '0');
            fraction_digits++;
            position++;
        }
        if fraction_digits == 0 { return 0, false; }
        while fraction_digits < 6 {
            fraction_micros *= 10;
            fraction_digits++;
        }
    }

    var offset_seconds: i64 = 0;
    if position < text.len {
        if text[position] == 'Z' || text[position] == 'z' {
            position++;
        } else if text[position] == '+' || text[position] == '-' {
            let offset_sign: i64 = if text[position] == '+' { 1 } else { -1 };
            position++;
            let offset_hour, offset_hour_ok = timestamp_two_digits(text, position);
            if !offset_hour_ok || offset_hour > 15 { return 0, false; }
            position += 2;
            var offset_minute: i64 = 0;
            if position < text.len {
                if text[position] == ':' {
                    position++;
                    let parsed_minute, minute_ok = timestamp_two_digits(text, position);
                    if !minute_ok { return 0, false; }
                    offset_minute = parsed_minute;
                    position += 2;
                } else if text[position] >= '0' && text[position] <= '9' {
                    let parsed_minute, minute_ok = timestamp_two_digits(text, position);
                    if !minute_ok { return 0, false; }
                    offset_minute = parsed_minute;
                    position += 2;
                }
            }
            if offset_minute > 59 { return 0, false; }
            offset_seconds = offset_sign * (offset_hour * 3600 + offset_minute * 60);
        } else {
            return 0, false;
        }
    }
    if position != text.len { return 0, false; }

    let unix_seconds = date_seconds + hour * 3600 + minute * 60 + second - offset_seconds;
    return unix_seconds * 1000000 + fraction_micros, true;
}

fn uuid_hex_digit(byte: u8) -> i64, bool {
    if byte >= '0' && byte <= '9' { return byte - '0', true; }
    if byte >= 'a' && byte <= 'f' { return byte - 'a' + 10, true; }
    if byte >= 'A' && byte <= 'F' { return byte - 'A' + 10, true; }
    return 0, false;
}

// UuidBytes decodes PostgreSQL's canonical 8-4-4-4-12 text form into 16
// bytes. It returns false for NULL or malformed values.
fn UuidBytes(row: pg::Row, index: i64) -> u8[16], bool {
    if pg::is_null(row, index) { return [0; 16], false; }
    return UuidTextBytes(pg::text(row, index));
}

fn UuidTextBytes(text: const u8[:]) -> u8[16], bool {
    var result: u8[16] = [0; 16];
    if text.len != 36 { return result, false; }
    var position:   i64 = 0;
    var byte_index: i64 = 0;
    while byte_index < 16 {
        if byte_index == 4 || byte_index == 6 || byte_index == 8 || byte_index == 10 {
            if text[position] != '-' { return [0; 16], false; }
            position++;
        }
        let high, high_ok = uuid_hex_digit(text[position]);
        let low, low_ok = uuid_hex_digit(text[position + 1]);
        if !high_ok || !low_ok { return [0; 16], false; }
        result[byte_index] = (high * 16 + low) as! u8;
        position += 2;
        byte_index++;
    }
    return result, position == text.len;
}

// ParamFloat64 binds PostgreSQL's text representation of a float value.
fn ParamFloat64(params: pg::Params&, value: f64) {
    if value != value { pg::param(params, "NaN"); }
    else if value > 0.0 && value / 2.0 == value { pg::param(params, "Infinity"); }
    else if value < 0.0 && value / 2.0 == value { pg::param(params, "-Infinity"); }
    else { pg::param(params, F::ToS(value)); }
}

// ParamUint64 binds an unsigned integer as exact decimal text. PostgreSQL
// queries should give the placeholder a compatible numeric type context.
fn ParamUint64(params: pg::Params&, value: u64) {
    pg::param(params, str(value));
}

// Float64 reads a text-format float result. It returns zero for NULL or invalid text.
fn Float64(row: pg::Row, index: i64) -> f64 {
    let text = pg::text(row, index);
    if text == "NaN" {
        var zero = 0.0;
        return zero / zero;
    }
    if text == "Infinity" { return 1e308 * 2.0; }
    if text == "-Infinity" { return -1e308 * 2.0; }
    let value, ok = parse_flt(text);
    return if ok { value } else { 0.0 };
}

fn pg::send(transport: Pg::Transport&, bytes: const u8[:]) -> bool {
    return transport.socket.fd >= 0 && http::send_all(transport.socket, bytes, transport.timeout_ms).code == 0;
}

fn pg::receive(transport: Pg::Transport&, into: u8[>..]&) -> bool {
    guard transport.socket.fd >= 0 else { return false; }
    var buffer: u8[16384] = [0; 16384];
    let count = http::recv(transport.socket, buffer, transport.timeout_ms);
    guard count > 0 else { return false; }
    into.append(buffer[..count]);
    return true;
}

fn pg::close(transport: Pg::Transport&) {
    http::hangup(transport.socket);
}
