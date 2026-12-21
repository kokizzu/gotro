import std;
import A from "../../../A";
import B from "../../../B";
import F from "../../../F";
import I from "../../../I";
import L from "../../../L";
import os;
import S from "../../../S";
import X from "../../../X";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import tls from "github.com/kaitk/goose-tls@v0.0.6";
import http.socket;
import Native from "../Native";
import NativeCompression from "./Compression";
import T from "../../../T";

fn main() {
    let nested_tuple_map_fixture = L::ReadFile("D/Ch/Native/testdata/nested_tuple_map.jsonl");
    let nested_tuple_map_expected = S::Split(nested_tuple_map_fixture, "\n");
    assert(nested_tuple_map_expected.len >= 2);
    let array_map_tuple_fixture = L::ReadFile("D/Ch/Native/testdata/array_map_tuple.jsonl");
    let array_map_tuple_expected = S::Split(array_map_tuple_fixture, "\n");
    assert(array_map_tuple_expected.len >= 2);
    let array_map_nested_fixture = L::ReadFile("D/Ch/Native/testdata/array_map_nested.jsonl");
    let array_map_nested_expected = S::Split(array_map_nested_fixture, "\n");
    assert(array_map_nested_expected.len >= 2);
    let array_map_tuple_arrays_fixture = L::ReadFile("D/Ch/Native/testdata/array_map_tuple_arrays.jsonl");
    let array_map_tuple_arrays_expected = S::Split(array_map_tuple_arrays_fixture, "\n");
    assert(array_map_tuple_arrays_expected.len >= 2);
    var deep_array_128_type: u8[>..] = [];
    for _ in 128 { deep_array_128_type.append("Array("); }
    deep_array_128_type.append("Int32");
    for _ in 128 { deep_array_128_type.push(')'); }
    var port_text: u8[>..] = [];
    assert(env("GOTRO_CLICKHOUSE_TEST_PORT", port_text));
    var port: i64 = 0;
    for byte in port_text {
        assert(byte >= '0' && byte <= '9');
        port = port * 10 + (byte - '0');
    }
    assert(port > 0 && port < 65536);

    let client, connect_error = Native::ClickHouseNativeConnect("127.0.0.1", port, "default", "default", "", 1000);
    assert(connect_error.code == 0);

    var result = Native::ClickHouseNativeResult { .. };
    let query_error = Native::ClickHouseNativeQuery(client, "SELECT id, name FROM test", result);
    if query_error.code != 0 {
        L::Print(query_error.call);
        if client.last_error.len > 0 { L::Print(client.last_error); }
    }
    assert(query_error.code == 0);
    assert(result.rows == 2);
    assert(Native::ClickHouseNativeResultColumnCount(result) == 70);
    assert(Native::ClickHouseNativeResultColumnName(result, 0) == "id");
    assert(Native::ClickHouseNativeResultColumnType(result, 0) == "UInt64");
    assert(Native::ClickHouseNativeResultColumnName(result, 1) == "name");
    assert(Native::ClickHouseNativeResultColumnType(result, 1) == "String");
    assert(Native::ClickHouseNativeResultColumnName(result, 2) == "delta");
    assert(Native::ClickHouseNativeResultColumnType(result, 2) == "Int32");
    assert(Native::ClickHouseNativeResultColumnName(result, 3) == "wide");
    assert(Native::ClickHouseNativeResultColumnType(result, 3) == "Int64");
    assert(Native::ClickHouseNativeResultColumnName(result, 4) == "active");
    assert(Native::ClickHouseNativeResultColumnType(result, 4) == "Bool");
    assert(Native::ClickHouseNativeResultColumnName(result, 5) == "rate");
    assert(Native::ClickHouseNativeResultColumnType(result, 5) == "Float64");
    assert(Native::ClickHouseNativeResultColumnName(result, 6) == "fixed");
    assert(Native::ClickHouseNativeResultColumnType(result, 6) == "FixedString(4)");
    assert(Native::ClickHouseNativeResultColumnName(result, 7) == "date");
    assert(Native::ClickHouseNativeResultColumnType(result, 7) == "Date");
    assert(Native::ClickHouseNativeResultColumnName(result, 8) == "date32");
    assert(Native::ClickHouseNativeResultColumnType(result, 8) == "Date32");
    assert(Native::ClickHouseNativeResultColumnName(result, 9) == "time");
    assert(Native::ClickHouseNativeResultColumnType(result, 9) == "DateTime('UTC')");
    assert(Native::ClickHouseNativeResultColumnName(result, 10) == "time64");
    assert(Native::ClickHouseNativeResultColumnType(result, 10) == "DateTime64(3, 'UTC')");
    assert(Native::ClickHouseNativeResultColumnName(result, 11) == "maybe");
    assert(Native::ClickHouseNativeResultColumnType(result, 11) == "Nullable(Int32)");
    assert(Native::ClickHouseNativeResultColumnName(result, 12) == "amount32");
    assert(Native::ClickHouseNativeResultColumnType(result, 12) == "Decimal32(2)");
    assert(Native::ClickHouseNativeResultColumnName(result, 13) == "amount64");
    assert(Native::ClickHouseNativeResultColumnType(result, 13) == "Decimal(18, 4)");
    assert(Native::ClickHouseNativeResultColumnName(result, 14) == "maybe_amount64");
    assert(Native::ClickHouseNativeResultColumnType(result, 14) == "Nullable(Decimal64(4))");
    assert(Native::ClickHouseNativeResultColumnName(result, 15) == "amount128");
    assert(Native::ClickHouseNativeResultColumnType(result, 15) == "Decimal128(4)");
    assert(Native::ClickHouseNativeResultColumnName(result, 16) == "amount256");
    assert(Native::ClickHouseNativeResultColumnType(result, 16) == "Decimal256(6)");
    assert(Native::ClickHouseNativeResultColumnName(result, 17) == "maybe_amount128");
    assert(Native::ClickHouseNativeResultColumnType(result, 17) == "Nullable(Decimal128(4))");
    assert(Native::ClickHouseNativeResultColumnName(result, 18) == "maybe_date");
    assert(Native::ClickHouseNativeResultColumnType(result, 18) == "Nullable(Date)");
    assert(Native::ClickHouseNativeResultColumnName(result, 19) == "numbers_with_nulls");
    assert(Native::ClickHouseNativeResultColumnType(result, 19) == "Array(Nullable(Int32))");
    assert(Native::ClickHouseNativeResultColumnName(result, 20) == "labels");
    assert(Native::ClickHouseNativeResultColumnType(result, 20) == "Array(String)");
    assert(Native::ClickHouseNativeResultColumnName(result, 21) == "wide_numbers");
    assert(Native::ClickHouseNativeResultColumnType(result, 21) == "Array(UInt64)");
    assert(Native::ClickHouseNativeResultColumnName(result, 22) == "flags");
    assert(Native::ClickHouseNativeResultColumnType(result, 22) == "Array(Bool)");
    assert(Native::ClickHouseNativeResultColumnName(result, 23) == "fixed_labels");
    assert(Native::ClickHouseNativeResultColumnType(result, 23) == "Array(FixedString(4))");
    assert(Native::ClickHouseNativeResultColumnName(result, 24) == "integer_labels");
    assert(Native::ClickHouseNativeResultColumnType(result, 24) == "Map(String, Int32)");
    assert(Native::ClickHouseNativeResultColumnName(result, 25) == "optional_labels");
    assert(Native::ClickHouseNativeResultColumnType(result, 25) == "Map(String, Nullable(String))");
    assert(Native::ClickHouseNativeResultColumnName(result, 26) == "float32_values");
    assert(Native::ClickHouseNativeResultColumnType(result, 26) == "Array(Float32)");
    assert(Native::ClickHouseNativeResultColumnName(result, 27) == "optional_float64_values");
    assert(Native::ClickHouseNativeResultColumnType(result, 27) == "Array(Nullable(Float64))");
    assert(Native::ClickHouseNativeResultColumnName(result, 28) == "float32_by_key");
    assert(Native::ClickHouseNativeResultColumnType(result, 28) == "Map(String, Float32)");
    assert(Native::ClickHouseNativeResultColumnName(result, 29) == "optional_float64_by_key");
    assert(Native::ClickHouseNativeResultColumnType(result, 29) == "Map(String, Nullable(Float64))");
    assert(Native::ClickHouseNativeResultColumnName(result, 30) == "decimal_amounts");
    assert(Native::ClickHouseNativeResultColumnType(result, 30) == "Array(Decimal32(2))");
    assert(Native::ClickHouseNativeResultColumnName(result, 31) == "optional_huge_amounts");
    assert(Native::ClickHouseNativeResultColumnType(result, 31) == "Map(String, Nullable(Decimal256(6)))");
    assert(Native::ClickHouseNativeResultColumnName(result, 32) == "integer_key_labels");
    assert(Native::ClickHouseNativeResultColumnType(result, 32) == "Map(Int64, String)");
    assert(Native::ClickHouseNativeResultColumnName(result, 33) == "unsigned_key_labels");
    assert(Native::ClickHouseNativeResultColumnType(result, 33) == "Map(UInt64, String)");
    assert(Native::ClickHouseNativeResultColumnName(result, 34) == "nested_numbers");
    assert(Native::ClickHouseNativeResultColumnType(result, 34) == "Array(Array(Nullable(Int32)))");
    assert(Native::ClickHouseNativeResultColumnName(result, 35) == "dates");
    assert(Native::ClickHouseNativeResultColumnType(result, 35) == "Array(Date)");
    assert(Native::ClickHouseNativeResultColumnName(result, 36) == "nullable_dates32");
    assert(Native::ClickHouseNativeResultColumnType(result, 36) == "Array(Nullable(Date32))");
    assert(Native::ClickHouseNativeResultColumnName(result, 37) == "utc_times");
    assert(Native::ClickHouseNativeResultColumnType(result, 37) == "Array(DateTime)");
    assert(Native::ClickHouseNativeResultColumnName(result, 38) == "nullable_utc_times64");
    assert(Native::ClickHouseNativeResultColumnType(result, 38) == "Array(Nullable(DateTime64(3)))");
    assert(Native::ClickHouseNativeResultColumnName(result, 39) == "deep_nested_numbers");
    assert(Native::ClickHouseNativeResultColumnType(result, 39) == "Array(Array(Array(Nullable(Int32))))");
    assert(Native::ClickHouseNativeResultColumnName(result, 40) == "four_deep_nested_numbers");
    assert(Native::ClickHouseNativeResultColumnType(result, 40) == "Array(Array(Array(Array(Nullable(Int32)))))");
    assert(Native::ClickHouseNativeResultColumnName(result, 41) == "five_deep_nested_numbers");
    assert(Native::ClickHouseNativeResultColumnType(result, 41) == "Array(Array(Array(Array(Array(Nullable(Int32))))))");
    assert(Native::ClickHouseNativeResultColumnName(result, 42) == "uuid_value");
    assert(Native::ClickHouseNativeResultColumnType(result, 42) == "UUID");
    assert(Native::ClickHouseNativeResultColumnName(result, 43) == "nullable_uuids");
    assert(Native::ClickHouseNativeResultColumnType(result, 43) == "Array(Nullable(UUID))");
    assert(Native::ClickHouseNativeResultColumnName(result, 44) == "uuid_map");
    assert(Native::ClickHouseNativeResultColumnType(result, 44) == "Map(UUID, Nullable(UUID))");
    assert(Native::ClickHouseNativeResultColumnName(result, 45) == "tuple_value");
    assert(Native::ClickHouseNativeResultColumnType(result, 45) == "Tuple(Int32, String)");
    assert(Native::ClickHouseNativeResultColumnName(result, 46) == "named_tuple_value");
    assert(Native::ClickHouseNativeResultColumnType(result, 46) == "Tuple(`delta-id` Int32, label String)");
    assert(Native::ClickHouseNativeResultColumnName(result, 47) == "nullable_tuple_value");
    assert(Native::ClickHouseNativeResultColumnType(result, 47) == "Tuple(Int32, Nullable(String))");
    assert(Native::ClickHouseNativeResultColumnName(result, 48) == "date_mapping");
    assert(Native::ClickHouseNativeResultColumnType(result, 48) == "Map(String, Date)");
    assert(Native::ClickHouseNativeResultColumnName(result, 49) == "nullable_date32_mapping");
    assert(Native::ClickHouseNativeResultColumnType(result, 49) == "Map(String, Nullable(Date32))");
    assert(Native::ClickHouseNativeResultColumnName(result, 50) == "utc_time_mapping");
    assert(Native::ClickHouseNativeResultColumnType(result, 50) == "Map(String, Nullable(DateTime64(3, 'UTC')))");
    assert(Native::ClickHouseNativeResultColumnName(result, 51) == "array_values_by_key");
    assert(Native::ClickHouseNativeResultColumnType(result, 51) == "Map(String, Nullable(Array(Nullable(Int32))))");
    assert(Native::ClickHouseNativeResultColumnName(result, 52) == "tuple_values_by_key");
    assert(Native::ClickHouseNativeResultColumnType(result, 52) == "Map(String, Nullable(Tuple(Int32, Nullable(String), Tuple(Tuple(UInt8)))))");
    assert(Native::ClickHouseNativeResultColumnName(result, 53) == "nested_map_values_by_key");
    assert(Native::ClickHouseNativeResultColumnType(result, 53) == "Map(String, Map(Int32, Nullable(String)))");
    assert(Native::ClickHouseNativeResultColumnName(result, 54) == "tuple_array_values_by_key");
    assert(Native::ClickHouseNativeResultColumnType(result, 54) == "Map(String, Tuple(Int32, Nullable(Array(Int32))))");
    assert(Native::ClickHouseNativeResultColumnName(result, 55) == "nested_components");
    assert(Native::ClickHouseNativeResultColumnType(result, 55) == "Tuple(id Int32, nested Tuple(label String, score Int8, deeper Tuple(root Tuple(leaf Nullable(UInt8)))), flags Map(String, Nullable(UInt8)))");
    assert(Native::ClickHouseNativeResultColumnName(result, 56) == "ipv4_values");
    assert(Native::ClickHouseNativeResultColumnType(result, 56) == "Array(IPv4)");
    assert(Native::ClickHouseNativeResultColumnName(result, 57) == "ipv6_values");
    assert(Native::ClickHouseNativeResultColumnType(result, 57) == "Array(IPv6)");
    assert(Native::ClickHouseNativeResultColumnName(result, 58) == "ipv4_by_key");
    assert(Native::ClickHouseNativeResultColumnType(result, 58) == "Map(String, IPv4)");
    assert(Native::ClickHouseNativeResultColumnName(result, 59) == "ipv6_by_key");
    assert(Native::ClickHouseNativeResultColumnType(result, 59) == "Map(String, IPv6)");
    assert(Native::ClickHouseNativeResultColumnName(result, 60) == "nested_array_tuple_field");
    assert(Native::ClickHouseNativeResultColumnType(result, 60) == "Tuple(samples Array(Tuple(Int32, Array(Int32))), groups Map(String, Array(Int32)), records Map(String, Nullable(Tuple(label String, count Nullable(Int32), samples Array(Int32), metadata Map(String, Nullable(Int32)), samples_by_key Map(String, Array(Int32)), nested_by_key Map(String, Map(String, Map(String, Map(Int32, Nullable(String)))))))), array_tuple_map Array(Tuple(id Int32, labels Map(String, Map(String, Nullable(String))))), array_nested_tuple Array(Tuple(id Int32, metadata Tuple(label String, tags Map(String, Nullable(String))))), array_deep_tuple Array(Tuple(id Int32, metadata Tuple(label String, details Tuple(score Int32, marker String)))), array_tuple_map_tuple Array(Tuple(id Int32, labels Map(String, Tuple(caption String, score Int32)))), array_map Array(Map(String, Nullable(String))), array_map_arrays Array(Map(String, Array(Int32))))");
    assert(Native::ClickHouseNativeResultColumnName(result, 61) == "deep_array_128");
    assert(Native::ClickHouseNativeResultColumnType(result, 61) == deep_array_128_type);
    assert(Native::ClickHouseNativeResultColumnName(result, 62) == "array_map");
    assert(Native::ClickHouseNativeResultColumnType(result, 62) == "Array(Map(String, Nullable(String)))");
    assert(Native::ClickHouseNativeResultColumnName(result, 63) == "array_map_arrays");
    assert(Native::ClickHouseNativeResultColumnType(result, 63) == "Array(Map(String, Array(Int32)))");
    assert(Native::ClickHouseNativeResultColumnName(result, 64) == "array_map_tuples");
    assert(Native::ClickHouseNativeResultColumnType(result, 64) == "Array(Map(String, Tuple(caption String, score Int32)))");
    assert(Native::ClickHouseNativeResultColumnName(result, 65) == "tuple_array_map_tuples");
    assert(Native::ClickHouseNativeResultColumnType(result, 65) == "Tuple(values Array(Map(String, Tuple(caption String, score Int32))))");
    assert(Native::ClickHouseNativeResultColumnName(result, 66) == "array_map_nested");
    assert(Native::ClickHouseNativeResultColumnType(result, 66) == "Array(Map(String, Map(Int32, Nullable(String))))");
    assert(Native::ClickHouseNativeResultColumnName(result, 67) == "tuple_array_map_nested");
    assert(Native::ClickHouseNativeResultColumnType(result, 67) == "Tuple(values Array(Map(String, Map(Int32, Nullable(String)))))");
    assert(Native::ClickHouseNativeResultColumnName(result, 68) == "array_map_tuple_arrays");
    assert(Native::ClickHouseNativeResultColumnType(result, 68) == "Array(Map(String, Array(Tuple(id Int32, label Nullable(String)))))");
    assert(Native::ClickHouseNativeResultColumnName(result, 69) == "tuple_array_map_tuple_arrays");
    assert(Native::ClickHouseNativeResultColumnType(result, 69) == "Tuple(values Array(Map(String, Array(Tuple(id Int32, label Nullable(String))))))");

    let first_id, first_id_ok = Native::ClickHouseNativeResultUInt64(result, 0, 0);
    let second_id, second_id_ok = Native::ClickHouseNativeResultUInt64(result, 0, 1);
    let first_name, first_name_ok = Native::ClickHouseNativeResultString(result, 1, 0);
    let second_name, second_name_ok = Native::ClickHouseNativeResultString(result, 1, 1);
    assert(first_id_ok && first_id == 42 && second_id_ok && second_id == 99);
    assert(first_name_ok && first_name == "a" && second_name_ok && second_name == "bc");
    let first_numbers, first_numbers_ok = Native::ClickHouseNativeResultJson(result, 19, 0);
    let second_numbers, second_numbers_ok = Native::ClickHouseNativeResultJson(result, 19, 1);
    let first_labels, first_labels_ok = Native::ClickHouseNativeResultJson(result, 20, 0);
    let second_labels, second_labels_ok = Native::ClickHouseNativeResultJson(result, 20, 1);
    let first_wide_numbers, first_wide_numbers_ok = Native::ClickHouseNativeResultJson(result, 21, 0);
    let second_wide_numbers, second_wide_numbers_ok = Native::ClickHouseNativeResultJson(result, 21, 1);
    let first_flags, first_flags_ok = Native::ClickHouseNativeResultJson(result, 22, 0);
    let first_fixed_labels, first_fixed_labels_ok = Native::ClickHouseNativeResultJson(result, 23, 0);
    let first_integer_labels, first_integer_labels_ok = Native::ClickHouseNativeResultJson(result, 24, 0);
    let second_integer_labels, second_integer_labels_ok = Native::ClickHouseNativeResultJson(result, 24, 1);
    let first_optional_labels, first_optional_labels_ok = Native::ClickHouseNativeResultJson(result, 25, 0);
    let second_optional_labels, second_optional_labels_ok = Native::ClickHouseNativeResultJson(result, 25, 1);
    let first_float32_values, first_float32_values_ok = Native::ClickHouseNativeResultJson(result, 26, 0);
    let second_float32_values, second_float32_values_ok = Native::ClickHouseNativeResultJson(result, 26, 1);
    let first_optional_float64_values, first_optional_float64_values_ok = Native::ClickHouseNativeResultJson(result, 27, 0);
    let first_float32_by_key, first_float32_by_key_ok = Native::ClickHouseNativeResultJson(result, 28, 0);
    let first_optional_float64_by_key, first_optional_float64_by_key_ok = Native::ClickHouseNativeResultJson(result, 29, 0);
    let first_decimal_amounts, first_decimal_amounts_ok = Native::ClickHouseNativeResultJson(result, 30, 0);
    let second_decimal_amounts, second_decimal_amounts_ok = Native::ClickHouseNativeResultJson(result, 30, 1);
    let first_optional_huge_amounts, first_optional_huge_amounts_ok = Native::ClickHouseNativeResultJson(result, 31, 0);
    let first_integer_key_labels, first_integer_key_labels_ok = Native::ClickHouseNativeResultJson(result, 32, 0);
    let second_integer_key_labels, second_integer_key_labels_ok = Native::ClickHouseNativeResultJson(result, 32, 1);
    let first_unsigned_key_labels, first_unsigned_key_labels_ok = Native::ClickHouseNativeResultJson(result, 33, 0);
    let second_unsigned_key_labels, second_unsigned_key_labels_ok = Native::ClickHouseNativeResultJson(result, 33, 1);
    let first_nested_numbers, first_nested_numbers_ok = Native::ClickHouseNativeResultJson(result, 34, 0);
    let second_nested_numbers, second_nested_numbers_ok = Native::ClickHouseNativeResultJson(result, 34, 1);
    let first_dates, first_dates_ok = Native::ClickHouseNativeResultJson(result, 35, 0);
    let second_dates, second_dates_ok = Native::ClickHouseNativeResultJson(result, 35, 1);
    let first_nullable_dates32, first_nullable_dates32_ok = Native::ClickHouseNativeResultJson(result, 36, 0);
    let second_nullable_dates32, second_nullable_dates32_ok = Native::ClickHouseNativeResultJson(result, 36, 1);
    let first_utc_times, first_utc_times_ok = Native::ClickHouseNativeResultJson(result, 37, 0);
    let second_utc_times, second_utc_times_ok = Native::ClickHouseNativeResultJson(result, 37, 1);
    let first_nullable_utc_times64, first_nullable_utc_times64_ok = Native::ClickHouseNativeResultJson(result, 38, 0);
    let second_nullable_utc_times64, second_nullable_utc_times64_ok = Native::ClickHouseNativeResultJson(result, 38, 1);
    let first_deep_nested_numbers, first_deep_nested_numbers_ok = Native::ClickHouseNativeResultJson(result, 39, 0);
    let second_deep_nested_numbers, second_deep_nested_numbers_ok = Native::ClickHouseNativeResultJson(result, 39, 1);
    let first_four_deep_nested_numbers, first_four_deep_nested_numbers_ok = Native::ClickHouseNativeResultJson(result, 40, 0);
    let second_four_deep_nested_numbers, second_four_deep_nested_numbers_ok = Native::ClickHouseNativeResultJson(result, 40, 1);
    let first_five_deep_nested_numbers, first_five_deep_nested_numbers_ok = Native::ClickHouseNativeResultJson(result, 41, 0);
    let second_five_deep_nested_numbers, second_five_deep_nested_numbers_ok = Native::ClickHouseNativeResultJson(result, 41, 1);
    let first_uuid_value, first_uuid_value_ok = Native::ClickHouseNativeResultString(result, 42, 0);
    let second_uuid_value, second_uuid_value_ok = Native::ClickHouseNativeResultString(result, 42, 1);
    let first_nullable_uuids, first_nullable_uuids_ok = Native::ClickHouseNativeResultJson(result, 43, 0);
    let second_nullable_uuids, second_nullable_uuids_ok = Native::ClickHouseNativeResultJson(result, 43, 1);
    let first_uuid_map, first_uuid_map_ok = Native::ClickHouseNativeResultJson(result, 44, 0);
    let second_uuid_map, second_uuid_map_ok = Native::ClickHouseNativeResultJson(result, 44, 1);
    let first_tuple, first_tuple_ok = Native::ClickHouseNativeResultJson(result, 45, 0);
    let second_tuple, second_tuple_ok = Native::ClickHouseNativeResultJson(result, 45, 1);
    let first_named_tuple, first_named_tuple_ok = Native::ClickHouseNativeResultJson(result, 46, 0);
    let second_named_tuple, second_named_tuple_ok = Native::ClickHouseNativeResultJson(result, 46, 1);
    let first_nullable_tuple, first_nullable_tuple_ok = Native::ClickHouseNativeResultJson(result, 47, 0);
    let second_nullable_tuple, second_nullable_tuple_ok = Native::ClickHouseNativeResultJson(result, 47, 1);
    let first_date_mapping, first_date_mapping_ok = Native::ClickHouseNativeResultJson(result, 48, 0);
    let second_date_mapping, second_date_mapping_ok = Native::ClickHouseNativeResultJson(result, 48, 1);
    let first_nullable_date32_mapping, first_nullable_date32_mapping_ok = Native::ClickHouseNativeResultJson(result, 49, 0);
    let second_nullable_date32_mapping, second_nullable_date32_mapping_ok = Native::ClickHouseNativeResultJson(result, 49, 1);
    let first_utc_time_mapping, first_utc_time_mapping_ok = Native::ClickHouseNativeResultJson(result, 50, 0);
    let second_utc_time_mapping, second_utc_time_mapping_ok = Native::ClickHouseNativeResultJson(result, 50, 1);
    let first_array_values_by_key, first_array_values_by_key_ok = Native::ClickHouseNativeResultJson(result, 51, 0);
    let second_array_values_by_key, second_array_values_by_key_ok = Native::ClickHouseNativeResultJson(result, 51, 1);
    let first_tuple_values_by_key, first_tuple_values_by_key_ok = Native::ClickHouseNativeResultJson(result, 52, 0);
    let second_tuple_values_by_key, second_tuple_values_by_key_ok = Native::ClickHouseNativeResultJson(result, 52, 1);
    let first_nested_map_values_by_key, first_nested_map_values_by_key_ok = Native::ClickHouseNativeResultJson(result, 53, 0);
    let second_nested_map_values_by_key, second_nested_map_values_by_key_ok = Native::ClickHouseNativeResultJson(result, 53, 1);
    let first_tuple_array_values_by_key, first_tuple_array_values_by_key_ok = Native::ClickHouseNativeResultJson(result, 54, 0);
    let second_tuple_array_values_by_key, second_tuple_array_values_by_key_ok = Native::ClickHouseNativeResultJson(result, 54, 1);
    let first_nested_components, first_nested_components_ok = Native::ClickHouseNativeResultJson(result, 55, 0);
    let second_nested_components, second_nested_components_ok = Native::ClickHouseNativeResultJson(result, 55, 1);
    let first_ipv4_values, first_ipv4_values_ok = Native::ClickHouseNativeResultJson(result, 56, 0);
    let second_ipv4_values, second_ipv4_values_ok = Native::ClickHouseNativeResultJson(result, 56, 1);
    let first_ipv6_values, first_ipv6_values_ok = Native::ClickHouseNativeResultJson(result, 57, 0);
    let second_ipv6_values, second_ipv6_values_ok = Native::ClickHouseNativeResultJson(result, 57, 1);
    let first_ipv4_by_key, first_ipv4_by_key_ok = Native::ClickHouseNativeResultJson(result, 58, 0);
    let first_ipv6_by_key, first_ipv6_by_key_ok = Native::ClickHouseNativeResultJson(result, 59, 0);
    let first_nested_array_tuple_field, first_nested_array_tuple_field_ok = Native::ClickHouseNativeResultJson(result, 60, 0);
    let second_nested_array_tuple_field, second_nested_array_tuple_field_ok = Native::ClickHouseNativeResultJson(result, 60, 1);
    let first_deep_array_128, first_deep_array_128_ok = Native::ClickHouseNativeResultJson(result, 61, 0);
    let second_deep_array_128, second_deep_array_128_ok = Native::ClickHouseNativeResultJson(result, 61, 1);
    let first_array_map, first_array_map_ok = Native::ClickHouseNativeResultJson(result, 62, 0);
    let second_array_map, second_array_map_ok = Native::ClickHouseNativeResultJson(result, 62, 1);
    let first_array_map_arrays, first_array_map_arrays_ok = Native::ClickHouseNativeResultJson(result, 63, 0);
    let second_array_map_arrays, second_array_map_arrays_ok = Native::ClickHouseNativeResultJson(result, 63, 1);
    let first_array_map_tuples, first_array_map_tuples_ok = Native::ClickHouseNativeResultJson(result, 64, 0);
    let second_array_map_tuples, second_array_map_tuples_ok = Native::ClickHouseNativeResultJson(result, 64, 1);
    let first_tuple_array_map_tuples, first_tuple_array_map_tuples_ok = Native::ClickHouseNativeResultJson(result, 65, 0);
    let second_tuple_array_map_tuples, second_tuple_array_map_tuples_ok = Native::ClickHouseNativeResultJson(result, 65, 1);
    let first_array_map_nested, first_array_map_nested_ok = Native::ClickHouseNativeResultJson(result, 66, 0);
    let second_array_map_nested, second_array_map_nested_ok = Native::ClickHouseNativeResultJson(result, 66, 1);
    let first_tuple_array_map_nested, first_tuple_array_map_nested_ok = Native::ClickHouseNativeResultJson(result, 67, 0);
    let second_tuple_array_map_nested, second_tuple_array_map_nested_ok = Native::ClickHouseNativeResultJson(result, 67, 1);
    let first_array_map_tuple_arrays, first_array_map_tuple_arrays_ok = Native::ClickHouseNativeResultJson(result, 68, 0);
    let second_array_map_tuple_arrays, second_array_map_tuple_arrays_ok = Native::ClickHouseNativeResultJson(result, 68, 1);
    let first_tuple_array_map_tuple_arrays, first_tuple_array_map_tuple_arrays_ok = Native::ClickHouseNativeResultJson(result, 69, 0);
    let second_tuple_array_map_tuple_arrays, second_tuple_array_map_tuple_arrays_ok = Native::ClickHouseNativeResultJson(result, 69, 1);
    let _, wrong_numbers_type_ok = Native::ClickHouseNativeResultJson(result, 0, 0);
    assert(first_numbers_ok && first_numbers == "[-7,null,8]");
    assert(second_numbers_ok && second_numbers == "[]");
    assert(first_labels_ok && first_labels == "[\"line\\none\",\"quote\\\"\"]");
    assert(second_labels_ok && second_labels == "[]" && !wrong_numbers_type_ok);
    assert(first_wide_numbers_ok && first_wide_numbers == "[0,18446744073709551615]");
    assert(second_wide_numbers_ok && second_wide_numbers == "[]");
    assert(first_flags_ok && first_flags == "[true,false]");
    assert(first_fixed_labels_ok && first_fixed_labels == "[\"ABCD\",\"WXYZ\"]");
    assert(first_integer_labels_ok && first_integer_labels == "{\"a\":1,\"quote\\\"\":2}");
    assert(second_integer_labels_ok && second_integer_labels == "{}");
    assert(first_optional_labels_ok && first_optional_labels == "{\"x\":\"yes\",\"nil\":null}");
    assert(second_optional_labels_ok && second_optional_labels == "{\"last\":\"end\"}");
    assert(first_float32_values_ok && first_float32_values == "[0.1,-2.25,1000000.0]");
    assert(second_float32_values_ok && second_float32_values == "[]");
    assert(first_optional_float64_values_ok && first_optional_float64_values == "[1.5,null,-0.5]");
    assert(first_float32_by_key_ok && first_float32_by_key == "{\"half\":-0.125,\"million\":1000000.0}");
    assert(first_optional_float64_by_key_ok && first_optional_float64_by_key == "{\"yes\":1.25,\"nil\":null}");
    assert(first_decimal_amounts_ok && first_decimal_amounts == "[-123.45,0.07]");
    assert(second_decimal_amounts_ok && second_decimal_amounts == "[]");
    assert(first_optional_huge_amounts_ok && first_optional_huge_amounts == "{\"max\":1234567890123456789012345678901234567890123456789012345678901234.567890,\"nil\":null}");
    assert(first_integer_key_labels_ok && first_integer_key_labels == "{\"-2\":\"negative\",\"1\":\"one\"}");
    assert(second_integer_key_labels_ok && second_integer_key_labels == "{}");
    assert(first_unsigned_key_labels_ok && first_unsigned_key_labels == "{\"18446744073709551615\":\"max\",\"0\":\"zero\"}");
    assert(second_unsigned_key_labels_ok && second_unsigned_key_labels == "{}");
    assert(first_nested_numbers_ok && first_nested_numbers == "[[1,null],[],[-3,4]]");
    assert(second_nested_numbers_ok && second_nested_numbers == "[]");
    assert(first_dates_ok && first_dates == "[\"2024-10-04\",\"2024-10-05\"]");
    assert(second_dates_ok && second_dates == "[]");
    assert(first_nullable_dates32_ok && first_nullable_dates32 == "[\"1969-12-31\",null,\"1970-01-02\"]");
    assert(second_nullable_dates32_ok && second_nullable_dates32 == "[]");
    assert(first_utc_times_ok && first_utc_times == "[\"2023-11-14 22:13:20\",\"2023-11-14 22:13:21\"]");
    assert(second_utc_times_ok && second_utc_times == "[]");
    assert(first_nullable_utc_times64_ok && first_nullable_utc_times64 == "[\"2023-11-14 22:13:20.123\",null,\"1969-12-31 23:59:59.500\"]");
    assert(second_nullable_utc_times64_ok && second_nullable_utc_times64 == "[]");
    assert(first_deep_nested_numbers_ok && first_deep_nested_numbers == "[[[1,null],[],[-3,4]],[[5]]]");
    assert(second_deep_nested_numbers_ok && second_deep_nested_numbers == "[]");
    assert(first_four_deep_nested_numbers_ok && first_four_deep_nested_numbers == "[[[[1,null],[]],[[-3,4]]],[[[5]]]]");
    assert(second_four_deep_nested_numbers_ok && second_four_deep_nested_numbers == "[]");
    assert(first_five_deep_nested_numbers_ok && first_five_deep_nested_numbers == "[[[[[1,null],[]]],[[[-3,4]]]],[[[[5]]]]]");
    assert(second_five_deep_nested_numbers_ok && second_five_deep_nested_numbers == "[]");
    assert(first_uuid_value_ok && first_uuid_value == "00112233-4455-6677-8899-aabbccddeeff");
    assert(second_uuid_value_ok && second_uuid_value == "ffeeddcc-bbaa-9988-7766-554433221100");
    assert(first_nullable_uuids_ok && first_nullable_uuids == "[\"00112233-4455-6677-8899-aabbccddeeff\",null,\"ffeeddcc-bbaa-9988-7766-554433221100\"]");
    assert(second_nullable_uuids_ok && second_nullable_uuids == "[]");
    assert(first_uuid_map_ok && first_uuid_map == "{\"00112233-4455-6677-8899-aabbccddeeff\":\"ffeeddcc-bbaa-9988-7766-554433221100\",\"ffeeddcc-bbaa-9988-7766-554433221100\":null}");
    assert(second_uuid_map_ok && second_uuid_map == "{}");
    assert(first_tuple_ok && first_tuple == "[-7,\"first\"]");
    assert(second_tuple_ok && second_tuple == "[1,\"second\"]");
    assert(first_named_tuple_ok && first_named_tuple == "{\"delta-id\":-7,\"label\":\"first\"}");
    assert(second_named_tuple_ok && second_named_tuple == "{\"delta-id\":1,\"label\":\"second\"}");
    assert(first_nullable_tuple_ok && first_nullable_tuple == "[-7,null]");
    assert(second_nullable_tuple_ok && second_nullable_tuple == "[1,\"present\"]");
    assert(first_date_mapping_ok && first_date_mapping == "{\"epoch\":\"2024-10-04\",\"next\":\"2024-10-05\"}");
    assert(second_date_mapping_ok && second_date_mapping == "{}");
    assert(first_nullable_date32_mapping_ok && first_nullable_date32_mapping == "{\"epoch\":\"1969-12-31\",\"missing\":null}");
    assert(second_nullable_date32_mapping_ok && second_nullable_date32_mapping == "{\"tomorrow\":\"1970-01-02\"}");
    assert(first_utc_time_mapping_ok && first_utc_time_mapping == "{\"epoch\":\"1970-01-01 00:00:00.000\",\"missing\":null}");
    assert(second_utc_time_mapping_ok && second_utc_time_mapping == "{}");
    assert(first_array_values_by_key_ok && first_array_values_by_key == "{\"numbers\":[1,null],\"empty\":[],\"nil\":null,\"tail\":[-3,4]}");
    assert(second_array_values_by_key_ok && second_array_values_by_key == "{}");
    assert(first_tuple_values_by_key_ok && first_tuple_values_by_key == "{\"first\":[-7,null,[[9]]],\"nil\":null,\"last\":[4,\"four\",[[5]]]}");
    assert(second_tuple_values_by_key_ok && second_tuple_values_by_key == "{}");
    assert(first_nested_map_values_by_key_ok && first_nested_map_values_by_key == "{\"inner\":{\"1\":\"one\",\"-2\":null},\"empty\":{}}");
    assert(second_nested_map_values_by_key_ok && second_nested_map_values_by_key == "{}");
    assert(first_tuple_array_values_by_key_ok && first_tuple_array_values_by_key == "{\"numbers\":[7,[1,-2]],\"empty\":[9,[]],\"nil\":[11,null]}");
    assert(second_tuple_array_values_by_key_ok && second_tuple_array_values_by_key == "{}");
    assert(first_nested_components_ok && first_nested_components == "{\"id\":-3,\"nested\":{\"label\":\"inner\",\"score\":9,\"deeper\":{\"root\":{\"leaf\":3}}},\"flags\":{\"one\":1,\"nil\":null}}");
    assert(second_nested_components_ok && second_nested_components == "{\"id\":7,\"nested\":{\"label\":\"last\",\"score\":-2,\"deeper\":{\"root\":{\"leaf\":null}}},\"flags\":{}}");
    assert(first_ipv4_values_ok && first_ipv4_values == "[\"192.0.2.1\",\"198.51.100.7\"]");
    assert(second_ipv4_values_ok && second_ipv4_values == "[]");
    assert(first_ipv6_values_ok && first_ipv6_values == "[\"2001:db8:0:0:0:0:0:1\"]");
    assert(second_ipv6_values_ok && second_ipv6_values == "[]");
    assert(first_ipv4_by_key_ok && first_ipv4_by_key == "{\"loopback-test\":\"127.0.0.1\"}");
    assert(first_ipv6_by_key_ok && first_ipv6_by_key == "{\"documentation\":\"2001:db8:0:0:0:0:0:2\"}");
    assert(first_nested_array_tuple_field_ok && first_nested_array_tuple_field == nested_tuple_map_expected[0]);
    assert(second_nested_array_tuple_field_ok && second_nested_array_tuple_field == nested_tuple_map_expected[1]);
    var deep_array_128_expected: u8[>..] = [];
    for _ in 128 { deep_array_128_expected.push('['); }
    deep_array_128_expected.append("17");
    for _ in 128 { deep_array_128_expected.push(']'); }
    assert(first_deep_array_128_ok && first_deep_array_128 == deep_array_128_expected);
    assert(second_deep_array_128_ok && second_deep_array_128 == "[]");
    assert(first_array_map_ok && first_array_map == "[{\"first\":\"alpha\",\"missing\":null},{}]");
    assert(second_array_map_ok && second_array_map == "[]");
    assert(first_array_map_arrays_ok && first_array_map_arrays == "[{\"empty\":[],\"scores\":[2,3]},{}]");
    assert(second_array_map_arrays_ok && second_array_map_arrays == "[]");
    assert(first_array_map_tuples_ok && first_array_map_tuples == "[{\"first\":{\"caption\":\"one\",\"score\":10},\"second\":{\"caption\":\"two\",\"score\":20}},{}]");
    assert(second_array_map_tuples_ok && second_array_map_tuples == "[]");
    assert(first_tuple_array_map_tuples_ok && first_tuple_array_map_tuples == array_map_tuple_expected[0]);
    assert(second_tuple_array_map_tuples_ok && second_tuple_array_map_tuples == array_map_tuple_expected[1]);
    assert(first_array_map_nested_ok && first_array_map_nested == "[{\"empty\":{},\"inner\":{\"-2\":null,\"1\":\"one\"}},{}]");
    assert(second_array_map_nested_ok && second_array_map_nested == "[]");
    assert(first_tuple_array_map_nested_ok && first_tuple_array_map_nested == array_map_nested_expected[0]);
    assert(second_tuple_array_map_nested_ok && second_tuple_array_map_nested == array_map_nested_expected[1]);
    assert(first_array_map_tuple_arrays_ok && first_array_map_tuple_arrays == "[{\"scores\":[{\"id\":1,\"label\":\"alpha\"},{\"id\":2,\"label\":null}],\"empty\":[]},{}]");
    assert(second_array_map_tuple_arrays_ok && second_array_map_tuple_arrays == "[]");
    assert(first_tuple_array_map_tuple_arrays_ok && first_tuple_array_map_tuple_arrays == array_map_tuple_arrays_expected[0]);
    assert(second_tuple_array_map_tuple_arrays_ok && second_tuple_array_map_tuple_arrays == array_map_tuple_arrays_expected[1]);
    let first_delta, first_delta_ok = Native::ClickHouseNativeResultInt64(result, 2, 0);
    let second_delta, second_delta_ok = Native::ClickHouseNativeResultInt64(result, 2, 1);
    assert(first_delta_ok && first_delta == -5 && second_delta_ok && second_delta == 123);
    let first_wide, first_wide_ok = Native::ClickHouseNativeResultInt64(result, 3, 0);
    let second_wide, second_wide_ok = Native::ClickHouseNativeResultInt64(result, 3, 1);
    assert(first_wide_ok && first_wide == -5000000000 && second_wide_ok && second_wide == 5000000000);
    let first_active, first_active_ok = Native::ClickHouseNativeResultBool(result, 4, 0);
    let second_active, second_active_ok = Native::ClickHouseNativeResultBool(result, 4, 1);
    assert(first_active_ok && first_active && second_active_ok && !second_active);
    let first_rate_bits, first_rate_ok = Native::ClickHouseNativeResultFloat64Bits(result, 5, 0);
    let second_rate_bits, second_rate_ok = Native::ClickHouseNativeResultFloat64Bits(result, 5, 1);
    let first_fixed, first_fixed_ok = Native::ClickHouseNativeResultString(result, 6, 0);
    let second_fixed, second_fixed_ok = Native::ClickHouseNativeResultString(result, 6, 1);
    let first_date, first_date_ok = Native::ClickHouseNativeResultUInt64(result, 7, 0);
    let second_date, second_date_ok = Native::ClickHouseNativeResultUInt64(result, 7, 1);
    let first_date_text, first_date_text_ok = Native::ClickHouseNativeResultDateText(result, 7, 0);
    let second_date_text, second_date_text_ok = Native::ClickHouseNativeResultDateText(result, 7, 1);
    let first_date32, first_date32_ok = Native::ClickHouseNativeResultInt64(result, 8, 0);
    let second_date32, second_date32_ok = Native::ClickHouseNativeResultInt64(result, 8, 1);
    let first_date32_text, first_date32_text_ok = Native::ClickHouseNativeResultDate32Text(result, 8, 0);
    let second_date32_text, second_date32_text_ok = Native::ClickHouseNativeResultDate32Text(result, 8, 1);
    let null_date_text, null_date_text_ok = Native::ClickHouseNativeResultDateText(result, 18, 0);
    let nullable_date_text, nullable_date_text_ok = Native::ClickHouseNativeResultDateText(result, 18, 1);
    let first_time, first_time_ok = Native::ClickHouseNativeResultUInt64(result, 9, 0);
    let second_time, second_time_ok = Native::ClickHouseNativeResultUInt64(result, 9, 1);
    let first_time_text, first_time_text_ok = Native::ClickHouseNativeResultDateTimeUTCText(result, 9, 0);
    let second_time_text, second_time_text_ok = Native::ClickHouseNativeResultDateTimeUTCText(result, 9, 1);
    let first_time64, first_time64_ok = Native::ClickHouseNativeResultInt64(result, 10, 0);
    let second_time64, second_time64_ok = Native::ClickHouseNativeResultInt64(result, 10, 1);
    let first_time64_text, first_time64_text_ok = Native::ClickHouseNativeResultDateTime64UTCText(result, 10, 0);
    let second_time64_text, second_time64_text_ok = Native::ClickHouseNativeResultDateTime64UTCText(result, 10, 1);
    let first_nullable, first_nullable_ok = Native::ClickHouseNativeResultInt64(result, 11, 0);
    let second_nullable, second_nullable_ok = Native::ClickHouseNativeResultInt64(result, 11, 1);
    let first_is_null, first_is_null_ok = Native::ClickHouseNativeResultIsNull(result, 11, 0);
    let second_is_null, second_is_null_ok = Native::ClickHouseNativeResultIsNull(result, 11, 1);
    let first_amount32, first_amount32_scale, first_amount32_ok = Native::ClickHouseNativeResultDecimal(result, 12, 0);
    let second_amount32, second_amount32_scale, second_amount32_ok = Native::ClickHouseNativeResultDecimal(result, 12, 1);
    let first_amount64, first_amount64_scale, first_amount64_ok = Native::ClickHouseNativeResultDecimal(result, 13, 0);
    let second_amount64, second_amount64_scale, second_amount64_ok = Native::ClickHouseNativeResultDecimal(result, 13, 1);
    let first_maybe_amount64, first_maybe_amount64_scale, first_maybe_amount64_ok = Native::ClickHouseNativeResultDecimal(result, 14, 0);
    let second_maybe_amount64, second_maybe_amount64_scale, second_maybe_amount64_ok = Native::ClickHouseNativeResultDecimal(result, 14, 1);
    let first_amount64_text, first_amount64_text_scale, first_amount64_text_ok = Native::ClickHouseNativeResultDecimalText(result, 13, 0);
    let first_amount128, first_amount128_scale, first_amount128_ok = Native::ClickHouseNativeResultDecimalText(result, 15, 0);
    let second_amount128, second_amount128_scale, second_amount128_ok = Native::ClickHouseNativeResultDecimalText(result, 15, 1);
    let first_amount256, first_amount256_scale, first_amount256_ok = Native::ClickHouseNativeResultDecimalText(result, 16, 0);
    let second_amount256, second_amount256_scale, second_amount256_ok = Native::ClickHouseNativeResultDecimalText(result, 16, 1);
    let first_maybe_amount128, first_maybe_amount128_scale, first_maybe_amount128_ok = Native::ClickHouseNativeResultDecimalText(result, 17, 0);
    let second_maybe_amount128, second_maybe_amount128_scale, second_maybe_amount128_ok = Native::ClickHouseNativeResultDecimalText(result, 17, 1);
    let first_maybe_amount128_null, first_maybe_amount128_null_ok = Native::ClickHouseNativeResultIsNull(result, 17, 0);
    assert(first_rate_ok && first_rate_bits == 0x3FF8000000000000);
    assert(second_rate_ok && second_rate_bits == 0xC002000000000000);
    assert(first_fixed_ok && first_fixed == "A\x00\x00\x00");
    assert(second_fixed_ok && second_fixed == "WXYZ");
    assert(first_date_ok && first_date == 20000 && second_date_ok && second_date == 20001);
    assert(first_date32_ok && first_date32 == -5 && second_date32_ok && second_date32 == 10);
    assert(first_date_text_ok && first_date_text == "2024-10-04" && second_date_text_ok && second_date_text == "2024-10-05");
    assert(first_date32_text_ok && first_date32_text == "1969-12-27" && second_date32_text_ok && second_date32_text == "1970-01-11");
    assert(!null_date_text_ok && null_date_text.len == 0);
    assert(nullable_date_text_ok && nullable_date_text == "2024-10-04");
    assert(first_time_ok && first_time == 1700000000 && second_time_ok && second_time == 1700000001);
    assert(first_time_text_ok && first_time_text == "2023-11-14 22:13:20");
    assert(second_time_text_ok && second_time_text == "2023-11-14 22:13:21");
    assert(first_time64_ok && first_time64 == 1700000000123 && second_time64_ok && second_time64 == -500);
    assert(first_time64_text_ok && first_time64_text == "2023-11-14 22:13:20.123");
    assert(second_time64_text_ok && second_time64_text == "1969-12-31 23:59:59.500");
    assert(!first_nullable_ok && first_nullable == 0);
    assert(second_nullable_ok && second_nullable == 7);
    assert(first_is_null_ok && first_is_null && second_is_null_ok && !second_is_null);
    assert(first_amount32_ok && first_amount32 == -1234 && first_amount32_scale == 2);
    assert(second_amount32_ok && second_amount32 == 54321 && second_amount32_scale == 2);
    assert(first_amount64_ok && first_amount64 == -12345678901234 && first_amount64_scale == 4);
    assert(second_amount64_ok && second_amount64 == 987654321000 && second_amount64_scale == 4);
    assert(!first_maybe_amount64_ok && first_maybe_amount64 == 0 && first_maybe_amount64_scale == 0);
    assert(second_maybe_amount64_ok && second_maybe_amount64 == -7654321 && second_maybe_amount64_scale == 4);
    assert(first_amount64_text_ok && first_amount64_text == "-12345678901234" && first_amount64_text_scale == 4);
    assert(first_amount128_ok && first_amount128 == "123456789012345678901234567890123456" && first_amount128_scale == 4);
    assert(second_amount128_ok && second_amount128 == "-123456789012345678901234567890123456" && second_amount128_scale == 4);
    assert(first_amount256_ok && first_amount256 == "123456789012345678901234567890123456789012345678901234567890" && first_amount256_scale == 6);
    assert(second_amount256_ok && second_amount256 == "-123456789012345678901234567890123456789012345678901234567890" && second_amount256_scale == 6);
    assert(!first_maybe_amount128_ok && first_maybe_amount128.len == 0 && first_maybe_amount128_scale == 0);
    assert(second_maybe_amount128_ok && second_maybe_amount128 == "-12345678901234567890" && second_maybe_amount128_scale == 4);
    assert(first_maybe_amount128_null_ok && first_maybe_amount128_null);
    let wrong_decimal, wrong_decimal_scale, wrong_decimal_ok = Native::ClickHouseNativeResultDecimal(result, 2, 0);
    assert(!wrong_decimal_ok && wrong_decimal == 0 && wrong_decimal_scale == 0);
    let wrong_type, wrong_type_ok = Native::ClickHouseNativeResultInt64(result, 0, 0);
    let wrong_date_type, wrong_date_type_ok = Native::ClickHouseNativeResultDateText(result, 0, 0);
    let wrong_datetime_type, wrong_datetime_type_ok = Native::ClickHouseNativeResultDateTimeUTCText(result, 7, 0);
    let out_of_range, out_of_range_ok = Native::ClickHouseNativeResultUInt64(result, 0, 2);
    assert(!wrong_type_ok && wrong_type == 0 && !out_of_range_ok && out_of_range == 0);
    assert(!wrong_date_type_ok && wrong_date_type.len == 0);
    assert(!wrong_datetime_type_ok && wrong_datetime_type.len == 0);

    var settings: Native::ClickHouseNativeSetting[>..] = [
        Native::ClickHouseNativeSetting { key: "max_execution_time", value: "60", important: true, custom: false },
        Native::ClickHouseNativeSetting { key: "custom_label", value: "O'Neil", important: false, custom: true },
    ];
    var parameters: Native::ClickHouseNativeParameter[>..] = [
        Native::ClickHouseNativeParameter {
            key: "name", value: "O'Neil",
        },
    ];
    let options_error = Native::ClickHouseNativeQueryWithOptions(client, "SELECT {name:String}", settings, parameters, result);
    assert(options_error.code == 0 && result.rows == 2);

    var signed_array_values:   i64[>..]                                     = [-42, 0, 31];
    var unsigned_array_values: u64[>..]                                     = [0, 18446744073709551615];
    var bool_array_values:     bool[>..]                                    = [true, false, true];
    var float_array_values:    f64[>..]                                     = [0.0, 1.0, -0.5];
    var float32_array_values:  f32[>..]                                     = [0.1, -0.5];
    var string_array_values:   const u8[:][>..]                             = ["alpha", "beta"];
    var map_entries:           Native::ClickHouseNativeMapEntry[>..]        = [];
    var int64_map_entries:     Native::ClickHouseNativeInt64MapEntry[>..]   = [];
    var uint64_map_entries:    Native::ClickHouseNativeUInt64MapEntry[>..]  = [];
    var bool_map_entries:      Native::ClickHouseNativeBoolMapEntry[>..]    = [];
    var float64_map_entries:   Native::ClickHouseNativeFloat64MapEntry[>..] = [];
    var datetime_array_values: Native::ClickHouseNativeDateTimeValue[>..]   = [];
    map_entries.push(Native::ClickHouseNativeMapEntry { key: "first", value: "one" });
    int64_map_entries.push(Native::ClickHouseNativeInt64MapEntry { key: "negative", value: -1 });
    int64_map_entries.push(Native::ClickHouseNativeInt64MapEntry { key: "max", value: 9223372036854775807 });
    uint64_map_entries.push(Native::ClickHouseNativeUInt64MapEntry { key: "zero", value: 0 });
    uint64_map_entries.push(Native::ClickHouseNativeUInt64MapEntry { key: "max", value: 18446744073709551615 });
    bool_map_entries.push(Native::ClickHouseNativeBoolMapEntry { key: "enabled", value: true });
    bool_map_entries.push(Native::ClickHouseNativeBoolMapEntry { key: "disabled", value: false });
    float64_map_entries.push(Native::ClickHouseNativeFloat64MapEntry { key: "fraction", value: -0.5 });
    float64_map_entries.push(Native::ClickHouseNativeFloat64MapEntry { key: "large", value: 1e6 });
    datetime_array_values.push(Native::ClickHouseNativeDateTimeValue { unix_seconds: 0, nanoseconds: 123456789, scale: 3 });
    datetime_array_values.push(Native::ClickHouseNativeDateTimeValue { unix_seconds: -1, nanoseconds: 500000000, scale: 3 });
    var decimal_array_values: const u8[:][>..] = ["-12345678901234.5678", "0.0000"];
    var decimal_map_entries: Native::ClickHouseNativeDecimalMapEntry[>..] = [
        Native::ClickHouseNativeDecimalMapEntry { key: "negative", value: "-12345678901234.5678" },
        Native::ClickHouseNativeDecimalMapEntry { key: "zero", value: "0.0000" },
    ];
    var uuid_map_entries: Native::ClickHouseNativeUUIDMapEntry[>..] = [
        Native::ClickHouseNativeUUIDMapEntry {
            key: "first", value: "\x00\x01\x02\x03\x04\x05\x06\x07\x08\x09\x0A\x0B\x0C\x0D\x0E\x0F",
        },
        Native::ClickHouseNativeUUIDMapEntry { key: "missing", value: "", is_null: true },
    ];
    var any_payload_array_builder = X::AnyArrayBegin();
    let any_payload_three = X::AnyInt(3);
    let any_payload_four = X::AnyInt(4);
    assert(X::AnyArrayAppend(any_payload_array_builder, any_payload_three));
    assert(X::AnyArrayAppend(any_payload_array_builder, any_payload_four));
    let any_payload_array = X::AnyArrayFinish(any_payload_array_builder);
    var any_payload_map_builder = X::AnyMapBegin();
    let any_payload_key = X::AnyString("numbers");
    assert(X::AnyMapAppend(any_payload_map_builder, any_payload_key, any_payload_array));
    let any_payload_map = X::AnyMapFinish(any_payload_map_builder);
    var any_payload_backing: u8[>..] = [];
    let any_payload_parameter = Native::ClickHouseNativeParameterAny(
        "any_payload", any_payload_map, any_payload_backing,
    );
    var typed_parameters: Native::ClickHouseNativeParameter[>..] = [
        Native::ClickHouseNativeParameterInt64("signed", -42),
        Native::ClickHouseNativeParameterUInt64("unsigned", 18446744073709551615),
        Native::ClickHouseNativeParameterBool("enabled", true),
        Native::ClickHouseNativeParameterFloat64("ratio", -12.5),
        Native::ClickHouseNativeParameterFloat32("ratio32", 0.1),
        Native::ClickHouseNativeParameterDecimal("amount", "-12345678901234.5678"),
        Native::ClickHouseNativeParameterDecimalArray("amounts", decimal_array_values),
        Native::ClickHouseNativeParameterDecimalMap("amounts_by_key", decimal_map_entries),
        Native::ClickHouseNativeParameterUUIDMap("uuid_mapping", uuid_map_entries),
        Native::ClickHouseNativeParameterDateTimeUTC("timestamp", 0, 123456789, 3),
        Native::ClickHouseNativeParameterInt64Array("signed_array", signed_array_values),
        Native::ClickHouseNativeParameterUInt64Array("unsigned_array", unsigned_array_values),
        Native::ClickHouseNativeParameterBoolArray("bool_array", bool_array_values),
        Native::ClickHouseNativeParameterFloat64Array("float_array", float_array_values),
        Native::ClickHouseNativeParameterFloat32Array("float32_array", float32_array_values),
        Native::ClickHouseNativeParameterStringArray("labels", string_array_values),
        Native::ClickHouseNativeParameterStringMap("mapping", map_entries),
        Native::ClickHouseNativeParameterInt64Map("signed_mapping", int64_map_entries),
        Native::ClickHouseNativeParameterUInt64Map("unsigned_mapping", uint64_map_entries),
        Native::ClickHouseNativeParameterBoolMap("bool_mapping", bool_map_entries),
        Native::ClickHouseNativeParameterFloat64Map("float_mapping", float64_map_entries),
        Native::ClickHouseNativeParameterDateTimeUTCArray("timestamps", datetime_array_values),
        any_payload_parameter,
    ];
    let typed_options_error = Native::ClickHouseNativeQueryWithOptions(
        client,
        "SELECT {signed:Int64}, {unsigned:UInt64}, {enabled:Bool}, {ratio:Float64}, {ratio32:Float32}, {amount:Decimal(18, 4)}, {amounts:Array(Decimal(18, 4))}, {amounts_by_key:Map(String, Decimal(18, 4))}, {uuid_mapping:Map(String, UUID)}, {timestamp:DateTime64(3)}, {signed_array:Array(Int64)}, {unsigned_array:Array(UInt64)}, {bool_array:Array(Bool)}, {float_array:Array(Float64)}, {float32_array:Array(Float32)}, {labels:Array(String)}, {mapping:Map(String,String)}, {signed_mapping:Map(String,Int64)}, {unsigned_mapping:Map(String,UInt64)}, {bool_mapping:Map(String,Bool)}, {float_mapping:Map(String,Float64)}, {timestamps:Array(DateTime64(3))}, {any_payload:Map(String, Array(Int64))}",
        settings,
        typed_parameters,
        result,
    );
    assert(typed_options_error.code == 0 && result.rows == 2);

    let exec_error = Native::ClickHouseNativeExec(client, "CREATE TABLE test (id UInt64) ENGINE = Memory");
    assert(exec_error.code == 0);

    var insert_ids:          u64[>..]          = [42, 99];
    var insert_names:        const u8[:][>..]  = ["a", "bc"];
    var insert_active:       bool[>..]         = [true, false];
    var insert_deltas:       i64[>..]          = [-5, 123];
    var insert_small_deltas: i32[>..]          = [-5, 123];
    var insert_counts:       u32[>..]          = [70000, 4294967295];
    var insert_deltas16:     i16[>..]          = [-32768, 32767];
    var insert_counts16:     u16[>..]          = [0, 65535];
    var insert_deltas8:      i8[>..]           = [-128, 127];
    var insert_counts8:      u8[>..]           = [0, 255];
    var insert_ratios32:     f32[>..]          = [0.1, -2.5];
    var insert_ratios64:     f64[>..]          = [1.5, -0.25];
    var insert_dates:        u16[>..]          = [0, 20000];
    var insert_dates32:      i32[>..]          = [-1, 123456];
    var insert_times:        u32[>..]          = [0, 1700000000];
    var insert_ticks:        i64[>..]          = [123456789, -1];
    var insert_uuids:        const u8[:][>..]  = ["\x00\x01\x02\x03\x04\x05\x06\x07\x08\x09\x0A\x0B\x0C\x0D\x0E\x0F", "\x10\x11\x12\x13\x14\x15\x16\x17\x18\x19\x1A\x1B\x1C\x1D\x1E\x1F"];
    var insert_ipv4s:        u32[>..]          = [0xC0A80102, 0x08080808];
    var insert_ipv6s:        const u8[:][>..]  = ["\x00\x01\x02\x03\x04\x05\x06\x07\x08\x09\x0A\x0B\x0C\x0D\x0E\x0F", "\xF0\xE1\xD2\xC3\xB4\xA5\x96\x87\x78\x69\x5A\x4B\x3C\x2D\x1E\x0F"];
    var insert_fixed_values: const u8[:][>..]  = ["x", "data"];
    var insert_amounts:      const u8[:][>..]  = ["12.34", "-0.5"];
    var nums_first:          i64[>..]          = [1, 2];
    var nums_empty:          i64[>..]          = [];
    var nums_rows:           const i64[:][>..] = [nums_first, nums_empty];
    let labels_column_name = "labels";
    var labels_first: const u8[:][>..]    = ["ok", ""];
    var labels_empty: const u8[:][>..]    = [];
    var labels_rows:  const u8[:][:][>..] = [labels_first, labels_empty];
    var uuid_arrays_first: const u8[:][>..] = [
        "\xA0\xA1\xA2\xA3\xA4\xA5\xA6\xA7\xA8\xA9\xAA\xAB\xAC\xAD\xAE\xAF",
        "\xB0\xB1\xB2\xB3\xB4\xB5\xB6\xB7\xB8\xB9\xBA\xBB\xBC\xBD\xBE\xBF",
    ];
    var uuid_arrays_empty: const u8[:][>..]    = [];
    var uuid_arrays_rows:  const u8[:][:][>..] = [uuid_arrays_first, uuid_arrays_empty];
    var insert_columns: Native::ClickHouseNativeInputColumn[>..] = [
        Native::ClickHouseNativeInsertUInt64Column("id", insert_ids),
        Native::ClickHouseNativeInsertStringColumn("name", insert_names),
        Native::ClickHouseNativeInsertBoolColumn("active", insert_active),
        Native::ClickHouseNativeInsertInt64Column("delta", insert_deltas),
        Native::ClickHouseNativeInsertInt32Column("delta32", insert_small_deltas),
        Native::ClickHouseNativeInsertUInt32Column("count32", insert_counts),
        Native::ClickHouseNativeInsertInt16Column("delta16", insert_deltas16),
        Native::ClickHouseNativeInsertUInt16Column("count16", insert_counts16),
        Native::ClickHouseNativeInsertInt8Column("delta8", insert_deltas8),
        Native::ClickHouseNativeInsertUInt8Column("count8", insert_counts8),
        Native::ClickHouseNativeInsertFloat32Column("ratio32", insert_ratios32),
        Native::ClickHouseNativeInsertFloat64Column("ratio64", insert_ratios64),
        Native::ClickHouseNativeInsertDateColumn("date", insert_dates),
        Native::ClickHouseNativeInsertDate32Column("date32", insert_dates32),
        Native::ClickHouseNativeInsertDateTimeColumn("time", insert_times),
        Native::ClickHouseNativeInsertDateTime64Column("time64", insert_ticks, 3),
        Native::ClickHouseNativeInsertUUIDColumn("uuid", insert_uuids),
        Native::ClickHouseNativeInsertIPv4Column("ipv4", insert_ipv4s),
        Native::ClickHouseNativeInsertIPv6Column("ipv6", insert_ipv6s),
        Native::ClickHouseNativeInsertFixedStringColumn("fixed", insert_fixed_values, 4),
        Native::ClickHouseNativeInsertDecimalColumn("amount", insert_amounts, 9, 2),
        Native::ClickHouseNativeInsertArrayInt64Column("nums", nums_rows),
        Native::ClickHouseNativeInsertArrayStringColumn(labels_column_name, labels_rows),
        Native::ClickHouseNativeInsertArrayUUIDColumn("uuid_arrays", uuid_arrays_rows),
    ];
    let insert_error = Native::ClickHouseNativeInsert(
        client, "INSERT INTO test (id, name, active, delta, delta32, count32, delta16, count16, delta8, count8, ratio32, ratio64, date, date32, time, time64, uuid, ipv4, ipv6, fixed, amount, nums, labels, uuid_arrays)", insert_columns,
    );
    if insert_error.code != 0 {
        L::Print(insert_error.call);
        if client.last_error.len > 0 { L::Print(client.last_error); }
    }
    assert(insert_error.code == 0);
    Native::ClickHouseNativeClose(client);

    let compressed_client, compressed_connect_error = Native::ClickHouseNativeConnectLZ4(
        "127.0.0.1", port, "default", "default", "", 1000,
    );
    assert(compressed_connect_error.code == 0);
    var compressed_result = Native::ClickHouseNativeResult { .. };
    let compressed_query_error = Native::ClickHouseNativeQuery(compressed_client, "SELECT 42", compressed_result);
    assert(compressed_query_error.code == 0 && compressed_result.rows == 0);
    assert(Native::ClickHouseNativeResultColumnCount(compressed_result) == 0);
    Native::ClickHouseNativeClose(compressed_client);

    let zstd_client, zstd_connect_error = Native::ClickHouseNativeConnectZSTD(
        "127.0.0.1", port, "default", "default", "", 1000,
    );
    assert(zstd_connect_error.code == 0);
    var zstd_result = Native::ClickHouseNativeResult { .. };
    let zstd_query_error = Native::ClickHouseNativeQuery(zstd_client, "SELECT 42", zstd_result);
    assert(zstd_query_error.code == 0 && zstd_result.rows == 0);
    assert(Native::ClickHouseNativeResultColumnCount(zstd_result) == 0);
    Native::ClickHouseNativeClose(zstd_client);

    var tls_port_text: u8[>..] = [];
    assert(env("GOTRO_CLICKHOUSE_TLS_TEST_PORT", tls_port_text));
    var tls_port: i64 = 0;
    for byte in tls_port_text {
        assert(byte >= '0' && byte <= '9');
        tls_port = tls_port * 10 + (byte - '0');
    }
    var ca_path: u8[>..] = [];
    assert(env("GOTRO_CLICKHOUSE_TLS_CA", ca_path));
    var ca_pem: u8[>..] = [];
    assert(read_file(ca_path, ca_pem));
    let tls_client, tls_connect_error = Native::ClickHouseNativeConnectTLS(
        "127.0.0.1", tls_port, "default", "default", "", ca_pem, 1000,
    );
    assert(tls_connect_error.code == 0);
    var tls_result = Native::ClickHouseNativeResult { .. };
    let tls_query_error = Native::ClickHouseNativeQuery(tls_client, "SELECT id, name FROM test", tls_result);
    assert(tls_query_error.code == 0 && tls_result.rows == 2);
    let tls_first_id, tls_first_id_ok = Native::ClickHouseNativeResultUInt64(tls_result, 0, 0);
    let tls_first_name, tls_first_name_ok = Native::ClickHouseNativeResultString(tls_result, 1, 0);
    assert(tls_first_id_ok && tls_first_id == 42 && tls_first_name_ok && tls_first_name == "a");
    Native::ClickHouseNativeClose(tls_client);

    let tls_zstd_client, tls_zstd_connect_error = Native::ClickHouseNativeConnectTLSZSTD(
        "127.0.0.1", tls_port, "default", "default", "", ca_pem, 1000,
    );
    assert(tls_zstd_connect_error.code == 0);
    var tls_zstd_result = Native::ClickHouseNativeResult { .. };
    let tls_zstd_query_error = Native::ClickHouseNativeQuery(tls_zstd_client, "SELECT 42", tls_zstd_result);
    assert(tls_zstd_query_error.code == 0 && tls_zstd_result.rows == 0);
    assert(Native::ClickHouseNativeResultColumnCount(tls_zstd_result) == 0);
    Native::ClickHouseNativeClose(tls_zstd_client);

    var mismatch_port_text: u8[>..] = [];
    assert(env("GOTRO_CLICKHOUSE_TLS_MISMATCH_PORT", mismatch_port_text));
    var mismatch_port: i64 = 0;
    for byte in mismatch_port_text {
        assert(byte >= '0' && byte <= '9');
        mismatch_port = mismatch_port * 10 + (byte - '0');
    }
    var mismatch_ca_path: u8[>..] = [];
    assert(env("GOTRO_CLICKHOUSE_TLS_MISMATCH_CA", mismatch_ca_path));
    var mismatch_ca_pem: u8[>..] = [];
    assert(read_file(mismatch_ca_path, mismatch_ca_pem));
    let _, mismatch_error = Native::ClickHouseNativeConnectTLS(
        "127.0.0.1", mismatch_port, "default", "default", "", mismatch_ca_pem, 1000,
    );
    assert(mismatch_error.code != 0);

    var timezone_port_text: u8[>..] = [];
    assert(env("GOTRO_CLICKHOUSE_TIMEZONE_TEST_PORT", timezone_port_text));
    var timezone_port: i64 = 0;
    for byte in timezone_port_text {
        assert(byte >= '0' && byte <= '9');
        timezone_port = timezone_port * 10 + (byte - '0');
    }
    let timezone_client, timezone_connect_error = Native::ClickHouseNativeConnect(
        "127.0.0.1", timezone_port, "default", "default", "", 1000,
    );
    if timezone_connect_error.code != 0 { L::Print(timezone_connect_error.call); }
    assert(timezone_connect_error.code == 0);
    var timezone_result = Native::ClickHouseNativeResult { .. };
    let timezone_query_error = Native::ClickHouseNativeQuery(
        timezone_client,
        "SELECT toDateTime(1700000000, 'Asia/Jakarta') AS local_time, toDateTime64('2023-11-14 22:13:20.123', 3, 'Asia/Jakarta') AS local_time64, toDateTime64('2024-07-01 02:00:00.456', 3, 'Europe/Amsterdam') AS dst_time64, toDateTime64('2023-11-14 22:13:20.123', 3) AS server_time64, [toDateTime(1700000000, 'Asia/Jakarta')] AS array_time, map('one', toDateTime64('2023-11-14 22:13:20.123', 3, 'Asia/Jakarta')) AS map_time, tuple(toDateTime(1700000000, 'Asia/Jakarta'), toDateTime64('2024-07-01 02:00:00.456', 3, 'Europe/Amsterdam')) AS tuple_time, [[toDateTime64('2023-11-14 22:13:20.123', 3, 'Asia/Jakarta')]] AS nested_array_time, map('one', tuple(toDateTime(1700000000, 'Asia/Jakarta'), toDateTime64('2024-07-01 02:00:00.456', 3, 'Europe/Amsterdam'))) AS map_tuple_time, [toDateTime64('2023-11-14 22:13:20.123', 3)] AS server_array_time, [(1, 'alpha'), (2, 'beta')] AS tuple_array_time, [[(1, 'alpha'), (2, 'beta')], []] AS nested_tuple_array_time, map('group', [(toInt32(1), 'alpha')]) AS map_tuple_array_time, tuple(toInt32(7), CAST([(toInt32(1), 'alpha'), (toInt32(2), 'beta')], 'Array(Tuple(Int32, String))')) AS tuple_array_field, tuple('group', CAST([[(toInt32(3), 'gamma')], []], 'Array(Array(Tuple(Int32, String)))')) AS nested_tuple_array_field, CAST(tuple(CAST([(toInt32(31), ('chapter', (toInt32(41), 'deep-a'))), (toInt32(32), ('verse', CAST(NULL, 'Nullable(Tuple(score Int32, marker String))')))], 'Array(Tuple(id Int32, metadata Tuple(label String, details Nullable(Tuple(score Int32, marker String)))))')), 'Tuple(array_deep_tuple Array(Tuple(id Int32, metadata Tuple(label String, details Nullable(Tuple(score Int32, marker String))))))') AS deep_tuple_array_field",
        timezone_result,
    );
    if timezone_query_error.code != 0 { L::Print(timezone_query_error.call); }
    assert(timezone_query_error.code == 0 && timezone_result.rows == 1);
    let local_time_text, local_time_ok = Native::ClickHouseNativeResultDateTimeText(timezone_result, 0, 0);
    let local_time64_text, local_time64_ok = Native::ClickHouseNativeResultDateTime64Text(timezone_result, 1, 0);
    let dst_time64_text, dst_time64_ok = Native::ClickHouseNativeResultDateTime64Text(timezone_result, 2, 0);
    let server_time64_text, server_time64_ok = Native::ClickHouseNativeResultDateTime64Text(timezone_result, 3, 0);
    let _, server_time_utc_ok = Native::ClickHouseNativeResultDateTime64UTCText(timezone_result, 3, 0);
    assert(local_time_ok && local_time_text == "2023-11-15 05:13:20");
    assert(local_time64_ok && local_time64_text == "2023-11-15 05:13:20.123");
    assert(dst_time64_ok && dst_time64_text == "2024-07-01 02:00:00.456");
    assert(server_time64_ok && server_time64_text == "2023-11-15 05:13:20.123");
    assert(!server_time_utc_ok);
    let array_time_json, array_time_json_ok = Native::ClickHouseNativeResultJson(timezone_result, 4, 0);
    let map_time_json, map_time_json_ok = Native::ClickHouseNativeResultJson(timezone_result, 5, 0);
    let tuple_time_json, tuple_time_json_ok = Native::ClickHouseNativeResultJson(timezone_result, 6, 0);
    let nested_array_time_json, nested_array_time_json_ok = Native::ClickHouseNativeResultJson(timezone_result, 7, 0);
    let map_tuple_time_json, map_tuple_time_json_ok = Native::ClickHouseNativeResultJson(timezone_result, 8, 0);
    let server_array_time_json, server_array_time_json_ok = Native::ClickHouseNativeResultJson(timezone_result, 9, 0);
    let tuple_array_time_json, tuple_array_time_json_ok = Native::ClickHouseNativeResultJson(timezone_result, 10, 0);
    let nested_tuple_array_time_json, nested_tuple_array_time_json_ok = Native::ClickHouseNativeResultJson(timezone_result, 11, 0);
    let map_tuple_array_time_json, map_tuple_array_time_json_ok = Native::ClickHouseNativeResultJson(timezone_result, 12, 0);
    let tuple_array_field_json, tuple_array_field_json_ok = Native::ClickHouseNativeResultJson(timezone_result, 13, 0);
    let nested_tuple_array_field_json, nested_tuple_array_field_json_ok = Native::ClickHouseNativeResultJson(timezone_result, 14, 0);
    let deep_tuple_array_field_json, deep_tuple_array_field_json_ok = Native::ClickHouseNativeResultJson(timezone_result, 15, 0);
    assert(array_time_json_ok && array_time_json == "[\"2023-11-15 05:13:20\"]");
    assert(map_time_json_ok && map_time_json == "{\"one\":\"2023-11-15 05:13:20.123\"}");
    assert(tuple_time_json_ok && tuple_time_json == "[\"2023-11-15 05:13:20\",\"2024-07-01 02:00:00.456\"]");
    assert(nested_array_time_json_ok && nested_array_time_json == "[[\"2023-11-15 05:13:20.123\"]]");
    assert(map_tuple_time_json_ok && map_tuple_time_json == "{\"one\":[\"2023-11-15 05:13:20\",\"2024-07-01 02:00:00.456\"]}");
    assert(server_array_time_json_ok && server_array_time_json == "[\"2023-11-15 05:13:20.123\"]");
    assert(tuple_array_time_json_ok && tuple_array_time_json == "[[1,\"alpha\"],[2,\"beta\"]]");
    assert(nested_tuple_array_time_json_ok && nested_tuple_array_time_json == "[[[1,\"alpha\"],[2,\"beta\"]],[]]");
    assert(map_tuple_array_time_json_ok && map_tuple_array_time_json == "{\"group\":[[1,\"alpha\"]]}");
    assert(tuple_array_field_json_ok && tuple_array_field_json == "[7,[[1,\"alpha\"],[2,\"beta\"]]]");
    assert(nested_tuple_array_field_json_ok && nested_tuple_array_field_json == "[\"group\",[[[3,\"gamma\"]],[]]]");
    assert(deep_tuple_array_field_json_ok && deep_tuple_array_field_json == "{\"array_deep_tuple\":[{\"id\":31,\"metadata\":{\"label\":\"chapter\",\"details\":{\"score\":41,\"marker\":\"deep-a\"}}},{\"id\":32,\"metadata\":{\"label\":\"verse\",\"details\":null}}]}");
    var array_map_tuple_field_arrays_result = Native::ClickHouseNativeResult { .. };
    let array_map_tuple_field_arrays_error = Native::ClickHouseNativeQuery(
        timezone_client,
        "SELECT CAST([map('records', [(toInt32(1), CAST([toInt16(2), toInt16(3)], 'Array(Int16)'), tuple('alpha', toInt16(4)), map('a', toInt16(5))), (toInt32(2), CAST([], 'Array(Int16)'), tuple('beta', toInt16(6)), map('b', toInt16(7)))])], 'Array(Map(String, Array(Tuple(id Int32, scores Array(Int16), metadata Tuple(label String, score Int16), labels Map(String, Int16)))))') AS array_map_tuple_field_arrays",
        array_map_tuple_field_arrays_result,
    );
    if array_map_tuple_field_arrays_error.code != 0 {
        L::Print(array_map_tuple_field_arrays_error.call);
        if timezone_client.last_error.len > 0 { L::Print(timezone_client.last_error); }
    }
    assert(array_map_tuple_field_arrays_error.code == 0 && array_map_tuple_field_arrays_result.rows == 1);
    let array_map_tuple_field_arrays_json, array_map_tuple_field_arrays_json_ok = Native::ClickHouseNativeResultJson(
        array_map_tuple_field_arrays_result, 0, 0,
    );
    assert(array_map_tuple_field_arrays_json_ok && array_map_tuple_field_arrays_json == "[{\"records\":[{\"id\":1,\"scores\":[2,3],\"metadata\":{\"label\":\"alpha\",\"score\":4},\"labels\":{\"a\":5}},{\"id\":2,\"scores\":[],\"metadata\":{\"label\":\"beta\",\"score\":6},\"labels\":{\"b\":7}}]}]");
    var array_map_nested_tuple_field_arrays_result = Native::ClickHouseNativeResult { .. };
    let array_map_nested_tuple_field_arrays_error = Native::ClickHouseNativeQuery(
        timezone_client,
        "SELECT CAST([map('records', [(toInt32(1), CAST([toInt16(2), toInt16(3)], 'Array(Int16)'), tuple('alpha', tuple(toInt16(4), tuple(toInt16(9), tuple(toInt16(12), CAST([toInt16(15), toInt16(16)], 'Array(Int16)'), map('deep', toInt16(11)), map('group', CAST([toInt16(23), toInt16(24)], 'Array(Int16)'), CAST([tuple('riff', toInt16(31)), tuple('solo', toInt16(32))], 'Array(Tuple(kind String, score Int16))'), map('outer', map('inner', CAST([toInt16(41), toInt16(42)], 'Array(Int16)')))))))), map('a', toInt16(5))), (toInt32(2), CAST([], 'Array(Int16)'), tuple('beta', CAST(NULL, 'Nullable(Tuple(score Int16, marker Tuple(depth Int16, leaf Tuple(value Int16, samples Array(Int16), labels Map(String, Int16), buckets Map(String, Array(Int16)), events Array(Tuple(kind String, score Int16)), groups Map(String, Map(String, Array(Int16)))))))')), map('b', toInt16(7)))])], 'Array(Map(String, Array(Tuple(id Int32, scores Array(Int16), metadata Tuple(label String, details Nullable(Tuple(score Int16, marker Tuple(depth Int16, leaf Tuple(value Int16, samples Array(Int16), labels Map(String, Int16), buckets Map(String, Array(Int16)), events Array(Tuple(kind String, score Int16)), groups Map(String, Map(String, Array(Int16)))))))), labels Map(String, Int16)))))') AS array_map_nested_tuple_field_arrays",
        array_map_nested_tuple_field_arrays_result,
    );
    if array_map_nested_tuple_field_arrays_error.code != 0 {
        L::Print(array_map_nested_tuple_field_arrays_error.call);
        if timezone_client.last_error.len > 0 { L::Print(timezone_client.last_error); }
    }
    assert(array_map_nested_tuple_field_arrays_error.code == 0 && array_map_nested_tuple_field_arrays_result.rows == 1);
    let array_map_nested_tuple_field_arrays_json, array_map_nested_tuple_field_arrays_json_ok = Native::ClickHouseNativeResultJson(
        array_map_nested_tuple_field_arrays_result, 0, 0,
    );
    assert(array_map_nested_tuple_field_arrays_json_ok && array_map_nested_tuple_field_arrays_json == "[{\"records\":[{\"id\":1,\"scores\":[2,3],\"metadata\":{\"label\":\"alpha\",\"details\":{\"score\":4,\"marker\":{\"depth\":9,\"leaf\":{\"value\":12,\"samples\":[15,16],\"labels\":{\"deep\":11},\"buckets\":{\"group\":[23,24]},\"events\":[{\"kind\":\"riff\",\"score\":31},{\"kind\":\"solo\",\"score\":32}],\"groups\":{\"outer\":{\"inner\":[41,42]}}}}}},\"labels\":{\"a\":5}},{\"id\":2,\"scores\":[],\"metadata\":{\"label\":\"beta\",\"details\":null},\"labels\":{\"b\":7}}]}]");
    var nested_array_tuple_field_result = Native::ClickHouseNativeResult { .. };
    let nested_array_tuple_field_error = Native::ClickHouseNativeQuery(
        timezone_client,
        "SELECT CAST([(toInt32(1), CAST([tuple('riff', toInt16(31)), tuple('solo', toInt16(32))], 'Array(Tuple(kind String, score Int16))')), (toInt32(2), CAST([], 'Array(Tuple(kind String, score Int16))'))], 'Array(Tuple(id Int32, events Array(Tuple(kind String, score Int16))))') AS nested_array_tuple_field",
        nested_array_tuple_field_result,
    );
    if nested_array_tuple_field_error.code != 0 {
        L::Print(nested_array_tuple_field_error.call);
        if timezone_client.last_error.len > 0 { L::Print(timezone_client.last_error); }
    }
    assert(nested_array_tuple_field_error.code == 0 && nested_array_tuple_field_result.rows == 1);
    let nested_array_tuple_field_json, nested_array_tuple_field_json_ok = Native::ClickHouseNativeResultJson(
        nested_array_tuple_field_result, 0, 0,
    );
    assert(nested_array_tuple_field_json_ok && nested_array_tuple_field_json == "[{\"id\":1,\"events\":[{\"kind\":\"riff\",\"score\":31},{\"kind\":\"solo\",\"score\":32}]},{\"id\":2,\"events\":[]}]");
    var deep_array_tuple_field_result = Native::ClickHouseNativeResult { .. };
    let deep_array_tuple_field_error = Native::ClickHouseNativeQuery(
        timezone_client,
        "SELECT CAST([(toInt32(1), CAST([tuple('riff', CAST([tuple(toInt16(11))], 'Array(Tuple(code Int16))')), tuple('solo', CAST([], 'Array(Tuple(code Int16))'))], 'Array(Tuple(kind String, attempts Array(Tuple(code Int16))))'))], 'Array(Tuple(id Int32, events Array(Tuple(kind String, attempts Array(Tuple(code Int16))))))') AS deep_array_tuple_field",
        deep_array_tuple_field_result,
    );
    if deep_array_tuple_field_error.code != 0 {
        L::Print(deep_array_tuple_field_error.call);
        if timezone_client.last_error.len > 0 { L::Print(timezone_client.last_error); }
    }
    assert(deep_array_tuple_field_error.code == 0 && deep_array_tuple_field_result.rows == 1);
    let deep_array_tuple_field_json, deep_array_tuple_field_json_ok = Native::ClickHouseNativeResultJson(
        deep_array_tuple_field_result, 0, 0,
    );
    assert(deep_array_tuple_field_json_ok && deep_array_tuple_field_json == "[{\"id\":1,\"events\":[{\"kind\":\"riff\",\"attempts\":[{\"code\":11}]},{\"kind\":\"solo\",\"attempts\":[]}]}]");
    var four_level_array_tuple_field_result = Native::ClickHouseNativeResult { .. };
    let four_level_array_tuple_field_error = Native::ClickHouseNativeQuery(
        timezone_client,
        "SELECT CAST([(toInt32(1), CAST([tuple('riff', CAST([tuple(toInt16(11), CAST([tuple(toInt16(111)), tuple(toInt16(112))], 'Array(Tuple(value Int16))')), tuple(toInt16(12), CAST([], 'Array(Tuple(value Int16))'))], 'Array(Tuple(code Int16, details Array(Tuple(value Int16)))))')), tuple('solo', CAST([], 'Array(Tuple(code Int16, details Array(Tuple(value Int16)))))'))], 'Array(Tuple(kind String, attempts Array(Tuple(code Int16, details Array(Tuple(value Int16))))))')), (toInt32(2), CAST([], 'Array(Tuple(kind String, attempts Array(Tuple(code Int16, details Array(Tuple(value Int16))))))'))], 'Array(Tuple(id Int32, events Array(Tuple(kind String, attempts Array(Tuple(code Int16, details Array(Tuple(value Int16))))))))') AS four_level_array_tuple_field",
        four_level_array_tuple_field_result,
    );
    if four_level_array_tuple_field_error.code != 0 {
        L::Print(four_level_array_tuple_field_error.call);
        if timezone_client.last_error.len > 0 { L::Print(timezone_client.last_error); }
    }
    assert(four_level_array_tuple_field_error.code == 0 && four_level_array_tuple_field_result.rows == 1);
    let four_level_array_tuple_field_json, four_level_array_tuple_field_json_ok = Native::ClickHouseNativeResultJson(
        four_level_array_tuple_field_result, 0, 0,
    );
    assert(four_level_array_tuple_field_json_ok && four_level_array_tuple_field_json == "[{\"id\":1,\"events\":[{\"kind\":\"riff\",\"attempts\":[{\"code\":11,\"details\":[{\"value\":111},{\"value\":112}]},{\"code\":12,\"details\":[]}]},{\"kind\":\"solo\",\"attempts\":[]}]},{\"id\":2,\"events\":[]}]");
    var five_level_array_tuple_field_result = Native::ClickHouseNativeResult { .. };
    let five_level_array_tuple_field_error = Native::ClickHouseNativeQuery(
        timezone_client,
        "SELECT CAST([(toInt32(1), CAST([tuple('riff', CAST([tuple(toInt16(11), CAST([tuple(toInt16(111), CAST([tuple(toInt16(1111)), tuple(toInt16(1112))], 'Array(Tuple(flag Int16))')), tuple(toInt16(112), CAST([], 'Array(Tuple(flag Int16))'))], 'Array(Tuple(value Int16, markers Array(Tuple(flag Int16))))')), tuple(toInt16(12), CAST([], 'Array(Tuple(value Int16, markers Array(Tuple(flag Int16)))))'))], 'Array(Tuple(code Int16, details Array(Tuple(value Int16, markers Array(Tuple(flag Int16))))))')), tuple('solo', CAST([], 'Array(Tuple(code Int16, details Array(Tuple(value Int16, markers Array(Tuple(flag Int16))))))'))], 'Array(Tuple(kind String, attempts Array(Tuple(code Int16, details Array(Tuple(value Int16, markers Array(Tuple(flag Int16))))))))')), (toInt32(2), CAST([], 'Array(Tuple(kind String, attempts Array(Tuple(code Int16, details Array(Tuple(value Int16, markers Array(Tuple(flag Int16))))))))'))], 'Array(Tuple(id Int32, events Array(Tuple(kind String, attempts Array(Tuple(code Int16, details Array(Tuple(value Int16, markers Array(Tuple(flag Int16))))))))))') AS five_level_array_tuple_field",
        five_level_array_tuple_field_result,
    );
    if five_level_array_tuple_field_error.code != 0 {
        L::Print(five_level_array_tuple_field_error.call);
        if timezone_client.last_error.len > 0 { L::Print(timezone_client.last_error); }
    }
    assert(five_level_array_tuple_field_error.code == 0 && five_level_array_tuple_field_result.rows == 1);
    let five_level_array_tuple_field_json, five_level_array_tuple_field_json_ok = Native::ClickHouseNativeResultJson(
        five_level_array_tuple_field_result, 0, 0,
    );
    assert(five_level_array_tuple_field_json_ok && five_level_array_tuple_field_json == "[{\"id\":1,\"events\":[{\"kind\":\"riff\",\"attempts\":[{\"code\":11,\"details\":[{\"value\":111,\"markers\":[{\"flag\":1111},{\"flag\":1112}]},{\"value\":112,\"markers\":[]}]},{\"code\":12,\"details\":[]}]},{\"kind\":\"solo\",\"attempts\":[]}]},{\"id\":2,\"events\":[]}]");
    Native::ClickHouseNativeClose(timezone_client);
    print("Gotro Goose ClickHouse native row integration test: ok");
}
