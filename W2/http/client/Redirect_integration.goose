import std;
import A from "../../../A";
import B from "../../../B";
import F from "../../../F";
import I from "../../../I";
import L from "../../../L";
import T from "../../../T";
import X from "../../../X";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import S from "../../../S";
import http from "github.com/kaitk/goose-http@v0.5.10";
import tls from "github.com/kaitk/goose-tls@v0.0.6";
import http.client;
import W2Http from "..";
import W2HttpClient from ".";
import W2HttpCookieJar from "../cookiejar";
import W2HttpGzip from "../gzip";
import IDNAUnicode from "./idnaunicode";

fn verify_tls_case(
    session:         http::Session&,
    url:             const u8[:],
    want_success:    bool,
    tls_server_name: const u8[:],
) {
    if tls_server_name.len > 0 { session.via = "127.0.0.1"; }
    var response = http::ClientResponse { .. };
    var error = http::Error { .. };
    if tls_server_name.len > 0 {
        response, error = W2HttpClient::DoWithTLSClientServerName(
            session, "GET", url, [], "", "", tls_server_name, 10000,
        );
    } else {
        response, error = W2HttpClient::Do(session, "GET", url, [], "", "");
    }
    if want_success {
        assert(error.code == 0 && response.status == 200 && response.body == "tls-ok");
    } else {
        assert(error.code != 0 && response.status == 0);
    }
    http::free(session);
}

fn verify_timeout_case(session: http::Session&, url: const u8[:]) {
    session.via = "127.0.0.1";
    let response, error = W2HttpClient::Do(session, "GET", url, [], "", "");
    // goose-http buffers the complete response, so a body timeout is returned
    // from Do with no partial response object. Go returns headers first and
    // reports the same body-phase timeout from Response.Body.Read.
    assert(error.code != 0 && response.status == 0);
    http::free(session);
}

fn verify_response_header_timeout_cases(base_url: const u8[:]) {
    let fixture = L::ReadFile("W2/testdata/net_http_response_header_timeout.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var session = http::session(2000);
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 5);
        let timeout_ms = S::AsI(fields[2]);
        assert(timeout_ms >= 0);
        if fields[1] == "headers" || fields[1] == "body" || fields[1] == "informational" {
            assert(S::AsI(fields[3]) > timeout_ms);
        } else if fields[1] == "redirect" {
            assert(S::AsI(fields[3]) < timeout_ms);
        } else if fields[1] == "partial" {
            assert(S::AsI(fields[3]) * 2 > timeout_ms);
        }
        let url = str(base_url, "/response-header-timeout/", fields[0]);
        let response, error = W2HttpClient::DoWithResponseHeaderTimeout(
            session, "GET", url, [], "", "", timeout_ms, 1000,
        );
        if fields[4] == "timeout" {
            assert(error.code == http::ETIMEDOUT && error.call == "timeout awaiting response headers");
            assert(response.status == 0);
        } else {
            assert(fields[4] == "success");
            assert(error.code == 0 && response.status == 200);
            let want_body = if fields[1] == "fast" { "fast" }
                else if fields[1] == "body" { "partdone" }
                else if fields[1] == "redirect" { "redirected" }
                else { "late" };
            assert(response.body == want_body);
        }
        cases++;
    }
    assert(cases == 8);
    http::free(session);
}

fn verify_client_timeout_budget_cases(base_url: const u8[:]) {
    let fixture = L::ReadFile("W2/testdata/net_http_client_timeout_budget.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 5);
        let timeout_ms = S::AsI(fields[2]);
        let delay_ms = S::AsI(fields[3]);
        assert(timeout_ms > 0);
        if fields[1] == "redirect" { assert(delay_ms < timeout_ms && delay_ms * 2 > timeout_ms); }
        else if fields[4] == "timeout" { assert(delay_ms > timeout_ms); }
        else { assert(fields[4] == "success" && delay_ms < timeout_ms); }
        var timeout_session = http::session(2000);
        let response, error = W2HttpClient::DoWithClientTimeout(
            timeout_session, "GET", str(base_url, "/client-timeout/", fields[0]), [], "", "", timeout_ms,
        );
        if fields[4] == "timeout" {
            assert(error.code == http::ETIMEDOUT && error.call == "Client.Timeout exceeded");
            assert(response.status == 0);
        } else {
            assert(fields[4] == "success");
            assert(error.code == 0 && response.status == 200 && response.body == "fast");
        }
        assert(timeout_session.ms == 2000);
        http::free(timeout_session);
        cases++;
    }
    assert(cases == 4);

    var short_session = http::session(100);
    let short_response, short_error = W2HttpClient::DoWithClientTimeout(
        short_session, "GET", str(base_url, "/client-timeout/before-headers"), [], "", "", 1000,
    );
    assert(short_error.code == http::ETIMEDOUT && short_error.call != "Client.Timeout exceeded");
    assert(short_response.status == 0 && short_session.ms == 100);
    http::free(short_session);
}

fn verify_gzip_cases(session: http::Session&, base_url: const u8[:]) {
    let fixture = L::ReadFile("W2/testdata/net_http_client_gzip.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 10);
        var headers: W2Http::HeaderField[>..] = [];
        if fields[2] == "@empty" {
            headers.push(W2Http::HeaderField { Name: "Accept-Encoding", Value: "", HasValue: true });
        } else if fields[2] == "@empty+br" {
            headers.push(W2Http::HeaderField { Name: "Accept-Encoding", Value: "", HasValue: true });
            headers.push(W2Http::HeaderField { Name: "Accept-Encoding", Value: "br", HasValue: true });
        } else if fields[2] != "@none" {
            headers.push(W2Http::HeaderField { Name: "Accept-Encoding", Value: fields[2], HasValue: true });
        }
        if fields[3] != "@none" {
            headers.push(W2Http::HeaderField { Name: "Range", Value: fields[3], HasValue: true });
        }

        let url = str(base_url, "/gzip/", fields[0]);
        let response, error = W2HttpClient::Do(session, fields[1], url, headers, "", "");
        let want_status = if fields[3] == "@none" { 200 } else { 206 };
        let want_decode = fields[9] == "yes";
        if fields[8] == "error" {
            assert(error.code != 0 && error.call == "gzip" && response.status == want_status);
        } else {
            assert(error.code == 0 && response.status == want_status);
            if fields[8] == "plain" {
                assert(response.body == "gzip parity payload 0123456789");
            } else if fields[8] == "members" {
                assert(response.body == "first-member-second-member");
            } else if fields[8] == "empty" {
                assert(response.body.len == 0);
            } else if fields[8] == "compressed" {
                var decoded: u8[>..] = [];
                assert(W2HttpGzip::Decode(response.body, 1024, decoded) == 1);
                assert(decoded == "gzip parity payload 0123456789");
            } else if fields[8] == "nested" {
                assert(response.body.len > 2 && response.body[0] == 0x1f && response.body[1] == 0x8b);
                var decoded: u8[>..] = [];
                assert(W2HttpGzip::Decode(response.body, 1024, decoded) == 1);
                assert(decoded == "gzip parity payload 0123456789");
            } else { assert(false); }
        }

        let content_encoding, has_content_encoding = http::header(response, "Content-Encoding");
        let content_length, has_content_length = http::header(response, "Content-Length");
        if want_decode {
            assert(!has_content_encoding && !has_content_length);
        } else {
            let expected_encoding = if fields[4] == "@none" { "" } else { fields[4] };
            assert(has_content_encoding == (expected_encoding.len > 0));
            if has_content_encoding { assert(content_encoding == expected_encoding); }
            assert(has_content_length == (fields[6] == "length"));
            if fields[6] == "chunked" {
                let transfer_encoding, has_transfer_encoding = http::header(response, "Transfer-Encoding");
                assert(has_transfer_encoding && transfer_encoding == "chunked");
            }
        }
        let content_type, has_content_type = http::header(response, "Content-Type");
        assert(has_content_type && content_type == "text/plain");
        cases++;
    }
    assert(cases == 16);
}

fn verify_gzip_output_limit(base_url: const u8[:]) {
    var session = http::session(2000);
    session.via = "127.0.0.1";
    session.max_body = 128;
    let response, error = W2HttpClient::Do(session, "GET", str(base_url, "/gzip/output-limit"), [], "", "");
    assert(error.call == "gzip output limit" && response.status == 200);
    assert(response.body.len > 2 && response.body[0] == 0x1f && response.body[1] == 0x8b);
    let _, has_content_encoding = http::header(response, "Content-Encoding");
    let _, has_content_length = http::header(response, "Content-Length");
    assert(!has_content_encoding && !has_content_length);
    http::free(session);
}

fn verify_response_trailers(session: http::Session&, base_url: const u8[:]) {
    var trailers = W2HttpClient::TrailerList { .. };
    var empty_headers: W2Http::HeaderField[>..] = [];
    let response, error = W2HttpClient::DoWithTrailers(
        session, "GET", str(base_url, "/trailers"), empty_headers, "", "", trailers,
    );
    assert(error.code == 0 && response.status == 200 && response.body == "trailer-body");
    assert(W2HttpClient::TrailerCount(trailers) == 3);
    assert(W2HttpClient::TrailerFieldName(trailers, 0) == "X-Sum");
    assert(W2HttpClient::TrailerFieldValue(trailers, 0) == "done");
    assert(W2HttpClient::TrailerFieldName(trailers, 1) == "X-Mode");
    assert(W2HttpClient::TrailerFieldValue(trailers, 1) == "full");
    assert(W2HttpClient::TrailerFieldName(trailers, 2) == "X-Skipped");
    assert(W2HttpClient::TrailerFieldValueCount(trailers, 2) == 0);
    assert(W2HttpClient::TrailerFieldValueCount(trailers, 0) == 1);
    let _, has_trailer_in_headers = http::header(response, "X-Sum");
    assert(!has_trailer_in_headers);
    let trailer_header, has_trailer_header = http::header(response, "Trailer");
    assert(!has_trailer_header && trailer_header.len == 0);

    let redirected_response, redirected_error = W2HttpClient::DoWithTrailers(
        session, "GET", str(base_url, "/trailers-redirect"), empty_headers, "", "", trailers,
    );
    assert(redirected_error.code == 0 && redirected_response.status == 200 && redirected_response.body == "trailer-body");
    assert(W2HttpClient::TrailerCount(trailers) == 3);
    assert(W2HttpClient::TrailerFieldName(trailers, 0) == "X-Sum");
    assert(W2HttpClient::TrailerFieldValue(trailers, 0) == "done");
    assert(W2HttpClient::TrailerFieldName(trailers, 1) == "X-Mode");
    assert(W2HttpClient::TrailerFieldValue(trailers, 1) == "full");
    assert(W2HttpClient::TrailerFieldName(trailers, 2) == "X-Skipped");
    assert(W2HttpClient::TrailerFieldValueCount(trailers, 2) == 0);

    let empty_response, empty_error = W2HttpClient::DoWithTrailers(
        session, "GET", str(base_url, "/no-trailers"), empty_headers, "", "", trailers,
    );
    assert(empty_error.code == 0 && empty_response.status == 200 && empty_response.body == "plain");
    assert(W2HttpClient::TrailerCount(trailers) == 0);
}

fn verify_request_trailers(session: http::Session&, base_url: const u8[:]) {
    let fixture = L::ReadFile("W2/testdata/net_http_client_request_trailers.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 7);
        var trailers: W2Http::HeaderField[>..] = [];
        if fields[0] == "invalid-name" {
            trailers.push(W2Http::HeaderField { Name: "\r\nTrx", Value: "value", HasValue: true });
        } else if fields[0] == "invalid-value" {
            trailers.push(W2Http::HeaderField { Name: "Trx", Value: "x\r\nX-Another-One", HasValue: true });
        } else {
            for pair in S::Split(fields[2], ";") {
                let equals = find(pair, "=");
                assert(equals >= 0);
                let name = pair[..equals];
                let value = pair[equals + 1..];
                if value == "@none" {
                    trailers.push(W2Http::HeaderField { Name: name, Value: "", HasValue: false });
                } else {
                    trailers.push(W2Http::HeaderField { Name: name, Value: value, HasValue: true });
                }
            }
        }

        var headers: W2Http::HeaderField[>..] = [];
        let response, error = W2HttpClient::DoWithRequestTrailers(
            session, "POST", str(base_url, "/request-trailers/", fields[0]), headers,
            "text/plain", fields[1], trailers,
        );
        if fields[3] != "-" {
            assert(error.code != 0 && error.call == "request trailers" && response.status == 0);
        } else {
            assert(error.code == 0 && response.status == 200);
            let want = str(fields[1], "|", fields[5], "|", fields[6]);
            if response.body != want {
                print("request trailer response = ", response.body, ", want ", want);
                assert(false);
            }
        }
        cases++;
    }
    assert(cases == 6);
}

fn verify_http_proxy_case(
    session:             http::Session&,
    proxy_url:           const u8[:],
    method:              const u8[:],
    target_url:          const u8[:],
    raw_body:            const u8[:],
    proxy_authorization: const u8[:],
    expected_body:       const u8[:],
) {
    var headers: W2Http::HeaderField[>..] = [];
    if proxy_authorization != "@none" {
        headers.push(W2Http::HeaderField { Name: "Proxy-Authorization", Value: proxy_authorization, HasValue: true });
    }
    let body:  const u8[:] = if raw_body == "-" { "" } else { raw_body };
    let media: const u8[:] = if body.len > 0 { "text/plain" } else { "" };
    let response, error = W2HttpClient::DoWithHTTPProxy(
        session, method, target_url, proxy_url, headers, media, body, 10000,
    );
    assert(error.code == 0 && response.status == 200 && response.body == expected_body);
}

fn verify_http_proxy_connect_response_callback(
    session:   http::Session&,
    proxy_url: const u8[:],
    tls_port:  i64,
) {
    let fixture = L::ReadFile("W2/testdata/net_http_client_proxy_connect_response.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 8);
        let target_url = str("https://", fields[6], ":", tls_port, fields[7]);
        let response, error = W2HttpClient::DoWithHTTPProxyOnConnectResponse(
            session, fields[5], target_url, proxy_url, [], [], "", "", 10000,
        ) { event =>
            let header_value, has_header = W2HttpClient::ProxyConnectResponseHeaderValue(
                event, "X-Proxy-Response",
            );
            let want_status = S::AsI(fields[1]);
            let event_ok = event.ProxyURL == proxy_url && event.TargetAuthority == str(fields[6], ":", tls_port)
                && event.Status == want_status && has_header && header_value == fields[2];
            if !event_ok {
                http::Error { call: "proxy CONNECT response event mismatch", code: 22 }
            } else if fields[3] == "error" {
                http::Error { call: fields[4], code: 22 }
            } else {
                http::Error { call: "", code: 0 }
            }
        };
        if fields[3] == "success" {
            assert(error.code == 0 && response.status == 200);
        } else {
            assert(fields[3] == "error" && error.code != 0 && error.call == fields[4] && response.status == 0);
        }
        cases++;
    }
    assert(cases == 2);
}

fn verify_http_proxy_connect_header_limit(
    session:   http::Session&,
    proxy_url: const u8[:],
) {
    let fixture = L::ReadFile("W2/testdata/net_http_client_proxy_connect_header_limit.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 5);
        let response, error = W2HttpClient::DoWithHTTPProxyMaxResponseHeaderBytes(
            session, fields[2], fields[3], proxy_url, [], "", "", S::AsI(fields[1]), 10000,
        );
        assert(error.code != 0 && response.status == 0);
        cases++;
    }
    assert(cases == 1);
}

fn verify_http_proxy_connect_timeout(
    proxy_url: const u8[:],
) {
    let fixture = L::ReadFile("W2/testdata/net_http_client_proxy_connect_timeout.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 6);
        let timeout_ms = S::AsI(fields[1]);
        assert(timeout_ms > 0);
        let session_timeout_ms = if fields[5] == "client" || fields[5] == "client-callback" { 2000 } else { timeout_ms };
        var timeout_session = http::session(session_timeout_ms);
        timeout_session.via = "127.0.0.1";
        var response = http::ClientResponse { .. };
        var error = http::Error { .. };
        var callback_count = 0;
        if fields[5] == "client" {
            response, error = W2HttpClient::DoWithHTTPProxyClientTimeout(
                timeout_session, fields[2], fields[3], proxy_url, [], "", "", timeout_ms,
            );
            assert(error.code == http::ETIMEDOUT && error.call == "Client.Timeout exceeded");
        } else if fields[5] == "client-callback" {
            response, error = W2HttpClient::DoWithHTTPProxyOnConnectResponse(
                timeout_session, fields[2], fields[3], proxy_url, [], [], "", "", timeout_ms,
            ) { event =>
                callback_count++;
                http::Error { .. }
            };
            assert(error.code == http::ETIMEDOUT && error.call == "Client.Timeout exceeded");
            assert(callback_count == 0);
        } else {
            assert(fields[5] == "session");
            response, error = W2HttpClient::DoWithHTTPProxy(
                timeout_session, fields[2], fields[3], proxy_url, [], "", "",
            );
            assert(error.code != 0);
        }
        assert(response.status == 0 && timeout_session.ms == session_timeout_ms);
        http::free(timeout_session);
        cases++;
    }
    assert(cases == 3);
}

fn verify_http_proxy_url_credentials(
    session:     http::Session&,
    tls_session: http::Session&,
    proxy_url:   const u8[:],
    tls_port:    i64,
) {
    let fixture = L::ReadFile("W2/testdata/net_http_client_proxy_url_credentials.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    let proxy, proxy_ok = http::parse_url(proxy_url);
    assert(proxy_ok);
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 8);
        let credential_proxy_url = str("http://", fields[1], ":", fields[2], "@", proxy.authority);
        let target_url = if fields[0] == "http" {
            str("http://origin.test", fields[4])
        } else {
            assert(fields[0] == "https");
            str("https://127.0.0.1:", tls_port, fields[4])
        };
        var response = http::ClientResponse { .. };
        var error = http::Error { .. };
        if fields[0] == "http" {
            response, error = W2HttpClient::DoWithHTTPProxy(
                session, fields[3], target_url, credential_proxy_url, [], "", "",
            );
        } else {
            var connect_headers: W2Http::HeaderField[>..] = [];
            if fields[6] != "@none" {
                connect_headers.push(W2Http::HeaderField {
                    Name: "Proxy-Authorization", Value: fields[6], HasValue: true,
                });
            }
            response, error = W2HttpClient::DoWithHTTPProxyConnectHeaders(
                tls_session, fields[3], target_url, credential_proxy_url, connect_headers, [], "", "", 10000,
            );
        }
        assert(error.code == 0 && response.status == 200 && response.body == fields[7]);
        cases++;
    }
    assert(cases == 2);
}

fn verify_url_userinfo_authorization(
    session:     http::Session&,
    tls_session: http::Session&,
    http_port:   i64,
    tls_port:    i64,
) {
    let fixture = L::ReadFile("W2/testdata/net_http_client_url_userinfo_authorization.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 13);
        let authority = if fields[1] == "https" { str("127.0.0.1:", tls_port) }
        else { str("auth.test:", http_port) };
        let request_url = str(
            fields[1], "://", fields[2], ":", fields[3], "@", authority, fields[4],
        );
        var headers: W2Http::HeaderField[>..] = [];
        if fields[6] != "@none" {
            let explicit_authorization = if fields[6] == "@empty" { "" } else { fields[6] };
            headers.push(W2Http::HeaderField {
                Name: "Authorization", Value: explicit_authorization, HasValue: true,
            });
        }
        var response = http::ClientResponse { .. };
        var error = http::Error { .. };
        if fields[1] == "https" {
            response, error = W2HttpClient::Do(tls_session, "GET", request_url, headers, "", "");
        } else {
            assert(fields[1] == "http");
            response, error = W2HttpClient::Do(session, "GET", request_url, headers, "", "");
        }
        assert(error.code == 0 && response.status == 200 && response.body == fields[7]);
        cases++;
    }
    assert(cases == 9);
}

fn verify_http_proxy(
    session:       http::Session&,
    tls_session:   http::Session&,
    proxy_url:     const u8[:],
    tls_proxy_url: const u8[:],
    tls_port:      i64,
) {
    let fixture = L::ReadFile("W2/testdata/net_http_client_proxy.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 7);
        if fields[1] == "http" {
            verify_http_proxy_case(session, proxy_url, fields[2], fields[3], fields[4], fields[5], fields[6]);
        } else {
            assert(fields[1] == "https");
            verify_http_proxy_case(tls_session, tls_proxy_url, fields[2], fields[3], fields[4], fields[5], fields[6]);
        }
        cases++;
    }
    assert(cases == 3);

    let connect_fixture = L::ReadFile("W2/testdata/net_http_client_proxy_connect.tsv");
    assert(connect_fixture.len > 0);
    let connect_lines = S::Split(connect_fixture, "\n");
    let parsed_proxy, parsed_proxy_ok = http::parse_url(proxy_url);
    assert(parsed_proxy_ok);
    var connect_cases = 0;
    for line_index in connect_lines.len {
        let line = connect_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 13);
        let target_url = str("https://", fields[2], ":", tls_port, fields[3]);
        var case_proxy_url: u8[>..] = [];
        if fields[12] == "@none" {
            case_proxy_url.append(proxy_url);
        } else {
            case_proxy_url.append("http://aladdin:opensesame@");
            case_proxy_url.append(parsed_proxy.authority);
        }
        if fields[4] == "test-ca" {
            var response = http::ClientResponse { .. };
            var error = http::Error { .. };
            var connect_headers: W2Http::HeaderField[>..] = [];
            if fields[7] == "dynamic" {
                var static_connect_headers: W2Http::HeaderField[>..] = [];
                static_connect_headers.push(W2Http::HeaderField { Name: "User-Agent", Value: fields[10], HasValue: true });
                static_connect_headers.push(W2Http::HeaderField { Name: "X-Proxy-Mode", Value: fields[11], HasValue: true });
                response, error = W2HttpClient::DoWithHTTPProxyGetConnectHeaders(
                    tls_session, fields[1], target_url, case_proxy_url, static_connect_headers, [], "", "", 10000,
                ) { got_proxy, got_target, dynamic_headers =>
                    let arguments_ok = got_proxy == case_proxy_url && got_target == str(fields[2], ":", tls_port);
                    if arguments_ok {
                        dynamic_headers.push(W2Http::HeaderField { Name: "User-Agent", Value: fields[8], HasValue: true });
                        dynamic_headers.push(W2Http::HeaderField { Name: "X-Proxy-Mode", Value: fields[9], HasValue: true });
                    }
                    arguments_ok
                };
            } else {
                assert(fields[7] == "none" || fields[7] == "static");
                if fields[7] == "static" {
                    connect_headers.push(W2Http::HeaderField { Name: "User-Agent", Value: fields[8], HasValue: true });
                    connect_headers.push(W2Http::HeaderField { Name: "X-Proxy-Mode", Value: fields[9], HasValue: true });
                }
                response, error = W2HttpClient::DoWithHTTPProxyConnectHeaders(
                    tls_session, fields[1], target_url, case_proxy_url, connect_headers, [], "", "", 10000,
                );
            }
            if fields[5] == "success" {
                let expected_body = if fields[6] == "-" { "" } else { fields[6] };
                assert(error.code == 0 && response.status == 200 && response.body == expected_body);
            } else if fields[5] == "redirect-stop" {
                assert(error.code == 0 && response.status == 302 && response.body == fields[6]);
            } else if fields[5] == "proxy-error" {
                assert(error.code != 0 && error.call == "proxy CONNECT rejected" && response.status == 0);
                if fields[12] != "@none" {
                    assert(connect_headers.len == 2);
                    assert(connect_headers[0].Name == "User-Agent" && connect_headers[0].Value == fields[8]);
                    assert(connect_headers[1].Name == "X-Proxy-Mode" && connect_headers[1].Value == fields[9]);
                }
            } else {
                assert(fields[5] == "tls-error" && error.code != 0 && response.status == 0);
            }
        } else {
            assert(fields[4] == "system" && fields[5] == "tls-error" && fields[7] == "none");
            let response, error = W2HttpClient::DoWithHTTPProxyConnectHeaders(
                session, fields[1], target_url, proxy_url, [], [], "", "",
            );
            assert(error.code != 0 && response.status == 0);
        }
        connect_cases++;
    }
    assert(connect_cases == 7);
    verify_http_proxy_connect_response_callback(tls_session, proxy_url, tls_port);
    verify_http_proxy_connect_header_limit(tls_session, proxy_url);
    verify_http_proxy_connect_timeout(proxy_url);
    verify_http_proxy_url_credentials(session, tls_session, proxy_url, tls_port);

    let untrusted_response, untrusted_error = W2HttpClient::DoWithHTTPProxy(
        session, "GET", "http://origin.test:8081/proxy/secure?q=three", tls_proxy_url, [], "", "",
    );
    assert(untrusted_error.code != 0 && untrusted_response.status == 0);

    let https_response, https_error = W2HttpClient::DoWithHTTPProxy(
        tls_session, "GET", str("https://127.0.0.1:", tls_port, "/proxy/nested"), tls_proxy_url, [], "", "",
    );
    assert(https_error.code == 0 && https_response.status == 200 && https_response.body == "nested-tls-ok");

    let untrusted_proxy_response, untrusted_proxy_error = W2HttpClient::DoWithHTTPProxy(
        session, "GET", str("https://127.0.0.1:", tls_port, "/proxy/nested"), tls_proxy_url, [], "", "",
    );
    assert(untrusted_proxy_error.code != 0 && untrusted_proxy_response.status == 0);

    let untrusted_target_response, untrusted_target_error = W2HttpClient::DoWithHTTPProxy(
        tls_session, "GET", str("https://wrong-name.invalid:", tls_port, "/proxy/nested"), tls_proxy_url, [], "", "",
    );
    assert(untrusted_target_error.code != 0 && untrusted_target_response.status == 0);

    var nested_connect_headers: W2Http::HeaderField[>..] = [];
    nested_connect_headers.push(W2Http::HeaderField {
        Name: "X-Proxy-Mode", Value: "nested-connect", HasValue: true,
    });
    var nested_connect_callbacks = 0;
    let redirect_response, redirect_error = W2HttpClient::DoWithHTTPProxyOnConnectResponse(
        tls_session, "GET", str("https://127.0.0.1:", tls_port, "/proxy/nested-redirect"),
        tls_proxy_url, nested_connect_headers, [], "", "",
    ) { event =>
        nested_connect_callbacks++;
        if event.Status != 200 || event.ProxyURL != tls_proxy_url ||
            event.TargetAuthority != str("127.0.0.1:", tls_port) {
            http::Error { call: "nested proxy callback mismatch", code: 22 }
        } else {
            http::Error { .. }
        }
    };
    assert(redirect_error.code == 0 && redirect_response.status == 200 &&
        redirect_response.body == "nested-tls-redirect-ok" && nested_connect_callbacks == 2);

    var nested_upload_headers: W2Http::HeaderField[>..] = [];
    nested_upload_headers.push(W2Http::HeaderField {
        Name: "Expect", Value: "100-continue", HasValue: true,
    });
    let upload_response, upload_error = W2HttpClient::DoWithHTTPProxy(
        tls_session, "PUT", str("https://127.0.0.1:", tls_port, "/proxy/nested-upload"),
        tls_proxy_url, nested_upload_headers, "text/plain", "nested-body",
    );
    assert(upload_error.code == 0 && upload_response.status == 200 && upload_response.body == "nested-upload-ok");

    let environment_response, environment_error = W2HttpClient::DoWithProxyFromEnvironment(
        tls_session, "GET", str("https://example.com:", tls_port, "/proxy/nested-environment"), [], "", "",
    );
    assert(environment_error.code == 0 && environment_response.status == 200 &&
        environment_response.body == "nested-tls-environment-ok");

    let timed_response, timed_error = W2HttpClient::DoWithHTTPProxyClientTimeout(
        tls_session, "GET", str("https://127.0.0.1:", tls_port, "/proxy/nested-timeout"),
        tls_proxy_url, [], "", "", 500,
    );
    assert(timed_error.code == http::ETIMEDOUT && timed_error.call == "Client.Timeout exceeded" && timed_response.status == 0);

    let direct_response, direct_error = W2HttpClient::DoWithHTTPProxy(
        session, "GET", "http://origin.test:8081/proxy/direct", "", [], "", "",
    );
    assert(direct_error.code != 0 && direct_error.call == "HTTP proxy URL" && direct_response.status == 0);
}

fn verify_cookie_jar(session: http::Session&, base_url: const u8[:]) {
    var headers: W2Http::HeaderField[>..] = [];
    headers.push(W2Http::HeaderField { Name: "Cookie", Value: "explicit=one", HasValue: true });
    headers.push(W2Http::HeaderField { Name: "cookie", Value: "explicit2=two", HasValue: true });
    var session_cookie = 0;
    var has_branch_cookie = false;
    var request_events = 0;
    var response_events = 0;

    let response, error = W2HttpClient::DoWithCookieJar(
        session, "GET", str(base_url, "/cookie-jar-start"), headers, "", "",
    ) { event, cookies =>
        if event.IsResponse {
            if response_events == 0 {
                assert(event.URL == str(base_url, "/cookie-jar-start"));
                assert(event.SetCookieLines.len == 1);
                assert(event.SetCookieLines[0] == "session=one; Path=/");
                session_cookie = 1;
            } else if response_events == 1 {
                assert(event.URL == str(base_url, "/cookie-jar-middle"));
                assert(event.SetCookieLines.len == 2);
                assert(event.SetCookieLines[0] == "session=two; Path=/");
                assert(event.SetCookieLines[1] == "branch=\"two words\"; Path=/");
                session_cookie = 2;
                has_branch_cookie = true;
            } else {
                assert(false);
            }
            response_events++;
        } else {
            if request_events == 0 { assert(event.URL == str(base_url, "/cookie-jar-start")); }
            else if request_events == 1 { assert(event.URL == str(base_url, "/cookie-jar-middle")); }
            else if request_events == 2 { assert(event.URL == str(base_url, "/cookie-jar-final")); }
            else { assert(false); }
            request_events++;

            if session_cookie == 1 { W2HttpClient::CookieJarPush(cookies, "session", "one"); }
            else if session_cookie == 2 { W2HttpClient::CookieJarPush(cookies, "session", "two"); }
            if has_branch_cookie { W2HttpClient::CookieJarPush(cookies, "branch", "two words", true); }
        }
    };

    assert(error.code == 0 && response.status == 200 && response.body == "cookie-jar-ok");
    assert(request_events == 3 && response_events == 2);
    let sent_cookies, has_sent_cookies = http::header(response, "X-Seen-Cookie");
    assert(has_sent_cookies && sent_cookies == "explicit=one; session=two; branch=\"two words\"");
}

fn do_owned_cookie_jar_hop(
    session: http::Session&, jar: const W2HttpCookieJar::CookieJar&, url: const u8[:],
) -> http::ClientResponse, http::Error {
    var stored_cookies: const u8[:][>..] = [];
    W2HttpCookieJar::Cookies(jar, url, stored_cookies);
    var cookie_header: u8[>..] = [];
    for index in stored_cookies.len / 3 {
        let offset = index * 3;
        let next_cookie_header = W2Http::AddCookieHeaderValue(
            cookie_header, stored_cookies[offset], stored_cookies[offset + 1], stored_cookies[offset + 2] == "true",
        );
        cookie_header = copy(next_cookie_header);
    }
    var headers: W2Http::HeaderField[>..] = [];
    if cookie_header.len > 0 {
        headers.push(W2Http::HeaderField { Name: "Cookie", Value: cookie_header, HasValue: true });
    }
    return W2HttpClient::DoWithRedirectPolicy(session, "GET", url, headers, "", "") { _ =>
        W2HttpClient::UseLastRedirectResponse()
    };
}

fn verify_owned_cookie_jar(session: http::Session&, base_url: const u8[:]) {
    var jar = W2HttpCookieJar::CookieJar { .. };
    var seeded_cookie_lines: const u8[:][>..] = [
        "session=old; Path=/", "branch=\"two words\"; Path=/",
    ];
    W2HttpCookieJar::SetCookies(jar, str(base_url, "/"), seeded_cookie_lines);
    let start_url = str(base_url, "/cookie-jar-owned-start");
    let start_response, start_error = do_owned_cookie_jar_hop(session, jar, start_url);
    assert(start_error.code == 0 && start_response.status == 302);
    let start_cookies = W2HttpClient::ResponseCookieLines(start_response);
    assert(start_cookies.len == 1 && start_cookies[0] == "session=one; Path=/");
    W2HttpCookieJar::SetCookies(jar, start_url, start_cookies);

    let middle_url = str(base_url, "/cookie-jar-owned-middle");
    let middle_response, middle_error = do_owned_cookie_jar_hop(session, jar, middle_url);
    assert(middle_error.code == 0 && middle_response.status == 302);
    let middle_cookies = W2HttpClient::ResponseCookieLines(middle_response);
    assert(middle_cookies.len == 1 && middle_cookies[0] == "session=two; Path=/");
    W2HttpCookieJar::SetCookies(jar, middle_url, middle_cookies);

    let final_url = str(base_url, "/cookie-jar-owned-final");
    let response, error = do_owned_cookie_jar_hop(session, jar, final_url);
    assert(error.code == 0 && response.status == 200 && response.body == "cookie-jar-owned-ok");
    var stored: const u8[:][>..] = [];
    W2HttpCookieJar::Cookies(jar, final_url, stored);
    assert(stored.len == 6);
    assert(stored[0] == "session" && stored[1] == "two");
    assert(stored[3] == "branch" && stored[4] == "two words" && stored[5] == "true");
    let sent_cookies, has_sent_cookies = http::header(response, "X-Seen-Cookie");
    assert(has_sent_cookies && sent_cookies == "session=two; branch=\"two words\"");

    var automatic_jar = W2HttpCookieJar::CookieJar { .. };
    W2HttpCookieJar::SetCookies(automatic_jar, str(base_url, "/"), seeded_cookie_lines);
    let automatic_response, automatic_error = W2HttpClient::DoWithOwnedCookieJar(
        session, automatic_jar, "GET", start_url, [], "", "",
    );
    assert(
        automatic_error.code == 0 && automatic_response.status == 200 &&
            automatic_response.body == "cookie-jar-owned-ok",
    );
    var automatic_stored: const u8[:][>..] = [];
    W2HttpCookieJar::Cookies(automatic_jar, final_url, automatic_stored);
    assert(automatic_stored.len == 6);
    assert(automatic_stored[0] == "session" && automatic_stored[1] == "two");
    assert(automatic_stored[3] == "branch" && automatic_stored[4] == "two words");
    let automatic_sent, has_automatic_sent = http::header(automatic_response, "X-Seen-Cookie");
    assert(has_automatic_sent && automatic_sent == "session=two; branch=\"two words\"");
}

fn verify_owned_cookie_jar_public_suffix(session: http::Session&, base_url: const u8[:]) {
    var jar = W2HttpCookieJar::CookieJar { .. };
    var rules: const u8[:][>..] = ["co.uk"];
    assert(W2HttpCookieJar::SetPublicSuffixRules(jar, rules));
    var headers: W2Http::HeaderField[>..] = [];
    headers.push(W2Http::HeaderField { Name: "Host", Value: "foo.bar.co.uk", HasValue: true });
    let response, error = W2HttpClient::DoWithOwnedCookieJar(
        session, jar, "GET", str(base_url, "/cookie-jar-psl-start"), headers, "", "",
    );
    assert(error.code == 0 && response.status == 200 && response.body == "cookie-jar-psl-ok");
    let observed, has_observed = http::header(response, "X-Seen-Cookie");
    assert(has_observed && observed == "absent");
}

fn verify_cookie_jar_explicit_mutation(session: http::Session&, base_url: const u8[:]) {
    var headers: W2Http::HeaderField[>..] = [];
    headers.push(W2Http::HeaderField {
        Name: "Cookie", Value: "manual=old; keep=one; same=\"z\"; same=a", HasValue: true,
    });
    var manual_cookie = 0;
    var request_events = 0;
    var response_events = 0;

    let response, error = W2HttpClient::DoWithCookieJar(
        session, "GET", str(base_url, "/cookie-jar-override-start"), headers, "", "",
    ) { event, cookies =>
        if event.IsResponse {
            if response_events == 0 {
                assert(event.URL == str(base_url, "/cookie-jar-override-start"));
                assert(event.SetCookieLines.len == 1 && event.SetCookieLines[0] == "manual=one; Path=/");
                manual_cookie = 1;
            } else if response_events == 1 {
                assert(event.URL == str(base_url, "/cookie-jar-override-middle"));
                assert(event.SetCookieLines.len == 2);
                assert(event.SetCookieLines[0] == "manual=two; Path=/");
                assert(event.SetCookieLines[1] == "keep=; Max-Age=0; Path=/");
                manual_cookie = 2;
            } else { assert(false); }
            response_events++;
        } else {
            if request_events == 0 { assert(event.URL == str(base_url, "/cookie-jar-override-start")); }
            else if request_events == 1 { assert(event.URL == str(base_url, "/cookie-jar-override-middle")); }
            else if request_events == 2 { assert(event.URL == str(base_url, "/cookie-jar-override-final")); }
            else { assert(false); }
            request_events++;
            if manual_cookie == 1 { W2HttpClient::CookieJarPush(cookies, "manual", "one"); }
            else if manual_cookie == 2 { W2HttpClient::CookieJarPush(cookies, "manual", "two"); }
        }
    };

    assert(error.code == 0 && response.status == 200 && response.body == "cookie-jar-override-ok");
    assert(request_events == 3 && response_events == 2);
    let sent_cookies, has_sent_cookies = http::header(response, "X-Seen-Cookie");
    assert(has_sent_cookies && sent_cookies == "same=a; same=z; manual=two");
}

fn verify_cookie_jar_host_scope(session: http::Session&, port: i64) {
    let host_a = str("http://cookie-a.example.test:", port);
    let host_b = str("http://cookie-b.example.test:", port);
    var cookie_a: const u8[:] = "";
    var cookie_b: const u8[:] = "";
    var request_events = 0;
    var response_events = 0;

    let response, error = W2HttpClient::DoWithCookieJar(
        session, "GET", str(host_a, "/cookie-jar-host-start"), [], "", "",
    ) { event, cookies =>
        if event.IsResponse {
            if response_events == 0 {
                assert(event.URL == str(host_a, "/cookie-jar-host-start"));
                assert(event.SetCookieLines.len == 1 && event.SetCookieLines[0] == "scope=alpha; Path=/");
                cookie_a = "alpha";
            } else if response_events == 1 {
                assert(event.URL == str(host_b, "/cookie-jar-host-middle"));
                assert(event.SetCookieLines.len == 1 && event.SetCookieLines[0] == "scope=beta; Path=/");
                cookie_b = "beta";
            } else { assert(false); }
            response_events++;
        } else {
            if request_events == 0 {
                assert(event.URL == str(host_a, "/cookie-jar-host-start"));
                assert(cookie_a.len == 0);
            } else if request_events == 1 {
                assert(event.URL == str(host_b, "/cookie-jar-host-middle"));
                assert(cookie_b.len == 0);
            } else if request_events == 2 {
                assert(event.URL == str(host_a, "/cookie-jar-host-return"));
                W2HttpClient::CookieJarPush(cookies, "scope", cookie_a);
            } else if request_events == 3 {
                assert(event.URL == str(host_b, "/cookie-jar-host-final"));
                W2HttpClient::CookieJarPush(cookies, "scope", cookie_b);
            } else { assert(false); }
            request_events++;
        }
    };

    assert(error.code == 0 && response.status == 200 && response.body == "cookie-jar-host-ok");
    assert(request_events == 4 && response_events == 2);
    let sent_cookies, has_sent_cookies = http::header(response, "X-Seen-Cookie");
    assert(has_sent_cookies && sent_cookies == "scope=beta");
}

fn verify_custom_host_redirect(session: http::Session&, base_url: const u8[:]) {
    var headers: W2Http::HeaderField[>..] = [];
    headers.push(W2Http::HeaderField { Name: "Host", Value: "virtual.example.test", HasValue: true });
    var has_virtual_cookie = false;
    var request_events = 0;
    var response_events = 0;
    let response, error = W2HttpClient::DoWithCookieJar(
        session, "GET", str(base_url, "/host-copy-start"), headers, "", "",
    ) { event, cookies =>
        if event.IsResponse {
            assert(event.URL == "http://virtual.example.test/host-copy-start");
            assert(event.SetCookieLines.len == 1 && event.SetCookieLines[0] == "host=virtual; Path=/");
            has_virtual_cookie = true;
            response_events++;
        } else {
            if request_events == 0 {
                assert(event.URL == "http://virtual.example.test/host-copy-start");
                assert(!has_virtual_cookie);
            } else if request_events == 1 {
                assert(event.URL == "http://virtual.example.test/host-copy-middle");
                assert(has_virtual_cookie);
                W2HttpClient::CookieJarPush(cookies, "host", "virtual");
            } else if request_events == 2 {
                assert(event.URL == str(base_url, "/host-copy-final"));
                assert(has_virtual_cookie);
            } else { assert(false); }
            request_events++;
        }
    };
    assert(request_events == 3 && response_events == 1);
    if error.code != 0 { print("custom Host redirect error ", error.code, ": ", error.call); assert(false); }
    if response.status != 200 || response.body != "host-copy-ok" {
        print("custom Host redirect response ", response.status, ": ", response.body);
        assert(false);
    }
}

fn verify_host_sanitization(session: http::Session&, base_url: const u8[:]) {
    let fixture = L::ReadFile("W2/testdata/net_http_client_host_sanitization.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line in lines {
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 3);
        let host = S::Replace(S::Replace(fields[1], "\\\\r", "\r"), "\\\\n", "\n");
        var headers: W2Http::HeaderField[>..] = [];
        headers.push(W2Http::HeaderField { Name: "Host", Value: host, HasValue: true });
        let response, error = W2HttpClient::Do(
            session, "GET", str(base_url, "/host-sanitization"), headers, "", "",
        );
        assert(error.code == 0 && response.status == 200 && response.body == "host-sanitized");
        cases++;
    }
    assert(cases == 2);
}

fn verify_redirect_body_reuse(session: http::Session&, base_url: const u8[:]) {
    let response, error = W2HttpClient::Do(
        session, "GET", str(base_url, "/redirect-body-start"), [], "", "",
    );
    assert(error.code == 0 && response.status == 200 && response.body == "redirect-body-reused");
}

fn verify_user_agent(session: http::Session&, base_url: const u8[:]) {
    let default_response, default_error = W2HttpClient::Do(
        session, "GET", str(base_url, "/user-agent"), [], "", "",
    );
    assert(default_error.code == 0 && default_response.status == 200);
    if default_response.body != "Go-http-client/1.1" {
        print("default User-Agent = ", default_response.body);
        assert(false);
    }

    var custom_headers: W2Http::HeaderField[>..] = [];
    custom_headers.push(W2Http::HeaderField { Name: "User-Agent", Value: "custom-agent/1", HasValue: true });
    let custom_response, custom_error = W2HttpClient::Do(
        session, "GET", str(base_url, "/user-agent"), custom_headers, "", "",
    );
    assert(custom_error.code == 0 && custom_response.status == 200);
    assert(custom_response.body == "custom-agent/1");

    var repeated_headers: W2Http::HeaderField[>..] = [];
    repeated_headers.push(W2Http::HeaderField { Name: "User-Agent", Value: "first-agent", HasValue: true });
    repeated_headers.push(W2Http::HeaderField { Name: "User-Agent", Value: "second-agent", HasValue: true });
    let repeated_response, repeated_error = W2HttpClient::Do(
        session, "GET", str(base_url, "/user-agent"), repeated_headers, "", "",
    );
    assert(repeated_error.code == 0 && repeated_response.status == 200);
    assert(repeated_response.body == "first-agent");

    var empty_headers: W2Http::HeaderField[>..] = [];
    empty_headers.push(W2Http::HeaderField { Name: "User-Agent", Value: "", HasValue: true });
    let empty_response, empty_error = W2HttpClient::Do(
        session, "GET", str(base_url, "/user-agent"), empty_headers, "", "",
    );
    assert(empty_error.code == 0 && empty_response.status == 200);
    assert(empty_response.body == "missing");

    var nil_headers: W2Http::HeaderField[>..] = [];
    nil_headers.push(W2Http::HeaderField { Name: "User-Agent", Value: "", HasValue: false });
    let nil_response, nil_error = W2HttpClient::Do(
        session, "GET", str(base_url, "/user-agent"), nil_headers, "", "",
    );
    assert(nil_error.code == 0 && nil_response.status == 200);
    assert(nil_response.body == "missing");
}

fn verify_connection_close(session: http::Session&, base_url: const u8[:]) {
    var request_close_headers: W2Http::HeaderField[>..] = [];
    request_close_headers.push(W2Http::HeaderField { Name: "Connection", Value: "close", HasValue: true });
    let request_close_first, request_close_first_error = W2HttpClient::Do(
        session, "GET", str(base_url, "/connection-close-request"), request_close_headers, "", "",
    );
    let request_close_second, request_close_second_error = W2HttpClient::Do(
        session, "GET", str(base_url, "/connection-close-request"), request_close_headers, "", "",
    );
    if request_close_first_error.code != 0 || request_close_second_error.code != 0 {
        print("request Connection close errors = ", request_close_first_error.code, ": ", request_close_first_error.call,
            " / ", request_close_second_error.code, ": ", request_close_second_error.call);
        assert(false);
    }
    assert(request_close_first.status == 200 && request_close_second.status == 200);
    assert(request_close_first.body == "request-close-ok" && request_close_second.body == "request-close-ok");

    let response_close_first, response_close_first_error = W2HttpClient::Do(
        session, "GET", str(base_url, "/connection-close-response"), [], "", "",
    );
    let response_close_second, response_close_second_error = W2HttpClient::Do(
        session, "GET", str(base_url, "/connection-close-response"), [], "", "",
    );
    assert(response_close_first_error.code == 0 && response_close_second_error.code == 0);
    assert(response_close_first.status == 200 && response_close_second.status == 200);
    assert(response_close_first.body == "response-close-ok" && response_close_second.body == "response-close-ok");
}

fn verify_reused_path(session: http::Session&, base_url: const u8[:], path: const u8[:]) {
    for _ in 3 {
        let response, error = W2HttpClient::Do(session, "GET", str(base_url, path), [], "", "");
        assert(error.code == 0 && response.status == 200 && response.body == "foobar");
    }
}

fn verify_connection_reuse(session: http::Session&, base_url: const u8[:]) {
    verify_reused_path(session, base_url, "/connection-reuse-fixed");
    verify_reused_path(session, base_url, "/connection-reuse-chunked");
}

fn verify_close_idle_connections(session: http::Session&, base_url: const u8[:]) {
    let first, first_error = W2HttpClient::Do(session, "GET", str(base_url, "/close-idle"), [], "", "");
    assert(first_error.code == 0 && first.status == 200 && first.body == "close-idle-ok");
    W2HttpClient::CloseIdleConnections(session);
    let second, second_error = W2HttpClient::Do(session, "GET", str(base_url, "/close-idle"), [], "", "");
    assert(second_error.code == 0 && second.status == 200 && second.body == "close-idle-ok");
}

fn verify_head_chunked_response(session: http::Session&, base_url: const u8[:]) {
    for _ in 2 {
        let response, error = W2HttpClient::Do(session, "HEAD", str(base_url, "/head-chunked"), [], "", "");
        assert(error.code == 0 && response.status == 200 && response.body.len == 0);
    }
}

fn decode_header_fixture_bytes(value: const u8[:]) -> u8[>..] {
    var output: u8[>..] = [];
    var offset = 0;
    loop {
        if offset >= value.len { break; }
        if starts_with(value[offset..], "<NUL>") {
            output.push(0);
            offset += 5;
            continue;
        }
        if starts_with(value[offset..], "<LF>") {
            output.push('\n');
            offset += 4;
            continue;
        }
        output.push(value[offset]);
        offset++;
    }
    return output;
}

fn verify_invalid_headers(session: http::Session&, base_url: const u8[:]) {
    let fixture = L::ReadFile("W2/testdata/net_http_client_invalid_headers.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var case_count = 0;
    var valid_count = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 3);
        var name:  u8[>..] = decode_header_fixture_bytes(fields[0]);
        var value: u8[>..] = decode_header_fixture_bytes(fields[1]);
        var headers: W2Http::HeaderField[1] = [W2Http::HeaderField {
            Name:     name,
            Value:    value,
            HasValue: true,
        }];
        let response, error = W2HttpClient::Do(session, "GET", str(base_url, "/header-validity"), headers, "", "");
        if fields[2] == "true" {
            if error.code != 0 || response.status != 200 || response.body != "header-ok" {
                print("valid header fixture row ", case_count + 1, " returned error ", error.call, ":", error.code);
                assert(false);
            }
            valid_count++;
        } else if error.code == 0 || error.call != "header" {
            print("invalid header fixture row ", case_count + 1, " returned ", error.call, ":", error.code);
            assert(false);
        }
        case_count++;
    }
    assert(case_count == 9 && valid_count == 3);
}

fn verify_empty_response_reuse(session: http::Session&, base_url: const u8[:]) {
    for _ in 100 {
        let response, error = W2HttpClient::Do(session, "GET", str(base_url, "/reuse-empty"), [], "", "");
        assert(error.code == 0 && response.status == 200 && response.body.len == 0);
    }
}

fn verify_no_content_reuse(session: http::Session&, base_url: const u8[:]) {
    for _ in 4 {
        let response, error = W2HttpClient::Do(session, "GET", str(base_url, "/reuse-no-content"), [], "", "");
        assert(error.code == 0 && response.status == 204 && response.body.len == 0);
    }
}

fn verify_empty_method(session: http::Session&, base_url: const u8[:]) {
    let response, error = W2HttpClient::Do(session, "", str(base_url, "/empty-method"), [], "", "");
    assert(error.code == 0 && response.status == 200 && response.body == "GET");
}

fn verify_method_tokens(session: http::Session&, base_url: const u8[:]) {
    let fixture = L::ReadFile("W2/testdata/net_http_client_method.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 3);
        let method: u8[>..] = S::Replace(S::Replace(fields[1], "\\r", "\r"), "\\n", "\n");
        let response, error = W2HttpClient::Do(session, method, str(base_url, "/method-check"), [], "", "");
        if fields[2] == "valid" {
            if error.code != 0 || response.status != 200 || response.body != method {
                print("valid method ", fields[0], " returned status ", response.status, " error ", error.call);
                assert(false);
            }
        } else if error.code == 0 || error.call != "method" || response.status != 0 {
            print("invalid method ", fields[0], " reached transport: status ", response.status, " error ", error.call);
            assert(false);
        }
        cases++;
    }
    assert(cases == 6);
}

fn verify_alpha_port(session: http::Session&, base_url: const u8[:]) {
    let response, error = W2HttpClient::Do(session, "GET", str(base_url, "bad-port"), [], "", "");
    assert(error.code != 0 && error.call == "url" && response.status == 0);
}

fn verify_missing_host(session: http::Session&) {
    let response, error = W2HttpClient::Do(session, "GET", "http://", [], "", "");
    assert(error.code != 0 && error.call == "url" && response.status == 0);
}

fn verify_tls_handshake_timeout(port: i64) {
    var session = http::session(500);
    session.via = "127.0.0.1";
    let url = str("https://127.0.0.1:", port, "/handshake-timeout");
    let response, error = W2HttpClient::Do(session, "GET", url, [], "", "");
    if error.code == 0 || response.status != 0 {
        print("TLS handshake timeout returned status ", response.status, ", error ", error.code);
        assert(false);
    }
    http::free(session);

    var client_timeout_session = http::session(2000);
    client_timeout_session.via = "127.0.0.1";
    let client_response, client_error = W2HttpClient::DoWithClientTimeout(
        client_timeout_session, "GET", url, [], "", "", 250,
    );
    if client_error.code != http::ETIMEDOUT || client_error.call != "Client.Timeout exceeded" || client_response.status != 0 {
        print("overall TLS client timeout returned status ", client_response.status, ", error ", client_error.code, " ", client_error.call);
        assert(false);
    }
    http::free(client_timeout_session);
}

fn verify_response_sequences(port: i64) {
    let fixture = L::ReadFile("W2/testdata/net_http_client_response_sequences.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 9);
        var session = http::session(2000);
        session.via = "127.0.0.1";
        let url = str("http://127.0.0.1:", port, "/", fields[0]);
        let body:  const u8[:] = if fields[2] == "-" { "" } else { fields[2] };
        let media: const u8[:] = if body.len > 0 { "text/plain" } else { "" };
        let max_response_header_bytes = if fields[8] == "-" { 0 } else { S::AsI(fields[8]) };
        if fields[0] == "deliver-ten-1xx" || fields[0] == "reject-first-1xx" {
            var delivered = 0;
            let response, error = W2HttpClient::DoWithGot1xxResponse(
                session, fields[1], url, [], media, body, max_response_header_bytes, 10000,
            ) { code, raw_headers =>
                delivered++;
                let value, has_value = W2HttpClient::InformationalHeaderValue(raw_headers, "x-header");
                if code != 123 || !has_value || value.len != 100 {
                    print("Got1xxResponse received code ", code, " and header length ", value.len);
                    assert(false);
                }
                for byte in value { if byte != 'a' { assert(false); } }
                if fields[0] == "reject-first-1xx" {
                    http::Error { call: "stop after first informational response", code: 1 }
                } else {
                    http::Error { .. }
                }
            };
            if fields[0] == "reject-first-1xx" {
                if error.code == 0 || response.status != 0 || delivered != 1 {
                    print("Got1xxResponse did not abort after one informational response: status ", response.status, ", error ", error.code, ", callbacks ", delivered);
                    assert(false);
                }
            } else {
                if error.code != 0 || response.status != S::AsI(fields[4]) {
                    print("Got1xxResponse response sequence failed: status ", response.status, ", error ", error.code);
                    assert(false);
                }
                assert(delivered == 10);
            }
            http::free(session);
            cases++;
            continue;
        }
        let response, error = W2HttpClient::DoWithMaxResponseHeaderBytes(
            session, fields[1], url, [], media, body, max_response_header_bytes, 10000,
        );
        if fields[4] == "error" {
            if error.code == 0 || response.status != 0 {
                print("response sequence ", fields[0], " returned status ", response.status, ", error ", error.code, "; want error without a response");
                assert(false);
            }
            if fields[0] == "over-header-limit" || fields[0] == "large-over-header-limit" ||
                fields[0] == "over-interim-header-limit" {
                if error.call != "response headers exceeded" {
                    print("response sequence ", fields[0], " error call ", error.call, ":", error.code);
                    assert(false);
                }
            }
            http::free(session);
            cases++;
            continue;
        }
        if error.code != 0 {
            print("response sequence ", fields[0], " failed: ", error.call, ":", error.code);
            assert(false);
        }
        let want_status = S::AsI(fields[4]);
        if response.status != want_status {
            print("response sequence ", fields[0], " status ", response.status, ", want ", want_status);
            assert(false);
        }
        if fields[5] != "-" {
            let header, has_header = http::header(response, fields[5]);
            if !has_header || header != fields[6] {
                print("response sequence ", fields[0], " final header mismatch");
                assert(false);
            }
        }
        if fields[0] == "ignore-123" {
            let _, has_interim_header = http::header(response, "Foo");
            assert(!has_interim_header);
        }
        let want_body: const u8[:] = if fields[7] == "-" { "" } else { fields[7] };
        if fields[0] != "terminal-101" && response.body != want_body {
            print("response sequence ", fields[0], " body ", response.body, ", want ", want_body);
            assert(false);
        }
        http::free(session);
        cases++;
    }
    assert(cases == 12);
}

fn verify_redirect_policy_callbacks(session: http::Session&, base_url: const u8[:]) {
    let fixture = L::ReadFile("W2/testdata/net_http_client_redirect_callback.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 8);
        var callback_count = 0;
        let response, error = W2HttpClient::DoWithRedirectPolicy(
            session, fields[2], str(base_url, fields[1]), [], "", "",
        ) { event =>
            let want_to = if fields[0] == "use-last-response" { "/callback-unused-final" }
                else if fields[0] == "reject-redirect" { "/callback-reject-final" }
                else if fields[0] == "follow-two-hop" && callback_count == 0 { "/callback-chain-middle" }
                else if fields[0] == "follow-two-hop" { "/callback-chain-final" }
                else { "/callback-post-final" };
            let expected_from: u8[>..] = if fields[0] == "custom-policy-over-default-limit" {
                str("/callback-long?hop=", callback_count)
            } else if callback_count == 0 { fields[1] } else { "/callback-chain-middle" };
            let expected_to: u8[>..] = if fields[0] == "custom-policy-over-default-limit" {
                str("/callback-long?hop=", callback_count + 1)
            } else { want_to };
            let want_from_method = if callback_count == 0 { fields[2] } else { "GET" };
            let want_to_method: const u8[:] = "GET";
            assert(event.FromURL == str(base_url, expected_from));
            assert(event.ToURL == str(base_url, expected_to));
            assert(event.FromMethod == want_from_method && event.ToMethod == want_to_method);
            assert(event.Status == 302 || event.Status == 301);
            assert(event.RedirectCount == callback_count && event.ViaCount == callback_count + 1);
            callback_count++;
            if fields[3] == "use-response" { W2HttpClient::UseLastRedirectResponse() }
            else if fields[3] == "reject" { W2HttpClient::RejectRedirect(fields[7]) }
            else { W2HttpClient::FollowRedirect() }
        };

        assert(callback_count == S::AsI(fields[6]));
        let want_status = S::AsI(fields[4]);
        if fields[3] == "reject" {
            assert(error.code != 0 && error.call == fields[7] && response.status == want_status);
        } else {
            assert(error.code == 0 && response.status == want_status);
            if fields[5] != "-" { assert(response.body == fields[5]); }
        }
        http::free(session);
        cases++;
    }
    assert(cases == 5);
}

fn verify_redirect_no_location_cases(session: http::Session&, base_url: const u8[:]) {
    let fixture = L::ReadFile("W2/testdata/net_http_client_redirect_no_location.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 4);
        let expected_status = S::AsI(fields[1]);
        let response, error = W2HttpClient::Do(session, "GET", str(base_url, fields[2]), [], "", "");
        assert(error.code == 0 && response.status == expected_status && response.body == fields[3]);
        let foo, has_foo = http::header(response, "Foo");
        assert(has_foo && foo == "Bar");
        cases++;
    }
    assert(cases == 2);
}

fn verify_client_timeout_option_composition(base_url: const u8[:]) {
    let fixture = L::ReadFile("W2/testdata/net_http_client_timeout_options.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 5 && fields[4] != "");
        let timeout_ms = S::AsI(fields[2]);
        let delay_ms = S::AsI(fields[3]);
        assert(timeout_ms > 0 && delay_ms > 0);
        if fields[0] == "redirect-policy" || fields[0] == "cookie-jar" {
            assert(delay_ms < timeout_ms && delay_ms * 2 > timeout_ms);
        } else {
            assert(delay_ms > timeout_ms);
        }
        var session = http::session(2000);
        session.via = "127.0.0.1";
        var response = http::ClientResponse { .. };
        var error = http::Error { .. };
        var callback_count = 0;
        var empty_headers: W2Http::HeaderField[>..] = [];
        let url = str(base_url, fields[1]);
        if fields[0] == "redirect-policy" {
            response, error = W2HttpClient::DoWithRedirectPolicy(
                session, "GET", url, [], "", "", timeout_ms,
            ) { event =>
                assert(event.Status == 302 && event.RedirectCount == callback_count);
                callback_count++;
                W2HttpClient::FollowRedirect()
            };
            assert(callback_count == 1);
        } else if fields[0] == "cookie-jar" {
            var jar_cookie = 0;
            var sent_jar_cookie = 0;
            response, error = W2HttpClient::DoWithCookieJar(
                session, "GET", url, [], "", "", timeout_ms,
            ) { event, cookies =>
                if event.IsResponse {
                    assert(event.URL == url && event.SetCookieLines.len == 1);
                    assert(event.SetCookieLines[0] == "timeout=option; Path=/");
                    jar_cookie = 1;
                } else {
                    callback_count++;
                    if event.URL == str(base_url, "/client-timeout-options/redirect-final?case=cookie-jar") {
                        assert(jar_cookie == 1);
                        W2HttpClient::CookieJarPush(cookies, "timeout", "option");
                        sent_jar_cookie++;
                    }
                }
            };
            assert(callback_count == 2 && jar_cookie == 1 && sent_jar_cookie == 1);
        } else if fields[0] == "response-trailers" {
            var trailers = W2HttpClient::TrailerList { .. };
            response, error = W2HttpClient::DoWithTrailers(
                session, "GET", url, empty_headers, "", "", trailers, timeout_ms,
            );
            assert(W2HttpClient::TrailerCount(trailers) == 0);
        } else if fields[0] == "request-trailers" {
            var request_trailers: W2Http::HeaderField[1] = [W2Http::HeaderField {
                Name: "X-Request-Trailer", Value: "request-trailer", HasValue: true,
            }];
            response, error = W2HttpClient::DoWithRequestTrailers(
                session, "POST", url, [], "text/plain", "payload", request_trailers, timeout_ms,
            );
        } else if fields[0] == "got1xx" {
            response, error = W2HttpClient::DoWithGot1xxResponse(
                session, "GET", url, [], "", "", 10 * 1024 * 1024, timeout_ms,
            ) { code, raw_headers =>
                assert(code == 103 && raw_headers.len > 0);
                callback_count++;
                http::Error { .. }
            };
            assert(callback_count == 1);
        } else {
            assert(false);
        }
        if error.code != http::ETIMEDOUT || error.call != "Client.Timeout exceeded" || response.status != 0 {
            print("timeout option ", fields[0], " returned status ", response.status,
                " error ", error.call, ":", error.code);
            assert(false);
        }
        assert(session.ms == 2000);
        http::free(session);
        cases++;
    }
    assert(cases == 5);
}

fn verify_expect_continue_cases(port: i64) {
    let fixture = L::ReadFile("W2/testdata/net_http_client_expect_continue.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 6);
        let timeout_ms = S::AsI(fields[1]);
        let want_status = S::AsI(fields[2]);
        var mut_session = http::session(2000);
        mut_session.via = "127.0.0.1";
        var headers: W2Http::HeaderField[>..] = [];
        headers.push(W2Http::HeaderField { Name: "Expect", Value: "100-continue", HasValue: true });
        headers.push(W2Http::HeaderField { Name: "Content-Type", Value: "text/plain", HasValue: true });
        let url = str("http://127.0.0.1:", port, "/expect/", fields[0]);
        if fields[0] == "default-client-send-on-continue" {
            let response, error = W2HttpClient::Do(mut_session, "PUT", url, headers, "", "request body");
            if error.code != 0 || response.status != want_status || response.body.len != 0 {
                print("Expect: 100-continue ", fields[0], " response ", response.status, " error ", error.code);
                assert(false);
            }
        } else {
            let response, error = W2HttpClient::DoWithExpectContinueTimeout(
                mut_session, "PUT", url, headers, "", "request body", timeout_ms, 10000,
            );
            if error.code != 0 || response.status != want_status || response.body.len != 0 {
                print("Expect: 100-continue ", fields[0], " response ", response.status, " error ", error.code);
                assert(false);
            }
        }
        http::free(mut_session);
        cases++;
    }
    assert(cases == 6);
}

fn assert_idna_lookup_error_fallback(host: const u8[:]) {
    let _, lookup_ok = W2HttpClient::IDNALookupToASCII(host);
    if lookup_ok { print("IDNA lookup unexpectedly accepted ", host); }
    assert(!lookup_ok);
    let fallback_host = W2HttpClient::w2_http_client_idna_lookup_host(host);
    assert(fallback_host == host);
}

fn assert_idna_compatibility_mapping(input: const u8[:], expected: const u8[:]) {
    let mapped_host, mapped_ok = W2HttpClient::IDNALookupToASCII(input);
    let expected_host, expected_ok = W2HttpClient::IDNALookupToASCII(expected);
    assert(mapped_ok && expected_ok && mapped_host == expected_host);
}

fn verify_idna_cases(port: i64) {
    let fixture = L::ReadFile("W2/testdata/net_http_idna.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 3);
        var session = http::session(2000);
        session.via = "127.0.0.1";
        let url = str("http://", fields[0], ":", port, "/idna/", cases);
        let response, error = W2HttpClient::Do(session, "GET", url, [], "", "");
        if error.code != 0 || response.status != 200 || response.body != "idna-ok" {
            print("IDNA request ", fields[0], " failed: status ", response.status, " error ", error.code);
            assert(false);
        }
        http::free(session);
        cases++;
    }
    assert(cases == 5);

    let request_host, request_host_ok = W2HttpClient::IDNAPunycodeToASCII("BÜCHER.example");
    let dial_host, dial_host_ok = W2HttpClient::IDNALookupToASCII("BÜCHER.example");
    assert(request_host_ok && request_host == "xn--BCHER-2pa.example");
    assert(dial_host_ok && dial_host == "xn--bcher-kva.example");

    let width_host, width_host_ok = W2HttpClient::IDNALookupToASCII("ＥＸＡＭＰＬＥ.com");
    let separator_host, separator_host_ok = W2HttpClient::IDNALookupToASCII("example。com");
    assert(width_host_ok && width_host == "example.com");
    assert(separator_host_ok && separator_host == "example.com");

    let soft_hyphen_host, soft_hyphen_ok = W2HttpClient::IDNALookupToASCII("soft\xC2\xADhyphen.example");
    let grapheme_joiner_host, grapheme_joiner_ok = W2HttpClient::IDNALookupToASCII("soft\xCD\x8Fhyphen.example");
    let zero_width_space_host, zero_width_space_ok = W2HttpClient::IDNALookupToASCII("soft\xE2\x80\x8Bhyphen.example");
    let word_joiner_host, word_joiner_ok = W2HttpClient::IDNALookupToASCII("soft\xE2\x81\xA0hyphen.example");
    let variation_selector_start_host, variation_selector_start_ok = W2HttpClient::IDNALookupToASCII("soft\xEF\xB8\x80hyphen.example");
    let variation_selector_host, variation_selector_ok = W2HttpClient::IDNALookupToASCII("soft\xEF\xB8\x8Fhyphen.example");
    let bom_host, bom_ok = W2HttpClient::IDNALookupToASCII("soft\xEF\xBB\xBFhyphen.example");
    assert(soft_hyphen_ok && soft_hyphen_host == "softhyphen.example");
    assert(grapheme_joiner_ok && grapheme_joiner_host == "softhyphen.example");
    assert(zero_width_space_ok && zero_width_space_host == "softhyphen.example");
    assert(word_joiner_ok && word_joiner_host == "softhyphen.example");
    assert(variation_selector_start_ok && variation_selector_start_host == "softhyphen.example");
    assert(variation_selector_ok && variation_selector_host == "softhyphen.example");
    assert(bom_ok && bom_host == "softhyphen.example");
    let ignored_request_host, ignored_request_host_ok = W2HttpClient::IDNAPunycodeToASCII("soft\xC2\xADhyphen.example");
    assert(ignored_request_host_ok && find(ignored_request_host, "xn--") >= 0);

    let precomposed_bucher_host, precomposed_bucher_ok = W2HttpClient::IDNALookupToASCII("bücher.example");
    let decomposed_bucher_host, decomposed_bucher_ok = W2HttpClient::IDNALookupToASCII("bu\xCC\x88cher.example");
    assert(precomposed_bucher_ok && decomposed_bucher_ok);
    assert(precomposed_bucher_host == "xn--bcher-kva.example");
    assert(decomposed_bucher_host == precomposed_bucher_host);

    let precomposed_mark_host, precomposed_mark_ok = W2HttpClient::IDNALookupToASCII("ḉ.example");
    let reordered_mark_host, reordered_mark_ok = W2HttpClient::IDNALookupToASCII("c\xCC\x81\xCC\xA7.example");
    assert(precomposed_mark_ok && reordered_mark_ok && reordered_mark_host == precomposed_mark_host);

    let precomposed_hangul_host, precomposed_hangul_ok = W2HttpClient::IDNALookupToASCII("각.example");
    let decomposed_hangul_host, decomposed_hangul_ok = W2HttpClient::IDNALookupToASCII("\xE1\x84\x80\xE1\x85\xA1\xE1\x86\xA8.example");
    assert(precomposed_hangul_ok && decomposed_hangul_ok && decomposed_hangul_host == precomposed_hangul_host);

    let ascii_ordinal_host, ascii_ordinal_ok = W2HttpClient::IDNALookupToASCII("a.example");
    let feminine_ordinal_host, feminine_ordinal_ok = W2HttpClient::IDNALookupToASCII("ª.example");
    assert(ascii_ordinal_ok && feminine_ordinal_ok && feminine_ordinal_host == ascii_ordinal_host);
    let ascii_masculine_host, ascii_masculine_ok = W2HttpClient::IDNALookupToASCII("o.example");
    let masculine_ordinal_host, masculine_ordinal_ok = W2HttpClient::IDNALookupToASCII("º.example");
    assert(ascii_masculine_ok && masculine_ordinal_ok && masculine_ordinal_host == ascii_masculine_host);
    let greek_mu_host, greek_mu_ok = W2HttpClient::IDNALookupToASCII("μ.example");
    let micro_sign_host, micro_sign_ok = W2HttpClient::IDNALookupToASCII("µ.example");
    assert(greek_mu_ok && micro_sign_ok && micro_sign_host == greek_mu_host);
    let ascii_roman_host, ascii_roman_ok = W2HttpClient::IDNALookupToASCII("i.example");
    let roman_numeral_host, roman_numeral_ok = W2HttpClient::IDNALookupToASCII("Ⅰ.example");
    assert(ascii_roman_ok && roman_numeral_ok && roman_numeral_host == ascii_roman_host);
    let ascii_ligature_host, ascii_ligature_ok = W2HttpClient::IDNALookupToASCII("fi.example");
    let ligature_host, ligature_ok = W2HttpClient::IDNALookupToASCII("ﬁ.example");
    assert(ascii_ligature_ok && ligature_ok && ligature_host == ascii_ligature_host);
    let ascii_two_host, ascii_two_ok = W2HttpClient::IDNALookupToASCII("2.example");
    let superscript_two_host, superscript_two_ok = W2HttpClient::IDNALookupToASCII("².example");
    assert(ascii_two_ok && superscript_two_ok && superscript_two_host == ascii_two_host);
    let ascii_three_host, ascii_three_ok = W2HttpClient::IDNALookupToASCII("3.example");
    let superscript_three_host, superscript_three_ok = W2HttpClient::IDNALookupToASCII("³.example");
    assert(ascii_three_ok && superscript_three_ok && superscript_three_host == ascii_three_host);
    let ascii_one_host, ascii_one_ok = W2HttpClient::IDNALookupToASCII("1.example");
    let superscript_one_host, superscript_one_ok = W2HttpClient::IDNALookupToASCII("¹.example");
    assert(ascii_one_ok && superscript_one_ok && superscript_one_host == ascii_one_host);
    let ascii_n_host, ascii_n_ok = W2HttpClient::IDNALookupToASCII("n.example");
    let superscript_n_host, superscript_n_ok = W2HttpClient::IDNALookupToASCII("ⁿ.example");
    assert(ascii_n_ok && superscript_n_ok && superscript_n_host == ascii_n_host);
    let ascii_fl_host, ascii_fl_ok = W2HttpClient::IDNALookupToASCII("fl.example");
    let fl_ligature_host, fl_ligature_ok = W2HttpClient::IDNALookupToASCII("ﬂ.example");
    assert(ascii_fl_ok && fl_ligature_ok && fl_ligature_host == ascii_fl_host);
    let ascii_ffi_host, ascii_ffi_ok = W2HttpClient::IDNALookupToASCII("ffi.example");
    let ffi_ligature_host, ffi_ligature_ok = W2HttpClient::IDNALookupToASCII("ﬃ.example");
    assert(ascii_ffi_ok && ffi_ligature_ok && ffi_ligature_host == ascii_ffi_host);
    let ascii_roman_four_host, ascii_roman_four_ok = W2HttpClient::IDNALookupToASCII("iv.example");
    let roman_four_host, roman_four_ok = W2HttpClient::IDNALookupToASCII("Ⅳ.example");
    assert(ascii_roman_four_ok && roman_four_ok && roman_four_host == ascii_roman_four_host);
    let ascii_telephone_host, ascii_telephone_ok = W2HttpClient::IDNALookupToASCII("tel.example");
    let telephone_sign_host, telephone_sign_ok = W2HttpClient::IDNALookupToASCII("℡.example");
    assert(ascii_telephone_ok && telephone_sign_ok && telephone_sign_host == ascii_telephone_host);

    assert_idna_compatibility_mapping("Ĳ.example", "ij.example");
    assert_idna_compatibility_mapping("ĳ.example", "ij.example");
    assert_idna_compatibility_mapping("ﬀ.example", "ff.example");
    assert_idna_compatibility_mapping("ﬄ.example", "ffl.example");
    assert_idna_compatibility_mapping("Ⅱ.example", "ii.example");
    assert_idna_compatibility_mapping("Ⅵ.example", "vi.example");
    assert_idna_compatibility_mapping("①.example", "1.example");

    let sharp_s_host, sharp_s_ok = W2HttpClient::IDNALookupToASCII("ß.example");
    let sharp_s_alabel, sharp_s_alabel_ok = W2HttpClient::IDNALookupToASCII("xn--zca.example");
    let final_sigma_host, final_sigma_ok = W2HttpClient::IDNALookupToASCII("ς.example");
    let final_sigma_alabel, final_sigma_alabel_ok = W2HttpClient::IDNALookupToASCII("xn--3xa.example");
    assert(sharp_s_ok && sharp_s_alabel_ok && sharp_s_host == sharp_s_alabel);
    assert(final_sigma_ok && final_sigma_alabel_ok && final_sigma_host == final_sigma_alabel);

    assert_idna_lookup_error_fallback("\xCD\xB8.example");
    assert_idna_lookup_error_fallback("\xCE\x80.example");
    assert_idna_lookup_error_fallback("\xE2\xBF\xA0.example");
    assert_idna_lookup_error_fallback("\xEF\xB7\x90.example");
    assert_idna_lookup_error_fallback("\xEE\x80\x80.example");
    assert_idna_lookup_error_fallback("\xEF\xA3\xBF.example");
    assert_idna_lookup_error_fallback("\xF3\xB0\x80\x80.example");
    assert_idna_lookup_error_fallback("\xF3\xBF\xBF\xBD.example");
    assert_idna_lookup_error_fallback("\xF4\x80\x80\x80.example");
    assert_idna_lookup_error_fallback("\xF4\x8F\xBF\xBD.example");

    let _, invalid_leading_hyphen = W2HttpClient::IDNAToASCII("-invalid.example");
    let _, invalid_empty_label = W2HttpClient::IDNAToASCII("example..test");
    assert(!invalid_leading_hyphen && !invalid_empty_label);
}

fn verify_idna_sensitive_host_policy() {
    let fixture = L::ReadFile("W2/testdata/net_http_client_redirect_sensitive_headers.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 3);
        let want = fields[2] == "true";
        assert(W2HttpClient::ShouldCopySensitiveHeaders(fields[0], fields[1]) == want);
        cases++;
    }
    assert(cases == 18);
}

fn verify_idna_tls_case(port: i64, ca_pem: const u8[:]) {
    let session, trusted = http::session_trusting(ca_pem, 2000);
    assert(trusted);
    session.via = "127.0.0.1";
    let url = str("https://гофер.го:", port, "/idna/0");
    let response, error = W2HttpClient::Do(session, "GET", url, [], "", "");
    if error.code != 0 || response.status != 200 || response.body != "idna-tls-ok" {
        print("IDNA TLS request failed: status ", response.status, " error ", error.code);
        assert(false);
    }
    http::free(session);
}

fn verify_explicit_referer_https_downgrade(
    session:  http::Session&,
    tls_port: i64,
) {
    session.via = "127.0.0.1";
    var headers: W2Http::HeaderField[>..] = [];
    headers.push(W2Http::HeaderField {
        Name: "Referer", Value: "https://caller.example/path", HasValue: true,
    });
    let response, error = W2HttpClient::Do(
        session,
        "GET",
        str("https://127.0.0.1:", tls_port, "/explicit-referer-downgrade-start"),
        headers,
        "",
        "",
    );
    assert(error.code == 0 && response.status == 200);
    let referer, has_referer = http::header(response, "X-Seen-Referer");
    assert(has_referer && referer == "https://caller.example/path");
}

fn main() {
    var port_text: u8[>..] = [];
    assert(env("GOTRO_W2_HTTP_CLIENT_PORT", port_text));
    var port: i64 = 0;
    for byte in port_text {
        assert(byte >= '0' && byte <= '9');
        port = port * 10 + byte - '0';
    }
    assert(port > 0 && port < 65536);
    let base_url = str("http://127.0.0.1:", port);
    verify_idna_cases(port);
    verify_idna_sensitive_host_policy();

    var expect_continue_port_text: u8[>..] = [];
    assert(env("GOTRO_W2_HTTP_CLIENT_EXPECT_CONTINUE_PORT", expect_continue_port_text));
    var expect_continue_port: i64 = 0;
    for byte in expect_continue_port_text {
        assert(byte >= '0' && byte <= '9');
        expect_continue_port = expect_continue_port * 10 + byte - '0';
    }
    assert(expect_continue_port > 0 && expect_continue_port < 65536);
    verify_expect_continue_cases(expect_continue_port);

    var headers: W2Http::HeaderField[>..] = [];
    headers.push(W2Http::HeaderField { Name: "X-Request-ID", Value: "redirect-fixture", HasValue: true });
    headers.push(W2Http::HeaderField { Name: "Content-Type", Value: "text/plain", HasValue: true });
    var session = http::session(2000);
    session.via = "127.0.0.1";
    verify_gzip_cases(session, base_url);
    verify_gzip_output_limit(base_url);
    verify_response_trailers(session, base_url);
    verify_request_trailers(session, base_url);

    let policy_fixture = L::ReadFile("W2/testdata/net_http_client_redirect_policy.tsv");
    assert(policy_fixture.len > 0);
    let policy_lines = S::Split(policy_fixture, "\n");
    var policy_cases = 0;
    for line_index in policy_lines.len {
        let line = policy_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 7);
        if fields[1] == "MADEUPMETHOD" {
            // The policy unit test covers this Go test method token; Node's
            // HTTP parser rejects it before the local peer handler can inspect it.
            policy_cases++;
            continue;
        }
        let expected_method: const u8[:] = if fields[1].len == 0 { "GET" } else { fields[1] };
        let initial_body:    const u8[:] = if fields[3] == "true" { "payload" } else { "" };
        var policy_headers: W2Http::HeaderField[>..] = [];
        policy_headers.push(W2Http::HeaderField { Name: "Content-Type", Value: "application/test", HasValue: true });
        let policy_url = str(
            base_url, "/matrix/", fields[0], "?status=", fields[2],
            "&method=", expected_method, "&hasbody=", fields[3],
        );
        let result, policy_error = W2HttpClient::Do(session, fields[1], policy_url, policy_headers, "", initial_body);
        assert(policy_error.code == 0);
        if fields[5] == "true" {
            assert(result.status == 200);
            let got_method, has_method = http::header(result, "X-Seen-Method");
            let got_body, has_body = http::header(result, "X-Seen-Body");
            let got_type, has_type = http::header(result, "X-Seen-Content-Type");
            let want_body: const u8[:] = if fields[6] == "true" && initial_body.len > 0 { "payload" } else { "" };
            let want_type: const u8[:] = if fields[6] == "true" { "application/test" } else { "" };
            assert(has_method && got_method == fields[4]);
            assert(has_body && got_body == want_body);
            assert(has_type && got_type == want_type);
        } else {
            let want_status = S::AsI(fields[2]);
            if result.status != want_status {
                print("redirect case ", fields[0], ": status ", result.status, ", want ", want_status);
                assert(false);
            }
            var want_response_body: u8[>..] = [];
            if expected_method != "HEAD" && fields[2] != "304" {
                want_response_body.append("redirect-");
                want_response_body.append(fields[0]);
            }
            if result.body != want_response_body {
                print("redirect case ", fields[0], ": body ", result.body, ", want ", want_response_body);
                assert(false);
            }
        }
        policy_cases++;
    }
    assert(policy_cases == 45);

    let sequence_fixture = L::ReadFile("W2/testdata/net_http_client_redirect_sequence.tsv");
    assert(sequence_fixture.len > 0);
    let sequence_lines = S::Split(sequence_fixture, "\n");
    var sequence_cases = 0;
    for line_index in sequence_lines.len {
        let line = sequence_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 6);
        var sequence_headers: W2Http::HeaderField[>..] = [];
        sequence_headers.push(W2Http::HeaderField { Name: "Content-Type", Value: "application/test", HasValue: true });
        let sequence_result, sequence_error = W2HttpClient::Do(
            session, fields[1], str(base_url, "/sequence/", fields[0], "?hop=0"), sequence_headers, "", fields[3],
        );
        if sequence_error.code != 0 || sequence_result.status != S::AsI(fields[5]) {
            print("redirect sequence ", fields[0], ": status ", sequence_result.status, ", error ", sequence_error.call);
            assert(false);
        }
        sequence_cases++;
    }
    assert(sequence_cases == 16);

    let head_fixture = L::ReadFile("W2/testdata/net_http_client_head.tsv");
    assert(head_fixture.len > 0);
    let head_lines = S::Split(head_fixture, "\n");
    var head_cases = 0;
    for line_index in head_lines.len {
        let line = head_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 4);
        let head_url = if fields[1] == "@empty" { str(base_url, "/head") }
            else { str(base_url, "/head?cl=", fields[1]) };
        let head_result, head_error = W2HttpClient::Do(session, "HEAD", head_url, [], "", "");
        let got_length, has_length = http::header(head_result, "Content-Length");
        let want_length: const u8[:] = if fields[2] == "@empty" { "" } else { fields[2] };
        assert(head_error.code == 0 && head_result.status == 200);
        assert(head_result.body.len == 0);
        assert(has_length == (want_length.len > 0));
        assert(got_length == want_length);
        head_cases++;
    }
    assert(head_cases == 3);

    verify_redirect_policy_callbacks(session, base_url);
    verify_cookie_jar(session, base_url);
    verify_owned_cookie_jar(session, base_url);
    verify_owned_cookie_jar_public_suffix(session, base_url);
    verify_cookie_jar_explicit_mutation(session, base_url);
    verify_cookie_jar_host_scope(session, port);
    verify_custom_host_redirect(session, base_url);
    verify_host_sanitization(session, base_url);
    verify_redirect_body_reuse(session, base_url);
    verify_user_agent(session, base_url);
    verify_connection_close(session, base_url);
    verify_connection_reuse(session, base_url);
    verify_close_idle_connections(session, base_url);
    verify_head_chunked_response(session, base_url);
    verify_invalid_headers(session, base_url);
    verify_empty_response_reuse(session, base_url);
    verify_no_content_reuse(session, base_url);
    verify_empty_method(session, base_url);
    verify_method_tokens(session, base_url);
    verify_alpha_port(session, base_url);
    verify_missing_host(session);

    var tls_handshake_port_text: u8[>..] = [];
    assert(env("GOTRO_W2_HTTP_CLIENT_TLS_HANDSHAKE_PORT", tls_handshake_port_text));
    var tls_handshake_port: i64 = 0;
    for byte in tls_handshake_port_text {
        assert(byte >= '0' && byte <= '9');
        tls_handshake_port = tls_handshake_port * 10 + byte - '0';
    }
    assert(tls_handshake_port > 0 && tls_handshake_port < 65536);
    verify_tls_handshake_timeout(tls_handshake_port);

    var response_sequence_port_text: u8[>..] = [];
    assert(env("GOTRO_W2_HTTP_CLIENT_RESPONSE_SEQUENCE_PORT", response_sequence_port_text));
    var response_sequence_port: i64 = 0;
    for byte in response_sequence_port_text {
        assert(byte >= '0' && byte <= '9');
        response_sequence_port = response_sequence_port * 10 + byte - '0';
    }
    assert(response_sequence_port > 0 && response_sequence_port < 65536);
    verify_response_sequences(response_sequence_port);

    var tls_port_text: u8[>..] = [];
    assert(env("GOTRO_W2_HTTP_CLIENT_TLS_PORT", tls_port_text));
    var tls_port: i64 = 0;
    for byte in tls_port_text {
        assert(byte >= '0' && byte <= '9');
        tls_port = tls_port * 10 + byte - '0';
    }
    assert(tls_port > 0 && tls_port < 65536);
    var ca_path: u8[>..] = [];
    assert(env("GOTRO_W2_HTTP_CLIENT_CA_PATH", ca_path));
    let ca_pem = L::ReadFile(ca_path);
    assert(ca_pem.len > 0);
    var tls_proxy_session, tls_proxy_trusted = http::session_trusting(ca_pem, 2000);
    assert(tls_proxy_trusted);
    tls_proxy_session.via = "127.0.0.1";
    verify_http_proxy(
        session, tls_proxy_session, base_url, str("https://127.0.0.1:", tls_port), tls_port,
    );
    verify_url_userinfo_authorization(session, tls_proxy_session, port, tls_port);
    verify_explicit_referer_https_downgrade(tls_proxy_session, tls_port);
    http::free(tls_proxy_session);
    verify_idna_tls_case(tls_port, ca_pem);
    let tls_fixture = L::ReadFile("W2/testdata/net_http_client_tls.tsv");
    assert(tls_fixture.len > 0);
    let tls_lines = S::Split(tls_fixture, "\n");
    var tls_cases = 0;
    for line_index in tls_lines.len {
        let line = tls_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 5);
        let peer_port = if fields[0] == "https-to-http" { port } else { tls_port };
        let tls_path = if starts_with(fields[0], "server-name-override") {
            "/tls-server-name-override"
        } else { "/tls" };
        let tls_url = str("https://", fields[1], ":", peer_port, tls_path);
        let want_success = fields[3] == "success";
        let tls_server_name = if fields[4] == "-" { "" } else { fields[4] };
        if fields[2] == "test-ca" {
            var trusted_session, trusted = http::session_trusting(ca_pem, 2000);
            assert(trusted);
            verify_tls_case(trusted_session, tls_url, want_success, tls_server_name);
        } else {
            assert(fields[2] == "system");
            var system_session = http::session(2000);
            verify_tls_case(system_session, tls_url, want_success, tls_server_name);
        }
        tls_cases++;
    }
    assert(tls_cases == 6);

    let timeout_fixture = L::ReadFile("W2/testdata/net_http_client_timeout.tsv");
    assert(timeout_fixture.len > 0);
    let timeout_lines = S::Split(timeout_fixture, "\n");
    var timeout_cases = 0;
    for line_index in timeout_lines.len {
        let line = timeout_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 5);
        let timeout_ms = S::AsI(fields[2]);
        assert(timeout_ms > 0 && S::AsI(fields[3]) > timeout_ms);
        assert((fields[1] == "headers" && fields[4] == "timeout-before-response") ||
            (fields[1] == "body" && fields[4] == "timeout-during-body"));
        var timeout_session = http::session(timeout_ms);
        let path = if fields[1] == "headers" { "/timeout-headers" } else { "/timeout-body" };
        verify_timeout_case(timeout_session, str(base_url, path));
        timeout_cases++;
    }
    assert(timeout_cases == 2);
    verify_client_timeout_budget_cases(base_url);
    verify_client_timeout_option_composition(base_url);
    verify_response_header_timeout_cases(base_url);

    let redirected_post, post_error = W2HttpClient::Do(session, "POST", str(base_url, "/method-301"), headers, "text/plain", "payload");
    assert(post_error.code == 0 && redirected_post.status == 200 && redirected_post.body == "final-301");
    let method_301, has_method_301 = http::header(redirected_post, "X-Seen-Method");
    let body_301, has_body_301 = http::header(redirected_post, "X-Seen-Body");
    let type_301, has_type_301 = http::header(redirected_post, "X-Seen-Content-Type");
    let referer_301, has_referer_301 = http::header(redirected_post, "X-Seen-Referer");
    assert(has_method_301 && method_301 == "GET");
    assert(has_body_301 && body_301.len == 0);
    assert(has_type_301 && type_301.len == 0);
    assert(has_referer_301 && referer_301 == str(base_url, "/method-301"));

    let redirected_put, put_error = W2HttpClient::Do(session, "PUT", str(base_url, "/method-307"), headers, "text/plain", "payload");
    assert(put_error.code == 0 && redirected_put.status == 200 && redirected_put.body == "final-307");
    let method_307, has_method_307 = http::header(redirected_put, "X-Seen-Method");
    let body_307, has_body_307 = http::header(redirected_put, "X-Seen-Body");
    let type_307, has_type_307 = http::header(redirected_put, "X-Seen-Content-Type");
    assert(has_method_307 && method_307 == "PUT");
    assert(has_body_307 && body_307 == "payload");
    assert(has_type_307 && type_307 == "text/plain");

    var body_headers: W2Http::HeaderField[>..] = [];
    body_headers.push(W2Http::HeaderField { Name: "X-Request-ID", Value: "redirect-fixture", HasValue: true });
    body_headers.push(W2Http::HeaderField { Name: "Content-Encoding", Value: "gzip", HasValue: true });
    body_headers.push(W2Http::HeaderField { Name: "Content-Language", Value: "en", HasValue: true });
    body_headers.push(W2Http::HeaderField { Name: "Content-Location", Value: "/payload", HasValue: true });
    let body_dropped, drop_error = W2HttpClient::Do(session, "POST", str(base_url, "/drop-body-start"), body_headers, "text/plain", "payload");
    assert(drop_error.code == 0 && body_dropped.status == 200 && body_dropped.body == "final-drop-body");
    let method_after_drop, has_method_after_drop = http::header(body_dropped, "X-Seen-Method");
    let body_after_drop, has_body_after_drop = http::header(body_dropped, "X-Seen-Body");
    let type_after_drop, has_type_after_drop = http::header(body_dropped, "X-Seen-Content-Type");
    assert(has_method_after_drop && method_after_drop == "GET");
    assert(has_body_after_drop && body_after_drop.len == 0);
    assert(has_type_after_drop && type_after_drop.len == 0);

    let referer_chain, referer_error = W2HttpClient::Do(session, "GET", str(base_url, "/referer-start"), [], "", "");
    assert(referer_error.code == 0 && referer_chain.status == 200);
    let chain_referer, has_chain_referer = http::header(referer_chain, "X-Seen-Referer");
    assert(has_chain_referer && chain_referer == str(base_url, "/referer-middle"));

    var explicit_referer_headers: W2Http::HeaderField[>..] = [];
    explicit_referer_headers.push(W2Http::HeaderField { Name: "Referer", Value: "https://caller.example/path", HasValue: true });
    let explicit_referer, explicit_referer_error = W2HttpClient::Do(
        session, "GET", str(base_url, "/explicit-referer-start"), explicit_referer_headers, "", "",
    );
    assert(explicit_referer_error.code == 0 && explicit_referer.status == 200);
    let explicit_value, has_explicit_value = http::header(explicit_referer, "X-Seen-Referer");
    assert(has_explicit_value && explicit_value == "https://caller.example/path");

    var sensitive_headers: W2Http::HeaderField[>..] = [];
    sensitive_headers.push(W2Http::HeaderField { Name: "Authorization", Value: "Bearer fixture", HasValue: true });
    sensitive_headers.push(W2Http::HeaderField { Name: "Www-Authenticate", Value: "Basic realm=\"fixture\"", HasValue: true });
    sensitive_headers.push(W2Http::HeaderField { Name: "Cookie", Value: "session=fixture", HasValue: true });
    sensitive_headers.push(W2Http::HeaderField { Name: "Cookie2", Value: "$Version=\"1\"", HasValue: true });
    sensitive_headers.push(W2Http::HeaderField { Name: "Proxy-Authorization", Value: "Basic cHJveHk6Zml4dHVyZQ==", HasValue: true });
    sensitive_headers.push(W2Http::HeaderField { Name: "Proxy-Authenticate", Value: "Basic realm=\"proxy-fixture\"", HasValue: true });
    let trusted_url = str("http://example.test:", port_text);
    let copied, copied_error = W2HttpClient::Do(session, "GET", str(trusted_url, "/sensitive-copy-start"), sensitive_headers, "", "");
    assert(copied_error.code == 0 && copied.status == 200);
    let copied_headers, has_copied_headers = http::header(copied, "X-Sensitive-Headers");
    assert(has_copied_headers && copied_headers == "present");

    let stripped, stripped_error = W2HttpClient::Do(session, "GET", str(trusted_url, "/sensitive-strip-start"), sensitive_headers, "", "");
    assert(stripped_error.code == 0 && stripped.status == 200);
    let stripped_headers, has_stripped_headers = http::header(stripped, "X-Sensitive-Headers");
    assert(has_stripped_headers && stripped_headers == "absent");

    let no_location, no_location_error = W2HttpClient::Do(session, "GET", str(base_url, "/no-location"), [], "", "");
    assert(no_location_error.code == 0 && no_location.status == 302 && no_location.body == "no-location");
    verify_redirect_no_location_cases(session, base_url);

    let invalid_location, invalid_location_error = W2HttpClient::Do(session, "GET", str(base_url, "/invalid-location"), [], "", "");
    assert(invalid_location_error.call == "redirect URL" && invalid_location_error.code != 0);
    assert(invalid_location.status == 302 && invalid_location.body == "invalid-location");

    let limited, limit_error = W2HttpClient::Do(session, "GET", str(base_url, "/loop?hop=0"), [], "", "");
    assert(limit_error.call == "redirect limit" && limit_error.code != 0);
    assert(limited.status == 302 && limited.body == "hop=10");

    http::free(session);
    print("Gotro Goose HTTP client redirect integration test: ok");
}
