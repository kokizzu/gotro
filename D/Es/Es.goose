import std;
import http from "github.com/kaitk/goose-http@v0.5.10";
import tls from "github.com/kaitk/goose-tls@v0.0.6";
import http.client;
import json;
import X from "../../X";

namespace Es;

fn es_no_error() -> http::Error {
    return http::Error { call: "", code: 0 };
}

fn es_error(call: const u8[:], code: i64 = 22) -> http::Error {
    return http::Error { call: call, code: code };
}

fn EsIndexExpressionValid(index: const u8[:]) -> bool {
    if index.len == 0 { return true; }
    for byte in index {
        let alpha = (byte >= 'a' && byte <= 'z') || (byte >= 'A' && byte <= 'Z');
        let digit = byte >= '0' && byte <= '9';
        if !alpha && !digit && byte != '_' && byte != '-' && byte != '.' && byte != '*' && byte != ',' {
            return false;
        }
    }
    return true;
}

fn EsSearchURL(base_url: const u8[:], index: const u8[:]) -> u8[>..], bool {
    if !EsIndexExpressionValid(index) { return [], false; }
    var end = base_url.len;
    while end > 0 && base_url[end - 1] == '/' { end--; }
    var url: u8[>..] = [];
    url.append(base_url[..end]);
    if index.len > 0 {
        url.push('/');
        url.append(index);
    }
    url.append("/_search");
    return url, true;
}

fn es_ping_url(base_url: const u8[:]) -> u8[>..], bool {
    if base_url.len == 0 { return [], false; }
    let end = if base_url[base_url.len - 1] == '/' { base_url.len - 1 } else { base_url.len };
    var url: u8[>..] = [];
    url.append(base_url[..end]);
    url.push('/');
    return url, true;
}

// EsPing mirrors the GET and JSON decoding of Go's Client.Ping(url).Do. It
// returns the HTTP status in response and leaves status policy to the caller.
fn EsPing(session: http::Session&, base_url: const u8[:]) -> http::ClientResponse, http::Error {
    let url, url_valid = es_ping_url(base_url);
    if !url_valid { return http::ClientResponse { .. }, es_error("Elasticsearch ping URL"); }
    let response, request_error = http::get(session, url);
    if request_error.code != 0 { return response, request_error; }
    var nodes:   json::Node[>..] = [];
    var decoded: u8[>..]         = [];
    let root, parse_error = json::parse(response.body, nodes, decoded);
    if !root || parse_error.len > 0 { return response, es_error("Elasticsearch ping JSON"); }
    match root.val {
        Obj => {},
        Null => {},
        _ => { return response, es_error("Elasticsearch ping response"); },
    }
    return response, es_no_error();
}

fn EsSearchRaw(session: http::Session&, base_url: const u8[:], index: const u8[:], query_json: const u8[:]) -> http::ClientResponse, http::Error {
    if query_json.len == 0 { return http::ClientResponse { .. }, es_error("Elasticsearch query JSON"); }
    let url, valid = EsSearchURL(base_url, index);
    if !valid { return http::ClientResponse { .. }, es_error("Elasticsearch index expression"); }
    return http::post(session, url) { request =>
        http::body(request, "application/json", query_json);
    };
}

recursive fn es_write_json(node: json::Node?, output: u8[>..]&) {
    guard node else { output.append("null"); return; }
    match node.val {
        Null => output.append("null"),
        Bool value => json::format_bool(output, value.v),
        Int value => json::format_int(output, value.v),
        Num value => json::format_number(output, value.v),
        Str value => json::format_string(output, value.s),
        Arr value => {
            output.push('[');
            var child = node.first;
            var index = 0;
            while child {
                if index > 0 { output.push(','); }
                es_write_json(child, output);
                child .= child.next;
                index++;
            }
            output.push(']');
        },
        Obj value => {
            output.push('{');
            var child = node.first;
            var index = 0;
            while child {
                if index > 0 { output.push(','); }
                json::format_key(output, child.key);
                es_write_json(child, output);
                child .= child.next;
                index++;
            }
            output.push('}');
        },
    }
}

fn es_each_hit<F: fn(const u8[:], const u8[:]) -> bool>(response_json: u8[:]) -> http::Error {
    var nodes:   json::Node[>..] = [];
    var decoded: u8[>..]         = [];
    let root, parse_error = json::parse(response_json, nodes, decoded);
    if !root || parse_error.len > 0 { return es_error("Elasticsearch response JSON"); }
    match root.val {
        Obj => {},
        _ => { return es_error("Elasticsearch response object"); },
    }
    let hits = json::member(root, "hits");
    if !hits { return es_no_error(); }
    match hits.val {
        Obj => {},
        _ => { return es_error("Elasticsearch hits object"); },
    }
    let documents = json::member(hits, "hits");
    if !documents { return es_no_error(); }
    match documents.val {
        Arr => {},
        _ => { return es_error("Elasticsearch hits array"); },
    }

    var hit = documents.first;
    while hit {
        match hit.val {
            Obj => {},
            _ => { return es_error("Elasticsearch hit object"); },
        }
        var id: u8[>..] = [];
        let id_node = json::member(hit, "_id");
        if id_node {
            let text, valid = json::as_string(id_node);
            if !valid { return es_error("Elasticsearch hit ID"); }
            id.append(text);
        }
        var source: u8[>..] = [];
        let source_node = json::member(hit, "_source");
        if source_node { es_write_json(source_node, source); }
        if F(id, source) { return es_no_error(); }
        hit .= hit.next;
    }
    return es_no_error();
}

// EsQueryRaw follows Gotro's callback shape. Elasticsearch's _source document
// is decoded and re-encoded as compact JSON because Goose's tree parser does
// not expose source byte offsets; callbacks should consume the slice during
// the call, as they would the Go callback's raw message.
fn EsQueryRaw<F: fn(const u8[:], const u8[:]) -> bool>(session: http::Session&, base_url: const u8[:], index: const u8[:], query_json: const u8[:]) -> http::ClientResponse, http::Error {
    let response, request_error = EsSearchRaw(session, base_url, index, query_json);
    if request_error.code != 0 { return response, request_error; }
    if response.status != 200 { return response, es_error("Elasticsearch search status", if response.status == 0 { 22 } else { response.status }); }
    let response_error = es_each_hit(response.body) { id, source => F(id, source) };
    return response, response_error;
}

fn es_query_any_map_valid(query: X::Any&) -> bool {
    if X::AnyKind(query) != X::AnyKindMap { return false; }
    let count, count_valid = X::AnyMapLen(query);
    if !count_valid { return false; }
    for index in count {
        let key, _, entry_valid = X::AnyMapEntry(query, index);
        if !entry_valid { return false; }
        let _, key_is_string = X::AnyAsString(key);
        if !key_is_string { return false; }
    }
    return true;
}

// EsQueryAny serializes a string-keyed X::Any query map and streams each
// matching document through the same callback path as Go Adapter.QueryRaw.
fn EsQueryAny<F: fn(const u8[:], const u8[:]) -> bool>(session: http::Session&, base_url: const u8[:], index: const u8[:], query: X::Any&) -> http::ClientResponse, http::Error {
    if !es_query_any_map_valid(query) { return http::ClientResponse { .. }, es_error("Elasticsearch query input"); }
    let query_json, query_valid = X::AnyMapToJson(query);
    if !query_valid { return http::ClientResponse { .. }, es_error("Elasticsearch query input"); }
    return EsQueryRaw(session, base_url, index, query_json) { id, source => F(id, source) };
}

fn EsClose(session: http::Session&) {
    http::free(session);
}
