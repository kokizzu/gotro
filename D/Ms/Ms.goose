import std;
import http from "github.com/kaitk/goose-http@v0.5.10";
import tls from "github.com/kaitk/goose-tls@v0.0.6";
import http.client;
import S from "../../S";
import T from "../../T";

namespace Ms;

const MeiliDefaultPollIntervalMs: i64 = 50;
const MeiliMaxIndexUIDBytes:      i64 = 400;

fn meili_no_error() -> http::Error {
    return http::Error { call: "", code: 0 };
}

fn meili_error(call: const u8[:], code: i64 = 22) -> http::Error {
    return http::Error { call: call, code: code };
}

fn MeiliIndexUIDValid(index: const u8[:]) -> bool {
    if index.len == 0 || index.len > MeiliMaxIndexUIDBytes { return false; }
    for byte in index {
        let alpha = (byte >= 'a' && byte <= 'z') || (byte >= 'A' && byte <= 'Z');
        let digit = byte >= '0' && byte <= '9';
        if !alpha && !digit && byte != '_' && byte != '-' { return false; }
    }
    return true;
}

fn meili_url(base_url: const u8[:], path: const u8[:]) -> u8[>..] {
    var end = base_url.len;
    while end > 0 && base_url[end - 1] == '/' { end -= 1; }
    var result: u8[>..] = [];
    result.append(base_url[..end]);
    if path.len == 0 || path[0] != '/' { result.push('/'); }
    result.append(path);
    return result;
}

fn meili_request(session: http::Session&, method: const u8[:], url: const u8[:], api_key: const u8[:], request_body: const u8[:]) -> http::ClientResponse, http::Error {
    return http::request(session, method, url) { req =>
        if api_key.len > 0 { http::bearer(req, api_key); }
        if request_body.len > 0 { http::body(req, "application/json", request_body); }
    };
}

fn MeiliStatusError(response: const http::ClientResponse&, expected_status: i64, call: const u8[:]) -> http::Error {
    if response.status == expected_status { return meili_no_error(); }
    return meili_error(call, if response.status == 0 { 22 } else { response.status });
}

// SearchRaw sends a caller-encoded SearchRequest and returns the untouched JSON
// response. The caller owns the reusable HTTP session and encodes any dynamic
// fields that Go's SearchRequest normally provides.
fn MeiliSearchRaw(session: http::Session&, base_url: const u8[:], api_key: const u8[:], index: const u8[:], request_json: const u8[:]) -> http::ClientResponse, http::Error {
    if !MeiliIndexUIDValid(index) { return http::ClientResponse { .. }, meili_error("Meilisearch index UID"); }
    if request_json.len == 0 { return http::ClientResponse { .. }, meili_error("Meilisearch search JSON"); }
    let path = str("/indexes/", index, "/search");
    return meili_request(session, "POST", meili_url(base_url, path), api_key, request_json);
}

// MeiliQueryJSON mirrors the Go Query helper's error behavior while accepting
// the SearchRequest as caller-encoded JSON. MeiliSearchRaw remains available
// when a caller needs to inspect non-success response bodies and statuses.
fn MeiliQueryJSON(session: http::Session&, base_url: const u8[:], api_key: const u8[:], index: const u8[:], request_json: const u8[:]) -> http::ClientResponse, http::Error {
    let response, request_error = MeiliSearchRaw(session, base_url, api_key, index, request_json);
    if request_error.code != 0 { return response, request_error; }
    let status_error = MeiliStatusError(response, 200, "Meilisearch Search status");
    return response, status_error;
}

// MeiliAddDocumentsRaw submits a JSON array of documents and returns the
// asynchronous TaskInfo response with HTTP status 202.
fn MeiliAddDocumentsRaw(session: http::Session&, base_url: const u8[:], api_key: const u8[:], index: const u8[:], documents_json: const u8[:]) -> http::ClientResponse, http::Error {
    if !MeiliIndexUIDValid(index) { return http::ClientResponse { .. }, meili_error("Meilisearch index UID"); }
    if documents_json.len == 0 { return http::ClientResponse { .. }, meili_error("Meilisearch documents JSON"); }
    let path = str("/indexes/", index, "/documents");
    return meili_request(session, "POST", meili_url(base_url, path), api_key, documents_json);
}

fn meili_append_json_string(output: u8[>..]&, value: const u8[:]) {
    let hex = "0123456789abcdef";
    output.push('"');
    for byte in value {
        if byte == '"' { output.append("\\\""); }
        else if byte == '\\' { output.append("\\\\"); }
        else if byte == '\n' { output.append("\\n"); }
        else if byte == '\r' { output.append("\\r"); }
        else if byte == '\t' { output.append("\\t"); }
        else if byte < 0x20 {
            output.append("\\u00");
            output.push(hex[(byte >> 4) as! i64]);
            output.push(hex[(byte & 0x0F) as! i64]);
        } else { output.push(byte); }
    }
    output.push('"');
}

fn MeiliCreateIndexJSON(index: const u8[:], primary_key: const u8[:]) -> u8[>..], bool {
    if !MeiliIndexUIDValid(index) { return [], false; }
    var result: u8[>..] = [];
    result.append("{\"uid\":");
    meili_append_json_string(result, index);
    result.append(",\"primaryKey\":");
    meili_append_json_string(result, primary_key);
    result.push('}');
    return result, true;
}

fn MeiliCreateIndex(session: http::Session&, base_url: const u8[:], api_key: const u8[:], index: const u8[:], primary_key: const u8[:]) -> http::ClientResponse, http::Error {
    let body, valid = MeiliCreateIndexJSON(index, primary_key);
    if !valid { return http::ClientResponse { .. }, meili_error("Meilisearch index UID"); }
    return meili_request(session, "POST", meili_url(base_url, "/indexes"), api_key, body);
}

fn MeiliRankingRulesJSON(rules: const u8[:][:]) -> u8[>..] {
    var result: u8[>..] = [];
    result.push('[');
    for index in rules.len {
        if index > 0 { result.push(','); }
        meili_append_json_string(result, rules[index]);
    }
    result.push(']');
    return result;
}

fn MeiliUpdateRankingRules(session: http::Session&, base_url: const u8[:], api_key: const u8[:], index: const u8[:], rules: const u8[:][:]) -> http::ClientResponse, http::Error {
    if !MeiliIndexUIDValid(index) { return http::ClientResponse { .. }, meili_error("Meilisearch index UID"); }
    let path = str("/indexes/", index, "/settings/ranking-rules");
    return meili_request(session, "PUT", meili_url(base_url, path), api_key, MeiliRankingRulesJSON(rules));
}

fn MeiliTaskUID(task_json: const u8[:]) -> i64, bool {
    var tree = S::JsonTree { .. };
    if !S::JsonParseTree(tree, task_json) { return 0, false; }
    let root = S::JsonTreeRoot(tree);
    let task_uid, task_uid_ok = S::JsonTreeAsInt(S::JsonTreeMember(root, "taskUid"));
    if task_uid_ok && task_uid >= 0 { return task_uid, true; }
    let uid, uid_ok = S::JsonTreeAsInt(S::JsonTreeMember(root, "uid"));
    if uid_ok && uid >= 0 { return uid, true; }
    return 0, false;
}

fn MeiliTaskStatus(task_json: const u8[:]) -> u8[>..], bool {
    var tree = S::JsonTree { .. };
    if !S::JsonParseTree(tree, task_json) { return [], false; }
    let status, valid = S::JsonTreeAsString(S::JsonTreeMember(S::JsonTreeRoot(tree), "status"));
    if !valid { return [], false; }
    var result: u8[>..] = [];
    result.append(status);
    return result, true;
}

fn MeiliGetTask(session: http::Session&, base_url: const u8[:], api_key: const u8[:], task_uid: i64) -> http::ClientResponse, http::Error {
    if task_uid < 0 { return http::ClientResponse { .. }, meili_error("Meilisearch task UID"); }
    let path = str("/tasks/", task_uid);
    return meili_request(session, "GET", meili_url(base_url, path), api_key, "");
}

// MeiliWaitForTask checks immediately, then polls while a task is enqueued or
// processing. max_polls == 0 matches the Go SDK's unbounded wait; otherwise a
// still-running task returns call="task timeout" after that many pending reads.
fn MeiliWaitForTask(session: http::Session&, base_url: const u8[:], api_key: const u8[:], task_uid: i64, interval_ms: i64 = MeiliDefaultPollIntervalMs, max_polls: i64 = 0) -> http::ClientResponse, http::Error {
    if interval_ms < 0 || max_polls < 0 { return http::ClientResponse { .. }, meili_error("Meilisearch task wait options"); }
    let interval = if interval_ms == 0 { MeiliDefaultPollIntervalMs } else { interval_ms };
    var pending_reads = 0;
    while true {
        let response, request_error = MeiliGetTask(session, base_url, api_key, task_uid);
        if request_error.code != 0 { return response, request_error; }
        let status_error = MeiliStatusError(response, 200, "Meilisearch GetTask status");
        if status_error.code != 0 { return response, status_error; }
        let status, valid = MeiliTaskStatus(response.body);
        if !valid { return response, meili_error("Meilisearch task status JSON"); }
        if status != "enqueued" && status != "processing" { return response, meili_no_error(); }
        pending_reads += 1;
        if max_polls > 0 && pending_reads >= max_polls { return response, meili_error("task timeout", 110); }
        T::Sleep(interval * 1000000);
    }
    return http::ClientResponse { .. }, meili_error("unreachable");
}

// MeiliUpsertOneJSON mirrors the Go helper: submit documents, then return the
// final task response. Documents must already be JSON because Goose has no
// runtime map[string]any equivalent.
fn MeiliUpsertOneJSON(session: http::Session&, base_url: const u8[:], api_key: const u8[:], index: const u8[:], documents_json: const u8[:]) -> http::ClientResponse, http::Error {
    let accepted, request_error = MeiliAddDocumentsRaw(session, base_url, api_key, index, documents_json);
    if request_error.code != 0 { return accepted, request_error; }
    let status_error = MeiliStatusError(accepted, 202, "Meilisearch AddDocuments status");
    if status_error.code != 0 { return accepted, status_error; }
    let task_uid, valid = MeiliTaskUID(accepted.body);
    if !valid { return accepted, meili_error("Meilisearch AddDocuments task UID"); }
    return MeiliWaitForTask(session, base_url, api_key, task_uid);
}

// MeiliMigrateMeilisearch follows the Go helper's create/wait and ranking-rules
// update/wait sequence, returning the final asynchronous task response.
fn MeiliMigrateMeilisearch(session: http::Session&, base_url: const u8[:], api_key: const u8[:], index: const u8[:], primary_key: const u8[:], rules: const u8[:][:]) -> http::ClientResponse, http::Error {
    let created, create_error = MeiliCreateIndex(session, base_url, api_key, index, primary_key);
    if create_error.code != 0 { return created, create_error; }
    let create_status_error = MeiliStatusError(created, 202, "Meilisearch CreateIndex status");
    if create_status_error.code != 0 { return created, create_status_error; }
    let create_uid, create_uid_ok = MeiliTaskUID(created.body);
    if !create_uid_ok { return created, meili_error("Meilisearch CreateIndex task UID"); }
    let _, wait_create_error = MeiliWaitForTask(session, base_url, api_key, create_uid);
    if wait_create_error.code != 0 { return http::ClientResponse { .. }, wait_create_error; }

    let updated, update_error = MeiliUpdateRankingRules(session, base_url, api_key, index, rules);
    if update_error.code != 0 { return updated, update_error; }
    let update_status_error = MeiliStatusError(updated, 202, "Meilisearch UpdateRankingRules status");
    if update_status_error.code != 0 { return updated, update_status_error; }
    let update_uid, update_uid_ok = MeiliTaskUID(updated.body);
    if !update_uid_ok { return updated, meili_error("Meilisearch UpdateRankingRules task UID"); }
    return MeiliWaitForTask(session, base_url, api_key, update_uid);
}

fn MeiliClose(session: http::Session&) {
    http::free(session);
}
