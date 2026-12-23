import std;
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import tls from "github.com/kaitk/goose-tls@v0.0.6";
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import L from "../L";
import S from "../S";
import T from "../T";
import X from "../X";
import W2Http from "./http";
import W2HttpCookieJar from "./http/cookiejar";
import W2HttpClient from "./http/client";
import IDNAUnicode from "./http/client/idnaunicode";
import W2HttpGzip from "./http/gzip";

fn main() {
    assert(W2Http::w2_http_cookie_max_from_godebug("") == 3000);
    assert(W2Http::w2_http_cookie_max_from_godebug("other=1") == 3000);
    assert(W2Http::w2_http_cookie_max_from_godebug("httpcookiemaxnum=2") == 2);
    assert(W2Http::w2_http_cookie_max_from_godebug("httpcookiemaxnum=2,httpcookiemaxnum=4") == 4);
    assert(W2Http::w2_http_cookie_max_from_godebug("httpcookiemaxnum=0") == 0);
    assert(W2Http::w2_http_cookie_max_from_godebug("httpcookiemaxnum=-1") == -1);
    assert(W2Http::w2_http_cookie_max_from_godebug("httpcookiemaxnum=+2#all") == 2);
    assert(W2Http::w2_http_cookie_max_from_godebug("httpcookiemaxnum=bad") == 3000);
    assert(W2Http::w2_http_cookie_max_from_godebug("httpcookiemaxnum=9223372036854775808") == 3000);

    var debug: u8[>..] = [];
    env("GODEBUG", debug);
    let max_cookies = W2Http::w2_http_cookie_max_from_godebug(debug);
    assert(debug == "" || debug == "httpcookiemaxnum=1" || debug == "httpcookiemaxnum=2" ||
        debug == "httpcookiemaxnum=0" || debug == "httpcookiemaxnum=-1" ||
        debug == "httpcookiemaxnum=invalid" || debug == "httpcookiemaxnum=1,httpcookiemaxnum=0");
    let allow_one = max_cookies == 0 || max_cookies >= 1;
    let allow_two = max_cookies == 0 || max_cookies >= 2;
    assert(W2Http::CookieNumWithinMax(1) == allow_one);
    assert(W2Http::CookieNumWithinMax(2) == allow_two);
    assert(W2Http::CookieNumWithinMax(0) == (max_cookies == 0 || max_cookies >= 0));
    let expected_one_error = if allow_one { 0 } else { 5 };
    let expected_one_len = if allow_one { 3 } else { 0 };
    let expected_two_error = if allow_two { 0 } else { 5 };
    let expected_two_len = if allow_two { 6 } else { 0 };
    let expected_two_response_len = if allow_two { 2 } else { 0 };

    let parsed, parse_error = W2Http::ParseCookie("a=1");
    assert(parse_error == expected_one_error);
    assert(A::StringListLen(parsed) == expected_one_len);
    let too_many_parsed, too_many_error = W2Http::ParseCookie("a=1; b=2");
    assert(too_many_error == expected_two_error);
    assert(A::StringListLen(too_many_parsed) == expected_two_len);

    let request, request_status = http::parse(
        "GET / HTTP/1.1\r\nHost: example.test\r\nCookie: a=1; b=2\r\n\r\n",
    );
    assert(request_status == 200);
    var request_cookies = W2Http::RequestCookies(request);
    assert(A::StringListLen(request_cookies) == expected_two_len);

    var response_cookie_values: const u8[:][>..] = [];
    response_cookie_values.push("a=1");
    response_cookie_values.push("b=2");
    var response_cookies = W2Http::ResponseCookieLines(copy(response_cookie_values));
    assert(A::StringListLen(response_cookies) == expected_two_response_len);

    var response = http::ClientResponse { .. };
    let response_status = W2HttpClient::ReadResponse(
        "HTTP/1.1 200 OK\r\nSet-Cookie: a=1\r\nSet-Cookie: b=2\r\nContent-Length: 0\r\n\r\n",
        false,
        false,
        1024,
        response,
    );
    assert(response_status == http::READ_COMPLETE);
    assert(W2HttpClient::ResponseCookieLines(response).len == expected_two_response_len);
    print("Gotro Goose W2 cookie GODEBUG test: ok");
}
