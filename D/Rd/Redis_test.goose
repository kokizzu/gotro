import std;
import A from "../../A";
import B from "../../B";
import binary;
import base64;
import dictionary;
import F from "../../F";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import http.socket;
import I from "../../I";
import json;
import M from "../../M";
import os;
import S from "../../S";
import X from "../../X";
import Rd from "../Rd";

fn main() {
    assert(Rd::Product() == "Rd");
    var close_session = Rd::RedisSession { .. };
    Rd::Close(close_session);
    assert(close_session.closed);
    Rd::Close(close_session);
    assert(close_session.closed);
    let closed_error = Rd::RedisEnsureConnected(close_session);
    assert(closed_error.call == "Redis session is closed" && closed_error.code != 0);

    var compatibility_close_session = Rd::RedisSession { .. };
    Rd::RedisClose(compatibility_close_session);
    assert(compatibility_close_session.closed);
    assert(Rd::RedisHashSlot("123456789") == 12739);
    assert(Rd::RedisHashSlot("account:{user1000}:following") == Rd::RedisHashSlot("account:{user1000}:followers"));
    assert(Rd::RedisHashSlot("{}foo") != Rd::RedisHashSlot("foo"));

    let moved_kind, moved_slot, moved_host, moved_port, moved_ok = Rd::RedisParseRedirection(
        "MOVED 3999 127.0.0.1:6381", "seed.example",
    );
    assert(moved_ok && moved_kind == Rd::RedisRedirectMoved);
    assert(moved_slot == 3999 && moved_host == "127.0.0.1" && moved_port == 6381);

    let ask_kind, ask_slot, ask_host, ask_port, ask_ok = Rd::RedisParseRedirection(
        "ASK 0 [::1]:6382", "seed.example",
    );
    assert(ask_ok && ask_kind == Rd::RedisRedirectAsk);
    assert(ask_slot == 0 && ask_host == "::1" && ask_port == 6382);

    let empty_host_kind, _, empty_host, empty_host_port, empty_host_ok = Rd::RedisParseRedirection(
        "MOVED 16383 :6383", "seed.example",
    );
    assert(empty_host_ok && empty_host_kind == Rd::RedisRedirectMoved);
    assert(empty_host == "seed.example" && empty_host_port == 6383);

    let _, _, _, _, bad_slot_ok = Rd::RedisParseRedirection("MOVED 16384 node:6381", "seed");
    let _, _, _, _, bad_port_ok = Rd::RedisParseRedirection("ASK 2 node:65536", "seed");
    let _, _, _, _, malformed_ok = Rd::RedisParseRedirection("MOVED nope node:6381", "seed");
    let _, _, _, _, trailing_ok = Rd::RedisParseRedirection("ASK 2 node:6381 extra", "seed");
    assert(!bad_slot_ok && !bad_port_ok && !malformed_ok && !trailing_ok);

    var basic_args: const u8[:][>..] = ["SET", "k", "a"];
    let basic_request, basic_ok = Rd::RedisCommandRequest(basic_args);
    assert(basic_ok);
    assert(basic_request == "*3\r\n$3\r\nSET\r\n$1\r\nk\r\n$1\r\na\r\n");

    var binary_args: const u8[:][>..] = ["SET", "key", "\x00\r\n"];
    let binary_request, binary_ok = Rd::RedisCommandRequest(binary_args);
    assert(binary_ok);
    assert(binary_request == "*3\r\n$3\r\nSET\r\n$3\r\nkey\r\n$3\r\n\x00\r\n\r\n");

    var no_args: const u8[:][>..] = [];
    let invalid_request, invalid_ok = Rd::RedisCommandRequest(no_args);
    assert(!invalid_ok && invalid_request.len == 0);
    print("Gotro Goose Redis RESP tests: ok");
}
