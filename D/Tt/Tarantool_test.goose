import std;
import A from "../../A";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import http.socket;
import json;
import S from "../../S";
import Tt from "../Tt";

fn main() {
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
    let status, response_body, response_ok = Tt::TarantoolResponseParts(response_payload);
    assert(response_ok && status == 0);
    assert(response_body == "\x81\x30\x91\x01");
    let error_payload = "\x82\x00\xCE\x00\x00\x80\x02\x01\xCE\x00\x00\x00\x02\x80";
    let error_status, error_body, error_ok = Tt::TarantoolResponseParts(error_payload);
    assert(error_ok && error_status == 32770 && error_body == "\x80");
    let truncated_payload = "\x82\x00\xCE\x00\x00";
    let _, _, truncated_ok = Tt::TarantoolResponseParts(truncated_payload);
    assert(!truncated_ok);
    let trailing_payload = "\x82\x00\xCE\x00\x00\x00\x00\x01\xCE\x00\x00\x00\x01\x80\x00";
    let _, _, trailing_ok = Tt::TarantoolResponseParts(trailing_payload);
    assert(!trailing_ok);

    print("Gotro Goose Tarantool MessagePack tests: ok");
}
