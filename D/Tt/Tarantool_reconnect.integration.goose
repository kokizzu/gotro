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
