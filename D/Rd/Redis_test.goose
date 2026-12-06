import std;
import A from "../../A";
import binary;
import base64;
import dictionary;
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import http.socket;
import json;
import M from "../../M";
import os;
import S from "../../S";
import Rd from "../Rd";

fn main() {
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
