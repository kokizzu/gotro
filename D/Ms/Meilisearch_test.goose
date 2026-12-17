import std;
import A from "../../A";
import base64;
import dictionary;
import F from "../../F";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import tls from "github.com/kaitk/goose-tls@v0.0.6";
import http.client;
import json;
import L from "../../L";
import Ms from ".";
import os;
import S from "../../S";
import T from "../../T";

fn main() {
    assert(Ms::MeiliIndexUIDValid("songs") && Ms::MeiliIndexUIDValid("Songs_2026-12"));
    assert(!Ms::MeiliIndexUIDValid("") && !Ms::MeiliIndexUIDValid("songs/archive"));
    var max_index: u8[>..] = [];
    for _ in 400 { max_index.push('a'); }
    var long_index: u8[>..] = [];
    for _ in 401 { long_index.push('a'); }
    assert(Ms::MeiliIndexUIDValid(max_index));
    assert(!Ms::MeiliIndexUIDValid(long_index));

    assert(Ms::meili_url("http://127.0.0.1:7700", "/indexes") == "http://127.0.0.1:7700/indexes");
    assert(Ms::meili_url("http://127.0.0.1:7700/", "tasks/42") == "http://127.0.0.1:7700/tasks/42");
    let create_body, create_ok = Ms::MeiliCreateIndexJSON("songs", "id");
    assert(create_ok && create_body == "{\"uid\":\"songs\",\"primaryKey\":\"id\"}");
    var escaped_key: u8[>..] = "title";
    escaped_key.push('"');
    escaped_key.push('\\');
    escaped_key.push('\n');
    escaped_key.push(1);
    escaped_key.append("世界");
    let escaped_body, escaped_ok = Ms::MeiliCreateIndexJSON("songs", escaped_key);
    assert(escaped_ok && escaped_body == "{\"uid\":\"songs\",\"primaryKey\":\"title\\\"\\\\\\n\\u0001世界\"}");
    let _, invalid_create_ok = Ms::MeiliCreateIndexJSON("bad/index", "id");
    assert(!invalid_create_ok);

    let rules = Ms::MeiliRankingRulesJSON(["words", "typo", "title\"first"]);
    assert(rules == "[\"words\",\"typo\",\"title\\\"first\"]");
    assert(Ms::MeiliRankingRulesJSON([]) == "[]");

    let add_task_uid, add_task_ok = Ms::MeiliTaskUID("{\"taskUid\":42,\"status\":\"enqueued\"}");
    let task_uid, task_uid_ok = Ms::MeiliTaskUID("{\"uid\":43,\"status\":\"succeeded\"}");
    let _, bad_task_uid_ok = Ms::MeiliTaskUID("{\"taskUid\":-1}");
    assert(add_task_ok && add_task_uid == 42 && task_uid_ok && task_uid == 43 && !bad_task_uid_ok);
    let task_status, task_status_ok = Ms::MeiliTaskStatus("{\"status\":\"processing\"}");
    let failed_status, failed_status_ok = Ms::MeiliTaskStatus("{\"status\":\"failed\"}");
    let canceled_status, canceled_status_ok = Ms::MeiliTaskStatus("{\"status\":\"canceled\"}");
    let _, missing_status_ok = Ms::MeiliTaskStatus("{\"taskUid\":42}");
    assert(task_status_ok && task_status == "processing");
    assert(failed_status_ok && failed_status == "failed");
    assert(canceled_status_ok && canceled_status == "canceled" && !missing_status_ok);

    let ok_response = http::ClientResponse { status: 202, .. };
    let bad_response = http::ClientResponse { status: 400, .. };
    assert(Ms::MeiliStatusError(ok_response, 202, "test").code == 0);
    assert(Ms::MeiliStatusError(bad_response, 202, "test").code == 400);

    var fields:  u8[>..] = [];
    var payload: u8[>..] = [];
    var req = http::ClientRequest { lines: fields, payload: payload };
    http::bearer(req, "master-key");
    http::body(req, "application/json", "{\"q\":\"test\"}");
    let url_text = Ms::meili_url("http://127.0.0.1:7700", "/indexes/songs/search");
    let url, url_ok = http::parse_url(url_text);
    assert(url_ok);
    var wire: u8[>..] = [];
    http::write_request(wire, "POST", url, req);
    assert(find(wire, "POST /indexes/songs/search HTTP/1.1\r\n") == 0);
    assert(find(wire, "Authorization: Bearer master-key\r\n") >= 0);
    assert(find(wire, "Content-Type: application/json\r\n") >= 0);
    assert(find(wire, "\r\n\r\n{\"q\":\"test\"}") >= 0);

    var invalid_fields:  u8[>..] = [];
    var invalid_payload: u8[>..] = [];
    var invalid_req = http::ClientRequest { lines: invalid_fields, payload: invalid_payload };
    http::bearer(invalid_req, "bad\r\nkey");
    assert(invalid_req.refused == "header");

    print("Gotro Goose Meilisearch REST tests: ok");
}
