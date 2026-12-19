import std;
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import L from "../L";
import S from "../S";
import X from "../X";
import W2Http from "./http";

fn fixture_arg_value(value: const u8[:]) -> const u8[:] {
    if value == "@empty@" { return ""; }
    return value;
}

fn main() {
    let fixture = L::ReadFile("W/args_mutation_parity.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line in lines {
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 6);
        var args = W2Http::Args { .. };
        W2Http::ArgsInit(args);
        W2Http::ArgsParse(args, fields[0]);
        assert(W2Http::ArgsLen(args) == S::ToI(fields[1]));
        let keys = S::Split(fields[2], ",");
        let values = S::Split(fields[3], ",");
        assert(keys.len == values.len && keys.len == W2Http::ArgsLen(args));
        for index in keys.len {
            assert(W2Http::ArgsKeyAt(args, index) == fixture_arg_value(keys[index]));
            assert(W2Http::ArgsValueAt(args, index) == fixture_arg_value(values[index]));
            assert(W2Http::ArgsHasValueAt(args, index) == (fields[4][index] == '1'));
        }
        assert(W2Http::ArgsString(args) == fields[5]);
        cases++;
    }
    assert(cases == 4);

    var args = W2Http::Args { .. };
    W2Http::ArgsInit(args);
    W2Http::ArgsParse(args, "a=first&flag&empty=&a=second&=x&&");
    W2Http::ArgsAdd(args, "a", "third");
    W2Http::ArgsSet(args, "a", "updated");
    assert(W2Http::ArgsString(args) == "a=updated&flag&empty=&a=second&=x&a=third");
    let duplicate_values = W2Http::ArgsPeekMulti(args, "a");
    assert(A::StringListLen(duplicate_values) == 3);
    assert(A::StringListAt(duplicate_values, 0) == "updated");
    assert(A::StringListAt(duplicate_values, 1) == "second");
    assert(A::StringListAt(duplicate_values, 2) == "third");
    W2Http::ArgsSetNoValue(args, "empty");
    W2Http::ArgsAddNoValue(args, "bare");
    W2Http::ArgsSet(args, "flag", "on");
    W2Http::ArgsDel(args, "a");
    assert(W2Http::ArgsString(args) == "flag=on&empty&=x&bare");
    assert(W2Http::ArgsHas(args, "empty"));
    let empty_value, empty_has_value, empty_found = W2Http::ArgsPeekEntry(args, "empty");
    assert(empty_found && !empty_has_value && empty_value.len == 0);
    let flag_values = W2Http::ArgsPeekMulti(args, "flag");
    assert(A::StringListLen(flag_values) == 1 && A::StringListAt(flag_values, 0) == "on");
    var copied = W2Http::Args { .. };
    W2Http::ArgsInit(copied);
    W2Http::ArgsCopyTo(args, copied);
    W2Http::ArgsAdd(args, "source-only", "1");
    W2Http::ArgsSet(copied, "flag", "copy");
    assert(W2Http::ArgsString(copied) == "flag=copy&empty&=x&bare");
    assert(W2Http::ArgsString(args) == "flag=on&empty&=x&bare&source-only=1");
    W2Http::ArgsCopyTo(args, args);
    assert(W2Http::ArgsString(args) == "flag=on&empty&=x&bare&source-only=1");
    W2Http::ArgsReset(args);
    assert(W2Http::ArgsLen(args) == 0 && W2Http::ArgsString(args).len == 0);
    W2Http::ArgsAdd(args, "stale", "value");
    W2Http::ArgsParse(args, "");
    assert(W2Http::ArgsLen(args) == 0);
    W2Http::ArgsSet(args, "fresh", "value");
    W2Http::ArgsSetNoValue(args, "bare");
    let missing_value, missing_found = W2Http::ArgsPeek(args, "missing");
    assert(!missing_found && missing_value.len == 0);
    W2Http::ArgsDel(args, "missing");
    assert(W2Http::ArgsString(args) == "fresh=value&bare");
    W2Http::ArgsDel(args, "fresh");
    assert(W2Http::ArgsString(args) == "bare");

    let query_req, query_status = http::parse(
        "GET /path?q=first&flag&empty=&q=second&=x HTTP/1.1\r\nHost: example.test\r\n\r\n",
    );
    assert(query_status == 200);
    var query_args = W2Http::Args { .. };
    W2Http::RequestQueryArgs(query_req, query_args);
    assert(W2Http::ArgsString(query_args) == "q=first&flag&empty=&q=second&=x");
    let form_req, form_status = http::parse(
        "GET /path?q=query HTTP/1.1\r\nHost: example.test\r\nContent-Type: application/x-www-form-urlencoded\r\n\r\n",
    );
    assert(form_status == 200);
    var post_args = W2Http::Args { .. };
    W2Http::RequestPostArgs(form_req, "q=body&flag&empty=", post_args);
    assert(W2Http::ArgsString(post_args) == "q=body&flag&empty=");
    let text_req, text_status = http::parse(
        "POST /path HTTP/1.1\r\nHost: example.test\r\nContent-Type: text/plain\r\n\r\n",
    );
    assert(text_status == 200);
    var no_args = W2Http::Args { .. };
    W2Http::RequestPostArgs(text_req, "q=ignored", no_args);
    assert(W2Http::ArgsLen(no_args) == 0);
    print("Gotro Goose mutable Args parity: ok");
}
