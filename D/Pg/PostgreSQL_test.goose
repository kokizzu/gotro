import std;
import A from "../../A";
import F from "../../F";
import L from "../../L";
import T from "../../T";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import pg from "github.com/kaitk/goose-postgres@v0.0.10";
import Pg from ".";
import os;

fn main() {
    let config, valid = pg::parse_url("postgres://gotro:secret@127.0.0.1:5432/gotro?sslmode=disable");
    assert(valid);
    assert(config.host == "127.0.0.1");
    assert(config.port == 5432);
    assert(config.user == "gotro");
    assert(config.password == "secret");
    assert(config.database == "gotro");

    let epoch_timestamp, epoch_timestamp_ok = Pg::TimestampTextUnixMicros("1970-01-01 00:00:00");
    assert(epoch_timestamp_ok && epoch_timestamp == 0);
    let offset_timestamp, offset_timestamp_ok = Pg::TimestampTextUnixMicros("2024-02-29 12:34:56.123456+02:30");
    assert(offset_timestamp_ok && offset_timestamp == 1709201096123456);
    let compact_offset_timestamp, compact_offset_timestamp_ok = Pg::TimestampTextUnixMicros("2024-02-29 12:34:56.123456+0230");
    assert(compact_offset_timestamp_ok && compact_offset_timestamp == offset_timestamp);
    let utc_timestamp, utc_timestamp_ok = Pg::TimestampTextUnixMicros("2024-02-29 12:34:56.123456");
    assert(utc_timestamp_ok && utc_timestamp == 1709210096123456);
    let z_timestamp, z_timestamp_ok = Pg::TimestampTextUnixMicros("2024-02-29T12:34:56.1Z");
    assert(z_timestamp_ok && z_timestamp == 1709210096100000);
    let negative_hour_offset, negative_hour_offset_ok = Pg::TimestampTextUnixMicros("2024-02-29 12:34:56-05");
    assert(negative_hour_offset_ok && negative_hour_offset == 1709228096000000);
    let _, invalid_date_ok = Pg::TimestampTextUnixMicros("2024-02-30 12:00:00");
    let _, invalid_hour_ok = Pg::TimestampTextUnixMicros("2024-02-29 24:00:00");
    let _, overprecise_ok = Pg::TimestampTextUnixMicros("2024-02-29 12:00:00.1234567");
    let _, invalid_offset_ok = Pg::TimestampTextUnixMicros("2024-02-29 12:00:00+16:00");
    assert(!invalid_date_ok && !invalid_hour_ok && !overprecise_ok && !invalid_offset_ok);
    let uuid, uuid_ok = Pg::UuidTextBytes("00112233-4455-6677-8899-aabbccddeeff");
    assert(uuid_ok && uuid[0] == 0x00 && uuid[1] == 0x11 && uuid[15] == 0xFF);
    let upper_uuid, upper_uuid_ok = Pg::UuidTextBytes("00112233-4455-6677-8899-AABBCCDDEEFF");
    assert(upper_uuid_ok && upper_uuid[0] == uuid[0] && upper_uuid[15] == uuid[15]);
    let _, invalid_uuid_hyphens_ok = Pg::UuidTextBytes("001122334455-6677-8899-aabbccddeeff");
    let _, invalid_uuid_hex_ok = Pg::UuidTextBytes("00112233-4455-6677-8899-aabbccddeefg");
    assert(!invalid_uuid_hyphens_ok && !invalid_uuid_hex_ok);

    let _, tls_unsupported = pg::parse_url("postgres://gotro:secret@127.0.0.1:5432/gotro?sslmode=require");
    assert(!tls_unsupported);

    var adapter = Pg::Adapter { .. };
    assert(!Pg::InTransaction(adapter));
    let connect_errors = Pg::Connect(adapter, "postgres://gotro:secret@127.0.0.1:1/gotro?sslmode=disable", 50);
    assert(connect_errors.len > 0);

    let _, exec_errors = Pg::Exec(adapter, "SELECT 1");
    assert(exec_errors.len > 0);

    var rows_seen = 0;
    let _, query_errors = Pg::Query(adapter, "SELECT 1") { row => rows_seen++; };
    assert(query_errors.len > 0 && rows_seen == 0);

    var params = pg::Params { .. };
    pg::param(params, 7);
    pg::param(params, "seven");
    let _, parameter_errors = Pg::Exec(adapter, "SELECT $1::bigint, $2::text", params);
    assert(parameter_errors.len > 0);
    Pg::Close(adapter);

    print("Gotro Goose PostgreSQL URL tests: ok");
}
