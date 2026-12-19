import std;
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import json;
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import L from "../L";
import M from "../M";
import S from "../S";
import X from "../X";
import W2 from "../W2";
import W2Http from "./http";

fn posts_format_fixture_value(value: const u8[:]) -> u8[>..] {
    if value == "@empty@" { return []; }
    if value.len >= 3 && value[0] == '@' && value[1] == 'x' && value[value.len - 1] == '@' {
        return S::Repeat("x", S::ToI(value[2..value.len - 1]));
    }
    return str(value);
}

fn posts_format_fixture_expected(value: const u8[:]) -> u8[>..] {
    var result: u8[>..] = str(value);
    let inline_truncated = S::Replace(result, "@x64...@", str(S::Repeat("x", 64), "..."));
    result = copy(inline_truncated);
    let inline_exact = S::Replace(result, "@x64@", S::Repeat("x", 64));
    result = copy(inline_exact);
    let newline_exact = S::Replace(result, "@x65@", S::Repeat("x", 65));
    result = copy(newline_exact);
    let newline_truncated = S::Replace(result, "@x4096...@", str(S::Repeat("x", 4096), "..."));
    result = copy(newline_truncated);
    let stars = S::Replace(result, "@stars65@", S::Repeat("*", 65));
    result = copy(stars);
    let long_stars = S::Replace(result, "@stars4097@", S::Repeat("*", 4097));
    result = copy(long_stars);
    let empty = S::Replace(result, "@empty@", "");
    result = copy(empty);
    let newline = S::Replace(result, "\\n", "\n");
    result = copy(newline);
    let tab = S::Replace(result, "\\t", "\t");
    return copy(tab);
}

fn main() {
    let fixture = L::ReadFile("W/posts_bool_parity.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line in lines {
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 2);
        let value = if fields[0] == "@empty@" { "" } else { fields[0] };
        assert(W2::PostsGetBool(value) == (fields[1] == "true"));
        cases++;
    }
    assert(cases == 9);
    print("Gotro Goose W.Posts.GetBool parity: ok");

    let json_fixture = L::ReadFile("W/posts_json_parity.tsv");
    assert(json_fixture.len > 0);
    let json_lines = S::Split(json_fixture, "\n");
    var json_cases = 0;
    for line in json_lines {
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 4);
        let source: u8[>..] = if fields[1] == "@empty@" { "" } else { fields[1] };
        let want_valid = fields[2] == "true";
        var encoded: u8[>..] = [];
        var valid = false;
        if fields[0] == "map" {
            let value, ok = W2::PostsGetJsonMap(source);
            valid = ok;
            let json_value, json_ok = X::AnyToJson(value);
            if json_ok { encoded.append(json_value); }
            assert(json_ok);
        } else if fields[0] == "strarr" {
            let value, ok = W2::PostsGetJsonStrArr(source);
            valid = ok;
            encoded.append(A::ToJson(value));
        } else if fields[0] == "intarr" {
            let value, ok = W2::PostsGetJsonIntArr(source);
            valid = ok;
            encoded.append(A::ToJson(value));
        } else if fields[0] == "objarr" {
            let value, ok = W2::PostsGetJsonObjArr(source);
            valid = ok;
            let json_value, json_ok = X::AnyToJson(value);
            if json_ok { encoded.append(json_value); }
            assert(json_ok);
        } else { assert(false); }
        assert(valid == want_valid);
        if encoded != fields[3] {
            print("W.Posts JSON fixture mismatch: helper=", fields[0], " input=", source, " actual=", encoded, " expected=", fields[3]);
        }
        assert(encoded == fields[3]);
        json_cases++;
    }
    assert(json_cases == 32);
    print("Gotro Goose W.Posts JSON helper parity: ok");

    let fields_fixture = L::ReadFile("W/posts_fields_parity.tsv");
    assert(fields_fixture.len > 0);
    let fields_lines = S::Split(fields_fixture, "\n");
    var fields_cases = 0;
    for line in fields_lines {
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 5);
        let content_type = fields[1];
        let content_header: u8[>..] = if content_type.len == 0 { "" } else { str("Content-Type: ", content_type, "\r\n") };
        let req_text = str(
            fields[0], " /posts HTTP/1.1\r\nHost: example.test\r\n", content_header, "\r\n",
        );
        let req, status = http::parse(req_text);
        assert(status == 200);
        let body = S::Replace(fields[2], "\\r\\n", "\r\n");
        let value, valid = W2Http::RequestPostFields(req, body);
        assert(valid == (fields[3] == "true"));
        let encoded, encoded_valid = X::AnyToJson(value);
        assert(encoded_valid && encoded == fields[4]);
        fields_cases++;
    }
    assert(fields_cases == 6);
    let cached_post_req, cached_post_status = http::parse(
        "POST /posts HTTP/1.1\r\nHost: example.test\r\nContent-Type: application/x-www-form-urlencoded\r\n\r\n",
    );
    assert(cached_post_status == 200);
    var post_cache = W2::RequestPostFieldsCache { .. };
    assert(W2::RequestPostFieldsCacheInit(cached_post_req, "name=original", post_cache));
    assert(X::AnyMapGetStringValue(post_cache.Values, "name") == "original");
    let caller_post_value = X::AnyString("caller");
    assert(X::AnyMapSetString(post_cache.Values, "name", caller_post_value));
    assert(W2::RequestPostFieldsCacheInit(cached_post_req, "name=request-changed", post_cache));
    assert(X::AnyMapGetStringValue(post_cache.Values, "name") == "caller");
    let args_fixture = L::ReadFile("W/posts_args_parity.tsv");
    assert(args_fixture.len > 0);
    let args_lines = S::Split(args_fixture, "\n");
    var args_cases = 0;
    for line in args_lines {
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 5);
        let args_req, args_status = http::parse(
            "POST /posts HTTP/1.1\r\nHost: example.test\r\nContent-Type: application/x-www-form-urlencoded\r\n\r\n",
        );
        assert(args_status == 200);
        let first, found = W2Http::RequestPostArg(args_req, fields[0], fields[1]);
        assert(found == (fields[2] == "true"));
        let want_first = if fields[3] == "@empty@" || fields[3] == "@absent@" { "" } else { fields[3] };
        assert(first == want_first);
        let values = W2Http::RequestPostArgValues(args_req, fields[0], fields[1]);
        if fields[4] == "-" {
            assert(A::StringListLen(values) == 0);
        } else {
            let expected_values = S::Split(fields[4], ",");
            assert(A::StringListLen(values) == expected_values.len);
            for value_index in expected_values.len {
                let expected = if expected_values[value_index] == "@empty@" { "" } else { expected_values[value_index] };
                assert(A::StringListAt(values, value_index) == expected);
            }
        }
        args_cases++;
    }
    assert(args_cases == 7);
    let get_args_req, get_args_status = http::parse(
        "GET /posts?name=query HTTP/1.1\r\nHost: example.test\r\nContent-Type: application/x-www-form-urlencoded\r\n\r\n",
    );
    assert(get_args_status == 200);
    let get_arg, get_arg_found = W2Http::RequestPostArg(get_args_req, "name=body&name=again", "name");
    assert(get_arg_found && get_arg == "body");
    let get_arg_values = W2Http::RequestPostArgValues(get_args_req, "name=body&name=again", "name");
    assert(A::StringListLen(get_arg_values) == 2);
    assert(A::StringListAt(get_arg_values, 0) == "body");
    assert(A::StringListAt(get_arg_values, 1) == "again");
    let query_only_arg, query_only_found = W2Http::RequestPostArg(get_args_req, "", "name");
    assert(!query_only_found && query_only_arg.len == 0);
    let text_args_req, text_args_status = http::parse(
        "POST /posts HTTP/1.1\r\nHost: example.test\r\nContent-Type: text/plain\r\n\r\n",
    );
    assert(text_args_status == 200);
    let text_arg, text_arg_found = W2Http::RequestPostArg(text_args_req, "name=body", "name");
    assert(!text_arg_found && text_arg.len == 0);
    let typed_post_fixture = L::ReadFile("W/posts_typed_parity.tsv");
    assert(typed_post_fixture.len > 0);
    let typed_post_lines = S::Split(typed_post_fixture, "\n");
    var typed_post_cases = 0;
    for line in typed_post_lines {
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 7);
        let typed_post_req, typed_post_status = http::parse(
            "POST /posts HTTP/1.1\r\nHost: example.test\r\nContent-Type: application/x-www-form-urlencoded\r\n\r\n",
        );
        assert(typed_post_status == 200);
        assert(W2Http::RequestPostArgBool(typed_post_req, fields[0], fields[1]) == (fields[2] == "true"));
        let uint_value, uint_ok = W2Http::RequestPostArgUint(typed_post_req, fields[0], fields[1]);
        let want_uint = S::ToI(fields[3]);
        let want_uint_ok = fields[4] == "true";
        assert(uint_value == want_uint && uint_ok == want_uint_ok);
        let uint_zero = W2Http::RequestPostArgUintOrZero(typed_post_req, fields[0], fields[1]);
        let want_uint_zero = if want_uint_ok { want_uint } else { 0 };
        assert(uint_zero == want_uint_zero);
        let ufloat_value, ufloat_ok = W2Http::RequestPostArgUfloat(typed_post_req, fields[0], fields[1]);
        let want_ufloat = S::ToF(fields[5]);
        let want_ufloat_ok = fields[6] == "true";
        assert(ufloat_value == want_ufloat && ufloat_ok == want_ufloat_ok);
        let ufloat_zero = W2Http::RequestPostArgUfloatOrZero(typed_post_req, fields[0], fields[1]);
        let want_ufloat_zero = if want_ufloat_ok { want_ufloat } else { 0.0 };
        assert(ufloat_zero == want_ufloat_zero);
        typed_post_cases++;
    }
    assert(typed_post_cases == 28);
    print("Gotro Goose W.Posts.FromContext parity: ok");

    let format_fixture = L::ReadFile("W/posts_format_parity.tsv");
    assert(format_fixture.len > 0);
    let format_lines = S::Split(format_fixture, "\n");
    var format_cases = 0;
    for line in format_lines {
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "\t");
        assert(fields.len == 4);
        var builder = X::AnyMapBegin();
        if fields[1] != "@empty@" {
            let entries = S::Split(fields[1], ";");
            for entry in entries {
                let equals = find(entry, "=");
                assert(equals >= 0);
                let key = entry[..equals];
                let value = posts_format_fixture_value(entry[equals + 1..]);
                var any_value = X::AnyString(value);
                assert(X::AnyMapAppendString(builder, key, any_value));
            }
        }
        var values = X::AnyMapFinish(builder);
        let inline, inline_valid = W2::PostsString(values);
        let inline_want = posts_format_fixture_expected(fields[2]);
        if !inline_valid || inline != inline_want {
            print("W.Posts.String fixture mismatch: case=", fields[0], " actual=", inline, " expected=", inline_want);
        }
        assert(inline_valid && inline == inline_want);

        let newline, newline_valid = W2::PostsNewlineString(values);
        let newline_want = posts_format_fixture_expected(fields[3]);
        if !newline_valid || newline != newline_want {
            print("W.Posts.NewlineString fixture mismatch: case=", fields[0], " actual=", newline, " expected=", newline_want);
        }
        assert(newline_valid && newline == newline_want);
        format_cases++;
    }
    assert(format_cases == 10);
    print("Gotro Goose W.Posts formatting parity: ok");
}
