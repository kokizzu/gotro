import std;
import A from "../../A";
import B from "../../B";
import dictionary;
import F from "../../F";
import I from "../../I";
import L from "../../L";
import S from "../../S";
import Dummy from "../Dummy";
import T from "../../T";
import X from "../../X";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import pg from "github.com/kaitk/goose-postgres@v0.0.10";
import tls from "SorinS/tlsgoose@v0.9.5";
import entropy from "SorinS/entropygoose@v0.9.5";
import bignum from "SorinS/bigmongoose@v0.9.5";
import asn1 from "SorinS/asn1goose@v0.9.5";
import x509 from "SorinS/x509goose@v0.9.5";
import tls.handshake;
import tls.record;
import x509.pool;
import PgTls from "./PgTls";
import PgSession from "./Session";
import Pg from ".";
import M from "../../M";
import RamCache from "../RamCache";
import os;

fn seed_query_cache_json_ttl(
    cache: RamCache::Cache&, key: const u8[:], json_text: const u8[:], found: bool, ttl_seconds: i64,
) {
    let value, valid_json = Dummy::Json(json_text);
    assert(valid_json);
    assert(RamCache::SetValueTTL(cache, key, copy(value), ttl_seconds));
    assert(RamCache::SetValueTTL(cache, Pg::query_cache_found_key(key), Dummy::Bool(found), ttl_seconds));
}

fn main() {
    assert(Pg::Z(" <tag> ") == "'&lt;tag&gt;'");
    assert(Pg::ZZ(" \"quoted\" ") == "\"&quot;quoted&quot;\"");
    assert(Pg::ZJ("a\"b\n") == "\"a\\\"b\\n\"");
    assert(Pg::ZI(-42) == "'-42'");
    assert(Pg::ZLIKE(" a\"b% ") == "'%a&quot;b\\%%'");
    assert(Pg::ZJLIKE(" a\"b% ") == "'%a\"b\\%%'");
    assert(Pg::ZS(" <x> ") == "' &lt;x&gt; '");
    var base = Pg::Base { .. };
    Pg::BaseInit(base, "sample_records");
    base.Id = 42;
    base.UniqueId = "record-key";
    base.UniqueIdValid = true;
    base.DataJson = "{\"name\":\"Ada\",\"active\":true,\"count\":7,\"ratio\":1.25,\"items\":[1,\"two\",true],\"meta\":{\"role\":\"admin\"}}";
    assert(Pg::BaseDataToMap(base));
    assert(Pg::BaseGetStr(base, "name") == "Ada");
    assert(Pg::BaseGetBool(base, "active"));
    assert(Pg::BaseGetInt(base, "count") == 7);
    assert(Pg::BaseGetFloat(base, "ratio") == 1.25);
    let items = Pg::BaseGetArray(base, "items");
    let items_count, items_ok = X::AnyArrayLen(items);
    assert(items_ok && items_count == 3);
    let items_alias = Pg::BaseGetArr(base, "items");
    let items_alias_count, items_alias_ok = X::AnyArrayLen(items_alias);
    assert(items_alias_ok && items_alias_count == items_count);
    let nested = Pg::BaseGetMap(base, "meta");
    assert(X::AnyMapGetStringValue(nested, "role") == "admin");
    let nested_alias = Pg::BaseGetMSX(base, "meta");
    assert(X::AnyMapGetStringValue(nested_alias, "role") == "admin");
    assert(Pg::BaseGetId(base) == 42 && Pg::BaseGetUniqueId(base) == "record-key");
    let extra = X::AnyString("ok");
    assert(Pg::BaseSetVal(base, "extra", extra));
    assert(Pg::BaseMapToData(base));
    let encoded_map, encoded_map_ok = X::AnyMapFromJson(base.DataJson);
    assert(encoded_map_ok && X::AnyMapGetStringValue(encoded_map, "extra") == "ok");
    assert(X::AnyMapGetStringValue(encoded_map, "name") == "Ada");

    let base_table_sql = Pg::CreateBaseTableStatements("sample_records", "");
    assert(A::StringListLen(base_table_sql) == 2);
    assert(S::StartsWith(A::StringListAt(base_table_sql, 0), "CREATE TABLE IF NOT EXISTS sample_records ("));
    assert(S::Contains(A::StringListAt(base_table_sql, 0), "unique_id VARCHAR(4096) UNIQUE"));
    assert(S::Contains(A::StringListAt(base_table_sql, 0), "data JSONB"));
    assert(S::StartsWith(A::StringListAt(base_table_sql, 1), "CREATE TABLE IF NOT EXISTS _log_sample_records ("));
    assert(S::Contains(A::StringListAt(base_table_sql, 1), "REFERENCES sample_records(id) ON UPDATE CASCADE"));
    assert(S::Contains(A::StringListAt(base_table_sql, 1), "REFERENCES users(id)"));
    let custom_user_table_sql = Pg::CreateBaseTableStatements("sample_records", "account_users");
    assert(S::Contains(A::StringListAt(custom_user_table_sql, 1), "REFERENCES account_users(id)"));

    let functions_sql = Pg::InitFunctionsStatements();
    assert(A::StringListLen(functions_sql) == 9);
    assert(S::Contains(A::StringListAt(functions_sql, 0), "CREATE OR REPLACE FUNCTION jsonb_merge(JSONB, JSONB)"));
    assert(S::Contains(A::StringListAt(functions_sql, 1), "CREATE OR REPLACE FUNCTION eng_num(num INT)"));
    assert(S::Contains(A::StringListAt(functions_sql, 2), "CREATE OR REPLACE FUNCTION alnum_str(str TEXT)"));
    assert(S::Contains(A::StringListAt(functions_sql, 3), "CREATE OR REPLACE FUNCTION trim_dates(str TEXT)"));
    assert(S::Contains(A::StringListAt(functions_sql, 4), "CREATE OR REPLACE FUNCTION trim_date(str TEXT)"));
    assert(S::Contains(A::StringListAt(functions_sql, 5), "CREATE OR REPLACE FUNCTION yymm_date(str TEXT)"));
    assert(S::Contains(A::StringListAt(functions_sql, 6), "CREATE OR REPLACE FUNCTION distance(lat1 float, long1 float, lat2 float, long2 float)"));
    assert(S::Contains(A::StringListAt(functions_sql, 7), "CREATE OR REPLACE FUNCTION emails_join(data JSONB)"));
    assert(S::Contains(A::StringListAt(functions_sql, 8), "CREATE OR REPLACE FUNCTION is_num(text)"));
    assert(S::Contains(A::StringListAt(functions_sql, 0), "WHERE key NOT IN (SELECT key FROM json_union WHERE value ='null')"));
    assert(S::Contains(A::StringListAt(functions_sql, 2), "REGEXP_REPLACE(str,'[^A-Za-z0-9]','','g')"));
    assert(S::Contains(A::StringListAt(functions_sql, 3), "0001-01-01T00:00:00Z"));
    assert(S::Contains(A::StringListAt(functions_sql, 6), "12742 * asin(sqrt"));
    assert(S::Contains(A::StringListAt(functions_sql, 7), "data->>'office_mail'"));
    assert(S::Contains(A::StringListAt(functions_sql, 8), "EXCEPTION WHEN others THEN"));

    let trigger_sql = Pg::InitTriggerSQL();
    assert(S::StartsWith(trigger_sql, "CREATE OR REPLACE FUNCTION timestamp_changer() RETURNS trigger AS $$"));
    assert(S::Contains(trigger_sql, "IF (OLD.unique_id <> NEW.unique_id) THEN"));
    assert(S::Contains(trigger_sql, "OLD.data <> NEW.data"));
    assert(S::Contains(trigger_sql, "IF changed THEN NEW.modified_at := mod_time; END IF;"));
    assert(S::Contains(trigger_sql, "$$ LANGUAGE plpgsql;"));

    let rename_statements = Pg::RenameBaseTableStatements("legacy_items", "items");
    assert(A::StringListLen(rename_statements) == 5);
    assert(A::StringListAt(rename_statements, 0) == "ALTER TABLE \"legacy_items\" RENAME TO \"items\"");
    assert(A::StringListAt(rename_statements, 1) == "ALTER TRIGGER \"legacy_items__trigger\" ON \"items\" RENAME TO \"items__trigger\"");
    assert(A::StringListAt(rename_statements, 2) == "ALTER SEQUENCE \"legacy_items_id_seq\" RENAME TO \"items_id_seq\"");
    assert(A::StringListAt(rename_statements, 3) == "ALTER TABLE \"_log_legacy_items\" RENAME TO \"_log_items\"");
    assert(A::StringListAt(rename_statements, 4) == "ALTER SEQUENCE \"_log_legacy_items_id_seq\" RENAME TO \"_log_items_id_seq\"");

    let bytea_empty_text = Pg::postgres_bytea_parameter_text("");
    let bytea_sample_text = Pg::postgres_bytea_parameter_text("\x00\x01\x7F\x80\xFF");
    assert(bytea_empty_text == "\\x");
    assert(bytea_sample_text == "\\x00017f80ff");

    let int64_values:   i64[3]  = [0, -7, 9223372036854775807];
    let int32_values:   i32[3]  = [0, -7, 2147483647];
    let float64_values: f64[3]  = [0.0, 1.5, -2.25];
    let float32_values: f32[3]  = [0.0, 1.5, -2.25];
    let bool_values:    bool[2] = [true, false];
    let string_values = A::StringListFrom(["", "NULL", "a,b", "a\"b", "a\\b", " leading "]);
    let byte_values = A::StringListFrom(["", "\x00\x01\xFF"]);
    assert(Pg::Int64ArrayParameterText(int64_values) == "{0,-7,9223372036854775807}");
    assert(Pg::Int32ArrayParameterText(int32_values) == "{0,-7,2147483647}");
    assert(Pg::Float64ArrayParameterText(float64_values) == "{0,1.5,-2.25}");
    assert(Pg::Float32ArrayParameterText(float32_values) == "{0,1.5,-2.25}");
    assert(Pg::BoolArrayParameterText(bool_values) == "{t,f}");
    assert(Pg::StringArrayParameterText(string_values) == "{\"\",\"NULL\",\"a,b\",\"a\\\"b\",\"a\\\\b\",\" leading \"}");
    assert(Pg::ByteaArrayParameterText(byte_values) == "{\"\\\\x\",\"\\\\x0001ff\"}");
    var empty_int64_values: i64[>..] = [];
    assert(Pg::Int64ArrayParameterText(empty_int64_values) == "{}");

    let parsed_json_ints, parsed_json_ints_ok = Pg::JsonIntArrayText("[1,-2,3.9,\"4\",true,false,null]");
    assert(parsed_json_ints_ok && parsed_json_ints.len == 7);
    assert(parsed_json_ints[0] == 1 && parsed_json_ints[1] == -2 && parsed_json_ints[2] == 3);
    assert(parsed_json_ints[3] == 4 && parsed_json_ints[4] == 1 && parsed_json_ints[5] == 0 && parsed_json_ints[6] == 0);
    let large_json_ints, large_json_ints_ok = Pg::JsonIntArrayText("[9007199254740993,9223372036854775807]");
    assert(large_json_ints_ok && large_json_ints.len == 2);
    assert(large_json_ints[0] == 9007199254740993 && large_json_ints[1] == 9223372036854775807);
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

    let plain_url, plain_tls, plain_tls_prefer, plain_tls_allow, plain_ca, plain_url_ok = Pg::parse_connection_url(
        "postgres://gotro@127.0.0.1/gotro?sslmode=disable&application_name=gotro-test");
    assert(plain_url_ok && !plain_tls && !plain_tls_prefer && !plain_tls_allow && plain_ca.len == 0);
    assert(plain_url == "postgres://gotro@127.0.0.1/gotro?application_name=gotro-test");
    let secure_url, secure_tls, secure_tls_prefer, secure_tls_allow, secure_ca, secure_url_ok = Pg::parse_connection_url(
        "postgres://gotro@127.0.0.1/gotro?sslmode=verify-full&sslrootcert=/tmp/root%20ca.pem&application_name=gotro-test");
    assert(secure_url_ok && secure_tls && !secure_tls_prefer && !secure_tls_allow && secure_ca == "/tmp/root ca.pem");
    assert(secure_url == "postgres://gotro@127.0.0.1/gotro?sslrootcert=/tmp/root%20ca.pem&application_name=gotro-test");
    let prefer_url, prefer_tls_required, prefer_tls_prefer, prefer_tls_allow, prefer_ca, prefer_url_ok = Pg::parse_connection_url(
        "postgres://gotro@127.0.0.1/gotro?sslmode=prefer&sslrootcert=/tmp/root%20ca.pem&application_name=gotro-test");
    assert(prefer_url_ok && !prefer_tls_required && prefer_tls_prefer && !prefer_tls_allow && prefer_ca == "/tmp/root ca.pem");
    assert(prefer_url == "postgres://gotro@127.0.0.1/gotro?sslrootcert=/tmp/root%20ca.pem&application_name=gotro-test");
    let allow_url, allow_tls_required, allow_tls_prefer, allow_tls_allow, allow_ca, allow_url_ok = Pg::parse_connection_url(
        "postgres://gotro@127.0.0.1/gotro?sslmode=allow&sslrootcert=/tmp/root%20ca.pem&application_name=gotro-test");
    assert(allow_url_ok && !allow_tls_required && !allow_tls_prefer && allow_tls_allow && allow_ca == "/tmp/root ca.pem");
    assert(allow_url == "postgres://gotro@127.0.0.1/gotro?sslrootcert=/tmp/root%20ca.pem&application_name=gotro-test");
    let _, _, _, _, _, invalid_sslmode_ok = Pg::parse_connection_url(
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

    var timestamp_params = pg::Params { .. };
    let timestamp_any = X::AnyTimestamp(X::Timestamp { UnixSeconds: 1709210096, Nanoseconds: 123456789 });
    let timestamp_bc_any = X::AnyTimestamp(X::Timestamp { UnixSeconds: -62167121755, Nanoseconds: 1000000 });
    assert(Pg::ParamAny(timestamp_params, timestamp_any));
    assert(Pg::ParamAny(timestamp_params, timestamp_bc_any));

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
    assert(!Pg::DebugEnabled(adapter));
    Pg::SetDebug(adapter, true);
    assert(Pg::DebugEnabled(adapter));
    Pg::SetDebug(adapter, false);
    assert(!Pg::DebugEnabled(adapter));
    assert(!Pg::InTransaction(adapter));
    let connect_errors = Pg::Connect(adapter, "postgres://gotro:secret@127.0.0.1:1/gotro?sslmode=disable", 50);
    assert(connect_errors.len > 0);
    let invalid_numeric, invalid_numeric_found, invalid_numeric_errors = Pg::QNumericChecked(adapter, "SELECT 1");
    assert(!invalid_numeric_found && invalid_numeric_errors.len > 0);
    assert(invalid_numeric.kind == Pg::PgNumericKindFinite && invalid_numeric.coefficient.len == 0);

    var query_cache = RamCache::Cache { .. };
    assert(RamCache::Init(query_cache, 60, 1));
    let query_cache_key = Pg::query_cache_key("scores", "answer");
    let query_cache_found_key = Pg::query_cache_found_key(query_cache_key);
    assert(RamCache::SetInt(query_cache, query_cache_key, 42));
    assert(RamCache::SetBool(query_cache, query_cache_found_key, true));
    let query_cache_float_key = Pg::query_cache_key("scores", "float-answer");
    let query_cache_float_found_key = Pg::query_cache_found_key(query_cache_float_key);
    assert(RamCache::SetFloat(query_cache, query_cache_float_key, 1.25));
    assert(RamCache::SetBool(query_cache, query_cache_float_found_key, true));
    let query_cache_bool_key = Pg::query_cache_key("scores", "bool-answer");
    let query_cache_bool_found_key = Pg::query_cache_found_key(query_cache_bool_key);
    assert(RamCache::SetBool(query_cache, query_cache_bool_key, false));
    assert(RamCache::SetBool(query_cache, query_cache_bool_found_key, true));
    let query_cache_str_key = Pg::query_cache_key("scores", "str-answer");
    let query_cache_str_found_key = Pg::query_cache_found_key(query_cache_str_key);
    assert(RamCache::SetStr(query_cache, query_cache_str_key, "cached"));
    assert(RamCache::SetBool(query_cache, query_cache_str_found_key, true));
    var query_cache_int_array_key = Pg::query_cache_key("scores", "shared-array");
    query_cache_int_array_key.append(":int-array");
    let query_cache_int_array_found_key = Pg::query_cache_found_key(query_cache_int_array_key);
    assert(RamCache::SetJsonChecked(query_cache, query_cache_int_array_key, "[1,-2,3]"));
    assert(RamCache::SetBool(query_cache, query_cache_int_array_found_key, true));
    var query_cache_str_array_key = Pg::query_cache_key("scores", "shared-array");
    query_cache_str_array_key.append(":string-array");
    let query_cache_str_array_found_key = Pg::query_cache_found_key(query_cache_str_array_key);
    assert(RamCache::SetJsonChecked(query_cache, query_cache_str_array_key, "[\"alpha\",\"beta\"]"));
    assert(RamCache::SetBool(query_cache, query_cache_str_array_found_key, true));
    var query_cache_str_map_key = Pg::query_cache_key("scores", "shared-array");
    query_cache_str_map_key.append(":string-string-map");
    let query_cache_str_map_found_key = Pg::query_cache_found_key(query_cache_str_map_key);
    assert(RamCache::SetJsonChecked(query_cache, query_cache_str_map_key, "{\"alpha\":\"one\",\"beta\":\"two\"}"));
    assert(RamCache::SetBool(query_cache, query_cache_str_map_found_key, true));
    var query_cache_int_map_key = Pg::query_cache_key("scores", "shared-array");
    query_cache_int_map_key.append(":int-string-map");
    let query_cache_int_map_found_key = Pg::query_cache_found_key(query_cache_int_map_key);
    assert(RamCache::SetJsonChecked(query_cache, query_cache_int_map_key, "{\"-7\":\"negative\",\"0\":\"zero\",\"9\":\"nine\"}"));
    assert(RamCache::SetBool(query_cache, query_cache_int_map_found_key, true));
    let cached_int, cached_int_found, cached_int_errors = Pg::CQInt(query_cache, adapter, "scores", "answer", "SELECT 42::bigint");
    assert(cached_int == 42 && cached_int_found && cached_int_errors.len == 0);
    let cached_float, cached_float_found, cached_float_errors = Pg::CQFloat(query_cache, adapter, "scores", "float-answer", "SELECT 1.25::float8");
    assert(cached_float == 1.25 && cached_float_found && cached_float_errors.len == 0);
    let cached_bool, cached_bool_found, cached_bool_errors = Pg::CQBool(query_cache, adapter, "scores", "bool-answer", "SELECT false");
    assert(!cached_bool && cached_bool_found && cached_bool_errors.len == 0);
    let cached_str, cached_str_found, cached_str_errors = Pg::CQStr(query_cache, adapter, "scores", "str-answer", "SELECT 'cached'::text");
    assert(cached_str == "cached" && cached_str_found && cached_str_errors.len == 0);
    let checked_cached_int, checked_cached_int_found, checked_cached_int_errors = Pg::CQIntChecked(
        query_cache, adapter, "scores", "answer", "SELECT 42::bigint",
    );
    assert(checked_cached_int == 42 && checked_cached_int_found && checked_cached_int_errors.len == 0);
    let checked_cached_float, checked_cached_float_found, checked_cached_float_errors = Pg::CQFloatChecked(
        query_cache, adapter, "scores", "float-answer", "SELECT 1.25::float8",
    );
    assert(checked_cached_float == 1.25 && checked_cached_float_found && checked_cached_float_errors.len == 0);
    let checked_cached_bool, checked_cached_bool_found, checked_cached_bool_errors = Pg::CQBoolChecked(
        query_cache, adapter, "scores", "bool-answer", "SELECT false",
    );
    assert(!checked_cached_bool && checked_cached_bool_found && checked_cached_bool_errors.len == 0);
    let checked_cached_str, checked_cached_str_found, checked_cached_str_errors = Pg::CQStrChecked(
        query_cache, adapter, "scores", "str-answer", "SELECT 'cached'::text",
    );
    assert(checked_cached_str == "cached" && checked_cached_str_found && checked_cached_str_errors.len == 0);
    var custom_int_key = Pg::query_cache_key("custom-ttl", "shared-scalar");
    custom_int_key.append(":ttl:int");
    var custom_float_key = Pg::query_cache_key("custom-ttl", "shared-scalar");
    custom_float_key.append(":ttl:float");
    var custom_bool_key = Pg::query_cache_key("custom-ttl", "shared-scalar");
    custom_bool_key.append(":ttl:bool");
    var custom_str_key = Pg::query_cache_key("custom-ttl", "shared-scalar");
    custom_str_key.append(":ttl:string");
    assert(RamCache::SetValueTTL(query_cache, custom_int_key, Dummy::Int(71), 120));
    assert(RamCache::SetValueTTL(query_cache, Pg::query_cache_found_key(custom_int_key), Dummy::Bool(true), 120));
    assert(RamCache::SetValueTTL(query_cache, custom_float_key, Dummy::Float(2.75), 120));
    assert(RamCache::SetValueTTL(query_cache, Pg::query_cache_found_key(custom_float_key), Dummy::Bool(true), 120));
    assert(RamCache::SetValueTTL(query_cache, custom_bool_key, Dummy::Bool(false), 120));
    assert(RamCache::SetValueTTL(query_cache, Pg::query_cache_found_key(custom_bool_key), Dummy::Bool(true), 120));
    assert(RamCache::SetValueTTL(query_cache, custom_str_key, Dummy::String("custom"), 120));
    assert(RamCache::SetValueTTL(query_cache, Pg::query_cache_found_key(custom_str_key), Dummy::Bool(true), 120));
    let custom_cached_int, custom_cached_int_found, custom_cached_int_errors = Pg::CTQInt(
        query_cache, adapter, 120, "custom-ttl", "shared-scalar", "SELECT 0::bigint",
    );
    assert(custom_cached_int == 71 && custom_cached_int_found && custom_cached_int_errors.len == 0);
    let custom_cached_float, custom_cached_float_found, custom_cached_float_errors = Pg::CTQFloat(
        query_cache, adapter, 120, "custom-ttl", "shared-scalar", "SELECT 0::float8",
    );
    assert(custom_cached_float == 2.75 && custom_cached_float_found && custom_cached_float_errors.len == 0);
    let custom_cached_bool, custom_cached_bool_found, custom_cached_bool_errors = Pg::CTQBool(
        query_cache, adapter, 120, "custom-ttl", "shared-scalar", "SELECT true",
    );
    assert(!custom_cached_bool && custom_cached_bool_found && custom_cached_bool_errors.len == 0);
    let custom_cached_str, custom_cached_str_found, custom_cached_str_errors = Pg::CTQStr(
        query_cache, adapter, 120, "custom-ttl", "shared-scalar", "SELECT 'ignored'::text",
    );
    assert(custom_cached_str == "custom" && custom_cached_str_found && custom_cached_str_errors.len == 0);
    let checked_custom_int, checked_custom_int_found, checked_custom_int_errors = Pg::CTQIntChecked(
        query_cache, adapter, 120, "custom-ttl", "shared-scalar", "SELECT 0::bigint",
    );
    assert(checked_custom_int == 71 && checked_custom_int_found && checked_custom_int_errors.len == 0);
    let checked_custom_float, checked_custom_float_found, checked_custom_float_errors = Pg::CTQFloatChecked(
        query_cache, adapter, 120, "custom-ttl", "shared-scalar", "SELECT 0::float8",
    );
    assert(checked_custom_float == 2.75 && checked_custom_float_found && checked_custom_float_errors.len == 0);
    let checked_custom_bool, checked_custom_bool_found, checked_custom_bool_errors = Pg::CTQBoolChecked(
        query_cache, adapter, 120, "custom-ttl", "shared-scalar", "SELECT true",
    );
    assert(!checked_custom_bool && checked_custom_bool_found && checked_custom_bool_errors.len == 0);
    let checked_custom_str, checked_custom_str_found, checked_custom_str_errors = Pg::CTQStrChecked(
        query_cache, adapter, 120, "custom-ttl", "shared-scalar", "SELECT 'ignored'::text",
    );
    assert(checked_custom_str == "custom" && checked_custom_str_found && checked_custom_str_errors.len == 0);
    let disabled_custom_ttl, disabled_custom_ttl_found, disabled_custom_ttl_errors = Pg::CTQInt(
        query_cache, adapter, 0, "custom-ttl", "shared-scalar", "SELECT 1::bigint",
    );
    assert(!disabled_custom_ttl_found && disabled_custom_ttl_errors.len > 0);
    let disabled_checked_custom_ttl, disabled_checked_custom_ttl_found, disabled_checked_custom_ttl_errors = Pg::CTQIntChecked(
        query_cache, adapter, 0, "custom-ttl", "missing-scalar", "SELECT 1::bigint",
    );
    assert(!disabled_checked_custom_ttl_found && disabled_checked_custom_ttl_errors.len > 0);
    let custom_int_array_key = Pg::query_cache_ttl_key("custom-ttl", "shared-collections", "int-array");
    seed_query_cache_json_ttl(query_cache, custom_int_array_key, "[1,-2,3]", true, 120);
    let custom_int_array, custom_int_array_valid, custom_int_array_errors = Pg::CTQIntArr(
        query_cache, adapter, 120, "custom-ttl", "shared-collections", "SELECT 0::bigint",
    );
    assert(custom_int_array_valid && custom_int_array_errors.len == 0 && custom_int_array.len == 3);
    assert(custom_int_array[0] == 1 && custom_int_array[1] == -2 && custom_int_array[2] == 3);
    let custom_str_array_key = Pg::query_cache_ttl_key("custom-ttl", "shared-collections", "string-array");
    seed_query_cache_json_ttl(query_cache, custom_str_array_key, "[\"alpha\",\"beta\"]", true, 120);
    let custom_str_array, custom_str_array_valid, custom_str_array_errors = Pg::CTQStrArr(
        query_cache, adapter, 120, "custom-ttl", "shared-collections", "SELECT 'ignored'::text",
    );
    assert(custom_str_array_valid && custom_str_array_errors.len == 0 && A::StringListLen(custom_str_array) == 2);
    assert(A::StringListAt(custom_str_array, 0) == "alpha" && A::StringListAt(custom_str_array, 1) == "beta");
    let custom_str_map_key = Pg::query_cache_ttl_key("custom-ttl", "shared-collections", "string-string-map");
    seed_query_cache_json_ttl(query_cache, custom_str_map_key, "{\"alpha\":\"one\"}", true, 120);
    var custom_str_map_storage: u8[>..] = [];
    let custom_str_map, custom_str_map_valid, custom_str_map_errors = Pg::CTQStrStrMap(
        query_cache, adapter, 120, "custom-ttl", "shared-collections", "SELECT 'ignored'::text, 'query'::text",
        custom_str_map_storage,
    );
    assert(custom_str_map_valid && custom_str_map_errors.len == 0 && M::GetOr(custom_str_map, "alpha", "") == "one");
    let custom_int_map_key = Pg::query_cache_ttl_key("custom-ttl", "shared-collections", "int-string-map");
    seed_query_cache_json_ttl(query_cache, custom_int_map_key, "{\"-7\":\"negative\",\"9\":\"nine\"}", true, 120);
    var custom_int_map_storage: u8[>..] = [];
    let custom_int_map, custom_int_map_valid, custom_int_map_errors = Pg::CTQIntStrMap(
        query_cache, adapter, 120, "custom-ttl", "shared-collections", "SELECT 0::bigint, 'ignored'::text",
        custom_int_map_storage,
    );
    assert(custom_int_map_valid && custom_int_map_errors.len == 0);
    assert(M::GetOr(custom_int_map, -7, "") == "negative" && M::GetOr(custom_int_map, 9, "") == "nine");
    let dynamic_rows_key = Pg::query_cache_ttl_key("custom-ttl", "dynamic-rows", "dynamic-row-array");
    seed_query_cache_json_ttl(query_cache, dynamic_rows_key, "[{\"id\":7,\"name\":\"alpha\",\"active\":true}]", true, 120);
    var dynamic_rows = S::JsonTree { .. };
    let dynamic_rows_valid, dynamic_rows_errors = Pg::CQMapArrayTree(
        query_cache, adapter, "custom-ttl", "dynamic-rows", "SELECT 0::bigint", dynamic_rows,
    );
    let dynamic_rows_root = S::JsonTreeRoot(dynamic_rows);
    assert(dynamic_rows_valid && dynamic_rows_errors.len == 0);
    assert(S::JsonTreeKind(dynamic_rows_root) == S::JSON_KIND_ARRAY && S::JsonTreeCount(dynamic_rows_root) == 1);
    let dynamic_row = S::JsonTreeElement(dynamic_rows_root, 0);
    let dynamic_row_id, dynamic_row_id_ok = S::JsonTreeAsInt(S::JsonTreeMember(dynamic_row, "id"));
    let dynamic_row_name, dynamic_row_name_ok = S::JsonTreeAsString(S::JsonTreeMember(dynamic_row, "name"));
    let dynamic_row_active, dynamic_row_active_ok = S::JsonTreeAsBool(S::JsonTreeMember(dynamic_row, "active"));
    assert(dynamic_row_id_ok && dynamic_row_id == 7 && dynamic_row_name_ok && dynamic_row_name == "alpha");
    assert(dynamic_row_active_ok && dynamic_row_active);
    let first_dynamic_map_key = Pg::query_cache_ttl_key("custom-ttl", "dynamic-first", "dynamic-first-map");
    seed_query_cache_json_ttl(query_cache, first_dynamic_map_key, "{\"score\":2.5,\"tags\":[\"a\",\"b\"]}", true, 120);
    var first_dynamic_map = S::JsonTree { .. };
    let first_dynamic_map_valid, first_dynamic_map_errors = Pg::CQFirstMapTree(
        query_cache, adapter, "custom-ttl", "dynamic-first", "SELECT 0::bigint", first_dynamic_map,
    );
    let first_dynamic_root = S::JsonTreeRoot(first_dynamic_map);
    let first_dynamic_score, first_dynamic_score_ok = S::JsonTreeAsFloat(S::JsonTreeMember(first_dynamic_root, "score"));
    assert(first_dynamic_map_valid && first_dynamic_map_errors.len == 0);
    assert(S::JsonTreeKind(first_dynamic_root) == S::JSON_KIND_OBJECT && first_dynamic_score_ok && first_dynamic_score == 2.5);
    let dynamic_map_map_key = Pg::query_cache_ttl_key("custom-ttl", "dynamic-map-map", "dynamic-string-map-map");
    seed_query_cache_json_ttl(query_cache, dynamic_map_map_key, "{\"alpha\":{\"name\":\"one\"}}", true, 120);
    var dynamic_map_map = S::JsonTree { .. };
    let dynamic_map_map_valid, dynamic_map_map_errors = Pg::CQStrMapMapTree(
        query_cache, adapter, "custom-ttl", "dynamic-map-map", "id", "SELECT 0::bigint", dynamic_map_map,
    );
    let dynamic_map_map_root = S::JsonTreeRoot(dynamic_map_map);
    let dynamic_map_entry = S::JsonTreeMember(dynamic_map_map_root, "alpha");
    let dynamic_map_name, dynamic_map_name_ok = S::JsonTreeAsString(S::JsonTreeMember(dynamic_map_entry, "name"));
    assert(dynamic_map_map_valid && dynamic_map_map_errors.len == 0);
    assert(S::JsonTreeKind(dynamic_map_map_root) == S::JSON_KIND_OBJECT && dynamic_map_name_ok && dynamic_map_name == "one");

    let custom_dynamic_rows_key = Pg::query_cache_ttl_key("custom-ttl", "ctq-dynamic-rows", "custom-dynamic-row-array");
    seed_query_cache_json_ttl(query_cache, custom_dynamic_rows_key, "[{\"id\":7,\"name\":\"alpha\"}]", true, 120);
    var custom_dynamic_rows = S::JsonTree { .. };
    let custom_dynamic_rows_valid, custom_dynamic_rows_errors = Pg::CTQMapArrayTree(
        query_cache, adapter, 120, "custom-ttl", "ctq-dynamic-rows", "SELECT 0::bigint", custom_dynamic_rows,
    );
    let custom_dynamic_rows_root = S::JsonTreeRoot(custom_dynamic_rows);
    let custom_dynamic_row = S::JsonTreeElement(custom_dynamic_rows_root, 0);
    let custom_dynamic_row_id, custom_dynamic_row_id_ok = S::JsonTreeAsInt(S::JsonTreeMember(custom_dynamic_row, "id"));
    assert(custom_dynamic_rows_valid && custom_dynamic_rows_errors.len == 0);
    assert(S::JsonTreeCount(custom_dynamic_rows_root) == 1 && custom_dynamic_row_id_ok && custom_dynamic_row_id == 7);

    let custom_dynamic_first_key = Pg::query_cache_ttl_key("custom-ttl", "ctq-dynamic-first", "custom-dynamic-first-map");
    seed_query_cache_json_ttl(query_cache, custom_dynamic_first_key, "{\"score\":3.5}", true, 120);
    var custom_dynamic_first = S::JsonTree { .. };
    let custom_dynamic_first_valid, custom_dynamic_first_errors = Pg::CTQFirstMapTree(
        query_cache, adapter, 120, "custom-ttl", "ctq-dynamic-first", "SELECT 0::bigint", custom_dynamic_first,
    );
    let custom_dynamic_first_root = S::JsonTreeRoot(custom_dynamic_first);
    let custom_dynamic_first_score, custom_dynamic_first_score_ok = S::JsonTreeAsFloat(S::JsonTreeMember(custom_dynamic_first_root, "score"));
    assert(custom_dynamic_first_valid && custom_dynamic_first_errors.len == 0);
    assert(custom_dynamic_first_score_ok && custom_dynamic_first_score == 3.5);

    let custom_dynamic_map_map_key = Pg::query_cache_ttl_key("custom-ttl", "ctq-dynamic-map-map", "custom-dynamic-string-map-map");
    seed_query_cache_json_ttl(query_cache, custom_dynamic_map_map_key, "{\"alpha\":{\"name\":\"one\"}}", true, 120);
    var custom_dynamic_map_map = S::JsonTree { .. };
    let custom_dynamic_map_map_valid, custom_dynamic_map_map_errors = Pg::CTQStrMapMapTree(
        query_cache, adapter, 120, "custom-ttl", "ctq-dynamic-map-map", "id", "SELECT 0::bigint", custom_dynamic_map_map,
    );
    let custom_dynamic_map_map_root = S::JsonTreeRoot(custom_dynamic_map_map);
    let custom_dynamic_map_entry = S::JsonTreeMember(custom_dynamic_map_map_root, "alpha");
    let custom_dynamic_map_name, custom_dynamic_map_name_ok = S::JsonTreeAsString(S::JsonTreeMember(custom_dynamic_map_entry, "name"));
    assert(custom_dynamic_map_map_valid && custom_dynamic_map_map_errors.len == 0);
    assert(custom_dynamic_map_name_ok && custom_dynamic_map_name == "one");

    let disabled_custom_dynamic_key = Pg::query_cache_ttl_key("custom-ttl", "ctq-dynamic-disabled", "custom-dynamic-row-array");
    seed_query_cache_json_ttl(query_cache, disabled_custom_dynamic_key, "[{\"id\":99}]", true, 120);
    var disabled_custom_dynamic = S::JsonTree { .. };
    let disabled_custom_dynamic_valid, disabled_custom_dynamic_errors = Pg::CTQMapArrayTree(
        query_cache, adapter, 0, "custom-ttl", "ctq-dynamic-disabled", "SELECT 0::bigint", disabled_custom_dynamic,
    );
    assert(!disabled_custom_dynamic_valid && disabled_custom_dynamic_errors.len > 0);
    assert(RamCache::GetValue(query_cache, disabled_custom_dynamic_key).kind == Dummy::ValueKindJson);

    let cached_alias_rows_key = Pg::query_cache_ttl_key("cached-alias", "rows", "dynamic-any-row-map");
    seed_query_cache_json_ttl(query_cache, cached_alias_rows_key, "[{\"id\":7}]", true, 120);
    var cached_alias_rows = X::Any { .. };
    let cached_alias_rows_found, cached_alias_rows_errors = Pg::CQMapArrayChecked(
        query_cache, adapter, "cached-alias", "rows", "SELECT 0::bigint", cached_alias_rows,
    );
    let cached_alias_rows_json, cached_alias_rows_json_ok = X::AnyToJson(cached_alias_rows);
    assert(cached_alias_rows_found && cached_alias_rows_errors.len == 0);
    assert(cached_alias_rows_json_ok && cached_alias_rows_json == "[{\"id\":7}]");
    var cached_go_name_rows = X::Any { .. };
    let cached_go_name_rows_found, cached_go_name_rows_errors = Pg::CQMapArray(
        query_cache, adapter, "cached-alias", "rows", "SELECT 0::bigint", cached_go_name_rows,
    );
    let cached_go_name_rows_json, cached_go_name_rows_json_ok = X::AnyToJson(cached_go_name_rows);
    assert(cached_go_name_rows_found && cached_go_name_rows_errors.len == 0);
    assert(cached_go_name_rows_json_ok && cached_go_name_rows_json == "[{\"id\":7}]");

    let cached_alias_first_key = Pg::query_cache_ttl_key("cached-alias", "first", "dynamic-any-first-map");
    seed_query_cache_json_ttl(query_cache, cached_alias_first_key, "{\"score\":2.5}", true, 120);
    var cached_alias_first = X::Any { .. };
    let cached_alias_first_found, cached_alias_first_errors = Pg::CQFirstMapChecked(
        query_cache, adapter, "cached-alias", "first", "SELECT 0::bigint", cached_alias_first,
    );
    let cached_alias_first_json, cached_alias_first_json_ok = X::AnyToJson(cached_alias_first);
    assert(cached_alias_first_found && cached_alias_first_errors.len == 0);
    assert(cached_alias_first_json_ok && cached_alias_first_json == "{\"score\":2.5}");
    var cached_go_name_first = X::Any { .. };
    let cached_go_name_first_found, cached_go_name_first_errors = Pg::CQFirstMap(
        query_cache, adapter, "cached-alias", "first", "SELECT 0::bigint", cached_go_name_first,
    );
    let cached_go_name_first_json, cached_go_name_first_json_ok = X::AnyToJson(cached_go_name_first);
    assert(cached_go_name_first_found && cached_go_name_first_errors.len == 0);
    assert(cached_go_name_first_json_ok && cached_go_name_first_json == "{\"score\":2.5}");

    let cached_alias_map_map_key = Pg::query_cache_ttl_key("cached-alias", "map-map", "dynamic-any-string-map-map");
    seed_query_cache_json_ttl(query_cache, cached_alias_map_map_key, "{\"alpha\":{\"id\":7}}", true, 120);
    var cached_alias_map_map = X::Any { .. };
    let cached_alias_map_map_found, cached_alias_map_map_errors = Pg::CQStrMapMapChecked(
        query_cache, adapter, "cached-alias", "map-map", "id", "SELECT 0::bigint", cached_alias_map_map,
    );
    let cached_alias_map_map_json, cached_alias_map_map_json_ok = X::AnyToJson(cached_alias_map_map);
    assert(cached_alias_map_map_found && cached_alias_map_map_errors.len == 0);
    assert(cached_alias_map_map_json_ok && cached_alias_map_map_json == "{\"alpha\":{\"id\":7}}");
    var cached_go_name_map_map = X::Any { .. };
    let cached_go_name_map_map_found, cached_go_name_map_map_errors = Pg::CQStrMapMap(
        query_cache, adapter, "cached-alias", "map-map", "id", "SELECT 0::bigint", cached_go_name_map_map,
    );
    let cached_go_name_map_map_json, cached_go_name_map_map_json_ok = X::AnyToJson(cached_go_name_map_map);
    assert(cached_go_name_map_map_found && cached_go_name_map_map_errors.len == 0);
    assert(cached_go_name_map_map_json_ok && cached_go_name_map_map_json == "{\"alpha\":{\"id\":7}}");

    let custom_cached_alias_rows_key = Pg::query_cache_ttl_key(
        "cached-alias", "custom-rows", "custom-dynamic-any-row-map",
    );
    seed_query_cache_json_ttl(query_cache, custom_cached_alias_rows_key, "[{\"id\":8}]", true, 120);
    var custom_cached_alias_rows = X::Any { .. };
    let custom_cached_alias_rows_found, custom_cached_alias_rows_errors = Pg::CTQMapArrayChecked(
        query_cache, adapter, 120, "cached-alias", "custom-rows", "SELECT 0::bigint", custom_cached_alias_rows,
    );
    let custom_cached_alias_rows_json, custom_cached_alias_rows_json_ok = X::AnyToJson(custom_cached_alias_rows);
    assert(custom_cached_alias_rows_found && custom_cached_alias_rows_errors.len == 0);
    assert(custom_cached_alias_rows_json_ok && custom_cached_alias_rows_json == "[{\"id\":8}]");
    var custom_cached_go_name_rows = X::Any { .. };
    let custom_cached_go_name_rows_found, custom_cached_go_name_rows_errors = Pg::CTQMapArray(
        query_cache, adapter, 120, "cached-alias", "custom-rows", "SELECT 0::bigint", custom_cached_go_name_rows,
    );
    let custom_cached_go_name_rows_json, custom_cached_go_name_rows_json_ok = X::AnyToJson(custom_cached_go_name_rows);
    assert(custom_cached_go_name_rows_found && custom_cached_go_name_rows_errors.len == 0);
    assert(custom_cached_go_name_rows_json_ok && custom_cached_go_name_rows_json == "[{\"id\":8}]");

    let custom_cached_alias_first_key = Pg::query_cache_ttl_key(
        "cached-alias", "custom-first", "custom-dynamic-any-first-map",
    );
    seed_query_cache_json_ttl(query_cache, custom_cached_alias_first_key, "{\"score\":3.5}", true, 120);
    var custom_cached_alias_first = X::Any { .. };
    let custom_cached_alias_first_found, custom_cached_alias_first_errors = Pg::CTQFirstMapChecked(
        query_cache, adapter, 120, "cached-alias", "custom-first", "SELECT 0::bigint", custom_cached_alias_first,
    );
    let custom_cached_alias_first_json, custom_cached_alias_first_json_ok = X::AnyToJson(custom_cached_alias_first);
    assert(custom_cached_alias_first_found && custom_cached_alias_first_errors.len == 0);
    assert(custom_cached_alias_first_json_ok && custom_cached_alias_first_json == "{\"score\":3.5}");
    var custom_cached_go_name_first = X::Any { .. };
    let custom_cached_go_name_first_found, custom_cached_go_name_first_errors = Pg::CTQFirstMap(
        query_cache, adapter, 120, "cached-alias", "custom-first", "SELECT 0::bigint", custom_cached_go_name_first,
    );
    let custom_cached_go_name_first_json, custom_cached_go_name_first_json_ok = X::AnyToJson(custom_cached_go_name_first);
    assert(custom_cached_go_name_first_found && custom_cached_go_name_first_errors.len == 0);
    assert(custom_cached_go_name_first_json_ok && custom_cached_go_name_first_json == "{\"score\":3.5}");

    let custom_cached_alias_map_map_key = Pg::query_cache_ttl_key(
        "cached-alias", "custom-map-map", "custom-dynamic-any-string-map-map",
    );
    seed_query_cache_json_ttl(query_cache, custom_cached_alias_map_map_key, "{\"beta\":{\"id\":8}}", true, 120);
    var custom_cached_alias_map_map = X::Any { .. };
    let custom_cached_alias_map_map_found, custom_cached_alias_map_map_errors = Pg::CTQStrMapMapChecked(
        query_cache, adapter, 120, "cached-alias", "custom-map-map", "id", "SELECT 0::bigint", custom_cached_alias_map_map,
    );
    let custom_cached_alias_map_map_json, custom_cached_alias_map_map_json_ok = X::AnyToJson(custom_cached_alias_map_map);
    assert(custom_cached_alias_map_map_found && custom_cached_alias_map_map_errors.len == 0);
    assert(custom_cached_alias_map_map_json_ok && custom_cached_alias_map_map_json == "{\"beta\":{\"id\":8}}");
    var custom_cached_go_name_map_map = X::Any { .. };
    let custom_cached_go_name_map_map_found, custom_cached_go_name_map_map_errors = Pg::CTQStrMapMap(
        query_cache, adapter, 120, "cached-alias", "custom-map-map", "id", "SELECT 0::bigint", custom_cached_go_name_map_map,
    );
    let custom_cached_go_name_map_map_json, custom_cached_go_name_map_map_json_ok = X::AnyToJson(custom_cached_go_name_map_map);
    assert(custom_cached_go_name_map_map_found && custom_cached_go_name_map_map_errors.len == 0);
    assert(custom_cached_go_name_map_map_json_ok && custom_cached_go_name_map_map_json == "{\"beta\":{\"id\":8}}");

    let cached_int_array, cached_int_array_valid, cached_int_array_errors = Pg::CQIntArr(query_cache, adapter, "scores", "shared-array", "SELECT 1::bigint");
    assert(cached_int_array_valid && cached_int_array_errors.len == 0);
    assert(cached_int_array.len == 3 && cached_int_array[0] == 1 && cached_int_array[1] == -2 && cached_int_array[2] == 3);
    let cached_str_array, cached_str_array_valid, cached_str_array_errors = Pg::CQStrArr(query_cache, adapter, "scores", "shared-array", "SELECT 'alpha'::text");
    assert(cached_str_array_valid && cached_str_array_errors.len == 0);
    assert(A::StringListLen(cached_str_array) == 2);
    assert(A::StringListAt(cached_str_array, 0) == "alpha" && A::StringListAt(cached_str_array, 1) == "beta");
    var cached_str_map_storage: u8[>..] = [];
    let cached_str_map, cached_str_map_valid, cached_str_map_errors = Pg::CQStrStrMap(
        query_cache, adapter, "scores", "shared-array", "SELECT 'alpha'::text, 'one'::text", cached_str_map_storage,
    );
    assert(cached_str_map_valid && cached_str_map_errors.len == 0 && cached_str_map_storage.len > 0);
    assert(M::GetOr(cached_str_map, "alpha", "") == "one" && M::GetOr(cached_str_map, "beta", "") == "two");
    var cached_int_map_storage: u8[>..] = [];
    let cached_int_map, cached_int_map_valid, cached_int_map_errors = Pg::CQIntStrMap(
        query_cache, adapter, "scores", "shared-array", "SELECT 7::bigint, 'seven'::text", cached_int_map_storage,
    );
    assert(cached_int_map_valid && cached_int_map_errors.len == 0 && cached_int_map_storage.len > 0);
    assert(M::GetOr(cached_int_map, -7, "") == "negative" && M::GetOr(cached_int_map, 0, "") == "zero");
    assert(M::GetOr(cached_int_map, 9, "") == "nine");
    let checked_cached_int_array, checked_cached_int_array_valid, checked_cached_int_array_errors = Pg::CQIntArrChecked(
        query_cache, adapter, "scores", "shared-array", "SELECT 1::bigint",
    );
    assert(checked_cached_int_array_valid && checked_cached_int_array_errors.len == 0);
    assert(checked_cached_int_array.len == 3 && checked_cached_int_array[1] == -2);
    let checked_cached_str_array, checked_cached_str_array_valid, checked_cached_str_array_errors = Pg::CQStrArrChecked(
        query_cache, adapter, "scores", "shared-array", "SELECT 'alpha'::text",
    );
    assert(checked_cached_str_array_valid && checked_cached_str_array_errors.len == 0);
    assert(A::StringListLen(checked_cached_str_array) == 2 && A::StringListAt(checked_cached_str_array, 1) == "beta");
    var checked_cached_str_map_storage: u8[>..] = [];
    let checked_cached_str_map, checked_cached_str_map_valid, checked_cached_str_map_errors = Pg::CQStrStrMapChecked(
        query_cache, adapter, "scores", "shared-array", "SELECT 'alpha'::text, 'one'::text", checked_cached_str_map_storage,
    );
    assert(checked_cached_str_map_valid && checked_cached_str_map_errors.len == 0);
    assert(M::GetOr(checked_cached_str_map, "beta", "") == "two");
    var checked_cached_int_map_storage: u8[>..] = [];
    let checked_cached_int_map, checked_cached_int_map_valid, checked_cached_int_map_errors = Pg::CQIntStrMapChecked(
        query_cache, adapter, "scores", "shared-array", "SELECT 7::bigint, 'seven'::text", checked_cached_int_map_storage,
    );
    assert(checked_cached_int_map_valid && checked_cached_int_map_errors.len == 0);
    assert(M::GetOr(checked_cached_int_map, 9, "") == "nine");

    let custom_cached_array_ttl = Pg::query_cache_ttl_key("custom-ttl", "shared-collections", "int-array");
    assert(Pg::query_cache_set_json_ttl(query_cache, custom_cached_array_ttl, "[5,8,13]", true, 120));
    let custom_cached_str_array_ttl = Pg::query_cache_ttl_key("custom-ttl", "shared-collections", "string-array");
    assert(Pg::query_cache_set_json_ttl(query_cache, custom_cached_str_array_ttl, "[\"one\",\"two\"]", true, 120));
    let custom_cached_str_map_ttl = Pg::query_cache_ttl_key("custom-ttl", "shared-collections", "string-string-map");
    assert(Pg::query_cache_set_json_ttl(query_cache, custom_cached_str_map_ttl, "{\"one\":\"first\",\"two\":\"second\"}", true, 120));
    let custom_cached_int_map_ttl = Pg::query_cache_ttl_key("custom-ttl", "shared-collections", "int-string-map");
    assert(Pg::query_cache_set_json_ttl(query_cache, custom_cached_int_map_ttl, "{\"5\":\"five\",\"8\":\"eight\"}", true, 120));
    let custom_checked_int_array, custom_checked_int_array_valid, custom_checked_int_array_errors = Pg::CTQIntArrChecked(
        query_cache, adapter, 120, "custom-ttl", "shared-collections", "SELECT 0::bigint",
    );
    assert(custom_checked_int_array_valid && custom_checked_int_array_errors.len == 0);
    assert(custom_checked_int_array.len == 3 && custom_checked_int_array[2] == 13);
    let custom_checked_str_array, custom_checked_str_array_valid, custom_checked_str_array_errors = Pg::CTQStrArrChecked(
        query_cache, adapter, 120, "custom-ttl", "shared-collections", "SELECT 'ignored'::text",
    );
    assert(custom_checked_str_array_valid && custom_checked_str_array_errors.len == 0);
    assert(A::StringListLen(custom_checked_str_array) == 2 && A::StringListAt(custom_checked_str_array, 0) == "one");
    var custom_checked_str_map_storage: u8[>..] = [];
    let custom_checked_str_map, custom_checked_str_map_valid, custom_checked_str_map_errors = Pg::CTQStrStrMapChecked(
        query_cache, adapter, 120, "custom-ttl", "shared-collections", "SELECT 'x'::text, 'ignored'::text", custom_checked_str_map_storage,
    );
    assert(custom_checked_str_map_valid && custom_checked_str_map_errors.len == 0);
    assert(M::GetOr(custom_checked_str_map, "two", "") == "second");
    var custom_checked_int_map_storage: u8[>..] = [];
    let custom_checked_int_map, custom_checked_int_map_valid, custom_checked_int_map_errors = Pg::CTQIntStrMapChecked(
        query_cache, adapter, 120, "custom-ttl", "shared-collections", "SELECT 0::bigint, 'ignored'::text", custom_checked_int_map_storage,
    );
    assert(custom_checked_int_map_valid && custom_checked_int_map_errors.len == 0);
    assert(M::GetOr(custom_checked_int_map, 8, "") == "eight");
    Pg::DeleteCachedQuery(query_cache, "scores", "shared-array");
    assert(RamCache::GetValue(query_cache, query_cache_int_array_key).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(query_cache, query_cache_int_array_found_key).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(query_cache, query_cache_str_array_key).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(query_cache, query_cache_str_array_found_key).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(query_cache, query_cache_str_map_key).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(query_cache, query_cache_str_map_found_key).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(query_cache, query_cache_int_map_key).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(query_cache, query_cache_int_map_found_key).kind == Dummy::ValueKindMissing);
    assert(RamCache::SetJsonChecked(query_cache, query_cache_int_array_key, "[1,-2,3]"));
    assert(RamCache::SetBool(query_cache, query_cache_int_array_found_key, true));
    assert(RamCache::SetJsonChecked(query_cache, query_cache_str_array_key, "[\"alpha\",\"beta\"]"));
    assert(RamCache::SetBool(query_cache, query_cache_str_array_found_key, true));
    assert(RamCache::SetJsonChecked(query_cache, query_cache_str_map_key, "{\"alpha\":\"one\",\"beta\":\"two\"}"));
    assert(RamCache::SetBool(query_cache, query_cache_str_map_found_key, true));
    assert(RamCache::SetJsonChecked(query_cache, query_cache_int_map_key, "{\"-7\":\"negative\",\"0\":\"zero\",\"9\":\"nine\"}"));
    assert(RamCache::SetBool(query_cache, query_cache_int_map_found_key, true));
    Pg::DeleteCachedQuery(query_cache, "scores", "answer");
    assert(RamCache::GetValue(query_cache, query_cache_key).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(query_cache, query_cache_found_key).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(query_cache, query_cache_float_key).kind == Dummy::ValueKindFloat);
    assert(RamCache::GetValue(query_cache, query_cache_bool_key).kind == Dummy::ValueKindBool);
    assert(RamCache::GetValue(query_cache, query_cache_str_key).kind == Dummy::ValueKindString);
    assert(RamCache::GetValue(query_cache, query_cache_int_array_key).kind == Dummy::ValueKindJson);
    assert(RamCache::GetValue(query_cache, query_cache_str_array_key).kind == Dummy::ValueKindJson);
    assert(RamCache::GetValue(query_cache, query_cache_str_map_key).kind == Dummy::ValueKindJson);
    assert(RamCache::GetValue(query_cache, query_cache_int_map_key).kind == Dummy::ValueKindJson);
    let deleted_int, deleted_int_found, deleted_int_errors = Pg::CQInt(query_cache, adapter, "scores", "answer", "SELECT 42::bigint");
    assert(!deleted_int_found && deleted_int_errors.len > 0);
    assert(RamCache::GetValue(query_cache, query_cache_key).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(query_cache, query_cache_found_key).kind == Dummy::ValueKindMissing);
    assert(RamCache::SetInt(query_cache, query_cache_key, 42));
    assert(RamCache::SetBool(query_cache, query_cache_found_key, true));
    let invalidated_count = Pg::InvalidateQueryBucket(query_cache, "scores");
    assert(invalidated_count == 16);
    assert(RamCache::GetValue(query_cache, query_cache_key).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(query_cache, query_cache_found_key).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(query_cache, query_cache_float_key).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(query_cache, query_cache_float_found_key).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(query_cache, query_cache_bool_key).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(query_cache, query_cache_bool_found_key).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(query_cache, query_cache_str_key).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(query_cache, query_cache_str_found_key).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(query_cache, query_cache_int_array_key).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(query_cache, query_cache_int_array_found_key).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(query_cache, query_cache_str_array_key).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(query_cache, query_cache_str_array_found_key).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(query_cache, query_cache_str_map_key).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(query_cache, query_cache_str_map_found_key).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(query_cache, query_cache_int_map_key).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(query_cache, query_cache_int_map_found_key).kind == Dummy::ValueKindMissing);
    let invalidated_int, invalidated_int_found, invalidated_int_errors = Pg::CQInt(query_cache, adapter, "scores", "answer", "SELECT 42::bigint");
    assert(!invalidated_int_found && invalidated_int_errors.len > 0);

    let cross_bucket_key = "cross-bucket-cache-key";
    let cross_bucket_a_key = Pg::query_cache_key("cross-bucket-a", cross_bucket_key);
    let cross_bucket_a_found = str(cross_bucket_a_key, ":found");
    let cross_bucket_b_key = Pg::query_cache_key("cross-bucket-b", cross_bucket_key);
    let cross_bucket_b_found = str(cross_bucket_b_key, ":found");
    let cross_bucket_ttl_key = Pg::query_cache_ttl_key("cross-bucket-a", cross_bucket_key, "int");
    let cross_bucket_ttl_found = str(cross_bucket_ttl_key, ":found");
    let cross_bucket_suffix_key = Pg::query_cache_key("cross-bucket-a", str(cross_bucket_key, "-suffix"));
    let cross_bucket_decoy_name = str("bucket:v:", cross_bucket_key.len, ":", cross_bucket_key);
    let cross_bucket_decoy_key = Pg::query_cache_key(cross_bucket_decoy_name, "unrelated");
    assert(RamCache::SetInt(query_cache, cross_bucket_key, 1));
    assert(RamCache::SetInt(query_cache, cross_bucket_a_key, 2));
    assert(RamCache::SetBool(query_cache, cross_bucket_a_found, true));
    assert(RamCache::SetInt(query_cache, cross_bucket_b_key, 3));
    assert(RamCache::SetBool(query_cache, cross_bucket_b_found, true));
    assert(RamCache::SetValueTTL(query_cache, cross_bucket_ttl_key, Dummy::Int(4), 120));
    assert(RamCache::SetValueTTL(query_cache, cross_bucket_ttl_found, Dummy::Bool(true), 120));
    assert(RamCache::SetInt(query_cache, cross_bucket_suffix_key, 5));
    assert(RamCache::SetInt(query_cache, cross_bucket_decoy_key, 6));
    let cross_bucket_deleted = Pg::DeleteCachedQueriesByKey(query_cache, cross_bucket_key);
    assert(cross_bucket_deleted == 7);
    assert(RamCache::GetValue(query_cache, cross_bucket_key).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(query_cache, cross_bucket_a_key).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(query_cache, cross_bucket_a_found).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(query_cache, cross_bucket_b_key).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(query_cache, cross_bucket_b_found).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(query_cache, cross_bucket_ttl_key).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(query_cache, cross_bucket_ttl_found).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(query_cache, cross_bucket_suffix_key).kind == Dummy::ValueKindInt);
    assert(RamCache::GetValue(query_cache, cross_bucket_decoy_key).kind == Dummy::ValueKindInt);

    let _, exec_errors = Pg::Exec(adapter, "SELECT 1");
    assert(exec_errors.len > 0);

    let _, int_array_ok, int_array_errors = Pg::QIntArr(adapter, "SELECT 1");
    let _, string_array_ok, string_array_errors = Pg::QStrArr(adapter, "SELECT 'one'");
    let _, json_int_array_ok, json_int_array_errors = Pg::QJsonIntArr(adapter, "SELECT '[1,2]'");
    let _, checked_int_array_ok, checked_int_array_errors = Pg::QIntArrChecked(adapter, "SELECT 1");
    let _, checked_string_array_ok, checked_string_array_errors = Pg::QStrArrChecked(adapter, "SELECT 'one'");
    let _, checked_json_int_array_ok, checked_json_int_array_errors = Pg::QJsonIntArrChecked(
        adapter, "SELECT '[1,2]'",
    );
    let _, checked_first_string_array_found, checked_first_string_array_valid, checked_first_string_array_errors =
        Pg::QFirstStrArrChecked(adapter, "SELECT 'one'");
    var json_int_params = pg::Params { .. };
    pg::param(json_int_params, "[1,2]");
    let _, bound_json_int_array_ok, bound_json_int_array_errors = Pg::QJsonIntArr(adapter, "SELECT $1::text", json_int_params);
    let _, checked_bound_int_array_ok, checked_bound_int_array_errors = Pg::QIntArrChecked(
        adapter, "SELECT $1::bigint", json_int_params,
    );
    let _, checked_bound_string_array_ok, checked_bound_string_array_errors = Pg::QStrArrChecked(
        adapter, "SELECT $1::text", json_int_params,
    );
    let _, checked_bound_json_int_array_ok, checked_bound_json_int_array_errors = Pg::QJsonIntArrChecked(
        adapter, "SELECT $1::text", json_int_params,
    );
    let _, checked_first_string_params_found, checked_first_string_params_valid, checked_first_string_params_errors =
        Pg::QFirstStrArrChecked(adapter, "SELECT $1::text", json_int_params);
    assert(!int_array_ok && int_array_errors.len > 0);
    assert(!string_array_ok && string_array_errors.len > 0);
    assert(!json_int_array_ok && json_int_array_errors.len > 0);
    assert(!bound_json_int_array_ok && bound_json_int_array_errors.len > 0);
    assert(!checked_int_array_ok && checked_int_array_errors.len > 0);
    assert(!checked_string_array_ok && checked_string_array_errors.len > 0);
    assert(!checked_json_int_array_ok && checked_json_int_array_errors.len > 0);
    assert(!checked_first_string_array_found && !checked_first_string_array_valid && checked_first_string_array_errors.len > 0);
    assert(!checked_bound_int_array_ok && checked_bound_int_array_errors.len > 0);
    assert(!checked_bound_string_array_ok && checked_bound_string_array_errors.len > 0);
    assert(!checked_bound_json_int_array_ok && checked_bound_json_int_array_errors.len > 0);
    assert(!checked_first_string_params_found && !checked_first_string_params_valid && checked_first_string_params_errors.len > 0);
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
    let _, _, checked_int_str_ok, checked_int_str_errors = Pg::QIntStrChecked(adapter, "SELECT 1, 'one'");
    let _, _, checked_str_int_ok, checked_str_int_errors = Pg::QStrIntChecked(adapter, "SELECT 'one', 1");
    let _, _, checked_str_str_ok, checked_str_str_errors = Pg::QStrStrChecked(adapter, "SELECT 'one', 'two'");
    let _, _, checked_bound_int_str_ok, checked_bound_int_str_errors = Pg::QIntStrChecked(
        adapter, "SELECT $1::bigint, $2::text", tuple_query_params,
    );
    let _, _, checked_bound_str_int_ok, checked_bound_str_int_errors = Pg::QStrIntChecked(
        adapter, "SELECT $1::text, $2::bigint", tuple_str_int_params,
    );
    let _, _, checked_bound_str_str_ok, checked_bound_str_str_errors = Pg::QStrStrChecked(
        adapter, "SELECT $1::text, $2::text", tuple_str_str_params,
    );
    assert(!int_str_ok && int_str_errors.len > 0 && !str_int_ok && str_int_errors.len > 0 && !str_str_ok && str_str_errors.len > 0);
    assert(!bound_int_str_ok && bound_int_str_errors.len > 0 && !bound_str_int_ok && bound_str_int_errors.len > 0 && !bound_str_str_ok && bound_str_str_errors.len > 0);
    assert(!checked_int_str_ok && checked_int_str_errors.len > 0 && !checked_str_int_ok && checked_str_int_errors.len > 0);
    assert(!checked_str_str_ok && checked_str_str_errors.len > 0);
    assert(!checked_bound_int_str_ok && checked_bound_int_str_errors.len > 0);
    assert(!checked_bound_str_int_ok && checked_bound_str_int_errors.len > 0);
    assert(!checked_bound_str_str_ok && checked_bound_str_str_errors.len > 0);
    var count_int_params = pg::Params { .. };
    pg::param(count_int_params, 7);
    var count_str_params = pg::Params { .. };
    pg::param(count_str_params, "seven");
    let _, int_count_ok, int_count_errors = Pg::QIntCountMap(adapter, "SELECT 1");
    var str_count_storage: u8[>..] = [];
    let _, str_count_ok, str_count_errors = Pg::QStrCountMap(adapter, "SELECT 'one'", str_count_storage);
    let _, bound_int_count_ok, bound_int_count_errors = Pg::QIntCountMap(adapter, "SELECT $1::bigint", count_int_params);
    var bound_str_count_storage: u8[>..] = [];
    let _, bound_str_count_ok, bound_str_count_errors = Pg::QStrCountMap(adapter, "SELECT $1::text", count_str_params, bound_str_count_storage);
    assert(!int_count_ok && int_count_errors.len > 0 && !str_count_ok && str_count_errors.len > 0);
    assert(!bound_int_count_ok && bound_int_count_errors.len > 0 && !bound_str_count_ok && bound_str_count_errors.len > 0);
    let _, int_set_ok, int_set_errors = Pg::QIntBoolMap(adapter, "SELECT 1");
    var str_set_storage: u8[>..] = [];
    let _, str_set_ok, str_set_errors = Pg::QStrBoolMap(adapter, "SELECT 'one'", str_set_storage);
    let _, bound_int_set_ok, bound_int_set_errors = Pg::QIntBoolMap(adapter, "SELECT $1::bigint", count_int_params);
    var bound_str_set_storage: u8[>..] = [];
    let _, bound_str_set_ok, bound_str_set_errors = Pg::QStrBoolMap(adapter, "SELECT $1::text", count_str_params, bound_str_set_storage);
    let _, checked_int_count_ok, checked_int_count_errors = Pg::QIntCountMapChecked(adapter, "SELECT 1");
    let _, checked_bound_int_count_ok, checked_bound_int_count_errors = Pg::QIntCountMapChecked(
        adapter, "SELECT $1::bigint", count_int_params,
    );
    var checked_str_count_storage: u8[>..] = [];
    let _, checked_str_count_ok, checked_str_count_errors = Pg::QStrCountMapChecked(
        adapter, "SELECT 'one'", checked_str_count_storage,
    );
    var checked_bound_str_count_storage: u8[>..] = [];
    let _, checked_bound_str_count_ok, checked_bound_str_count_errors = Pg::QStrCountMapChecked(
        adapter, "SELECT $1::text", count_str_params, checked_bound_str_count_storage,
    );
    let _, checked_int_set_ok, checked_int_set_errors = Pg::QIntBoolMapChecked(adapter, "SELECT 1");
    let _, checked_bound_int_set_ok, checked_bound_int_set_errors = Pg::QIntBoolMapChecked(
        adapter, "SELECT $1::bigint", count_int_params,
    );
    var checked_str_set_storage: u8[>..] = [];
    let _, checked_str_set_ok, checked_str_set_errors = Pg::QStrBoolMapChecked(
        adapter, "SELECT 'one'", checked_str_set_storage,
    );
    var checked_bound_str_set_storage: u8[>..] = [];
    let _, checked_bound_str_set_ok, checked_bound_str_set_errors = Pg::QStrBoolMapChecked(
        adapter, "SELECT $1::text", count_str_params, checked_bound_str_set_storage,
    );
    assert(!int_set_ok && int_set_errors.len > 0 && !str_set_ok && str_set_errors.len > 0);
    assert(!bound_int_set_ok && bound_int_set_errors.len > 0 && !bound_str_set_ok && bound_str_set_errors.len > 0);
    assert(!checked_int_count_ok && checked_int_count_errors.len > 0);
    assert(!checked_bound_int_count_ok && checked_bound_int_count_errors.len > 0);
    assert(!checked_str_count_ok && checked_str_count_errors.len > 0);
    assert(!checked_bound_str_count_ok && checked_bound_str_count_errors.len > 0);
    assert(!checked_int_set_ok && checked_int_set_errors.len > 0);
    assert(!checked_bound_int_set_ok && checked_bound_int_set_errors.len > 0);
    assert(!checked_str_set_ok && checked_str_set_errors.len > 0);
    assert(!checked_bound_str_set_ok && checked_bound_str_set_errors.len > 0);
    let _, int_int_map_ok, int_int_map_errors = Pg::QIntIntMap(adapter, "SELECT 1, 2");
    let _, bound_int_int_map_ok, bound_int_int_map_errors = Pg::QIntIntMap(adapter, "SELECT $1::bigint, $2::bigint", tuple_query_params);
    var int_text_map_storage: u8[>..] = [];
    let _, int_text_map_ok, int_text_map_errors = Pg::QIntStrMap(adapter, "SELECT 1, 'one'", int_text_map_storage);
    var bound_int_text_map_storage: u8[>..] = [];
    let _, bound_int_text_map_ok, bound_int_text_map_errors = Pg::QIntStrMap(adapter, "SELECT $1::bigint, $2::text", tuple_query_params, bound_int_text_map_storage);
    var text_text_map_storage: u8[>..] = [];
    let _, text_text_map_ok, text_text_map_errors = Pg::QStrStrMap(adapter, "SELECT 'one', 'two'", text_text_map_storage);
    var bound_text_text_map_storage: u8[>..] = [];
    let _, bound_text_text_map_ok, bound_text_text_map_errors = Pg::QStrStrMap(adapter, "SELECT $1::text, $2::text", tuple_str_str_params, bound_text_text_map_storage);
    var text_int_map_storage: u8[>..] = [];
    let _, text_int_map_ok, text_int_map_errors = Pg::QStrIntMap(adapter, "SELECT 'one', 2", text_int_map_storage);
    var bound_text_int_map_storage: u8[>..] = [];
    let _, bound_text_int_map_ok, bound_text_int_map_errors = Pg::QStrIntMap(adapter, "SELECT $1::text, $2::bigint", tuple_str_int_params, bound_text_int_map_storage);
    let _, checked_int_int_map_ok, checked_int_int_map_errors = Pg::QIntIntMapChecked(adapter, "SELECT 1, 2");
    let _, checked_bound_int_int_map_ok, checked_bound_int_int_map_errors = Pg::QIntIntMapChecked(
        adapter, "SELECT $1::bigint, $2::bigint", tuple_query_params,
    );
    var checked_int_text_map_storage: u8[>..] = [];
    let _, checked_int_text_map_ok, checked_int_text_map_errors = Pg::QIntStrMapChecked(
        adapter, "SELECT 1, 'one'", checked_int_text_map_storage,
    );
    var checked_bound_int_text_map_storage: u8[>..] = [];
    let _, checked_bound_int_text_map_ok, checked_bound_int_text_map_errors = Pg::QIntStrMapChecked(
        adapter, "SELECT $1::bigint, $2::text", tuple_query_params, checked_bound_int_text_map_storage,
    );
    var checked_text_int_map_storage: u8[>..] = [];
    let _, checked_text_int_map_ok, checked_text_int_map_errors = Pg::QStrIntMapChecked(
        adapter, "SELECT 'one', 2", checked_text_int_map_storage,
    );
    var checked_bound_text_int_map_storage: u8[>..] = [];
    let _, checked_bound_text_int_map_ok, checked_bound_text_int_map_errors = Pg::QStrIntMapChecked(
        adapter, "SELECT $1::text, $2::bigint", tuple_str_int_params, checked_bound_text_int_map_storage,
    );
    var checked_text_text_map_storage: u8[>..] = [];
    let _, checked_text_text_map_ok, checked_text_text_map_errors = Pg::QStrStrMapChecked(
        adapter, "SELECT 'one', 'two'", checked_text_text_map_storage,
    );
    var checked_bound_text_text_map_storage: u8[>..] = [];
    let _, checked_bound_text_text_map_ok, checked_bound_text_text_map_errors = Pg::QStrStrMapChecked(
        adapter, "SELECT $1::text, $2::text", tuple_str_str_params, checked_bound_text_text_map_storage,
    );
    assert(!int_int_map_ok && int_int_map_errors.len > 0 && !bound_int_int_map_ok && bound_int_int_map_errors.len > 0);
    assert(!int_text_map_ok && int_text_map_errors.len > 0 && !bound_int_text_map_ok && bound_int_text_map_errors.len > 0);
    assert(!text_text_map_ok && text_text_map_errors.len > 0 && !bound_text_text_map_ok && bound_text_text_map_errors.len > 0);
    assert(!text_int_map_ok && text_int_map_errors.len > 0 && !bound_text_int_map_ok && bound_text_int_map_errors.len > 0);
    assert(!checked_int_int_map_ok && checked_int_int_map_errors.len > 0);
    assert(!checked_bound_int_int_map_ok && checked_bound_int_int_map_errors.len > 0);
    assert(!checked_int_text_map_ok && checked_int_text_map_errors.len > 0);
    assert(!checked_bound_int_text_map_ok && checked_bound_int_text_map_errors.len > 0);
    assert(!checked_text_int_map_ok && checked_text_int_map_errors.len > 0);
    assert(!checked_bound_text_int_map_ok && checked_bound_text_int_map_errors.len > 0);
    assert(!checked_text_text_map_ok && checked_text_text_map_errors.len > 0);
    assert(!checked_bound_text_text_map_ok && checked_bound_text_text_map_errors.len > 0);
    var checked_dynamic_projection = X::AnyNull();
    let checked_array_ok, checked_array_errors = Pg::QArrayChecked(
        adapter, "SELECT 1", checked_dynamic_projection,
    );
    let checked_bound_array_ok, checked_bound_array_errors = Pg::QArrayChecked(
        adapter, "SELECT $1::text", tuple_query_params, checked_dynamic_projection,
    );
    let checked_first_map_ok, checked_first_map_errors = Pg::QFirstMapChecked(
        adapter, "SELECT 1", checked_dynamic_projection,
    );
    let checked_bound_first_map_ok, checked_bound_first_map_errors = Pg::QFirstMapChecked(
        adapter, "SELECT $1::text", tuple_query_params, checked_dynamic_projection,
    );
    let checked_first_array_ok, checked_first_array_errors = Pg::QFirstArrayChecked(
        adapter, "SELECT 1", checked_dynamic_projection,
    );
    let checked_bound_first_array_ok, checked_bound_first_array_errors = Pg::QFirstArrayChecked(
        adapter, "SELECT $1::text", tuple_query_params, checked_dynamic_projection,
    );
    let checked_map_array_ok, checked_map_array_errors = Pg::QMapArrayChecked(
        adapter, "SELECT 1", checked_dynamic_projection,
    );
    let checked_bound_map_array_ok, checked_bound_map_array_errors = Pg::QMapArrayChecked(
        adapter, "SELECT $1::text", tuple_query_params, checked_dynamic_projection,
    );
    let checked_indexed_array_map_ok, checked_indexed_array_map_errors = Pg::QStrIdxArrMapChecked(
        adapter, 0, "SELECT 1", checked_dynamic_projection,
    );
    let checked_bound_indexed_array_map_ok, checked_bound_indexed_array_map_errors = Pg::QStrIdxArrMapChecked(
        adapter, 0, "SELECT $1::text", tuple_query_params, checked_dynamic_projection,
    );
    let checked_shifted_array_map_ok, checked_shifted_array_map_errors = Pg::QStrShiftArrMapChecked(
        adapter, "SELECT 1", checked_dynamic_projection,
    );
    let checked_bound_shifted_array_map_ok, checked_bound_shifted_array_map_errors = Pg::QStrShiftArrMapChecked(
        adapter, "SELECT $1::text", tuple_query_params, checked_dynamic_projection,
    );
    let checked_array_map_ok, checked_array_map_errors = Pg::QStrArrMapChecked(
        adapter, "SELECT 1", checked_dynamic_projection,
    );
    let checked_bound_array_map_ok, checked_bound_array_map_errors = Pg::QStrArrMapChecked(
        adapter, "SELECT $1::text", tuple_query_params, checked_dynamic_projection,
    );
    let checked_map_map_ok, checked_map_map_errors = Pg::QStrMapMapChecked(
        adapter, "id", "SELECT 1", checked_dynamic_projection,
    );
    let checked_bound_map_map_ok, checked_bound_map_map_errors = Pg::QStrMapMapChecked(
        adapter, "id", "SELECT $1::text", tuple_query_params, checked_dynamic_projection,
    );
    assert(!checked_array_ok && checked_array_errors.len > 0);
    assert(!checked_bound_array_ok && checked_bound_array_errors.len > 0);
    assert(!checked_first_map_ok && checked_first_map_errors.len > 0);
    assert(!checked_bound_first_map_ok && checked_bound_first_map_errors.len > 0);
    assert(!checked_first_array_ok && checked_first_array_errors.len > 0);
    assert(!checked_bound_first_array_ok && checked_bound_first_array_errors.len > 0);
    assert(!checked_map_array_ok && checked_map_array_errors.len > 0);
    assert(!checked_bound_map_array_ok && checked_bound_map_array_errors.len > 0);
    assert(!checked_indexed_array_map_ok && checked_indexed_array_map_errors.len > 0);
    assert(!checked_bound_indexed_array_map_ok && checked_bound_indexed_array_map_errors.len > 0);
    assert(!checked_shifted_array_map_ok && checked_shifted_array_map_errors.len > 0);
    assert(!checked_bound_shifted_array_map_ok && checked_bound_shifted_array_map_errors.len > 0);
    assert(!checked_array_map_ok && checked_array_map_errors.len > 0);
    assert(!checked_bound_array_map_ok && checked_bound_array_map_errors.len > 0);
    assert(!checked_map_map_ok && checked_map_map_errors.len > 0);
    assert(!checked_bound_map_map_ok && checked_bound_map_map_errors.len > 0);
    var go_named_dynamic_projection = X::AnyNull();
    let go_named_array_ok, go_named_array_errors = Pg::QArray(adapter, "SELECT 1", go_named_dynamic_projection);
    let go_named_bound_array_ok, go_named_bound_array_errors = Pg::QArray(
        adapter, "SELECT $1::text", tuple_query_params, go_named_dynamic_projection,
    );
    let go_named_first_map_ok, go_named_first_map_errors = Pg::QFirstMap(
        adapter, "SELECT 1", go_named_dynamic_projection,
    );
    let go_named_bound_first_map_ok, go_named_bound_first_map_errors = Pg::QFirstMap(
        adapter, "SELECT $1::text", tuple_query_params, go_named_dynamic_projection,
    );
    let go_named_first_array_ok, go_named_first_array_errors = Pg::QFirstArray(
        adapter, "SELECT 1", go_named_dynamic_projection,
    );
    let go_named_bound_first_array_ok, go_named_bound_first_array_errors = Pg::QFirstArray(
        adapter, "SELECT $1::text", tuple_query_params, go_named_dynamic_projection,
    );
    let go_named_map_array_ok, go_named_map_array_errors = Pg::QMapArray(
        adapter, "SELECT 1", go_named_dynamic_projection,
    );
    let go_named_bound_map_array_ok, go_named_bound_map_array_errors = Pg::QMapArray(
        adapter, "SELECT $1::text", tuple_query_params, go_named_dynamic_projection,
    );
    let go_named_indexed_map_ok, go_named_indexed_map_errors = Pg::QStrIdxArrMap(
        adapter, 0, "SELECT 1", go_named_dynamic_projection,
    );
    let go_named_bound_indexed_map_ok, go_named_bound_indexed_map_errors = Pg::QStrIdxArrMap(
        adapter, 0, "SELECT $1::text", tuple_query_params, go_named_dynamic_projection,
    );
    let go_named_shifted_map_ok, go_named_shifted_map_errors = Pg::QStrShiftArrMap(
        adapter, "SELECT 1", go_named_dynamic_projection,
    );
    let go_named_bound_shifted_map_ok, go_named_bound_shifted_map_errors = Pg::QStrShiftArrMap(
        adapter, "SELECT $1::text", tuple_query_params, go_named_dynamic_projection,
    );
    let go_named_row_map_ok, go_named_row_map_errors = Pg::QStrArrMap(
        adapter, "SELECT 1", go_named_dynamic_projection,
    );
    let go_named_bound_row_map_ok, go_named_bound_row_map_errors = Pg::QStrArrMap(
        adapter, "SELECT $1::text", tuple_query_params, go_named_dynamic_projection,
    );
    let go_named_string_map_ok, go_named_string_map_errors = Pg::QStrMapMap(
        adapter, "id", "SELECT 1", go_named_dynamic_projection,
    );
    let go_named_bound_string_map_ok, go_named_bound_string_map_errors = Pg::QStrMapMap(
        adapter, "id", "SELECT $1::text", tuple_query_params, go_named_dynamic_projection,
    );
    assert(!go_named_array_ok && go_named_array_errors.len > 0);
    assert(!go_named_bound_array_ok && go_named_bound_array_errors.len > 0);
    assert(!go_named_first_map_ok && go_named_first_map_errors.len > 0);
    assert(!go_named_bound_first_map_ok && go_named_bound_first_map_errors.len > 0);
    assert(!go_named_first_array_ok && go_named_first_array_errors.len > 0);
    assert(!go_named_bound_first_array_ok && go_named_bound_first_array_errors.len > 0);
    assert(!go_named_map_array_ok && go_named_map_array_errors.len > 0);
    assert(!go_named_bound_map_array_ok && go_named_bound_map_array_errors.len > 0);
    assert(!go_named_indexed_map_ok && go_named_indexed_map_errors.len > 0);
    assert(!go_named_bound_indexed_map_ok && go_named_bound_indexed_map_errors.len > 0);
    assert(!go_named_shifted_map_ok && go_named_shifted_map_errors.len > 0);
    assert(!go_named_bound_shifted_map_ok && go_named_bound_shifted_map_errors.len > 0);
    assert(!go_named_row_map_ok && go_named_row_map_errors.len > 0);
    assert(!go_named_bound_row_map_ok && go_named_bound_row_map_errors.len > 0);
    assert(!go_named_string_map_ok && go_named_string_map_errors.len > 0);
    assert(!go_named_bound_string_map_ok && go_named_bound_string_map_errors.len > 0);
    let checked_tsv, checked_tsv_errors = Pg::QTsvChecked(adapter, "header\n", "SELECT 1");
    let checked_bound_tsv, checked_bound_tsv_errors = Pg::QTsvChecked(
        adapter, "header\n", "SELECT $1::text", count_str_params,
    );
    assert(checked_tsv == "header\n" && checked_tsv_errors.len > 0);
    assert(checked_bound_tsv == "header\n" && checked_bound_tsv_errors.len > 0);
    let checked_trigger_errors = Pg::InitTriggerChecked(adapter);
    let checked_functions_errors = Pg::InitFunctionsChecked(adapter);
    let checked_base_table_errors = Pg::CreateBaseTableChecked(adapter, "items", "");
    let checked_sequence_errors = Pg::FixSerialSequenceChecked(adapter, "items");
    var checked_base = Pg::Base { .. };
    let checked_base_found, checked_base_valid, checked_base_errors = Pg::QBaseChecked(
        adapter, checked_base, "items", 1,
    );
    let checked_unique_base_found, checked_unique_base_valid, checked_unique_base_errors = Pg::QBaseUniqChecked(
        adapter, checked_base, "items", "one",
    );
    let checked_view_exists, checked_view_found, checked_view_errors = Pg::ViewExistsChecked(adapter, "items");
    let checked_table_exists, checked_table_found, checked_table_errors = Pg::TableExistsChecked(adapter, "items");
    assert(checked_trigger_errors.len > 0 && checked_functions_errors.len > 0);
    assert(checked_base_table_errors.len > 0 && checked_sequence_errors.len > 0);
    assert(!checked_base_found && !checked_base_valid && checked_base_errors.len > 0);
    assert(!checked_unique_base_found && !checked_unique_base_valid && checked_unique_base_errors.len > 0);
    assert(!checked_view_exists && !checked_view_found && checked_view_errors.len > 0);
    assert(!checked_table_exists && !checked_table_found && checked_table_errors.len > 0);
    let checked_session_deleted, checked_session_delete_errors = PgSession::DelChecked(adapter, "sessions", "one");
    assert(!checked_session_deleted && checked_session_delete_errors.len > 0);
    let _, checked_expiry_found, checked_expiry_errors = PgSession::ExpiryChecked(adapter, "sessions", "one");
    let _, checked_get_str_found, checked_get_str_errors = PgSession::GetStrChecked(adapter, "sessions", "one");
    let _, checked_get_int_found, checked_get_int_errors = PgSession::GetIntChecked(adapter, "sessions", "one");
    let _, checked_get_msx_found, checked_get_msx_errors = PgSession::GetMSXChecked(adapter, "sessions", "one");
    let _, checked_get_any_found, checked_get_any_errors = PgSession::GetAnyChecked(adapter, "sessions", "one");
    let _, checked_inc_errors = PgSession::IncChecked(adapter, "sessions", "one");
    let _, checked_inc_found, checked_inc_status_errors = PgSession::IncCheckedWithStatus(adapter, "sessions", "one");
    let checked_any_value = X::AnyString("value");
    let _, checked_set_val_found, checked_set_val_errors = PgSession::SetValChecked(adapter, "sessions", "one", checked_any_value);
    let _, checked_fade_val_found, checked_fade_val_errors = PgSession::FadeValChecked(adapter, "sessions", "one", checked_any_value, 60);
    let _, checked_set_str_found, checked_set_str_errors = PgSession::SetStrChecked(adapter, "sessions", "one", "value");
    let _, checked_set_int_found, checked_set_int_errors = PgSession::SetIntChecked(adapter, "sessions", "one", 1);
    let _, checked_set_float_found, checked_set_float_errors = PgSession::SetFloatChecked(adapter, "sessions", "one", 1.0);
    let _, checked_set_bool_found, checked_set_bool_errors = PgSession::SetBoolChecked(adapter, "sessions", "one", true);
    let _, checked_fade_str_found, checked_fade_str_errors = PgSession::FadeStrChecked(adapter, "sessions", "one", "value", 60);
    let _, checked_fade_int_found, checked_fade_int_errors = PgSession::FadeIntChecked(adapter, "sessions", "one", 1, 60);
    let _, checked_fade_float_found, checked_fade_float_errors = PgSession::FadeFloatChecked(adapter, "sessions", "one", 1.0, 60);
    let _, checked_fade_bool_found, checked_fade_bool_errors = PgSession::FadeBoolChecked(adapter, "sessions", "one", true, 60);
    assert(!checked_expiry_found && checked_expiry_errors.len > 0);
    assert(!checked_get_str_found && checked_get_str_errors.len > 0);
    assert(!checked_get_int_found && checked_get_int_errors.len > 0);
    assert(!checked_get_msx_found && checked_get_msx_errors.len > 0);
    assert(!checked_get_any_found && checked_get_any_errors.len > 0);
    assert(checked_inc_errors.len > 0 && !checked_inc_found && checked_inc_status_errors.len > 0);
    assert(!checked_set_val_found && checked_set_val_errors.len > 0);
    assert(!checked_fade_val_found && checked_fade_val_errors.len > 0);
    assert(!checked_set_str_found && checked_set_str_errors.len > 0);
    assert(!checked_set_int_found && checked_set_int_errors.len > 0);
    assert(!checked_set_float_found && checked_set_float_errors.len > 0);
    assert(!checked_set_bool_found && checked_set_bool_errors.len > 0);
    assert(!checked_fade_str_found && checked_fade_str_errors.len > 0);
    assert(!checked_fade_int_found && checked_fade_int_errors.len > 0);
    assert(!checked_fade_float_found && checked_fade_float_errors.len > 0);
    assert(!checked_fade_bool_found && checked_fade_bool_errors.len > 0);
    let _, count_query_ok, count_query_errors = Pg::QCount(adapter, "SELECT 1");
    let _, id_query_ok, id_query_errors = Pg::QId(adapter, "users", "seven");
    let _, exists_query_ok, exists_query_errors = Pg::QExists(adapter, "users", 7);
    let _, uniq_query_ok, uniq_query_errors = Pg::QUniq(adapter, "users", 7);
    let _, checked_int_ok, checked_int_errors = Pg::QIntChecked(adapter, "SELECT 1");
    let _, checked_int_params_ok, checked_int_params_errors = Pg::QIntChecked(
        adapter, "SELECT $1::bigint", count_int_params,
    );
    let _, checked_float_ok, checked_float_errors = Pg::QFloatChecked(adapter, "SELECT 1.5");
    let _, checked_float_params_ok, checked_float_params_errors = Pg::QFloatChecked(
        adapter, "SELECT $1::float8", count_int_params,
    );
    let _, checked_bool_ok, checked_bool_errors = Pg::QBoolChecked(adapter, "SELECT true");
    let _, checked_bool_params_ok, checked_bool_params_errors = Pg::QBoolChecked(
        adapter, "SELECT $1::bool", count_int_params,
    );
    let _, checked_str_ok, checked_str_errors = Pg::QStrChecked(adapter, "SELECT 'one'");
    let _, checked_str_params_ok, checked_str_params_errors = Pg::QStrChecked(
        adapter, "SELECT $1::text", count_int_params,
    );
    let _, checked_count_ok, checked_count_errors = Pg::QCountChecked(adapter, "SELECT 1");
    let _, checked_id_ok, checked_id_errors = Pg::QIdChecked(adapter, "users", "seven");
    let _, checked_exists_ok, checked_exists_errors = Pg::QExistsChecked(adapter, "users", 7);
    let _, checked_uniq_ok, checked_uniq_errors = Pg::QUniqChecked(adapter, "users", 7);
    assert(!count_query_ok && count_query_errors.len > 0 && !id_query_ok && id_query_errors.len > 0);
    assert(!exists_query_ok && exists_query_errors.len > 0 && !uniq_query_ok && uniq_query_errors.len > 0);
    assert(!checked_int_ok && checked_int_errors.len > 0 && !checked_float_ok && checked_float_errors.len > 0);
    assert(!checked_bool_ok && checked_bool_errors.len > 0 && !checked_str_ok && checked_str_errors.len > 0);
    assert(!checked_int_params_ok && checked_int_params_errors.len > 0);
    assert(!checked_float_params_ok && checked_float_params_errors.len > 0);
    assert(!checked_bool_params_ok && checked_bool_params_errors.len > 0);
    assert(!checked_str_params_ok && checked_str_params_errors.len > 0);
    assert(!checked_count_ok && checked_count_errors.len > 0 && !checked_id_ok && checked_id_errors.len > 0);
    assert(!checked_exists_ok && checked_exists_errors.len > 0 && !checked_uniq_ok && checked_uniq_errors.len > 0);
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
