import std;
import base64;
import http from "github.com/kaitk/goose-http@v0.5.10";
import tls from "github.com/kaitk/goose-tls@v0.0.6";
import http.client;
import S from "../../S";

namespace Rq;

fn rqlite_error(call: const u8[:], code: i64 = 22) -> http::Error {
    return http::Error { call: call, code: code };
}

fn rqlite_no_error() -> http::Error {
    return http::Error { call: "", code: 0 };
}

// RqliteURL appends an rqlite endpoint to an HTTP or HTTPS base URL. The
// base URL may include a path prefix but cannot include query or fragment data.
fn RqliteURL(base_url: const u8[:], endpoint: const u8[:]) -> u8[>..] {
    let parsed, valid = http::parse_url(base_url);
    if !valid || parsed.authority.len == 0 || find(parsed.authority, "@") >= 0
        || find(base_url, "#") >= 0 || find(parsed.target, "?") >= 0 || find(endpoint, "?") >= 0
        || find(endpoint, "#") >= 0 || endpoint.len == 0 || endpoint[0] != '/' {
        return [];
    }
    var end = base_url.len;
    while end > 0 && base_url[end - 1] == '/' { end--; }
    if end == 0 { return []; }
    var result: u8[>..] = [];
    result.append(base_url[..end]);
    result.append(endpoint);
    return result;
}

// RqliteBasicAuthorization returns the optional HTTP Basic Authorization
// value. A colon is forbidden in a Basic username because it separates the
// user-id and password in RFC 7617.
fn RqliteBasicAuthorization(username: const u8[:], password: const u8[:]) -> u8[>..], bool {
    if username.len == 0 && password.len == 0 { return [], true; }
    if find(username, ":") >= 0 { return [], false; }
    var credentials: u8[>..] = [];
    credentials.append(username);
    credentials.push(':');
    credentials.append(password);
    var encoded: u8[>..] = [];
    base64::encode(encoded, credentials);
    return str("Basic ", encoded), true;
}

// RqliteStatementsJSONValid accepts the JSON array format used by rqlite's
// execute, query, and request endpoints.
fn RqliteStatementsJSONValid(statements_json: const u8[:]) -> bool {
    var tree = S::JsonTree { .. };
    if !S::JsonParseTree(tree, statements_json) { return false; }
    return S::JsonTreeKind(S::JsonTreeRoot(tree)) == S::JSON_KIND_ARRAY;
}

// RqliteResponseError maps HTTP failures and per-statement database failures
// to the common goose-http Error. rqlite may report SQL failures inside a 200
// response, so inspect both current error_v2 and legacy error fields.
fn RqliteResponseError(status: i64, response_json: const u8[:], call: const u8[:]) -> http::Error {
    if status != 200 { return rqlite_error(call, if status == 0 { 22 } else { status }); }
    var tree = S::JsonTree { .. };
    if !S::JsonParseTree(tree, response_json) { return rqlite_error("rqlite response JSON"); }
    let root = S::JsonTreeRoot(tree);
    if S::JsonTreeKind(root) != S::JSON_KIND_OBJECT { return rqlite_error("rqlite response object"); }
    let results = S::JsonTreeMember(root, "results");
    if S::JsonTreeKind(results) != S::JSON_KIND_ARRAY { return rqlite_error("rqlite response results"); }
    for index in S::JsonTreeCount(results) {
        let result = S::JsonTreeElement(results, index);
        if S::JsonTreeKind(result) != S::JSON_KIND_OBJECT { return rqlite_error("rqlite result object"); }
        let current_error = S::JsonTreeMember(result, "error_v2");
        if S::JsonTreeKind(current_error) != S::JSON_KIND_MISSING && S::JsonTreeKind(current_error) != S::JSON_KIND_NULL {
            return rqlite_error("rqlite database result");
        }
        let legacy_error = S::JsonTreeMember(result, "error");
        let legacy_text, legacy_is_text = S::JsonTreeAsString(legacy_error);
        if legacy_is_text && legacy_text.len > 0 { return rqlite_error("rqlite database result"); }
    }
    return rqlite_no_error();
}

fn rqlite_request(session: http::Session&, base_url: const u8[:], endpoint: const u8[:], statements_json: const u8[:], username: const u8[:], password: const u8[:]) -> http::ClientResponse, http::Error {
    let url = RqliteURL(base_url, endpoint);
    if url.len == 0 { return http::ClientResponse { .. }, rqlite_error("rqlite URL"); }
    if !RqliteStatementsJSONValid(statements_json) {
        return http::ClientResponse { .. }, rqlite_error("rqlite statements JSON");
    }
    let authorization, auth_valid = RqliteBasicAuthorization(username, password);
    if !auth_valid { return http::ClientResponse { .. }, rqlite_error("rqlite Basic username"); }
    let response, request_error = http::post(session, url) { request =>
        if authorization.len > 0 { http::header(request, "Authorization", authorization); }
        http::body(request, "application/json", statements_json);
    };
    if request_error.code != 0 { return response, request_error; }
    return response, RqliteResponseError(response.status, response.body, endpoint);
}

// RqliteExecuteRaw POSTs a caller-encoded statements array to /db/execute.
// Bind values may be supplied as nested arrays or named-parameter objects.
// The response stays raw JSON for typed caller-side decoding.
fn RqliteExecuteRaw(session: http::Session&, base_url: const u8[:], statements_json: const u8[:], username: const u8[:] = "", password: const u8[:] = "") -> http::ClientResponse, http::Error {
    return rqlite_request(session, base_url, "/db/execute", statements_json, username, password);
}

// RqliteQueryRaw POSTs a caller-encoded statements array to /db/query. The
// response stays raw JSON; callers can decode it through S::JsonParseTree.
fn RqliteQueryRaw(session: http::Session&, base_url: const u8[:], statements_json: const u8[:], username: const u8[:] = "", password: const u8[:] = "") -> http::ClientResponse, http::Error {
    return rqlite_request(session, base_url, "/db/query", statements_json, username, password);
}

fn RqliteClose(session: http::Session&) {
    http::free(session);
}
