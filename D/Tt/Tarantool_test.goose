import std;
import A from "../../A";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import http.socket;
import json;
import S from "../../S";
import Tt from "../Tt";

fn main() {
    assert(!Tt::TarantoolShouldDisconnect(http::Error { call: "", code: 0 }));
    assert(Tt::TarantoolShouldDisconnect(http::Error { call: "Tarantool response prefix", code: 1 }));
    assert(!Tt::TarantoolShouldDisconnect(http::Error { call: "Tarantool server", code: 32770 }));

    let ping = Tt::TarantoolPingFrame(2);
    assert(ping == "\xCE\x00\x00\x00\x0A\x82\x00\x40\x01\xCE\x00\x00\x00\x02\x80");

    let sql_body = Tt::TarantoolSQLBody("SELECT 1");
    assert(sql_body == "\x82\x40\xA8SELECT 1\x41\x90");
    let bound_body = Tt::TarantoolSQLBodyWithBinds("SELECT ?", "\x91\x07");
    assert(bound_body == "\x82\x40\xA8SELECT ?\x41\x91\x07");
    let bad_body = Tt::TarantoolSQLBodyWithBinds("SELECT ?", "\x81");
    assert(bad_body.len == 0);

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

    print("Gotro Goose Tarantool MessagePack tests: ok");
}
