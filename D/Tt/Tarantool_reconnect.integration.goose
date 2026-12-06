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
