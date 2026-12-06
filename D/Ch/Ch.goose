import http from "github.com/kaitk/goose-http@v0.5.10";
import http.client;

namespace Ch;

fn query_unreserved(byte: u8) -> bool {
    return (byte >= 'A' && byte <= 'Z') || (byte >= 'a' && byte <= 'z')
        || (byte >= '0' && byte <= '9') || byte == '-' || byte == '_' || byte == '.' || byte == '~';
}

fn append_query_value(output: u8[>..]&, value: const u8[:]) {
    let hex = "0123456789ABCDEF";
    for byte in value {
        if query_unreserved(byte) { output.push(byte); }
        else if byte == ' ' { output.push('+'); }
        else {
            output.push('%');
            output.push(hex[(byte >> 4) as! i64]);
            output.push(hex[(byte & 0x0F) as! i64]);
        }
    }
}

// ClickHouseURL builds the HTTP interface URL. Bare IPv6 literals are bracketed
// and the database name is escaped as a URL query value like the Go HTTP driver.
fn ClickHouseURL(secure: bool, host: const u8[:], port: i64, database: const u8[:]) -> u8[>..] {
    var url: u8[>..] = [];
    url.append(if secure { "https://" } else { "http://" });
    let needs_brackets = find(host, ":") >= 0 && (host.len == 0 || host[0] != '[');
    if needs_brackets { url.push('['); }
    url.append(host);
    if needs_brackets { url.push(']'); }
    url.push(':');
    format_int(url, port);
    if database.len > 0 {
        url.append("/?database=");
        append_query_value(url, database);
    } else {
        url.push('/');
    }
    return url;
}

// ClickHouseRequest adds the HTTP database/auth headers and SQL body. Header
// validation is delegated to goose-http so control bytes in credentials fail.
fn ClickHouseRequest(req: http::ClientRequest&, user: const u8[:], password: const u8[:], query: const u8[:]) {
    if user.len > 0 { http::header(req, "X-ClickHouse-User", user); }
    if password.len > 0 { http::header(req, "X-ClickHouse-Key", password); }
    http::body(req, "text/plain", query);
}

// ClickHouseQuery sends one SQL statement over the ClickHouse HTTP interface.
// It returns the raw response body and status; callers own and reuse session.
fn ClickHouseQuery(session: http::Session&, secure: bool, host: const u8[:], port: i64, database: const u8[:], user: const u8[:], password: const u8[:], query: const u8[:]) -> http::ClientResponse, http::Error {
    let url = ClickHouseURL(secure, host, port, database);
    return http::post(session, url) { req =>
        ClickHouseRequest(req, user, password, query);
    };
}

// ClickHouseHTTPStatusOk checks only the HTTP status. Some server-side SQL
// errors can still arrive in a 200 response body, which callers must inspect.
fn ClickHouseHTTPStatusOk(response: const http::ClientResponse&) -> bool {
    return response.status >= 200 && response.status < 300;
}

// ClickHouseClose releases the persistent HTTP connection and TLS context.
fn ClickHouseClose(session: http::Session&) {
    http::free(session);
}
