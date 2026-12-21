import std;
import A from "../A";
import B from "../B";
import dictionary;
import F from "../F";
import I from "../I";
import http from "github.com/kaitk/goose-http@v0.5.10";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import json;
import L from "../L";
import M from "../M";
import S from "../S";
import W2 from ".";
import X from "../X";
import W2Http from "./http";

fn main() {
    let request, status = http::parse(
        "POST /items/42?tab=active HTTP/1.1\r\nHost: example.test\r\nReferer: https://ref.example/\r\n\r\n",
    );
    assert(status == 200);
    let session_values, session_values_valid = X::AnyFromJson(
        "{\"email\":\"ada@example.test\",\"id\":\"7\",\"role\":\"admin\"}",
    );
    assert(session_values_valid);
    var session = W2::SessionState {
        UserAgent:         "Agent/1",
        IpAddress:         "192.0.2.5",
        Key:               "token",
        Values:            copy(session_values),
        Changed:           false,
        PersistTTLSeconds: 0,
    };
    let posts, posts_valid = X::AnyFromJson("{\"a\":\"one\",\"pass\":\"secret\",\"z\":\"last\"}");
    assert(posts_valid);

    let session_inline, session_inline_valid = W2::SessionString(session);
    let session_newline, session_newline_valid = W2::SessionNewlineString(session);
    assert(session_inline_valid && session_inline == "email ada@example.test | id 7 | role admin | ");
    assert(session_newline_valid && session_newline == "email ada@example.test\n\tid 7\n\trole admin\n\t");
    assert(W2::SessionHeaderString(session) == "7\n\tUserAgent: Agent/1\n\tSessionKey: token");
    var webmasters = dictionary<const u8[:], const u8[:]> {};
    webmasters.insert("ada@example.test", "site team");
    assert(W2::SessionIsWebMaster(session, webmasters));
    var other_webmasters = dictionary<const u8[:], const u8[:]> {};
    other_webmasters.insert("other@example.test", "site team");
    assert(!W2::SessionIsWebMaster(session, other_webmasters));
    var empty_webmaster = dictionary<const u8[:], const u8[:]> {};
    empty_webmaster.insert("ada@example.test", "");
    assert(!W2::SessionIsWebMaster(session, empty_webmaster));

    let request_log, request_log_valid = W2::RequestLogStr(request, session, posts);
    let expected_log = str(
        "192.0.2.5 | 7\n\tUserAgent: Agent/1\n\tSessionKey: token\n",
        "Referrer: https://ref.example/\nPOST /items/42\n\ta one\n\tpass ******\n\tz last\n\t",
        "\nSession:\n\temail ada@example.test\n\tid 7\n\trole admin\n\t",
    );
    assert(request_log_valid && request_log == expected_log);

    let request_debug, request_debug_valid = W2::RequestDebugStr(
        request, session, posts, "Inventory", "2026-12-21 17:00:00",
    );
    let expected_debug = str(
        "192.0.2.5\n<br/>Agent/1\n<br/>Inventory\n<br/>2026-12-21 17:00:00\n<br/>",
        "POST /items/42\n<br/>Session: email ada@example.test | id 7 | role admin | ",
        "\n<br/>a one | pass ****** | z last | \n<br/>\n<br/>",
    );
    assert(request_debug_valid && request_debug == expected_debug);

    let request_html, request_html_valid = W2::RequestHtmlStr(request, session, "2026-12-21 17:00:00");
    let expected_html = str(
        "Request Path: /items/42?tab=active\n<br/>Server Time: 2026-12-21 17:00:00",
        "\n<br/>Session: email ada@example.test | id 7 | role admin | \n<br/>",
    );
    assert(request_html_valid && request_html == expected_html);

    var empty_session = W2::SessionState {
        Values:            X::AnyNull(),
        Changed:           false,
        PersistTTLSeconds: 0,
        ..
    };
    let empty_session_text, empty_session_valid = W2::SessionString(empty_session);
    assert(empty_session_valid && empty_session_text.len == 0);
    var invalid_session = W2::SessionState {
        Values:            X::AnyInt(1),
        Changed:           false,
        PersistTTLSeconds: 0,
        ..
    };
    let _, invalid_session_valid = W2::SessionString(invalid_session);
    assert(!invalid_session_valid);

    print("Gotro Goose W request diagnostic tests: ok");
}
