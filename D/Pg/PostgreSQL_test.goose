import std;
import A from "../../A";
import B from "../../B";
import dictionary;
import F from "../../F";
import I from "../../I";
import L from "../../L";
import S from "../../S";
import T from "../../T";
import X from "../../X";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import pg from "github.com/kaitk/goose-postgres@v0.0.10";
import tls from "github.com/kaitk/goose-tls@v0.0.6";
import Pg from ".";
import M from "../../M";
import os;

fn main() {
    let parsed_json_ints, parsed_json_ints_ok = Pg::JsonIntArrayText("[1,-2,3.9,\"4\",true,false,null]");
    assert(parsed_json_ints_ok && parsed_json_ints.len == 7);
    assert(parsed_json_ints[0] == 1 && parsed_json_ints[1] == -2 && parsed_json_ints[2] == 3);
    assert(parsed_json_ints[3] == 4 && parsed_json_ints[4] == 1 && parsed_json_ints[5] == 0 && parsed_json_ints[6] == 0);
    let empty_json_ints, empty_json_ints_ok = Pg::JsonIntArrayText("[]");
    assert(empty_json_ints_ok && empty_json_ints.len == 0);
    let _, non_array_json_ints_ok = Pg::JsonIntArrayText("{\"value\":1}");
    let _, malformed_json_ints_ok = Pg::JsonIntArrayText("[1,]");
    assert(!non_array_json_ints_ok && !malformed_json_ints_ok);

    let config, valid = pg::parse_url("postgres://gotro:secret@127.0.0.1:5432/gotro?sslmode=disable");
    assert(valid);
    assert(config.host == "127.0.0.1");
    assert(config.port == 5432);
    assert(config.user == "gotro");
    assert(config.password == "secret");
    assert(config.database == "gotro");

    let plain_url, plain_tls, plain_ca, plain_url_ok = Pg::parse_connection_url(
        "postgres://gotro@127.0.0.1/gotro?sslmode=disable&application_name=gotro-test");
    assert(plain_url_ok && !plain_tls && plain_ca.len == 0);
    assert(plain_url == "postgres://gotro@127.0.0.1/gotro?application_name=gotro-test");
    let secure_url, secure_tls, secure_ca, secure_url_ok = Pg::parse_connection_url(
        "postgres://gotro@127.0.0.1/gotro?sslmode=verify-full&sslrootcert=/tmp/root%20ca.pem&application_name=gotro-test");
    assert(secure_url_ok && secure_tls && secure_ca == "/tmp/root ca.pem");
    assert(secure_url == "postgres://gotro@127.0.0.1/gotro?sslrootcert=/tmp/root%20ca.pem&application_name=gotro-test");
    let _, _, _, invalid_sslmode_ok = Pg::parse_connection_url(
        "postgres://gotro@127.0.0.1/gotro?sslmode=bogus");
    assert(!invalid_sslmode_ok);

    var insert_strings = dictionary<const u8[:], const u8[:]> {};
    insert_strings.insert("z", "last");
    insert_strings.insert("a", "first");
    insert_strings.insert("unique_id", "");
    let insert_query, insert_values = Pg::GenInsert("users", insert_strings);
    assert(insert_query == "INSERT INTO users( a, unique_id, z ) VALUES ( $1, $2, $3 ) RETURNING id");
    assert(insert_values.len == 3 && insert_values[0] == "first" && insert_values[1] == "" && insert_values[2] == "last");

    var insert_integers = dictionary<const u8[:], i64> {};
    insert_integers.insert("score", 42);
    let integer_insert_query, integer_insert_values = Pg::GenInsert("scores", insert_integers);
    assert(integer_insert_query == "INSERT INTO scores( score ) VALUES ( $1 ) RETURNING id");
    assert(integer_insert_values.len == 1 && integer_insert_values[0] == 42);

    var update_strings = dictionary<const u8[:], const u8[:]> {};
    update_strings.insert("unique_id", "");
    update_strings.insert("name", "Ada");
    update_strings.insert("age", "42");
    let update_query, update_values = Pg::GenUpdateWhereStrings("users", "active = TRUE", update_strings);
    assert(update_query == "UPDATE users SET age = $1, name = $2 WHERE active = TRUE");
    assert(update_values.len == 2 && update_values[0] == "42" && update_values[1] == "Ada");
    let update_id_string_query, update_id_string_values = Pg::GenUpdateIdStrings("users", 7, update_strings);
    assert(update_id_string_query == "UPDATE users SET age = $1, name = $2 WHERE id = 7");
    assert(update_id_string_values.len == 2 && update_id_string_values[0] == "42" && update_id_string_values[1] == "Ada");

    var update_integers = dictionary<const u8[:], i64> {};
    update_integers.insert("age", 42);
    let update_id_query, update_id_values = Pg::GenUpdateId("users", 7, update_integers);
    assert(update_id_query == "UPDATE users SET age = $1 WHERE id = 7");
    assert(update_id_values.len == 1 && update_id_values[0] == 42);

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
    let wide_numeric, wide_numeric_ok = Pg::NumericText("12345678901234567890123456789012345678901234567890.0012300");
    assert(wide_numeric_ok && wide_numeric.coefficient == "123456789012345678901234567890123456789012345678900012300" && wide_numeric.scale == 7);
    let negative_numeric, negative_numeric_ok = Pg::NumericText("-9876543210987654321098765432109876543210.012300");
    assert(negative_numeric_ok && negative_numeric.coefficient == "-9876543210987654321098765432109876543210012300" && negative_numeric.scale == 6);
    let zero_numeric, zero_numeric_ok = Pg::NumericText("-0.0000");
    assert(zero_numeric_ok && zero_numeric.kind == Pg::PgNumericKindFinite && zero_numeric.coefficient == "0" && zero_numeric.scale == 4);
    let nan_numeric, nan_numeric_ok = Pg::NumericText("NaN");
    let positive_infinity_numeric, positive_infinity_numeric_ok = Pg::NumericText("Infinity");
    let negative_infinity_numeric, negative_infinity_numeric_ok = Pg::NumericText("-Infinity");
    assert(nan_numeric_ok && nan_numeric.kind == Pg::PgNumericKindNaN && nan_numeric.coefficient.len == 0);
    assert(positive_infinity_numeric_ok && positive_infinity_numeric.kind == Pg::PgNumericKindPositiveInfinity);
    assert(negative_infinity_numeric_ok && negative_infinity_numeric.kind == Pg::PgNumericKindNegativeInfinity);
    let _, invalid_numeric_ok = Pg::NumericText("1.2.3");
    let _, invalid_special_numeric_ok = Pg::NumericText("+Inf");
    let _, empty_numeric_ok = Pg::NumericText("");
    assert(!invalid_numeric_ok && !invalid_special_numeric_ok && !empty_numeric_ok);
    let uuid, uuid_ok = Pg::UuidTextBytes("00112233-4455-6677-8899-aabbccddeeff");
    assert(uuid_ok && uuid[0] == 0x00 && uuid[1] == 0x11 && uuid[15] == 0xFF);
    let upper_uuid, upper_uuid_ok = Pg::UuidTextBytes("00112233-4455-6677-8899-AABBCCDDEEFF");
    assert(upper_uuid_ok && upper_uuid[0] == uuid[0] && upper_uuid[15] == uuid[15]);
    let _, invalid_uuid_hyphens_ok = Pg::UuidTextBytes("001122334455-6677-8899-aabbccddeeff");
    let _, invalid_uuid_hex_ok = Pg::UuidTextBytes("00112233-4455-6677-8899-aabbccddeefg");
    assert(!invalid_uuid_hyphens_ok && !invalid_uuid_hex_ok);

    let empty_pg_array, empty_pg_array_ok = Pg::TextArrayText("{}");
    assert(empty_pg_array_ok && Pg::TextArrayLen(empty_pg_array) == 0);
    let pg_array, pg_array_ok = Pg::TextArrayText("{alpha,\"comma,value\",\"quote\\\"value\",\"back\\\\slash\",\"NULL\",NULL,\"\"}");
    assert(pg_array_ok && Pg::TextArrayLen(pg_array) == 7);
    assert(Pg::TextArrayValue(pg_array, 0) == "alpha");
    assert(Pg::TextArrayValue(pg_array, 1) == "comma,value");
    assert(Pg::TextArrayValue(pg_array, 2) == "quote\"value");
    assert(Pg::TextArrayValue(pg_array, 3) == "back\\slash");
    assert(Pg::TextArrayValue(pg_array, 4) == "NULL" && !Pg::TextArrayIsNull(pg_array, 4));
    assert(Pg::TextArrayIsNull(pg_array, 5));
    assert(Pg::TextArrayValue(pg_array, 6) == "" && !Pg::TextArrayIsNull(pg_array, 6));
    let parsed_ints, parsed_ints_ok = Pg::Int64ArrayText("{1,-2,9223372036854775807}");
    assert(parsed_ints_ok && parsed_ints.len == 3 && parsed_ints[0] == 1 && parsed_ints[1] == -2 && parsed_ints[2] == 9223372036854775807);
    let parsed_uints, parsed_uints_ok = Pg::Uint64ArrayText("{0,18446744073709551615}");
    assert(parsed_uints_ok && parsed_uints.len == 2 && parsed_uints[0] == 0 && parsed_uints[1] == 18446744073709551615);
    let parsed_floats, parsed_floats_ok = Pg::Float64ArrayText("{1.25,-2.5,Infinity,-Infinity,NaN}");
    assert(parsed_floats_ok && parsed_floats.len == 5 && parsed_floats[0] == 1.25 && parsed_floats[1] == -2.5);
    assert(parsed_floats[2] / 2.0 == parsed_floats[2] && parsed_floats[3] / 2.0 == parsed_floats[3] && parsed_floats[4] != parsed_floats[4]);
    let parsed_bools, parsed_bools_ok = Pg::BoolArrayText("{t,f,TRUE,false}");
    assert(parsed_bools_ok && parsed_bools.len == 4 && parsed_bools[0] && !parsed_bools[1] && parsed_bools[2] && !parsed_bools[3]);
    let _, null_integer_array_ok = Pg::Int64ArrayText("{1,NULL,3}");
    let _, overflow_integer_array_ok = Pg::Int64ArrayText("{9223372036854775808}");
    let _, negative_unsigned_array_ok = Pg::Uint64ArrayText("{-1}");
    let _, overflow_unsigned_array_ok = Pg::Uint64ArrayText("{18446744073709551616}");
    let _, invalid_float_array_ok = Pg::Float64ArrayText("{1.5,nope}");
    let _, null_float_array_ok = Pg::Float64ArrayText("{1.5,NULL}");
    let _, overflow_float_array_ok = Pg::Float64ArrayText("{1e999}");
    let _, invalid_bool_array_ok = Pg::BoolArrayText("{t,maybe}");
    let _, null_bool_array_ok = Pg::BoolArrayText("{t,NULL}");
    assert(!null_integer_array_ok && !overflow_integer_array_ok && !negative_unsigned_array_ok && !overflow_unsigned_array_ok);
    assert(!invalid_float_array_ok && !null_float_array_ok && !overflow_float_array_ok);
    assert(!invalid_bool_array_ok && !null_bool_array_ok);
    let _, malformed_pg_array_ok = Pg::TextArrayText("{alpha,}");
    let _, unclosed_pg_array_ok = Pg::TextArrayText("{\"alpha}");
    let _, nested_pg_array_ok = Pg::TextArrayText("{{alpha,beta}}");
    let _, dimensions_pg_array_ok = Pg::TextArrayText("[1:2]={alpha,beta}");
    assert(!malformed_pg_array_ok && !unclosed_pg_array_ok && !nested_pg_array_ok && !dimensions_pg_array_ok);

    let _, tls_unsupported = pg::parse_url("postgres://gotro:secret@127.0.0.1:5432/gotro?sslmode=require");
    assert(!tls_unsupported);

    var adapter = Pg::Adapter { .. };
    assert(!Pg::InTransaction(adapter));
    let connect_errors = Pg::Connect(adapter, "postgres://gotro:secret@127.0.0.1:1/gotro?sslmode=disable", 50);
    assert(connect_errors.len > 0);

    let _, exec_errors = Pg::Exec(adapter, "SELECT 1");
    assert(exec_errors.len > 0);

    let _, int_array_ok, int_array_errors = Pg::QIntArr(adapter, "SELECT 1");
    let _, string_array_ok, string_array_errors = Pg::QStrArr(adapter, "SELECT 'one'");
    let _, json_int_array_ok, json_int_array_errors = Pg::QJsonIntArr(adapter, "SELECT '[1,2]'");
    var json_int_params = pg::Params { .. };
    pg::param(json_int_params, "[1,2]");
    let _, bound_json_int_array_ok, bound_json_int_array_errors = Pg::QJsonIntArr(adapter, "SELECT $1::text", json_int_params);
    assert(!int_array_ok && int_array_errors.len > 0);
    assert(!string_array_ok && string_array_errors.len > 0);
    assert(!json_int_array_ok && json_int_array_errors.len > 0);
    assert(!bound_json_int_array_ok && bound_json_int_array_errors.len > 0);
    let _, _, int_str_ok, int_str_errors = Pg::QIntStr(adapter, "SELECT 1, 'one'");
    let _, _, str_int_ok, str_int_errors = Pg::QStrInt(adapter, "SELECT 'one', 1");
    let _, _, str_str_ok, str_str_errors = Pg::QStrStr(adapter, "SELECT 'one', 'two'");
    var tuple_query_params = pg::Params { .. };
    pg::param(tuple_query_params, 7);
    pg::param(tuple_query_params, "seven");
    let _, _, bound_int_str_ok, bound_int_str_errors = Pg::QIntStr(adapter, "SELECT $1::bigint, $2::text", tuple_query_params);
    var tuple_str_int_params = pg::Params { .. };
    pg::param(tuple_str_int_params, "seven");
    pg::param(tuple_str_int_params, 7);
    let _, _, bound_str_int_ok, bound_str_int_errors = Pg::QStrInt(adapter, "SELECT $1::text, $2::bigint", tuple_str_int_params);
    var tuple_str_str_params = pg::Params { .. };
    pg::param(tuple_str_str_params, "seven");
    pg::param(tuple_str_str_params, "eight");
    let _, _, bound_str_str_ok, bound_str_str_errors = Pg::QStrStr(adapter, "SELECT $1::text, $2::text", tuple_str_str_params);
    assert(!int_str_ok && int_str_errors.len > 0 && !str_int_ok && str_int_errors.len > 0 && !str_str_ok && str_str_errors.len > 0);
    assert(!bound_int_str_ok && bound_int_str_errors.len > 0 && !bound_str_int_ok && bound_str_int_errors.len > 0 && !bound_str_str_ok && bound_str_str_errors.len > 0);
    let sequence_errors = Pg::FixSerialSequence(adapter, "items");
    assert(sequence_errors.len > 0);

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
