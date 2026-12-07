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
