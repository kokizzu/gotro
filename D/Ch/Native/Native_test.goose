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

fn assert_nullable_map(parameter: Native::ClickHouseNativeParameter) {
    let text, ok = Native::clickhouse_native_parameter_text(parameter);
    assert(ok && text == "map('missing', NULL)");
}

fn test_any_native_parameter() {
    var number_array_builder = X::AnyArrayBegin();
    let one = X::AnyInt(1);
    let two = X::AnyInt(2);
    assert(X::AnyArrayAppend(number_array_builder, one));
    assert(X::AnyArrayAppend(number_array_builder, two));
    let number_array = X::AnyArrayFinish(number_array_builder);

    var nested_map_builder = X::AnyMapBegin();
    let seven_key = X::AnyInt(7);
    let seven_value = X::AnyString("seven");
    let quote_key = X::AnyString("quote");
    let quote_value = X::AnyString("O'Neil");
    assert(X::AnyMapAppend(nested_map_builder, seven_key, seven_value));
    assert(X::AnyMapAppend(nested_map_builder, quote_key, quote_value));
    let nested_map = X::AnyMapFinish(nested_map_builder);

    var root_map_builder = X::AnyMapBegin();
    let numbers_key = X::AnyString("numbers");
    let nested_key = X::AnyString("nested");
    assert(X::AnyMapAppend(root_map_builder, numbers_key, number_array));
    assert(X::AnyMapAppend(root_map_builder, nested_key, nested_map));
    let root_map = X::AnyMapFinish(root_map_builder);
    var parameter_backing: u8[>..] = [];
    let parameter = Native::ClickHouseNativeParameterAny("payload", root_map, parameter_backing);
    let parameter_text, parameter_ok = Native::clickhouse_native_parameter_text(parameter);
    assert(parameter_ok && parameter_text == "map('numbers', [1, 2], 'nested', map(7, 'seven', 'quote', 'O\\'Neil'))");

    var parameters:  Native::ClickHouseNativeParameter[>..] = [parameter];
    var no_settings: Native::ClickHouseNativeSetting[>..]   = [];
    let request, request_ok = Native::ClickHouseNativeQueryRequestWithOptions(
        "SELECT {payload:Map(String, Array(Int64))}", 54460, no_settings, parameters,
    );
    assert(request_ok && find(request, "numbers") >= 0 && find(request, "seven") >= 0 && find(request, "Neil") >= 0);

    var float32_msgpack: u8[>..] = [];
    S::MsgpAppendFloat32(float32_msgpack, 0.1);
    let float32_value, float32_valid = X::AnyFromMsgp(float32_msgpack);
    var float32_backing: u8[>..] = [];
    let float32_parameter = Native::ClickHouseNativeParameterAny("float32", float32_value, float32_backing);
    let float32_text, float32_ok = Native::clickhouse_native_parameter_text(float32_parameter);
    assert(float32_valid && float32_ok && float32_text == "0.1");

    let binary_value = X::AnyBinary("\x00\xFF");
    var binary_backing: u8[>..] = [];
    let binary_parameter = Native::ClickHouseNativeParameterAny("binary", binary_value, binary_backing);
    let binary_text, binary_ok = Native::clickhouse_native_parameter_text(binary_parameter);
    assert(binary_ok && binary_text == "[0, 255]");

    var invalid_key_builder = X::AnyMapBegin();
    let invalid_key = X::AnyNull();
    let valid_value = X::AnyInt(1);
    assert(X::AnyMapAppend(invalid_key_builder, invalid_key, valid_value));
    let invalid_key_map = X::AnyMapFinish(invalid_key_builder);
    var invalid_key_backing: u8[>..] = [];
    let invalid_key_parameter = Native::ClickHouseNativeParameterAny("invalid", invalid_key_map, invalid_key_backing);
    let _, invalid_key_ok = Native::clickhouse_native_parameter_text(invalid_key_parameter);
    assert(!invalid_key_ok);

    let extension_value = X::AnyExtension(5, "unsupported");
    var extension_backing: u8[>..] = [];
    let extension_parameter = Native::ClickHouseNativeParameterAny("invalid", extension_value, extension_backing);
    let _, extension_ok = Native::clickhouse_native_parameter_text(extension_parameter);
    assert(!extension_ok);

    var deep_value = X::AnyInt(1);
    for _ in 65 {
        var deep_builder = X::AnyArrayBegin();
        assert(X::AnyArrayAppend(deep_builder, deep_value));
        deep_value = X::AnyArrayFinish(deep_builder);
    }
    var deep_backing: u8[>..] = [];
    let deep_parameter = Native::ClickHouseNativeParameterAny("deep", deep_value, deep_backing);
    let _, deep_ok = Native::clickhouse_native_parameter_text(deep_parameter);
    assert(!deep_ok);
}

fn main() {
    test_any_native_parameter();
    var lz4_frame: u8[>..] = [
        0xC5, 0xBC, 0xBC, 0x07, 0xC1, 0x1E, 0xC4, 0x71, 0xFD, 0x74, 0xAF, 0x8D, 0x5B, 0x0F, 0x00, 0xC5,
        0x82, 0x26, 0x00, 0x00, 0x00, 0xAF, 0x00, 0x00, 0x00, 0x7F, 0x48, 0x65, 0x6C, 0x6C, 0x6F, 0x21,
        0x0A, 0x07, 0x00, 0x82, 0x00, 0x93, 0x00, 0x00, 0x9A, 0x00, 0xB0, 0x6C, 0x6F, 0x21, 0x0A, 0x48,
        0x65, 0x6C, 0x6C, 0x6F, 0x21, 0x0A,
    ];
    let lz4_plain, lz4_ok = Native::clickhouse_native_decompress_frame(lz4_frame);
    var lz4_expected: u8[>..] = [];
    for _ in 25 { lz4_expected.append("Hello!\n"); }
    assert(lz4_ok && lz4_plain == lz4_expected);
    var corrupt_lz4_frame = copy(lz4_frame);
    corrupt_lz4_frame[0] ^= 1;
    let _, corrupt_lz4_ok = Native::clickhouse_native_decompress_frame(corrupt_lz4_frame);
    assert(!corrupt_lz4_ok);
    let _, truncated_lz4_ok = Native::clickhouse_native_decompress_frame(lz4_frame[..lz4_frame.len - 1]);
    assert(!truncated_lz4_ok);
    var none_frame: u8[>..] = [
        0xFC, 0xED, 0x07, 0xB8, 0xC5, 0x59, 0xE9, 0x8C, 0x16, 0x61, 0x17, 0x0F, 0x6C, 0x52, 0x72, 0xDF,
        0x02, 0xB8, 0x00, 0x00, 0x00, 0xAF, 0x00, 0x00, 0x00,
    ];
    for _ in 25 { none_frame.append("Hello!\n"); }
    let none_plain, none_ok = Native::clickhouse_native_decompress_frame(none_frame);
    assert(none_ok && none_plain == lz4_expected);
    assert(NativeCompression::ClickHouseNativeCompressNoneFrame(lz4_expected) == none_frame);
    let compressed_lz4_frame = NativeCompression::ClickHouseNativeCompressLz4Frame(lz4_expected);
    assert(compressed_lz4_frame.len > 25 && compressed_lz4_frame[16] == 0x82);
    let compressed_lz4_plain, compressed_lz4_ok = NativeCompression::ClickHouseNativeDecompressFrame(compressed_lz4_frame);
    assert(compressed_lz4_ok && compressed_lz4_plain == lz4_expected);
    assert(compressed_lz4_frame.len < none_frame.len);
    var go_zstd_frame: u8[>..] = [
        0x16, 0x77, 0xB8, 0x46, 0x2A, 0x48, 0x37, 0x48, 0x80, 0x40, 0xE8, 0x7D, 0xE7, 0x8E, 0x0D, 0x09,
        0x90, 0x25, 0x00, 0x00, 0x00, 0xAF, 0x00, 0x00, 0x00, 0x28, 0xB5, 0x2F, 0xFD, 0x04, 0x00, 0x7D,
        0x00, 0x00, 0x38, 0x48, 0x65, 0x6C, 0x6C, 0x6F, 0x21, 0x0A, 0x01, 0x54, 0x07, 0x03, 0x2B, 0x25,
        0x05, 0xEB, 0x3D, 0xCA, 0x06,
    ];
    var zstd_expected: u8[>..] = [];
    for _ in 25 { zstd_expected.append("Hello!\n"); }
    let go_zstd_plain, go_zstd_ok = NativeCompression::ClickHouseNativeDecompressFrame(go_zstd_frame);
    assert(go_zstd_ok && go_zstd_plain == zstd_expected);
    let compressed_zstd_frame = NativeCompression::ClickHouseNativeCompressZstdFrame(zstd_expected);
    assert(compressed_zstd_frame.len > 25 && compressed_zstd_frame[16] == 0x90);
    let compressed_zstd_plain, compressed_zstd_ok = NativeCompression::ClickHouseNativeDecompressFrame(compressed_zstd_frame);
    assert(compressed_zstd_ok && compressed_zstd_plain == zstd_expected);
    var empty_zstd_payload: u8[>..] = [];
    let empty_zstd_frame = NativeCompression::ClickHouseNativeCompressZstdFrame(empty_zstd_payload);
    let empty_zstd_plain, empty_zstd_ok = NativeCompression::ClickHouseNativeDecompressFrame(empty_zstd_frame);
    assert(empty_zstd_ok && empty_zstd_plain.len == 0);
    var corrupt_zstd_frame = copy(go_zstd_frame);
    corrupt_zstd_frame[0] ^= 1;
    let _, corrupt_zstd_ok = NativeCompression::ClickHouseNativeDecompressFrame(corrupt_zstd_frame);
    assert(!corrupt_zstd_ok);
    var empty_lz4_payload: u8[>..] = [];
    let empty_lz4_frame = NativeCompression::ClickHouseNativeCompressLz4Frame(empty_lz4_payload);
    let empty_lz4_plain, empty_lz4_ok = NativeCompression::ClickHouseNativeDecompressFrame(empty_lz4_frame);
    assert(empty_lz4_ok && empty_lz4_plain.len == 0);
    var lz4_literal_payload: u8[>..] = [];
    for byte_value in 256 { lz4_literal_payload.push(byte_value as! u8); }
    let lz4_literal_frame = NativeCompression::ClickHouseNativeCompressLz4Frame(lz4_literal_payload);
    assert(lz4_literal_frame[16] == 0x82 && lz4_literal_frame[25] == 0xF0 && lz4_literal_frame[26] == 241);
    let lz4_literal_plain, lz4_literal_ok = NativeCompression::ClickHouseNativeDecompressFrame(lz4_literal_frame);
    assert(lz4_literal_ok && lz4_literal_plain == lz4_literal_payload);
    var insert_ids:          u64[>..]         = [42, 99];
    var insert_names:        const u8[:][>..] = ["a", "bc"];
    var insert_active:       bool[>..]        = [true, false];
    var insert_deltas:       i64[>..]         = [-5, 123];
    var insert_small_deltas: i32[>..]         = [-5, 123];
    var insert_counts:       u32[>..]         = [70000, 4294967295];
    var insert_deltas16:     i16[>..]         = [-32768, 32767];
    var insert_counts16:     u16[>..]         = [0, 65535];
    var insert_deltas8:      i8[>..]          = [-128, 127];
    var insert_counts8:      u8[>..]          = [0, 255];
    var insert_ratios32:     f32[>..]         = [0.1, -2.5];
    var insert_ratios64:     f64[>..]         = [1.5, -0.25];
    var insert_dates:        u16[>..]         = [0, 20000];
    var insert_dates32:      i32[>..]         = [-1, 123456];
    var insert_times:        u32[>..]         = [0, 1700000000];
    var insert_ticks:        i64[>..]         = [123456789, -1];
    var insert_uuids:        const u8[:][>..] = ["\x00\x01\x02\x03\x04\x05\x06\x07\x08\x09\x0A\x0B\x0C\x0D\x0E\x0F", "\x10\x11\x12\x13\x14\x15\x16\x17\x18\x19\x1A\x1B\x1C\x1D\x1E\x1F"];
    var insert_ipv4s:        u32[>..]         = [0xC0A80102, 0x08080808];
    var insert_ipv6s:        const u8[:][>..] = ["\x00\x01\x02\x03\x04\x05\x06\x07\x08\x09\x0A\x0B\x0C\x0D\x0E\x0F", "\xF0\xE1\xD2\xC3\xB4\xA5\x96\x87\x78\x69\x5A\x4B\x3C\x2D\x1E\x0F"];
    var insert_fixed_values: const u8[:][>..] = ["x", "data"];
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
    ];
    let insert_block, insert_block_ok = Native::ClickHouseNativeInputBlock(54460, insert_columns);
    var expected_insert_block: u8[>..] = [
        1, 0, 2, 0xFF, 0xFF, 0xFF, 0xFF, 0, 20, 2,
        2, 'i', 'd', 6, 'U', 'I', 'n', 't', '6', '4', 0,
        42, 0, 0, 0, 0, 0, 0, 0, 99, 0, 0, 0, 0, 0, 0, 0,
        4, 'n', 'a', 'm', 'e', 6, 'S', 't', 'r', 'i', 'n', 'g', 0,
        1, 'a', 2, 'b', 'c',
        6, 'a', 'c', 't', 'i', 'v', 'e', 4, 'B', 'o', 'o', 'l', 0, 1, 0,
        5, 'd', 'e', 'l', 't', 'a', 5, 'I', 'n', 't', '6', '4', 0,
        0xFB, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 123, 0, 0, 0, 0, 0, 0, 0,
        7, 'd', 'e', 'l', 't', 'a', '3', '2', 5, 'I', 'n', 't', '3', '2', 0,
        0xFB, 0xFF, 0xFF, 0xFF, 123, 0, 0, 0,
        7, 'c', 'o', 'u', 'n', 't', '3', '2', 6, 'U', 'I', 'n', 't', '3', '2', 0,
        0x70, 0x11, 0x01, 0x00, 0xFF, 0xFF, 0xFF, 0xFF,
        7, 'd', 'e', 'l', 't', 'a', '1', '6', 5, 'I', 'n', 't', '1', '6', 0,
        0x00, 0x80, 0xFF, 0x7F,
        7, 'c', 'o', 'u', 'n', 't', '1', '6', 6, 'U', 'I', 'n', 't', '1', '6', 0,
        0x00, 0x00, 0xFF, 0xFF,
        6, 'd', 'e', 'l', 't', 'a', '8', 4, 'I', 'n', 't', '8', 0, 0x80, 0x7F,
        6, 'c', 'o', 'u', 'n', 't', '8', 5, 'U', 'I', 'n', 't', '8', 0, 0x00, 0xFF,
        7, 'r', 'a', 't', 'i', 'o', '3', '2', 7, 'F', 'l', 'o', 'a', 't', '3', '2', 0,
        0xCD, 0xCC, 0xCC, 0x3D, 0x00, 0x00, 0x20, 0xC0,
        7, 'r', 'a', 't', 'i', 'o', '6', '4', 7, 'F', 'l', 'o', 'a', 't', '6', '4', 0,
        0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xF8, 0x3F,
        0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xD0, 0xBF,
        4, 'd', 'a', 't', 'e', 4, 'D', 'a', 't', 'e', 0, 0x00, 0x00, 0x20, 0x4E,
        6, 'd', 'a', 't', 'e', '3', '2', 6, 'D', 'a', 't', 'e', '3', '2', 0,
        0xFF, 0xFF, 0xFF, 0xFF, 0x40, 0xE2, 0x01, 0x00,
        4, 't', 'i', 'm', 'e', 8, 'D', 'a', 't', 'e', 'T', 'i', 'm', 'e', 0,
        0x00, 0x00, 0x00, 0x00, 0x00, 0xF1, 0x53, 0x65,
        6, 't', 'i', 'm', 'e', '6', '4', 13, 'D', 'a', 't', 'e', 'T', 'i', 'm', 'e', '6', '4', '(', '3', ')', 0,
        0x15, 0xCD, 0x5B, 0x07, 0x00, 0x00, 0x00, 0x00, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF,
        4, 'u', 'u', 'i', 'd', 4, 'U', 'U', 'I', 'D', 0,
        7, 6, 5, 4, 3, 2, 1, 0, 15, 14, 13, 12, 11, 10, 9, 8,
        23, 22, 21, 20, 19, 18, 17, 16, 31, 30, 29, 28, 27, 26, 25, 24,
        4, 'i', 'p', 'v', '4', 4, 'I', 'P', 'v', '4', 0,
        2, 1, 0xA8, 0xC0, 8, 8, 8, 8,
        4, 'i', 'p', 'v', '6', 4, 'I', 'P', 'v', '6', 0,
        0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15,
        0xF0, 0xE1, 0xD2, 0xC3, 0xB4, 0xA5, 0x96, 0x87, 0x78, 0x69, 0x5A, 0x4B, 0x3C, 0x2D, 0x1E, 0x0F,
        5, 'f', 'i', 'x', 'e', 'd', 14, 'F', 'i', 'x', 'e', 'd', 'S', 't', 'r', 'i', 'n', 'g', '(', '4', ')', 0,
        'x', 0, 0, 0, 'd', 'a', 't', 'a',
    ];
    assert(insert_block_ok && insert_block == expected_insert_block);
    var mismatched_insert_columns: Native::ClickHouseNativeInputColumn[>..] = [
        Native::ClickHouseNativeInsertInt32Column("first", insert_small_deltas),
        Native::ClickHouseNativeInsertUInt32Column("second", insert_counts[..1]),
    ];
    let _, mismatched_insert_ok = Native::ClickHouseNativeInputBlock(54460, mismatched_insert_columns);
    assert(!mismatched_insert_ok);
    var mixed_payload_columns: Native::ClickHouseNativeInputColumn[>..] = [
        Native::ClickHouseNativeInputColumn {
            name:         "mixed", kind: Native::ClickHouseNativeInputKindInt32,
            int32_values: insert_small_deltas, signed_values: insert_deltas,
        },
    ];
    let _, mixed_payload_ok = Native::ClickHouseNativeInputBlock(54460, mixed_payload_columns);
    assert(!mixed_payload_ok);
    const ipv4_wire: u8[4] = [2, 1, 0xA8, 0xC0];
    let ipv4_text, ipv4_text_ok = Native::clickhouse_native_ipv4_text(ipv4_wire);
    assert(ipv4_text_ok && ipv4_text == "192.168.1.2");
    const ipv6_wire: u8[16] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15];
    let ipv6_text, ipv6_text_ok = Native::clickhouse_native_ipv6_text(ipv6_wire);
    assert(ipv6_text_ok && ipv6_text == "1:203:405:607:809:a0b:c0d:e0f");
    var invalid_scale_columns: Native::ClickHouseNativeInputColumn[>..] = [
        Native::ClickHouseNativeInsertDateTime64Column("invalid", insert_ticks, 10),
    ];
    let _, invalid_scale_ok = Native::ClickHouseNativeInputBlock(54460, invalid_scale_columns);
    assert(!invalid_scale_ok);
    var invalid_uuid_values: const u8[:][1] = ["short"];
    var invalid_uuid_columns: Native::ClickHouseNativeInputColumn[1] = [
        Native::ClickHouseNativeInsertUUIDColumn("invalid", invalid_uuid_values),
    ];
    let _, invalid_uuid_ok = Native::ClickHouseNativeInputBlock(54460, invalid_uuid_columns);
    assert(!invalid_uuid_ok);
    var invalid_ipv6_columns: Native::ClickHouseNativeInputColumn[1] = [
        Native::ClickHouseNativeInsertIPv6Column("invalid", invalid_uuid_values),
    ];
    let _, invalid_ipv6_ok = Native::ClickHouseNativeInputBlock(54460, invalid_ipv6_columns);
    assert(!invalid_ipv6_ok);
    var too_long_fixed_values: const u8[:][1] = ["longer"];
    var too_long_fixed_columns: Native::ClickHouseNativeInputColumn[1] = [
        Native::ClickHouseNativeInsertFixedStringColumn("invalid", too_long_fixed_values, 4),
    ];
    let _, too_long_fixed_ok = Native::ClickHouseNativeInputBlock(54460, too_long_fixed_columns);
    assert(!too_long_fixed_ok);
    var zero_width_fixed_columns: Native::ClickHouseNativeInputColumn[1] = [
        Native::ClickHouseNativeInsertFixedStringColumn("invalid", insert_names[..1], 0),
    ];
    let _, zero_width_fixed_ok = Native::ClickHouseNativeInputBlock(54460, zero_width_fixed_columns);
    assert(!zero_width_fixed_ok);
    var insert_decimal_values: const u8[:][>..] = ["12.34", "-0.5", "12.345"];
    var decimal_insert_columns: Native::ClickHouseNativeInputColumn[1] = [
        Native::ClickHouseNativeInsertDecimalColumn("amount", insert_decimal_values, 9, 2),
    ];
    let decimal_insert_block, decimal_insert_ok = Native::ClickHouseNativeInputBlock(54460, decimal_insert_columns);
    var expected_decimal_insert_block: u8[>..] = [
        1, 0, 2, 0xFF, 0xFF, 0xFF, 0xFF, 0, 1, 3,
        6, 'a', 'm', 'o', 'u', 'n', 't', 13, 'D', 'e', 'c', 'i', 'm', 'a', 'l', '(', '9', ',', ' ', '2', ')', 0,
        0xD2, 0x04, 0, 0, 0xCE, 0xFF, 0xFF, 0xFF, 0xD2, 0x04, 0, 0,
    ];
    assert(decimal_insert_ok && decimal_insert_block == expected_decimal_insert_block);
    var exponent_decimal_values: const u8[:][>..] = [".5", "1e2", "1.", "1e-5000"];
    var exponent_decimal_columns: Native::ClickHouseNativeInputColumn[1] = [
        Native::ClickHouseNativeInsertDecimalColumn("amount", exponent_decimal_values, 9, 2),
    ];
    let exponent_decimal_block, exponent_decimal_ok = Native::ClickHouseNativeInputBlock(54460, exponent_decimal_columns);
    var expected_exponent_decimal_block: u8[>..] = [
        1, 0, 2, 0xFF, 0xFF, 0xFF, 0xFF, 0, 1, 4,
        6, 'a', 'm', 'o', 'u', 'n', 't', 13, 'D', 'e', 'c', 'i', 'm', 'a', 'l', '(', '9', ',', ' ', '2', ')', 0,
        0x32, 0, 0, 0, 0x10, 0x27, 0, 0, 0x64, 0, 0, 0, 0, 0, 0, 0,
    ];
    assert(exponent_decimal_ok && exponent_decimal_block == expected_exponent_decimal_block);
    var invalid_decimal_values: const u8[:][1] = ["bad"];
    var invalid_decimal_columns: Native::ClickHouseNativeInputColumn[1] = [
        Native::ClickHouseNativeInsertDecimalColumn("invalid", invalid_decimal_values, 9, 2),
    ];
    let _, invalid_decimal_ok = Native::ClickHouseNativeInputBlock(54460, invalid_decimal_columns);
    assert(!invalid_decimal_ok);
    var invalid_decimal_precision_columns: Native::ClickHouseNativeInputColumn[1] = [
        Native::ClickHouseNativeInsertDecimalColumn("invalid", insert_decimal_values, 0, 0),
    ];
    let _, invalid_decimal_precision_ok = Native::ClickHouseNativeInputBlock(54460, invalid_decimal_precision_columns);
    assert(!invalid_decimal_precision_ok);
    let decimal_128_coefficient, decimal_128_ok = Native::clickhouse_native_insert_decimal_coefficient(
        "12345678901234567890123456789012345678", 38, 0, 16,
    );
    let decimal_128_text, decimal_128_text_ok = Native::clickhouse_native_big_decimal_text(decimal_128_coefficient);
    assert(decimal_128_ok && decimal_128_text_ok && decimal_128_text == "12345678901234567890123456789012345678");
    let decimal_64_coefficient, decimal_64_ok = Native::clickhouse_native_insert_decimal_coefficient("12345", 18, 0, 8);
    const expected_decimal_64_coefficient: u8[8] = [0x39, 0x30, 0, 0, 0, 0, 0, 0];
    assert(decimal_64_ok && decimal_64_coefficient == expected_decimal_64_coefficient);
    let decimal_256_coefficient, decimal_256_ok = Native::clickhouse_native_insert_decimal_coefficient(
        "-1234567890123456789012345678901234567890123456789012345678901234", 76, 0, 32,
    );
    let decimal_256_text, decimal_256_text_ok = Native::clickhouse_native_big_decimal_text(decimal_256_coefficient);
    assert(decimal_256_ok && decimal_256_text_ok && decimal_256_text == "-1234567890123456789012345678901234567890123456789012345678901234");
    var overflow_decimal_values: const u8[:][1] = ["1000000000"];
    var overflow_decimal_columns: Native::ClickHouseNativeInputColumn[1] = [
        Native::ClickHouseNativeInsertDecimalColumn("overflow", overflow_decimal_values, 9, 0),
    ];
    let _, overflow_decimal_ok = Native::ClickHouseNativeInputBlock(54460, overflow_decimal_columns);
    assert(!overflow_decimal_ok);
    var first_int64_array:   i64[>..]          = [1, 2];
    var empty_int64_array:   i64[>..]          = [];
    var last_int64_array:    i64[>..]          = [-3];
    var insert_int64_arrays: const i64[:][>..] = [first_int64_array, empty_int64_array, last_int64_array];
    var int64_array_columns: Native::ClickHouseNativeInputColumn[1] = [
        Native::ClickHouseNativeInsertArrayInt64Column("nums", insert_int64_arrays),
    ];
    let int64_array_block, int64_array_ok = Native::ClickHouseNativeInputBlock(54460, int64_array_columns);
    var expected_int64_array_block: u8[>..] = [
        1, 0, 2, 0xFF, 0xFF, 0xFF, 0xFF, 0, 1, 3,
        4, 'n', 'u', 'm', 's', 12, 'A', 'r', 'r', 'a', 'y', '(', 'I', 'n', 't', '6', '4', ')', 0,
        2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0,
        1, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0xFD, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF,
    ];
    assert(int64_array_ok && int64_array_block == expected_int64_array_block);
    var first_string_array:   const u8[:][>..]    = ["one", ""];
    var empty_string_array:   const u8[:][>..]    = [];
    var last_string_array:    const u8[:][>..]    = ["xy"];
    var insert_string_arrays: const u8[:][:][>..] = [first_string_array, empty_string_array, last_string_array];
    var string_array_columns: Native::ClickHouseNativeInputColumn[1] = [
        Native::ClickHouseNativeInsertArrayStringColumn("labels", insert_string_arrays),
    ];
    let string_array_block, string_array_ok = Native::ClickHouseNativeInputBlock(54460, string_array_columns);
    var expected_string_array_block: u8[>..] = [
        1, 0, 2, 0xFF, 0xFF, 0xFF, 0xFF, 0, 1, 3,
        6, 'l', 'a', 'b', 'e', 'l', 's', 13, 'A', 'r', 'r', 'a', 'y', '(', 'S', 't', 'r', 'i', 'n', 'g', ')', 0,
        2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0,
        3, 'o', 'n', 'e', 0, 2, 'x', 'y',
    ];
    assert(string_array_ok && string_array_block == expected_string_array_block);
    var uuid_zero:          u8[16]              = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15];
    var uuid_one:           u8[16]              = [16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31];
    var uuid_two:           u8[16]              = [32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47];
    var first_uuid_array:   const u8[:][>..]    = [uuid_zero, uuid_one];
    var empty_uuid_array:   const u8[:][>..]    = [];
    var last_uuid_array:    const u8[:][>..]    = [uuid_two];
    var insert_uuid_arrays: const u8[:][:][>..] = [first_uuid_array, empty_uuid_array, last_uuid_array];
    var uuid_array_column = Native::ClickHouseNativeInsertArrayUUIDColumn("uuids", insert_uuid_arrays);
    var uuid_array_columns: Native::ClickHouseNativeInputColumn[1] = [uuid_array_column];
    let uuid_array_block, uuid_array_ok = Native::ClickHouseNativeInputBlock(54460, uuid_array_columns);
    const expected_uuid_array_payload: u8[72] = [
        2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0,
        7, 6, 5, 4, 3, 2, 1, 0, 15, 14, 13, 12, 11, 10, 9, 8,
        23, 22, 21, 20, 19, 18, 17, 16, 31, 30, 29, 28, 27, 26, 25, 24,
        39, 38, 37, 36, 35, 34, 33, 32, 47, 46, 45, 44, 43, 42, 41, 40,
    ];
    assert(uuid_array_ok && Native::clickhouse_native_insert_column_type(uuid_array_column) == "Array(UUID)");
    assert(uuid_array_block[uuid_array_block.len - expected_uuid_array_payload.len..] == expected_uuid_array_payload);
    var invalid_uuid_array_row:  const u8[:][>..]    = ["short"];
    var invalid_uuid_array_rows: const u8[:][:][>..] = [invalid_uuid_array_row];
    var invalid_uuid_array_columns: Native::ClickHouseNativeInputColumn[1] = [
        Native::ClickHouseNativeInsertArrayUUIDColumn("invalid", invalid_uuid_array_rows),
    ];
    let _, invalid_uuid_array_ok = Native::ClickHouseNativeInputBlock(54460, invalid_uuid_array_columns);
    assert(!invalid_uuid_array_ok);
    var first_uint64_array:   u64[>..]          = [0, 0xFFFFFFFFFFFFFFFF];
    var empty_uint64_array:   u64[>..]          = [];
    var last_uint64_array:    u64[>..]          = [4];
    var insert_uint64_arrays: const u64[:][>..] = [first_uint64_array, empty_uint64_array, last_uint64_array];
    var uint64_array_columns: Native::ClickHouseNativeInputColumn[1] = [
        Native::ClickHouseNativeInsertArrayUInt64Column("wide", insert_uint64_arrays),
    ];
    let uint64_array_block, uint64_array_ok = Native::ClickHouseNativeInputBlock(54460, uint64_array_columns);
    var expected_uint64_array_block: u8[>..] = [
        1, 0, 2, 0xFF, 0xFF, 0xFF, 0xFF, 0, 1, 3,
        4, 'w', 'i', 'd', 'e', 13, 'A', 'r', 'r', 'a', 'y', '(', 'U', 'I', 'n', 't', '6', '4', ')', 0,
        2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF,
        4, 0, 0, 0, 0, 0, 0, 0,
    ];
    assert(uint64_array_ok && uint64_array_block == expected_uint64_array_block);
    var first_bool_array:   bool[>..]          = [true, false];
    var empty_bool_array:   bool[>..]          = [];
    var last_bool_array:    bool[>..]          = [true];
    var insert_bool_arrays: const bool[:][>..] = [first_bool_array, empty_bool_array, last_bool_array];
    var bool_array_columns: Native::ClickHouseNativeInputColumn[1] = [
        Native::ClickHouseNativeInsertArrayBoolColumn("flags", insert_bool_arrays),
    ];
    let bool_array_block, bool_array_ok = Native::ClickHouseNativeInputBlock(54460, bool_array_columns);
    var expected_bool_array_block: u8[>..] = [
        1, 0, 2, 0xFF, 0xFF, 0xFF, 0xFF, 0, 1, 3,
        5, 'f', 'l', 'a', 'g', 's', 11, 'A', 'r', 'r', 'a', 'y', '(', 'B', 'o', 'o', 'l', ')', 0,
        2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0,
        1, 0, 1,
    ];
    assert(bool_array_ok && bool_array_block == expected_bool_array_block);
    var first_int32_array:   i32[>..]          = [1, -2];
    var empty_int32_array:   i32[>..]          = [];
    var last_int32_array:    i32[>..]          = [2147483647];
    var insert_int32_arrays: const i32[:][>..] = [first_int32_array, empty_int32_array, last_int32_array];
    var int32_array_columns: Native::ClickHouseNativeInputColumn[1] = [
        Native::ClickHouseNativeInsertArrayInt32Column("signed32", insert_int32_arrays),
    ];
    let int32_array_block, int32_array_ok = Native::ClickHouseNativeInputBlock(54460, int32_array_columns);
    var expected_int32_array_block: u8[>..] = [
        1, 0, 2, 0xFF, 0xFF, 0xFF, 0xFF, 0, 1, 3,
        8, 's', 'i', 'g', 'n', 'e', 'd', '3', '2', 12, 'A', 'r', 'r', 'a', 'y', '(', 'I', 'n', 't', '3', '2', ')', 0,
        2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0,
        1, 0, 0, 0, 0xFE, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0x7F,
    ];
    assert(int32_array_ok && int32_array_block == expected_int32_array_block);
    var first_uint32_array:   u32[>..]          = [0, 0xFFFFFFFF];
    var empty_uint32_array:   u32[>..]          = [];
    var last_uint32_array:    u32[>..]          = [9];
    var insert_uint32_arrays: const u32[:][>..] = [first_uint32_array, empty_uint32_array, last_uint32_array];
    var uint32_array_columns: Native::ClickHouseNativeInputColumn[1] = [
        Native::ClickHouseNativeInsertArrayUInt32Column("unsigned32", insert_uint32_arrays),
    ];
    let uint32_array_block, uint32_array_ok = Native::ClickHouseNativeInputBlock(54460, uint32_array_columns);
    var expected_uint32_array_block: u8[>..] = [
        1, 0, 2, 0xFF, 0xFF, 0xFF, 0xFF, 0, 1, 3,
        10, 'u', 'n', 's', 'i', 'g', 'n', 'e', 'd', '3', '2', 13, 'A', 'r', 'r', 'a', 'y', '(', 'U', 'I', 'n', 't', '3', '2', ')', 0,
        2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0xFF, 0xFF, 0xFF, 0xFF, 9, 0, 0, 0,
    ];
    assert(uint32_array_ok && uint32_array_block == expected_uint32_array_block);
    var first_date_array:   u16[>..]          = [0, 20000];
    var empty_date_array:   u16[>..]          = [];
    var last_date_array:    u16[>..]          = [42];
    var insert_date_arrays: const u16[:][>..] = [first_date_array, empty_date_array, last_date_array];
    var date_array_column = Native::ClickHouseNativeInsertArrayDateColumn("dates", insert_date_arrays);
    var date_array_columns: Native::ClickHouseNativeInputColumn[1] = [date_array_column];
    let date_array_block, date_array_ok = Native::ClickHouseNativeInputBlock(54460, date_array_columns);
    const expected_date_array_payload: u8[30] = [
        2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0x20, 0x4E, 0x2A, 0,
    ];
    assert(date_array_ok && Native::clickhouse_native_insert_column_type(date_array_column) == "Array(Date)");
    assert(date_array_block[date_array_block.len - expected_date_array_payload.len..] == expected_date_array_payload);
    var first_date32_array:   i32[>..]          = [-1, 20000];
    var empty_date32_array:   i32[>..]          = [];
    var last_date32_array:    i32[>..]          = [42];
    var insert_date32_arrays: const i32[:][>..] = [first_date32_array, empty_date32_array, last_date32_array];
    var date32_array_column = Native::ClickHouseNativeInsertArrayDate32Column("date32s", insert_date32_arrays);
    var date32_array_columns: Native::ClickHouseNativeInputColumn[1] = [date32_array_column];
    let date32_array_block, date32_array_ok = Native::ClickHouseNativeInputBlock(54460, date32_array_columns);
    const expected_date32_array_payload: u8[36] = [
        2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0,
        0xFF, 0xFF, 0xFF, 0xFF, 0x20, 0x4E, 0, 0, 42, 0, 0, 0,
    ];
    assert(date32_array_ok && Native::clickhouse_native_insert_column_type(date32_array_column) == "Array(Date32)");
    assert(date32_array_block[date32_array_block.len - expected_date32_array_payload.len..] == expected_date32_array_payload);
    var first_datetime_array:   u32[>..]          = [0, 1700000000];
    var empty_datetime_array:   u32[>..]          = [];
    var last_datetime_array:    u32[>..]          = [42];
    var insert_datetime_arrays: const u32[:][>..] = [first_datetime_array, empty_datetime_array, last_datetime_array];
    var datetime_array_column = Native::ClickHouseNativeInsertArrayDateTimeColumn("times", insert_datetime_arrays);
    var datetime_array_columns: Native::ClickHouseNativeInputColumn[1] = [datetime_array_column];
    let datetime_array_block, datetime_array_ok = Native::ClickHouseNativeInputBlock(54460, datetime_array_columns);
    const expected_datetime_array_payload: u8[36] = [
        2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0xF1, 0x53, 0x65, 42, 0, 0, 0,
    ];
    assert(datetime_array_ok && Native::clickhouse_native_insert_column_type(datetime_array_column) == "Array(DateTime)");
    assert(datetime_array_block[datetime_array_block.len - expected_datetime_array_payload.len..] == expected_datetime_array_payload);
    var first_datetime64_array:   i64[>..]          = [123456789, -1];
    var empty_datetime64_array:   i64[>..]          = [];
    var last_datetime64_array:    i64[>..]          = [42];
    var insert_datetime64_arrays: const i64[:][>..] = [first_datetime64_array, empty_datetime64_array, last_datetime64_array];
    var datetime64_array_column = Native::ClickHouseNativeInsertArrayDateTime64Column("ticks", insert_datetime64_arrays, 3);
    var datetime64_array_columns: Native::ClickHouseNativeInputColumn[1] = [datetime64_array_column];
    let datetime64_array_block, datetime64_array_ok = Native::ClickHouseNativeInputBlock(54460, datetime64_array_columns);
    const expected_datetime64_array_payload: u8[48] = [
        2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0,
        0x15, 0xCD, 0x5B, 0x07, 0, 0, 0, 0,
        0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF,
        42, 0, 0, 0, 0, 0, 0, 0,
    ];
    assert(datetime64_array_ok && Native::clickhouse_native_insert_column_type(datetime64_array_column) == "Array(DateTime64(3))");
    assert(datetime64_array_block[datetime64_array_block.len - expected_datetime64_array_payload.len..] == expected_datetime64_array_payload);
    var invalid_datetime64_array_columns: Native::ClickHouseNativeInputColumn[1] = [
        Native::ClickHouseNativeInsertArrayDateTime64Column("invalid", insert_datetime64_arrays, 10),
    ];
    let _, invalid_datetime64_array_ok = Native::ClickHouseNativeInputBlock(54460, invalid_datetime64_array_columns);
    assert(!invalid_datetime64_array_ok);
    var first_float32_array:   f32[>..]          = [1.5, -0.5];
    var empty_float32_array:   f32[>..]          = [];
    var last_float32_array:    f32[>..]          = [0.25];
    var insert_float32_arrays: const f32[:][>..] = [first_float32_array, empty_float32_array, last_float32_array];
    var float32_array_columns: Native::ClickHouseNativeInputColumn[1] = [
        Native::ClickHouseNativeInsertArrayFloat32Column("float32s", insert_float32_arrays),
    ];
    let float32_array_block, float32_array_ok = Native::ClickHouseNativeInputBlock(54460, float32_array_columns);
    var expected_float32_array_block: u8[>..] = [
        1, 0, 2, 0xFF, 0xFF, 0xFF, 0xFF, 0, 1, 3,
        8, 'f', 'l', 'o', 'a', 't', '3', '2', 's', 14, 'A', 'r', 'r', 'a', 'y', '(', 'F', 'l', 'o', 'a', 't', '3', '2', ')', 0,
        2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0xC0, 0x3F, 0, 0, 0, 0xBF, 0, 0, 0x80, 0x3E,
    ];
    assert(float32_array_ok && float32_array_block == expected_float32_array_block);
    var first_float64_array:   f64[>..]          = [1.25, -2.5];
    var empty_float64_array:   f64[>..]          = [];
    var last_float64_array:    f64[>..]          = [0.0];
    var insert_float64_arrays: const f64[:][>..] = [first_float64_array, empty_float64_array, last_float64_array];
    var float64_array_columns: Native::ClickHouseNativeInputColumn[1] = [
        Native::ClickHouseNativeInsertArrayFloat64Column("float64s", insert_float64_arrays),
    ];
    let float64_array_block, float64_array_ok = Native::ClickHouseNativeInputBlock(54460, float64_array_columns);
    var expected_float64_array_block: u8[>..] = [
        1, 0, 2, 0xFF, 0xFF, 0xFF, 0xFF, 0, 1, 3,
        8, 'f', 'l', 'o', 'a', 't', '6', '4', 's', 14, 'A', 'r', 'r', 'a', 'y', '(', 'F', 'l', 'o', 'a', 't', '6', '4', ')', 0,
        2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0xF4, 0x3F, 0, 0, 0, 0, 0, 0, 0x04, 0xC0, 0, 0, 0, 0, 0, 0, 0, 0,
    ];
    assert(float64_array_ok && float64_array_block == expected_float64_array_block);
    var signed8_first:    i8[>..]           = [-128, 127];
    var signed8_empty:    i8[>..]           = [];
    var signed8_last:     i8[>..]           = [-1];
    var signed8_rows:     const i8[:][>..]  = [signed8_first, signed8_empty, signed8_last];
    var unsigned8_first:  u8[>..]           = [0, 255];
    var unsigned8_empty:  u8[>..]           = [];
    var unsigned8_last:   u8[>..]           = [9];
    var unsigned8_rows:   const u8[:][>..]  = [unsigned8_first, unsigned8_empty, unsigned8_last];
    var signed16_first:   i16[>..]          = [-32768, 32767];
    var signed16_empty:   i16[>..]          = [];
    var signed16_last:    i16[>..]          = [-1];
    var signed16_rows:    const i16[:][>..] = [signed16_first, signed16_empty, signed16_last];
    var unsigned16_first: u16[>..]          = [0, 65535];
    var unsigned16_empty: u16[>..]          = [];
    var unsigned16_last:  u16[>..]          = [9];
    var unsigned16_rows:  const u16[:][>..] = [unsigned16_first, unsigned16_empty, unsigned16_last];
    var small_integer_array_columns: Native::ClickHouseNativeInputColumn[4] = [
        Native::ClickHouseNativeInsertArrayInt8Column("i8", signed8_rows),
        Native::ClickHouseNativeInsertArrayUInt8Column("u8", unsigned8_rows),
        Native::ClickHouseNativeInsertArrayInt16Column("i16", signed16_rows),
        Native::ClickHouseNativeInsertArrayUInt16Column("u16", unsigned16_rows),
    ];
    let small_integer_array_block, small_integer_array_ok = Native::ClickHouseNativeInputBlock(54460, small_integer_array_columns);
    var expected_small_integer_array_block: u8[>..] = [
        1, 0, 2, 0xFF, 0xFF, 0xFF, 0xFF, 0, 4, 3,
        2, 'i', '8', 11, 'A', 'r', 'r', 'a', 'y', '(', 'I', 'n', 't', '8', ')', 0,
        2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0,
        0x80, 0x7F, 0xFF,
        2, 'u', '8', 12, 'A', 'r', 'r', 'a', 'y', '(', 'U', 'I', 'n', 't', '8', ')', 0,
        2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0,
        0, 0xFF, 9,
        3, 'i', '1', '6', 12, 'A', 'r', 'r', 'a', 'y', '(', 'I', 'n', 't', '1', '6', ')', 0,
        2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0,
        0, 0x80, 0xFF, 0x7F, 0xFF, 0xFF,
        3, 'u', '1', '6', 13, 'A', 'r', 'r', 'a', 'y', '(', 'U', 'I', 'n', 't', '1', '6', ')', 0,
        2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0xFF, 0xFF, 9, 0,
    ];
    assert(small_integer_array_ok && small_integer_array_block == expected_small_integer_array_block);
    var long_distance_lz4_block: u8[>..] = [0xFF, 241];
    for byte_value in 256 { long_distance_lz4_block.push(byte_value as! u8); }
    long_distance_lz4_block.append([0, 1, 0]);
    let long_distance_plain, long_distance_ok = NativeCompression::lz4_decompress_block(long_distance_lz4_block, 275);
    assert(long_distance_ok && long_distance_plain.len == 275);
    for byte_index in 19 { assert(long_distance_plain[256 + byte_index] == long_distance_plain[byte_index]); }

    let float32_parameter = Native::ClickHouseNativeParameterFloat32("ratio", 0.1);
    let float32_text, float32_ok = Native::clickhouse_native_parameter_text(float32_parameter);
    assert(float32_ok && float32_text == "0.1");
    let float32_large_parameter = Native::ClickHouseNativeParameterFloat32("large", 1.0e6);
    let float32_large_text, float32_large_ok = Native::clickhouse_native_parameter_text(float32_large_parameter);
    assert(float32_large_ok && float32_large_text == "1e+06");
    let decimal_parameter = Native::ClickHouseNativeParameterDecimal("amount", "-12345678901234.5678");
    let decimal_text, decimal_ok = Native::clickhouse_native_parameter_text(decimal_parameter);
    assert(decimal_ok && decimal_text == "-12345678901234.5678");
    var decimal_parameters: Native::ClickHouseNativeParameter[>..] = [decimal_parameter];
    var decimal_settings:   Native::ClickHouseNativeSetting[>..]   = [];
    let decimal_request, decimal_request_ok = Native::ClickHouseNativeQueryRequestWithOptions(
        "SELECT {amount:Decimal(18, 4)}", 54460, decimal_settings, decimal_parameters,
    );
    assert(decimal_request_ok && find(decimal_request, "'-12345678901234.5678'") >= 0);
    var decimal_array_values: const u8[:][>..] = ["-12345678901234.5678", "0.0000"];
    let decimal_array_parameter = Native::ClickHouseNativeParameterDecimalArray("amounts", decimal_array_values);
    let decimal_array_text, decimal_array_ok = Native::clickhouse_native_parameter_text(decimal_array_parameter);
    assert(decimal_array_ok && decimal_array_text == "[-12345678901234.5678, 0.0000]");
    var empty_decimal_array_values: const u8[:][>..] = [];
    let empty_decimal_array_parameter = Native::ClickHouseNativeParameterDecimalArray("empty", empty_decimal_array_values);
    let empty_decimal_array_text, empty_decimal_array_ok = Native::clickhouse_native_parameter_text(empty_decimal_array_parameter);
    assert(empty_decimal_array_ok && empty_decimal_array_text == "[]");
    var decimal_array_parameters: Native::ClickHouseNativeParameter[>..] = [decimal_array_parameter];
    let decimal_array_request, decimal_array_request_ok = Native::ClickHouseNativeQueryRequestWithOptions(
        "SELECT {amounts:Array(Decimal(18, 4))}", 54460, decimal_settings, decimal_array_parameters,
    );
    assert(decimal_array_request_ok && find(decimal_array_request, "[-12345678901234.5678, 0.0000]") >= 0);
    var invalid_decimal_array_values: const u8[:][>..] = ["1.0", "bad"];
    let invalid_decimal_array = Native::ClickHouseNativeParameterDecimalArray("invalid", invalid_decimal_array_values);
    let _, invalid_decimal_array_ok = Native::clickhouse_native_parameter_text(invalid_decimal_array);
    assert(!invalid_decimal_array_ok);
    var decimal_map_entries: Native::ClickHouseNativeDecimalMapEntry[>..] = [
        Native::ClickHouseNativeDecimalMapEntry { key: "negative", value: "-12345678901234.5678" },
        Native::ClickHouseNativeDecimalMapEntry { key: "zero", value: "0.0000" },
    ];
    let decimal_map_parameter = Native::ClickHouseNativeParameterDecimalMap("amounts_by_key", decimal_map_entries);
    let decimal_map_text, decimal_map_ok = Native::clickhouse_native_parameter_text(decimal_map_parameter);
    assert(decimal_map_ok && decimal_map_text == "map('negative', -12345678901234.5678, 'zero', 0.0000)");
    var decimal_map_parameters: Native::ClickHouseNativeParameter[>..] = [decimal_map_parameter];
    let decimal_map_request, decimal_map_request_ok = Native::ClickHouseNativeQueryRequestWithOptions(
        "SELECT {amounts_by_key:Map(String, Decimal(18, 4))}", 54460, decimal_settings, decimal_map_parameters,
    );
    assert(decimal_map_request_ok && find(decimal_map_request, "12345678901234.5678") >= 0);
    var empty_decimal_map_entries: Native::ClickHouseNativeDecimalMapEntry[>..] = [];
    let empty_decimal_map_parameter = Native::ClickHouseNativeParameterDecimalMap("empty", empty_decimal_map_entries);
    let empty_decimal_map_text, empty_decimal_map_ok = Native::clickhouse_native_parameter_text(empty_decimal_map_parameter);
    assert(empty_decimal_map_ok && empty_decimal_map_text == "map()");
    var invalid_decimal_map_entries: Native::ClickHouseNativeDecimalMapEntry[>..] = [
        Native::ClickHouseNativeDecimalMapEntry { key: "invalid", value: "1e2" },
    ];
    let invalid_decimal_map = Native::ClickHouseNativeParameterDecimalMap("invalid", invalid_decimal_map_entries);
    let _, invalid_decimal_map_ok = Native::clickhouse_native_parameter_text(invalid_decimal_map);
    assert(!invalid_decimal_map_ok);
    let _, empty_decimal_ok = Native::clickhouse_native_parameter_text(
        Native::ClickHouseNativeParameterDecimal("invalid", ""),
    );
    let _, malformed_decimal_ok = Native::clickhouse_native_parameter_text(
        Native::ClickHouseNativeParameterDecimal("invalid", "1.2.3"),
    );
    let _, exponent_decimal_ok = Native::clickhouse_native_parameter_text(
        Native::ClickHouseNativeParameterDecimal("invalid", "1e2"),
    );
    let _, trailing_point_decimal_ok = Native::clickhouse_native_parameter_text(
        Native::ClickHouseNativeParameterDecimal("invalid", "1."),
    );
    assert(!empty_decimal_ok && !malformed_decimal_ok && !exponent_decimal_ok && !trailing_point_decimal_ok);
    var float32_map_entries: Native::ClickHouseNativeFloat32MapEntry[>..] = [];
    float32_map_entries.push(Native::ClickHouseNativeFloat32MapEntry { key: "fraction", value: 0.1 });
    float32_map_entries.push(Native::ClickHouseNativeFloat32MapEntry { key: "low_fixed", value: 0.0001 });
    float32_map_entries.push(Native::ClickHouseNativeFloat32MapEntry { key: "high_fixed", value: 999999.0 });
    float32_map_entries.push(Native::ClickHouseNativeFloat32MapEntry { key: "large", value: 1.0e6 });
    float32_map_entries.push(Native::ClickHouseNativeFloat32MapEntry { key: "tiny", value: 1.0e-5 });
    let float32_map_parameter = Native::ClickHouseNativeParameterFloat32Map("mapping", float32_map_entries);
    let float32_map_text, float32_map_ok = Native::clickhouse_native_parameter_text(float32_map_parameter);
    assert(float32_map_ok && float32_map_text == "map('fraction', 0.1, 'low_fixed', 0.0001, 'high_fixed', 999999, 'large', 1e+06, 'tiny', 1e-05)");
    var float32_values: f32[>..] = [0.1, 0.0001, 999999.0, 1.0e6, 1.0e-5];
    let float32_array_parameter = Native::ClickHouseNativeParameterFloat32Array("values", float32_values);
    let float32_array_text, float32_array_ok = Native::clickhouse_native_parameter_text(float32_array_parameter);
    assert(float32_array_ok && float32_array_text == "[0.1, 0.0001, 999999, 1e+06, 1e-05]");
    var empty_float32_values: f32[>..] = [];
    let empty_float32_array_parameter = Native::ClickHouseNativeParameterFloat32Array("empty", empty_float32_values);
    let empty_float32_array_text, empty_float32_array_ok = Native::clickhouse_native_parameter_text(empty_float32_array_parameter);
    assert(empty_float32_array_ok && empty_float32_array_text == "[]");
    var datetime_map_entries: Native::ClickHouseNativeDateTimeMapEntry[>..] = [];
    datetime_map_entries.push(Native::ClickHouseNativeDateTimeMapEntry { key: "epoch", unix_seconds: 0, nanoseconds: 123456789 });
    datetime_map_entries.push(Native::ClickHouseNativeDateTimeMapEntry { key: "before_epoch", unix_seconds: -1, nanoseconds: 500000000 });
    let datetime_map_parameter = Native::ClickHouseNativeParameterDateTimeUTCMap("timestamps", datetime_map_entries, 3);
    let datetime_map_text, datetime_map_ok = Native::clickhouse_native_parameter_text(datetime_map_parameter);
    assert(datetime_map_ok && datetime_map_text == "map('epoch', toDateTime64('1970-01-01 00:00:00.123', 3), 'before_epoch', toDateTime64('1969-12-31 23:59:59.500', 3))");
    let datetime_seconds_map_parameter = Native::ClickHouseNativeParameterDateTimeUTCMap("timestamps", datetime_map_entries, 0);
    let datetime_seconds_map_text, datetime_seconds_map_ok = Native::clickhouse_native_parameter_text(datetime_seconds_map_parameter);
    assert(datetime_seconds_map_ok && datetime_seconds_map_text == "map('epoch', toDateTime('1970-01-01 00:00:00'), 'before_epoch', toDateTime('1969-12-31 23:59:59'))");
    var empty_datetime_map_entries: Native::ClickHouseNativeDateTimeMapEntry[>..] = [];
    let empty_datetime_map_parameter = Native::ClickHouseNativeParameterDateTimeUTCMap("empty", empty_datetime_map_entries, 0);
    let empty_datetime_map_text, empty_datetime_map_ok = Native::clickhouse_native_parameter_text(empty_datetime_map_parameter);
    assert(empty_datetime_map_ok && empty_datetime_map_text == "map()");
    let invalid_datetime_map_scale = Native::ClickHouseNativeParameterDateTimeUTCMap("invalid", datetime_map_entries, 2);
    let _, invalid_datetime_map_scale_ok = Native::clickhouse_native_parameter_text(invalid_datetime_map_scale);
    assert(!invalid_datetime_map_scale_ok);
    var invalid_datetime_map_entries: Native::ClickHouseNativeDateTimeMapEntry[>..] = [
        Native::ClickHouseNativeDateTimeMapEntry { key: "invalid", unix_seconds: 0, nanoseconds: 1000000000 },
    ];
    let invalid_datetime_map_value = Native::ClickHouseNativeParameterDateTimeUTCMap("invalid", invalid_datetime_map_entries, 9);
    let _, invalid_datetime_map_value_ok = Native::clickhouse_native_parameter_text(invalid_datetime_map_value);
    assert(!invalid_datetime_map_value_ok);
    let zero = Native::ClickHouseVarUInt(0);
    assert(zero.len == 1 && zero[0] == 0);
    let one_byte = Native::ClickHouseVarUInt(127);
    assert(one_byte.len == 1 && one_byte[0] == 127);
    let two_bytes = Native::ClickHouseVarUInt(128);
    assert(two_bytes.len == 2 && two_bytes[0] == 0x80 && two_bytes[1] == 1);

    let hello = Native::ClickHouseNativeHello("analytics", "default", "secret");
    assert(hello[0] == 0);
    let hello_type, hello_end, hello_valid = Native::ClickHouseReadVarUInt(hello, 0);
    assert(hello_valid && hello_type == 0 && hello_end == 1);
    let client_name_length, client_name_start, name_ok = Native::ClickHouseReadVarUInt(hello, hello_end);
    assert(name_ok && client_name_length == 17);
    assert(hello[client_name_start..client_name_start + 17] == "gotro-goose/1.0.0");
    let major, major_end, major_ok = Native::ClickHouseReadVarUInt(hello, client_name_start + 17);
    let minor, minor_end, minor_ok = Native::ClickHouseReadVarUInt(hello, major_end);
    let protocol, protocol_end, protocol_ok = Native::ClickHouseReadVarUInt(hello, minor_end);
    assert(major_ok && major == 1 && minor_ok && minor == 0);
    assert(protocol_ok && protocol == 54460);
    let database_length, database_start, database_ok = Native::ClickHouseReadVarUInt(hello, protocol_end);
    assert(database_ok && database_length == 9 && hello[database_start..database_start + 9] == "analytics");
    let username_length, username_start, username_ok = Native::ClickHouseReadVarUInt(hello, database_start + 9);
    assert(username_ok && username_length == 7 && hello[username_start..username_start + 7] == "default");
    let password_length, password_start, password_ok = Native::ClickHouseReadVarUInt(hello, username_start + 7);
    assert(password_ok && password_length == 6 && hello[password_start..password_start + 6] == "secret");

    var server_hello: u8[>..] = [
        0, 2, 'C', 'H', 24, 8, 0xBC, 0xA9, 3,
        3, 'U', 'T', 'C', 4, 'n', 'o', 'd', 'e', 1,
    ];
    let revision, valid = Native::ClickHouseNativeServerRevision(server_hello);
    assert(valid && revision == 54460);
    var old_server_hello: u8[>..] = [0, 2, 'C', 'H', 1, 2, 0x90, 0xA6, 3];
    let old_revision, old_valid = Native::ClickHouseNativeServerRevision(old_server_hello);
    assert(old_valid && old_revision == 54032);
    assert(Native::ClickHouseNativeAddendum(54457).len == 0);
    let addendum = Native::ClickHouseNativeAddendum(54458);
    assert(addendum.len == 1 && addendum[0] == 0);

    var failed_client = Native::ClickHouseNativeClient { .. };
    let server_error = Native::clickhouse_native_server_error(failed_client, 60, "DB::Exception", "Unknown identifier");
    assert(server_error.code == 60);
    assert(failed_client.last_error == "DB::Exception: Unknown identifier");

    let request = Native::ClickHouseNativeQueryRequest("SELECT 1", 54460);
    let packet_type, packet_end, packet_ok = Native::ClickHouseReadVarUInt(request, 0);
    assert(packet_ok && packet_type == 1 && packet_end < request.len);
    var expected_request: u8[>..] = [
        1, 0, 1, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0,
        1, 0, 0, 11,
        'g', 'o', 't', 'r', 'o', '-', 'g', 'o', 'o', 's', 'e',
        1, 0, 0xBC, 0xA9, 3,
        0, 0, 0, 0, 0, 0, 0, 0, 0,
        2, 0, 8, 'S', 'E', 'L', 'E', 'C', 'T', ' ', '1', 0,
    ];
    assert(request.len == expected_request.len);
    for i in request.len { assert(request[i] == expected_request[i]); }
    var no_settings:   Native::ClickHouseNativeSetting[>..]   = [];
    var no_parameters: Native::ClickHouseNativeParameter[>..] = [];
    let compressed_request, compressed_request_ok = Native::clickhouse_native_query_request_with_options_compression(
        "SELECT 42", 54460, no_settings, no_parameters, true,
    );
    let compressed_query_offset = find(compressed_request, "SELECT 42");
    assert(compressed_request_ok && compressed_query_offset >= 3);
    assert(compressed_request[compressed_query_offset - 2] == 1);

    let fixed_kind, fixed_width = Native::clickhouse_native_cell_layout("FixedString(4)");
    assert(fixed_kind == Native::ClickHouseNativeCellString && fixed_width == 4);
    let bad_fixed_kind, bad_fixed_width = Native::clickhouse_native_cell_layout("FixedString(0)");
    assert(bad_fixed_kind == 0 && bad_fixed_width == 0);
    let malformed_fixed_kind, malformed_fixed_width = Native::clickhouse_native_cell_layout("FixedString(x)");
    assert(malformed_fixed_kind == 0 && malformed_fixed_width == 0);
    let int_array_kind, int_array_width = Native::clickhouse_native_cell_layout("Array(Int32)");
    let date_array_kind, date_array_width = Native::clickhouse_native_cell_layout("Array(Date)");
    let nullable_date32_array_kind, nullable_date32_array_width = Native::clickhouse_native_cell_layout("Array(Nullable(Date32))");
    let utc_datetime_array_kind, utc_datetime_array_width = Native::clickhouse_native_cell_layout("Array(DateTime('UTC'))");
    let nullable_utc_datetime64_array_kind, nullable_utc_datetime64_array_width = Native::clickhouse_native_cell_layout("Array(Nullable(DateTime64(3)))");
    let local_datetime_array_kind, local_datetime_array_width = Native::clickhouse_native_cell_layout("Array(DateTime('Europe/Amsterdam'))");
    let local_datetime64_array_kind, local_datetime64_array_width = Native::clickhouse_native_cell_layout("Array(DateTime64(3, 'Asia/Jakarta'))");
    let nested_int_array_kind, nested_int_array_width = Native::clickhouse_native_cell_layout("Array(Array(Int32))");
    let nested_nullable_array_kind, nested_nullable_array_width = Native::clickhouse_native_cell_layout("Array(Array(Nullable(Int32)))");
    let nested_3d_array_kind, nested_3d_array_width = Native::clickhouse_native_cell_layout("Array(Array(Array(Nullable(Int32))))");
    let nested_4d_array_kind, nested_4d_array_width = Native::clickhouse_native_cell_layout("Array(Array(Array(Array(Int32))))");
    let nested_4d_nullable_array_kind, nested_4d_nullable_array_width = Native::clickhouse_native_cell_layout("Array(Array(Array(Array(Nullable(Int32)))))");
    let nested_5d_array_kind, nested_5d_array_width = Native::clickhouse_native_cell_layout("Array(Array(Array(Array(Array(Int32)))))");
    var maximum_depth_type: u8[>..] = [];
    for _ in 128 { maximum_depth_type.append("Array("); }
    maximum_depth_type.append("Int32");
    for _ in 128 { maximum_depth_type.push(')'); }
    let maximum_depth_array_kind, maximum_depth_array_width = Native::clickhouse_native_cell_layout(maximum_depth_type);
    var maximum_depth_tuple_type: u8[>..] = [];
    for _ in 128 { maximum_depth_tuple_type.append("Array("); }
    maximum_depth_tuple_type.append("Tuple(Int32)");
    for _ in 128 { maximum_depth_tuple_type.push(')'); }
    let maximum_depth_tuple_array_kind, maximum_depth_tuple_array_width = Native::clickhouse_native_cell_layout(maximum_depth_tuple_type);
    var over_maximum_depth_type: u8[>..] = [];
    for _ in 129 { over_maximum_depth_type.append("Array("); }
    over_maximum_depth_type.append("Int32");
    for _ in 129 { over_maximum_depth_type.push(')'); }
    let over_maximum_depth_array_kind, over_maximum_depth_array_width = Native::clickhouse_native_cell_layout(over_maximum_depth_type);
    let nullable_string_array_kind, nullable_string_array_width = Native::clickhouse_native_cell_layout("Array(Nullable(String))");
    let float32_array_kind, float32_array_width = Native::clickhouse_native_cell_layout("Array(Float32)");
    let float64_array_kind, float64_array_width = Native::clickhouse_native_cell_layout("Array(Float64)");
    let nullable_float_array_kind, nullable_float_array_width = Native::clickhouse_native_cell_layout("Array(Nullable(Float64))");
    let decimal32_array_kind, decimal32_array_width = Native::clickhouse_native_cell_layout("Array(Decimal32(2))");
    let decimal64_array_kind, decimal64_array_width = Native::clickhouse_native_cell_layout("Array(Decimal64(4))");
    let decimal128_array_kind, decimal128_array_width = Native::clickhouse_native_cell_layout("Array(Decimal128(4))");
    let decimal256_array_kind, decimal256_array_width = Native::clickhouse_native_cell_layout("Array(Decimal256(6))");
    let tuple_array_kind, tuple_array_width = Native::clickhouse_native_cell_layout("Array(Tuple(Int32, String))");
    let nested_tuple_array_kind, nested_tuple_array_width = Native::clickhouse_native_cell_layout(
        "Array(Array(Tuple(Int32, String)))",
    );
    let tuple_kind, tuple_width = Native::clickhouse_native_cell_layout("Tuple(Int32, String)");
    let named_tuple_kind, named_tuple_width = Native::clickhouse_native_cell_layout("Tuple(`delta-id` Int32, label String)");
    let nullable_tuple_kind, nullable_tuple_width = Native::clickhouse_native_cell_layout("Tuple(Int32, Nullable(String))");
    let mixed_tuple_kind, mixed_tuple_width = Native::clickhouse_native_cell_layout("Tuple(delta Int32, String)");
    let nested_tuple_kind, nested_tuple_width = Native::clickhouse_native_cell_layout("Tuple(items Array(Int32))");
    let tuple_array_field_kind, tuple_array_field_width = Native::clickhouse_native_cell_layout(
        "Tuple(samples Array(Tuple(Int32, String)))",
    );
    let nested_tuple_array_field_kind, nested_tuple_array_field_width = Native::clickhouse_native_cell_layout(
        "Tuple(groups Array(Array(Tuple(Int32, String))))",
    );
    let nested_array_tuple_array_field_kind, nested_array_tuple_array_field_width = Native::clickhouse_native_cell_layout(
        "Tuple(samples Array(Tuple(Int32, Array(Int32))))",
    );
    let nested_array_tuple_map_fields, _, nested_array_tuple_map_supported =
        Native::clickhouse_native_tuple_json_fields(
            "Tuple(records Array(Tuple(id Int32, labels Map(String, Map(String, Nullable(String))))))",
        );
    let array_tuple_map_tuple_fields, _, array_tuple_map_tuple_supported =
        Native::clickhouse_native_tuple_json_fields(
            "Tuple(records Array(Tuple(id Int32, labels Map(String, Nullable(Tuple(caption String, score Int32))))))",
        );
    let unsupported_array_tuple_map_tuple_fields, _, unsupported_array_tuple_map_tuple_supported =
        Native::clickhouse_native_tuple_json_fields(
            "Tuple(records Array(Tuple(id Int32, labels Map(String, Tuple(value Unsupported)))))",
        );
    let simple_array_tuple_nested_tuple_fields, _, simple_array_tuple_nested_tuple_supported =
        Native::clickhouse_native_tuple_json_fields(
            "Tuple(records Array(Tuple(id Int32, detail Tuple(value String))))",
        );
    let nested_array_tuple_nested_tuple_fields, _, nested_array_tuple_nested_tuple_supported =
        Native::clickhouse_native_tuple_json_fields(
            "Tuple(records Array(Tuple(id Int32, metadata Tuple(label String, tags Map(String, Nullable(String))))))",
        );
    let deep_array_tuple_nested_tuple_fields, _, deep_array_tuple_nested_tuple_supported =
        Native::clickhouse_native_tuple_json_fields(
            "Tuple(records Array(Tuple(id Int32, detail Tuple(meta Nullable(Tuple(value String))))))",
        );
    let tuple_map_array_field_kind, tuple_map_array_field_width = Native::clickhouse_native_cell_layout(
        "Tuple(groups Map(String, Array(Int32)))",
    );
    let top_level_complex_tuple_array_kind, top_level_complex_tuple_array_width = Native::clickhouse_native_cell_layout(
        "Array(Tuple(Int32, Array(Int32)))",
    );
    let nested_complex_tuple_kind, nested_complex_tuple_width = Native::clickhouse_native_cell_layout(
        "Tuple(id Int32, nested Tuple(label String, score Int8), flags Map(String, Nullable(UInt8)))",
    );
    let deep_nested_tuple_kind, deep_nested_tuple_width = Native::clickhouse_native_cell_layout(
        "Tuple(nested Tuple(inner Tuple(label String)))",
    );
    let deep_nested_tuple_map_kind, deep_nested_tuple_map_width = Native::clickhouse_native_cell_layout(
        "Map(String, Tuple(root Tuple(middle Tuple(leaf Int32))))",
    );
    let tuple_map_nested_map_field_kind, tuple_map_nested_map_field_width = Native::clickhouse_native_cell_layout(
        "Map(String, Nullable(Tuple(label String, metadata Map(String, Nullable(Int32)), samples_by_key Map(String, Array(Int32)))))",
    );
    let tuple_map_nested_map_fields_supported = Native::clickhouse_native_tuple_map_fields_supported(
        "Tuple(label String, count Nullable(Int32), samples Array(Int32), metadata Map(String, Nullable(Int32)), samples_by_key Map(String, Array(Int32)))",
    );
    let tuple_map_nested_nested_map_fields_supported = Native::clickhouse_native_tuple_map_fields_supported(
        "Tuple(label String, nested_by_key Map(String, Map(Int32, Nullable(String))))",
    );
    let complete_tuple_map_fields_supported = Native::clickhouse_native_tuple_map_fields_supported(
        "Tuple(label String, count Nullable(Int32), samples Array(Int32), metadata Map(String, Nullable(Int32)), samples_by_key Map(String, Array(Int32)), nested_by_key Map(String, Map(String, Map(String, Map(Int32, Nullable(String))))))",
    );
    let record_tuple_fields, _, record_tuple_supported = Native::clickhouse_native_tuple_json_fields(
        "Tuple(label String, count Nullable(Int32), samples Array(Int32), metadata Map(String, Nullable(Int32)), samples_by_key Map(String, Array(Int32)), nested_by_key Map(String, Map(Int32, Nullable(String))))",
    );
    let deep_map_fields, _, deep_map_tuple_supported = Native::clickhouse_native_tuple_json_fields(
        "Tuple(nested_by_key Map(String, Map(String, Map(Int32, Nullable(String)))))",
    );
    let recursive_map_field_supported = Native::clickhouse_native_tuple_map_fields_supported(
        "Tuple(nested_by_key Map(String, Map(String, Map(Int32, Nullable(String)))))",
    );
    let four_map_fields, _, four_map_supported = Native::clickhouse_native_tuple_json_fields(
        "Tuple(nested_by_key Map(String, Map(String, Map(String, Map(Int32, Nullable(String))))))",
    );
    var maximum_depth_map_type: u8[>..] = "Tuple(nested_by_key ";
    for _ in 63 { maximum_depth_map_type.append("Map(String, "); }
    maximum_depth_map_type.append("Int32");
    for _ in 63 { maximum_depth_map_type.push(')'); }
    maximum_depth_map_type.push(')');
    let _, _, maximum_depth_map_supported = Native::clickhouse_native_tuple_json_fields(maximum_depth_map_type);
    var over_depth_map_type: u8[>..] = "Tuple(nested_by_key ";
    for _ in 64 { over_depth_map_type.append("Map(String, "); }
    over_depth_map_type.append("Int32");
    for _ in 64 { over_depth_map_type.push(')'); }
    over_depth_map_type.push(')');
    let _, _, over_depth_map_supported = Native::clickhouse_native_tuple_json_fields(over_depth_map_type);
    let complete_nested_map_key_type, complete_nested_map_value_type = Native::clickhouse_native_map_json_types(
        "Map(String, Nullable(Tuple(label String, count Nullable(Int32), samples Array(Int32), metadata Map(String, Nullable(Int32)), samples_by_key Map(String, Array(Int32)), nested_by_key Map(String, Map(String, Map(String, Map(Int32, Nullable(String))))))))",
    );
    let nested_tuple_map_type_kind, nested_tuple_map_type_width = Native::clickhouse_native_cell_layout(
        "Tuple(samples Array(Tuple(Int32, Array(Int32))), groups Map(String, Array(Int32)), records Map(String, Nullable(Tuple(label String, count Nullable(Int32), samples Array(Int32), metadata Map(String, Nullable(Int32)), samples_by_key Map(String, Array(Int32)), nested_by_key Map(String, Map(String, Map(String, Map(Int32, Nullable(String)))))))), array_tuple_map Array(Tuple(id Int32, labels Map(String, Map(String, Nullable(String))))), array_nested_tuple Array(Tuple(id Int32, metadata Tuple(label String, tags Map(String, Nullable(String))))))",
    );
    let array_map_type_kind, array_map_type_width = Native::clickhouse_native_cell_layout(
        "Array(Map(String, Nullable(String)))",
    );
    let array_map_tuple_type_kind, array_map_tuple_type_width = Native::clickhouse_native_cell_layout(
        "Array(Map(String, Tuple(caption String, score Int32)))",
    );
    let array_map_array_type_kind, array_map_array_type_width = Native::clickhouse_native_cell_layout(
        "Array(Map(String, Array(Int32)))",
    );
    let array_map_nested_type_kind, array_map_nested_type_width = Native::clickhouse_native_cell_layout(
        "Array(Map(String, Map(Int32, Nullable(String))))",
    );
    let array_map_tuple_arrays_type_kind, array_map_tuple_arrays_type_width = Native::clickhouse_native_cell_layout(
        "Array(Map(String, Array(Tuple(id Int32, label Nullable(String)))))",
    );
    let array_map_tuple_field_arrays_type_kind, array_map_tuple_field_arrays_type_width = Native::clickhouse_native_cell_layout(
        "Array(Map(String, Array(Tuple(id Int32, scores Array(Int16), metadata Tuple(label String, score Int16), labels Map(String, Int16)))))",
    );
    let _, unsupported_array_map_tuple_arrays_supported = Native::clickhouse_native_array_map_json_type(
        "Array(Map(String, Array(Tuple(Unsupported))))",
    );
    let _, array_map_tuple_field_arrays_supported = Native::clickhouse_native_array_map_json_type(
        "Array(Map(String, Array(Tuple(id Int32, scores Array(Int16), metadata Tuple(label String, score Int16), labels Map(String, Int16)))))",
    );
    let _, array_map_nested_tuple_field_arrays_supported = Native::clickhouse_native_array_map_json_type(
        "Array(Map(String, Array(Tuple(id Int32, scores Array(Int16), metadata Tuple(label String, details Nullable(Tuple(score Int16, marker String))), labels Map(String, Int16)))))",
    );
    let _, array_map_deeper_tuple_field_arrays_supported = Native::clickhouse_native_array_map_json_type(
        "Array(Map(String, Array(Tuple(id Int32, metadata Tuple(label String, details Nullable(Tuple(score Int16, marker Tuple(depth Int16, note String))))))))",
    );
    let _, array_map_recursive_tuple_field_arrays_supported = Native::clickhouse_native_array_map_json_type(
        "Array(Map(String, Array(Tuple(id Int32, metadata Tuple(label String, details Tuple(score Int16, marker Tuple(depth Int16, leaf Tuple(value Int16, samples Array(Int16)))))))))",
    );
    let _, array_map_nested_map_tuple_supported = Native::clickhouse_native_array_map_json_type(
        "Array(Map(String, Array(Tuple(id Int32, metadata Tuple(label String, details Tuple(score Int16, marker Tuple(depth Int16, leaf Tuple(value Int16, samples Array(Int16), labels Map(String, Int16)))))))))",
    );
    let _, array_map_recursive_map_array_tuple_supported = Native::clickhouse_native_array_map_json_type(
        "Array(Map(String, Array(Tuple(id Int32, metadata Tuple(label String, details Tuple(score Int16, marker Tuple(depth Int16, leaf Tuple(value Int16, samples Array(Int16), labels Map(String, Int16), buckets Map(String, Array(Int16))))))))))",
    );
    let _, array_map_recursive_array_tuple_field_supported = Native::clickhouse_native_array_map_json_type(
        "Array(Map(String, Array(Tuple(id Int32, metadata Tuple(label String, details Tuple(values Array(Tuple(score Int16))))))))",
    );
    let array_tuple_nested_array_tuple_supported = Native::clickhouse_native_array_tuple_fields_supported(
        "Array(Tuple(id Int32, events Array(Tuple(kind String, score Int16))))",
    );
    let array_tuple_four_level_nested_array_tuple_supported = Native::clickhouse_native_array_tuple_fields_supported(
        "Array(Tuple(id Int32, events Array(Tuple(kind String, attempts Array(Tuple(code Int16, details Array(Tuple(value Int16))))))))",
    );
    let array_tuple_five_level_nested_array_tuple_supported = Native::clickhouse_native_array_tuple_fields_supported(
        "Array(Tuple(id Int32, events Array(Tuple(kind String, attempts Array(Tuple(code Int16, details Array(Tuple(value Int16, markers Array(Tuple(flag Int16))))))))))",
    );
    let array_tuple_attempts_nested_leaf_supported = Native::clickhouse_native_array_tuple_nested_leaf_supported(
        "Array(Tuple(code Int16, details Array(Tuple(value Int16))))",
    );
    let array_tuple_events_nested_supported = Native::clickhouse_native_array_tuple_fields_supported(
        "Array(Tuple(kind String, attempts Array(Tuple(code Int16, details Array(Tuple(value Int16))))))",
    );
    let _, _, array_tuple_four_level_direct_supported = Native::clickhouse_native_array_tuple_supported_fields(
        "Array(Tuple(id Int32, events Array(Tuple(kind String, attempts Array(Tuple(code Int16, details Array(Tuple(value Int16))))))))",
    );
    let _, array_map_recursive_map_chain_field_supported = Native::clickhouse_native_array_map_json_type(
        "Array(Map(String, Array(Tuple(id Int32, metadata Tuple(label String, details Tuple(score Int16, marker Tuple(depth Int16, leaf Tuple(value Int16, samples Array(Int16), labels Map(String, Int16), buckets Map(String, Array(Int16)), events Array(Tuple(kind String, score Int16)), groups Map(String, Map(String, Array(Int16)))))))))))",
    );
    let array_map_tuple_fields, _, array_map_tuple_supported = Native::clickhouse_native_tuple_json_fields(
        "Tuple(values Array(Map(String, Nullable(String))))",
    );
    let array_map_array_tuple_fields, _, array_map_array_tuple_supported = Native::clickhouse_native_tuple_json_fields(
        "Tuple(values Array(Map(String, Array(Int32))))",
    );
    let array_map_tuple_tuple_fields, _, array_map_tuple_tuple_supported = Native::clickhouse_native_tuple_json_fields(
        "Tuple(values Array(Map(String, Tuple(caption String, score Int32))))",
    );
    let unsupported_array_map_tuple_fields, _, unsupported_array_map_tuple_supported = Native::clickhouse_native_tuple_json_fields(
        "Tuple(values Array(Map(String, Tuple(caption Unsupported))))",
    );
    let array_map_nested_tuple_fields, _, array_map_nested_tuple_supported = Native::clickhouse_native_tuple_json_fields(
        "Tuple(values Array(Map(String, Map(Int32, Nullable(String)))))",
    );
    let unsupported_array_map_nested_tuple_fields, _, unsupported_array_map_nested_tuple_supported = Native::clickhouse_native_tuple_json_fields(
        "Tuple(values Array(Map(String, Map(Int32, Unsupported))))",
    );
    let integer_map_kind, integer_map_width = Native::clickhouse_native_cell_layout("Map(String, Int32)");
    let uuid_kind, uuid_width = Native::clickhouse_native_cell_layout("UUID");
    let uuid_array_kind, uuid_array_width = Native::clickhouse_native_cell_layout("Array(Nullable(UUID))");
    let uuid_map_kind, uuid_map_width = Native::clickhouse_native_cell_layout("Map(UUID, Nullable(UUID))");
    let nullable_string_map_kind, nullable_string_map_width = Native::clickhouse_native_cell_layout("Map(String, Nullable(String))");
    let float32_map_kind, float32_map_width = Native::clickhouse_native_cell_layout("Map(String, Float32)");
    let nullable_float_map_kind, nullable_float_map_width = Native::clickhouse_native_cell_layout("Map(String, Nullable(Float64))");
    let date_map_kind, date_map_width = Native::clickhouse_native_cell_layout("Map(String, Date)");
    let nullable_date32_map_kind, nullable_date32_map_width = Native::clickhouse_native_cell_layout("Map(String, Nullable(Date32))");
    let nullable_utc_datetime64_map_kind, nullable_utc_datetime64_map_width =
        Native::clickhouse_native_cell_layout("Map(String, Nullable(DateTime64(3, 'UTC')))");
    let tuple_array_map_kind, tuple_array_map_width = Native::clickhouse_native_cell_layout(
        "Map(String, Array(Tuple(Int32, String)))",
    );
    let local_datetime64_map_kind, local_datetime64_map_width =
        Native::clickhouse_native_cell_layout("Map(String, DateTime64(3, 'Asia/Jakarta'))");
    let local_datetime_tuple_kind, local_datetime_tuple_width = Native::clickhouse_native_cell_layout(
        "Tuple(local DateTime('Asia/Jakarta'))",
    );
    let decimal32_map_kind, decimal32_map_width = Native::clickhouse_native_cell_layout("Map(String, Decimal32(2))");
    let decimal64_map_kind, decimal64_map_width = Native::clickhouse_native_cell_layout("Map(String, Decimal64(4))");
    let decimal128_map_kind, decimal128_map_width = Native::clickhouse_native_cell_layout("Map(String, Decimal128(4))");
    let decimal256_map_kind, decimal256_map_width = Native::clickhouse_native_cell_layout("Map(String, Nullable(Decimal256(6)))");
    let fixed_key_map_kind, fixed_key_map_width = Native::clickhouse_native_cell_layout("Map(FixedString(4), String)");
    let integer_key_map_kind, integer_key_map_width = Native::clickhouse_native_cell_layout("Map(Int32, String)");
    let unsigned_key_map_kind, unsigned_key_map_width = Native::clickhouse_native_cell_layout("Map(UInt64, String)");
    let unsupported_key_map_kind, unsupported_key_map_width = Native::clickhouse_native_cell_layout("Map(Float64, String)");
    let tuple_value_map_kind, tuple_value_map_width = Native::clickhouse_native_cell_layout("Map(String, Tuple(Int32, Nullable(String)))");
    let nested_map_kind, nested_map_width = Native::clickhouse_native_cell_layout("Map(String, Map(Int32, Nullable(String)))");
    let unsupported_nested_map_kind, unsupported_nested_map_width = Native::clickhouse_native_cell_layout("Map(String, Map(String, Unsupported))");
    let array_field_map_kind, array_field_map_width = Native::clickhouse_native_cell_layout("Map(String, Tuple(Int32, Nullable(Array(Int32))))");
    let ipv4_array_kind, ipv4_array_width = Native::clickhouse_native_cell_layout("Array(IPv4)");
    let ipv6_array_kind, ipv6_array_width = Native::clickhouse_native_cell_layout("Array(IPv6)");
    let ipv4_map_kind, ipv4_map_width = Native::clickhouse_native_cell_layout("Map(String, IPv4)");
    let ipv6_map_kind, ipv6_map_width = Native::clickhouse_native_cell_layout("Map(String, IPv6)");
    assert(int_array_kind == Native::ClickHouseNativeCellJson && int_array_width == 0);
    assert(date_array_kind == Native::ClickHouseNativeCellJson && date_array_width == 0);
    assert(nullable_date32_array_kind == Native::ClickHouseNativeCellJson && nullable_date32_array_width == 0);
    assert(utc_datetime_array_kind == Native::ClickHouseNativeCellJson && utc_datetime_array_width == 0);
    assert(nullable_utc_datetime64_array_kind == Native::ClickHouseNativeCellJson && nullable_utc_datetime64_array_width == 0);
    assert(local_datetime_array_kind == Native::ClickHouseNativeCellJson && local_datetime_array_width == 0);
    assert(local_datetime64_array_kind == Native::ClickHouseNativeCellJson && local_datetime64_array_width == 0);
    assert(nested_int_array_kind == Native::ClickHouseNativeCellJson && nested_int_array_width == 0);
    assert(nested_nullable_array_kind == Native::ClickHouseNativeCellJson && nested_nullable_array_width == 0);
    assert(nested_3d_array_kind == Native::ClickHouseNativeCellJson && nested_3d_array_width == 0);
    assert(nested_4d_array_kind == Native::ClickHouseNativeCellJson && nested_4d_array_width == 0);
    assert(nested_4d_nullable_array_kind == Native::ClickHouseNativeCellJson && nested_4d_nullable_array_width == 0);
    assert(nested_5d_array_kind == Native::ClickHouseNativeCellJson && nested_5d_array_width == 0);
    assert(maximum_depth_array_kind == Native::ClickHouseNativeCellJson && maximum_depth_array_width == 0);
    assert(maximum_depth_tuple_array_kind == Native::ClickHouseNativeCellJson && maximum_depth_tuple_array_width == 0);
    assert(over_maximum_depth_array_kind == 0 && over_maximum_depth_array_width == 0);
    var maximum_depth_offsets: u64[>..] = [];
    var maximum_depth_starts:  i64[128] = [0; 128];
    for level in 128 {
        maximum_depth_offsets.push(1);
        maximum_depth_starts[level] = level;
    }
    var maximum_leaf_offset: i64[1]  = [0];
    var maximum_leaf_length: i64[1]  = [2];
    var maximum_depth_json:  u8[>..] = [];
    let maximum_depth_json_ok = Native::clickhouse_native_append_deep_array_json(
        maximum_depth_json, maximum_depth_offsets, maximum_depth_starts, 128, 0, 0, 1, false, [],
        "17", maximum_leaf_offset, maximum_leaf_length,
    );
    var maximum_depth_expected: u8[>..] = [];
    for _ in 128 { maximum_depth_expected.push('['); }
    maximum_depth_expected.append("17");
    for _ in 128 { maximum_depth_expected.push(']'); }
    assert(maximum_depth_json_ok && maximum_depth_json == maximum_depth_expected);
    assert(nullable_string_array_kind == Native::ClickHouseNativeCellJson && nullable_string_array_width == 0);
    assert(float32_array_kind == Native::ClickHouseNativeCellJson && float32_array_width == 0);
    assert(float64_array_kind == Native::ClickHouseNativeCellJson && float64_array_width == 0);
    assert(nullable_float_array_kind == Native::ClickHouseNativeCellJson && nullable_float_array_width == 0);
    assert(decimal32_array_kind == Native::ClickHouseNativeCellJson && decimal32_array_width == 0);
    assert(decimal64_array_kind == Native::ClickHouseNativeCellJson && decimal64_array_width == 0);
    assert(decimal128_array_kind == Native::ClickHouseNativeCellJson && decimal128_array_width == 0);
    assert(decimal256_array_kind == Native::ClickHouseNativeCellJson && decimal256_array_width == 0);
    assert(tuple_array_kind == Native::ClickHouseNativeCellJson && tuple_array_width == 0);
    assert(nested_tuple_array_kind == Native::ClickHouseNativeCellJson && nested_tuple_array_width == 0);
    assert(tuple_kind == Native::ClickHouseNativeCellJson && tuple_width == 0);
    assert(named_tuple_kind == Native::ClickHouseNativeCellJson && named_tuple_width == 0);
    assert(nullable_tuple_kind == Native::ClickHouseNativeCellJson && nullable_tuple_width == 0);
    assert(mixed_tuple_kind == 0 && mixed_tuple_width == 0);
    assert(nested_tuple_kind == Native::ClickHouseNativeCellJson && nested_tuple_width == 0);
    assert(tuple_array_field_kind == Native::ClickHouseNativeCellJson && tuple_array_field_width == 0);
    assert(nested_tuple_array_field_kind == Native::ClickHouseNativeCellJson && nested_tuple_array_field_width == 0);
    assert(nested_array_tuple_array_field_kind == Native::ClickHouseNativeCellJson && nested_array_tuple_array_field_width == 0);
    assert(nested_array_tuple_map_supported && nested_array_tuple_map_fields.len == 1);
    assert(array_map_type_kind == Native::ClickHouseNativeCellJson && array_map_type_width == 0);
    assert(array_map_tuple_type_kind == Native::ClickHouseNativeCellJson && array_map_tuple_type_width == 0);
    assert(array_map_array_type_kind == Native::ClickHouseNativeCellJson && array_map_array_type_width == 0);
    assert(array_map_nested_type_kind == Native::ClickHouseNativeCellJson && array_map_nested_type_width == 0);
    assert(array_map_tuple_arrays_type_kind == Native::ClickHouseNativeCellJson && array_map_tuple_arrays_type_width == 0);
    assert(array_map_tuple_field_arrays_type_kind == Native::ClickHouseNativeCellJson);
    assert(array_map_tuple_field_arrays_type_width == 0);
    assert(!unsupported_array_map_tuple_arrays_supported);
    assert(array_map_tuple_field_arrays_supported);
    assert(array_map_nested_tuple_field_arrays_supported);
    assert(array_map_deeper_tuple_field_arrays_supported);
    assert(array_map_recursive_tuple_field_arrays_supported);
    assert(array_map_nested_map_tuple_supported);
    assert(Native::clickhouse_native_array_tuple_map_field_supported("Map(String, Array(Int16))"));
    assert(array_map_recursive_map_array_tuple_supported);
    assert(array_map_recursive_array_tuple_field_supported);
    assert(array_tuple_nested_array_tuple_supported);
    assert(array_tuple_attempts_nested_leaf_supported);
    assert(array_tuple_events_nested_supported);
    assert(array_tuple_four_level_direct_supported);
    assert(array_tuple_four_level_nested_array_tuple_supported);
    assert(array_tuple_five_level_nested_array_tuple_supported);
    assert(array_map_recursive_map_chain_field_supported);
    assert(array_map_tuple_supported && array_map_tuple_fields.len == 1);
    assert(array_map_array_tuple_supported && array_map_array_tuple_fields.len == 1);
    assert(array_map_tuple_tuple_supported && array_map_tuple_tuple_fields.len == 1);
    assert(!unsupported_array_map_tuple_supported && unsupported_array_map_tuple_fields.len == 0);
    assert(array_map_nested_tuple_supported && array_map_nested_tuple_fields.len == 1);
    assert(!unsupported_array_map_nested_tuple_supported && unsupported_array_map_nested_tuple_fields.len == 0);
    assert(array_tuple_map_tuple_supported && array_tuple_map_tuple_fields.len == 1);
    assert(!unsupported_array_tuple_map_tuple_supported && unsupported_array_tuple_map_tuple_fields.len == 0);
    assert(simple_array_tuple_nested_tuple_supported && simple_array_tuple_nested_tuple_fields.len == 1);
    assert(nested_array_tuple_nested_tuple_supported && nested_array_tuple_nested_tuple_fields.len == 1);
    assert(deep_array_tuple_nested_tuple_supported && deep_array_tuple_nested_tuple_fields.len == 1);
    assert(tuple_map_array_field_kind == Native::ClickHouseNativeCellJson && tuple_map_array_field_width == 0);
    assert(top_level_complex_tuple_array_kind == Native::ClickHouseNativeCellJson && top_level_complex_tuple_array_width == 0);
    assert(nested_complex_tuple_kind == Native::ClickHouseNativeCellJson && nested_complex_tuple_width == 0);
    assert(deep_nested_tuple_kind == Native::ClickHouseNativeCellJson && deep_nested_tuple_width == 0);
    assert(deep_nested_tuple_map_kind == Native::ClickHouseNativeCellJson && deep_nested_tuple_map_width == 0);
    assert(tuple_map_nested_map_field_kind == Native::ClickHouseNativeCellJson && tuple_map_nested_map_field_width == 0);
    assert(tuple_map_nested_map_fields_supported);
    assert(tuple_map_nested_nested_map_fields_supported);
    assert(complete_tuple_map_fields_supported);
    assert(record_tuple_supported && record_tuple_fields.len == 6);
    assert(deep_map_tuple_supported && deep_map_fields.len == 1 && recursive_map_field_supported);
    assert(four_map_supported && four_map_fields.len == 1);
    assert(maximum_depth_map_supported && !over_depth_map_supported);
    assert(complete_nested_map_key_type == "String" && complete_nested_map_value_type.len > 0);
    assert(nested_tuple_map_type_kind == Native::ClickHouseNativeCellJson && nested_tuple_map_type_width == 0);
    assert(integer_map_kind == Native::ClickHouseNativeCellJson && integer_map_width == 0);
    assert(nullable_string_map_kind == Native::ClickHouseNativeCellJson && nullable_string_map_width == 0);
    assert(float32_map_kind == Native::ClickHouseNativeCellJson && float32_map_width == 0);
    assert(nullable_float_map_kind == Native::ClickHouseNativeCellJson && nullable_float_map_width == 0);
    assert(date_map_kind == Native::ClickHouseNativeCellJson && date_map_width == 0);
    assert(nullable_date32_map_kind == Native::ClickHouseNativeCellJson && nullable_date32_map_width == 0);
    assert(nullable_utc_datetime64_map_kind == Native::ClickHouseNativeCellJson && nullable_utc_datetime64_map_width == 0);
    assert(tuple_array_map_kind == Native::ClickHouseNativeCellJson && tuple_array_map_width == 0);
    assert(local_datetime64_map_kind == Native::ClickHouseNativeCellJson && local_datetime64_map_width == 0);
    assert(local_datetime_tuple_kind == Native::ClickHouseNativeCellJson && local_datetime_tuple_width == 0);
    assert(decimal32_map_kind == Native::ClickHouseNativeCellJson && decimal32_map_width == 0);
    assert(decimal64_map_kind == Native::ClickHouseNativeCellJson && decimal64_map_width == 0);
    assert(decimal128_map_kind == Native::ClickHouseNativeCellJson && decimal128_map_width == 0);
    assert(decimal256_map_kind == Native::ClickHouseNativeCellJson && decimal256_map_width == 0);
    assert(fixed_key_map_kind == Native::ClickHouseNativeCellJson && fixed_key_map_width == 0);
    assert(integer_key_map_kind == Native::ClickHouseNativeCellJson && integer_key_map_width == 0);
    assert(unsigned_key_map_kind == Native::ClickHouseNativeCellJson && unsigned_key_map_width == 0);
    assert(unsupported_key_map_kind == 0 && unsupported_key_map_width == 0);
    assert(tuple_value_map_kind == Native::ClickHouseNativeCellJson && tuple_value_map_width == 0);
    assert(nested_map_kind == Native::ClickHouseNativeCellJson && nested_map_width == 0);
    assert(unsupported_nested_map_kind == 0 && unsupported_nested_map_width == 0);
    assert(array_field_map_kind == Native::ClickHouseNativeCellJson && array_field_map_width == 0);
    assert(uuid_kind == Native::ClickHouseNativeCellUUID && uuid_width == 16);
    assert(uuid_array_kind == Native::ClickHouseNativeCellJson && uuid_array_width == 0);
    assert(uuid_map_kind == Native::ClickHouseNativeCellJson && uuid_map_width == 0);
    assert(ipv4_array_kind == Native::ClickHouseNativeCellJson && ipv4_array_width == 0);
    assert(ipv6_array_kind == Native::ClickHouseNativeCellJson && ipv6_array_width == 0);
    assert(ipv4_map_kind == Native::ClickHouseNativeCellJson && ipv4_map_width == 0);
    assert(ipv6_map_kind == Native::ClickHouseNativeCellJson && ipv6_map_width == 0);

    let date_kind, date_width = Native::clickhouse_native_cell_layout("Date");
    let date32_kind, date32_width = Native::clickhouse_native_cell_layout("Date32");
    let datetime_kind, datetime_width = Native::clickhouse_native_cell_layout("DateTime('UTC')");
    let datetime64_kind, datetime64_width = Native::clickhouse_native_cell_layout("DateTime64(3, 'UTC')");
    let empty_datetime_kind, empty_datetime_width = Native::clickhouse_native_cell_layout("DateTime()");
    let invalid_datetime64_kind, invalid_datetime64_width = Native::clickhouse_native_cell_layout("DateTime64(10)");
    assert(Native::clickhouse_native_datetime_type_is_utc("DateTime", true));
    assert(!Native::clickhouse_native_datetime_type_is_utc("DateTime", false));
    assert(Native::clickhouse_native_datetime_type_is_utc("DateTime('UTC')", false));
    assert(!Native::clickhouse_native_datetime_type_is_utc("DateTime('America/Los_Angeles')", true));
    assert(Native::clickhouse_native_datetime_type_is_utc("DateTime64(3)", true));
    assert(!Native::clickhouse_native_datetime_type_is_utc("DateTime64(3)", false));
    assert(Native::clickhouse_native_datetime_type_is_utc("DateTime64(3, 'UTC')", false));
    assert(Native::clickhouse_native_datetime_type_is_utc("DateTime64(9, 'Etc/UTC')", false));
    assert(!Native::clickhouse_native_datetime_type_is_utc("DateTime64(3, 'Asia/Jakarta')", true));
    assert(!Native::clickhouse_native_datetime_type_is_utc("DateTime64(10, 'UTC')", true));
    let datetime_seconds_text, datetime_seconds_ok = Native::clickhouse_native_datetime64_text(1700000000, 0);
    let datetime_millis_text, datetime_millis_ok = Native::clickhouse_native_datetime64_text(1700000000123, 3);
    let datetime_micros_text, datetime_micros_ok = Native::clickhouse_native_datetime64_text(1700000000123456, 6);
    let datetime_nanos_text, datetime_nanos_ok = Native::clickhouse_native_datetime64_text(1700000000123456789, 9);
    let datetime_negative_text, datetime_negative_ok = Native::clickhouse_native_datetime64_text(-500, 3);
    let datetime_offset_text, datetime_offset_ok = Native::clickhouse_native_datetime64_offset_text(1700000000123, 3, 25200);
    let datetime_negative_offset_text, datetime_negative_offset_ok = Native::clickhouse_native_datetime64_offset_text(-500, 3, 25200);
    let _, datetime_invalid_offset_ok = Native::clickhouse_native_datetime64_offset_text(0, 0, 86401);
    let _, datetime_positive_overflow_ok = Native::clickhouse_native_apply_offset(9223372036854775807, 1);
    let _, datetime_negative_overflow_ok = Native::clickhouse_native_apply_offset(-9223372036854775807 - 1, -1);
    let _, datetime_invalid_scale_ok = Native::clickhouse_native_datetime64_text(0, 10);
    assert(datetime_seconds_ok && datetime_seconds_text == "2023-11-14 22:13:20");
    assert(datetime_millis_ok && datetime_millis_text == "2023-11-14 22:13:20.123");
    assert(datetime_micros_ok && datetime_micros_text == "2023-11-14 22:13:20.123456");
    assert(datetime_nanos_ok && datetime_nanos_text == "2023-11-14 22:13:20.123456789");
    assert(datetime_negative_ok && datetime_negative_text == "1969-12-31 23:59:59.500");
    assert(datetime_offset_ok && datetime_offset_text == "2023-11-15 05:13:20.123");
    assert(datetime_negative_offset_ok && datetime_negative_offset_text == "1970-01-01 06:59:59.500");
    assert(!datetime_invalid_offset_ok);
    assert(!datetime_positive_overflow_ok && !datetime_negative_overflow_ok);
    assert(!datetime_invalid_scale_ok);

    var offset_result = Native::ClickHouseNativeResult { rows: 1, .. };
    let local_name_offset = offset_result.text.len;
    offset_result.text.append("local");
    let local_type_offset = offset_result.text.len;
    offset_result.text.append("DateTime('Asia/Jakarta')");
    offset_result.columns.push(Native::ClickHouseNativeColumn {
        name_offset: local_name_offset,
        name_length: 5,
        type_offset: local_type_offset,
        type_length: offset_result.text.len - local_type_offset,
        kind:        Native::ClickHouseNativeCellUnsigned,
    });
    offset_result.cells.push(Native::ClickHouseNativeCell {
        kind:           Native::ClickHouseNativeCellUnsigned,
        unsigned_value: 1700000000,
    });
    let local_datetime_text, local_datetime_ok = Native::ClickHouseNativeResultDateTimeOffsetText(offset_result, 0, 0, 25200);
    assert(local_datetime_ok && local_datetime_text == "2023-11-15 05:13:20");

    var offset64_result = Native::ClickHouseNativeResult { rows: 1, .. };
    let local64_name_offset = offset64_result.text.len;
    offset64_result.text.append("local64");
    let local64_type_offset = offset64_result.text.len;
    offset64_result.text.append("DateTime64(3, 'Asia/Jakarta')");
    offset64_result.columns.push(Native::ClickHouseNativeColumn {
        name_offset: local64_name_offset,
        name_length: 7,
        type_offset: local64_type_offset,
        type_length: offset64_result.text.len - local64_type_offset,
        kind:        Native::ClickHouseNativeCellSigned,
    });
    offset64_result.cells.push(Native::ClickHouseNativeCell {
        kind:         Native::ClickHouseNativeCellSigned,
        signed_value: 1700000000123,
    });
    let local_datetime64_text, local_datetime64_ok = Native::ClickHouseNativeResultDateTime64OffsetText(offset64_result, 0, 0, 25200);
    assert(local_datetime64_ok && local_datetime64_text == "2023-11-15 05:13:20.123");
    var location_result = Native::ClickHouseNativeResult { rows: 1, .. };
    let location_name_offset = location_result.text.len;
    location_result.text.append("local");
    let location_type_offset = location_result.text.len;
    location_result.text.append("DateTime('Europe/Amsterdam')");
    location_result.columns.push(Native::ClickHouseNativeColumn {
        name_offset: location_name_offset,
        name_length: 5,
        type_offset: location_type_offset,
        type_length: location_result.text.len - location_type_offset,
        kind:        Native::ClickHouseNativeCellUnsigned,
    });
    location_result.cells.push(Native::ClickHouseNativeCell {
        kind:           Native::ClickHouseNativeCellUnsigned,
        unsigned_value: 1700000000,
    });
    let location_datetime_text, location_datetime_ok = Native::ClickHouseNativeResultDateTimeText(location_result, 0, 0);
    assert(location_datetime_ok && location_datetime_text == "2023-11-14 23:13:20");

    var location64_result = Native::ClickHouseNativeResult { rows: 1, .. };
    let location64_name_offset = location64_result.text.len;
    location64_result.text.append("local64");
    let location64_type_offset = location64_result.text.len;
    location64_result.text.append("DateTime64(3, 'Asia/Jakarta')");
    location64_result.columns.push(Native::ClickHouseNativeColumn {
        name_offset: location64_name_offset,
        name_length: 7,
        type_offset: location64_type_offset,
        type_length: location64_result.text.len - location64_type_offset,
        kind:        Native::ClickHouseNativeCellSigned,
    });
    location64_result.cells.push(Native::ClickHouseNativeCell {
        kind:         Native::ClickHouseNativeCellSigned,
        signed_value: 1700000000123,
    });
    let location_datetime64_text, location_datetime64_ok = Native::ClickHouseNativeResultDateTime64Text(location64_result, 0, 0);
    assert(location_datetime64_ok && location_datetime64_text == "2023-11-15 05:13:20.123");

    var server_timezone_result = Native::ClickHouseNativeResult { rows: 1, .. };
    server_timezone_result.server_timezone.append("Asia/Jakarta");
    let server_timezone_name_offset = server_timezone_result.text.len;
    server_timezone_result.text.append("local64");
    let server_timezone_type_offset = server_timezone_result.text.len;
    server_timezone_result.text.append("DateTime64(3)");
    server_timezone_result.columns.push(Native::ClickHouseNativeColumn {
        name_offset: server_timezone_name_offset,
        name_length: 7,
        type_offset: server_timezone_type_offset,
        type_length: server_timezone_result.text.len - server_timezone_type_offset,
        kind:        Native::ClickHouseNativeCellSigned,
    });
    server_timezone_result.cells.push(Native::ClickHouseNativeCell {
        kind:         Native::ClickHouseNativeCellSigned,
        signed_value: 1700000000123,
    });
    let server_timezone_text, server_timezone_ok = Native::ClickHouseNativeResultDateTime64Text(
        server_timezone_result, 0, 0,
    );
    assert(server_timezone_ok && server_timezone_text == "2023-11-15 05:13:20.123");
    var server_timezone_location = T::Location { .. };
    assert(Native::ClickHouseNativeResultLoadTimezone(server_timezone_result, 0, server_timezone_location));
    let server_timezone_reused_text, server_timezone_reused_ok = Native::ClickHouseNativeResultDateTime64AtLocationText(
        server_timezone_result, 0, 0, server_timezone_location,
    );
    assert(server_timezone_reused_ok && server_timezone_reused_text == "2023-11-15 05:13:20.123");

    var location_dst_result = Native::ClickHouseNativeResult { rows: 1, .. };
    let location_dst_name_offset = location_dst_result.text.len;
    location_dst_result.text.append("dst");
    let location_dst_type_offset = location_dst_result.text.len;
    location_dst_result.text.append("DateTime64(3, 'Europe/Amsterdam')");
    location_dst_result.columns.push(Native::ClickHouseNativeColumn {
        name_offset: location_dst_name_offset,
        name_length: 3,
        type_offset: location_dst_type_offset,
        type_length: location_dst_result.text.len - location_dst_type_offset,
        kind:        Native::ClickHouseNativeCellSigned,
    });
    location_dst_result.cells.push(Native::ClickHouseNativeCell {
        kind:         Native::ClickHouseNativeCellSigned,
        signed_value: 1719792000456,
    });
    let location_dst_text, location_dst_ok = Native::ClickHouseNativeResultDateTime64Text(location_dst_result, 0, 0);
    assert(location_dst_ok && location_dst_text == "2024-07-01 02:00:00.456");

    var bad_location_result = Native::ClickHouseNativeResult { rows: 1, .. };
    let bad_location_name_offset = bad_location_result.text.len;
    bad_location_result.text.append("bad");
    let bad_location_type_offset = bad_location_result.text.len;
    bad_location_result.text.append("DateTime('Not/AZone')");
    bad_location_result.columns.push(Native::ClickHouseNativeColumn {
        name_offset: bad_location_name_offset,
        name_length: 3,
        type_offset: bad_location_type_offset,
        type_length: bad_location_result.text.len - bad_location_type_offset,
        kind:        Native::ClickHouseNativeCellUnsigned,
    });
    bad_location_result.cells.push(Native::ClickHouseNativeCell {
        kind:           Native::ClickHouseNativeCellUnsigned,
        unsigned_value: 1700000000,
    });
    let _, bad_location_ok = Native::ClickHouseNativeResultDateTimeText(bad_location_result, 0, 0);
    assert(!bad_location_ok);

    let nullable_int_kind, nullable_int_width = Native::clickhouse_native_cell_layout("Nullable(Int32)");
    let empty_nullable_kind, empty_nullable_width = Native::clickhouse_native_cell_layout("Nullable()");
    let decimal32_kind, decimal32_width = Native::clickhouse_native_cell_layout("Decimal32(2)");
    let decimal64_kind, decimal64_width = Native::clickhouse_native_cell_layout("Nullable(Decimal(18, 4))");
    let decimal128_kind, decimal128_width = Native::clickhouse_native_cell_layout("Decimal128(8)");
    let decimal256_kind, decimal256_width = Native::clickhouse_native_cell_layout("Nullable(Decimal256(76))");
    let decimal_scale, decimal_width = Native::clickhouse_native_decimal_layout("Decimal(9, 2)");
    let decimal64_scale, decimal64_native_width = Native::clickhouse_native_decimal_layout("Decimal64(18)");
    let decimal128_scale, decimal128_native_width = Native::clickhouse_native_decimal_layout("Decimal128(38)");
    let decimal256_scale, decimal256_native_width = Native::clickhouse_native_decimal_layout("Decimal256(76)");
    let decimal128_general_scale, decimal128_general_width = Native::clickhouse_native_decimal_layout("Decimal(38, 4)");
    let decimal256_general_scale, decimal256_general_width = Native::clickhouse_native_decimal_layout("Decimal(76, 6)");
    let invalid_decimal_scale, invalid_decimal_width = Native::clickhouse_native_decimal_layout("Decimal(9, 10)");
    let decimal128_boundary_scale, decimal128_boundary_width = Native::clickhouse_native_decimal_layout("Decimal(19, 2)");
    let too_wide_decimal_scale, too_wide_decimal_width = Native::clickhouse_native_decimal_layout("Decimal(77, 2)");
    assert(date_kind == Native::ClickHouseNativeCellUnsigned && date_width == 2);
    assert(date32_kind == Native::ClickHouseNativeCellSigned && date32_width == 4);
    assert(datetime_kind == Native::ClickHouseNativeCellUnsigned && datetime_width == 4);
    assert(datetime64_kind == Native::ClickHouseNativeCellSigned && datetime64_width == 8);
    assert(empty_datetime_kind == 0 && empty_datetime_width == 0);
    assert(invalid_datetime64_kind == 0 && invalid_datetime64_width == 0);
    assert(nullable_int_kind == Native::ClickHouseNativeCellSigned && nullable_int_width == 4);
    assert(decimal32_kind == Native::ClickHouseNativeCellSigned && decimal32_width == 4);
    assert(decimal64_kind == Native::ClickHouseNativeCellSigned && decimal64_width == 8);
    assert(decimal128_kind == Native::ClickHouseNativeCellDecimalBig && decimal128_width == 16);
    assert(decimal256_kind == Native::ClickHouseNativeCellDecimalBig && decimal256_width == 32);
    assert(decimal_scale == 2 && decimal_width == 4);
    assert(decimal64_scale == 18 && decimal64_native_width == 8);
    assert(decimal128_scale == 38 && decimal128_native_width == 16);
    assert(decimal256_scale == 76 && decimal256_native_width == 32);
    assert(decimal128_general_scale == 4 && decimal128_general_width == 16);
    assert(decimal256_general_scale == 6 && decimal256_general_width == 32);
    assert(invalid_decimal_scale == -1 && invalid_decimal_width == 0);
    assert(decimal128_boundary_scale == 2 && decimal128_boundary_width == 16);
    assert(too_wide_decimal_scale == -1 && too_wide_decimal_width == 0);
    assert(empty_nullable_kind == 0 && empty_nullable_width == 0);

    var coeff_42:           u8[>..] = [];
    var coeff_negative_one: u8[>..] = [];
    for i in 16 {
        coeff_42.push(if i == 0 { 42 } else { 0 });
        coeff_negative_one.push(255);
    }
    let coeff_42_text, coeff_42_ok = Native::clickhouse_native_big_decimal_text(coeff_42);
    let coeff_negative_one_text, coeff_negative_one_ok = Native::clickhouse_native_big_decimal_text(coeff_negative_one);
    assert(coeff_42_ok && coeff_42_text == "42");
    assert(coeff_negative_one_ok && coeff_negative_one_text == "-1");
    let decimal_positive_text, decimal_positive_ok = Native::clickhouse_native_decimal_json_text("12345", 2);
    let decimal_small_text, decimal_small_ok = Native::clickhouse_native_decimal_json_text("7", 2);
    let decimal_negative_text, decimal_negative_ok = Native::clickhouse_native_decimal_json_text("-123", 4);
    let decimal_zero_text, decimal_zero_ok = Native::clickhouse_native_decimal_json_text("0", 3);
    assert(decimal_positive_ok && decimal_positive_text == "123.45");
    assert(decimal_small_ok && decimal_small_text == "0.07");
    assert(decimal_negative_ok && decimal_negative_text == "-0.0123");
    assert(decimal_zero_ok && decimal_zero_text == "0.000");

    var settings: Native::ClickHouseNativeSetting[>..] = [
        Native::ClickHouseNativeSetting { key: "max_execution_time", value: "60", important: true, custom: false },
        Native::ClickHouseNativeSetting { key: "custom_label", value: "O'Neil", important: false, custom: true },
    ];
    var parameters: Native::ClickHouseNativeParameter[>..] = [
        Native::ClickHouseNativeParameter {
            key: "name", value: "O'Neil",
        },
    ];
    let request_with_options, request_with_options_ok = Native::ClickHouseNativeQueryRequestWithOptions(
        "SELECT {name:String}", 54460, settings, parameters,
    );
    assert(request_with_options_ok);
    var expected_setting: u8[>..] = [
        18, 'm', 'a', 'x', '_', 'e', 'x', 'e', 'c', 'u', 't', 'i', 'o', 'n', '_', 't', 'i', 'm', 'e',
        1, 2, '6', '0',
    ];
    var expected_parameter: u8[>..] = [
        4, 'n', 'a', 'm', 'e', 2, 9, '\'', 'O', '\\', '\'', 'N', 'e', 'i', 'l', '\'',
    ];
    var expected_custom_setting: u8[>..] = [
        12, 'c', 'u', 's', 't', 'o', 'm', '_', 'l', 'a', 'b', 'e', 'l', 2,
        9, '\'', 'O', '\\', '\'', 'N', 'e', 'i', 'l', '\'',
    ];
    assert(find(request_with_options, expected_setting) >= 0);
    assert(find(request_with_options, expected_parameter) >= 0);
    assert(find(request_with_options, expected_custom_setting) >= 0);
    let _, old_parameters_ok = Native::ClickHouseNativeQueryRequestWithOptions(
        "SELECT {name:String}", 54458, settings, parameters,
    );
    assert(!old_parameters_ok);
    var legacy_settings: Native::ClickHouseNativeSetting[>..] = [
        Native::ClickHouseNativeSetting { key: "max_execution_time", value: "60", important: true, custom: false },
        Native::ClickHouseNativeSetting { key: "readonly", value: "true", important: true, custom: false },
    ];
    var no_parameters: Native::ClickHouseNativeParameter[>..] = [];
    let legacy_request, legacy_request_ok = Native::ClickHouseNativeQueryRequestWithOptions(
        "SELECT 1", 54429, legacy_settings, no_parameters,
    );
    assert(legacy_request_ok);
    var expected_legacy_settings: u8[>..] = [
        18, 'm', 'a', 'x', '_', 'e', 'x', 'e', 'c', 'u', 't', 'i', 'o', 'n', '_', 't', 'i', 'm', 'e', 60,
        8, 'r', 'e', 'a', 'd', 'o', 'n', 'l', 'y', 1,
    ];
    assert(find(legacy_request, expected_legacy_settings) >= 0);

    var no_settings: Native::ClickHouseNativeSetting[>..] = [];
    var typed_parameters: Native::ClickHouseNativeParameter[>..] = [
        Native::ClickHouseNativeParameterInt64("signed", -42),
        Native::ClickHouseNativeParameterUInt64("unsigned", 18446744073709551615),
        Native::ClickHouseNativeParameterBool("enabled", true),
        Native::ClickHouseNativeParameterFloat64("ratio", -12.5),
    ];
    let typed_request, typed_request_ok = Native::ClickHouseNativeQueryRequestWithOptions(
        "SELECT {signed:Int64}, {unsigned:UInt64}, {enabled:Bool}, {ratio:Float64}",
        54460, no_settings, typed_parameters,
    );
    assert(typed_request_ok);
    var expected_signed_parameter:   u8[9]  = [6, 's', 'i', 'g', 'n', 'e', 'd', 2, 5];
    var expected_signed_value:       u8[5]  = ['\'', '-', '4', '2', '\''];
    var expected_unsigned_parameter: u8[11] = [8, 'u', 'n', 's', 'i', 'g', 'n', 'e', 'd', 2, 22];
    var expected_unsigned_value: u8[22] = [
        '\'', '1', '8', '4', '4', '6', '7', '4', '4', '0', '7', '3', '7', '0', '9', '5', '5', '1', '6', '1', '5', '\'',
    ];
    var expected_enabled_parameter: u8[10] = [7, 'e', 'n', 'a', 'b', 'l', 'e', 'd', 2, 3];
    var expected_enabled_value:     u8[3]  = ['\'', '1', '\''];
    var expected_ratio_parameter:   u8[8]  = [5, 'r', 'a', 't', 'i', 'o', 2, 7];
    var expected_ratio_value:       u8[7]  = ['\'', '-', '1', '2', '.', '5', '\''];
    assert(find(typed_request, expected_signed_parameter) >= 0);
    assert(find(typed_request, expected_signed_value) >= 0);
    assert(find(typed_request, expected_unsigned_parameter) >= 0);
    assert(find(typed_request, expected_unsigned_value) >= 0);
    assert(find(typed_request, expected_enabled_parameter) >= 0);
    assert(find(typed_request, expected_enabled_value) >= 0);
    assert(find(typed_request, expected_ratio_parameter) >= 0);
    assert(find(typed_request, expected_ratio_value) >= 0);

    var narrow_integer_parameters: Native::ClickHouseNativeParameter[>..] = [
        Native::ClickHouseNativeParameterInt8("i8", -128),
        Native::ClickHouseNativeParameterUInt8("u8", 255),
        Native::ClickHouseNativeParameterInt16("i16", -32768),
        Native::ClickHouseNativeParameterUInt16("u16", 65535),
        Native::ClickHouseNativeParameterInt32("i32", -2147483648),
        Native::ClickHouseNativeParameterUInt32("u32", 4294967295),
    ];
    let narrow_integer_request, narrow_integer_ok = Native::ClickHouseNativeQueryRequestWithOptions(
        "SELECT {i8:Int8}, {u8:UInt8}, {i16:Int16}, {u16:UInt16}, {i32:Int32}, {u32:UInt32}",
        54460, no_settings, narrow_integer_parameters,
    );
    assert(narrow_integer_ok);
    let i8_text, i8_ok = Native::clickhouse_native_parameter_text(narrow_integer_parameters[0]);
    let u8_text, u8_ok = Native::clickhouse_native_parameter_text(narrow_integer_parameters[1]);
    let i16_text, i16_ok = Native::clickhouse_native_parameter_text(narrow_integer_parameters[2]);
    let u16_text, u16_ok = Native::clickhouse_native_parameter_text(narrow_integer_parameters[3]);
    let i32_text, i32_ok = Native::clickhouse_native_parameter_text(narrow_integer_parameters[4]);
    let u32_text, u32_ok = Native::clickhouse_native_parameter_text(narrow_integer_parameters[5]);
    assert(i8_ok && i8_text == "-128");
    assert(u8_ok && u8_text == "255");
    assert(i16_ok && i16_text == "-32768");
    assert(u16_ok && u16_text == "65535");
    assert(i32_ok && i32_text == "-2147483648");
    assert(u32_ok && u32_text == "4294967295");
    assert(find(narrow_integer_request, "-2147483648") >= 0);
    assert(find(narrow_integer_request, "4294967295") >= 0);

    var int32_array_values:  i32[>..] = [-2147483648, 0, 2147483647];
    var uint32_array_values: u32[>..] = [0, 4294967295];
    let int32_array_parameter = Native::ClickHouseNativeParameterInt32Array("signed_values", int32_array_values);
    let uint32_array_parameter = Native::ClickHouseNativeParameterUInt32Array("unsigned_values", uint32_array_values);
    let int32_array_text, int32_array_ok = Native::clickhouse_native_parameter_text(int32_array_parameter);
    let uint32_array_text, uint32_array_ok = Native::clickhouse_native_parameter_text(uint32_array_parameter);
    assert(int32_array_ok && int32_array_text == "[-2147483648, 0, 2147483647]");
    assert(uint32_array_ok && uint32_array_text == "[0, 4294967295]");
    var integer_array_parameters: Native::ClickHouseNativeParameter[>..] = [
        int32_array_parameter,
        uint32_array_parameter,
    ];
    let integer_array_request, integer_array_request_ok = Native::ClickHouseNativeQueryRequestWithOptions(
        "SELECT {signed_values:Array(Int32)}, {unsigned_values:Array(UInt32)}",
        54460, no_settings, integer_array_parameters,
    );
    assert(integer_array_request_ok);
    assert(find(integer_array_request, "[-2147483648, 0, 2147483647]") >= 0);
    assert(find(integer_array_request, "[0, 4294967295]") >= 0);

    var int8_array_values:   i8[>..]  = [-128, 0, 127];
    var uint8_array_values:  u8[>..]  = [0, 255];
    var int16_array_values:  i16[>..] = [-32768, 0, 32767];
    var uint16_array_values: u16[>..] = [0, 65535];
    let int8_array_parameter = Native::ClickHouseNativeParameterInt8Array("signed8", int8_array_values);
    let uint8_array_parameter = Native::ClickHouseNativeParameterUInt8Array("unsigned8", uint8_array_values);
    let int16_array_parameter = Native::ClickHouseNativeParameterInt16Array("signed16", int16_array_values);
    let uint16_array_parameter = Native::ClickHouseNativeParameterUInt16Array("unsigned16", uint16_array_values);
    let int8_array_text, int8_array_ok = Native::clickhouse_native_parameter_text(int8_array_parameter);
    let uint8_array_text, uint8_array_ok = Native::clickhouse_native_parameter_text(uint8_array_parameter);
    let int16_array_text, int16_array_ok = Native::clickhouse_native_parameter_text(int16_array_parameter);
    let uint16_array_text, uint16_array_ok = Native::clickhouse_native_parameter_text(uint16_array_parameter);
    assert(int8_array_ok && int8_array_text == "[-128, 0, 127]");
    assert(uint8_array_ok && uint8_array_text == "[0, 255]");
    assert(int16_array_ok && int16_array_text == "[-32768, 0, 32767]");
    assert(uint16_array_ok && uint16_array_text == "[0, 65535]");
    var small_integer_array_parameters: Native::ClickHouseNativeParameter[>..] = [
        int8_array_parameter,
        uint8_array_parameter,
        int16_array_parameter,
        uint16_array_parameter,
    ];
    let small_integer_array_request, small_integer_array_request_ok = Native::ClickHouseNativeQueryRequestWithOptions(
        "SELECT {signed8:Array(Int8)}, {unsigned8:Array(UInt8)}, {signed16:Array(Int16)}, {unsigned16:Array(UInt16)}",
        54460, no_settings, small_integer_array_parameters,
    );
    assert(small_integer_array_request_ok);
    assert(find(small_integer_array_request, "[-128, 0, 127]") >= 0);
    assert(find(small_integer_array_request, "[0, 255]") >= 0);
    assert(find(small_integer_array_request, "[-32768, 0, 32767]") >= 0);
    assert(find(small_integer_array_request, "[0, 65535]") >= 0);

    let datetime_parameter = Native::ClickHouseNativeParameterDateTimeUTC("second", 0, 987654321, 0);
    let datetime_text, datetime_ok = Native::clickhouse_native_parameter_text(datetime_parameter);
    assert(datetime_ok && datetime_text == "1970-01-01 00:00:00");
    let datetime3_parameter = Native::ClickHouseNativeParameterDateTimeUTC("millis", 0, 123456789, 3);
    let datetime3_text, datetime3_ok = Native::clickhouse_native_parameter_text(datetime3_parameter);
    assert(datetime3_ok && datetime3_text == "1970-01-01 00:00:00.123");
    let datetime6_parameter = Native::ClickHouseNativeParameterDateTimeUTC("micros", 0, 123456789, 6);
    let datetime6_text, datetime6_ok = Native::clickhouse_native_parameter_text(datetime6_parameter);
    assert(datetime6_ok && datetime6_text == "1970-01-01 00:00:00.123456");
    let datetime9_parameter = Native::ClickHouseNativeParameterDateTimeUTC("nanos", 0, 123456789, 9);
    let datetime9_text, datetime9_ok = Native::clickhouse_native_parameter_text(datetime9_parameter);
    assert(datetime9_ok && datetime9_text == "1970-01-01 00:00:00.123456789");
    let negative_datetime_parameter = Native::ClickHouseNativeParameterDateTimeUTC("before_epoch", -1, 500000000, 6);
    let negative_datetime_text, negative_datetime_ok = Native::clickhouse_native_parameter_text(negative_datetime_parameter);
    assert(negative_datetime_ok && negative_datetime_text == "1969-12-31 23:59:59.500000");
    var datetime_array_values: Native::ClickHouseNativeDateTimeValue[>..] = [];
    datetime_array_values.push(Native::ClickHouseNativeDateTimeValue { unix_seconds: 0, nanoseconds: 123456789, scale: 3 });
    datetime_array_values.push(Native::ClickHouseNativeDateTimeValue { unix_seconds: -1, nanoseconds: 500000000, scale: 3 });
    let datetime_array_parameter = Native::ClickHouseNativeParameterDateTimeUTCArray("timestamps", datetime_array_values);
    let datetime_array_text, datetime_array_ok = Native::clickhouse_native_parameter_text(datetime_array_parameter);
    assert(datetime_array_ok && datetime_array_text == "['1970-01-01 00:00:00.123', '1969-12-31 23:59:59.500']");
    var mixed_scale_values: Native::ClickHouseNativeDateTimeValue[>..] = [];
    mixed_scale_values.push(Native::ClickHouseNativeDateTimeValue { unix_seconds: 0, nanoseconds: 1, scale: 3 });
    mixed_scale_values.push(Native::ClickHouseNativeDateTimeValue { unix_seconds: 0, nanoseconds: 1, scale: 6 });
    let mixed_scale_parameter = Native::ClickHouseNativeParameterDateTimeUTCArray("mixed", mixed_scale_values);
    let _, mixed_scale_ok = Native::clickhouse_native_parameter_text(mixed_scale_parameter);
    assert(!mixed_scale_ok);
    var datetime_parameters: Native::ClickHouseNativeParameter[>..] = [
        Native::ClickHouseNativeParameterDateTimeUTC("timestamp", 0, 123456789, 3),
        datetime_array_parameter,
    ];
    let datetime_request, datetime_request_ok = Native::ClickHouseNativeQueryRequestWithOptions(
        "SELECT {timestamp:DateTime64(3)}, {timestamps:Array(DateTime64(3))}", 54460, no_settings, datetime_parameters,
    );
    assert(datetime_request_ok && find(datetime_request, "1970-01-01 00:00:00.123") >= 0);
    assert(find(datetime_request, "'[\\'1970-01-01 00:00:00.123\\', \\'1969-12-31 23:59:59.500\\']'") >= 0);
    var datetime_map_parameters: Native::ClickHouseNativeParameter[>..] = [datetime_map_parameter];
    let datetime_map_request, datetime_map_request_ok = Native::ClickHouseNativeQueryRequestWithOptions(
        "SELECT {timestamps:Map(String,DateTime64(3))}", 54460, no_settings, datetime_map_parameters,
    );
    assert(datetime_map_request_ok && find(datetime_map_request, "SELECT {timestamps:Map(String,DateTime64(3))}") >= 0);
    assert(find(datetime_map_request, "toDateTime64(\\'1970-01-01 00:00:00.123\\', 3)") >= 0);
    let date_map_entries: Native::ClickHouseNativeMapEntry[3] = [
        Native::ClickHouseNativeMapEntry { key: "epoch", value: "1970-01-01" },
        Native::ClickHouseNativeMapEntry { key: "leap", value: "2024-02-29" },
        Native::ClickHouseNativeMapEntry { key: "maximum", value: "2149-06-06" },
    ];
    let date_map_parameter = Native::ClickHouseNativeParameterDateMap("dates", date_map_entries);
    let date_map_text, date_map_ok = Native::clickhouse_native_parameter_text(date_map_parameter);
    assert(date_map_ok && date_map_text == "map('epoch', toDate('1970-01-01'), 'leap', toDate('2024-02-29'), 'maximum', toDate('2149-06-06'))");
    let date32_map_entries: Native::ClickHouseNativeMapEntry[2] = [
        Native::ClickHouseNativeMapEntry { key: "minimum", value: "1900-01-01" },
        Native::ClickHouseNativeMapEntry { key: "maximum", value: "2299-12-31" },
    ];
    let date32_map_parameter = Native::ClickHouseNativeParameterDate32Map("dates32", date32_map_entries);
    let date32_map_text, date32_map_ok = Native::clickhouse_native_parameter_text(date32_map_parameter);
    assert(date32_map_ok && date32_map_text == "map('minimum', toDate32('1900-01-01'), 'maximum', toDate32('2299-12-31'))");
    let nullable_date32_map_entries: Native::ClickHouseNativeMapEntry[2] = [
        Native::ClickHouseNativeMapEntry { key: "date", value: "2024-02-29" },
        Native::ClickHouseNativeMapEntry { key: "missing", value: "", is_null: true },
    ];
    let nullable_date32_map_parameter = Native::ClickHouseNativeParameterDate32Map(
        "nullable_dates", nullable_date32_map_entries,
    );
    let nullable_date32_map_text, nullable_date32_map_ok = Native::clickhouse_native_parameter_text(nullable_date32_map_parameter);
    assert(nullable_date32_map_ok && nullable_date32_map_text == "map('date', toDate32('2024-02-29'), 'missing', NULL)");
    let invalid_date_entries: Native::ClickHouseNativeMapEntry[1] = [
        Native::ClickHouseNativeMapEntry { key: "invalid", value: "2023-02-29" },
    ];
    let invalid_date_map = Native::ClickHouseNativeParameterDateMap("invalid", invalid_date_entries);
    let _, invalid_date_map_ok = Native::clickhouse_native_parameter_text(invalid_date_map);
    assert(!invalid_date_map_ok);
    let out_of_range_date_entries: Native::ClickHouseNativeMapEntry[1] = [
        Native::ClickHouseNativeMapEntry { key: "invalid", value: "2149-06-07" },
    ];
    let out_of_range_date_map = Native::ClickHouseNativeParameterDateMap("invalid", out_of_range_date_entries);
    let _, out_of_range_date_map_ok = Native::clickhouse_native_parameter_text(out_of_range_date_map);
    assert(!out_of_range_date_map_ok);
    let out_of_range_date32_entries: Native::ClickHouseNativeMapEntry[1] = [
        Native::ClickHouseNativeMapEntry { key: "invalid", value: "1899-12-31" },
    ];
    let out_of_range_date32_map = Native::ClickHouseNativeParameterDate32Map("invalid", out_of_range_date32_entries);
    let _, out_of_range_date32_map_ok = Native::clickhouse_native_parameter_text(out_of_range_date32_map);
    assert(!out_of_range_date32_map_ok);
    var date_map_parameters: Native::ClickHouseNativeParameter[>..] = [
        date_map_parameter, date32_map_parameter, nullable_date32_map_parameter,
    ];
    let date_map_request, date_map_request_ok = Native::ClickHouseNativeQueryRequestWithOptions(
        "SELECT {dates:Map(String,Date)}, {dates32:Map(String,Date32)}, {nullable_dates:Map(String,Nullable(Date32))}",
        54460, no_settings, date_map_parameters,
    );
    assert(date_map_request_ok);
    assert(find(date_map_request, "SELECT {dates:Map(String,Date)}, {dates32:Map(String,Date32)}, {nullable_dates:Map(String,Nullable(Date32))}") >= 0);
    assert(find(date_map_request, "toDate(\\'1970-01-01\\')") >= 0);
    assert(find(date_map_request, "toDate32(\\'1900-01-01\\')") >= 0);
    assert(find(date_map_request, "'map(\\'date\\', toDate32(\\'2024-02-29\\'), \\'missing\\', NULL)'") >= 0);
    var signed_array_values: i64[>..] = [-42, 0, 31];
    let signed_array_parameter = Native::ClickHouseNativeParameterInt64Array("signed_array", signed_array_values);
    let signed_array_text, signed_array_ok = Native::clickhouse_native_parameter_text(signed_array_parameter);
    assert(signed_array_ok && signed_array_text == "[-42, 0, 31]");
    var unsigned_array_values: u64[>..] = [0, 18446744073709551615];
    let unsigned_array_parameter = Native::ClickHouseNativeParameterUInt64Array("unsigned_array", unsigned_array_values);
    let unsigned_array_text, unsigned_array_ok = Native::clickhouse_native_parameter_text(unsigned_array_parameter);
    assert(unsigned_array_ok && unsigned_array_text == "[0, 18446744073709551615]");
    var empty_signed_array: i64[>..] = [];
    let empty_array_parameter = Native::ClickHouseNativeParameterInt64Array("empty_array", empty_signed_array);
    let empty_array_text, empty_array_ok = Native::clickhouse_native_parameter_text(empty_array_parameter);
    assert(empty_array_ok && empty_array_text == "[]");
    var bool_array_values: bool[>..] = [true, false, true];
    let bool_array_parameter = Native::ClickHouseNativeParameterBoolArray("bool_array", bool_array_values);
    let bool_array_text, bool_array_ok = Native::clickhouse_native_parameter_text(bool_array_parameter);
    assert(bool_array_ok && bool_array_text == "[1, 0, 1]");
    var float_array_values: f64[>..] = [1.5, -2.25, 0.0, 1.0, 1e5, 1e6, 1e-4, 1e-5];
    let float_array_parameter = Native::ClickHouseNativeParameterFloat64Array("float_array", float_array_values);
    let float_array_text, float_array_ok = Native::clickhouse_native_parameter_text(float_array_parameter);
    assert(float_array_ok && float_array_text == "[1.5, -2.25, 0, 1, 100000, 1e+06, 0.0001, 1e-05]");
    var string_array_values: const u8[:][>..] = ["alpha", "O'Neil", "C:\\temp"];
    let string_array_parameter = Native::ClickHouseNativeParameterStringArray("string_array", string_array_values);
    let string_array_text, string_array_ok = Native::clickhouse_native_parameter_text(string_array_parameter);
    assert(string_array_ok && string_array_text == "['alpha', 'O\\'Neil', 'C:\\\\temp']");
    var empty_string_array: const u8[:][>..] = [];
    let empty_string_array_parameter = Native::ClickHouseNativeParameterStringArray("empty_string_array", empty_string_array);
    let empty_string_array_text, empty_string_array_ok = Native::clickhouse_native_parameter_text(empty_string_array_parameter);
    assert(empty_string_array_ok && empty_string_array_text == "[]");
    var map_entries: Native::ClickHouseNativeMapEntry[>..] = [];
    map_entries.push(Native::ClickHouseNativeMapEntry { key: "first", value: "one" });
    map_entries.push(Native::ClickHouseNativeMapEntry { key: "O'Neil", value: "C:\\temp" });
    let map_parameter = Native::ClickHouseNativeParameterStringMap("mapping", map_entries);
    let map_text, map_ok = Native::clickhouse_native_parameter_text(map_parameter);
    assert(map_ok && map_text == "map('first', 'one', 'O\\'Neil', 'C:\\\\temp')");
    var uuid_map_entries: Native::ClickHouseNativeUUIDMapEntry[>..] = [
        Native::ClickHouseNativeUUIDMapEntry {
            key: "first", value: "\x00\x01\x02\x03\x04\x05\x06\x07\x08\x09\x0A\x0B\x0C\x0D\x0E\x0F",
        },
        Native::ClickHouseNativeUUIDMapEntry { key: "missing", value: "", is_null: true },
    ];
    let uuid_map_parameter = Native::ClickHouseNativeParameterUUIDMap("uuid_mapping", uuid_map_entries);
    let uuid_map_text, uuid_map_ok = Native::clickhouse_native_parameter_text(uuid_map_parameter);
    assert(uuid_map_ok && uuid_map_text == "map('first', toUUID('00010203-0405-0607-0809-0a0b0c0d0e0f'), 'missing', NULL)");
    var invalid_uuid_map_entries: Native::ClickHouseNativeUUIDMapEntry[>..] = [
        Native::ClickHouseNativeUUIDMapEntry { key: "invalid", value: "short" },
    ];
    let _, invalid_uuid_map_ok = Native::clickhouse_native_parameter_text(
        Native::ClickHouseNativeParameterUUIDMap("invalid", invalid_uuid_map_entries),
    );
    assert(!invalid_uuid_map_ok);
    var nullable_string_map_entries: Native::ClickHouseNativeMapEntry[>..] = [];
    nullable_string_map_entries.push(Native::ClickHouseNativeMapEntry {
        key: "missing", is_null: true, value: "",
    });
    nullable_string_map_entries.push(Native::ClickHouseNativeMapEntry {
        key: "O'Neil", is_null: false, value: "C:\\temp",
    });
    let nullable_string_map_parameter = Native::ClickHouseNativeParameterNullableStringMap(
        "mapping", nullable_string_map_entries,
    );
    let nullable_string_map_text, nullable_string_map_ok =
        Native::clickhouse_native_parameter_text(nullable_string_map_parameter);
    assert(nullable_string_map_ok && nullable_string_map_text == "map('missing', NULL, 'O\\'Neil', 'C:\\\\temp')");
    assert_nullable_map(Native::ClickHouseNativeParameterStringMap("mapping", nullable_string_map_entries[..1]));
    var nullable_int64_map_entries: Native::ClickHouseNativeInt64MapEntry[>..] = [
        Native::ClickHouseNativeInt64MapEntry { key: "missing", value: 0, is_null: true },
    ];
    assert_nullable_map(Native::ClickHouseNativeParameterInt64Map("mapping", nullable_int64_map_entries));
    var nullable_uint64_map_entries: Native::ClickHouseNativeUInt64MapEntry[>..] = [
        Native::ClickHouseNativeUInt64MapEntry { key: "missing", value: 0, is_null: true },
    ];
    assert_nullable_map(Native::ClickHouseNativeParameterUInt64Map("mapping", nullable_uint64_map_entries));
    var nullable_bool_map_entries: Native::ClickHouseNativeBoolMapEntry[>..] = [
        Native::ClickHouseNativeBoolMapEntry { key: "missing", value: false, is_null: true },
    ];
    assert_nullable_map(Native::ClickHouseNativeParameterBoolMap("mapping", nullable_bool_map_entries));
    var nullable_float64_map_entries: Native::ClickHouseNativeFloat64MapEntry[>..] = [
        Native::ClickHouseNativeFloat64MapEntry { key: "missing", value: 0.0, is_null: true },
    ];
    assert_nullable_map(Native::ClickHouseNativeParameterFloat64Map("mapping", nullable_float64_map_entries));
    var nullable_float32_map_entries: Native::ClickHouseNativeFloat32MapEntry[>..] = [
        Native::ClickHouseNativeFloat32MapEntry { key: "missing", value: 0.0, is_null: true },
    ];
    assert_nullable_map(Native::ClickHouseNativeParameterFloat32Map("mapping", nullable_float32_map_entries));
    var nullable_int32_map_entries: Native::ClickHouseNativeInt32MapEntry[>..] = [
        Native::ClickHouseNativeInt32MapEntry { key: "missing", value: 0, is_null: true },
    ];
    assert_nullable_map(Native::ClickHouseNativeParameterInt32Map("mapping", nullable_int32_map_entries));
    var nullable_uint32_map_entries: Native::ClickHouseNativeUInt32MapEntry[>..] = [
        Native::ClickHouseNativeUInt32MapEntry { key: "missing", value: 0, is_null: true },
    ];
    assert_nullable_map(Native::ClickHouseNativeParameterUInt32Map("mapping", nullable_uint32_map_entries));
    var nullable_int8_map_entries: Native::ClickHouseNativeInt8MapEntry[>..] = [
        Native::ClickHouseNativeInt8MapEntry { key: "missing", value: 0, is_null: true },
    ];
    assert_nullable_map(Native::ClickHouseNativeParameterInt8Map("mapping", nullable_int8_map_entries));
    var nullable_uint8_map_entries: Native::ClickHouseNativeUInt8MapEntry[>..] = [
        Native::ClickHouseNativeUInt8MapEntry { key: "missing", value: 0, is_null: true },
    ];
    assert_nullable_map(Native::ClickHouseNativeParameterUInt8Map("mapping", nullable_uint8_map_entries));
    var nullable_int16_map_entries: Native::ClickHouseNativeInt16MapEntry[>..] = [
        Native::ClickHouseNativeInt16MapEntry { key: "missing", value: 0, is_null: true },
    ];
    assert_nullable_map(Native::ClickHouseNativeParameterInt16Map("mapping", nullable_int16_map_entries));
    var nullable_uint16_map_entries: Native::ClickHouseNativeUInt16MapEntry[>..] = [
        Native::ClickHouseNativeUInt16MapEntry { key: "missing", value: 0, is_null: true },
    ];
    assert_nullable_map(Native::ClickHouseNativeParameterUInt16Map("mapping", nullable_uint16_map_entries));
    var nullable_datetime_map_entries: Native::ClickHouseNativeDateTimeMapEntry[>..] = [
        Native::ClickHouseNativeDateTimeMapEntry {
            key: "missing", unix_seconds: 0, nanoseconds: 1000000000, is_null: true,
        },
    ];
    assert_nullable_map(Native::ClickHouseNativeParameterDateTimeUTCMap("mapping", nullable_datetime_map_entries, 9));
    var nullable_decimal_map_entries: Native::ClickHouseNativeDecimalMapEntry[>..] = [
        Native::ClickHouseNativeDecimalMapEntry { key: "missing", value: "invalid", is_null: true },
    ];
    assert_nullable_map(Native::ClickHouseNativeParameterDecimalMap("mapping", nullable_decimal_map_entries));
    var nullable_int64_map_parameters: Native::ClickHouseNativeParameter[>..] = [
        Native::ClickHouseNativeParameterInt64Map("mapping", nullable_int64_map_entries),
    ];
    let nullable_int64_map_request, nullable_int64_map_request_ok =
        Native::ClickHouseNativeQueryRequestWithOptions(
            "SELECT {mapping:Map(String,Nullable(Int64))}", 54460, no_settings, nullable_int64_map_parameters,
        );
    assert(nullable_int64_map_request_ok && find(nullable_int64_map_request, "'map(\\'missing\\', NULL)'") >= 0);
    var empty_map_entries: Native::ClickHouseNativeMapEntry[>..] = [];
    let empty_map_parameter = Native::ClickHouseNativeParameterStringMap("empty_map", empty_map_entries);
    let empty_map_text, empty_map_ok = Native::clickhouse_native_parameter_text(empty_map_parameter);
    assert(empty_map_ok && empty_map_text == "map()");
    var int64_map_entries: Native::ClickHouseNativeInt64MapEntry[>..] = [];
    int64_map_entries.push(Native::ClickHouseNativeInt64MapEntry { key: "negative", value: -1 });
    int64_map_entries.push(Native::ClickHouseNativeInt64MapEntry { key: "max", value: 9223372036854775807 });
    let int64_map_parameter = Native::ClickHouseNativeParameterInt64Map("mapping", int64_map_entries);
    let int64_map_text, int64_map_ok = Native::clickhouse_native_parameter_text(int64_map_parameter);
    assert(int64_map_ok && int64_map_text == "map('negative', -1, 'max', 9223372036854775807)");
    var empty_int64_map_entries: Native::ClickHouseNativeInt64MapEntry[>..] = [];
    let empty_int64_map_parameter = Native::ClickHouseNativeParameterInt64Map("empty_map", empty_int64_map_entries);
    let empty_int64_map_text, empty_int64_map_ok = Native::clickhouse_native_parameter_text(empty_int64_map_parameter);
    assert(empty_int64_map_ok && empty_int64_map_text == "map()");
    var uint64_map_entries: Native::ClickHouseNativeUInt64MapEntry[>..] = [];
    uint64_map_entries.push(Native::ClickHouseNativeUInt64MapEntry { key: "zero", value: 0 });
    uint64_map_entries.push(Native::ClickHouseNativeUInt64MapEntry { key: "max", value: 18446744073709551615 });
    let uint64_map_parameter = Native::ClickHouseNativeParameterUInt64Map("mapping", uint64_map_entries);
    let uint64_map_text, uint64_map_ok = Native::clickhouse_native_parameter_text(uint64_map_parameter);
    assert(uint64_map_ok && uint64_map_text == "map('zero', 0, 'max', 18446744073709551615)");
    var empty_uint64_map_entries: Native::ClickHouseNativeUInt64MapEntry[>..] = [];
    let empty_uint64_map_parameter = Native::ClickHouseNativeParameterUInt64Map("empty_map", empty_uint64_map_entries);
    let empty_uint64_map_text, empty_uint64_map_ok = Native::clickhouse_native_parameter_text(empty_uint64_map_parameter);
    assert(empty_uint64_map_ok && empty_uint64_map_text == "map()");
    var bool_map_entries: Native::ClickHouseNativeBoolMapEntry[>..] = [];
    bool_map_entries.push(Native::ClickHouseNativeBoolMapEntry { key: "enabled", value: true });
    bool_map_entries.push(Native::ClickHouseNativeBoolMapEntry { key: "disabled", value: false });
    let bool_map_parameter = Native::ClickHouseNativeParameterBoolMap("mapping", bool_map_entries);
    let bool_map_text, bool_map_ok = Native::clickhouse_native_parameter_text(bool_map_parameter);
    assert(bool_map_ok && bool_map_text == "map('enabled', 1, 'disabled', 0)");
    var empty_bool_map_entries: Native::ClickHouseNativeBoolMapEntry[>..] = [];
    let empty_bool_map_parameter = Native::ClickHouseNativeParameterBoolMap("empty_map", empty_bool_map_entries);
    let empty_bool_map_text, empty_bool_map_ok = Native::clickhouse_native_parameter_text(empty_bool_map_parameter);
    assert(empty_bool_map_ok && empty_bool_map_text == "map()");
    var float64_map_entries: Native::ClickHouseNativeFloat64MapEntry[>..] = [];
    float64_map_entries.push(Native::ClickHouseNativeFloat64MapEntry { key: "fraction", value: -0.5 });
    float64_map_entries.push(Native::ClickHouseNativeFloat64MapEntry { key: "large", value: 1e6 });
    let float64_map_parameter = Native::ClickHouseNativeParameterFloat64Map("mapping", float64_map_entries);
    let float64_map_text, float64_map_ok = Native::clickhouse_native_parameter_text(float64_map_parameter);
    assert(float64_map_ok && float64_map_text == "map('fraction', -0.5, 'large', 1e+06)");
    var empty_float64_map_entries: Native::ClickHouseNativeFloat64MapEntry[>..] = [];
    let empty_float64_map_parameter = Native::ClickHouseNativeParameterFloat64Map("empty_map", empty_float64_map_entries);
    let empty_float64_map_text, empty_float64_map_ok = Native::clickhouse_native_parameter_text(empty_float64_map_parameter);
    assert(empty_float64_map_ok && empty_float64_map_text == "map()");
    var simple_string_array: const u8[:][>..] = ["alpha", "beta"];
    var string_array_parameters: Native::ClickHouseNativeParameter[>..] = [
        Native::ClickHouseNativeParameterStringArray("labels", simple_string_array),
        Native::ClickHouseNativeParameterStringMap("mapping", map_entries[..1]),
    ];
    let string_array_request, string_array_request_ok = Native::ClickHouseNativeQueryRequestWithOptions(
        "SELECT {labels:Array(String)}, {mapping:Map(String,String)}", 54460, no_settings, string_array_parameters,
    );
    assert(string_array_request_ok && find(string_array_request, "'[\\'alpha\\', \\'beta\\']'") >= 0);
    assert(find(string_array_request, "'map(\\'first\\', \\'one\\')'") >= 0);
    var first_map_array: u64[>..] = [0, 18446744073709551615];
    var empty_map_array: u64[>..] = [];
    var uint64_array_map_entries: Native::ClickHouseNativeU64ArrayEntry[>..] = [
        Native::ClickHouseNativeU64ArrayEntry { key: "ids", value: first_map_array },
        Native::ClickHouseNativeU64ArrayEntry { key: "empty", value: empty_map_array },
    ];
    let uint64_array_map_parameter = Native::ClickHouseNativeParameterUInt64ArrayMap(
        "mapping", uint64_array_map_entries,
    );
    let uint64_array_map_text, uint64_array_map_ok =
        Native::clickhouse_native_parameter_text(uint64_array_map_parameter);
    assert(uint64_array_map_ok && uint64_array_map_text == "map('ids', [0, 18446744073709551615], 'empty', [])");
    var uint64_array_map_parameters: Native::ClickHouseNativeParameter[>..] = [
        uint64_array_map_parameter,
    ];
    let uint64_array_map_request, uint64_array_map_request_ok = Native::ClickHouseNativeQueryRequestWithOptions(
        "SELECT {mapping:Map(String,Array(UInt64))}", 54460, no_settings, uint64_array_map_parameters,
    );
    assert(uint64_array_map_request_ok);
    assert(find(uint64_array_map_request, "'map(\\'ids\\', [0, 18446744073709551615], \\'empty\\', [])'") >= 0);
    var labels_map_array:       const u8[:][>..] = ["O'Neil", "last"];
    var empty_labels_map_array: const u8[:][>..] = [];
    var string_array_map_entries: Native::ClickHouseNativeStringArrayEntry[>..] = [
        Native::ClickHouseNativeStringArrayEntry { key: "labels", value: labels_map_array },
        Native::ClickHouseNativeStringArrayEntry { key: "empty", value: empty_labels_map_array },
    ];
    let string_array_map_parameter = Native::ClickHouseNativeParameterStringArrayMap(
        "mapping", string_array_map_entries,
    );
    let string_array_map_text, string_array_map_ok =
        Native::clickhouse_native_parameter_text(string_array_map_parameter);
    assert(string_array_map_ok && string_array_map_text == "map('labels', ['O\\'Neil', 'last'], 'empty', [])");
    var string_array_map_parameters: Native::ClickHouseNativeParameter[>..] = [
        string_array_map_parameter,
    ];
    let string_array_map_request, string_array_map_request_ok = Native::ClickHouseNativeQueryRequestWithOptions(
        "SELECT {mapping:Map(String,Array(String))}", 54460, no_settings, string_array_map_parameters,
    );
    assert(string_array_map_request_ok && find(string_array_map_request, "Map(String,Array(String))") >= 0);
    assert(find(string_array_map_request, "'map(\\'labels\\', [") >= 0);
    var nullable_string_map_parameters: Native::ClickHouseNativeParameter[>..] = [
        nullable_string_map_parameter,
    ];
    let nullable_string_map_request, nullable_string_map_request_ok = Native::ClickHouseNativeQueryRequestWithOptions(
        "SELECT {mapping:Map(String,Nullable(String))}", 54460, no_settings, nullable_string_map_parameters,
    );
    assert(nullable_string_map_request_ok && find(nullable_string_map_request, "SELECT {mapping:Map(String,Nullable(String))}") >= 0);
    assert(find(nullable_string_map_request, "'map(\\'missing\\', NULL,") >= 0);
    var int64_map_parameters: Native::ClickHouseNativeParameter[>..] = [
        Native::ClickHouseNativeParameterInt64Map("mapping", int64_map_entries),
    ];
    let int64_map_request, int64_map_request_ok = Native::ClickHouseNativeQueryRequestWithOptions(
        "SELECT {mapping:Map(String,Int64)}", 54460, no_settings, int64_map_parameters,
    );
    assert(int64_map_request_ok && find(int64_map_request, "SELECT {mapping:Map(String,Int64)}") >= 0);
    assert(find(int64_map_request, "'map(\\'negative\\', -1, \\'max\\', 9223372036854775807)'") >= 0);
    var uint64_map_parameters: Native::ClickHouseNativeParameter[>..] = [
        Native::ClickHouseNativeParameterUInt64Map("mapping", uint64_map_entries),
    ];
    let uint64_map_request, uint64_map_request_ok = Native::ClickHouseNativeQueryRequestWithOptions(
        "SELECT {mapping:Map(String,UInt64)}", 54460, no_settings, uint64_map_parameters,
    );
    assert(uint64_map_request_ok && find(uint64_map_request, "SELECT {mapping:Map(String,UInt64)}") >= 0);
    assert(find(uint64_map_request, "'map(\\'zero\\', 0, \\'max\\', 18446744073709551615)'") >= 0);
    var bool_map_parameters: Native::ClickHouseNativeParameter[>..] = [
        Native::ClickHouseNativeParameterBoolMap("mapping", bool_map_entries),
    ];
    let bool_map_request, bool_map_request_ok = Native::ClickHouseNativeQueryRequestWithOptions(
        "SELECT {mapping:Map(String,Bool)}", 54460, no_settings, bool_map_parameters,
    );
    assert(bool_map_request_ok && find(bool_map_request, "SELECT {mapping:Map(String,Bool)}") >= 0);
    assert(find(bool_map_request, "'map(\\'enabled\\', 1, \\'disabled\\', 0)'") >= 0);
    var float64_map_parameters: Native::ClickHouseNativeParameter[>..] = [
        Native::ClickHouseNativeParameterFloat64Map("mapping", float64_map_entries),
    ];
    let float64_map_request, float64_map_request_ok = Native::ClickHouseNativeQueryRequestWithOptions(
        "SELECT {mapping:Map(String,Float64)}", 54460, no_settings, float64_map_parameters,
    );
    assert(float64_map_request_ok && find(float64_map_request, "SELECT {mapping:Map(String,Float64)}") >= 0);
    assert(find(float64_map_request, "'map(\\'fraction\\', -0.5, \\'large\\', 1e+06)'") >= 0);
    var float32_map_parameters: Native::ClickHouseNativeParameter[>..] = [float32_map_parameter];
    let float32_map_request, float32_map_request_ok = Native::ClickHouseNativeQueryRequestWithOptions(
        "SELECT {mapping:Map(String,Float32)}", 54460, no_settings, float32_map_parameters,
    );
    assert(float32_map_request_ok && find(float32_map_request, "SELECT {mapping:Map(String,Float32)}") >= 0);
    assert(find(float32_map_request, "'map(\\'fraction\\', 0.1, \\'low_fixed\\', 0.0001, \\'high_fixed\\', 999999, \\'large\\', 1e+06, \\'tiny\\', 1e-05)'") >= 0);
    var float32_array_parameters: Native::ClickHouseNativeParameter[>..] = [float32_array_parameter];
    let float32_array_request, float32_array_request_ok = Native::ClickHouseNativeQueryRequestWithOptions(
        "SELECT {values:Array(Float32)}", 54460, no_settings, float32_array_parameters,
    );
    assert(float32_array_request_ok && find(float32_array_request, "SELECT {values:Array(Float32)}") >= 0);
    assert(find(float32_array_request, "'[0.1, 0.0001, 999999, 1e+06, 1e-05]'") >= 0);
    var float32_parameters: Native::ClickHouseNativeParameter[>..] = [float32_parameter];
    let float32_request, float32_request_ok = Native::ClickHouseNativeQueryRequestWithOptions(
        "SELECT {ratio:Float32}", 54460, no_settings, float32_parameters,
    );
    assert(float32_request_ok && find(float32_request, "SELECT {ratio:Float32}") >= 0);
    assert(find(float32_request, "'0.1'") >= 0);
    var int32_map_entries: Native::ClickHouseNativeInt32MapEntry[>..] = [];
    int32_map_entries.push(Native::ClickHouseNativeInt32MapEntry { key: "min", value: -2147483648 });
    int32_map_entries.push(Native::ClickHouseNativeInt32MapEntry { key: "max", value: 2147483647 });
    let int32_map_parameter = Native::ClickHouseNativeParameterInt32Map("mapping", int32_map_entries);
    let int32_map_text, int32_map_ok = Native::clickhouse_native_parameter_text(int32_map_parameter);
    assert(int32_map_ok && int32_map_text == "map('min', -2147483648, 'max', 2147483647)");
    var int32_map_parameters: Native::ClickHouseNativeParameter[>..] = [int32_map_parameter];
    let int32_map_request, int32_map_request_ok = Native::ClickHouseNativeQueryRequestWithOptions(
        "SELECT {mapping:Map(String,Int32)}", 54460, no_settings, int32_map_parameters,
    );
    assert(int32_map_request_ok && find(int32_map_request, "'map(\\'min\\', -2147483648, \\'max\\', 2147483647)'") >= 0);
    var uint32_map_entries: Native::ClickHouseNativeUInt32MapEntry[>..] = [];
    uint32_map_entries.push(Native::ClickHouseNativeUInt32MapEntry { key: "zero", value: 0 });
    uint32_map_entries.push(Native::ClickHouseNativeUInt32MapEntry { key: "max", value: 4294967295 });
    let uint32_map_parameter = Native::ClickHouseNativeParameterUInt32Map("mapping", uint32_map_entries);
    let uint32_map_text, uint32_map_ok = Native::clickhouse_native_parameter_text(uint32_map_parameter);
    assert(uint32_map_ok && uint32_map_text == "map('zero', 0, 'max', 4294967295)");
    var uint32_map_parameters: Native::ClickHouseNativeParameter[>..] = [uint32_map_parameter];
    let uint32_map_request, uint32_map_request_ok = Native::ClickHouseNativeQueryRequestWithOptions(
        "SELECT {mapping:Map(String,UInt32)}", 54460, no_settings, uint32_map_parameters,
    );
    assert(uint32_map_request_ok && find(uint32_map_request, "'map(\\'zero\\', 0, \\'max\\', 4294967295)'") >= 0);
    var int8_map_entries: Native::ClickHouseNativeInt8MapEntry[>..] = [];
    int8_map_entries.push(Native::ClickHouseNativeInt8MapEntry { key: "min", value: -128 });
    int8_map_entries.push(Native::ClickHouseNativeInt8MapEntry { key: "max", value: 127 });
    let int8_map_parameter = Native::ClickHouseNativeParameterInt8Map("i8", int8_map_entries);
    let int8_map_text, int8_map_ok = Native::clickhouse_native_parameter_text(int8_map_parameter);
    assert(int8_map_ok && int8_map_text == "map('min', -128, 'max', 127)");
    var uint8_map_entries: Native::ClickHouseNativeUInt8MapEntry[>..] = [];
    uint8_map_entries.push(Native::ClickHouseNativeUInt8MapEntry { key: "zero", value: 0 });
    uint8_map_entries.push(Native::ClickHouseNativeUInt8MapEntry { key: "max", value: 255 });
    let uint8_map_parameter = Native::ClickHouseNativeParameterUInt8Map("u8", uint8_map_entries);
    let uint8_map_text, uint8_map_ok = Native::clickhouse_native_parameter_text(uint8_map_parameter);
    assert(uint8_map_ok && uint8_map_text == "map('zero', 0, 'max', 255)");
    var int16_map_entries: Native::ClickHouseNativeInt16MapEntry[>..] = [];
    int16_map_entries.push(Native::ClickHouseNativeInt16MapEntry { key: "min", value: -32768 });
    int16_map_entries.push(Native::ClickHouseNativeInt16MapEntry { key: "max", value: 32767 });
    let int16_map_parameter = Native::ClickHouseNativeParameterInt16Map("i16", int16_map_entries);
    let int16_map_text, int16_map_ok = Native::clickhouse_native_parameter_text(int16_map_parameter);
    assert(int16_map_ok && int16_map_text == "map('min', -32768, 'max', 32767)");
    var uint16_map_entries: Native::ClickHouseNativeUInt16MapEntry[>..] = [];
    uint16_map_entries.push(Native::ClickHouseNativeUInt16MapEntry { key: "zero", value: 0 });
    uint16_map_entries.push(Native::ClickHouseNativeUInt16MapEntry { key: "max", value: 65535 });
    let uint16_map_parameter = Native::ClickHouseNativeParameterUInt16Map("u16", uint16_map_entries);
    let uint16_map_text, uint16_map_ok = Native::clickhouse_native_parameter_text(uint16_map_parameter);
    assert(uint16_map_ok && uint16_map_text == "map('zero', 0, 'max', 65535)");
    var narrow_map_parameters: Native::ClickHouseNativeParameter[>..] = [
        int8_map_parameter, uint8_map_parameter, int16_map_parameter, uint16_map_parameter,
    ];
    let narrow_map_request, narrow_map_request_ok = Native::ClickHouseNativeQueryRequestWithOptions(
        "SELECT {i8:Map(String,Int8)}, {u8:Map(String,UInt8)}, {i16:Map(String,Int16)}, {u16:Map(String,UInt16)}",
        54460, no_settings, narrow_map_parameters,
    );
    assert(narrow_map_request_ok);
    assert(find(narrow_map_request, "'map(\\'min\\', -128, \\'max\\', 127)'") >= 0);
    assert(find(narrow_map_request, "'map(\\'zero\\', 0, \\'max\\', 255)'") >= 0);
    assert(find(narrow_map_request, "'map(\\'min\\', -32768, \\'max\\', 32767)'") >= 0);
    assert(find(narrow_map_request, "'map(\\'zero\\', 0, \\'max\\', 65535)'") >= 0);
    let float_zero_parameter = Native::ClickHouseNativeParameterFloat64("float_zero", 0.0);
    let float_zero_text, float_zero_ok = Native::clickhouse_native_parameter_text(float_zero_parameter);
    assert(float_zero_ok && float_zero_text == "0");
    let float_exponent_parameter = Native::ClickHouseNativeParameterFloat64("float_exponent", 1e6);
    let float_exponent_text, float_exponent_ok = Native::clickhouse_native_parameter_text(float_exponent_parameter);
    assert(float_exponent_ok && float_exponent_text == "1e+06");
    let float_large_parameter = Native::ClickHouseNativeParameterFloat64("float_large", 1.7e308);
    let float_large_text, float_large_ok = Native::clickhouse_native_parameter_text(float_large_parameter);
    assert(float_large_ok && float_large_text == "1.7e+308");
    let invalid_scale_parameter = Native::ClickHouseNativeParameterDateTimeUTC("invalid_scale", 0, 0, 2);
    let _, invalid_scale_ok = Native::clickhouse_native_parameter_text(invalid_scale_parameter);
    assert(!invalid_scale_ok);
    let invalid_fraction_parameter = Native::ClickHouseNativeParameterDateTimeUTC("invalid_fraction", 0, 1000000000, 9);
    let _, invalid_fraction_ok = Native::clickhouse_native_parameter_text(invalid_fraction_parameter);
    assert(!invalid_fraction_ok);
    print("Gotro Goose ClickHouse native protocol tests: ok");
}
