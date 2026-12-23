import std;
import A from "../../../A";
import B from "../../../B";
import F from "../../../F";
import I from "../../../I";
import L from "../../../L";
import S from "../../../S";
import T from "../../../T";
import X from "../../../X";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import tls from "github.com/kaitk/goose-tls@v0.0.6";
import http.client;
import W2Http from "..";
import W2HttpClient from ".";
import W2HttpCookieJar from "../cookiejar";
import W2HttpGzip from "../gzip";
import IDNAUnicode from "./idnaunicode";

fn port_from_env(name: const u8[:]) -> i64 {
    var text: u8[>..] = [];
    assert(env(name, text));
    let port, ok = parse_int(text);
    assert(ok && port > 0 && port < 65536);
    return port;
}

fn main() {
    let socks_port = port_from_env("GOTRO_W2_SOCKS5_PORT");
    let http_port = port_from_env("GOTRO_W2_SOCKS5_HTTP_PORT");
    let tls_port = port_from_env("GOTRO_W2_SOCKS5_TLS_PORT");
    var ca_path: u8[>..] = [];
    assert(env("GOTRO_W2_SOCKS5_CA_PATH", ca_path));
    let ca_pem = L::ReadFile(ca_path);
    assert(ca_pem.len > 0);

    let fixture = L::ReadFile("W2/testdata/net_http_client_socks5.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 11);
        let target_port = if fields[1] == "http" { http_port } else { tls_port };
        let target_url = str(fields[1], "://", fields[2], ":", target_port, fields[4]);
        var proxy_url: u8[>..] = [];
        proxy_url.append(fields[8]);
        proxy_url.append("://");
        if fields[9] != "-" {
            proxy_url.append(fields[9]);
            proxy_url.append(":");
            proxy_url.append(fields[10]);
            proxy_url.append("@");
        }
        format(proxy_url, "127.0.0.1:", socks_port);
        var response = http::ClientResponse { .. };
        var request_error = http::Error { .. };
        if fields[1] == "https" {
            var session, trusted = http::session_trusting(ca_pem, 5000);
            assert(trusted);
            response, request_error = W2HttpClient::DoWithSOCKS5ProxyClientTimeout(
                session, fields[3], target_url, proxy_url, [], "", "", 3000,
            );
            http::free(session);
        } else {
            var session = http::session(5000);
            response, request_error = W2HttpClient::DoWithSOCKS5Proxy(
                session, fields[3], target_url, proxy_url, [], "", "", 3000,
            );
            http::free(session);
        }
        let sentinel, has_sentinel = http::header(response, fields[6]);
        assert(request_error.code == 0 && response.status == S::AsI(fields[5]));
        assert(has_sentinel && sentinel == fields[7]);
        assert(response.body.len == 0);
        cases++;
    }
    assert(cases == 4);

    var rejected_auth_session = http::session(5000);
    let rejected_auth_url = str("http://127.0.0.1:", http_port, "/socks5/http-auth");
    let rejected_auth_response, rejected_auth_error = W2HttpClient::DoWithSOCKS5Proxy(
        rejected_auth_session, "HEAD", rejected_auth_url,
        str("socks5://bad:credential@127.0.0.1:", socks_port), [], "", "",
    );
    assert(rejected_auth_response.status == 0 && rejected_auth_error.call == "SOCKS5 authentication");
    http::free(rejected_auth_session);

    var environment_session = http::session(5000);
    let environment_url = str("http://proxyenv.test:", http_port, "/socks5/proxy-env");
    let selected_environment_proxy, selection_error = W2HttpClient::ProxyFromEnvironment(environment_url);
    assert(selection_error.code == 0 && selected_environment_proxy ==
        str("socks5h://test%40user:p%3Ass@127.0.0.1:", socks_port));
    let environment_response, environment_error = W2HttpClient::DoWithProxyFromEnvironment(
        environment_session, "GET", environment_url, [], "", "", 3000,
    );
    let environment_sentinel, has_environment_sentinel = http::header(environment_response, "X-Sentinel");
    assert(environment_error.code == 0 && environment_response.status == 200);
    assert(has_environment_sentinel && environment_sentinel == "socks5-environment-proxy-ok");
    http::free(environment_session);

    var socks_timeout_session = http::session(5000);
    let socks_timeout_url = str("http://127.0.0.1:", http_port, "/socks5/client-timeout");
    let socks_timeout_response, socks_timeout_error = W2HttpClient::DoWithSOCKS5ProxyClientTimeout(
        socks_timeout_session, "GET", socks_timeout_url, str("socks5://127.0.0.1:", socks_port), [], "", "", 750,
    );
    assert(socks_timeout_error.code == http::ETIMEDOUT && socks_timeout_error.call == "Client.Timeout exceeded");
    assert(socks_timeout_response.status == 0 && socks_timeout_session.ms == 5000);
    http::free(socks_timeout_session);

    var environment_timeout_session = http::session(5000);
    let environment_timeout_url = str("http://proxyenv.test:", http_port, "/socks5/client-timeout");
    let environment_timeout_response, environment_timeout_error = W2HttpClient::DoWithProxyFromEnvironmentClientTimeout(
        environment_timeout_session, "GET", environment_timeout_url, [], "", "", 750,
    );
    assert(environment_timeout_error.code == http::ETIMEDOUT && environment_timeout_error.call == "Client.Timeout exceeded");
    assert(environment_timeout_response.status == 0 && environment_timeout_session.ms == 5000);
    http::free(environment_timeout_session);
    print("Gotro Goose SOCKS5 and environment proxy integration: ok");
}
