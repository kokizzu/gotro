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
    var port_text: u8[>..] = [];
    assert(env("GOTRO_MEILI_TEST_PORT", port_text));
    var port: i64 = 0;
    for byte in port_text {
        assert(byte >= '0' && byte <= '9');
        port = port * 10 + (byte - '0');
    }
    assert(port > 0 && port < 65536);
    let base_url = str("http://127.0.0.1:", port);

    var session = http::session(2000);
    let search, search_error = Ms::MeiliSearchRaw(session, base_url, "master-key", "songs", "{\"q\":\"test\"}");
    assert(search_error.code == 0 && search.status == 200 && search.body == "{\"hits\":[{\"id\":1}]}");

    var search_request, search_request_ok = X::AnyMapFromJson("{\"q\":\"old\",\"limit\":2,\"indexUid\":\"wrong\"}");
    assert(search_request_ok);
    let typed_search, typed_search_error = Ms::MeiliQueryAny(session, base_url, "master-key", "songs", "typed", search_request);
    assert(typed_search_error.code == 0 && typed_search.status == 200 && typed_search.body == "{\"hits\":[{\"id\":2}]}");
    var invalid_search_request = X::AnyEmptyArray();
    let _, invalid_search_error = Ms::MeiliQueryAny(session, base_url, "master-key", "songs", "typed", invalid_search_request);
    assert(invalid_search_error.code != 0);

    let missing_search, missing_search_error = Ms::MeiliQueryJSON(session, base_url, "master-key", "missing", "{\"q\":\"test\"}");
    assert(missing_search_error.code == 404 && missing_search.status == 404);
    assert(missing_search.body == "{\"message\":\"index_not_found\"}");

    let upsert, upsert_error = Ms::MeiliUpsertOneJSON(session, base_url, "master-key", "songs", "[{\"id\":1,\"name\":\"test\"}]");
    let upsert_status, upsert_status_ok = Ms::MeiliTaskStatus(upsert.body);
    assert(upsert_error.code == 0 && upsert.status == 200 && upsert_status_ok && upsert_status == "succeeded");

    var typed_documents, typed_documents_ok = X::AnyFromJson("[{\"id\":2,\"name\":\"typed\"}]");
    assert(typed_documents_ok);
    let typed_upsert, typed_upsert_error = Ms::MeiliUpsertOneAny(session, base_url, "master-key", "songs", typed_documents);
    let typed_upsert_status, typed_upsert_status_ok = Ms::MeiliTaskStatus(typed_upsert.body);
    assert(typed_upsert_error.code == 0 && typed_upsert.status == 200 && typed_upsert_status_ok && typed_upsert_status == "succeeded");
    var invalid_typed_documents = X::AnyInt(1);
    let _, invalid_upsert_error = Ms::MeiliUpsertOneAny(session, base_url, "master-key", "songs", invalid_typed_documents);
    assert(invalid_upsert_error.code != 0);

    let final_task, migrate_error = Ms::MeiliMigrateMeilisearch(session, base_url, "master-key", "fresh", "id", ["words", "typo"]);
    let final_task_uid, final_task_uid_ok = Ms::MeiliTaskUID(final_task.body);
    let final_status, final_status_ok = Ms::MeiliTaskStatus(final_task.body);
    assert(migrate_error.code == 0 && final_task.status == 200);
    assert(final_task_uid_ok && final_task_uid == 52 && final_status_ok && final_status == "succeeded");

    Ms::MeiliClose(session);
    print("Gotro Goose Meilisearch local HTTP integration test: ok");
}
