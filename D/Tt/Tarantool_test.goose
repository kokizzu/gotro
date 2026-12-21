import std;
import A from "../../A";
import B from "../../B";
import F from "../../F";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import http.socket;
import I from "../../I";
import json;
import S from "../../S";
import Tt from "../Tt";
import X from "../../X";

fn main() {
    assert(!Tt::TarantoolShouldDisconnect(http::Error { call: "", code: 0 }));
    assert(Tt::TarantoolShouldDisconnect(http::Error { call: "Tarantool response prefix", code: 1 }));
    assert(!Tt::TarantoolShouldDisconnect(http::Error { call: "Tarantool server", code: 32770 }));
    assert(Tt::TarantoolShouldDisconnect(http::Error { call: "Tarantool server", code: 16385 }));

    let ping = Tt::TarantoolPingFrame(2);
    assert(ping == "\xCE\x00\x00\x00\x0A\x82\x00\x40\x01\xCE\x00\x00\x00\x02\x80");

    var signed_max_key:   u8[>..] = [];
    var signed_min_key:   u8[>..] = [];
    var unsigned_max_key: u8[>..] = [];
    Tt::TarantoolKeyInt64(9223372036854775807, signed_max_key);
    Tt::TarantoolKeyInt64(-9223372036854775808, signed_min_key);
    Tt::TarantoolKeyUInt64(18446744073709551615, unsigned_max_key);
    assert(signed_max_key == "\x91\xCF\x7F\xFF\xFF\xFF\xFF\xFF\xFF\xFF");
    assert(signed_min_key == "\x91\xD3\x80\x00\x00\x00\x00\x00\x00\x00");
    assert(unsigned_max_key == "\x91\xCF\xFF\xFF\xFF\xFF\xFF\xFF\xFF\xFF");
    let _, signed_select_ok = Tt::TarantoolSelectBody(
        Tt::TarantoolSpaceID(1), Tt::TarantoolIndexID(0), 0, 10, 0, signed_min_key,
    );
    let _, unsigned_select_ok = Tt::TarantoolSelectBody(
        Tt::TarantoolSpaceID(1), Tt::TarantoolIndexID(0), 0, 10, 0, unsigned_max_key,
    );
    assert(signed_select_ok && unsigned_select_ok);
    Tt::TarantoolKeyInt64(1, signed_max_key);
    assert(signed_max_key == "\x91\x01");

    let sql_body = Tt::TarantoolSQLBody("SELECT 1");
    assert(sql_body == "\x82\x40\xA8SELECT 1\x41\x90");
    let bound_body = Tt::TarantoolSQLBodyWithBinds("SELECT ?", "\x91\x07");
    assert(bound_body == "\x82\x40\xA8SELECT ?\x41\x91\x07");
    let bad_body = Tt::TarantoolSQLBodyWithBinds("SELECT ?", "\x81");
    assert(bad_body.len == 0);

    var scalar_bind_entries: Tt::TarantoolBindMapEntry[>..] = [
        Tt::TarantoolBindMapEntry { key: "nil", value: Tt::TarantoolBindNull() },
        Tt::TarantoolBindMapEntry { key: "bool", value: Tt::TarantoolBindBoolean(true) },
        Tt::TarantoolBindMapEntry { key: "signed", value: Tt::TarantoolBindSigned(-33) },
        Tt::TarantoolBindMapEntry { key: "unsigned", value: Tt::TarantoolBindUnsigned(300) },
        Tt::TarantoolBindMapEntry { key: "float32", value: Tt::TarantoolBindFloat32Value(1.5) },
        Tt::TarantoolBindMapEntry { key: "float64", value: Tt::TarantoolBindFloat(2.5) },
        Tt::TarantoolBindMapEntry { key: "text", value: Tt::TarantoolBindText("ok") },
        Tt::TarantoolBindMapEntry { key: "binary", value: Tt::TarantoolBindBytes("\x00\xFF") },
        Tt::TarantoolBindMapEntry { key: "json", value: Tt::TarantoolBindJsonText("{\"nested\":[1,true,null]}") },
        Tt::TarantoolBindMapEntry { key: "raw", value: Tt::TarantoolBindMessagePackValue("\x81\xA3arr\x92\x01\xD4\x01\xFF") },
    ];
    var scalar_bind_maps: Tt::TarantoolBindMap[>..] = [
        Tt::TarantoolBindMap { entries: scalar_bind_entries },
    ];
    var expected_bind_array: u8[>..] = [];
    S::MsgpAppendArrayHeader(expected_bind_array, 1);
    S::MsgpAppendMapHeader(expected_bind_array, 10);
    S::MsgpAppendString(expected_bind_array, "nil");
    S::MsgpAppendNil(expected_bind_array);
    S::MsgpAppendString(expected_bind_array, "bool");
    S::MsgpAppendBool(expected_bind_array, true);
    S::MsgpAppendString(expected_bind_array, "signed");
    S::MsgpAppendInt(expected_bind_array, -33);
    S::MsgpAppendString(expected_bind_array, "unsigned");
    S::MsgpAppendUInt(expected_bind_array, 300);
    S::MsgpAppendString(expected_bind_array, "float32");
    S::MsgpAppendFloat32(expected_bind_array, 1.5);
    S::MsgpAppendString(expected_bind_array, "float64");
    S::MsgpAppendFloat64(expected_bind_array, 2.5);
    S::MsgpAppendString(expected_bind_array, "text");
    S::MsgpAppendString(expected_bind_array, "ok");
    S::MsgpAppendString(expected_bind_array, "binary");
    S::MsgpAppendBinary(expected_bind_array, "\x00\xFF");
    S::MsgpAppendString(expected_bind_array, "json");
    S::MsgpAppendMapHeader(expected_bind_array, 1);
    S::MsgpAppendString(expected_bind_array, "nested");
    S::MsgpAppendArrayHeader(expected_bind_array, 3);
    S::MsgpAppendInt(expected_bind_array, 1);
    S::MsgpAppendBool(expected_bind_array, true);
    S::MsgpAppendNil(expected_bind_array);
    S::MsgpAppendString(expected_bind_array, "raw");
    expected_bind_array.append("\x81\xA3arr\x92\x01\xD4\x01\xFF");
    let encoded_bind_array, bind_maps_ok = Tt::TarantoolSQLBindMaps(scalar_bind_maps);
    assert(bind_maps_ok && encoded_bind_array == expected_bind_array);
    let typed_bind_body, typed_bind_body_ok = Tt::TarantoolSQLBodyWithMaps("SELECT :id", scalar_bind_maps);
    var expected_typed_bind_body: u8[>..] = "\x82\x40\xAASELECT :id\x41";
    expected_typed_bind_body.append(expected_bind_array);
    assert(typed_bind_body_ok && typed_bind_body == expected_typed_bind_body);
    var duplicate_bind_entries: Tt::TarantoolBindMapEntry[2] = [
        Tt::TarantoolBindMapEntry { key: "id", value: Tt::TarantoolBindSigned(1) },
        Tt::TarantoolBindMapEntry { key: "id", value: Tt::TarantoolBindSigned(2) },
    ];
    var duplicate_bind_maps: Tt::TarantoolBindMap[1] = [
        Tt::TarantoolBindMap { entries: duplicate_bind_entries },
    ];
    let _, duplicate_bind_ok = Tt::TarantoolSQLBindMaps(duplicate_bind_maps);
    assert(!duplicate_bind_ok);
    var invalid_bind_entries: Tt::TarantoolBindMapEntry[1] = [
        Tt::TarantoolBindMapEntry {
            key: "bad", value: Tt::TarantoolBindValue { kind: 255 },
        },
    ];
    var invalid_bind_maps: Tt::TarantoolBindMap[1] = [
        Tt::TarantoolBindMap { entries: invalid_bind_entries },
    ];
    let _, invalid_bind_ok = Tt::TarantoolSQLBindMaps(invalid_bind_maps);
    assert(!invalid_bind_ok);
    var invalid_json_entries: Tt::TarantoolBindMapEntry[1] = [
        Tt::TarantoolBindMapEntry {
            key: "json", value: Tt::TarantoolBindJsonText("{broken"),
        },
    ];
    var invalid_json_maps: Tt::TarantoolBindMap[1] = [
        Tt::TarantoolBindMap { entries: invalid_json_entries },
    ];
    let _, invalid_json_ok = Tt::TarantoolSQLBindMaps(invalid_json_maps);
    assert(!invalid_json_ok);
    var invalid_msgpack_entries: Tt::TarantoolBindMapEntry[1] = [
        Tt::TarantoolBindMapEntry {
            key: "raw", value: Tt::TarantoolBindMessagePackValue("\x01\x02"),
        },
    ];
    var invalid_msgpack_maps: Tt::TarantoolBindMap[1] = [
        Tt::TarantoolBindMap { entries: invalid_msgpack_entries },
    ];
    let _, invalid_msgpack_ok = Tt::TarantoolSQLBindMaps(invalid_msgpack_maps);
    assert(!invalid_msgpack_ok);

    var dynamic_array_builder = X::AnyArrayBegin();
    let dynamic_integer = X::AnyInt(-7);
    let dynamic_text = X::AnyString("ok");
    assert(X::AnyArrayAppend(dynamic_array_builder, dynamic_integer));
    assert(X::AnyArrayAppend(dynamic_array_builder, dynamic_text));
    let dynamic_array = X::AnyArrayFinish(dynamic_array_builder);
    var dynamic_array_backing: u8[>..] = [0xFF];
    let dynamic_array_bind, dynamic_array_bind_ok = Tt::TarantoolBindAny(dynamic_array, dynamic_array_backing);
    assert(dynamic_array_bind_ok && dynamic_array_bind.kind == Tt::TarantoolBindMessagePack);
    assert(dynamic_array_backing == "\x92\xD3\xFF\xFF\xFF\xFF\xFF\xFF\xFF\xF9\xA2ok");

    var dynamic_map_builder = X::AnyMapBegin();
    assert(X::AnyMapAppendString(dynamic_map_builder, "name", dynamic_text));
    assert(X::AnyMapAppendString(dynamic_map_builder, "values", dynamic_array));
    let dynamic_map = X::AnyMapFinish(dynamic_map_builder);
    var dynamic_map_backing: u8[>..] = [];
    let dynamic_map_bind, dynamic_map_bind_ok = Tt::TarantoolBindAny(dynamic_map, dynamic_map_backing);
    assert(dynamic_map_bind_ok && dynamic_map_bind.bytes_value == "\x82\xA4name\xA2ok\xA6values\x92\xD3\xFF\xFF\xFF\xFF\xFF\xFF\xFF\xF9\xA2ok");
    var dynamic_map_bind_entries: Tt::TarantoolBindMapEntry[1] = [
        Tt::TarantoolBindMapEntry { key: "payload", value: dynamic_map_bind },
    ];
    var dynamic_map_binds: Tt::TarantoolBindMap[1] = [
        Tt::TarantoolBindMap { entries: dynamic_map_bind_entries },
    ];
    let dynamic_map_wire, dynamic_map_wire_ok = Tt::TarantoolSQLBindMaps(dynamic_map_binds);
    assert(dynamic_map_wire_ok && dynamic_map_wire == "\x91\x81\xA7payload\x82\xA4name\xA2ok\xA6values\x92\xD3\xFF\xFF\xFF\xFF\xFF\xFF\xFF\xF9\xA2ok");

    var dynamic_scalars_builder = X::AnyArrayBegin();
    let dynamic_null = X::AnyNull();
    let dynamic_bool = X::AnyBool(true);
    let dynamic_uint = X::AnyUInt(300);
    let dynamic_float = X::AnyFloat(1.5);
    let dynamic_binary = X::AnyBinary("\x00\xFF");
    let dynamic_extension = X::AnyExtension(5, "ab");
    assert(X::AnyArrayAppend(dynamic_scalars_builder, dynamic_null));
    assert(X::AnyArrayAppend(dynamic_scalars_builder, dynamic_bool));
    assert(X::AnyArrayAppend(dynamic_scalars_builder, dynamic_uint));
    assert(X::AnyArrayAppend(dynamic_scalars_builder, dynamic_float));
    assert(X::AnyArrayAppend(dynamic_scalars_builder, dynamic_binary));
    assert(X::AnyArrayAppend(dynamic_scalars_builder, dynamic_extension));
    let dynamic_scalars = X::AnyArrayFinish(dynamic_scalars_builder);
    var dynamic_scalars_backing: u8[>..] = [];
    let _, dynamic_scalars_ok = Tt::TarantoolBindAny(dynamic_scalars, dynamic_scalars_backing);
    assert(dynamic_scalars_ok && dynamic_scalars_backing == "\x96\xC0\xC3\xCF\x00\x00\x00\x00\x00\x00\x01\x2C\xCB\x3F\xF8\x00\x00\x00\x00\x00\x00\xC4\x02\x00\xFF\xD5\x05ab");

    var invalid_dynamic_backing: u8[>..] = [0xFF];
    var invalid_dynamic:         X::Any  = X::Any { .. };
    let _, invalid_dynamic_ok = Tt::TarantoolBindAny(invalid_dynamic, invalid_dynamic_backing);
    assert(!invalid_dynamic_ok && invalid_dynamic_backing.len == 0);

    let timestamp_4, timestamp_4_ok = Tt::TarantoolBindTimestamp(1, 0);
    let timestamp_8, timestamp_8_ok = Tt::TarantoolBindTimestamp(1, 1);
    let timestamp_12, timestamp_12_ok = Tt::TarantoolBindTimestamp(-1, 0);
    let _, invalid_timestamp_ok = Tt::TarantoolBindTimestamp(0, 1000000000);
    assert(timestamp_4_ok && timestamp_8_ok && timestamp_12_ok && !invalid_timestamp_ok);
    var nested_values: Tt::TarantoolBindValue[3] = [
        Tt::TarantoolBindText("x"),
        Tt::TarantoolBindBytes("\x00"),
        timestamp_4,
    ];
    var nested_array_bytes: u8[>..] = [];
    let nested_array, nested_array_ok = Tt::TarantoolBindArrayValue(nested_values, nested_array_bytes);
    assert(nested_array_ok && nested_array.bytes_value == "\x93\xA1x\xC4\x01\x00\xD6\xFF\x00\x00\x00\x01");
    var nested_map_entries: Tt::TarantoolBindMapEntry[4] = [
        Tt::TarantoolBindMapEntry { key: "items", value: nested_array },
        Tt::TarantoolBindMapEntry { key: "timestamp_seconds", value: timestamp_12 },
        Tt::TarantoolBindMapEntry { key: "timestamp_fractional", value: timestamp_8 },
        Tt::TarantoolBindMapEntry {
            key: "extension", value: Tt::TarantoolBindMessagePackValue("\xD4\x05\xAA"),
        },
    ];
    var nested_map_bytes: u8[>..] = [];
    let nested_map, nested_map_ok = Tt::TarantoolBindMapValue(nested_map_entries, nested_map_bytes);
    assert(nested_map_ok);
    var nested_bind_entries: Tt::TarantoolBindMapEntry[1] = [
        Tt::TarantoolBindMapEntry { key: "profile", value: nested_map },
    ];
    var nested_bind_maps: Tt::TarantoolBindMap[1] = [
        Tt::TarantoolBindMap { entries: nested_bind_entries },
    ];
    let encoded_nested_bind_array, nested_bind_ok = Tt::TarantoolSQLBindMaps(nested_bind_maps);
    assert(nested_bind_ok);
    assert(encoded_nested_bind_array == "\x91\x81\xA7profile\x84\xA5items\x93\xA1x\xC4\x01\x00\xD6\xFF\x00\x00\x00\x01\xB1timestamp_seconds\xC7\x0C\xFF\x00\x00\x00\x00\xFF\xFF\xFF\xFF\xFF\xFF\xFF\xFF\xB4timestamp_fractional\xD7\xFF\x00\x00\x00\x04\x00\x00\x00\x01\xA9extension\xD4\x05\xAA");

    let sql_frame, frame_ok = Tt::TarantoolFrame(11, 1, sql_body);
    assert(frame_ok && sql_frame.len == 27);
    assert(sql_frame[0..5] == "\xCE\x00\x00\x00\x16");
    assert(sql_frame[5..14] == "\x82\x00\x0B\x01\xCE\x00\x00\x00\x01");
    let invalid_frame, invalid_frame_ok = Tt::TarantoolFrame(11, 1, "\xC1");
    assert(!invalid_frame_ok && invalid_frame.len == 0);

    var scramble_input: u8[20] = [0; 20];
    for i in 20 { scramble_input[i] = i as! u8; }
    let auth_body = Tt::TarantoolAuthBody("guest", scramble_input);
    assert(auth_body == "\x82\x23\xA5guest\x21\x92\xA9chap-sha1\xC4\x14\x00\x01\x02\x03\x04\x05\x06\x07\x08\x09\x0A\x0B\x0C\x0D\x0E\x0F\x10\x11\x12\x13");
    let actual_scramble, scramble_ok = Tt::TarantoolChapScramble("secret", "MDEyMzQ1Njc4OWFiY2RlZmdoaWo=");
    let expected_scramble: u8[20] = [245, 202, 195, 243, 179, 223, 33, 51, 254, 181, 125, 182, 130, 199, 30, 110, 212, 51, 169, 136];
    assert(scramble_ok && actual_scramble == expected_scramble);
    let _, bad_scramble_ok = Tt::TarantoolChapScramble("secret", "not base64");
    assert(!bad_scramble_ok);

    let response_payload = "\x82\x00\xCE\x00\x00\x00\x00\x01\xCE\x00\x00\x00\x01\x81\x30\x91\x01";
    let status, response_sync, response_body, response_ok = Tt::TarantoolResponseParts(response_payload);
    assert(response_ok && status == 0 && response_sync == 1);
    assert(response_body == "\x81\x30\x91\x01");
    let error_payload = "\x82\x00\xCE\x00\x00\x80\x02\x01\xCE\x00\x00\x00\x02\x80";
    let error_status, error_sync, error_body, error_ok = Tt::TarantoolResponseParts(error_payload);
    assert(error_ok && error_status == 32770 && error_sync == 2 && error_body == "\x80");
    let missing_index_payload = "\x82\x00\xCD\x80\x23\x01\xCE\x00\x00\x00\x03\x80";
    let missing_index_status, missing_index_sync, _, missing_index_ok = Tt::TarantoolResponseParts(missing_index_payload);
    assert(missing_index_ok && missing_index_status == 32803 && missing_index_sync == 3);
    let truncated_payload = "\x82\x00\xCE\x00\x00";
    let _, _, _, truncated_ok = Tt::TarantoolResponseParts(truncated_payload);
    assert(!truncated_ok);
    let trailing_payload = "\x82\x00\xCE\x00\x00\x00\x00\x01\xCE\x00\x00\x00\x01\x80\x00";
    let _, _, _, trailing_ok = Tt::TarantoolResponseParts(trailing_payload);
    assert(!trailing_ok);

    let sql_result = "\x82\x30\x92\x92\x01\xA3foo\x92\x02\xA3bar\x32\x91\x81\xA4name\xA3foo";
    let rows_offset, row_count, rows_ok = Tt::TarantoolSQLRows(sql_result);
    assert(rows_ok && row_count == 2);
    let row_offset, row_ok = Tt::TarantoolSQLRowOffset(sql_result, 1);
    let column_offset, column_ok = Tt::TarantoolSQLColumnOffset(sql_result, row_offset, 1);
    let column, column_read_ok = S::MsgpReadValue(sql_result, column_offset);
    assert(row_ok && column_ok && column_read_ok && column.kind == S::MSGP_STRING);
    assert(sql_result[column.bytes_start..column.bytes_start + column.bytes_len] == "bar");
    let metadata_offset, metadata_count, metadata_ok = Tt::TarantoolSQLMetadataOffset(sql_result);
    assert(metadata_ok && metadata_count == 1 && metadata_offset > rows_offset);
    let sql_tree, sql_tree_ok = Tt::TarantoolSQLResponseTree(sql_result);
    let tree_rows, tree_rows_ok = Tt::TarantoolSQLResponseRows(sql_tree);
    let tree_row, tree_row_ok = Tt::TarantoolSQLResponseRow(sql_tree, 1);
    let tree_column, tree_column_ok = Tt::TarantoolSQLResponseColumn(sql_tree, 1, 1);
    let tree_value = sql_tree.nodes[tree_column].value;
    assert(sql_tree_ok && tree_rows_ok && tree_row_ok && tree_column_ok);
    assert(sql_tree.nodes[tree_rows].value.kind == S::MSGP_ARRAY && sql_tree.nodes[tree_row].value.kind == S::MSGP_ARRAY);
    assert(tree_value.kind == S::MSGP_STRING);
    assert(sql_tree.source[tree_value.bytes_start..tree_value.bytes_start + tree_value.bytes_len] == "bar");
    let tree_metadata, tree_metadata_ok = Tt::TarantoolSQLResponseMetadata(sql_tree);
    assert(tree_metadata_ok && sql_tree.nodes[tree_metadata].value.kind == S::MSGP_ARRAY);
    let response_tree, response_tree_ok = Tt::TarantoolResponseTree(sql_result);
    let response_data, response_data_ok = Tt::TarantoolResponseData(response_tree);
    let response_rows, response_rows_ok = Tt::TarantoolResponseRows(response_tree);
    let response_row, response_row_ok = Tt::TarantoolResponseRow(response_tree, 1);
    let response_column, response_column_ok = Tt::TarantoolResponseColumn(response_tree, 1, 1);
    let response_text, response_text_ok = S::MsgpTreeAsString(response_tree, response_column);
    let response_any, response_any_ok = X::AnyFromMsgpTree(response_tree, response_column);
    let response_any_text, response_any_text_ok = X::AnyAsString(response_any);
    let response_metadata, response_metadata_ok = Tt::TarantoolResponseMetadata(response_tree);
    assert(response_tree_ok && response_data_ok && response_rows_ok && response_row_ok && response_column_ok);
    assert(response_data == response_rows && response_tree.nodes[response_data].value.kind == S::MSGP_ARRAY);
    assert(response_text_ok && response_text == "bar");
    assert(response_any_ok && response_any_text_ok && response_any_text == response_text);
    assert(response_metadata_ok && response_tree.nodes[response_metadata].value.kind == S::MSGP_ARRAY);

    var response_with_sql_info: u8[>..] = [];
    S::MsgpAppendMapHeader(response_with_sql_info, 2);
    S::MsgpAppendInt(response_with_sql_info, 0x32);
    S::MsgpAppendArrayHeader(response_with_sql_info, 1);
    S::MsgpAppendMapHeader(response_with_sql_info, 6);
    S::MsgpAppendInt(response_with_sql_info, 0);
    S::MsgpAppendString(response_with_sql_info, "id");
    S::MsgpAppendInt(response_with_sql_info, 1);
    S::MsgpAppendString(response_with_sql_info, "unsigned");
    S::MsgpAppendInt(response_with_sql_info, 2);
    S::MsgpAppendString(response_with_sql_info, "binary");
    S::MsgpAppendInt(response_with_sql_info, 3);
    S::MsgpAppendBool(response_with_sql_info, false);
    S::MsgpAppendInt(response_with_sql_info, 4);
    S::MsgpAppendBool(response_with_sql_info, true);
    S::MsgpAppendInt(response_with_sql_info, 5);
    S::MsgpAppendString(response_with_sql_info, "id");
    S::MsgpAppendInt(response_with_sql_info, 0x42);
    S::MsgpAppendMapHeader(response_with_sql_info, 2);
    S::MsgpAppendInt(response_with_sql_info, 0);
    S::MsgpAppendUInt(response_with_sql_info, 3);
    S::MsgpAppendInt(response_with_sql_info, 1);
    S::MsgpAppendArrayHeader(response_with_sql_info, 2);
    S::MsgpAppendUInt(response_with_sql_info, 81);
    S::MsgpAppendUInt(response_with_sql_info, 82);
    let sql_info_tree, sql_info_tree_ok = Tt::TarantoolResponseTree(response_with_sql_info);
    let column_metadata, column_metadata_ok = Tt::TarantoolResponseColumnMetadata(sql_info_tree, 0);
    let affected_count, affected_count_ok = Tt::TarantoolSQLAffectedCount(sql_info_tree);
    let autoincrement_ids, autoincrement_ids_ok = Tt::TarantoolSQLAutoincrementIDs(sql_info_tree);
    assert(sql_info_tree_ok && column_metadata_ok);
    assert(column_metadata.field_name == "id" && column_metadata.field_type == "unsigned");
    assert(column_metadata.field_collation == "binary" && !column_metadata.field_is_nullable);
    assert(column_metadata.field_is_autoincrement && column_metadata.field_span == "id");
    assert(affected_count_ok && affected_count == 3);
    assert(autoincrement_ids_ok && autoincrement_ids.len == 2);
    assert(autoincrement_ids[0] == 81 && autoincrement_ids[1] == 82);
    var empty_column_metadata: u8[>..] = [];
    S::MsgpAppendMapHeader(empty_column_metadata, 0);
    var empty_metadata_response: u8[>..] = [];
    S::MsgpAppendMapHeader(empty_metadata_response, 1);
    S::MsgpAppendInt(empty_metadata_response, 0x32);
    S::MsgpAppendArrayHeader(empty_metadata_response, 1);
    empty_metadata_response.append(empty_column_metadata);
    let empty_metadata_tree, empty_metadata_tree_ok = Tt::TarantoolResponseTree(empty_metadata_response);
    let _, empty_metadata_ok = Tt::TarantoolResponseColumnMetadata(empty_metadata_tree, 0);
    assert(empty_metadata_tree_ok && !empty_metadata_ok);
    var unknown_column_metadata: u8[>..] = [];
    S::MsgpAppendMapHeader(unknown_column_metadata, 1);
    S::MsgpAppendInt(unknown_column_metadata, 99);
    S::MsgpAppendNil(unknown_column_metadata);
    var unknown_metadata_response: u8[>..] = [];
    S::MsgpAppendMapHeader(unknown_metadata_response, 1);
    S::MsgpAppendInt(unknown_metadata_response, 0x32);
    S::MsgpAppendArrayHeader(unknown_metadata_response, 1);
    unknown_metadata_response.append(unknown_column_metadata);
    let unknown_metadata_tree, unknown_metadata_tree_ok = Tt::TarantoolResponseTree(unknown_metadata_response);
    let _, unknown_metadata_ok = Tt::TarantoolResponseColumnMetadata(unknown_metadata_tree, 0);
    assert(unknown_metadata_tree_ok && !unknown_metadata_ok);

    let map_row_result = "\x81\x30\x91\x82\xA2id\x01\xA4name\xA3Ada";
    let map_tree, map_tree_ok = Tt::TarantoolResponseTree(map_row_result);
    let map_row, map_row_ok = Tt::TarantoolResponseRow(map_tree, 0);
    let map_name, map_name_ok = Tt::TarantoolResponseRowField(map_tree, 0, "name");
    let map_name_text, map_name_text_ok = S::MsgpTreeAsString(map_tree, map_name);
    let _, missing_map_name_ok = Tt::TarantoolResponseRowField(map_tree, 0, "missing");
    assert(map_tree_ok && map_row_ok && map_name_ok && map_name_text_ok && map_name_text == "Ada");
    assert(map_tree.nodes[map_row].value.kind == S::MSGP_MAP && !missing_map_name_ok);
    let bad_sql_tree, bad_sql_tree_ok = Tt::TarantoolSQLResponseTree("\x91\x00");
    assert(!bad_sql_tree_ok && bad_sql_tree.nodes.len == 0);
    let no_rows_offset, no_row_count, no_rows_ok = Tt::TarantoolSQLRows("\x80");
    assert(!no_rows_ok && no_rows_offset == 0 && no_row_count == 0);

    let space = Tt::TarantoolSpaceID(16);
    let primary = Tt::TarantoolIndexID(0);
    let tuple = "\x92\x01\xA1x";
    let key = "\x91\x01";
    let operations = "\x91\x93\xA1=\x01\xA1x";
    let insert_body, insert_ok = Tt::TarantoolInsertBody(space, tuple);
    assert(insert_ok && insert_body == "\x82\x10\x10\x21\x92\x01\xA1x");
    let replace_body, replace_ok = Tt::TarantoolReplaceBody(space, tuple);
    assert(replace_ok && replace_body == insert_body);
    let select_body, select_ok = Tt::TarantoolSelectBody(space, primary, 0, 10, 0, key);
    assert(select_ok && select_body == "\x86\x14\x00\x13\x00\x12\x0A\x10\x10\x11\x00\x20\x91\x01");
    let wide_select, wide_select_ok = Tt::TarantoolSelectBody(space, Tt::TarantoolIndexID(300), 256, 70000, 4, key);
    assert(wide_select_ok && wide_select == "\x86\x14\x04\x13\xCD\x01\x00\x12\xCE\x00\x01\x11\x70\x10\x10\x11\xCD\x01\x2C\x20\x91\x01");
    let wide_space_tuple, wide_space_ok = Tt::TarantoolInsertBody(Tt::TarantoolSpaceID(512), tuple);
    assert(wide_space_ok && wide_space_tuple == "\x82\x10\xCD\x02\x00\x21\x92\x01\xA1x");
    let delete_body, delete_ok = Tt::TarantoolDeleteBody(space, primary, key);
    assert(delete_ok && delete_body == "\x83\x10\x10\x11\x00\x20\x91\x01");
    let update_body, update_ok = Tt::TarantoolUpdateBody(space, primary, key, operations);
    assert(update_ok && update_body == "\x84\x10\x10\x11\x00\x20\x91\x01\x21\x91\x93\xA1=\x01\xA1x");
    let upsert_body, upsert_ok = Tt::TarantoolUpsertBody(space, tuple, operations);
    assert(upsert_ok && upsert_body == "\x83\x10\x10\x21\x92\x01\xA1x\x28\x91\x93\xA1=\x01\xA1x");
    let named_space = Tt::TarantoolSpaceName("bands");
    let named_index = Tt::TarantoolIndexName("band_name");
    let named_delete, named_delete_ok = Tt::TarantoolDeleteBody(named_space, named_index, "\x91\xA3foo");
    assert(named_delete_ok && named_delete == "\x83\x5E\xA5bands\x5F\xA9band_name\x20\x91\xA3foo");
    let invalid_tuple, invalid_tuple_ok = Tt::TarantoolInsertBody(space, "\x92\x01");
    assert(!invalid_tuple_ok && invalid_tuple.len == 0);
    let invalid_key, invalid_key_ok = Tt::TarantoolDeleteBody(space, primary, "\x91\x01\x00");
    assert(!invalid_key_ok && invalid_key.len == 0);
    let invalid_operations, invalid_operations_ok = Tt::TarantoolUpdateBody(space, primary, key, "\x81");
    assert(!invalid_operations_ok && invalid_operations.len == 0);

    let create_args = Tt::TarantoolSchemaCreateSpaceArgs("songs", "vinyl");
    assert(create_args == "\x92\xA5songs\x82\xA6engine\xA5vinyl\xADif_not_exists\xC3");
    let sequence_args = Tt::TarantoolSchemaSequenceArgs("songs_id");
    assert(sequence_args == "\x92\xA8songs_id\x81\xADif_not_exists\xC3");
    const index_parts: const u8[:][1] = ["name"];
    let unique_index_args = Tt::TarantoolSchemaIndexArgs("name", index_parts, true, "", "");
    assert(unique_index_args == "\x92\xA4name\x83\xA5parts\x91\xA4name\xADif_not_exists\xC3\xA6unique\xC3");
    const id_parts: const u8[:][1] = ["id"];
    let sequence_index_args = Tt::TarantoolSchemaIndexArgs("id", id_parts, true, "songs_id", "");
    assert(sequence_index_args == "\x92\xA2id\x84\xA5parts\x91\xA2id\xADif_not_exists\xC3\xA6unique\xC3\xA8sequence\xA8songs_id");
    const location_parts: const u8[:][1] = ["location"];
    let spatial_index_args = Tt::TarantoolSchemaIndexArgs("location", location_parts, false, "", "RTREE");
    assert(spatial_index_args == "\x92\xA8location\x84\xA5parts\x91\xA8location\xADif_not_exists\xC3\xA6unique\xC2\xA4type\xA5RTREE");
    const compound_parts: const u8[:][2] = ["tenant", "id"];
    let compound_index_args = Tt::TarantoolSchemaIndexArgs("tenant__id", compound_parts, true, "", "");
    assert(compound_index_args == "\x92\xAAtenant__id\x83\xA5parts\x92\xA6tenant\xA2id\xADif_not_exists\xC3\xA6unique\xC3");
    const alter_parts: const u8[:][1] = ["age"];
    let alter_index_args = Tt::TarantoolSchemaAlterIndexArgs(alter_parts, true, "", "");
    assert(alter_index_args == "\x91\x82\xA5parts\x91\xA3age\xA6unique\xC3");
    let strict_create_index_args = Tt::TarantoolSchemaIndexArgsWithIfNotExists(
        "age", alter_parts, true, "", "", false,
    );
    assert(strict_create_index_args == "\x92\xA3age\x83\xA5parts\x91\xA3age\xADif_not_exists\xC2\xA6unique\xC3");
    const reconcile_fields: const Tt::TarantoolSchemaField[2] = [
        Tt::TarantoolSchemaField { name: "id", type_name: "unsigned" },
        Tt::TarantoolSchemaField { name: "age", type_name: "integer" },
    ];
    const previous_index_props = Tt::TarantoolTableProp {
        fields: reconcile_fields, auto_increment_id: true, indexes: alter_parts,
    };
    const desired_index_props = Tt::TarantoolTableProp {
        fields: reconcile_fields, auto_increment_id: true, unique1: "age",
    };
    let reconcile_validation = Tt::TarantoolValidateIndexReconcile(previous_index_props, desired_index_props);
    assert(reconcile_validation.code == 0);
    const removed_primary_props = Tt::TarantoolTableProp { fields: reconcile_fields };
    let primary_reconcile_validation = Tt::TarantoolValidateIndexReconcile(previous_index_props, removed_primary_props);
    assert(primary_reconcile_validation.code == 22);
    const changed_index_fields: const Tt::TarantoolSchemaField[2] = [
        Tt::TarantoolSchemaField { name: "id", type_name: "unsigned" },
        Tt::TarantoolSchemaField { name: "age", type_name: "string" },
    ];
    const changed_schema_index_props = Tt::TarantoolTableProp {
        fields: changed_index_fields, auto_increment_id: true, unique1: "age",
    };
    let field_reconcile_validation = Tt::TarantoolValidateIndexReconcile(previous_index_props, changed_schema_index_props);
    assert(field_reconcile_validation.code == 22);
    const duplicate_index_props = Tt::TarantoolTableProp {
        fields: reconcile_fields, auto_increment_id: true, unique1: "age", indexes: alter_parts,
    };
    let duplicate_index_validation = Tt::TarantoolValidateIndexReconcile(previous_index_props, duplicate_index_props);
    assert(duplicate_index_validation.code == 22);
    let create_call, create_call_ok = Tt::TarantoolCallBody("box.schema.space.create", create_args);
    assert(create_call_ok && create_call == "\x82\x22\xB7box.schema.space.create\x21\x92\xA5songs\x82\xA6engine\xA5vinyl\xADif_not_exists\xC3");
    var dynamic_call_args_builder = X::AnyArrayBegin();
    let dynamic_call_arg_id = X::AnyInt(7);
    let dynamic_call_arg_text = X::AnyString("ok");
    assert(X::AnyArrayAppend(dynamic_call_args_builder, dynamic_call_arg_id));
    assert(X::AnyArrayAppend(dynamic_call_args_builder, dynamic_call_arg_text));
    let dynamic_call_args = X::AnyArrayFinish(dynamic_call_args_builder);
    let dynamic_call, dynamic_call_ok = Tt::TarantoolCallAnyBody("box.execute", dynamic_call_args);
    assert(dynamic_call_ok && dynamic_call == "\x82\x22\xABbox.execute\x21\x92\xD3\x00\x00\x00\x00\x00\x00\x00\x07\xA2ok");
    var empty_call_args_builder = X::AnyArrayBegin();
    let empty_call_args = X::AnyArrayFinish(empty_call_args_builder);
    let empty_call, empty_call_ok = Tt::TarantoolCallAnyBody("box.execute", empty_call_args);
    assert(empty_call_ok && empty_call == "\x82\x22\xABbox.execute\x21\x90");
    let non_array_call_args = X::AnyString("not an array");
    let _, non_array_call_ok = Tt::TarantoolCallAnyBody("box.execute", non_array_call_args);
    assert(!non_array_call_ok);
    var malformed_call_args = X::Any {
        kind: X::AnyTag.MessagePack,
        data: "\xC1",
        ..
    };
    let _, malformed_call_ok = Tt::TarantoolCallAnyBody("box.execute", malformed_call_args);
    assert(!malformed_call_ok);
    const schema_fields: const Tt::TarantoolSchemaField[2] = [
        Tt::TarantoolSchemaField { name: "id", type_name: "unsigned" },
        Tt::TarantoolSchemaField { name: "age", type_name: "integer" },
    ];
    assert(Tt::TarantoolSchemaFormatArgs(schema_fields, 1) ==
        "\x91\x92\x82\xA4name\xA2id\xA4type\xA8unsigned\x83\xA4name\xA3age\xA4type\xA7integer\xABis_nullable\xC3");
    const schema_body: const u8[:] = "\x81\x30\x91\x92\x82\xA4name\xA2id\xA4type\xA8unsigned\x82\xA4name\xA3age\xA4type\xA7integer";
    let schema_tree, schema_tree_ok = Tt::TarantoolResponseTree(schema_body);
    assert(schema_tree_ok);
    let schema_rows, schema_rows_ok = Tt::TarantoolResponseRows(schema_tree);
    assert(schema_rows_ok && schema_tree.nodes[schema_rows].child_count == 1);
    let schema_format, schema_format_ok = S::MsgpTreeChild(schema_tree, schema_rows, 0);
    assert(schema_format_ok && schema_tree.nodes[schema_format].value.kind == S::MSGP_ARRAY);
    let decoded_fields, decoded_ok = Tt::TarantoolSchemaReadFormat(schema_body);
    assert(decoded_ok);
    assert(A::StringListLen(decoded_fields) == 4);
    assert(A::StringListAt(decoded_fields, 0) == "id" && A::StringListAt(decoded_fields, 1) == "unsigned");
    assert(A::StringListAt(decoded_fields, 2) == "age" && A::StringListAt(decoded_fields, 3) == "integer");
    var old_fields = A::NewStringList();
    A::StringListPush(old_fields, "id");
    A::StringListPush(old_fields, "unsigned");
    let append_assignments, append_first, append_update_ok = Tt::TarantoolSchemaMigrationDefaults(schema_fields, old_fields, 1);
    let append_update = Tt::TarantoolSchemaUpdateQuery("songs", append_assignments, "", "", "");
    assert(append_update_ok && append_first == 1 && append_assignments == "\"age\" = 0");
    assert(append_update == "UPDATE \"songs\" SET \"age\" = 0");
    const changed_schema_fields: const Tt::TarantoolSchemaField[3] = [
        Tt::TarantoolSchemaField { name: "id", type_name: "unsigned" },
        Tt::TarantoolSchemaField { name: "name", type_name: "integer" },
        Tt::TarantoolSchemaField { name: "age", type_name: "integer" },
    ];
    var old_changed_fields = A::NewStringList();
    A::StringListPush(old_changed_fields, "id");
    A::StringListPush(old_changed_fields, "unsigned");
    A::StringListPush(old_changed_fields, "name");
    A::StringListPush(old_changed_fields, "string");
    A::StringListPush(old_changed_fields, "age");
    A::StringListPush(old_changed_fields, "integer");
    let type_assignments, type_first, type_update_ok = Tt::TarantoolSchemaMigrationDefaults(changed_schema_fields, old_changed_fields, 3);
    let type_update = Tt::TarantoolSchemaUpdateQuery("songs", type_assignments, "", "", "");
    assert(type_update_ok && type_first == 1 && type_assignments == "\"name\" = 0");
    assert(type_update == "UPDATE \"songs\" SET \"name\" = 0");
    assert(Tt::TarantoolSchemaMigrationFormatArgs(changed_schema_fields, old_changed_fields, 3) ==
        "\x91\x93\x82\xA4name\xA2id\xA4type\xA8unsigned\x83\xA4name\xA4name\xA4type\xA7integer\xABis_nullable\xC3\x82\xA4name\xA3age\xA4type\xA7integer");
    const shorter_fields: const Tt::TarantoolSchemaField[1] = [
        Tt::TarantoolSchemaField { name: "id", type_name: "unsigned" },
    ];
    let removal_assignments, removal_first, removal_update_ok = Tt::TarantoolSchemaMigrationDefaults(shorter_fields, old_changed_fields, 3);
    assert(removal_update_ok && removal_first == 1 && removal_assignments.len == 0);
    assert(Tt::TarantoolSchemaUpdateQuery("songs", type_assignments, "id", "1", "20001") ==
        "UPDATE \"songs\" SET \"name\" = 0 WHERE \"id\" >= 1 AND \"id\" < 20001");
    assert(Tt::TarantoolQuoteIdentifier("a\"b") == "\"a\"\"b\"");

    print("Gotro Goose Tarantool MessagePack tests: ok");
}
