import std;
import http from "github.com/kaitk/goose-http@v0.5.10";
import tls from "github.com/kaitk/goose-tls@v0.0.6";
import http.client;
import S from "../../S";
import T from "../../T";
import X from "../../X";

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

fn meili_any_map_keys_are_strings(value: X::Any&) -> bool {
    if X::AnyKind(value) != X::AnyKindMap { return false; }
    let count, count_valid = X::AnyMapLen(value);
    if !count_valid { return false; }
    for index in count {
        let key, _, entry_valid = X::AnyMapEntry(value, index);
        if !entry_valid { return false; }
        let _, key_is_string = X::AnyAsString(key);
        if !key_is_string { return false; }
    }
    return true;
}

// meili_query_any_json applies the Go SDK's Search(query, request) mutations:
// a non-empty query replaces q, an absent q becomes empty, and indexUid is
// cleared because the index is already supplied by the request path.
fn meili_query_any_json(query: const u8[:], search_request: X::Any&) -> u8[>..], bool {
    if !meili_any_map_keys_are_strings(search_request) { return [], false; }
    if query.len > 0 {
        var query_value = X::AnyString(query);
        if !X::AnyMapSetString(search_request, "q", query_value) { return [], false; }
    } else {
        let existing_query, query_found = X::AnyMapGetString(search_request, "q");
        if !query_found {
            var empty_query = X::AnyString("");
            if !X::AnyMapSetString(search_request, "q", empty_query) { return [], false; }
        } else {
            let _, query_is_string = X::AnyAsString(existing_query);
            if !query_is_string { return [], false; }
        }
    }
    let hybrid, hybrid_found = X::AnyMapGetString(search_request, "hybrid");
    if !hybrid_found {
        var empty_hybrid = X::AnyNull();
        if !X::AnyMapSetString(search_request, "hybrid", empty_hybrid) { return [], false; }
    } else {
        let hybrid_kind = X::AnyKind(hybrid);
        if hybrid_kind != X::AnyKindNil && hybrid_kind != X::AnyKindMap { return [], false; }
    }
    X::AnyMapDeleteString(search_request, "indexUid");
    return X::AnyMapToJson(search_request);
}

// MeiliQueryAny mirrors Go Query(index, query, *SearchRequest) using a mutable
// X::Any map for request fields, including the SDK's q and indexUid mutations.
fn MeiliQueryAny(session: http::Session&, base_url: const u8[:], api_key: const u8[:], index: const u8[:], query: const u8[:], search_request: X::Any&) -> http::ClientResponse, http::Error {
    let request_json, request_valid = meili_query_any_json(query, search_request);
    if !request_valid { return http::ClientResponse { .. }, meili_error("Meilisearch search input"); }
    return MeiliQueryJSON(session, base_url, api_key, index, request_json);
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

// meili_documents_any_json validates Go's A.MSX shape: a nil or array root
// containing only string-keyed maps or nil entries, then emits compact JSON.
fn meili_documents_any_json(documents: X::Any&) -> u8[>..], bool {
    let kind = X::AnyKind(documents);
    if kind == X::AnyKindNil { return "null", true; }
    if kind != X::AnyKindArray { return [], false; }
    let count, count_valid = X::AnyArrayLen(documents);
    if !count_valid { return [], false; }
    for index in count {
        let item, item_valid = X::AnyArrayAt(documents, index);
        if !item_valid { return [], false; }
        let item_kind = X::AnyKind(item);
        if item_kind == X::AnyKindMap {
            if !meili_any_map_keys_are_strings(item) { return [], false; }
            let _, map_valid = X::AnyMapToJson(item);
            if !map_valid { return [], false; }
        } else if item_kind != X::AnyKindNil { return [], false; }
    }
    return X::AnyToJson(documents);
}

// MeiliUpsertOneAny mirrors Go UpsertOne(index, A.MSX) while validating the
// dynamic array's map-or-nil element shape before handing it to the JSON path.
fn MeiliUpsertOneAny(session: http::Session&, base_url: const u8[:], api_key: const u8[:], index: const u8[:], documents: X::Any&) -> http::ClientResponse, http::Error {
    let documents_json, documents_valid = meili_documents_any_json(documents);
    if !documents_valid { return http::ClientResponse { .. }, meili_error("Meilisearch documents input"); }
    return MeiliUpsertOneJSON(session, base_url, api_key, index, documents_json);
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
