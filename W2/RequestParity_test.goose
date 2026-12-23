import std;
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import http.client;
import tls from "github.com/kaitk/goose-tls@v0.0.6";
import json;
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import L from "../L";
import M from "../M";
import S from "../S";
import T from "../T";
import X from "../X";
import W2 from "../W2";
import W2Http from "./http";
import W2HttpCookieJar from "./http/cookiejar";
import W2HttpClient from "./http/client";
import IDNAUnicode from "./http/client/idnaunicode";
import W2HttpGzip from "./http/gzip";
import W2HttpServer from "./http/server";
import W2HttpServeContent from "./http/server/servecontent";

fn decode_w2_cookie_fixture_escapes(value: const u8[:]) -> u8[>..] {
    var decoded: u8[>..] = [];
    var index = 0;
    while index < value.len {
        if index + 3 < value.len && value[index] == '\\' && value[index + 1] == 'x' {
            let code = value[index + 2..index + 4];
            if code == "00" { decoded.push(0); index += 4; continue; }
            if code == "7f" { decoded.push(0x7f); index += 4; continue; }
            if code == "80" { decoded.push(0x80); index += 4; continue; }
        }
        decoded.push(value[index]);
        index++;
    }
    return decoded;
}

fn net_http_expected_values(raw: const u8[:]) -> A::StringList {
    var values = A::NewStringList();
    if raw == "-" { return values; }
    let parts = S::Split(raw, ",");
    for part in parts {
        A::StringListPush(values, if part == "@empty" { "" } else if part == "@space" { " " } else { part });
    }
    return values;
}

fn net_http_url_fixture_value(raw: const u8[:]) -> const u8[:] {
    return if raw == "-" { "" } else { raw };
}

fn net_http_sniff_hex_value(byte: u8) -> i64 {
    if byte >= '0' && byte <= '9' { return byte - '0'; }
    if byte >= 'a' && byte <= 'f' { return byte - 'a' + 10; }
    if byte >= 'A' && byte <= 'F' { return byte - 'A' + 10; }
    return -1;
}

fn net_http_decode_request_escapes(value: const u8[:]) -> u8[>..] {
    var decoded: u8[>..] = [];
    var index = 0;
    while index < value.len {
        if value[index] != '\\' || index + 1 >= value.len {
            decoded.push(value[index]);
            index++;
            continue;
        }
        let escaped = value[index + 1];
        if escaped == 'r' { decoded.push('\r'); index += 2; }
        else if escaped == 'n' { decoded.push('\n'); index += 2; }
        else if escaped == 't' { decoded.push('\t'); index += 2; }
        else if escaped == 'x' && index + 3 < value.len {
            let high = net_http_sniff_hex_value(value[index + 2]);
            let low = net_http_sniff_hex_value(value[index + 3]);
            if high < 0 || low < 0 { return []; }
            decoded.push(((high << 4) | low) as! u8);
            index += 4;
        } else {
            decoded.push(value[index]);
            index++;
        }
    }
    return decoded;
}

fn net_http_decode_sniff_bytes(value: const u8[:]) -> u8[>..] {
    if value.len < 2 || value[0] != '"' || value[value.len - 1] != '"' { return []; }
    var decoded: u8[>..] = [];
    var index = 1;
    while index < value.len - 1 {
        if value[index] != '\\' {
            decoded.push(value[index]);
            index++;
            continue;
        }
        if index + 1 >= value.len - 1 { return []; }
        let escaped = value[index + 1];
        if escaped == 'x' {
            if index + 3 >= value.len - 1 { return []; }
            let high = net_http_sniff_hex_value(value[index + 2]);
            let low = net_http_sniff_hex_value(value[index + 3]);
            if high < 0 || low < 0 { return []; }
            decoded.push(((high << 4) | low) as! u8);
            index += 4;
        } else if escaped == 'n' {
            decoded.push('\n');
            index += 2;
        } else if escaped == 'r' {
            decoded.push('\r');
            index += 2;
        } else if escaped == 't' {
            decoded.push('\t');
            index += 2;
        } else if escaped == '\\' || escaped == '"' {
            decoded.push(escaped);
            index += 2;
        } else { return []; }
    }
    return decoded;
}

fn verify_net_http_serve_content_error_headers() {
    let fixture = L::ReadFile("W2/testdata/net_http_serve_content_error_headers.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 18);

        var request_headers: u8[>..] = [];
        if fields[5] != "-" {
            let entries = S::Split(fields[5], "~");
            for entry in entries {
                let separator = find(entry, "=");
                assert(separator > 0);
                request_headers.append(entry[..separator]);
                request_headers.append(": ");
                request_headers.append(entry[separator + 1..]);
                request_headers.append("\r\n");
            }
        }
        let request_text = str(fields[1], " /content HTTP/1.1\r\nHost: example.test\r\n", request_headers, "\r\n");
        let request, parse_status = http::parse(request_text);
        assert(parse_status == 200);

        var response_headers: W2Http::HeaderField[>..] = [];
        if fields[6] != "-" {
            let entries = S::Split(fields[6], "~");
            for entry in entries {
                let separator = find(entry, "=");
                assert(separator > 0);
                response_headers.push(W2Http::HeaderField {
                    Name: entry[..separator], Value: entry[separator + 1..], HasValue: true,
                });
            }
        }

        var response_buf: u8[>..] = [];
        var keep_alive = true;
        var stream = http::Stream { .. };
        var reply = http::Reply {
            buf:  response_buf, common: "", keep_alive: keep_alive, minor: 1,
            head: fields[1] == "HEAD", stream: stream, ..
        };
        let keep_error_headers = fields[0] == "true";
        let modtime: const u8[:] = if fields[4] == "-" { "" } else { fields[4] };
        let status = W2HttpServer::ServeContentBytesWithOptions(
            reply, request, fields[3], modtime, fields[2], response_headers, keep_error_headers,
        );
        assert(status == S::AsI(fields[7]) as! i32);

        let header_end = find(response_buf, "\r\n\r\n");
        assert(header_end >= 0);
        let header_block = response_buf[..header_end];
        var body: u8[>..] = [];
        body.append(response_buf[header_end + 4..]);
        if body.len > 0 && body[body.len - 1] == '\n' {
            body[body.len - 1] = '\\';
            body.push('n');
        }
        assert(net_http_fixture_value(I::ToS(status)) == fields[7]);
        assert(net_http_fixture_value(net_http_fixture_header_value(header_block, "Content-Type")) == fields[8]);
        assert(net_http_fixture_value(net_http_fixture_header_value(header_block, "Content-Range")) == fields[9]);
        assert(net_http_fixture_value(net_http_fixture_header_value(header_block, "Content-Encoding")) == fields[10]);
        assert(net_http_fixture_value(net_http_fixture_header_value(header_block, "ETag")) == fields[11]);
        assert(net_http_fixture_value(net_http_fixture_header_value(header_block, "Last-Modified")) == fields[12]);
        assert(net_http_fixture_value(net_http_fixture_header_value(header_block, "Cache-Control")) == fields[13]);
        assert(net_http_fixture_value(net_http_fixture_header_value(header_block, "Content-Length")) == fields[14]);
        assert(net_http_fixture_value(net_http_fixture_header_value(header_block, "Other-Header")) == fields[15]);
        assert(net_http_fixture_value(net_http_fixture_header_value(header_block, "X-Content-Type-Options")) == fields[16]);
        assert(net_http_fixture_value(body) == fields[17]);
        cases++;
    }
    assert(cases == 1);
}

fn append_net_http_cookie_pairs(out: u8[>..]&, count: i64, first_name: const u8[:], rest_name: const u8[:]) {
    for index in count {
        if index > 0 { out.append("; "); }
        let name = if index == 0 { first_name } else { rest_name };
        format(out, name, "=", index);
    }
}

fn verify_cookiejar_storage_parity() {
    let fixture = L::ReadFile("W2/testdata/net_http_cookiejar.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var jar = W2HttpCookieJar::CookieJar { .. };
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 4);
        let now = S::AsI(fields[1]);
        if fields[0] == "reset" {
            W2HttpCookieJar::Reset(jar);
        } else if fields[0] == "set" {
            var set_cookie_lines: const u8[:][>..] = [fields[3]];
            W2HttpCookieJar::SetCookiesAt(jar, fields[2], set_cookie_lines, now);
        } else if fields[0] == "get" {
            var cookies: const u8[:][>..] = [];
            W2HttpCookieJar::CookiesAt(jar, fields[2], cookies, now);
            var header: u8[>..] = [];
            for cookie_index in cookies.len / 3 {
                if cookie_index > 0 { header.append("; "); }
                let offset = cookie_index * 3;
                header.append(W2Http::AddCookieHeaderValue(
                    "", cookies[offset], cookies[offset + 1], cookies[offset + 2] == "true",
                ));
            }
            let expected = if fields[3] == "-" { "" } else { fields[3] };
            if header != expected {
                print("cookie jar fixture row ", cases, " URL ", fields[2], ": got '", header, "', want '", expected, "'");
                assert(false);
            }
        } else {
            assert(false);
        }
        cases++;
    }
    assert(cases == 262);

    var expiry_jar = W2HttpCookieJar::CookieJar { .. };
    var expiry_line: const u8[:][>..] = ["temporary=one; Max-Age=1; Path=/"];
    W2HttpCookieJar::SetCookiesAt(expiry_jar, "http://example.test/", expiry_line, 100);
    var before_expiry: const u8[:][>..] = [];
    W2HttpCookieJar::CookiesAt(expiry_jar, "http://example.test/", before_expiry, 100);
    assert(before_expiry.len == 3 && before_expiry[0] == "temporary");
    var after_expiry: const u8[:][>..] = [];
    W2HttpCookieJar::CookiesAt(expiry_jar, "http://example.test/", after_expiry, 101);
    assert(after_expiry.len == 0);
    assert(expiry_jar.NameAt.len == 1);
    var no_cookie_lines: const u8[:][>..] = [];
    W2HttpCookieJar::SetCookiesAt(expiry_jar, "http://example.test/", no_cookie_lines, 101);
    assert(expiry_jar.NameAt.len == 0);
}

fn verify_cookiejar_public_suffix_rules() {
    var jar = W2HttpCookieJar::CookieJar { .. };
    var invalid_rules: const u8[:][>..] = ["co..uk"];
    assert(!W2HttpCookieJar::SetPublicSuffixRules(jar, invalid_rules));
    var rules: const u8[:][>..] = ["CO.UK", "*.CK", "!WWW.CK", "!DEEP.WWW.CK"];
    assert(W2HttpCookieJar::SetPublicSuffixRules(jar, rules));

    var public_suffix_cookie: const u8[:][>..] = ["rejected=one; Domain=co.uk; Path=/"];
    W2HttpCookieJar::SetCookiesAt(jar, "http://foo.bar.co.uk/", public_suffix_cookie, 100);
    assert(jar.NameAt.len == 0);

    var registrable_cookie: const u8[:][>..] = ["shared=ok; Domain=bar.co.uk; Path=/"];
    W2HttpCookieJar::SetCookiesAt(jar, "http://foo.bar.co.uk/", registrable_cookie, 100);
    var sibling_site: const u8[:][>..] = [];
    W2HttpCookieJar::CookiesAt(jar, "http://sub.bar.co.uk/", sibling_site, 100);
    assert(sibling_site.len == 3 && sibling_site[0] == "shared" && sibling_site[1] == "ok");
    var other_site: const u8[:][>..] = [];
    W2HttpCookieJar::CookiesAt(jar, "http://else.co.uk/", other_site, 100);
    assert(other_site.len == 0);

    var wildcard_cookie: const u8[:][>..] = ["wild=bad; Domain=b.ck; Path=/"];
    W2HttpCookieJar::SetCookiesAt(jar, "http://a.b.ck/", wildcard_cookie, 100);
    var wildcard_site: const u8[:][>..] = [];
    W2HttpCookieJar::CookiesAt(jar, "http://b.ck/", wildcard_site, 100);
    assert(wildcard_site.len == 0);

    var exception_cookie: const u8[:][>..] = ["exception=ok; Domain=www.ck; Path=/"];
    W2HttpCookieJar::SetCookiesAt(jar, "http://www.ck/", exception_cookie, 100);
    var exception_subdomain: const u8[:][>..] = [];
    W2HttpCookieJar::CookiesAt(jar, "http://sub.www.ck/", exception_subdomain, 100);
    assert(exception_subdomain.len == 3 && exception_subdomain[0] == "exception");

    var nested_exception_cookie: const u8[:][>..] = ["nested=ok; Domain=www.ck; Path=/"];
    W2HttpCookieJar::SetCookiesAt(jar, "http://a.deep.www.ck/", nested_exception_cookie, 100);
    var nested_exception_subdomain: const u8[:][>..] = [];
    W2HttpCookieJar::CookiesAt(jar, "http://sub.deep.www.ck/", nested_exception_subdomain, 100);
    assert(nested_exception_subdomain.len == 3 && nested_exception_subdomain[0] == "nested");
    var outside_nested_exception: const u8[:][>..] = [];
    W2HttpCookieJar::CookiesAt(jar, "http://sub.www.ck/", outside_nested_exception, 100);
    assert(outside_nested_exception.len == 3 && outside_nested_exception[0] == "exception");

    var public_suffix_host_cookie: const u8[:][>..] = ["root=only; Domain=co.uk; Path=/"];
    W2HttpCookieJar::SetCookiesAt(jar, "http://co.uk/", public_suffix_host_cookie, 100);
    var public_suffix_host: const u8[:][>..] = [];
    W2HttpCookieJar::CookiesAt(jar, "http://co.uk/", public_suffix_host, 100);
    assert(public_suffix_host.len == 3 && public_suffix_host[0] == "root");
    var public_suffix_subdomain: const u8[:][>..] = [];
    W2HttpCookieJar::CookiesAt(jar, "http://foo.co.uk/", public_suffix_subdomain, 100);
    assert(public_suffix_subdomain.len == 0);

    var cannot_change_live_policy: const u8[:][>..] = ["com"];
    assert(!W2HttpCookieJar::SetPublicSuffixRules(jar, cannot_change_live_policy));
    W2HttpCookieJar::Reset(jar);
    var after_reset: const u8[:][>..] = ["blocked=bad; Domain=co.uk; Path=/"];
    W2HttpCookieJar::SetCookiesAt(jar, "http://foo.bar.co.uk/", after_reset, 100);
    assert(jar.NameAt.len == 0);
}

fn verify_net_http_byte_range_parity() {
    let fixture = L::ReadFile("W2/testdata/net_http_byte_ranges.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 4);
        var expected: W2Http::ByteRange[>..] = [];
        if fields[3] != "-" {
            let entries = S::Split(fields[3], ",");
            for entry in entries {
                let interval = S::Split(entry, ":");
                assert(interval.len == 2);
                expected.push(W2Http::ByteRange { Start: S::AsI(interval[0]), Length: S::AsI(interval[1]) });
            }
        }
        let actual, valid = W2Http::ParseByteRanges(fields[0], S::AsI(fields[1]));
        let expected_valid = fields[2] == "true";
        if valid != expected_valid || actual.len != expected.len {
            print("byte-range fixture mismatch at line ", line_index, ": valid ", valid, " ranges ", actual.len,
                  ", want valid ", expected_valid, " ranges ", expected.len);
            assert(false);
        }
        for range_index in actual.len {
            if actual[range_index].Start != expected[range_index].Start ||
                actual[range_index].Length != expected[range_index].Length {
                print("byte-range fixture mismatch at line ", line_index, " range ", range_index,
                      ": got ", actual[range_index].Start, ":", actual[range_index].Length,
                      ", want ", expected[range_index].Start, ":", expected[range_index].Length);
                assert(false);
            }
        }
        cases++;
    }
    assert(cases == 48);

    let range_limit_fixture = L::ReadFile("W2/testdata/net_http_byte_range_limits.tsv");
    assert(range_limit_fixture.len > 0);
    let range_limit_lines = S::Split(range_limit_fixture, "\n");
    var range_limit_cases = 0;
    for line_index in range_limit_lines.len {
        let line = range_limit_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 2);
        let count = S::AsI(fields[0]);
        let want = S::AsI(fields[1]);
        var spec: u8[>..] = [];
        for index in count {
            if index > 0 { spec.push(','); }
            spec.append("0-0");
        }
        let parsed, valid = W2Http::ParseByteRanges(str("bytes=", spec), 1000);
        if !valid || parsed.len != want {
            print("byte-range limit fixture ", count, ": valid ", valid, " ranges ", parsed.len, ", want ", want);
            assert(false);
        }
        range_limit_cases++;
    }
    assert(range_limit_cases == 2);
}

fn verify_net_http_serve_content_parity() {
    let fixture = L::ReadFile("W2/testdata/net_http_serve_content.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    var head_cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 13);
        let duplicate_head = fields[0] == "GET";
        let variant_count = if duplicate_head { 2 } else { 1 };
        var variant = 0;
        while variant < variant_count {
            let request_method: const u8[:] = if variant == 0 { fields[0] } else { "HEAD" };
            let expected_body:  const u8[:] = if variant == 0 { fields[12] } else { "-" };

            var request_headers: u8[>..] = [];
            if fields[4] != "-" {
                let entries = S::Split(fields[4], "~");
                for entry in entries {
                    let separator = find(entry, "=");
                    assert(separator > 0);
                    request_headers.append(entry[..separator]);
                    request_headers.append(": ");
                    request_headers.append(entry[separator + 1..]);
                    request_headers.append("\r\n");
                }
            }
            let request_text = str(request_method, " /content HTTP/1.1\r\nHost: example.test\r\n", request_headers, "\r\n");
            let request, parse_status = http::parse(request_text);
            assert(parse_status == 200);

            var response_headers: W2Http::HeaderField[>..] = [];
            if fields[5] != "-" {
                let entries = S::Split(fields[5], "~");
                for entry in entries {
                    let separator = find(entry, "=");
                    assert(separator > 0);
                    response_headers.push(W2Http::HeaderField {
                        Name: entry[..separator], Value: entry[separator + 1..], HasValue: true,
                    });
                }
            }

            var response_buf: u8[>..] = [];
            var keep_alive = true;
            var stream = http::Stream { .. };
            var reply = http::Reply {
                buf:  response_buf, common: "", keep_alive: keep_alive, minor: 1,
                head: request_method == "HEAD", stream: stream, ..
            };
            let body:    const u8[:] = if fields[1] == "-" { "" } else { fields[1] };
            let modtime: const u8[:] = if fields[3] == "-" { "" } else { fields[3] };
            let status = W2HttpServer::ServeContentBytes(reply, request, fields[2], modtime, body, response_headers);
            if status != S::AsI(fields[6]) as! i32 {
                print("ServeContent status mismatch at fixture line ", line_index, " got ", status);
                assert(false);
            }
            let header_end = find(response_buf, "\r\n\r\n");
            assert(header_end >= 0);
            let header_block = response_buf[..header_end];
            let actual_type = net_http_fixture_header_value(header_block, "Content-Type");
            let actual_range = net_http_fixture_header_value(header_block, "Content-Range");
            let actual_accept_ranges = net_http_fixture_header_value(header_block, "Accept-Ranges");
            let actual_last_modified = net_http_fixture_header_value(header_block, "Last-Modified");
            let actual_content_length = net_http_fixture_header_value(header_block, "Content-Length");
            let actual_etag = net_http_fixture_header_value(header_block, "ETag");
            let actual_cache_control = net_http_fixture_header_value(header_block, "Cache-Control");
            let actual_content_encoding = net_http_fixture_header_value(header_block, "Content-Encoding");
            var actual_body: u8[>..] = [];
            actual_body.append(response_buf[header_end + 4..]);
            var normalized_body: u8[>..] = [];
            normalized_body.append(actual_body);

            var normalized_type:   u8[>..] = [];
            var normalized_length: u8[>..] = [];
            normalized_type.append(actual_type);
            normalized_length.append(actual_content_length);
            if fields[7] == "@multipart" {
                assert(starts_with(actual_type, "multipart/byteranges; boundary=gotro-serve-content"));
                normalized_type.clear();
                normalized_type.append("@multipart");
                normalized_length.clear();
                normalized_length.append("@multipart");
                if request_method == "HEAD" {
                    assert(actual_body.len == 0);
                } else {
                    let expected_parts = S::Split(fields[12], "~");
                    verify_net_http_multipart_body(actual_body, expected_parts);
                    normalized_body.clear();
                    normalized_body.append(fields[12]);
                }
            } else if normalized_body.len > 0 && normalized_body[normalized_body.len - 1] == '\n' {
                normalized_body[normalized_body.len - 1] = '\\';
                normalized_body.push('n');
            }
            if fields[6] == "412" || fields[6] == "416" ||
                (fields[11] == "-" && find(fields[5], "Content-Encoding=") >= 0) {
                // net/http.ServeContent clears handler Content-Length before
                // writing precondition/range errors and skips it for encoded full
                // bodies. Goose's buffered writer adds wire framing lengths that
                // the Go ResponseRecorder does not synthesize.
                normalized_length.clear();
                normalized_length.append("-");
            }
            if fields[6] == "304" && find(fields[5], "Content-Encoding=") >= 0 {
                assert(actual_type.len == 0);
                assert(actual_content_length.len == 0);
                assert(actual_content_encoding.len == 0);
                assert(actual_etag == "\"A\"");
                assert(actual_cache_control == "private");
            }
            if fields[6] == "416" && find(fields[5], "ETag=") >= 0 {
                assert(actual_etag.len == 0);
                assert(actual_cache_control.len == 0);
                assert(actual_content_encoding.len == 0);
            }

            if net_http_fixture_value(normalized_type) != fields[7] ||
                net_http_fixture_value(actual_range) != fields[8] ||
                net_http_fixture_value(actual_accept_ranges) != fields[9] ||
                net_http_fixture_value(actual_last_modified) != fields[10] ||
                net_http_fixture_value(normalized_length) != fields[11] ||
                net_http_fixture_value(normalized_body) != expected_body {
                print("ServeContent mismatch at fixture line ", line_index,
                      ": type ", net_http_fixture_value(normalized_type), " / ", fields[7],
                      ", range ", net_http_fixture_value(actual_range), " / ", fields[8],
                      ", accept ", net_http_fixture_value(actual_accept_ranges), " / ", fields[9],
                      ", modified ", net_http_fixture_value(actual_last_modified), " / ", fields[10],
                      ", length ", net_http_fixture_value(normalized_length), " / ", fields[11],
                      ", body ", net_http_fixture_value(normalized_body), " / ", expected_body);
                assert(false);
            }
            if variant > 0 { head_cases++; }
            variant++;
        }
        cases++;
    }
    assert(cases == 83);
    assert(head_cases == 72);
}

fn net_http_fixture_header_value(headers: const u8[:], name: const u8[:]) -> u8[>..] {
    let lines = S::Split(headers, "\r\n");
    for line in lines {
        let separator = find(line, ":");
        if separator <= 0 || !http::same_name(line[..separator], name) { continue; }
        var value = line[separator + 1..];
        if value.len > 0 && value[0] == ' ' { value = value[1..]; }
        return str(value);
    }
    return [];
}

fn net_http_fixture_value(value: const u8[:]) -> const u8[:] {
    return if value.len == 0 { "-" } else { value };
}

fn verify_net_http_multipart_body(body: const u8[:], expected_parts: const u8[:][>..]&) {
    var cursor = 0;
    var shared_content_type: u8[>..] = [];
    for part in expected_parts {
        let separator = find(part, "=");
        assert(separator > 0);
        let range = part[..separator];
        let part_body = part[separator + 1..];
        let prefix = str("--gotro-serve-content\r\nContent-Range: ", range, "\r\nContent-Type: ");
        assert(cursor + prefix.len <= body.len);
        assert(body[cursor..cursor + prefix.len] == prefix);
        cursor += prefix.len;
        let type_end = find(body[cursor..], "\r\n\r\n");
        assert(type_end > 0);
        let content_type = body[cursor..cursor + type_end];
        if shared_content_type.len == 0 { shared_content_type.append(content_type); }
        else { assert(content_type == shared_content_type); }
        cursor += type_end + 4;
        assert(cursor + part_body.len + 2 <= body.len);
        assert(body[cursor..cursor + part_body.len] == part_body);
        cursor += part_body.len;
        assert(body[cursor..cursor + 2] == "\r\n");
        cursor += 2;
    }
    assert(body[cursor..] == "--gotro-serve-content--\r\n");
}

fn verify_net_http_servemux_patterns() {
    let fixture = L::ReadFile("W2/testdata/net_http_servemux_patterns.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 7);
        let pattern: const u8[:] = if fields[0] == "@empty" { "" } else { fields[0] };
        let actual_values, valid, matched = W2HttpServer::MatchPattern(pattern, fields[1], fields[2], fields[3]);
        assert(valid == (fields[4] == "true"));
        assert(matched == (fields[5] == "true"));
        var expected_values = A::NewStringList();
        if fields[6] != "-" {
            let pairs = S::Split(fields[6], ",");
            for pair in pairs {
                let separator = find(pair, "=");
                assert(separator > 0);
                A::StringListPush(expected_values, pair[..separator]);
                let value: const u8[:] = if pair[separator + 1..] == "@empty" { "" } else { pair[separator + 1..] };
                A::StringListPush(expected_values, value);
            }
        }
        if A::StringListLen(actual_values) != A::StringListLen(expected_values) {
            print("ServeMux path-value count mismatch at fixture line ", line_index);
            assert(false);
        }
        for value_index in A::StringListLen(actual_values) {
            if A::StringListAt(actual_values, value_index) != A::StringListAt(expected_values, value_index) {
                print("ServeMux path-value mismatch at fixture line ", line_index, " value ", value_index);
                assert(false);
            }
        }
        for pair_index in A::StringListLen(expected_values) / 2 {
            let name = A::StringListAt(expected_values, pair_index * 2);
            let expected_value = A::StringListAt(expected_values, pair_index * 2 + 1);
            assert(W2HttpServer::PathValue(actual_values, name) == expected_value);
        }
        assert(W2HttpServer::PathValue(actual_values, "__missing_path_value__") == "");
        cases++;
    }
    assert(cases == 95);
}

fn verify_net_http_servemux_route_selection() {
    let fixture = L::ReadFile("W2/testdata/net_http_servemux_routes.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 6);
        var patterns: const u8[:][>..] = [];
        let pattern_list = S::Split(fields[0], "~");
        for pattern in pattern_list { patterns.push(pattern); }
        let index, values, valid, matched = W2HttpServer::MatchPatterns(patterns, fields[1], fields[2], fields[3]);
        let expected_index = if fields[4] == "-" { -1 } else { S::AsI(fields[4]) };
        assert(valid && index == expected_index);
        assert(matched == (expected_index >= 0));
        let expected_pattern: const u8[:] = if expected_index < 0 { "" } else { patterns[expected_index] };
        assert(W2HttpServer::SelectedPattern(patterns, index) == expected_pattern);
        assert(W2HttpServer::SelectedPattern(patterns, patterns.len) == "");
        var expected_values = A::NewStringList();
        if fields[5] != "-" {
            let pairs = S::Split(fields[5], ",");
            for pair in pairs {
                let separator = find(pair, "=");
                assert(separator > 0);
                A::StringListPush(expected_values, pair[..separator]);
                A::StringListPush(expected_values, pair[separator + 1..]);
            }
        }
        assert(A::StringListLen(values) == A::StringListLen(expected_values));
        for value_index in A::StringListLen(values) {
            if A::StringListAt(values, value_index) != A::StringListAt(expected_values, value_index) {
                print("ServeMux route PathValue mismatch at fixture line ", line_index, " value ", value_index);
                assert(false);
            }
        }
        cases++;
    }
    assert(cases == 12);
}

fn verify_net_http_set_path_value_parity() {
    let fixture = L::ReadFile("W2/testdata/net_http_set_path_value.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 12);
        var values = A::NewStringList();
        var matched = false;
        if fields[0] != "-" {
            let parsed_values, valid, route_matched = W2HttpServer::MatchPattern(
                fields[0], fields[1], fields[2], fields[3],
            );
            assert(valid);
            values = copy(parsed_values);
            matched = route_matched;
        }
        if fields[4] != "@none" {
            W2HttpServer::SetPathValue(values, fields[4], fields[5]);
        }
        let after_first = W2HttpServer::PathValue(values, fields[8]);
        assert(after_first == fields[9]);
        if fields[6] != "@none" {
            W2HttpServer::SetPathValue(values, fields[6], fields[7]);
        }
        let after_second = W2HttpServer::PathValue(values, fields[8]);
        assert(after_second == fields[10]);
        assert(matched == (fields[11] == "true"));
        cases++;
    }
    assert(cases == 7);
}

fn verify_net_http_servemux_methods() {
    let fixture = L::ReadFile("W2/testdata/net_http_servemux_methods.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 6);
        var patterns: const u8[:][>..] = [];
        let pattern_list = S::Split(fields[0], "~");
        for pattern in pattern_list { patterns.push(pattern); }
        let _, _, valid, matched = W2HttpServer::MatchPatterns(patterns, fields[1], fields[2], fields[3]);
        assert(valid);
        var status:       i64     = 404;
        var actual_allow: u8[>..] = [];
        if matched {
            status = 204;
        } else {
            let allow, methods_valid = W2HttpServer::MatchingMethods(patterns, fields[1], fields[2], fields[3]);
            assert(methods_valid);
            if allow.len > 0 {
                status = 405;
                actual_allow.append(allow);
            }
        }
        assert(status == S::AsI(fields[4]));
        let expected_allow: const u8[:] = if fields[5] == "-" { "" } else { fields[5] };
        assert(actual_allow == expected_allow);
        cases++;
    }
    assert(cases == 8);
}

fn verify_net_http_servemux_conflicts() {
    let fixture = L::ReadFile("W2/testdata/net_http_servemux_conflicts.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 2);
        var patterns: const u8[:][>..] = [];
        let pattern_list = S::Split(fields[0], "~");
        for pattern in pattern_list { patterns.push(pattern); }
        assert(W2HttpServer::PatternsValid(patterns) == (fields[1] == "true"));
        cases++;
    }
    assert(cases == 30);
}

fn verify_net_http_servemux_redirects() {
    let fixture = L::ReadFile("W2/testdata/net_http_servemux_redirects.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 6);
        var patterns: const u8[:][>..] = [];
        if fields[0] != "-" {
            let pattern_list = S::Split(fields[0], "~");
            for pattern in pattern_list { patterns.push(pattern); }
        }
        let request_target = if fields[3] == "@empty" { "" } else { fields[3] };
        let status, location, valid = W2HttpServer::RequestOutcome(patterns, fields[1], fields[2], request_target);
        if !valid || status != S::AsI(fields[4]) {
            print("ServeMux redirect outcome mismatch at fixture line ", line_index, " status ", status);
            assert(false);
        }
        let expected_location: const u8[:] = if fields[5] == "-" { "" } else { fields[5] };
        if location != expected_location {
            print("ServeMux redirect Location mismatch at fixture line ", line_index, " got ", location);
            assert(false);
        }
        cases++;
    }
    assert(cases == 47);
}

fn verify_net_http_cross_origin_protection() {
    let fixture = L::ReadFile("W2/testdata/net_http_cross_origin_parity.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 9);
        var protection = W2HttpServer::NewCrossOriginProtection();
        if fields[6] != "-" {
            let trusted_origins = S::Split(fields[6], "~");
            for origin in trusted_origins { assert(W2HttpServer::AddTrustedOrigin(protection, origin)); }
        }
        if fields[7] != "-" {
            let bypass_patterns = S::Split(fields[7], "~");
            for pattern in bypass_patterns { assert(W2HttpServer::AddInsecureBypassPattern(protection, pattern)); }
        }
        var request_text = str(fields[1], " ", fields[3], " HTTP/1.1\r\nHost: ", fields[2], "\r\n");
        if fields[4] != "-" { request_text.append(str("Sec-Fetch-Site: ", fields[4], "\r\n")); }
        if fields[5] != "-" { request_text.append(str("Origin: ", fields[5], "\r\n")); }
        request_text.append("\r\n");
        let request, status = http::parse(request_text);
        assert(status == 200);
        assert(fields[8] == "200" || fields[8] == "403");
        let denied = W2HttpServer::CheckCrossOriginProtection(protection, request);
        assert(denied == (fields[8] == "403"));
        cases++;
    }
    assert(cases == 49);
}

fn verify_net_http_cross_origin_trusted_origin_validation() {
    let fixture = L::ReadFile("W2/testdata/net_http_cross_origin_trusted_origin.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 2);
        let origin = if fields[0] == "@empty" { "" } else { fields[0] };
        var protection = W2HttpServer::NewCrossOriginProtection();
        assert(W2HttpServer::AddTrustedOrigin(protection, origin) == (fields[1] == "true"));
        cases++;
    }
    assert(cases == 20);
}

fn verify_net_http_transfer_encoding_response() {
    let fixture = L::ReadFile("W2/testdata/net_http_transfer_encoding_response.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 6);
        var response_buf: u8[>..] = [];
        var keep_alive = true;
        var stream = http::Stream { .. };
        var reply = http::Reply {
            buf:        response_buf,
            common:     "",
            keep_alive: keep_alive,
            minor:      1,
            head:       fields[0] == "HEAD",
            stream:     stream,
            ..
        };
        http::start(reply, S::AsI(fields[1]) as! i32);
        W2Http::WriteResponseHeader(reply, "Transfer-Encoding", fields[2]);
        W2Http::FinishResponse(reply, fields[3], false);
        let header_end = find(response_buf, "\r\n\r\n");
        assert(header_end >= 0);
        assert(find(response_buf[..header_end], "\r\nContent-Type:") < 0);
        assert(find(response_buf[..header_end], "\r\nContent-Length:") < 0);
        var actual_transfer_encoding = A::NewStringList();
        let header_lines = S::Split(response_buf[..header_end], "\r\n");
        for header_line in header_lines {
            let colon = find(header_line, ":");
            if colon <= 0 || !http::same_name(header_line[..colon], "Transfer-Encoding") { continue; }
            var value = header_line[colon + 1..];
            if value.len > 0 && value[0] == ' ' { value = value[1..]; }
            A::StringListPush(actual_transfer_encoding, value);
        }
        let expected_transfer_encoding = net_http_expected_values(fields[4]);
        assert(A::StringListLen(actual_transfer_encoding) == A::StringListLen(expected_transfer_encoding));
        for value_index in A::StringListLen(actual_transfer_encoding) {
            if A::StringListAt(actual_transfer_encoding, value_index) != A::StringListAt(expected_transfer_encoding, value_index) {
                print("Transfer-Encoding response fixture line ", line_index, " header mismatch");
                assert(false);
            }
        }
        let response_body = response_buf[header_end + 4..];
        let expected_body = net_http_decode_sniff_bytes(fields[5]);
        if response_body != expected_body {
            print("Transfer-Encoding response fixture line ", line_index, " body mismatch");
            assert(false);
        }
        cases++;
    }
    assert(cases == 6);
}

fn verify_net_http_identity_response() {
    let fixture = L::ReadFile("W2/testdata/net_http_identity_response.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 4);
        var response_buf: u8[>..] = [];
        var keep_alive = true;
        var stream = http::Stream { .. };
        var reply = http::Reply {
            buf: response_buf, common: "", keep_alive: keep_alive, minor: 1, head: false, stream: stream, ..
        };
        http::start(reply, 200);
        W2Http::WriteResponseHeader(reply, "Content-Length", fields[1]);
        let transfer_encoding: const u8[:] = if fields[0] == "@empty" { "" } else { fields[0] };
        W2Http::WriteResponseHeader(reply, "Transfer-Encoding", transfer_encoding);
        W2Http::FinishResponse(reply, fields[2], false);
        let header_end = find(response_buf, "\r\n\r\n");
        assert(header_end >= 0);
        let headers = response_buf[..header_end];
        assert(net_http_fixture_header_value(headers, "Content-Length") == "3");
        let expected_content_type: const u8[:] = if fields[3] == "-" { "" } else { fields[3] };
        assert(net_http_fixture_header_value(headers, "Content-Type") == expected_content_type);
        assert(find(headers, "\r\nTransfer-Encoding:") < 0);
        assert(response_buf[header_end + 4..] == fields[2]);
        cases++;
    }
    assert(cases == 2);
}

fn verify_net_http_content_length_zero() {
    let fixture = L::ReadFile("W2/testdata/net_http_content_length_zero.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 2);
        var response_buf: u8[>..] = [];
        var keep_alive = true;
        var stream = http::Stream { .. };
        var reply = http::Reply {
            buf:        response_buf,
            common:     "",
            keep_alive: keep_alive,
            minor:      S::AsI(fields[1]) as! i32,
            head:       false,
            stream:     stream,
            ..
        };
        W2Http::StartResponse(reply, 200);
        W2Http::FinishResponse(reply, "", false);
        let header_end = find(response_buf, "\r\n\r\n");
        assert(header_end >= 0);
        assert(find(response_buf[..header_end], "\r\nContent-Length: 0\r\n") >= 0);
        assert(find(response_buf[..header_end], "\r\nTransfer-Encoding:") < 0);
        assert(response_buf[header_end + 4..].len == 0);
        cases++;
    }
    assert(cases == 2);
}

fn verify_net_http_disable_content_length() {
    let fixture = L::ReadFile("W2/testdata/net_http_disable_content_length.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 7);
        let minor = S::AsI(fields[1]) as! i32;
        let body: const u8[:] = if fields[3] == "@empty" { "" } else { fields[3] };
        var response_buf: u8[>..] = [];
        var keep_alive = minor > 0;
        var stream = http::Stream { .. };
        var reply = http::Reply {
            buf:   response_buf, common: "", keep_alive: keep_alive,
            minor: minor, head: fields[0] == "HEAD", stream: stream, ..
        };
        W2Http::StartResponse(reply, S::AsI(fields[2]) as! i32);
        W2Http::FinishResponseWithoutContentLength(reply, body, false);
        let header_end = find(response_buf, "\r\n\r\n");
        assert(header_end >= 0);
        let headers = response_buf[..header_end];
        assert(find(headers, "\r\nContent-Length:") < 0);
        assert(net_http_fixture_value(net_http_fixture_header_value(headers, "Content-Type")) == fields[4]);
        assert(net_http_fixture_value(net_http_fixture_header_value(headers, "Transfer-Encoding")) == fields[5]);
        let expected_body = net_http_decode_sniff_bytes(fields[6]);
        assert(response_buf[header_end + 4..] == expected_body);
        cases++;
    }
    assert(cases == 5);
}

fn verify_net_http_server_request_status() {
    let fixture = L::ReadFile("W2/testdata/net_http_server_request_status.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 4);
        var request_text: u8[>..] = [];
        if fields[1] == "@oversize" {
            request_text.append("GET / HTTP/1.1\r\nHost: foo\r\nFoo: ");
            for _ in 2097152 { request_text.push('x'); }
            request_text.append("\r\n\r\n");
        } else if fields[1] == "@large-header" {
            request_text.append("GET / HTTP/1.1\r\nHost: foo\r\nX-Large: ");
            for _ in 9000 { request_text.push('x'); }
            request_text.append("\r\n\r\n");
        } else if fields[1] == "@many-headers" {
            request_text.append("GET / HTTP/1.1\r\nHost: foo\r\n");
            for _ in 101 { request_text.append("X: y\r\n"); }
            request_text.append("\r\n");
        } else if fields[1] == "@long-line" {
            request_text.append("GET /");
            for _ in 9000 { request_text.push('x'); }
            request_text.append(" HTTP/1.1\r\nHost: foo\r\n\r\n");
        } else if fields[1] == "@long-method" {
            for _ in 17 { request_text.push('M'); }
            request_text.append(" / HTTP/1.1\r\nHost: foo\r\n\r\n");
        } else if fields[1] == "@long-method-malformed-query" {
            for _ in 17 { request_text.push('M'); }
            request_text.append(" /items?bad=%ZZ&good=query HTTP/1.1\r\nHost: foo\r\n\r\n");
        } else if fields[1] == "@large-body" {
            request_text.append("POST / HTTP/1.1\r\nHost: foo\r\nContent-Length: 1048577\r\n\r\n");
            for _ in 1048577 { request_text.push('x'); }
        } else if fields[1] == "@content-length-max" {
            request_text = "POST / HTTP/1.1\r\nHost: foo\r\nContent-Length: 9223372036854775807\r\n\r\n";
        } else if fields[1] == "@content-length-long-leading-zero" {
            request_text = "POST / HTTP/1.1\r\nHost: foo\r\nContent-Length: 0000000000000000003\r\n\r\nabc";
        } else if fields[1] == "@content-length-different-text" {
            request_text = "POST / HTTP/1.1\r\nHost: foo\r\nContent-Length: 03\r\nContent-Length: 3\r\n\r\n";
        } else if fields[1] == "@chunked-content-length" {
            request_text = "POST / HTTP/1.1\r\nHost: foo\r\nTransfer-Encoding: chunked\r\nContent-Length: 3\r\n\r\n3\r\nabc\r\n0\r\n\r\n";
        } else if fields[1] == "@transfer-empty-http11" {
            request_text = "POST /transfer-empty-http11 HTTP/1.1\r\nHost: foo\r\nTransfer-Encoding: \r\n\r\n";
        } else if fields[1] == "@transfer-empty-http10" {
            request_text = "POST /transfer-empty-http10 HTTP/1.0\r\nHost: foo\r\nTransfer-Encoding: \r\n\r\n";
        } else if fields[1] == "@transfer-unsupported-http10" {
            request_text = "POST /transfer-unsupported-http10 HTTP/1.0\r\nHost: foo\r\nTransfer-Encoding: gzip\r\n\r\n";
        } else if fields[1] == "@transfer-invalid-value-http10" {
            request_text = "POST /transfer-invalid-value-http10 HTTP/1.0\r\nHost: foo\r\nTransfer-Encoding: \x00chunked\r\n\r\n";
        } else if fields[1] == "@transfer-chunked-http10" {
            request_text = "POST /transfer-chunked-http10 HTTP/1.0\r\nHost: foo\r\nTransfer-Encoding: chunked\r\n\r\n";
        } else if fields[1] == "@transfer-chunked-length-http10" {
            request_text = "POST /transfer-chunked-length-http10 HTTP/1.0\r\nHost: foo\r\nTransfer-Encoding: chunked\r\nContent-Length: 3\r\n\r\nabc";
        } else { request_text = net_http_decode_request_escapes(fields[1]); }
        let request, status = W2HttpServer::ParseRequest(request_text);
        if status != S::AsI(fields[3]) {
            print("server request status mismatch at fixture line ", line_index, " (", fields[0], "): got ", status, ", want ", fields[3]);
            assert(false);
        }
        if fields[0] == "host-connect-authority" {
            assert(request.method == "CONNECT");
            assert(request.target == "golang.org:443");
            assert(request.len == request_text.len);
            let _, has_host = http::field_of(request, "Host");
            assert(!has_host);
            let request_header, has_request_header = http::field_of(request, "X-Request-Test");
            assert(has_request_header && request_header == "retained");
            assert(W2::RequestHost(request) == "golang.org:443");
        }
        if fields[0] == "host-connect-authority-with-host" {
            assert(request.method == "CONNECT");
            assert(request.target == "golang.org:443");
            assert(request.len == request_text.len);
            let host, has_host = http::field_of(request, "Host");
            assert(has_host && host == "golang.org:443");
            let request_header, has_request_header = http::field_of(request, "X-Request-Test");
            assert(has_request_header && request_header == "retained");
            assert(W2::RequestHost(request) == "golang.org:443");
        }
        if fields[0] == "host-connect-authority-mismatched-host" {
            assert(request.method == "CONNECT");
            assert(request.target == "golang.org:443");
            let host, has_host = http::field_of(request, "Host");
            assert(has_host && host == "header.example");
            assert(W2::RequestHost(request) == "golang.org:443");
        }
        if fields[0] == "host-lenient-valid-host-bytes" {
            assert(W2::RequestHost(request) == "foo!$%&()*+,-.:;=[]'_~bar");
            assert(request.fields == "Host: foo!$%&()*+,-.:;=[]'_~bar\r\n");
            let limited_request, limited_status = W2HttpServer::ParseRequest(request_text, request_text.len);
            assert(limited_status == 200 && limited_request.fields == request.fields);
        }
        if fields[0] == "host-lenient-single-character" {
            assert(W2::RequestHost(request) == "!");
            let limited_request, limited_status = W2HttpServer::ParseRequest(request_text, request_text.len);
            assert(limited_status == 200 && limited_request.fields == request.fields);
        }
        if fields[0] == "request-opaque-uri-host-fallback" {
            assert(request.target == "http:opaque?x=1");
            assert(W2::RequestHost(request) == "opaque-host.example");
            assert(W2::RequestUserAgent(request) == "opaque-agent");
            assert(request.fields == "Host: opaque-host.example\r\nUser-Agent: opaque-agent\r\n");
        }
        if fields[0] == "request-empty-authority-uri-path" {
            assert(request.target == "http:/path?x=1");
            assert(W2::RequestHost(request) == "empty-authority.example");
            assert(W2::RequestUserAgent(request) == "empty-authority-agent");
        }
        if fields[0] == "request-empty-authority-uri-slashes" {
            assert(request.target == "http:///path?x=1");
            assert(W2::RequestHost(request) == "empty-slashes.example");
            assert(W2::RequestUserAgent(request) == "empty-slashes-agent");
        }
        if fields[0] == "request-uri-userinfo-with-empty-host" {
            assert(request.target == "http://user@/path?x=1");
            assert(W2::RequestHost(request) == "userinfo-host.example");
            assert(W2::RequestUserAgent(request) == "userinfo-agent");
        }
        if fields[0] == "request-absolute-uri-with-host" {
            assert(request.target == "http://url.example/path?q=1");
            assert(W2::RequestHost(request) == "url.example");
        }
        if fields[0] == "host-connect-path-with-host" {
            assert(request.method == "CONNECT");
            assert(request.target == "/_goRPC_");
            let host, has_host = http::field_of(request, "Host");
            assert(has_host && host == "example.test");
            let request_header, has_request_header = http::field_of(request, "X-Request-Test");
            assert(has_request_header && request_header == "retained");
            assert(W2::RequestHost(request) == "example.test");
        }
        if fields[0] == "host-unknown-method-notify-star" {
            assert(request.method == "NOTIFY");
            assert(request.target == "*");
            assert(W2::RequestHost(request) == "example.test");
            assert(request.fields == "Host: example.test\r\n");
        }
        if fields[0] == "host-http2-upgrade-preface" {
            assert(request.method == "PRI");
            assert(request.target == "*");
            assert(request.minor == 0);
            assert(!request.keep_alive);
            assert(request.len == request_text.len);
            assert(request.fields.len == 0);
            let _, has_host = http::field_of(request, "Host");
            assert(!has_host && W2::RequestHost(request).len == 0);
        }
        if fields[0] == "host-malformed-query-percent-escape" {
            assert(request.method == "GET");
            assert(request.target == "/items?bad=%ZZ&good=query");
            let form, post_form, valid = W2Http::RequestParseForm(request, "");
            let form_json, form_ok = X::AnyToJson(form);
            let post_form_json, post_form_ok = X::AnyToJson(post_form);
            assert(!valid && form_ok && post_form_ok);
            assert(form_json == "{\"good\":[\"query\"]}" && post_form_json == "{}");
        }
        if fields[0] == "request-lf-only-line-endings" {
            assert(request.method == "GET" && request.target == "/lf-only" && request.minor == 1);
            assert(W2::RequestHost(request) == "foo");
            assert(W2::RequestUserAgent(request) == "w2-parity");
            let request_header, has_request_header = W2::RequestHeader(request, "X-Request-Test");
            assert(has_request_header && request_header == "retained");
            let request_header_values = W2Http::RequestHeaderValues(request, "X-Request-Test");
            assert(A::StringListLen(request_header_values) == 1 && A::StringListAt(request_header_values, 0) == "retained");
            var header_keys: u8[>..] = [];
            let request_headers = W2::RequestHeaders(request, header_keys);
            assert(M::GetStr(request_headers, "x-request-test") == "retained");
            let request_cookie, has_request_cookie = W2::RequestCookie(request, "sid");
            assert(has_request_cookie && request_cookie == "abc");
            let cookie_values = W2Http::RequestCookieValues(request, "sid");
            assert(A::StringListLen(cookie_values) == 1 && A::StringListAt(cookie_values, 0) == "abc");
            assert(request.fields == "Host: foo\nUser-Agent: w2-parity\nX-Request-Test: retained\nCookie: sid=abc\n");
        }
        if fields[0] == "request-lf-only-body-preserved" {
            assert(request.method == "POST" && request.target == "/lf-body" && request.minor == 1);
            assert(request.body == 3);
            assert(request.fields == "Host: foo\nContent-Length: 3\n");
        }
        if fields[0] == "request-lf-only-cross-origin-bypass" {
            var protection = W2HttpServer::NewCrossOriginProtection();
            assert(W2HttpServer::AddInsecureBypassPattern(protection, "/bypass/"));
            assert(W2Http::RequestAuthority(request) == "foo");
            assert(!W2HttpServer::CheckCrossOriginProtection(protection, request));
        }
        if fields[0] == "host-header-over-8k-under-go-limit" {
            let large_header, found = http::field_of(request, "X-Large");
            assert(found && large_header.len == 9000);
        }
        if fields[0] == "header-count-over-100-under-go-limit" {
            assert(request.fields.len > 600);
        }
        if fields[0] == "request-line-over-8k-under-go-limit" {
            assert(request.target.len == 9001);
        }
        if fields[0] == "method-over-16-bytes-under-go-limit" {
            assert(request.method == "MMMMMMMMMMMMMMMMM" && request.target == "/");
        }
        if fields[0] == "long-method-with-malformed-query" {
            assert(request.method == "MMMMMMMMMMMMMMMMM");
            assert(request.target == "/items?bad=%ZZ&good=query");
            let form, post_form, valid = W2Http::RequestParseForm(request, "");
            let form_json, form_ok = X::AnyToJson(form);
            let post_form_json, post_form_ok = X::AnyToJson(post_form);
            assert(!valid && form_ok && post_form_ok);
            assert(form_json == "{\"good\":[\"query\"]}" && post_form_json == "{}");
        }
        if fields[0] == "request-body-over-1m" {
            assert(request.body == 1048577);
        }
        if fields[0] == "request-content-length-max-int64" {
            assert(request.method == "POST" && request.target == "/");
            assert(request.body == 9223372036854775807);
            assert(find(request.fields, "Content-Length: 9223372036854775807") >= 0);
        }
        if fields[0] == "request-content-length-long-leading-zero" {
            assert(request.body == 3);
            assert(find(request.fields, "Content-Length: 0000000000000000003") >= 0);
        }
        if fields[0] == "request-chunked-with-content-length" {
            assert(request.chunked && request.body == 0);
            assert(find(request.fields, "Transfer-Encoding: chunked") >= 0);
            assert(find(request.fields, "Content-Length: 3") >= 0);
            let _, has_content_length = W2::RequestHeader(request, "Content-Length");
            let _, has_transfer_encoding = W2::RequestHeader(request, "Transfer-Encoding");
            assert(!has_content_length && !has_transfer_encoding);
            let content_length_values = W2Http::RequestHeaderValues(request, "Content-Length");
            let transfer_encoding_values = W2Http::RequestHeaderValues(request, "Transfer-Encoding");
            assert(A::StringListLen(content_length_values) == 0 && A::StringListLen(transfer_encoding_values) == 0);
            assert(!W2Http::RequestHeaderHasToken(request, "Transfer-Encoding", "chunked"));
            var header_keys: u8[>..] = [];
            let headers = W2::RequestHeaders(request, header_keys);
            assert(M::GetStr(headers, "content-length").len == 0);
            assert(M::GetStr(headers, "transfer-encoding") == "chunked");
        }
        if fields[0] == "transfer-coding-empty-http10" || fields[0] == "transfer-coding-unsupported-http10" ||
            fields[0] == "transfer-coding-chunked-http10" || fields[0] == "transfer-coding-chunked-content-length-http10" {
            let want_body = if fields[0] == "transfer-coding-chunked-content-length-http10" { 3 } else { 0 };
            assert(request.minor == 0 && !request.chunked && request.body == want_body);
            assert(find(request.fields, "Transfer-Encoding:") >= 0);
            let _, has_transfer_encoding = W2::RequestHeader(request, "Transfer-Encoding");
            assert(!has_transfer_encoding);
            let transfer_encoding_values = W2Http::RequestHeaderValues(request, "Transfer-Encoding");
            assert(A::StringListLen(transfer_encoding_values) == 0);
            assert(!W2Http::RequestHeaderHasToken(request, "Transfer-Encoding", "chunked"));
            if fields[0] == "transfer-coding-chunked-content-length-http10" {
                let content_length, has_content_length = W2::RequestHeader(request, "Content-Length");
                assert(has_content_length && content_length == "3");
            }
        }
        cases++;
    }
    assert(cases == 96);
    let ordinary_request = "GET / HTTP/1.1\r\nHost: foo\r\n\r\n";
    let _, default_limit_status = W2HttpServer::ParseRequest(ordinary_request);
    let _, strict_limit_status = W2HttpServer::ParseRequest(ordinary_request, 1);
    let _, negative_limit_status = W2HttpServer::ParseRequest(ordinary_request, -1);
    assert(default_limit_status == 200 && strict_limit_status == 431 && negative_limit_status == 200);
    let lf_request = "GET /lf-only HTTP/1.1\nHost: foo\nUser-Agent: w2-parity\nX-Request-Test: retained\nCookie: sid=abc\n\n";
    let _, lf_exact_limit_status = W2HttpServer::ParseRequest(lf_request, lf_request.len);
    let _, lf_short_limit_status = W2HttpServer::ParseRequest(lf_request, lf_request.len - 1);
    assert(lf_exact_limit_status == 200 && lf_short_limit_status == 431);
    var large_header_request: u8[>..] = "GET / HTTP/1.1\r\nHost: foo\r\nX-Large: ";
    for _ in 9000 { large_header_request.push('x'); }
    large_header_request.append("\r\n\r\n");
    let _, custom_limit_status = W2HttpServer::ParseRequest(large_header_request, 8192);
    assert(custom_limit_status == 431);
}

fn verify_net_http_set_cookie_write() {
    let fixture = L::ReadFile("W2/testdata/net_http_set_cookie_write.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 11);
        let name:  const u8[:] = if fields[0] == "@empty" { "" } else { fields[0] };
        let value: const u8[:] = if fields[1] == "@empty" { "" } else { fields[1] };
        let max_age = S::AsI(fields[2]);
        let path:      const u8[:] = if fields[3] == "-" { "" } else { fields[3] };
        let domain:    const u8[:] = if fields[4] == "-" { "" } else { fields[4] };
        let expires:   const u8[:] = if fields[5] == "-" { "" } else { fields[5] };
        let same_site: const u8[:] = if fields[8] == "Default" { "" } else { fields[8] };
        var response_buffer: u8[>..] = [];
        var keep_alive = true;
        var stream = http::Stream { .. };
        var reply = http::Reply {
            buf:  response_buffer, common: "", keep_alive: keep_alive, minor: 1,
            head: false, stream: stream, ..
        };
        let wrote = W2Http::SetResponseCookie(
            reply, name, value, max_age, path, fields[6] == "true",
            fields[7] == "true", same_site, domain, expires, fields[9] == "true",
        );
        let want_write = fields[10] != "-";
        assert(wrote == want_write);
        if want_write {
            assert(response_buffer == str("Set-Cookie: ", fields[10], "\r\n"));
        } else {
            assert(response_buffer.len == 0);
        }
        cases++;
    }
    assert(cases == 30);
}

fn verify_route_param_json_map() {
    let req, status = http::parse("GET /settings/{\"count\":7,\"enabled\":true} HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(status == 200);
    let value, valid = W2::RouteParamJsonMap(req, "GET", "/settings/:value", "value");
    assert(valid && X::AnyKind(value) == X::AnyKindMap);
    let enabled, enabled_found = X::AnyMapGetString(value, "enabled");
    let enabled_value, enabled_type = X::AnyAsBool(enabled);
    assert(enabled_found && enabled_type && enabled_value);
    let count, count_found = X::AnyMapGetString(value, "count");
    let count_value, count_type = X::AnyAsInt(count);
    assert(count_found && count_type && count_value == 7);

    let null_req, null_status = http::parse("GET /settings/null HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(null_status == 200);
    let null_value, null_valid = W2::RouteParamJsonMap(null_req, "GET", "/settings/:value", "value");
    assert(null_valid && X::AnyKind(null_value) == X::AnyKindNil);

    let invalid_req, invalid_status = http::parse("GET /settings/not-json HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(invalid_status == 200);
    let invalid_value, invalid_valid = W2::RouteParamJsonMap(invalid_req, "GET", "/settings/:value", "value");
    let invalid_json, invalid_json_valid = X::AnyToJson(invalid_value);
    assert(!invalid_valid && invalid_json_valid && invalid_json == "{}");
}

fn verify_gotro_request_headers_parity() {
    let fixture = L::ReadFile("W2/testdata/net_http_gotro_request_headers.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "\t");
        assert(fields.len == 9);
        let request_text = S::Replace(S::Replace(S::Replace(fields[1], "\\r\\n", "\r\n"), "@SP", " "), "@TAB", "\t");
        var req = http::Request { .. };
        var status: i64 = 0;
        if fields[0] == "identity-transfer-encoding-snapshot" ||
            fields[0] == "identity-post-transfer-encoding-snapshot" {
            // The W2 server adapter follows net/http and rejects identity
            // framing; this isolates the header snapshot's fasthttp behavior.
            req = http::Request {
                method:     if fields[0] == "identity-transfer-encoding-snapshot" { "GET" } else { "POST" },
                target:     "/identity",
                minor:      1,
                keep_alive: true,
                body:       0,
                chunked:    false,
                expect:     false,
                len:        request_text.len,
                fields:     "Host: example.test\r\nTransfer-Encoding: identity\r\n",
            };
            status = 200;
        } else {
            req, status = W2HttpServer::ParseRequest(request_text);
        }
        assert(status == 200);
        var key_storage: u8[>..] = [];
        var headers = W2::RequestHeaders(req, key_storage);
        if fields[2] == "@absent" { assert(!M::Has(headers, "cookie")); }
        else { assert(M::Has(headers, "cookie") && M::GetStr(headers, "cookie") == fields[2]); }
        if fields[3] == "@absent" { assert(!M::Has(headers, "x-repeat")); }
        else { assert(M::Has(headers, "x-repeat") && M::GetStr(headers, "x-repeat") == fields[3]); }
        assert(M::Has(headers, "host") == (find(fields[4], "host") >= 0));
        assert(M::Has(headers, "user-agent") == (find(fields[4], "user-agent") >= 0));
        assert(M::Has(headers, "content-type") == (find(fields[4], "content-type") >= 0));
        assert(M::Has(headers, "trailer") == (find(fields[4], "trailer") >= 0));
        assert(M::Has(headers, "x-empty") == (find(fields[4], "x-empty") >= 0));
        assert(M::Has(headers, "connection") == (find(fields[4], "connection") >= 0));
        for index in 2 {
            let key = if index == 0 { "content-length" } else { "transfer-encoding" };
            let expected = fields[5 + index];
            if expected == "@absent" { assert(!M::Has(headers, key)); }
            else { assert(M::Has(headers, key) && M::GetStr(headers, key) == expected); }
        }
        if fields[7] == "@absent" { assert(!M::Has(headers, "trailer")); }
        else { assert(M::Has(headers, "trailer") && M::GetStr(headers, "trailer") == fields[7]); }
        let expected_connection = S::Replace(fields[8], "@SP", " ");
        if expected_connection == "@absent" { assert(!M::Has(headers, "connection")); }
        else { assert(M::Has(headers, "connection") && M::GetStr(headers, "connection") == expected_connection); }
        if fields[0] == "folded-x-repeat-value" {
            let first_value, found = W2::RequestHeader(req, "X-Repeat");
            assert(found && first_value == "first second");
            let all_values = W2Http::RequestHeaderValues(req, "X-Repeat");
            assert(A::StringListLen(all_values) == 1 && A::StringListAt(all_values, 0) == "first second");
            assert(req.fields == "Host: example.test\r\nX-Repeat: first\r\n  second\r\n");
        }
        cases++;
    }
    assert(cases == 22);

    let mutable_snapshot_request_text = "GET / HTTP/1.1\r\nHost: example.test\r\nX-Mode: original\r\n\r\n";
    var mutable_snapshot_request, mutable_snapshot_status = W2HttpServer::ParseRequest(mutable_snapshot_request_text);
    assert(mutable_snapshot_status == 200);
    var header_cache = W2::RequestHeadersCache { .. };
    W2::RequestHeadersCacheInit(mutable_snapshot_request, header_cache);
    assert(header_cache.Initialized && M::GetStr(header_cache.Values, "x-mode") == "original");
    M::Set(header_cache.Values, "x-mode", "caller");
    mutable_snapshot_request.fields = "Host: example.test\r\nX-Mode: request-changed\r\n";
    W2::RequestHeadersCacheInit(mutable_snapshot_request, header_cache);
    assert(M::GetStr(header_cache.Values, "x-mode") == "caller");
}

fn verify_request_context_host_proto_parity() {
    let fixture = L::ReadFile("W2/testdata/request_context_host_proto.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "\t");
        assert(fields.len == 5);
        let request_text = S::Replace(fields[1], "\\r\\n", "\r\n");
        let request, status = W2HttpServer::ParseRequest(request_text);
        assert(status == 200);
        assert(W2::RequestContextAuthority(request) == fields[2]);
        assert(W2::RequestContextHost(request, false) == fields[3]);
        assert(W2::RequestContextProto(request, false) == fields[4]);
        assert(W2::RequestContextProto(request, true) == "https://");
        assert(W2::RequestContextHost(request, true) == str("https://", fields[2]));
        if fields[0] == "origin-host-with-forwarded-host" {
            assert(W2::RequestHost(request) == "edge.example.test");
        }
        if fields[0] == "fiber-alternate-scheme-headers" {
            assert(W2::RequestProto(request, false) == "https://");
        }
        cases++;
    }
    assert(cases == 10);
}

fn main() {
    verify_gotro_request_headers_parity();
    verify_request_context_host_proto_parity();
    verify_route_param_json_map();
    verify_cookiejar_storage_parity();
    verify_cookiejar_public_suffix_rules();
    verify_net_http_set_cookie_write();
    verify_net_http_byte_range_parity();
    verify_net_http_serve_content_parity();
    verify_net_http_serve_content_error_headers();
    verify_net_http_servemux_patterns();
    verify_net_http_servemux_route_selection();
    verify_net_http_set_path_value_parity();
    verify_net_http_servemux_methods();
    verify_net_http_servemux_conflicts();
    verify_net_http_servemux_redirects();
    verify_net_http_cross_origin_protection();
    verify_net_http_cross_origin_trusted_origin_validation();
    verify_net_http_transfer_encoding_response();
    verify_net_http_identity_response();
    verify_net_http_content_length_zero();
    verify_net_http_disable_content_length();
    verify_net_http_server_request_status();
    var invalid_socks_session = http::session(100);
    let invalid_socks_response, invalid_socks_error = W2HttpClient::DoWithSOCKS5Proxy(
        invalid_socks_session, "GET", "http://127.0.0.1/", "http://127.0.0.1:1", [], "", "",
    );
    assert(invalid_socks_response.status == 0 && invalid_socks_error.call == "SOCKS5 proxy URL");
    let socks_auth_response, socks_auth_error = W2HttpClient::DoWithSOCKS5Proxy(
        invalid_socks_session, "GET", "http://127.0.0.1/", "socks5://user:pass@127.0.0.1:1", [], "", "",
    );
    assert(socks_auth_response.status == 0 && socks_auth_error.call != "SOCKS5 proxy URL");
    let socks_path_response, socks_path_error = W2HttpClient::DoWithSOCKS5Proxy(
        invalid_socks_session, "GET", "http://127.0.0.1/", "socks5://127.0.0.1:1080/path", [], "", "",
    );
    assert(socks_path_response.status == 0 && socks_path_error.call == "SOCKS5 proxy URL");
    http::free(invalid_socks_session);

    let socks5_fixture = L::ReadFile("W2/testdata/net_http_client_socks5.tsv");
    assert(socks5_fixture.len > 0);
    let socks5_lines = S::Split(socks5_fixture, "\n");
    var socks5_cases = 0;
    for line_index in socks5_lines.len {
        let line = socks5_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 11);
        assert((fields[1] == "http" || fields[1] == "https") && fields[3] == "HEAD");
        assert((fields[2] == "127.0.0.1" || fields[2] == "localhost"));
        assert(fields[4] == str("/socks5/", fields[0]));
        assert(fields[5] == "200" && fields[6] == "X-Sentinel");
        assert(starts_with(fields[7], "socks5-"));
        assert((fields[8] == "socks5" || fields[8] == "socks5h"));
        assert((fields[9] == "-" && fields[10] == "-") ||
            (fields[9] == "test%40user" && fields[10] == "p%3Ass"));
        socks5_cases++;
    }
    assert(socks5_cases == 4);

    let proxy_environment_fixture = L::ReadFile("W2/testdata/net_http_proxy_from_environment.tsv");
    assert(proxy_environment_fixture.len > 0);
    let proxy_environment_lines = S::Split(proxy_environment_fixture, "\n");
    var proxy_environment_cases = 0;
    for line_index in proxy_environment_lines.len {
        let line = proxy_environment_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 11);
        let proxy_url, proxy_error = W2HttpClient::ProxyFromEnvironmentValues(
            fields[1],
            if fields[2] == "-" { "" } else { fields[2] },
            if fields[3] == "-" { "" } else { fields[3] },
            if fields[4] == "-" { "" } else { fields[4] },
            if fields[5] == "-" { "" } else { fields[5] },
            if fields[6] == "-" { "" } else { fields[6] },
            if fields[7] == "-" { "" } else { fields[7] },
            if fields[8] == "-" { "" } else { fields[8] },
        );
        let expected_proxy = if fields[9] == "<nil>" { "" } else { fields[9] };
        assert(proxy_url == expected_proxy);
        assert((proxy_error.code != 0) == (fields[10] == "error"));
        proxy_environment_cases++;
    }
    assert(proxy_environment_cases == 29);

    let fixture = L::ReadFile("W2/testdata/request_metadata_parity.txt");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var case_count = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 4);
        let want_first_path = if fields[2] == "-" { "" } else { fields[2] };
        let request_text = str(fields[0], " ", fields[1], " HTTP/1.1\r\nHost: example.test\r\n\r\n");
        let req, status = http::parse(request_text);
        assert(status == 200);
        assert(W2::RequestURL(req) == fields[1]);
        assert(W2::RequestFirstPath(req) == want_first_path);
        assert(W2::RequestIsAjax(req) == (fields[3] == "true"));
        case_count++;
    }
    assert(case_count == 11);

    let binding_fixture = L::ReadFile("W2/testdata/request_binding_parity.tsv");
    assert(binding_fixture.len > 0);
    let binding_lines = S::Split(binding_fixture, "\n");
    var binding_cases = 0;
    for line_index in binding_lines.len {
        let line = binding_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "\t");
        assert(fields.len == 7);
        let cookie_header: u8[>..] = if fields[2] == "-" { "" } else { str("Cookie: sid=", fields[2], "\r\n") };
        let request_text = str(
            "POST ", fields[0], " HTTP/1.1\r\nHost: example.test\r\nContent-Type: application/json\r\n",
            cookie_header, "\r\n",
        );
        let req, status = http::parse(request_text);
        assert(status == 200);
        let body = if fields[1] == "-" { "" } else { fields[1] };
        var input = W2::ParsedRequestInput { .. };
        assert(W2::ParseRequestInput(req, body, input));
        let session_token = W2::RequestSessionToken(req, input, "sid");
        let count, count_ok = W2::RequestInputInt(req, input, "count");
        assert(count_ok && count == S::AsI(fields[4]));
        assert(session_token == fields[3]);

        let profile_field = W2::StructField { Name: "Profile", Type: "Profile", Tags: "json:\"profile\"", .. };
        let display_field = W2::StructField { Name: "Display", Type: "string", Tags: "json:\"display\"", .. };
        let scores_field = W2::StructField { Name: "Scores", Type: "int64", Tags: "json:\"scores\"", IsArray: true, .. };
        let profile = W2::RequestFieldJsonNode(input, profile_field);
        let display, _ = W2::RequestModelString(profile, display_field);
        var scores: i64[>..] = [];
        let scores_ok = W2::RequestModelIntArray(profile, scores_field, scores);
        var want_scores: const u8[:][>..] = [];
        if fields[6] != "-" { want_scores = S::Split(fields[6], ","); }
        if fields[6] == "-" {
            assert(scores.len == 0);
        } else {
            assert(scores_ok && scores.len == want_scores.len);
            for score_index in scores.len { assert(scores[score_index] == S::AsI(want_scores[score_index])); }
        }
        assert(display == fields[5]);
        binding_cases++;
    }
    assert(binding_cases == 3);

    let response_fixture = L::ReadFile("W2/testdata/response_parity.tsv");
    assert(response_fixture.len > 0);
    let response_lines = S::Split(response_fixture, "\n");
    var response_cases = 0;
    for line_index in response_lines.len {
        let line = response_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "\t");
        assert(fields.len == 7);
        let status_code = S::AsI(fields[0]) as! i32;
        var response = W2::ResponseCommon { StatusCode: status_code, .. };
        if fields[1] != "-" { W2::SetRedirect(response, fields[1], status_code); }
        if fields[2] != "-" { response.SessionToken = fields[2]; }
        if fields[3] != "-" { W2::SetSessionMaxAge(response, S::AsI(fields[3])); }
        var response_buf: u8[>..] = [];
        var keep_alive = true;
        var stream = http::Stream { .. };
        var reply = http::Reply { buf: response_buf, common: "", keep_alive: keep_alive, minor: 1, head: false, stream: stream, .. };
        let response_status = W2::BeginResponse(reply, response, W2::CookieConfig {
            Name: "sid", Logout: "LOGOUT", Days: 30, Path: "/", HttpOnly: true, SameSite: "Lax", ..
        });
        http::finish(reply, http::NO_TYPE, "");
        assert(response_status == S::AsI(fields[4]));
        if fields[5] == "-" {
            assert(find(response_buf, "Location:") < 0);
        } else {
            assert(find(response_buf, str("Location: ", fields[5], "\r\n")) >= 0);
        }
        if fields[6] == "-" {
            assert(find(response_buf, "Set-Cookie:") < 0);
        } else {
            let cookie_start = find(response_buf, "Set-Cookie: ");
            assert(cookie_start >= 0);
            let cookie_end = find(response_buf[cookie_start..], "\r\n");
            assert(cookie_end > 0);
            let actual_cookie = response_buf[cookie_start + 12..cookie_start + cookie_end];
            let expected_parts = S::Split(fields[6], "; ");
            for part_index in expected_parts.len { assert(find(actual_cookie, expected_parts[part_index]) >= 0); }
        }
        response_cases++;
    }
    assert(response_cases == 9);

    let redirect_fixture = L::ReadFile("W2/testdata/net_http_redirect_parity.txt");
    assert(redirect_fixture.len > 0);
    let redirect_lines = S::Split(redirect_fixture, "\n");
    var redirect_cases = 0;
    for line_index in redirect_lines.len {
        let line = redirect_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 9);
        let status_code = S::AsI(fields[3]) as! i32;
        let has_content_type = fields[4] == "true";
        let common: u8[>..] = if has_content_type { str("Content-Type: ", fields[5], "\r\n") } else { "" };
        var response_buf: u8[>..] = [];
        var keep_alive = true;
        var stream = http::Stream { .. };
        var reply = http::Reply {
            buf:        response_buf,
            common:     common,
            keep_alive: keep_alive,
            minor:      1,
            head:       fields[0] == "HEAD",
            stream:     stream,
            ..
        };
        let got_status = W2Http::WriteRedirectResponse(
            reply,
            fields[0],
            fields[1],
            fields[2],
            status_code,
            has_content_type,
        );
        assert(got_status == status_code);
        assert(find(response_buf, str("Location: ", fields[6], "\r\n")) >= 0);
        if fields[7] == "-" { assert(find(response_buf, "Content-Type:") < 0); }
        else if fields[7] == "@present-empty" { assert(find(response_buf, "Content-Type: \r\n") >= 0); }
        else { assert(find(response_buf, str("Content-Type: ", fields[7], "\r\n")) >= 0); }
        let header_end = find(response_buf, "\r\n\r\n");
        assert(header_end >= 0);
        let want_body: u8[>..] = if fields[8] == "@empty" { "" } else { S::Replace(fields[8], "@NL@", "\n") };
        if fields[8] != "@skip" && response_buf[header_end + 4..] != want_body {
            print("redirect body mismatch at fixture line ", line_index, ": got ", response_buf[header_end + 4..], ", want ", want_body);
            assert(false);
        }
        redirect_cases++;
    }
    assert(redirect_cases == 35);

    let error_fixture = L::ReadFile("W2/testdata/net_http_error_parity.tsv");
    assert(error_fixture.len > 0);
    let error_lines = S::Split(error_fixture, "\n");
    var error_cases = 0;
    for line_index in error_lines.len {
        let line = error_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 8);
        let status_code = S::AsI(fields[0]) as! i32;
        let message = S::Replace(fields[1], "@NL@", "\n");
        var error_fields: W2Http::HeaderField[>..] = [];
        if fields[2] != "@none@" { error_fields.push(W2Http::HeaderField { Name: "Content-Length", Value: fields[2], HasValue: true }); }
        if fields[3] != "@none@" { error_fields.push(W2Http::HeaderField { Name: "Content-Type", Value: fields[3], HasValue: true }); }
        if fields[4] != "@none@" { error_fields.push(W2Http::HeaderField { Name: "X-Content-Type-Options", Value: fields[4], HasValue: true }); }
        if fields[5] != "@none@" { error_fields.push(W2Http::HeaderField { Name: "Other", Value: fields[5], HasValue: true }); }
        if fields[6] != "@none@" { error_fields.push(W2Http::HeaderField { Name: "Content-Encoding", Value: fields[6], HasValue: true }); }
        var response_buf: u8[>..] = [];
        var keep_alive = true;
        var stream = http::Stream { .. };
        var reply = http::Reply { buf: response_buf, common: "", keep_alive: keep_alive, minor: 1, head: fields[7] == "HEAD", stream: stream, .. };
        assert(W2Http::WriteErrorResponse(reply, error_fields, message, status_code) == status_code);
        assert(stream.status == status_code);
        assert(find(response_buf, "Content-Type: text/plain; charset=utf-8\r\n") >= 0);
        assert(find(response_buf, "X-Content-Type-Options: nosniff\r\n") >= 0);
        if fields[3] != "@none@" { assert(find(response_buf, str("Content-Type: ", fields[3], "\r\n")) < 0); }
        if fields[4] != "@none@" { assert(find(response_buf, str("X-Content-Type-Options: ", fields[4], "\r\n")) < 0); }
        if fields[5] == "@none@" { assert(find(response_buf, "Other:") < 0); }
        else { assert(find(response_buf, str("Other: ", fields[5], "\r\n")) >= 0); }
        if fields[6] == "@none@" { assert(find(response_buf, "Content-Encoding:") < 0); }
        else { assert(find(response_buf, str("Content-Encoding: ", fields[6], "\r\n")) >= 0); }
        let header_end = find(response_buf, "\r\n\r\n");
        assert(header_end >= 0);
        let expected_body = str(message, "\n");
        let suppress_body = fields[7] == "HEAD" || status_code < 200 || status_code == 204 || status_code == 304;
        let expected_wire_body: const u8[:] = if suppress_body { "" } else { expected_body };
        assert(response_buf[header_end + 4..] == expected_wire_body);
        if status_code == 204 {
            assert(find(response_buf, "Content-Length:") < 0);
        } else {
            var expected_length: u8[>..] = [];
            format(expected_length, expected_body.len);
            assert(find(response_buf, str("Content-Length: ", expected_length, "\r\n")) >= 0);
        }
        error_cases++;
    }
    assert(error_cases == 6);

    let version_fixture = L::ReadFile("W2/testdata/net_http_parse_http_version.tsv");
    assert(version_fixture.len > 0);
    let version_lines = S::Split(version_fixture, "\n");
    var version_cases = 0;
    for line_index in version_lines.len {
        let line = version_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 4);
        let want_major = S::AsI(fields[1]);
        let want_minor = S::AsI(fields[2]);
        let want_ok = fields[3] == "true";
        let got_major, got_minor, got_ok = W2Http::ParseHTTPVersion(fields[0]);
        if got_major != want_major || got_minor != want_minor || got_ok != want_ok {
            print("ParseHTTPVersion mismatch at fixture line ", line_index, ": got (", got_major, ", ", got_minor, ", ", got_ok, "), want (", want_major, ", ", want_minor, ", ", want_ok, ")");
            assert(false);
        }
        version_cases++;
    }
    assert(version_cases == 17);

    let sniff_fixture = L::ReadFile("W2/testdata/net_http_detect_content_type.tsv");
    assert(sniff_fixture.len > 0);
    let sniff_lines = S::Split(sniff_fixture, "\n");
    var sniff_cases = 0;
    for line_index in sniff_lines.len {
        let line = sniff_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 2);
        let data = net_http_decode_sniff_bytes(fields[0]);
        let got = W2Http::DetectContentType(data);
        if got != fields[1] {
            print("DetectContentType mismatch at fixture line ", line_index, ": got ", got, ", want ", fields[1]);
            assert(false);
        }
        sniff_cases++;
    }
    assert(sniff_cases == 50);
    var sniff_limit_data: u8[>..] = [];
    var sniff_limit_index = 0;
    while sniff_limit_index < 512 {
        sniff_limit_data.push('A');
        sniff_limit_index++;
    }
    sniff_limit_data.append("\x89PNG\r\n\x1a\n");
    assert(W2Http::DetectContentType(sniff_limit_data) == "text/plain; charset=utf-8");

    var response_sniff_cases = 0;
    for line_index in sniff_lines.len {
        let line = sniff_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        let data = net_http_decode_sniff_bytes(fields[0]);
        var response_buf: u8[>..] = [];
        var keep_alive = true;
        var stream = http::Stream { .. };
        var reply = http::Reply {
            buf:        response_buf,
            common:     "",
            keep_alive: keep_alive,
            minor:      1,
            head:       false,
            stream:     stream,
            ..
        };
        http::start(reply, 200);
        W2Http::FinishResponse(reply, data, false);
        let header_end = find(response_buf, "\r\n\r\n");
        assert(header_end >= 0);
        let want_content_type: const u8[:] = if data.len == 0 { "" } else { fields[1] };
        if want_content_type.len == 0 {
            assert(find(response_buf[..header_end], "\r\nContent-Type:") < 0);
        } else {
            assert(find(response_buf[..header_end], str("\r\nContent-Type: ", want_content_type, "\r\n")) >= 0);
        }
        assert(response_buf[header_end + 4..] == data);
        response_sniff_cases++;
    }
    assert(response_sniff_cases == 50);

    var response_limit_buf: u8[>..] = [];
    var response_limit_keep_alive = true;
    var response_limit_stream = http::Stream { .. };
    var response_limit_reply = http::Reply {
        buf:        response_limit_buf,
        common:     "",
        keep_alive: response_limit_keep_alive,
        minor:      1,
        head:       false,
        stream:     response_limit_stream,
        ..
    };
    http::start(response_limit_reply, 200);
    W2Http::FinishResponse(response_limit_reply, sniff_limit_data, false);
    assert(find(response_limit_buf, "\r\nContent-Type: text/plain; charset=utf-8\r\n") >= 0);
    let response_limit_header_end = find(response_limit_buf, "\r\n\r\n");
    assert(response_limit_header_end >= 0);
    assert(response_limit_buf[response_limit_header_end + 4..] == sniff_limit_data);

    var bodyless_status_index = 0;
    while bodyless_status_index < 2 {
        let status = (if bodyless_status_index == 0 { 204 } else { 304 }) as! i32;
        var bodyless_buf: u8[>..] = [];
        var bodyless_keep_alive = true;
        var bodyless_stream = http::Stream { .. };
        var bodyless_reply = http::Reply {
            buf:        bodyless_buf,
            common:     "",
            keep_alive: bodyless_keep_alive,
            minor:      1,
            head:       false,
            stream:     bodyless_stream,
            ..
        };
        W2Http::StartResponse(bodyless_reply, status);
        W2Http::FinishResponse(bodyless_reply, "<html><body>suppressed</body></html>", false);
        assert(find(bodyless_buf, "\r\nContent-Type:") < 0);
        assert(find(bodyless_buf, "\r\nContent-Length:") < 0);
        let bodyless_header_end = find(bodyless_buf, "\r\n\r\n");
        assert(bodyless_header_end >= 0 && bodyless_buf[bodyless_header_end + 4..].len == 0);
        bodyless_status_index++;
    }

    var explicit_type_204_buf: u8[>..] = [];
    var explicit_type_204_keep_alive = true;
    var explicit_type_204_stream = http::Stream { .. };
    var explicit_type_204_reply = http::Reply {
        buf:        explicit_type_204_buf,
        common:     "",
        keep_alive: explicit_type_204_keep_alive,
        minor:      1,
        head:       false,
        stream:     explicit_type_204_stream,
        ..
    };
    W2Http::StartResponse(explicit_type_204_reply, 204);
    W2Http::WriteResponseHeader(explicit_type_204_reply, "Content-Type", "foo/bar");
    W2Http::FinishResponse(explicit_type_204_reply, "body", true);
    assert(find(explicit_type_204_buf, "\r\nContent-Type: foo/bar\r\n") >= 0);
    assert(find(explicit_type_204_buf, "\r\nContent-Length:") < 0);
    let explicit_type_204_header_end = find(explicit_type_204_buf, "\r\n\r\n");
    assert(explicit_type_204_header_end >= 0 && explicit_type_204_buf[explicit_type_204_header_end + 4..].len == 0);

    var empty_type_buf: u8[>..] = [];
    var empty_type_keep_alive = true;
    var empty_type_stream = http::Stream { .. };
    var empty_type_reply = http::Reply {
        buf:        empty_type_buf,
        common:     "",
        keep_alive: empty_type_keep_alive,
        minor:      1,
        head:       false,
        stream:     empty_type_stream,
        ..
    };
    http::start(empty_type_reply, 200);
    assert(http::field(empty_type_reply, "Content-Type", ""));
    let explicit_empty_type_body = "<html><body>explicit empty</body></html>";
    W2Http::FinishResponse(empty_type_reply, explicit_empty_type_body, true);
    assert(find(empty_type_buf, "\r\nContent-Type: \r\n") >= 0);
    let empty_type_header_end = find(empty_type_buf, "\r\n\r\n");
    assert(empty_type_header_end >= 0);
    assert(empty_type_buf[empty_type_header_end + 4..] == explicit_empty_type_body);

    let encoding_fixture = L::ReadFile("W2/testdata/net_http_content_encoding_sniff.tsv");
    assert(encoding_fixture.len > 0);
    let encoding_lines = S::Split(encoding_fixture, "\n");
    var encoding_cases = 0;
    for line_index in encoding_lines.len {
        let line = encoding_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 4);
        let data = net_http_decode_sniff_bytes(fields[2]);
        let content_encoding: const u8[:] = if fields[1] == "@none@" || fields[1] == "@empty@" { "" } else { fields[1] };
        var response_buf: u8[>..] = [];
        var keep_alive = true;
        var stream = http::Stream { .. };
        var reply = http::Reply {
            buf:        response_buf,
            common:     "",
            keep_alive: keep_alive,
            minor:      1,
            head:       false,
            stream:     stream,
            ..
        };
        http::start(reply, 200);
        if fields[1] != "@none@" { W2Http::WriteResponseHeader(reply, "Content-Encoding", content_encoding); }
        W2Http::FinishResponse(reply, data, false);
        let header_end = find(response_buf, "\r\n\r\n");
        assert(header_end >= 0);
        if fields[1] == "@none@" { assert(find(response_buf[..header_end], "\r\nContent-Encoding:") < 0); }
        else { assert(find(response_buf[..header_end], str("\r\nContent-Encoding: ", content_encoding, "\r\n")) >= 0); }
        if fields[3] == "@none@" { assert(find(response_buf[..header_end], "\r\nContent-Type:") < 0); }
        else { assert(find(response_buf[..header_end], str("\r\nContent-Type: ", fields[3], "\r\n")) >= 0); }
        assert(response_buf[header_end + 4..] == data);
        encoding_cases++;
    }
    assert(encoding_cases == 5);

    let content_boundary_fixture = L::ReadFile("W2/testdata/net_http_content_type_boundaries.tsv");
    assert(content_boundary_fixture.len > 0);
    let content_boundary_lines = S::Split(content_boundary_fixture, "\n");
    var content_boundary_cases = 0;
    for line_index in content_boundary_lines.len {
        let line = content_boundary_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 8);
        let prefix_byte: u8 = if fields[1] == "space" { ' ' } else { 'A' };
        let prefix_count = S::AsI(fields[2]);
        var data: u8[>..] = [];
        var prefix_index = 0;
        while prefix_index < prefix_count {
            data.push(prefix_byte);
            prefix_index++;
        }
        data.append(net_http_decode_sniff_bytes(fields[3]));
        let suffix_byte: u8 = if fields[4] == "space" { ' ' } else { 'A' };
        let suffix_count = S::AsI(fields[5]);
        var suffix_index = 0;
        while suffix_index < suffix_count {
            data.push(suffix_byte);
            suffix_index++;
        }
        assert(W2Http::DetectContentType(data) == fields[6]);

        var response_buf: u8[>..] = [];
        var keep_alive = true;
        var stream = http::Stream { .. };
        var reply = http::Reply {
            buf:        response_buf,
            common:     "",
            keep_alive: keep_alive,
            minor:      1,
            head:       false,
            stream:     stream,
            ..
        };
        http::start(reply, 200);
        W2Http::FinishResponse(reply, data, false);
        let header_end = find(response_buf, "\r\n\r\n");
        assert(header_end >= 0);
        if fields[7] == "@none@" {
            assert(find(response_buf[..header_end], "\r\nContent-Type:") < 0);
        } else {
            assert(find(response_buf[..header_end], str("\r\nContent-Type: ", fields[7], "\r\n")) >= 0);
        }
        assert(response_buf[header_end + 4..] == data);
        content_boundary_cases++;
    }
    assert(content_boundary_cases == 13);

    let status_fixture = L::ReadFile("W2/testdata/net_http_response_status_parity.tsv");
    assert(status_fixture.len > 0);
    let status_lines = S::Split(status_fixture, "\n");
    var response_status_cases = 0;
    for line_index in status_lines.len {
        let line = status_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 3);
        let status_code = S::AsI(fields[0]) as! i32;
        let minor = S::AsI(fields[2]) as! i32;
        var response = W2::ResponseCommon { StatusCode: status_code, .. };
        var response_buf: u8[>..] = [];
        var keep_alive = true;
        var stream = http::Stream { .. };
        var reply = http::Reply {
            buf:        response_buf,
            common:     "",
            keep_alive: keep_alive,
            minor:      minor,
            head:       false,
            stream:     stream,
            ..
        };
        let response_status = W2::BeginResponse(reply, response, W2::CookieConfig { Name: "sid", .. });
        http::finish(reply, http::NO_TYPE, "body");
        assert(response_status == status_code);

        let reason: u8[>..] = if fields[1] == "-" { str("status code ", fields[0]) } else { str(fields[1]) };
        let expected_line = str("HTTP/1.", fields[2], " ", fields[0], " ", reason, "\r\n");
        if response_buf.len < expected_line.len || response_buf[..expected_line.len] != expected_line {
            print("response status mismatch for code ", fields[0], ": got ", response_buf, ", want ", expected_line);
            assert(false);
        }
        if status_code < 200 || status_code == 204 || status_code == 304 {
            assert(find(response_buf, "Content-Length:") < 0);
            assert(find(response_buf, "\r\n\r\nbody") < 0);
        } else {
            assert(find(response_buf, "Content-Length: 4\r\n") >= 0);
            assert(find(response_buf, "\r\n\r\nbody") >= 0);
        }
        response_status_cases++;
    }
    assert(response_status_cases == 65);

    let response_write_fixture = L::ReadFile("W2/testdata/net_http_response_write.tsv");
    assert(response_write_fixture.len > 0);
    let response_write_lines = S::Split(response_write_fixture, "\n");
    var response_write_cases = 0;
    for line_index in response_write_lines.len {
        let line = response_write_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 7);
        let status = S::AsI(fields[1]) as! i32;
        let minor = S::AsI(fields[2]) as! i32;
        let method = fields[3];
        let body: u8[>..] = if fields[5] == "@empty" { "" } else { fields[5] };
        var response_buf: u8[>..] = [];
        var keep_alive = true;
        var stream = http::Stream { .. };
        var reply = http::Reply {
            buf:        response_buf,
            common:     "",
            keep_alive: keep_alive,
            minor:      minor,
            head:       method == "HEAD",
            stream:     stream,
            ..
        };
        W2Http::StartResponse(reply, status);
        http::finish(reply, http::NO_TYPE, body);
        let expected = S::Replace(fields[6], "\\r\\n", "\r\n");
        if response_buf != expected {
            print("net/http Response.Write mismatch for ", fields[0], ": got ", response_buf, ", want ", expected);
        }
        assert(response_buf == expected);
        response_write_cases++;
    }
    assert(response_write_cases == 5);

    let close_header_fixture = L::ReadFile("W2/testdata/net_http_response_close_header.tsv");
    assert(close_header_fixture.len > 0);
    let close_header_lines = S::Split(close_header_fixture, "\n");
    var close_header_cases = 0;
    for line_index in close_header_lines.len {
        let line = close_header_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 7);
        let status_code = S::AsI(fields[1]) as! i32;
        let minor = S::AsI(fields[2]) as! i32;
        let keep_alive = fields[3] == "true";
        let common: u8[>..] = if fields[4] == "-" { [] } else { S::Replace(fields[4], "\\r\\n", "\r\n") };
        let body:   u8[>..] = if fields[5] == "@empty" { [] } else { fields[5] };
        var response = W2::ResponseCommon { StatusCode: status_code, .. };
        var response_buf: u8[>..] = [];
        var stream = http::Stream { .. };
        var reply = http::Reply {
            buf:        response_buf,
            common:     common,
            keep_alive: keep_alive,
            minor:      minor,
            head:       false,
            stream:     stream,
            ..
        };
        W2::BeginResponse(reply, response, W2::CookieConfig { Name: "sid", .. });
        http::finish(reply, http::NO_TYPE, body);
        let connection_close = "Connection: close\r\n";
        let first_connection_close = find(response_buf, connection_close);
        assert(first_connection_close >= 0);
        assert(find(response_buf[first_connection_close + connection_close.len..], connection_close) < 0);
        close_header_cases++;
    }
    assert(close_header_cases == 1);

    let head_fixture = L::ReadFile("W2/testdata/net_http_response_head_parity.tsv");
    assert(head_fixture.len > 0);
    let head_lines = S::Split(head_fixture, "\n");
    var head_cases = 0;
    for line_index in head_lines.len {
        let line = head_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 4);
        let status_code = S::AsI(fields[0]) as! i32;
        let expected_length = S::AsI(fields[3]);
        assert(fields[2].len == expected_length);
        var response = W2::ResponseCommon { StatusCode: status_code, .. };
        var response_buf: u8[>..] = [];
        var keep_alive = true;
        var stream = http::Stream { .. };
        var reply = http::Reply { buf: response_buf, common: "", keep_alive: keep_alive, minor: 1, head: true, stream: stream, .. };
        let response_status = W2::BeginResponse(reply, response, W2::CookieConfig { Name: "sid", .. });
        assert(http::field(reply, "Content-Type", fields[1]));
        http::finish(reply, http::NO_TYPE, fields[2]);
        assert(response_status == status_code);
        assert(find(response_buf, str("Content-Type: ", fields[1], "\r\n")) >= 0);
        assert(find(response_buf, str("Content-Length: ", fields[3], "\r\n")) >= 0);
        let header_end = find(response_buf, "\r\n\r\n");
        assert(header_end >= 0);
        assert(response_buf.len == header_end + 4);
        head_cases++;
    }
    assert(head_cases == 1);

    let response_header_fixture = L::ReadFile("W2/testdata/net_http_response_header_parity.tsv");
    assert(response_header_fixture.len > 0);
    let response_header_lines = S::Split(response_header_fixture, "\n");
    var response_header_cases = 0;
    for line_index in response_header_lines.len {
        let line = response_header_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 3);
        let redirect:   u8[>..] = if fields[0] == "-" { "" } else { S::Replace(S::Replace(fields[0], "\\r", "\r"), "\\n", "\n") };
        let request_id: u8[>..] = if fields[1] == "-" { "" } else { S::Replace(S::Replace(S::Replace(fields[1], "\\r", "\r"), "\\n", "\n"), "\\t", "\t") };
        var response = W2::ResponseCommon { StatusCode: 302, .. };
        if fields[0] != "-" { W2::SetRedirect(response, redirect, 302); }
        if fields[1] != "-" { W2::SetRequestId(response, request_id); }
        var response_buf: u8[>..] = [];
        var keep_alive = true;
        var stream = http::Stream { .. };
        var reply = http::Reply { buf: response_buf, common: "", keep_alive: keep_alive, minor: 1, head: false, stream: stream, .. };
        let response_status = W2::BeginResponse(reply, response, W2::CookieConfig { Name: "sid", .. });
        http::finish(reply, http::NO_TYPE, "");
        assert(response_status == 302);
        let expected_headers = S::Replace(S::Replace(fields[2], "\\r", "\r"), "\\n", "\n");
        if find(response_buf, expected_headers) < 0 {
            print("response header mismatch at fixture line ", line_index, ": got ", response_buf, ", want ", expected_headers);
            assert(false);
        }
        assert(find(response_buf, "\r\nInjected: yes\r\n") < 0);
        response_header_cases++;
    }
    assert(response_header_cases == 8);

    let header_write_fixture = L::ReadFile("W2/testdata/net_http_header_write_parity.tsv");
    let header_write_fields_fixture = L::ReadFile("W2/testdata/net_http_header_write_fields.tsv");
    assert(header_write_fixture.len > 0 && header_write_fields_fixture.len > 0);
    let header_write_lines = S::Split(header_write_fixture, "\n");
    let header_write_fields_lines = S::Split(header_write_fields_fixture, "\n");
    var header_write_cases = 0;
    for line_index in header_write_lines.len {
        let line = header_write_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 3);
        var header_texts = A::NewStringList();
        var name_indices:  i64[>..]  = [];
        var value_indices: i64[>..]  = [];
        var value_present: bool[>..] = [];
        for field_line_index in header_write_fields_lines.len {
            let field_line = header_write_fields_lines[field_line_index];
            if field_line.len == 0 || field_line[0] == '#' { continue; }
            let field_parts = S::Split(field_line, "|");
            assert(field_parts.len == 3);
            if field_parts[0] != fields[0] { continue; }
            let name = S::Replace(S::Replace(field_parts[1], "\\r", "\r"), "\\n", "\n");
            let value: u8[>..] = if field_parts[2] == "@empty" || field_parts[2] == "@nil-values" || field_parts[2] == "@empty-list" { "" }
                else { S::Replace(S::Replace(field_parts[2], "\\r", "\r"), "\\n", "\n") };
            name_indices.push(A::StringListLen(header_texts));
            A::StringListPush(header_texts, name);
            value_indices.push(A::StringListLen(header_texts));
            A::StringListPush(header_texts, value);
            value_present.push(field_parts[2] != "@nil-values" && field_parts[2] != "@empty-list");
        }
        var header_fields: W2Http::HeaderField[>..] = [];
        for field_index in name_indices.len {
            header_fields.push(W2Http::HeaderField {
                Name:     A::StringListAt(header_texts, name_indices[field_index]),
                Value:    A::StringListAt(header_texts, value_indices[field_index]),
                HasValue: value_present[field_index],
            });
        }
        var excluded = A::NewStringList();
        if fields[1] != "-" {
            let excluded_names = S::Split(fields[1], ",");
            for exclude_index in excluded_names.len { A::StringListPush(excluded, excluded_names[exclude_index]); }
        }
        var response_buf: u8[>..] = [];
        var keep_alive = true;
        var stream = http::Stream { .. };
        var reply = http::Reply { buf: response_buf, common: "", keep_alive: keep_alive, minor: 1, head: false, stream: stream, .. };
        W2Http::WriteResponseHeaderSubset(reply, header_fields, excluded);
        let expected: u8[>..] = if fields[2] == "@empty" { "" }
            else { S::Replace(S::Replace(fields[2], "\\r", "\r"), "\\n", "\n") };
        if response_buf != expected {
            print("Header.WriteSubset mismatch for ", fields[0], ": got ", response_buf, ", want ", expected);
        }
        assert(response_buf == expected);
        header_write_cases++;
    }
    assert(header_write_cases == 8);

    let cookie_fixture = L::ReadFile("W2/testdata/response_cookie_parity.tsv");
    assert(cookie_fixture.len > 0);
    let cookie_lines = S::Split(cookie_fixture, "\n");
    var response_cookie_cases = 0;
    for line_index in cookie_lines.len {
        let line = cookie_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "\t");
        assert(fields.len == 12);
        let cookie_value = decode_w2_cookie_fixture_escapes(fields[0]);
        let cookie_path = decode_w2_cookie_fixture_escapes(fields[3]);
        let cookie_domain = if fields[8] == "-" { "" } else { fields[8] };
        let cookie_expires = if fields[9] == "-" { "" } else { fields[9] };
        var response = W2::ResponseCommon { StatusCode: 200, .. };
        response.SessionToken = cookie_value;
        if fields[1] != "-" { W2::SetSessionMaxAge(response, S::AsI(fields[1])); }
        var response_buf: u8[>..] = [];
        var keep_alive = true;
        var stream = http::Stream { .. };
        var reply = http::Reply { buf: response_buf, common: "", keep_alive: keep_alive, minor: 1, head: false, stream: stream, .. };
        let status_code = W2::BeginResponse(reply, response, W2::CookieConfig {
            Name:        fields[7],
            Logout:      "LOGOUT",
            Days:        S::AsI(fields[2]),
            Path:        cookie_path,
            Domain:      cookie_domain,
            Expires:     cookie_expires,
            Secure:      fields[4] == "true",
            HttpOnly:    fields[5] == "true",
            SameSite:    if fields[6] == "-" { "" } else { fields[6] },
            Partitioned: fields[10] == "true",
            ..
        });
        http::finish(reply, http::NO_TYPE, "");
        assert(status_code == 200);
        let cookie_start = find(response_buf, "Set-Cookie: ");
        if fields[11] == "-" {
            assert(cookie_start < 0);
        } else {
            if cookie_start < 0 { print("response cookie missing for value ", fields[0], ", path ", fields[3], ": ", response_buf); }
            assert(cookie_start >= 0);
            let cookie_end = find(response_buf[cookie_start..], "\r\n");
            assert(cookie_end > 0);
            let actual_cookie = response_buf[cookie_start + 12..cookie_start + cookie_end];
            if actual_cookie != fields[11] {
                print("response cookie mismatch for value ", fields[0], ": got ", actual_cookie, ", want ", fields[11]);
            }
            assert(actual_cookie == fields[11]);
        }
        response_cookie_cases++;
    }
    assert(response_cookie_cases == 32);

    let trace_fixture = L::ReadFile("W2/testdata/trace_parity.tsv");
    assert(trace_fixture.len > 0);
    let trace_lines = S::Split(trace_fixture, "\n");
    var trace_cases = 0;
    for line_index in trace_lines.len {
        let line = trace_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "\t");
        assert(fields.len == 5);
        var traced = W2::ResponseCommon { .. };
        if fields[0] == "action" {
            W2::AddTrace(traced, fields[1]);
        } else if fields[0] == "change" {
            W2::AddDbChange(traced, fields[1], fields[2], fields[3]);
        } else {
            assert(false);
        }
        assert(W2::Traces(traced) == fields[4]);
        trace_cases++;
    }
    assert(trace_cases == 2);

    let net_http_fixture = L::ReadFile("W2/testdata/net_http_request_parity.txt");
    assert(net_http_fixture.len > 0);
    let net_http_lines = S::Split(net_http_fixture, "\n");
    var net_http_cases = 0;
    for line_index in net_http_lines.len {
        let line = net_http_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 9);

        let content_type: u8[>..] = if fields[2] == "-" { "" } else { str("Content-Type: ", fields[2], "\r\n") };
        let request_text = str(
            fields[0], " ", fields[1], " HTTP/1.1\r\nHost: example.test\r\n",
            "X-Repeat: first\r\nx-repeat: second\r\n",
            "X-Comma: first, second\r\nx-comma: third\r\nX-Empty:\r\n", content_type, "\r\n",
        );
        let req, status = W2HttpServer::ParseRequest(request_text);
        if status != 200 {
            print("net/http fixture request parse failed at line ", line_index, " with status ", status);
            assert(false);
        }
        let body: u8[>..] = if fields[3] == "-" { "" } else { S::Replace(fields[3], "\\r\\n", "\r\n") };
        let query_values = W2Http::RequestQueryValues(req, fields[4]);
        let expected_query_values = net_http_expected_values(fields[5]);
        assert(A::StringListLen(query_values) == A::StringListLen(expected_query_values));
        for value_index in A::StringListLen(query_values) {
            assert(A::StringListAt(query_values, value_index) == A::StringListAt(expected_query_values, value_index));
        }

        let url_query_values = W2::RequestURLQueryValues(req, fields[4]);
        assert(A::StringListLen(url_query_values) == A::StringListLen(expected_query_values));
        for value_index in A::StringListLen(url_query_values) {
            assert(A::StringListAt(url_query_values, value_index) == A::StringListAt(expected_query_values, value_index));
        }
        let expected_url_query_value = if A::StringListLen(expected_query_values) == 0 { "" } else { A::StringListAt(expected_query_values, 0) };
        assert(W2::RequestURLQueryValue(req, fields[4]) == expected_url_query_value);

        let header_values = W2Http::RequestHeaderValues(req, "x-repeat");
        let expected_header_values = net_http_expected_values(fields[8]);
        assert(A::StringListLen(header_values) == A::StringListLen(expected_header_values));
        for value_index in A::StringListLen(header_values) {
            assert(A::StringListAt(header_values, value_index) == A::StringListAt(expected_header_values, value_index));
        }
        let comma_values = W2Http::RequestHeaderValues(req, "x-comma");
        assert(A::StringListLen(comma_values) == 2);
        assert(A::StringListAt(comma_values, 0) == "first, second");
        assert(A::StringListAt(comma_values, 1) == "third");
        let empty_header_values = W2Http::RequestHeaderValues(req, "x-empty");
        assert(A::StringListLen(empty_header_values) == 1);
        assert(A::StringListAt(empty_header_values, 0) == "");

        let form_value, form_found = W2Http::RequestFormValue(req, body, fields[4]);
        let expected_form_found = fields[6] != "-";
        let expected_form_value = if fields[6] == "@empty" || fields[6] == "-" { "" } else { fields[6] };
        if form_found != expected_form_found || form_value != expected_form_value {
            print("FormValue mismatch: ", fields[0], " ", fields[1], " got=", form_value, " present=", form_found);
            assert(false);
        }

        let post_form_value, post_form_found = W2Http::RequestPostFormValue(req, body, fields[4]);
        let expected_post_form_found = fields[7] != "-";
        let expected_post_form_value = if fields[7] == "@empty" || fields[7] == "-" { "" } else { fields[7] };
        assert(post_form_found == expected_post_form_found && post_form_value == expected_post_form_value);
        net_http_cases++;
    }
    assert(net_http_cases == 50);

    let request_fields_fixture = L::ReadFile("W2/testdata/net_http_request_fields_parity.tsv");
    assert(request_fields_fixture.len > 0);
    let request_fields_lines = S::Split(request_fields_fixture, "\n");
    var request_fields_cases = 0;
    for line_index in request_fields_lines.len {
        let line = request_fields_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 6);
        let raw_request = S::Replace(fields[0], "\\r\\n", "\r\n");
        let req, status = http::parse(raw_request);
        if status != 200 {
            print("net/http request-fields parse failed at fixture line ", line_index, " with status ", status);
            assert(false);
        }
        let expected_host = if fields[3] == "-" { "" } else { fields[3] };
        let expected_user_agent = if fields[4] == "-" { "" } else { fields[4] };
        let expected_referer = if fields[5] == "-" { "" } else { fields[5] };
        assert(req.method == fields[1]);
        assert(W2::RequestURL(req) == fields[2]);
        assert(W2::RequestHost(req) == expected_host);
        assert(W2::RequestUserAgent(req) == expected_user_agent);
        assert(W2::RequestReferer(req) == expected_referer);
        let referer, has_referer = W2::RequestHeader(req, "Referer");
        assert((has_referer && referer == expected_referer) || (!has_referer && expected_referer.len == 0));
        request_fields_cases++;
    }
    assert(request_fields_cases == 11);

    let readrequest_fields_fixture = L::ReadFile("W2/testdata/net_http_readrequest_fields_parity.tsv");
    assert(readrequest_fields_fixture.len > 0);
    let readrequest_fields_lines = S::Split(readrequest_fields_fixture, "\n");
    var readrequest_fields_cases = 0;
    for line_index in readrequest_fields_lines.len {
        let line = readrequest_fields_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 21);
        let raw_request = S::Replace(fields[1], "\\r\\n", "\r\n");
        let req, status = http::parse(raw_request);
        if status != 200 {
            print("net/http ReadRequest-fields parse failed for ", fields[0], " with status ", status);
            assert(false);
        }
        assert(req.method == fields[2]);
        assert(W2::RequestURL(req) == fields[3]);
        assert(W2::RequestHost(req) == fields[4]);
        assert(req.minor == S::AsI(fields[10]));
        assert(req.body == S::AsI(fields[11]));
        assert(req.chunked == (fields[12] == "true"));
        assert(req.keep_alive == (fields[13] == "true"));
        assert(req.expect == (fields[14] == "true"));
        assert(req.len == raw_request.len);
        let request_line_end = find(raw_request, "\r\n");
        let header_end = find(raw_request, "\r\n\r\n");
        assert(request_line_end >= 0 && header_end >= 0);
        assert(req.fields == raw_request[request_line_end + 2..header_end + 2]);
        let expected_expect = if fields[15] == "-" { "" } else { fields[15] };
        let expect_header, has_expect_header = W2::RequestHeader(req, "Expect");
        assert((has_expect_header && expect_header == expected_expect) || (!has_expect_header && expected_expect.len == 0));

        var wire_body: u8[>..] = [];
        if fields[16] != "-" {
            wire_body = S::Replace(S::Replace(fields[16], "\\r\\n", "\r\n"), "@LF", "\n");
        }
        var expected_body: u8[>..] = [];
        if fields[17] != "-" { expected_body = S::Replace(fields[17], "@LF", "\n"); }
        var expected_unread: u8[>..] = [];
        if fields[20] != "-" { expected_unread = fields[20]; }
        if req.chunked {
            var body_reader:   http::BodyReader = http::BodyReader.ChunkSize;
            var body_bytes:    u8[>..]          = [];
            var trailer_bytes: u8[>..]          = [];
            var consumed = 0;
            while body_reader != http::BodyReader.None {
                let data_start, data_end, body_status = http::read_body(wire_body[consumed..], body_reader);
                assert(body_status == 200);
                if body_reader == http::BodyReader.None {
                    trailer_bytes.append(wire_body[consumed + data_start..consumed + data_end]);
                } else {
                    body_bytes.append(wire_body[consumed + data_start..consumed + data_end]);
                }
                consumed += data_end;
            }
            assert(consumed == wire_body.len && body_bytes == expected_body && expected_unread.len == 0);
            assert(trailer_bytes.len >= 2 && trailer_bytes[trailer_bytes.len - 2..] == "\r\n");
            let trailer_fields = trailer_bytes[..trailer_bytes.len - 2];
            let expected_trailer_name = fields[18];
            if expected_trailer_name == "-" {
                assert(trailer_fields.len == 0);
            } else {
                let trailer_value, has_trailer = http::field_in(trailer_fields, expected_trailer_name);
                assert(has_trailer && trailer_value == fields[19]);
            }
        } else if req.body > 0 {
            var body_reader: http::BodyReader = http::BodyReader.Length { left: req.body };
            let data_start, data_end, body_status = http::read_body(wire_body, body_reader);
            assert(body_status == 200 && body_reader == http::BodyReader.None);
            assert(wire_body[data_start..data_end] == expected_body);
            assert(wire_body[data_end..] == expected_unread);
        } else {
            assert(wire_body.len == 0 && expected_body.len == 0 && fields[18] == "-" && expected_unread.len == 0);
        }
        readrequest_fields_cases++;
    }
    assert(readrequest_fields_cases == 10);

    let proto_major_fixture = L::ReadFile("W2/testdata/net_http_request_proto_major.tsv");
    assert(proto_major_fixture.len > 0);
    let proto_major_lines = S::Split(proto_major_fixture, "\n");
    var proto_major_cases = 0;
    for line_index in proto_major_lines.len {
        let line = proto_major_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 5);
        let raw_request = S::Replace(fields[1], "\\r\\n", "\r\n");
        let req, status = W2HttpServer::ParseRequest(raw_request);
        if status != 200 {
            print("Request ProtoMajor fixture parse failed for ", fields[0], " with status ", status);
            assert(false);
        }
        assert(req.method == fields[2]);
        assert(W2HttpServer::RequestProtoMajor(raw_request) == S::AsI(fields[3]));
        assert(W2HttpServer::RequestProtoMinor(raw_request) == S::AsI(fields[4]));
        assert(req.minor == S::AsI(fields[4]));
        let proto_major = S::AsI(fields[3]);
        let proto_minor = S::AsI(fields[4]);
        assert(W2HttpServer::RequestProtoAtLeast(raw_request, 1, 0) ==
            (proto_major > 1 || (proto_major == 1 && proto_minor >= 0)));
        assert(W2HttpServer::RequestProtoAtLeast(raw_request, 1, 1) ==
            (proto_major > 1 || (proto_major == 1 && proto_minor >= 1)));
        assert(W2HttpServer::RequestProtoAtLeast(raw_request, 1, 2) ==
            (proto_major > 1 || (proto_major == 1 && proto_minor >= 2)));
        assert(W2HttpServer::RequestProtoAtLeast(raw_request, 2, 0) ==
            (proto_major > 2 || (proto_major == 2 && proto_minor >= 0)));
        assert(W2HttpServer::RequestProtoAtLeast(raw_request, 2, 1) ==
            (proto_major > 2 || (proto_major == 2 && proto_minor >= 1)));
        proto_major_cases++;
    }
    assert(proto_major_cases == 4);

    let url_parts_fixture = L::ReadFile("W2/testdata/net_http_request_url_parts.tsv");
    assert(url_parts_fixture.len > 0);
    let url_parts_lines = S::Split(url_parts_fixture, "\n");
    var url_parts_cases = 0;
    for line_index in url_parts_lines.len {
        let line = url_parts_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 5);
        let raw_request = str(fields[1], " ", fields[2], " HTTP/1.1\r\nHost: example.com\r\n\r\n");
        let req, status = W2HttpServer::ParseRequest(raw_request);
        if status != 200 {
            print("Request URL parts fixture parse failed for ", fields[0], " with status ", status);
            assert(false);
        }
        assert(W2::RequestURL(req) == fields[2]);
        assert(W2::RequestURLPath(req) == fields[3]);
        let want_query = if fields[4] == "-" { "" } else { fields[4] };
        assert(W2::RequestURLRawQuery(req) == want_query);
        url_parts_cases++;
    }
    assert(url_parts_cases == 7);

    let header_clone_fixture = L::ReadFile("W2/testdata/net_http_request_header_clone.tsv");
    assert(header_clone_fixture.len > 0);
    let header_clone_lines = S::Split(header_clone_fixture, "\n");
    var header_clone_cases = 0;
    for line_index in header_clone_lines.len {
        let line = header_clone_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 4);
        let header_block = net_http_decode_request_escapes(fields[1]);
        let raw_request = str("GET / HTTP/1.1\r\n", header_block, "\r\n\r\n");
        let req, status = W2HttpServer::ParseRequest(raw_request);
        if status != 200 {
            print("Request Header.Clone fixture parse failed for ", fields[0], " with status ", status);
            assert(false);
        }
        let cloned = W2::RequestHeaderClone(req);
        let values, found = X::AnyMapGetString(cloned, fields[2]);
        assert(found == (fields[3] != "@missing"));
        if found {
            let value_count, value_valid = X::AnyArrayLen(values);
            let expected_values = net_http_expected_values(fields[3]);
            assert(value_valid && value_count == A::StringListLen(expected_values));
            for value_index in value_count {
                let value, item_valid = X::AnyArrayAt(values, value_index);
                assert(item_valid);
                let text, string_valid = X::AnyAsString(value);
                assert(string_valid && text == A::StringListAt(expected_values, value_index));
            }
        }
        header_clone_cases++;
    }
    assert(header_clone_cases == 6);

    let request_clone_fixture = L::ReadFile("W2/testdata/net_http_request_header_clone.tsv");
    assert(request_clone_fixture.len > 0);
    let request_clone_lines = S::Split(request_clone_fixture, "\n");
    var request_clone_snapshot = W2::RequestSnapshot { .. };
    var request_clone_cases = 0;
    for line_index in request_clone_lines.len {
        let line = request_clone_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 4);
        let header_block = net_http_decode_request_escapes(fields[1]);
        var raw_request = str("GET / HTTP/1.1\r\n", header_block, "\r\n\r\n");
        let req, status = W2HttpServer::ParseRequest(raw_request);
        if status != 200 {
            print("Request.Clone fixture parse failed for ", fields[0], " with status ", status);
            assert(false);
        }
        W2::RequestClone(req, request_clone_snapshot);
        assert(request_clone_snapshot.Method == req.method && request_clone_snapshot.Target == req.target);
        assert(request_clone_snapshot.Minor == req.minor && request_clone_snapshot.KeepAlive == req.keep_alive);
        assert(request_clone_snapshot.BodyLength == req.body && request_clone_snapshot.Chunked == req.chunked && request_clone_snapshot.Expect == req.expect);
        assert(request_clone_snapshot.WireLength == req.len && request_clone_snapshot.Fields == req.fields);
        let target_offset = find(raw_request, "GET / HTTP");
        let host_offset = find(raw_request, "example.test");
        assert(target_offset >= 0 && host_offset >= 0);
        raw_request[target_offset + 4] = 'X';
        raw_request[host_offset] = 'X';
        assert(req.target == "X");
        assert(request_clone_snapshot.Target == "/");
        assert(find(req.fields, "Xxample.test") >= 0);
        assert(find(request_clone_snapshot.Fields, "example.test") >= 0);
        assert(find(request_clone_snapshot.Fields, "Xxample.test") < 0);
        request_clone_cases++;
    }
    assert(request_clone_cases == 6);

    let request_clone_fields_fixture = L::ReadFile("W2/testdata/net_http_readrequest_fields_parity.tsv");
    assert(request_clone_fields_fixture.len > 0);
    let request_clone_fields_lines = S::Split(request_clone_fields_fixture, "\n");
    var request_clone_fields_cases = 0;
    for line_index in request_clone_fields_lines.len {
        let line = request_clone_fields_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 21);
        let raw_request = net_http_decode_request_escapes(fields[1]);
        let req, status = W2HttpServer::ParseRequest(raw_request);
        if status != 200 {
            print("Request.Clone parsed-fields fixture failed for ", fields[0], " with status ", status);
            assert(false);
        }
        W2::RequestClone(req, request_clone_snapshot);
        assert(request_clone_snapshot.Method == fields[2]);
        assert(request_clone_snapshot.Target == fields[3]);
        assert(request_clone_snapshot.Minor == S::AsI(fields[10]));
        assert(request_clone_snapshot.BodyLength == S::AsI(fields[11]));
        assert(request_clone_snapshot.Chunked == (fields[12] == "true"));
        assert(request_clone_snapshot.KeepAlive == (fields[13] == "true"));
        assert(request_clone_snapshot.Expect == (fields[14] == "true"));
        assert(request_clone_snapshot.WireLength == raw_request.len);
        assert(request_clone_snapshot.Fields == req.fields);
        request_clone_fields_cases++;
    }
    assert(request_clone_fields_cases == 10);

    let url_struct_fixture = L::ReadFile("W2/testdata/net_http_request_url_struct.tsv");
    assert(url_struct_fixture.len > 0);
    let url_struct_lines = S::Split(url_struct_fixture, "\n");
    var url_struct_parts = W2::RequestURLInfo { .. };
    var url_struct_cases = 0;
    for line_index in url_struct_lines.len {
        let line = url_struct_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 20);
        let raw_request = str(fields[1], " ", fields[2], " HTTP/1.1\r\nHost: fallback.example\r\n\r\n");
        let req, status = W2HttpServer::ParseRequest(raw_request);
        if status != 200 {
            print("Request URL struct fixture parse failed for ", fields[0], " with status ", status);
            assert(false);
        }
        assert(W2::RequestURL(req) == fields[2]);
        W2::RequestURLComponents(req, url_struct_parts);
        assert(url_struct_parts.Scheme == net_http_url_fixture_value(fields[3]));
        assert(url_struct_parts.Opaque == net_http_url_fixture_value(fields[4]));
        assert(url_struct_parts.User == net_http_url_fixture_value(fields[5]));
        assert(url_struct_parts.Password == net_http_url_fixture_value(fields[6]));
        assert(url_struct_parts.UserPresent == (fields[7] == "true"));
        assert(url_struct_parts.PasswordSet == (fields[8] == "true"));
        assert(W2::RequestURLUsername(url_struct_parts) == net_http_url_fixture_value(fields[5]));
        let url_password, url_password_set = W2::RequestURLPassword(url_struct_parts);
        assert(url_password == net_http_url_fixture_value(fields[6]));
        assert(url_password_set == (fields[8] == "true"));
        assert(url_struct_parts.Host == net_http_url_fixture_value(fields[9]));
        assert(url_struct_parts.Path == net_http_url_fixture_value(fields[10]));
        assert(url_struct_parts.RawPath == net_http_url_fixture_value(fields[11]));
        assert(url_struct_parts.OmitHost == (fields[12] == "true"));
        assert(url_struct_parts.ForceQuery == (fields[13] == "true"));
        assert(url_struct_parts.RawQuery == net_http_url_fixture_value(fields[14]));
        assert(url_struct_parts.Fragment == net_http_url_fixture_value(fields[15]));
        assert(url_struct_parts.RawFragment == net_http_url_fixture_value(fields[16]));
        assert(W2::RequestURLIsAbs(url_struct_parts) == (fields[17] == "true"));
        assert(W2::RequestURLHostname(url_struct_parts) == net_http_url_fixture_value(fields[18]));
        assert(W2::RequestURLPort(url_struct_parts) == net_http_url_fixture_value(fields[19]));
        url_struct_cases++;
    }
    assert(url_struct_cases == 21);

    let url_parse_fields_fixture = L::ReadFile("W2/testdata/net_http_request_url_parse_fields.tsv");
    assert(url_parse_fields_fixture.len > 0);
    let url_parse_fields_lines = S::Split(url_parse_fields_fixture, "\n");
    var url_parse_fields_parts = W2::RequestURLInfo { .. };
    var url_parse_fields_cases = 0;
    for line_index in url_parse_fields_lines.len {
        let line = url_parse_fields_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 16);
        assert(W2::RequestURLParse(fields[1], url_parse_fields_parts));
        assert(url_parse_fields_parts.Scheme == net_http_url_fixture_value(fields[2]));
        assert(url_parse_fields_parts.Opaque == net_http_url_fixture_value(fields[3]));
        assert(url_parse_fields_parts.User == net_http_url_fixture_value(fields[4]));
        assert(url_parse_fields_parts.Password == net_http_url_fixture_value(fields[5]));
        assert(url_parse_fields_parts.UserPresent == (fields[6] == "true"));
        assert(url_parse_fields_parts.PasswordSet == (fields[7] == "true"));
        assert(url_parse_fields_parts.Host == net_http_url_fixture_value(fields[8]));
        assert(url_parse_fields_parts.Path == net_http_url_fixture_value(fields[9]));
        assert(url_parse_fields_parts.RawPath == net_http_url_fixture_value(fields[10]));
        assert(url_parse_fields_parts.OmitHost == (fields[11] == "true"));
        assert(url_parse_fields_parts.ForceQuery == (fields[12] == "true"));
        assert(url_parse_fields_parts.RawQuery == net_http_url_fixture_value(fields[13]));
        assert(url_parse_fields_parts.Fragment == net_http_url_fixture_value(fields[14]));
        assert(url_parse_fields_parts.RawFragment == net_http_url_fixture_value(fields[15]));
        url_parse_fields_cases++;
    }
    assert(url_parse_fields_cases == 13);

    let url_resolve_fixture = L::ReadFile("W2/testdata/net_http_request_url_resolve.tsv");
    assert(url_resolve_fixture.len > 0);
    let url_resolve_lines = S::Split(url_resolve_fixture, "\n");
    var url_resolve_cases = 0;
    for line_index in url_resolve_lines.len {
        let line = url_resolve_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 4);
        var base_url = W2::RequestURLInfo { .. };
        var reference_url = W2::RequestURLInfo { .. };
        var resolved_url = W2::RequestURLInfo { .. };
        assert(W2::RequestURLParse(fields[1], base_url));
        assert(W2::RequestURLParse(fields[2], reference_url));
        assert(W2::RequestURLString(base_url) == fields[1]);
        assert(W2::RequestURLString(reference_url) == fields[2]);
        W2::RequestURLResolveReference(base_url, reference_url, resolved_url);
        assert(W2::RequestURLString(resolved_url) == fields[3]);
        var parsed_reference_url = W2::RequestURLInfo { .. };
        assert(W2::RequestURLParse(base_url, fields[2], parsed_reference_url));
        assert(W2::RequestURLString(parsed_reference_url) == fields[3]);
        url_resolve_cases++;
    }
    assert(url_resolve_cases == 37);
    var parse_method_base = W2::RequestURLInfo { .. };
    assert(W2::RequestURLParse("https://base.example/start?base=1", parse_method_base));
    var parse_method_unchanged = W2::RequestURLInfo {
        Scheme: "https", Host: "kept.example", Path: "/unchanged", RawQuery: "q=1", ..
    };
    assert(!W2::RequestURLParse(parse_method_base, "http://[::1", parse_method_unchanged));
    assert(parse_method_unchanged.Scheme == "https" && parse_method_unchanged.Host == "kept.example");
    assert(parse_method_unchanged.Path == "/unchanged" && parse_method_unchanged.RawQuery == "q=1");

    let url_parse_request_uri_fixture = L::ReadFile("W2/testdata/net_http_request_url_parse_request_uri.tsv");
    assert(url_parse_request_uri_fixture.len > 0);
    let url_parse_request_uri_lines = S::Split(url_parse_request_uri_fixture, "\n");
    var url_parse_request_uri_cases = 0;
    var url_parse_request_uri_parts = W2::RequestURLInfo { .. };
    for line_index in url_parse_request_uri_lines.len {
        let line = url_parse_request_uri_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 15);
        let valid = W2::RequestURLParseRequestURI(fields[1], url_parse_request_uri_parts);
        assert(valid == (fields[2] == "true"));
        if valid {
            assert(url_parse_request_uri_parts.Scheme == net_http_url_fixture_value(fields[3]));
            assert(url_parse_request_uri_parts.Opaque == net_http_url_fixture_value(fields[4]));
            assert(url_parse_request_uri_parts.User == net_http_url_fixture_value(fields[5]));
            assert(url_parse_request_uri_parts.Password == net_http_url_fixture_value(fields[6]));
            assert(url_parse_request_uri_parts.UserPresent == (fields[7] == "true"));
            assert(url_parse_request_uri_parts.PasswordSet == (fields[8] == "true"));
            assert(url_parse_request_uri_parts.Host == net_http_url_fixture_value(fields[9]));
            assert(url_parse_request_uri_parts.Path == net_http_url_fixture_value(fields[10]));
            assert(url_parse_request_uri_parts.RawPath == net_http_url_fixture_value(fields[11]));
            assert(url_parse_request_uri_parts.OmitHost == (fields[12] == "true"));
            assert(url_parse_request_uri_parts.ForceQuery == (fields[13] == "true"));
            assert(url_parse_request_uri_parts.RawQuery == net_http_url_fixture_value(fields[14]));
            assert(url_parse_request_uri_parts.Fragment.len == 0 && url_parse_request_uri_parts.RawFragment.len == 0);
        }
        url_parse_request_uri_cases++;
    }
    assert(url_parse_request_uri_cases == 25);
    var parse_request_uri_unchanged = W2::RequestURLInfo {
        Scheme: "https", Host: "kept.example", Path: "/unchanged", RawQuery: "q=1", ..
    };
    assert(!W2::RequestURLParseRequestURI("http://[::1", parse_request_uri_unchanged));
    assert(parse_request_uri_unchanged.Scheme == "https" && parse_request_uri_unchanged.Host == "kept.example");
    assert(parse_request_uri_unchanged.Path == "/unchanged" && parse_request_uri_unchanged.RawQuery == "q=1");

    let url_join_path_fixture = L::ReadFile("W2/testdata/net_http_request_url_join_path.tsv");
    assert(url_join_path_fixture.len > 0);
    let url_join_path_lines = S::Split(url_join_path_fixture, "\n");
    var url_join_path_cases = 0;
    for line_index in url_join_path_lines.len {
        let line = url_join_path_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 7);
        let base_text = if fields[1] == "@empty" { "" } else { fields[1] };
        var elements: const u8[:][>..] = [];
        for element_index in 4 {
            let raw_element = fields[element_index + 2];
            if raw_element == "-" { continue; }
            elements.push(if raw_element == "@empty" { "" } else { raw_element });
        }
        var base_url = W2::RequestURLInfo { .. };
        var joined_url = W2::RequestURLInfo { .. };
        assert(W2::RequestURLParse(base_text, base_url));
        W2::RequestURLJoinPath(base_url, elements, joined_url);
        let got = W2::RequestURLString(joined_url);
        var expected: u8[>..] = [];
        if fields[6] == "@error" { expected = W2::RequestURLString(base_url); }
        else if fields[6] == "@empty" { expected = []; }
        else { expected = str(fields[6]); }
        assert(got == expected);
        var joined_text: u8[>..] = [];
        let joined_text_ok = W2::RequestURLJoinPath(base_text, elements, joined_text);
        if fields[6] == "@error" { assert(!joined_text_ok && joined_text.len == 0); }
        else { assert(joined_text_ok && joined_text == expected); }
        var expected_url = W2::RequestURLInfo { .. };
        assert(W2::RequestURLParse(expected, expected_url));
        assert(joined_url.Scheme == expected_url.Scheme && joined_url.Opaque == expected_url.Opaque);
        assert(joined_url.User == expected_url.User && joined_url.Password == expected_url.Password);
        assert(joined_url.UserPresent == expected_url.UserPresent && joined_url.PasswordSet == expected_url.PasswordSet);
        assert(joined_url.Host == expected_url.Host);
        if expected_url.Opaque.len > 0 {
            assert(joined_url.Path == "x" && joined_url.RawPath.len == 0);
        } else if joined_url.Host.len > 0 && joined_url.Path.len > 0 && joined_url.Path[0] != '/' {
            var expected_raw_path: u8[>..] = [];
            if joined_url.RawPath.len > 0 { expected_raw_path = str("/", joined_url.RawPath); }
            assert(expected_url.Path == str("/", joined_url.Path) && expected_url.RawPath == expected_raw_path);
        } else {
            assert(joined_url.Path == expected_url.Path && joined_url.RawPath == expected_url.RawPath);
        }
        assert(joined_url.OmitHost == expected_url.OmitHost && joined_url.ForceQuery == expected_url.ForceQuery);
        assert(joined_url.RawQuery == expected_url.RawQuery && joined_url.Fragment == expected_url.Fragment);
        assert(joined_url.RawFragment == expected_url.RawFragment);
        url_join_path_cases++;
    }
    assert(url_join_path_cases == 29);
    var no_join_elements:  const u8[:][>..] = [];
    var invalid_join_text: u8[>..]          = "stale";
    assert(!W2::RequestURLJoinPath("https://example.test/%ZZ", no_join_elements, invalid_join_text));
    assert(invalid_join_text.len == 0);

    let invalid_url_fixture = L::ReadFile("W2/testdata/net_http_request_url_invalid.tsv");
    assert(invalid_url_fixture.len > 0);
    let invalid_url_lines = S::Split(invalid_url_fixture, "\n");
    var invalid_url_cases = 0;
    for line_index in invalid_url_lines.len {
        let line = invalid_url_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 2);
        var invalid_url = W2::RequestURLInfo { .. };
        assert(!W2::RequestURLParse(fields[1], invalid_url));
        assert(invalid_url.Path.len == 0 && invalid_url.RawPath.len == 0);
        invalid_url_cases++;
    }
    assert(invalid_url_cases == 31);
    var invalid_control_url = W2::RequestURLInfo { .. };
    assert(!W2::RequestURLParse("/bad\npath", invalid_control_url));
    var malformed_query_url = W2::RequestURLInfo { .. };
    assert(W2::RequestURLParse("/?tag=%ZZ", malformed_query_url));
    assert(W2::RequestURLString(malformed_query_url) == "/?tag=%ZZ");
    var aliased_base = W2::RequestURLInfo { .. };
    var alias_reference = W2::RequestURLInfo { .. };
    assert(W2::RequestURLParse("http://a/b/c/d;p?q", aliased_base));
    assert(W2::RequestURLParse("../g", alias_reference));
    W2::RequestURLResolveReference(aliased_base, alias_reference, alias_reference);
    assert(W2::RequestURLString(alias_reference) == "http://a/b/g");

    let url_escaped_path_fixture = L::ReadFile("W2/testdata/net_http_request_url_escaped_path.tsv");
    assert(url_escaped_path_fixture.len > 0);
    let url_escaped_path_lines = S::Split(url_escaped_path_fixture, "\n");
    var url_escaped_path_cases = 0;
    for line_index in url_escaped_path_lines.len {
        let line = url_escaped_path_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 4);
        let raw_request = str(fields[1], " ", fields[2], " HTTP/1.1\r\nHost: fallback.example\r\n\r\n");
        let req, status = W2HttpServer::ParseRequest(raw_request);
        if status != 200 {
            print("URL EscapedPath fixture parse failed for ", fields[0], " with status ", status);
            assert(false);
        }
        var url_parts = W2::RequestURLInfo { .. };
        W2::RequestURLComponents(req, url_parts);
        let expected = if fields[3] == "-" { "" } else { fields[3] };
        assert(W2::RequestURLEscapedPath(url_parts) == expected);
        url_escaped_path_cases++;
    }
    assert(url_escaped_path_cases == 16);
    var utf8_url_parts = W2::RequestURLInfo { Path: "/café", .. };
    assert(W2::RequestURLEscapedPath(utf8_url_parts) == "/caf%C3%A9");

    let raw_utf8_target_fixture = L::ReadFile("W2/testdata/net_http_request_raw_utf8_target.tsv");
    assert(raw_utf8_target_fixture.len > 0);
    let raw_utf8_target_lines = S::Split(raw_utf8_target_fixture, "\n");
    var raw_utf8_target_cases = 0;
    for line_index in raw_utf8_target_lines.len {
        let line = raw_utf8_target_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 5);
        let raw_request = str("GET ", fields[1], " HTTP/1.1\r\nHost: fallback.example\r\nX-Original: untouched\r\n\r\n");
        let req, status = W2HttpServer::ParseRequest(raw_request);
        if status != 200 {
            print("raw UTF-8 request-target fixture failed for ", fields[0], " with status ", status);
            assert(false);
        }
        let exact_limit_req, exact_limit_status = W2HttpServer::ParseRequest(raw_request, raw_request.len);
        assert(exact_limit_status == 200 && exact_limit_req.target == fields[1]);
        let original_header, has_original_header = W2::RequestHeader(req, "X-Original");
        assert(has_original_header && original_header == "untouched");
        assert(W2::RequestURL(req) == fields[1]);
        var url_parts = W2::RequestURLInfo { .. };
        W2::RequestURLComponents(req, url_parts);
        let expected_host = if url_parts.Host.len > 0 { url_parts.Host } else { "fallback.example" };
        assert(W2::RequestHost(req) == expected_host);
        assert(url_parts.Path == fields[2]);
        assert(W2::RequestURLEscapedPath(url_parts) == fields[3]);
        let expected_query = if fields[4] == "-" { "" } else { fields[4] };
        assert(url_parts.RawQuery == expected_query);
        raw_utf8_target_cases++;
    }
    assert(raw_utf8_target_cases == 3);

    let url_request_uri_fixture = L::ReadFile("W2/testdata/net_http_request_url_request_uri.tsv");
    assert(url_request_uri_fixture.len > 0);
    let url_request_uri_lines = S::Split(url_request_uri_fixture, "\n");
    var url_request_uri_cases = 0;
    for line_index in url_request_uri_lines.len {
        let line = url_request_uri_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 4);
        let raw_request = str(fields[1], " ", fields[2], " HTTP/1.1\r\nHost: fallback.example\r\n\r\n");
        let req, status = W2HttpServer::ParseRequest(raw_request);
        if status != 200 {
            print("URL RequestURI fixture parse failed for ", fields[0], " with status ", status);
            assert(false);
        }
        var url_parts = W2::RequestURLInfo { .. };
        W2::RequestURLComponents(req, url_parts);
        assert(W2::RequestURLRequestURI(url_parts) == fields[3]);
        url_request_uri_cases++;
    }
    assert(url_request_uri_cases == 13);

    var empty_path_query_url = W2::RequestURLInfo { RawQuery: "q=1", .. };
    assert(W2::RequestURLRequestURI(empty_path_query_url) == "/?q=1");
    var forced_query_url = W2::RequestURLInfo { ForceQuery: true, .. };
    assert(W2::RequestURLRequestURI(forced_query_url) == "/?");
    var opaque_double_slash_url = W2::RequestURLInfo {
        Scheme: "http", Opaque: "//example.test/path", RawQuery: "q=1", ..
    };
    assert(W2::RequestURLRequestURI(opaque_double_slash_url) == "http://example.test/path?q=1");

    let url_escaped_fragment_fixture = L::ReadFile("W2/testdata/net_http_request_url_escaped_fragment.tsv");
    assert(url_escaped_fragment_fixture.len > 0);
    let url_escaped_fragment_lines = S::Split(url_escaped_fragment_fixture, "\n");
    var url_escaped_fragment_cases = 0;
    for line_index in url_escaped_fragment_lines.len {
        let line = url_escaped_fragment_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 4);
        let url_parts = W2::RequestURLInfo { Fragment: fields[1], RawFragment: fields[2], .. };
        let actual = W2::RequestURLEscapedFragment(url_parts);
        if actual != fields[3] {
            print("URL EscapedFragment mismatch for ", fields[0], ": ", actual, " != ", fields[3]);
        }
        assert(actual == fields[3]);
        url_escaped_fragment_cases++;
    }
    assert(url_escaped_fragment_cases == 14);

    let url_string_fixture = L::ReadFile("W2/testdata/net_http_request_url_string.tsv");
    assert(url_string_fixture.len > 0);
    let url_string_lines = S::Split(url_string_fixture, "\n");
    var url_string_cases = 0;
    for line_index in url_string_lines.len {
        let line = url_string_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 16);
        let url_parts = W2::RequestURLInfo {
            Scheme:      net_http_url_fixture_value(fields[1]), Opaque: net_http_url_fixture_value(fields[2]),
            User:        net_http_url_fixture_value(fields[3]), Password: net_http_url_fixture_value(fields[4]),
            UserPresent: fields[5] == "1", PasswordSet: fields[6] == "1",
            Host:        net_http_url_fixture_value(fields[7]), Path: net_http_url_fixture_value(fields[8]),
            RawPath:     net_http_url_fixture_value(fields[9]), OmitHost: fields[10] == "1",
            ForceQuery:  fields[11] == "1", RawQuery: net_http_url_fixture_value(fields[12]),
            Fragment:    net_http_url_fixture_value(fields[13]),
            RawFragment: net_http_url_fixture_value(fields[14]), ..
        };
        let actual = W2::RequestURLString(url_parts);
        let expected = net_http_url_fixture_value(fields[15]);
        if actual != expected {
            print("URL String mismatch for ", fields[0], ": ", actual, " != ", expected);
        }
        assert(actual == expected);
        assert(W2::RequestURLMarshalBinary(url_parts) == expected);
        var appended_url_binary: u8[>..] = "prefix:";
        W2::RequestURLAppendBinary(url_parts, appended_url_binary);
        assert(appended_url_binary == str("prefix:", expected));
        var unmarshaled_url = W2::RequestURLInfo { Scheme: "old", Host: "old.example", Path: "/old", .. };
        assert(W2::RequestURLUnmarshalBinary(expected, unmarshaled_url));
        var parsed_expected_url = W2::RequestURLInfo { .. };
        assert(W2::RequestURLParse(expected, parsed_expected_url));
        assert(unmarshaled_url.Scheme == parsed_expected_url.Scheme && unmarshaled_url.Opaque == parsed_expected_url.Opaque);
        assert(unmarshaled_url.User == parsed_expected_url.User && unmarshaled_url.Password == parsed_expected_url.Password);
        assert(unmarshaled_url.UserPresent == parsed_expected_url.UserPresent && unmarshaled_url.PasswordSet == parsed_expected_url.PasswordSet);
        assert(unmarshaled_url.Host == parsed_expected_url.Host && unmarshaled_url.Path == parsed_expected_url.Path);
        assert(unmarshaled_url.RawPath == parsed_expected_url.RawPath && unmarshaled_url.OmitHost == parsed_expected_url.OmitHost);
        assert(unmarshaled_url.ForceQuery == parsed_expected_url.ForceQuery && unmarshaled_url.RawQuery == parsed_expected_url.RawQuery);
        assert(unmarshaled_url.Fragment == parsed_expected_url.Fragment && unmarshaled_url.RawFragment == parsed_expected_url.RawFragment);
        url_string_cases++;
    }
    assert(url_string_cases == 17);
    var invalid_unmarshaled_url = W2::RequestURLInfo {
        Scheme: "https", Host: "kept.example", Path: "/before", RawQuery: "keep", ..
    };
    assert(!W2::RequestURLUnmarshalBinary("http://[::1", invalid_unmarshaled_url));
    assert(invalid_unmarshaled_url.Scheme == "https" && invalid_unmarshaled_url.Host == "kept.example");
    assert(invalid_unmarshaled_url.Path == "/before" && invalid_unmarshaled_url.RawQuery == "keep");

    let url_redacted_fixture = L::ReadFile("W2/testdata/net_http_request_url_redacted.tsv");
    assert(url_redacted_fixture.len > 0);
    let url_redacted_lines = S::Split(url_redacted_fixture, "\n");
    var url_redacted_cases = 0;
    for line_index in url_redacted_lines.len {
        let line = url_redacted_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 14);
        let url_parts = W2::RequestURLInfo {
            Scheme:      net_http_url_fixture_value(fields[1]), Opaque: net_http_url_fixture_value(fields[2]),
            User:        net_http_url_fixture_value(fields[3]), Password: net_http_url_fixture_value(fields[4]),
            UserPresent: fields[5] == "1", PasswordSet: fields[6] == "1",
            Host:        net_http_url_fixture_value(fields[7]), Path: net_http_url_fixture_value(fields[8]),
            ForceQuery:  fields[9] == "1", RawQuery: net_http_url_fixture_value(fields[10]),
            Fragment:    net_http_url_fixture_value(fields[11]),
            RawFragment: net_http_url_fixture_value(fields[12]), ..
        };
        let actual = W2::RequestURLRedacted(url_parts);
        let expected = net_http_url_fixture_value(fields[13]);
        if actual != expected {
            print("URL Redacted mismatch for ", fields[0], ": ", actual, " != ", expected);
        }
        assert(actual == expected);
        url_redacted_cases++;
    }
    assert(url_redacted_cases == 9);

    let header_fixture = L::ReadFile("W2/testdata/net_http_header_parity.tsv");
    assert(header_fixture.len > 0);
    let header_lines = S::Split(header_fixture, "\n");
    var header_cases = 0;
    for line_index in header_lines.len {
        let line = header_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 4);
        let extra_headers: u8[>..] = if fields[0] == "-" { "" } else { S::Replace(fields[0], "\\r\\n", "\r\n") };
        let request_text = str("GET / HTTP/1.1\r\nHost: example.test\r\n", extra_headers, "\r\n");
        let req, status = http::parse(request_text);
        assert(status == 200);
        let values = W2Http::RequestHeaderValues(req, fields[1]);
        var expected_count = 0;
        if fields[2] != "@none" { expected_count++; }
        if fields[3] != "@none" { expected_count++; }
        assert(A::StringListLen(values) == expected_count);
        if fields[2] != "@none" {
            let expected = if fields[2] == "@empty" { "" } else { fields[2] };
            assert(A::StringListAt(values, 0) == expected);
        }
        if fields[3] != "@none" {
            let expected = if fields[3] == "@empty" { "" } else { fields[3] };
            assert(A::StringListAt(values, 1) == expected);
        }
        let first_expected = if expected_count == 0 || fields[2] == "@none" || fields[2] == "@empty" { "" } else { fields[2] };
        let first_value, found = W2::RequestHeader(req, fields[1]);
        assert(found == (expected_count > 0) && first_value == first_expected);
        header_cases++;
    }
    assert(header_cases == 9);

    let header_token_fixture = L::ReadFile("W2/testdata/net_http_header_has_token.tsv");
    assert(header_token_fixture.len > 0);
    let header_token_lines = S::Split(header_token_fixture, "\n");
    var header_token_cases = 0;
    for line_index in header_token_lines.len {
        let line = header_token_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 4);
        var request_text: u8[>..] = "GET / HTTP/1.1\r\nHost: example.test\r\n";
        let header_values = S::Split(fields[1], "~");
        for value_index in header_values.len {
            let encoded_value = header_values[value_index];
            let value: u8[>..] = if encoded_value == "@empty" { "" } else { S::Replace(encoded_value, "\\t", "\t") };
            request_text.append("Connection: ");
            request_text.append(value);
            request_text.append("\r\n");
        }
        request_text.append("\r\n");
        let req, status = http::parse(request_text);
        assert(status == 200);
        let token = if fields[2] == "@empty" { "" } else { fields[2] };
        let got = W2Http::RequestHeaderHasToken(req, "Connection", token);
        assert(got == (fields[3] == "true"));
        header_token_cases++;
    }
    assert(header_token_cases == 32);

    let parse_fixture = L::ReadFile("W2/testdata/net_http_parse_parity.txt");
    assert(parse_fixture.len > 0);
    let parse_lines = S::Split(parse_fixture, "\n");
    var parse_cases = 0;
    for line_index in parse_lines.len {
        let line = parse_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 3);
        let raw_request: u8[>..] = if fields[2] == "@empty" { "" } else { S::Replace(fields[2], "\\r\\n", "\r\n") };
        let _, status = http::parse(raw_request);
        assert(fields[0] == "ok" || fields[0] == "error");
        assert(fields[1] == "ok" || fields[1] == "error");
        if (status == 200) != (fields[1] == "ok") {
            print("raw request parser mismatch at fixture line ", line_index, ": expected ", fields[1], " got status ", status, " for ", raw_request);
            assert(false);
        }
        if fields[1] == "ok" {
            let head_end = find(raw_request, "\r\n\r\n");
            assert(head_end >= 0);
            var prefix_len = 0;
            while prefix_len < head_end + 4 {
                let _, prefix_status = http::parse(raw_request[..prefix_len]);
                if prefix_status == 200 {
                    print("request parser accepted an incomplete header prefix of ", prefix_len, " bytes at fixture line ", line_index);
                    assert(false);
                }
                prefix_len++;
            }
            let _, complete_head_status = http::parse(raw_request[..head_end + 4]);
            assert(complete_head_status == 200);
        }
        parse_cases++;
    }
    assert(parse_cases == 45);

    let transfer_fixture = L::ReadFile("W2/testdata/net_http_request_transfer_parity.tsv");
    assert(transfer_fixture.len > 0);
    let transfer_lines = S::Split(transfer_fixture, "\n");
    var transfer_cases = 0;
    for line_index in transfer_lines.len {
        let line = transfer_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 9);
        let headers: u8[>..] = if fields[1] == "-" { [] }
            else { S::Replace(S::Replace(S::Replace(fields[1], "\\r\\n", "\r\n"), "@VTAB", "\x0b"), "@empty", "") };
        var request_text: u8[>..] = "POST / HTTP/1.1\r\nHost: example.test\r\n";
        if headers.len > 0 {
            request_text.append(headers);
            request_text.append("\r\n");
        }
        request_text.append("\r\n");
        let body_limit = S::AsI(fields[2]);
        let request, status = http::parse(request_text, http::MAX_HEAD, body_limit);
        let expected_status = S::AsI(fields[6]) as! i32;
        if status != expected_status {
            print("request framing status mismatch at fixture line ", line_index, ": got ", status, ", want ", expected_status);
            assert(false);
        }
        if status == 200 {
            let got_length = if request.chunked { -1 } else { request.body };
            let got_transfer_encoding = if request.chunked { "chunked" } else { "-" };
            assert(got_length == S::AsI(fields[7]));
            assert(got_transfer_encoding == fields[8]);
        }
        transfer_cases++;
    }
    assert(transfer_cases == 20);

    let cookie_fixture = L::ReadFile("W2/testdata/net_http_cookie_parity.tsv");
    assert(cookie_fixture.len > 0);
    let cookie_lines = S::Split(cookie_fixture, "\n");
    var cookie_cases = 0;
    for line_index in cookie_lines.len {
        let line = cookie_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 5);
        let cookie_headers: u8[>..] = if fields[0] == "-" { "" } else { S::Replace(fields[0], "\\r\\n", "\r\n") };
        let request_text = str("GET / HTTP/1.1\r\nHost: example.test\r\n", cookie_headers, "\r\n");
        let req, status = http::parse(request_text);
        assert(status == 200);
        let values = W2Http::RequestCookieValues(req, fields[1]);
        var expected_count = 0;
        for value_index in 2..5 { if fields[value_index] != "@none" { expected_count++; } }
        assert(A::StringListLen(values) == expected_count);
        var expected_first: u8[>..] = [];
        if expected_count > 0 {
            expected_first = if fields[2] == "@empty" { "" } else { fields[2] };
            for value_index in expected_count {
                let expected = if fields[value_index + 2] == "@empty" { "" } else { fields[value_index + 2] };
                assert(A::StringListAt(values, value_index) == expected);
            }
        }
        let first, found = W2Http::RequestCookieValue(req, fields[1]);
        assert(found == (expected_count > 0));
        if found { assert(first == expected_first); }
        cookie_cases++;
    }
    assert(cookie_cases == 14);

    let named_cookie_fixture = L::ReadFile("W2/testdata/net_http_request_cookies_named.tsv");
    assert(named_cookie_fixture.len > 0);
    let named_cookie_lines = S::Split(named_cookie_fixture, "\n");
    var named_cookie_cases = 0;
    for line_index in named_cookie_lines.len {
        let line = named_cookie_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 12);
        let cookie_headers: u8[>..] = if fields[1] == "-" { "" } else { net_http_decode_request_escapes(fields[1]) };
        let request_text = str("GET / HTTP/1.1\r\nHost: example.test\r\n", cookie_headers, "\r\n");
        let req, status = http::parse(request_text);
        assert(status == 200);
        let cookies = if fields[2].len == 0 {
            W2Http::RequestCookies(req)
        } else {
            W2Http::RequestCookiesNamed(req, fields[2])
        };
        var expected_count = 0;
        for cookie_index in 3 {
            if fields[3 + cookie_index * 3] != "@none" { expected_count++; }
        }
        assert(A::StringListLen(cookies) == expected_count * 3);
        if fields[2].len == 0 {
            let empty_filter = W2Http::RequestCookiesNamed(req, "");
            assert(A::StringListLen(empty_filter) == 0);
        }
        var actual_cookie_index = 0;
        for cookie_index in 3 {
            let field_index = 3 + cookie_index * 3;
            if fields[field_index] == "@none" { continue; }
            let want_value = if fields[field_index + 1] == "@empty" { "" } else { fields[field_index + 1] };
            let at = actual_cookie_index * 3;
            assert(A::StringListAt(cookies, at) == fields[field_index]);
            assert(A::StringListAt(cookies, at + 1) == want_value);
            assert(A::StringListAt(cookies, at + 2) == fields[field_index + 2]);
            actual_cookie_index++;
        }
        named_cookie_cases++;
    }
    assert(named_cookie_cases == 7);

    let cookie_limit_fixture = L::ReadFile("W2/testdata/net_http_request_cookie_limit.tsv");
    assert(cookie_limit_fixture.len > 0);
    let cookie_limit_lines = S::Split(cookie_limit_fixture, "\n");
    var cookie_limit_cases = 0;
    for line_index in cookie_limit_lines.len {
        let line = cookie_limit_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 8);
        let first_count = S::AsI(fields[1]);
        let second_count = S::AsI(fields[2]);
        var request_text: u8[>..] = "GET / HTTP/1.1\r\nHost: example.test\r\n";
        if first_count > 0 {
            request_text.append("Cookie: ");
            append_net_http_cookie_pairs(request_text, first_count, fields[3], fields[4]);
            request_text.append("\r\n");
        }
        if second_count > 0 {
            request_text.append("Cookie: ");
            append_net_http_cookie_pairs(request_text, second_count, fields[4], fields[4]);
            request_text.append("\r\n");
        }
        request_text.append("\r\n");
        let req, status = http::parse(request_text, 1 << 20);
        assert(status == 200);
        let values = W2Http::RequestCookieValues(req, fields[5]);
        let expected_count = S::AsI(fields[6]);
        assert(A::StringListLen(values) == expected_count);
        let named_cookies = W2Http::RequestCookiesNamed(req, fields[5]);
        let all_cookies = W2Http::RequestCookies(req);
        assert(A::StringListLen(named_cookies) == expected_count * 3);
        assert(A::StringListLen(all_cookies) == expected_count * 3);
        let first, found = W2Http::RequestCookieValue(req, fields[5]);
        let should_find = fields[7] != "@none";
        assert(found == should_find);
        if should_find { assert(first == fields[7]); }
        cookie_limit_cases++;
    }
    assert(cookie_limit_cases == 4);

    let basic_auth_fixture = L::ReadFile("W2/testdata/net_http_basic_auth_parity.txt");
    assert(basic_auth_fixture.len > 0);
    let basic_auth_lines = S::Split(basic_auth_fixture, "\n");
    var basic_auth_cases = 0;
    for line_index in basic_auth_lines.len {
        let line = basic_auth_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 4);
        let auth_headers: u8[>..] = if fields[0] == "-" { "" } else { S::Replace(fields[0], "\\r\\n", "\r\n") };
        let request_text = str("GET / HTTP/1.1\r\nHost: example.test\r\n", auth_headers, "\r\n");
        let req, status = http::parse(request_text);
        assert(status == 200);
        let username, password, ok = W2Http::RequestBasicAuth(req);
        assert(ok == (fields[3] == "true"));
        assert(username == fields[1] && password == fields[2]);
        basic_auth_cases++;
    }
    assert(basic_auth_cases == 15);

    let set_basic_auth_fixture = L::ReadFile("W2/testdata/net_http_set_basic_auth.tsv");
    assert(set_basic_auth_fixture.len > 0);
    let set_basic_auth_lines = S::Split(set_basic_auth_fixture, "\n");
    var set_basic_auth_cases = 0;
    for line_index in set_basic_auth_lines.len {
        let line = set_basic_auth_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 3);
        assert(W2Http::BasicAuthHeaderValue(fields[0], fields[1]) == fields[2]);
        set_basic_auth_cases++;
    }
    assert(set_basic_auth_cases == 4);

    let add_cookie_fixture = L::ReadFile("W2/testdata/net_http_add_cookie.tsv");
    assert(add_cookie_fixture.len > 0);
    let add_cookie_lines = S::Split(add_cookie_fixture, "\n");
    var add_cookie_cases = 0;
    for line_index in add_cookie_lines.len {
        let line = add_cookie_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 6);
        let existing: u8[>..] = if fields[1] == "-" { "" } else { fields[1] };
        let got:      u8[>..] = if fields[2] == "@none" { str(existing) }
            else { W2Http::AddCookieHeaderValue(existing, fields[2], fields[3], fields[4] == "true") };
        let expected: u8[>..] = if fields[5] == "@empty" { "" } else { fields[5] };
        assert(got == expected);
        add_cookie_cases++;
    }
    assert(add_cookie_cases == 8);

    let cookie_valid_fixture = L::ReadFile("W2/testdata/net_http_cookie_valid.tsv");
    assert(cookie_valid_fixture.len > 0);
    let cookie_valid_lines = S::Split(cookie_valid_fixture, "\n");
    var cookie_valid_cases = 0;
    for line_index in cookie_valid_lines.len {
        let line = cookie_valid_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 11);
        let is_nil = fields[1] == "true";
        let name:   const u8[:] = if fields[2] == "-" { "" } else { fields[2] };
        let value:  const u8[:] = if fields[3] == "@empty" { "" } else { fields[3] };
        let path:   const u8[:] = if fields[4] == "-" { "" } else { fields[4] };
        let domain: const u8[:] = if fields[5] == "-" { "" } else { fields[5] };
        let has_expires = fields[6] == "true";
        let expires_year: i64 = if fields[7] == "1600" { 1600 } else if fields[7] == "1970" { 1970 } else { 0 };
        let secure = fields[8] == "true";
        let partitioned = fields[9] == "true";
        let got = W2Http::CookieValid(
            is_nil, name, value, path, domain, has_expires, expires_year, secure, partitioned,
        );
        assert(got == (fields[10] == "true"));
        cookie_valid_cases++;
    }
    assert(cookie_valid_cases == 12);

    let set_cookie_fixture = L::ReadFile("W2/testdata/net_http_set_cookie_parse.tsv");
    assert(set_cookie_fixture.len > 0);
    let set_cookie_lines = S::Split(set_cookie_fixture, "\n");
    var set_cookie_cases = 0;
    for line_index in set_cookie_lines.len {
        let line = set_cookie_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 16);
        let input: const u8[:] = if fields[1] == "@empty" { "" } else { fields[1] };
        var cookie, error_code = W2Http::ParseSetCookie(input);
        let want_error_code: i64 = if fields[2] == "ok" { 0 } else if fields[2] == "blank" { 1 }
            else if fields[2] == "equal" { 2 } else if fields[2] == "name" { 3 } else { 4 };
        assert(error_code == want_error_code);
        if error_code == 0 {
            let want_value:       const u8[:] = if fields[4] == "@empty" { "" } else { fields[4] };
            let want_path:        const u8[:] = if fields[6] == "-" { "" } else { fields[6] };
            let want_domain:      const u8[:] = if fields[7] == "-" { "" } else { fields[7] };
            let want_raw_expires: const u8[:] = if fields[13] == "-" { "" } else { fields[13] };
            let want_expires:     const u8[:] = if fields[14] == "-" { "" } else { fields[14] };
            assert(W2Http::ParsedSetCookieRaw(cookie) == input);
            assert(W2Http::ParsedSetCookieName(cookie) == fields[3] && W2Http::ParsedSetCookieValue(cookie) == want_value);
            assert(cookie.Quoted == (fields[5] == "true"));
            assert(W2Http::ParsedSetCookiePath(cookie) == want_path && W2Http::ParsedSetCookieDomain(cookie) == want_domain);
            assert(cookie.MaxAge == S::AsI(fields[8]) && cookie.Secure == (fields[9] == "true"));
            assert(cookie.HttpOnly == (fields[10] == "true") && cookie.SameSite == S::AsI(fields[11]));
            assert(cookie.Partitioned == (fields[12] == "true"));
            assert(W2Http::ParsedSetCookieRawExpires(cookie) == want_raw_expires);
            assert(W2Http::ParsedSetCookieExpiresUTC(cookie) == want_expires);
            let want_unparsed: const u8[:][>..] = if fields[15] == "-" { [] } else { S::Split(fields[15], "~") };
            assert(W2Http::ParsedSetCookieUnparsedLen(cookie) == want_unparsed.len);
            for unparsed_index in want_unparsed.len {
                assert(W2Http::ParsedSetCookieUnparsedAt(cookie, unparsed_index) == want_unparsed[unparsed_index]);
            }
        }
        set_cookie_cases++;
    }
    assert(set_cookie_cases == 36);

    let response_cookies_fixture = L::ReadFile("W2/testdata/net_http_response_cookies.tsv");
    assert(response_cookies_fixture.len > 0);
    let response_cookies_lines = S::Split(response_cookies_fixture, "\n");
    var response_cookies_cases = 0;
    for line_index in response_cookies_lines.len {
        let line = response_cookies_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 4);
        var raw_headers: const u8[:][>..] = [];
        if fields[1] != "-" {
            let header_values = S::Split(fields[1], "~");
            for header_index in header_values.len {
                raw_headers.push(if header_values[header_index] == "@empty" { "" } else { header_values[header_index] });
            }
        }
        var cookies = W2Http::ResponseCookieLines(copy(raw_headers));
        assert(A::StringListLen(cookies) == S::AsI(fields[2]));
        if fields[3] == "-" {
            assert(A::StringListLen(cookies) == 0);
        } else {
            let expected_raw = S::Split(fields[3], "~");
            assert(A::StringListLen(cookies) == expected_raw.len);
            for cookie_index in expected_raw.len {
                assert(A::StringListAt(cookies, cookie_index) == expected_raw[cookie_index]);
            }
        }
        response_cookies_cases++;
    }
    assert(response_cookies_cases == 4);
    var too_many_cookie_headers: const u8[:][>..] = [];
    for _ in 3001 { too_many_cookie_headers.push("a="); }
    var too_many_cookies = W2Http::ResponseCookieLines(copy(too_many_cookie_headers));
    assert(A::StringListLen(too_many_cookies) == 0);

    let parse_cookie_fixture = L::ReadFile("W2/testdata/net_http_parse_cookie.tsv");
    assert(parse_cookie_fixture.len > 0);
    let parse_cookie_lines = S::Split(parse_cookie_fixture, "\n");
    var parse_cookie_cases = 0;
    for line_index in parse_cookie_lines.len {
        let line = parse_cookie_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 9);
        let input: const u8[:] = if fields[1] == "@empty" { "" } else { fields[1] };
        var cookies, error_code = W2Http::ParseCookie(input);
        let want_error_code: i64 = if fields[2] == "ok" { 0 } else if fields[2] == "blank" { 1 }
            else if fields[2] == "equal" { 2 } else if fields[2] == "name" { 3 } else { 4 };
        assert(error_code == want_error_code);
        if error_code == 0 {
            var expected_count = 0;
            if fields[3] != "-" { expected_count++; }
            if fields[6] != "-" { expected_count++; }
            assert(A::StringListLen(cookies) == expected_count * 3);
            var output_index = 0;
            for base in [3, 6] {
                if fields[base] == "-" { continue; }
                let expected_value: const u8[:] = if fields[base + 1] == "@empty" { "" } else { fields[base + 1] };
                assert(A::StringListAt(cookies, output_index) == fields[base]);
                assert(A::StringListAt(cookies, output_index + 1) == expected_value);
                assert(A::StringListAt(cookies, output_index + 2) == fields[base + 2]);
                output_index += 3;
            }
        } else {
            assert(A::StringListLen(cookies) == 0);
        }
        parse_cookie_cases++;
    }
    assert(parse_cookie_cases == 10);

    var three_thousand_cookie_line: u8[>..] = [];
    for cookie_index in 3000 {
        if cookie_index > 0 { three_thousand_cookie_line.push(';'); }
        three_thousand_cookie_line.append("a=");
    }
    var three_thousand_cookies, three_thousand_error = W2Http::ParseCookie(three_thousand_cookie_line);
    assert(three_thousand_error == 0 && A::StringListLen(three_thousand_cookies) == 9000);
    three_thousand_cookie_line.append(";a=");
    var over_limit_cookies, over_limit_error = W2Http::ParseCookie(three_thousand_cookie_line);
    assert(over_limit_error == 5 && A::StringListLen(over_limit_cookies) == 0);

    let read_response_fixture = L::ReadFile("W2/testdata/net_http_read_response.tsv");
    assert(read_response_fixture.len > 0);
    let read_response_lines = S::Split(read_response_fixture, "\n");
    var read_response_cases = 0;
    for line_index in read_response_lines.len {
        let line = read_response_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 15);
        let closed = fields[2] == "true";
        let head = fields[3] == "true";
        assert((fields[2] == "true" || fields[2] == "false") && (fields[3] == "true" || fields[3] == "false"));
        let max_body = S::AsI(fields[4]);
        let raw: u8[>..] = S::Replace(S::Replace(fields[14], "\\r", "\r"), "\\n", "\n");
        for prefix_len in raw.len {
            var partial = http::ClientResponse { .. };
            var partial_trailers = W2HttpClient::TrailerList { .. };
            let partial_result = W2HttpClient::ReadResponseWithTrailers(
                raw[..prefix_len], false, head, max_body, partial, partial_trailers,
            );
            assert(partial_result == http::INCOMPLETE || partial_result == http::READ_MALFORMED);
            assert(W2HttpClient::TrailerCount(partial_trailers) == 0);
        }

        var response = http::ClientResponse { .. };
        var trailer_fields = W2HttpClient::TrailerList { .. };
        let result = W2HttpClient::ReadResponseWithTrailers(raw, closed, head, max_body, response, trailer_fields);
        assert(fields[6] == "complete" || fields[6] == "close" || fields[6] == "malformed" || fields[6] == "malformed-body");
        let want_result = if fields[6] == "complete" { http::READ_COMPLETE }
            else if fields[6] == "close" { http::READ_AT_CLOSE } else { http::READ_MALFORMED };
        if result != want_result {
            print("ReadResponse fixture ", fields[0], ": result ", result, ", want ", want_result);
            assert(false);
        }
        if fields[6] != "malformed" {
            assert(response.status == S::AsI(fields[7]));
            let want_body: u8[>..] = if fields[8] == "@empty" { [] }
                else { S::Replace(S::Replace(fields[8], "@CR@", "\r"), "@NL@", "\n") };
            if response.body != want_body {
                let content_length, has_content_length = http::header(response, "Content-Length");
                print("ReadResponse body at ", fields[0], ": got ", response.body, " (", response.body.len, "), want ", want_body, " (", want_body.len, "), Content-Length ", content_length, " present=", has_content_length);
                assert(false);
            }
            if fields[9] == "-" {
                let missing, has_missing = W2HttpClient::ResponseHeaderValue(response, "X-Case");
                assert(!has_missing && missing.len == 0);
            } else {
                let case_header, has_case_header = W2HttpClient::ResponseHeaderValue(response, "X-Case");
                assert(has_case_header && case_header == fields[9]);
            }
            if fields[11] == "-" {
                let missing_length, has_length = W2HttpClient::ResponseHeaderValue(response, "Content-Length");
                assert(!has_length && missing_length.len == 0);
            } else {
                let content_length, has_length = W2HttpClient::ResponseHeaderValue(response, "Content-Length");
                if !has_length || content_length != fields[11] {
                    print("ResponseHeaderValue Content-Length at ", fields[0], ": got ", content_length, " present=", has_length, ", want ", fields[11]);
                    assert(false);
                }
            }
            let transfer_encoding, has_transfer_encoding = W2HttpClient::ResponseHeaderValue(response, "Transfer-Encoding");
            assert(!has_transfer_encoding && transfer_encoding.len == 0);
            if fields[0] == "chunked-with-trailer" || fields[0] == "chunked-with-repeated-trailer" ||
                fields[0] == "chunked-lowercase-trailer" || fields[0] == "interim-then-chunked-trailer" ||
                fields[0] == "interim-100-103-then-chunked-trailer" || fields[0] == "chunked-empty-trailer" ||
                fields[0] == "chunked-multiple-declared-trailers" || fields[0] == "chunked-empty-value-trailer" {
                let trailer_declaration, has_trailer_declaration = W2HttpClient::ResponseHeaderValue(response, "Trailer");
                assert(!has_trailer_declaration && trailer_declaration.len == 0);
            }
            if fields[0] == "chunked-and-content-length" {
                let raw_content_length, has_raw_content_length = http::header(response, "Content-Length");
                assert(has_raw_content_length && raw_content_length == "99");
            }
            if fields[13] == "-" {
                if fields[0] == "chunked-empty-trailer" {
                    assert(W2HttpClient::TrailerCount(trailer_fields) == 1);
                    assert(W2HttpClient::TrailerFieldName(trailer_fields, 0) == "X-Empty");
                    assert(W2HttpClient::TrailerFieldValueCount(trailer_fields, 0) == 0);
                } else {
                    assert(W2HttpClient::TrailerCount(trailer_fields) == 0);
                }
            } else {
                let expected_trailers = S::Split(fields[13], ";");
                var unique_names = 0;
                for trailer_index in expected_trailers.len {
                    let trailer_parts = S::Split(expected_trailers[trailer_index], "=");
                    assert(trailer_parts.len == 2);
                    let value = if trailer_parts[1] == "@empty" { "" } else { trailer_parts[1] };
                    var field_index = -1;
                    for candidate in W2HttpClient::TrailerCount(trailer_fields) {
                        if W2HttpClient::TrailerFieldName(trailer_fields, candidate) == trailer_parts[0] {
                            field_index = candidate;
                        }
                    }
                    assert(field_index >= 0);
                    var value_index = 0;
                    var first_occurrence = true;
                    for prior_index in trailer_index {
                        let prior_parts = S::Split(expected_trailers[prior_index], "=");
                        if prior_parts[0] == trailer_parts[0] {
                            first_occurrence = false;
                            value_index++;
                        }
                    }
                    if first_occurrence { unique_names++; }
                    assert(W2HttpClient::TrailerFieldValueAt(trailer_fields, field_index, value_index) == value);
                }
                let declared_extra = if fields[0] == "chunked-multiple-declared-trailers" { 1 } else { 0 };
                assert(W2HttpClient::TrailerCount(trailer_fields) == unique_names + declared_extra);
                for field_index in W2HttpClient::TrailerCount(trailer_fields) {
                    var expected_value_count = 0;
                    for pair_index in expected_trailers.len {
                        let pair_parts = S::Split(expected_trailers[pair_index], "=");
                        if pair_parts[0] == W2HttpClient::TrailerFieldName(trailer_fields, field_index) {
                            expected_value_count++;
                        }
                    }
                    assert(W2HttpClient::TrailerFieldValueCount(trailer_fields, field_index) == expected_value_count);
                }
            }
        }
        read_response_cases++;
    }
    assert(read_response_cases == 45);

    let response_body_boundary_fixture = L::ReadFile("W2/testdata/net_http_response_body_boundary.tsv");
    assert(response_body_boundary_fixture.len > 0);
    let response_body_boundary_lines = S::Split(response_body_boundary_fixture, "\n");
    var response_body_boundary_cases = 0;
    for line_index in response_body_boundary_lines.len {
        let line = response_body_boundary_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 4);
        let first_raw = S::Replace(S::Replace(fields[2], "\\r", "\r"), "\\n", "\n");
        let next_raw = S::Replace(S::Replace(fields[3], "\\r", "\r"), "\\n", "\n");
        let combined_raw = str(first_raw, next_raw);
        var response = http::ClientResponse { .. };
        let result = W2HttpClient::ReadResponse(combined_raw, false, false, 64, response);
        assert(result == http::READ_COMPLETE && response.status == 200 && response.body == fields[1]);
        var next_response = http::ClientResponse { .. };
        let next_result = W2HttpClient::ReadResponse(next_raw, false, false, 64, next_response);
        assert(next_result == http::READ_COMPLETE && next_response.status == 201 && next_response.body == "next");
        response_body_boundary_cases++;
    }
    assert(response_body_boundary_cases == 2);

    let read_response_errors_fixture = L::ReadFile("W2/testdata/net_http_read_response_errors.tsv");
    assert(read_response_errors_fixture.len > 0);
    let read_response_errors_lines = S::Split(read_response_errors_fixture, "\n");
    var read_response_error_cases = 0;
    for line_index in read_response_errors_lines.len {
        let line = read_response_errors_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 6);
        assert(fields[1] == "true" || fields[1] == "false");
        assert(fields[3] == "complete" || fields[3] == "close" || fields[3] == "incomplete" || fields[3] == "malformed");
        let closed = fields[1] == "true";
        let raw: u8[>..] = S::Replace(S::Replace(S::Replace(fields[5], "\\r", "\r"), "\\n", "\n"), "\\t", "\t");
        var response = http::ClientResponse { .. };
        let result = W2HttpClient::ReadResponse(raw, closed, false, 64, response);
        let want_result = if fields[3] == "complete" { http::READ_COMPLETE }
            else if fields[3] == "close" { http::READ_AT_CLOSE }
            else if fields[3] == "incomplete" { http::INCOMPLETE } else { http::READ_MALFORMED };
        if result != want_result {
            print("ReadResponse error fixture ", fields[0], ": result ", result, ", want ", want_result);
            assert(false);
        }
        if fields[3] == "complete" || fields[3] == "close" {
            let want_status = S::AsI(fields[4]);
            if response.status != want_status {
                print("ReadResponse error fixture ", fields[0], ": status ", response.status, ", want ", want_status);
                assert(false);
            }
        }
        read_response_error_cases++;
    }
    assert(read_response_error_cases == 40);

    let invalid_response_header_fixture = L::ReadFile("W2/testdata/net_http_invalid_response_header.tsv");
    assert(invalid_response_header_fixture.len > 0);
    let invalid_response_header_lines = S::Split(invalid_response_header_fixture, "\n");
    var invalid_response_header_cases = 0;
    for line_index in invalid_response_header_lines.len {
        let line = invalid_response_header_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 8);
        let raw: u8[>..] = S::Replace(S::Replace(fields[1], "\\r", "\r"), "\\n", "\n");
        for prefix_len in raw.len {
            var partial_response = http::ClientResponse { .. };
            let partial_result = W2HttpClient::ReadResponse(raw[..prefix_len], false, false, 64, partial_response);
            assert(partial_result == http::INCOMPLETE || partial_result == http::READ_MALFORMED);
        }
        var response = http::ClientResponse { .. };
        let result = W2HttpClient::ReadResponse(raw, false, false, 64, response);
        if result != http::READ_COMPLETE || response.status != 200 {
            print("Invalid response header fixture ", fields[0], ": result ", result, ", status ", response.status);
            assert(false);
        }
        for lookup_index in 0..3 {
            let field_index = 2 + lookup_index * 2;
            if fields[field_index] == "-" { continue; }
            let expected_index = field_index + 1;
            let expected: const u8[:] = if fields[expected_index] == "@absent" { "" } else { fields[expected_index] };
            let got, present = W2HttpClient::ResponseHeaderValue(response, fields[field_index]);
            if fields[expected_index] == "@absent" {
                assert(!present && got.len == 0);
            } else if !present || got != expected {
                print("ResponseHeaderValue(", fields[field_index], ") = ", got, " present=", present, ", want ", expected);
                assert(false);
            }
        }
        invalid_response_header_cases++;
    }
    assert(invalid_response_header_cases == 4);

    let folded_response_header_fixture = L::ReadFile("W2/testdata/net_http_response_header_fold.tsv");
    assert(folded_response_header_fixture.len > 0);
    let folded_response_header_lines = S::Split(folded_response_header_fixture, "\n");
    var folded_response_header_cases = 0;
    for line_index in folded_response_header_lines.len {
        let line = folded_response_header_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 4);
        let raw = S::Replace(S::Replace(S::Replace(fields[1], "\\r", "\r"), "\\n", "\n"), "\\t", "\t");
        var response = http::ClientResponse { .. };
        let result = W2HttpClient::ReadResponse(raw, false, false, 64, response);
        if result != http::READ_COMPLETE || response.status != 200 {
            print("Folded response header fixture ", fields[0], ": result ", result, ", status ", response.status);
            assert(false);
        }
        let got, present = W2HttpClient::ResponseHeaderValue(response, fields[2]);
        if !present || got != fields[3] {
            print("ResponseHeaderValue(", fields[2], ") = ", got, " present=", present, ", want ", fields[3]);
            assert(false);
        }
        folded_response_header_cases++;
    }
    assert(folded_response_header_cases == 3);

    let response_location_fixture = L::ReadFile("W2/testdata/net_http_response_location.tsv");
    assert(response_location_fixture.len > 0);
    let response_location_lines = S::Split(response_location_fixture, "\n");
    var response_location_cases = 0;
    for line_index in response_location_lines.len {
        let line = response_location_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 5);
        let location:    const u8[:] = if fields[1] == "@empty" { "" } else { fields[1] };
        let request_url: const u8[:] = if fields[2] == "@empty" { "" } else { fields[2] };
        var resolved, error_code = W2Http::ResponseLocation(location, request_url);
        if fields[4] == "missing" {
            assert(error_code == 1 && resolved.len == 0);
        } else {
            assert(fields[4] == "ok" && error_code == 0 && resolved == fields[3]);
        }
        response_location_cases++;
    }
    assert(response_location_cases == 12);

    let parse_time_fixture = L::ReadFile("W2/testdata/net_http_parse_time.tsv");
    assert(parse_time_fixture.len > 0);
    let parse_time_lines = S::Split(parse_time_fixture, "\n");
    var parse_time_cases = 0;
    for line_index in parse_time_lines.len {
        let line = parse_time_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 3);
        let value: const u8[:] = if fields[1] == "@empty" { "" } else { fields[1] };
        let unix_seconds, valid = W2Http::ParseHTTPTime(value);
        if fields[2] == "@error" {
            assert(!valid);
        } else {
            assert(valid && T::ToDateTimeStr(unix_seconds) == fields[2]);
        }
        parse_time_cases++;
    }
    assert(parse_time_cases == 16);

    let request_write_fixture = L::ReadFile("W2/testdata/net_http_request_write_head.tsv");
    let request_write_fields_fixture = L::ReadFile("W2/testdata/net_http_request_write_fields.tsv");
    assert(request_write_fixture.len > 0 && request_write_fields_fixture.len > 0);
    let request_write_lines = S::Split(request_write_fixture, "\n");
    let request_write_fields_lines = S::Split(request_write_fields_fixture, "\n");
    var request_write_cases = 0;
    for line_index in request_write_lines.len {
        let line = request_write_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 6);
        let request_method: const u8[:] = if fields[1] == "-" { "" } else { fields[1] };
        let request_host:   u8[>..]     = if fields[3] == "-" { [] } else { S::Replace(S::Replace(fields[3], "\\r", "\r"), "\\n", "\n") };
        let user_agent:     u8[>..]     = if fields[4] == "-" { [] } else { S::Replace(S::Replace(fields[4], "\\r", "\r"), "\\n", "\n") };
        var header_texts = A::NewStringList();
        var name_indices:  i64[>..]  = [];
        var value_indices: i64[>..]  = [];
        var value_present: bool[>..] = [];
        for field_line_index in request_write_fields_lines.len {
            let field_line = request_write_fields_lines[field_line_index];
            if field_line.len == 0 || field_line[0] == '#' { continue; }
            let field_parts = S::Split(field_line, "|");
            assert(field_parts.len == 3);
            if field_parts[0] != fields[0] { continue; }
            let field_value: u8[>..] = if field_parts[2] == "@empty" || field_parts[2] == "@nil-values" || field_parts[2] == "@empty-list" { "" }
                else { field_parts[2] };
            name_indices.push(A::StringListLen(header_texts));
            A::StringListPush(header_texts, field_parts[1]);
            value_indices.push(A::StringListLen(header_texts));
            A::StringListPush(header_texts, field_value);
            value_present.push(field_parts[2] != "@nil-values" && field_parts[2] != "@empty-list");
        }
        var header_fields: W2Http::HeaderField[>..] = [];
        for field_index in name_indices.len {
            header_fields.push(W2Http::HeaderField {
                Name:     A::StringListAt(header_texts, name_indices[field_index]),
                Value:    A::StringListAt(header_texts, value_indices[field_index]),
                HasValue: value_present[field_index],
            });
        }
        var request_buf: u8[>..] = [];
        W2Http::WriteRequestHead(request_buf, request_method, fields[2], request_host, user_agent, header_fields);
        let expected = S::Replace(fields[5], "\\r\\n", "\r\n");
        if request_buf != expected {
            print("Request.Write head mismatch for ", fields[0], ": got ", request_buf, ", want ", expected);
        }
        assert(request_buf == expected);
        request_write_cases++;
    }
    assert(request_write_cases == 16);

    let request_body_fixture = L::ReadFile("W2/testdata/net_http_request_write_body.tsv");
    assert(request_body_fixture.len > 0);
    let request_body_lines = S::Split(request_body_fixture, "\n");
    var request_body_cases = 0;
    for line_index in request_body_lines.len {
        let line = request_body_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 11);
        var request_lines:   u8[>..] = [];
        var request_payload: u8[>..] = [];
        var request = http::ClientRequest { lines: request_lines, payload: request_payload };
        if fields[3] != "-" { request.media = fields[3]; }
        if fields[4] != "-" { http::header(request, fields[4], fields[5]); }
        if fields[6] != "-" && fields[6] != "@empty" { request.payload.append(fields[6]); }
        let expected_body = if fields[6] == "-" || fields[6] == "@empty" { "" } else { fields[6] };
        if fields[8] == "refused" {
            assert(request.refused == "header");
        } else {
            assert(request.refused.len == 0);
        }
        let url, url_ok = http::parse_url(fields[2]);
        assert(url_ok);
        if fields[8] != "refused" {
            var request_wire: u8[>..] = [];
            http::write_request(request_wire, fields[1], url, request);
            let request_head_end = find(request_wire, "\r\n\r\n");
            assert(request_head_end >= 0);
            let request_head = request_wire[..request_head_end + 2];
            let request_body = request_wire[request_head_end + 4..];
            if fields[8] == "none" {
                assert(find(request_head, "\r\nContent-Length: ") < 0);
                assert(find(request_head, "\r\nTransfer-Encoding: ") < 0);
            } else if fields[8] == "chunked" {
                assert(find(request_head, "\r\nTransfer-Encoding: chunked\r\n") >= 0);
                assert(find(request_head, "\r\nContent-Length: ") < 0);
            } else {
                assert(starts_with(fields[8], "length:"));
                let expected_length = fields[8][7..];
                assert(find(request_head, str("\r\nContent-Length: ", expected_length, "\r\n")) >= 0);
                assert(find(request_head, "\r\nTransfer-Encoding: ") < 0);
            }
            assert(request_body == expected_body);
            if fields[3] != "-" { assert(find(request_head, str("\r\nContent-Type: ", fields[3], "\r\n")) >= 0); }
            if fields[4] != "-" { assert(find(request_head, str("\r\n", fields[4], ": ", fields[5], "\r\n")) >= 0); }
        }

        var w2_fields: W2Http::HeaderField[>..] = [];
        if fields[3] != "-" {
            w2_fields.push(W2Http::HeaderField { Name: "Content-Type", Value: fields[3], HasValue: true });
        }
        if fields[4] != "-" {
            w2_fields.push(W2Http::HeaderField { Name: fields[4], Value: fields[5], HasValue: true });
        }
        var w2_wire: u8[>..] = [];
        W2Http::WriteRequest(w2_wire, fields[1], url.target, url.authority, "Go-http-client/1.1", w2_fields, expected_body, fields[9] == "chunked");
        let w2_head_end = find(w2_wire, "\r\n\r\n");
        assert(w2_head_end >= 0);
        let w2_head = w2_wire[..w2_head_end + 2];
        let w2_body = w2_wire[w2_head_end + 4..];
        if fields[9] == "none" {
            assert(find(w2_head, "\r\nContent-Length: ") < 0);
            assert(find(w2_head, "\r\nTransfer-Encoding: ") < 0);
        } else if fields[9] == "chunked" {
            assert(find(w2_head, "\r\nTransfer-Encoding: chunked\r\n") >= 0);
            assert(find(w2_head, "\r\nContent-Length: ") < 0);
            let expected_chunk_body: u8[>..] = if expected_body.len == 0 { "0\r\n\r\n" }
                else { str(fields[10], "\r\n", expected_body, "\r\n0\r\n\r\n") };
            assert(w2_body == expected_chunk_body);
        } else {
            assert(starts_with(fields[9], "length:"));
            let expected_length = fields[9][7..];
            assert(find(w2_head, str("\r\nContent-Length: ", expected_length, "\r\n")) >= 0);
            assert(find(w2_head, "\r\nTransfer-Encoding: ") < 0);
            assert(w2_body == expected_body);
        }
        if fields[3] != "-" { assert(find(w2_head, str("\r\nContent-Type: ", fields[3], "\r\n")) >= 0); }
        if fields[4] != "-" && fields[4] != "Content-Length" && fields[4] != "Transfer-Encoding" {
            assert(find(w2_head, str("\r\n", fields[4], ": ", fields[5], "\r\n")) >= 0);
        }
        request_body_cases++;
    }
    assert(request_body_cases == 12);

    let request_write_close_fixture = L::ReadFile("W2/testdata/net_http_request_write_close.tsv");
    assert(request_write_close_fixture.len > 0);
    let request_write_close_lines = S::Split(request_write_close_fixture, "\n");
    var request_write_close_cases = 0;
    for line_index in request_write_close_lines.len {
        let line = request_write_close_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 8);
        let url, url_ok = http::parse_url(fields[2]);
        assert(url_ok);
        let body: const u8[:] = if fields[4] == "-" || fields[4] == "@empty" { "" } else { fields[4] };
        let chunked = fields[5] == "true";
        let close_connection = fields[3] == "true";
        let want_request = S::Replace(fields[6], "\\r\\n", "\r\n");
        var request_wire: u8[>..] = [];
        W2Http::WriteRequestWithClose(
            request_wire, fields[1], url.target, url.authority, "Go-http-client/1.1", [], body, chunked, close_connection,
        );
        assert(request_wire == want_request);

        let scheme: const u8[:] = if url.secure { "https" } else { "http" };
        let want_proxy = S::Replace(fields[7], "\\r\\n", "\r\n");
        var proxy_wire: u8[>..] = [];
        let proxy_ok = W2Http::WriteProxyRequestWithClose(
            proxy_wire, fields[1], scheme, url.target, url.authority, "Go-http-client/1.1", [], body, chunked, false, close_connection,
        );
        assert(proxy_ok && proxy_wire == want_proxy);
        request_write_close_cases++;
    }
    assert(request_write_close_cases == 5);

    let request_proxy_fixture = L::ReadFile("W2/testdata/net_http_request_write_proxy.tsv");
    assert(request_proxy_fixture.len > 0);
    let request_proxy_lines = S::Split(request_proxy_fixture, "\n");
    var request_proxy_cases = 0;
    for line_index in request_proxy_lines.len {
        let line = request_proxy_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 11);
        let url, url_ok = http::parse_url(fields[2]);
        assert(url_ok);
        var host: u8[>..] = if fields[3] == "-" { str(url.authority) } else { S::Replace(S::Replace(fields[3], "\\r", "\r"), "\\n", "\n") };
        let expected_body: const u8[:] = if fields[4] == "-" || fields[4] == "@empty" { "" } else { fields[4] };
        let proxy_scheme:  const u8[:] = if fields[7] == "none" { "" } else if url.secure { "https" } else { "http" };
        var proxy_fields: W2Http::HeaderField[>..] = [];
        var proxy_wire:   u8[>..]                  = [];
        let proxy_ok = W2Http::WriteProxyRequest(
            proxy_wire, fields[1], proxy_scheme, url.target,
            host, "Go-http-client/1.1", proxy_fields, expected_body, fields[5] == "chunked", fields[8] == "true",
        );
        if fields[9] == "invalid-host" {
            assert(!proxy_ok && proxy_wire.len == 0);
            request_proxy_cases++;
            continue;
        }
        assert(proxy_ok);
        let request_line_end = find(proxy_wire, "\r\n");
        assert(request_line_end >= 0);
        assert(proxy_wire[..request_line_end] == fields[10]);
        let proxy_head_end = find(proxy_wire, "\r\n\r\n");
        assert(proxy_head_end >= 0);
        let proxy_head = proxy_wire[..proxy_head_end + 2];
        let proxy_body = proxy_wire[proxy_head_end + 4..];
        assert(find(proxy_head, str("\r\nHost: ", host, "\r\n")) >= 0);
        if fields[5] == "none" {
            assert(find(proxy_head, "\r\nContent-Length: ") < 0);
            assert(find(proxy_head, "\r\nTransfer-Encoding: ") < 0);
            assert(proxy_body.len == 0);
        } else if fields[5] == "chunked" {
            assert(find(proxy_head, "\r\nTransfer-Encoding: chunked\r\n") >= 0);
            assert(find(proxy_head, "\r\nContent-Length: ") < 0);
            let expected_chunk_body: u8[>..] = if expected_body.len == 0 { "0\r\n\r\n" }
                else { str(fields[6], "\r\n", expected_body, "\r\n0\r\n\r\n") };
            assert(proxy_body == expected_chunk_body);
        } else {
            assert(starts_with(fields[5], "length:"));
            let expected_length = fields[5][7..];
            assert(find(proxy_head, str("\r\nContent-Length: ", expected_length, "\r\n")) >= 0);
            assert(find(proxy_head, "\r\nTransfer-Encoding: ") < 0);
            assert(proxy_body == expected_body);
        }
        request_proxy_cases++;
    }
    assert(request_proxy_cases == 10);

    let multipart_file_fixture = L::ReadFile("W2/testdata/net_http_multipart_file_parity.tsv");
    assert(multipart_file_fixture.len > 0);
    let multipart_file_lines = S::Split(multipart_file_fixture, "\n");
    var multipart_file_cases = 0;
    for line_index in multipart_file_lines.len {
        let line = multipart_file_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 7);
        let request_text = str(
            "POST /upload HTTP/1.1\r\nHost: example.test\r\nContent-Type: ", fields[0], "\r\n\r\n",
        );
        let req, status = http::parse(request_text);
        assert(status == 200);
        let body = S::Replace(fields[2], "\\r\\n", "\r\n");
        var file = W2::UploadedFile { .. };
        let got = W2::RequestMultipartFile(req, body, fields[1], file);
        let want = fields[3] == "true";
        assert(got == want);
        if want {
            assert(file.FileName == fields[4]);
            assert(file.Mime == fields[5]);
            assert(file.Content == fields[6]);
            assert(file.Size == fields[6].len);
        } else {
            assert(file.FileName.len == 0 && file.Mime.len == 0);
            assert(file.Content.len == 0 && file.Size == 0);
        }
        multipart_file_cases++;
    }
    assert(multipart_file_cases == 10);

    let multipart_request_fixture = L::ReadFile("W2/testdata/net_http_multipart_request_parity.tsv");
    assert(multipart_request_fixture.len > 0);
    let multipart_request_lines = S::Split(multipart_request_fixture, "\n");
    var multipart_request_cases = 0;
    for line_index in multipart_request_lines.len {
        let line = multipart_request_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 14);
        let request_text = str(
            fields[0], " ", fields[1], " HTTP/1.1\r\nHost: example.test\r\nContent-Type: ", fields[2], "\r\n\r\n",
        );
        let req, status = http::parse(request_text);
        assert(status == 200);
        let body = S::Replace(fields[3], "\\r\\n", "\r\n");

        let form_value, form_found = W2Http::RequestFormValue(req, body, fields[4]);
        let post_form_value, post_form_found = W2Http::RequestPostFormValue(req, body, fields[4]);
        let expected_form_value = if fields[6] == "@empty" || fields[6] == "-" { "" } else { fields[6] };
        let expected_post_form_value = if fields[8] == "@empty" || fields[8] == "-" { "" } else { fields[8] };
        assert(form_found == (fields[5] == "true"));
        assert(form_value == expected_form_value);
        assert(post_form_found == (fields[7] == "true"));
        assert(post_form_value == expected_post_form_value);

        var file = W2::UploadedFile { .. };
        let file_found = W2::RequestMultipartFile(req, body, fields[9], file);
        assert(file_found == (fields[10] == "true"));
        if file_found {
            assert(file.FileName == fields[11]);
            assert(file.Mime == fields[12]);
            assert(file.Content == fields[13]);
            assert(file.Size == fields[13].len);
        } else {
            assert(file.FileName.len == 0 && file.Mime.len == 0);
            assert(file.Content.len == 0 && file.Size == 0);
        }
        multipart_request_cases++;
    }
    assert(multipart_request_cases == 4);

    let client_redirect_fixture = L::ReadFile("W2/testdata/net_http_client_redirect_policy.tsv");
    assert(client_redirect_fixture.len > 0);
    let client_redirect_lines = S::Split(client_redirect_fixture, "\n");
    var client_redirect_cases = 0;
    for line_index in client_redirect_lines.len {
        let line = client_redirect_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 7);
        let status = S::AsI(fields[2]);
        let body_present = fields[3] == "true";
        let next_method, follows, replays_body = W2HttpClient::RedirectBehavior(fields[1], status, body_present);
        assert(next_method == fields[4]);
        assert(follows == (fields[5] == "true"));
        assert(replays_body == (fields[6] == "true"));
        client_redirect_cases++;
    }
    assert(client_redirect_cases == 45);

    let sensitive_header_fixture = L::ReadFile("W2/testdata/net_http_client_redirect_sensitive_headers.tsv");
    assert(sensitive_header_fixture.len > 0);
    let sensitive_header_lines = S::Split(sensitive_header_fixture, "\n");
    var sensitive_header_cases = 0;
    for line_index in sensitive_header_lines.len {
        let line = sensitive_header_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 3);
        let initial_url = fields[0];
        let destination_url = fields[1];
        assert(W2HttpClient::ShouldCopySensitiveHeaders(initial_url, destination_url) == (fields[2] == "true"));
        sensitive_header_cases++;
    }
    assert(sensitive_header_cases == 18);

    let referer_fixture = L::ReadFile("W2/testdata/net_http_client_redirect_referer.tsv");
    assert(referer_fixture.len > 0);
    let referer_lines = S::Split(referer_fixture, "\n");
    var referer_cases = 0;
    for line_index in referer_lines.len {
        let line = referer_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 4);
        let explicit: const u8[:] = if fields[2] == "@empty" { "" } else { fields[2] };
        let expected: const u8[:] = if fields[3] == "@empty" { "" } else { fields[3] };
        let got, has_got = W2HttpClient::RedirectReferer(fields[0], fields[1], explicit);
        assert(has_got == (expected.len > 0));
        assert(got == expected);
        referer_cases++;
    }
    assert(referer_cases == 14);

    let after_downgrade, has_after_downgrade = W2HttpClient::RedirectReferer(
        "https://start.example/start", "http://middle.example/path", "",
    );
    assert(!has_after_downgrade && after_downgrade.len == 0);
    let after_upgrade, has_after_upgrade = W2HttpClient::RedirectReferer(
        "http://middle.example/path", "https://final.example/done", "",
    );
    assert(has_after_upgrade && after_upgrade == "http://middle.example/path");
    let explicit_after_downgrade, has_explicit_after_downgrade = W2HttpClient::RedirectReferer(
        "https://start.example/start", "http://middle.example/path", "https://caller.example/original",
    );
    assert(has_explicit_after_downgrade && explicit_after_downgrade == "https://caller.example/original");
    let explicit_after_upgrade, has_explicit_after_upgrade = W2HttpClient::RedirectReferer(
        "http://middle.example/path", "https://final.example/done", "https://caller.example/original",
    );
    assert(has_explicit_after_upgrade && explicit_after_upgrade == "https://caller.example/original");
}
