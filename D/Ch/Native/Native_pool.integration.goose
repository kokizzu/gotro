import std;
import A from "../../../A";
import B from "../../../B";
import F from "../../../F";
import I from "../../../I";
import L from "../../../L";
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
    var port_text: u8[>..] = [];
    assert(env("GOTRO_CLICKHOUSE_NATIVE_POOL_PORT", port_text));
    var port: i64 = 0;
    for byte in port_text {
        assert(byte >= '0' && byte <= '9');
        port = port * 10 + (byte - '0');
    }
    assert(port > 0 && port < 65536);

    let replies, mailbox_error = http::mail_open(8, 256);
    assert(mailbox_error.code == 0);
    let pool, pool_ok = Native::ClickHouseNativePoolOpen(
        false, Native::ClickHouseNativePoolNoCompression,
        "127.0.0.1", port, "default", "default", "", [], 2, 8, 1000,
    );
    assert(pool_ok);
    assert(Native::ClickHouseNativePoolSend(pool, http::address(replies, 1), "SELECT 42") == http::SENT);
    assert(Native::ClickHouseNativePoolSend(pool, http::address(replies, 2), "SELECT 42") == http::SENT);
    assert(Native::ClickHouseNativePoolSend(pool, http::address(replies, 3), "SELECT 42") == http::SENT);

    var received = 0;
    var successful = 0;
    while received < 3 {
        assert(http::mail_wait(replies, 5000));
        received += http::mail_take(replies) { key, tag, bytes =>
            assert(key >= 1 && key <= 3);
            assert(tag == 0 && bytes.len == 0);
            successful++;
        };
    }
    assert(successful == 3);
    Native::ClickHouseNativePoolClose(pool);
    http::mail_close(replies);
    print("Gotro Goose ClickHouse native pool mailbox integration test: ok");
}
