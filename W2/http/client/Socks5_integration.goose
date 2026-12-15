import std;
import A from "../../../A";
import L from "../../../L";
import S from "../../../S";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import tls from "github.com/kaitk/goose-tls@v0.0.6";
import http.client;
import W2Http from "..";
import W2HttpClient from ".";
import W2HttpGzip from "../gzip";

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
        assert(fields.len == 9);
        let target_port = if fields[1] == "http" { http_port } else { tls_port };
        let target_url = str(fields[1], "://", fields[2], ":", target_port, fields[4]);
        let proxy_url = str(fields[8], "://127.0.0.1:", socks_port);
        var response = http::ClientResponse { .. };
        var request_error = http::Error { .. };
        if fields[1] == "https" {
            var session, trusted = http::session_trusting(ca_pem, 3000);
            assert(trusted);
            response, request_error = W2HttpClient::DoWithSOCKS5Proxy(
                session, fields[3], target_url, proxy_url, [], "", "",
            );
            http::free(session);
        } else {
            var session = http::session(3000);
            response, request_error = W2HttpClient::DoWithSOCKS5Proxy(
                session, fields[3], target_url, proxy_url, [], "", "",
            );
            http::free(session);
        }
        let sentinel, has_sentinel = http::header(response, fields[6]);
        assert(request_error.code == 0 && response.status == S::AsI(fields[5]));
        assert(has_sentinel && sentinel == fields[7]);
        assert(response.body.len == 0);
        cases++;
    }
    assert(cases == 3);

    var environment_session = http::session(3000);
    let environment_url = str("http://proxyenv.test:", http_port, "/socks5/proxy-env");
    let selected_environment_proxy, selection_error = W2HttpClient::ProxyFromEnvironment(environment_url);
    assert(selection_error.code == 0 && selected_environment_proxy == str("socks5h://127.0.0.1:", socks_port));
    let environment_response, environment_error = W2HttpClient::DoWithProxyFromEnvironment(
        environment_session, "GET", environment_url, [], "", "",
    );
    let environment_sentinel, has_environment_sentinel = http::header(environment_response, "X-Sentinel");
    assert(environment_error.code == 0 && environment_response.status == 200);
    assert(has_environment_sentinel && environment_sentinel == "socks5-environment-proxy-ok");
    http::free(environment_session);
    print("Gotro Goose SOCKS5 and environment proxy integration: ok");
}
