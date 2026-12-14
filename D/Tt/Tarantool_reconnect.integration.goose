import std;
import A from "../../A";
import B from "../../B";
import F from "../../F";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import http.socket;
import I from "../../I";
import os;
import S from "../../S";
import Tt from "../Tt";
import X from "../../X";

fn main() {
    var port_text: u8[>..] = [];
    assert(env("GOTRO_TARANTOOL_TEST_PORT", port_text));
    var port: i64 = 0;
    for byte in port_text {
        assert(byte >= '0' && byte <= '9');
        port = port * 10 + (byte - '0');
    }
    assert(port > 0 && port < 65536);

    var client = Tt::Client { .. };
    let connect_error = Tt::TarantoolConnect(client, "127.0.0.1", port, "", "", 1000);
    assert(connect_error.code == 0 && client.connected);
    let first_ping_error = Tt::TarantoolPing(client);
    assert(first_ping_error.code != 0 && !client.connected);
    let second_ping_error = Tt::TarantoolPing(client);
    assert(second_ping_error.code == 0 && client.connected);

    let retry_status, retry_body, retry_error = Tt::TarantoolExec(client, "SELECT retry");
    assert(retry_error.code == 0 && retry_status == 0);
    assert(retry_body == "\x81\x30\x91\x92\x2A\xA2ok");

    var query_id:   u64     = 0;
    var query_text: u8[>..] = [];
    var query_rows: i64     = 0;
    let query_count, query_error = Tt::TarantoolQuerySQLWithBinds(client, "SELECT ?", "\x91\x07") { tree, row_index =>
        let id_column, id_column_ok = Tt::TarantoolSQLResponseColumn(tree, row_index, 0);
        let text_column, text_column_ok = Tt::TarantoolSQLResponseColumn(tree, row_index, 1);
        let id_value, id_ok = S::MsgpTreeAsUInt(tree, id_column);
        let text_value, text_ok = S::MsgpTreeAsString(tree, text_column);
        assert(id_column_ok && text_column_ok && id_ok && text_ok);
        query_id = id_value;
        query_text.append(text_value);
        query_rows += 1;
    };
    assert(query_error.code == 0 && query_count == 1 && query_rows == 1);
    assert(query_id == 42 && query_text == "ok");

    var bind_entries: Tt::TarantoolBindMapEntry[1] = [
        Tt::TarantoolBindMapEntry { key: "id", value: Tt::TarantoolBindSigned(7) },
    ];
    var bind_maps: Tt::TarantoolBindMap[1] = [
        Tt::TarantoolBindMap { entries: bind_entries },
    ];
    var typed_query_rows: i64 = 0;
    let typed_query_count, typed_query_error = Tt::TarantoolQuerySQLWithMaps(client, "SELECT :id", bind_maps) { tree, row_index =>
        let id_column, id_column_ok = Tt::TarantoolSQLResponseColumn(tree, row_index, 0);
        let id_value, id_ok = S::MsgpTreeAsUInt(tree, id_column);
        assert(id_column_ok && id_ok && id_value == 42);
        typed_query_rows += 1;
    };
    assert(typed_query_error.code == 0 && typed_query_count == 1 && typed_query_rows == 1);

    let pipeline_body_1 = Tt::TarantoolSQLBody("SELECT pipeline 1");
    let pipeline_body_2 = Tt::TarantoolSQLBody("SELECT pipeline 2");
    let pipeline_body_3 = Tt::TarantoolSQLBody("SELECT pipeline 3");
    var pipeline_requests: Tt::TarantoolPipelineRequest[3] = [
        Tt::TarantoolPipelineRequest {
            request_type: 11, body: pipeline_body_1,
        },
        Tt::TarantoolPipelineRequest {
            request_type: 11, body: pipeline_body_2,
        },
        Tt::TarantoolPipelineRequest {
            request_type: 11, body: pipeline_body_3,
        },
    ];
    var pipeline_syncs:    u32[>..] = [];
    var pipeline_statuses: i64[>..] = [];
    var pipeline_values:   i64[>..] = [];
    let pipeline_error = Tt::TarantoolPipeline(client, pipeline_requests) { sync, status, body =>
        if sync == 6 { assert(body == "\x81\x30\x91\x03"); }
        else if sync == 5 { assert(body == "\x81\x30\x91\x02"); }
        else if sync == 4 { assert(body == "\x81\x30\x91\x01"); }
        else { assert(false); }
        pipeline_syncs.push(sync);
        pipeline_statuses.push(status);
        pipeline_values.push(body[3] as! i64);
    };
    assert(pipeline_error.call == "Tarantool server" && pipeline_error.code == 32770);
    assert(!client.connected && pipeline_syncs.len == 3 && pipeline_statuses.len == 3 && pipeline_values.len == 3);
    assert(pipeline_syncs[0] == 6 && pipeline_syncs[1] == 5 && pipeline_syncs[2] == 4);
    assert(pipeline_statuses[0] == 0 && pipeline_statuses[1] == 32770 && pipeline_statuses[2] == 16385);
    assert(pipeline_values[0] == 3 && pipeline_values[1] == 2 && pipeline_values[2] == 1);

    let timestamp_4, timestamp_4_ok = Tt::TarantoolBindTimestamp(1, 0);
    let timestamp_8, timestamp_8_ok = Tt::TarantoolBindTimestamp(1, 1);
    let timestamp_12, timestamp_12_ok = Tt::TarantoolBindTimestamp(-1, 0);
    assert(timestamp_4_ok && timestamp_8_ok && timestamp_12_ok);
    var nested_values: Tt::TarantoolBindValue[3] = [
        Tt::TarantoolBindText("x"),
        Tt::TarantoolBindBytes("\x00"),
        timestamp_4,
    ];
    var nested_array_bytes: u8[>..] = [];
    let nested_array, nested_array_ok = Tt::TarantoolBindArrayValue(nested_values, nested_array_bytes);
    assert(nested_array_ok);
    var nested_entries: Tt::TarantoolBindMapEntry[4] = [
        Tt::TarantoolBindMapEntry { key: "items", value: nested_array },
        Tt::TarantoolBindMapEntry { key: "timestamp_seconds", value: timestamp_12 },
        Tt::TarantoolBindMapEntry { key: "timestamp_fractional", value: timestamp_8 },
        Tt::TarantoolBindMapEntry {
            key: "extension", value: Tt::TarantoolBindMessagePackValue("\xD4\x05\xAA"),
        },
    ];
    var nested_map_bytes: u8[>..] = [];
    let nested_map, nested_map_ok = Tt::TarantoolBindMapValue(nested_entries, nested_map_bytes);
    assert(nested_map_ok);
    var profile_entries: Tt::TarantoolBindMapEntry[1] = [
        Tt::TarantoolBindMapEntry { key: "profile", value: nested_map },
    ];
    var profile_maps:       Tt::TarantoolBindMap[1] = [Tt::TarantoolBindMap { entries: profile_entries }];
    var profile_query_rows: i64                     = 0;
    let profile_query_count, profile_query_error = Tt::TarantoolQuerySQLWithMaps(
        client, "SELECT :profile", profile_maps,
    ) { tree, row_index =>
        let id_column, id_column_ok = Tt::TarantoolSQLResponseColumn(tree, row_index, 0);
        let id_value, id_ok = S::MsgpTreeAsUInt(tree, id_column);
        assert(id_column_ok && id_ok && id_value == 42);
        profile_query_rows += 1;
    };
    assert(profile_query_error.code == 0 && profile_query_count == 1 && profile_query_rows == 1);

    let space = Tt::TarantoolSpaceID(16);
    let primary = Tt::TarantoolIndexID(0);
    let tuple = "\x91\x2A";
    let key = "\x91\x01";
    let empty_operations = "\x90";
    let select_status, select_body, select_error = Tt::TarantoolSelect(client, space, primary, 0, 10, 0, key);
    let insert_status, insert_body, insert_error = Tt::TarantoolInsert(client, space, tuple);
    let replace_status, replace_body, replace_error = Tt::TarantoolReplace(client, space, tuple);
    let delete_status, delete_body, delete_error = Tt::TarantoolDelete(client, space, primary, key);
    let update_status, update_body, update_error = Tt::TarantoolUpdate(client, space, primary, key, empty_operations);
    let upsert_status, upsert_body, upsert_error = Tt::TarantoolUpsert(client, space, tuple, empty_operations);
    assert(select_error.code == 0 && select_status == 0 && select_body == "\x80");
    assert(insert_error.code == 0 && insert_status == 0 && insert_body == "\x80");
    assert(replace_error.code == 0 && replace_status == 0 && replace_body == "\x80");
    assert(delete_error.code == 0 && delete_status == 0 && delete_body == "\x80");
    assert(update_error.code == 0 && update_status == 0 && update_body == "\x80");
    assert(upsert_status == 0 && upsert_error.call == "Tarantool response sync");
    assert(upsert_body.len == 0 && !client.connected);

    var retry_client = Tt::Client { .. };
    let initial_connect_error = Tt::TarantoolConnect(retry_client, "127.0.0.1", port, "", "", 1000);
    assert(initial_connect_error.code != 0 && !retry_client.connected);
    let unsent_ping_error = Tt::TarantoolPing(retry_client);
    assert(unsent_ping_error.code == 0 && retry_client.connected);

    let _, _, invalid_attempts_error = Tt::TarantoolExecuteWithAttempts(
        retry_client, "SELECT retry limit", "\x90", 0,
    );
    assert(invalid_attempts_error.code != 0 && retry_client.connected);
    let _, _, limited_attempts_error = Tt::TarantoolExecuteWithAttempts(
        retry_client, "SELECT retry limit", "\x90", 2,
    );
    assert(limited_attempts_error.call == "Tarantool server");
    assert(limited_attempts_error.code == 16385 && !retry_client.connected);

    let extra_retry_status, extra_retry_body, extra_retry_error = Tt::TarantoolExecuteWithAttempts(
        retry_client, "SELECT retry extra", "\x90", 4,
    );
    assert(extra_retry_error.code == 0 && extra_retry_status == 0);
    assert(extra_retry_body == "\x81\x30\x91\x92\x2A\xA2ok");

    Tt::TarantoolClose(client);
    let closed_ping_error = Tt::TarantoolPing(client);
    assert(closed_ping_error.code != 0 && !client.connected);
    Tt::TarantoolClose(retry_client);
    let retry_closed_ping_error = Tt::TarantoolPing(retry_client);
    assert(retry_closed_ping_error.code != 0 && !retry_client.connected);
    print("Gotro Goose Tarantool reconnect integration test: ok");
}
