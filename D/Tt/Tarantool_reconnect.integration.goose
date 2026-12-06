import std;
import A from "../../A";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import http.socket;
import os;
import S from "../../S";
import Tt from "../Tt";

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

    let sql_status, sql_body, sql_error = Tt::TarantoolExecute(client, "SELECT ?", "\x91\x07");
    assert(sql_error.code == 0 && sql_status == 0);
    let sql_tree, sql_tree_ok = Tt::TarantoolSQLResponseTree(sql_body);
    let sql_rows, sql_rows_ok = Tt::TarantoolSQLResponseRows(sql_tree);
    let sql_row, sql_row_ok = Tt::TarantoolSQLResponseRow(sql_tree, 0);
    let id_column, id_column_ok = Tt::TarantoolSQLResponseColumn(sql_tree, 0, 0);
    let text_column, text_column_ok = Tt::TarantoolSQLResponseColumn(sql_tree, 0, 1);
    assert(sql_tree_ok && sql_rows_ok && sql_row_ok && id_column_ok && text_column_ok);
    let id_value = sql_tree.nodes[id_column].value;
    let text_value = sql_tree.nodes[text_column].value;
    assert(sql_tree.nodes[sql_rows].value.kind == S::MSGP_ARRAY);
    assert(id_value.kind == S::MSGP_UINT && id_value.unsigned == 42);
    assert(text_value.kind == S::MSGP_STRING);
    assert(sql_tree.source[text_value.bytes_start..text_value.bytes_start + text_value.bytes_len] == "ok");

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

    Tt::TarantoolClose(client);
    let closed_ping_error = Tt::TarantoolPing(client);
    assert(closed_ping_error.code != 0 && !client.connected);
    Tt::TarantoolClose(retry_client);
    let retry_closed_ping_error = Tt::TarantoolPing(retry_client);
    assert(retry_closed_ping_error.code != 0 && !retry_client.connected);
    print("Gotro Goose Tarantool reconnect integration test: ok");
}
