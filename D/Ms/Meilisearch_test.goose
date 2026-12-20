import std;
import A from "../../A";
import base64;
import B from "../../B";
import dictionary;
import F from "../../F";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import tls from "github.com/kaitk/goose-tls@v0.0.6";
import http.client;
import I from "../../I";
import json;
import L from "../../L";
import Ms from ".";
import os;
import S from "../../S";
import T from "../../T";
import X from "../../X";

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

    var search_request, search_request_ok = X::AnyMapFromJson("{\"q\":\"old\",\"limit\":2,\"indexUid\":\"wrong\"}");
    assert(search_request_ok);
    let search_json, search_json_ok = Ms::meili_query_any_json("new", search_request);
    assert(search_json_ok && search_json == "{\"hybrid\":null,\"limit\":2,\"q\":\"new\"}");
    let updated_query, updated_query_found = X::AnyMapGetString(search_request, "q");
    let updated_query_text, updated_query_is_string = X::AnyAsString(updated_query);
    let _, stale_index_uid_found = X::AnyMapGetString(search_request, "indexUid");
    assert(updated_query_found && updated_query_is_string && updated_query_text == "new" && !stale_index_uid_found);

    var default_query, default_query_ok = X::AnyMapFromJson("{\"limit\":2}");
    assert(default_query_ok);
    let default_query_json, default_query_json_ok = Ms::meili_query_any_json("", default_query);
    assert(default_query_json_ok && default_query_json == "{\"hybrid\":null,\"limit\":2,\"q\":\"\"}");
    var invalid_query_type, invalid_query_type_ok = X::AnyMapFromJson("{\"q\":2}");
    let _, invalid_query_type_json_ok = Ms::meili_query_any_json("", invalid_query_type);
    assert(invalid_query_type_ok && !invalid_query_type_json_ok);
    var invalid_hybrid, invalid_hybrid_ok = X::AnyMapFromJson("{\"hybrid\":2}");
    let _, invalid_hybrid_json_ok = Ms::meili_query_any_json("", invalid_hybrid);
    assert(invalid_hybrid_ok && !invalid_hybrid_json_ok);
    var non_string_key_builder = X::AnyMapBegin();
    var non_string_key_value = X::AnyInt(1);
    assert(X::AnyMapAppendInt(non_string_key_builder, 1, non_string_key_value));
    var non_string_key_search = X::AnyMapFinish(non_string_key_builder);
    let _, non_string_key_search_ok = Ms::meili_query_any_json("new", non_string_key_search);
    assert(!non_string_key_search_ok);
    var invalid_search, invalid_search_ok = X::AnyFromJson("[1,2]");
    let _, invalid_search_json_ok = Ms::meili_query_any_json("new", invalid_search);
    assert(invalid_search_ok && !invalid_search_json_ok);

    var typed_documents, typed_documents_ok = X::AnyFromJson("[{\"id\":1,\"name\":\"test\"},null]");
    assert(typed_documents_ok);
    let documents_json, documents_json_ok = Ms::meili_documents_any_json(typed_documents);
    assert(documents_json_ok && documents_json == "[{\"id\":1,\"name\":\"test\"},null]");
    var empty_documents = X::AnyEmptyArray();
    let empty_documents_json, empty_documents_ok = Ms::meili_documents_any_json(empty_documents);
    assert(empty_documents_ok && empty_documents_json == "[]");
    var null_documents = X::AnyNull();
    let null_documents_json, null_documents_ok = Ms::meili_documents_any_json(null_documents);
    assert(null_documents_ok && null_documents_json == "null");
    var invalid_documents, invalid_documents_ok = X::AnyFromJson("[{\"id\":1},2]");
    let _, invalid_documents_json_ok = Ms::meili_documents_any_json(invalid_documents);
    assert(invalid_documents_ok && !invalid_documents_json_ok);
    var map_documents, map_documents_ok = X::AnyMapFromJson("{\"id\":1}");
    let _, map_documents_json_ok = Ms::meili_documents_any_json(map_documents);
    assert(map_documents_ok && !map_documents_json_ok);
    var invalid_document_map_builder = X::AnyMapBegin();
    var invalid_document_map_value = X::AnyInt(1);
    assert(X::AnyMapAppendInt(invalid_document_map_builder, 1, invalid_document_map_value));
    var invalid_document_map = X::AnyMapFinish(invalid_document_map_builder);
    var invalid_document_array_builder = X::AnyArrayBegin();
    assert(X::AnyArrayAppend(invalid_document_array_builder, invalid_document_map));
    var invalid_document_array = X::AnyArrayFinish(invalid_document_array_builder);
    let _, invalid_document_array_json_ok = Ms::meili_documents_any_json(invalid_document_array);
    assert(!invalid_document_array_json_ok);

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
