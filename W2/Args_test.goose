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

fn args_test_compare_bytes(left: const u8[:], right: const u8[:]) -> i64 {
    let common = if left.len < right.len { left.len } else { right.len };
    for index in common {
        if left[index] < right[index] { return -1; }
        if left[index] > right[index] { return 1; }
    }
    if left.len < right.len { return -1; }
    if left.len > right.len { return 1; }
    return 0;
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
        var visited = 0;
        W2Http::ArgsVisitAll(args) { key, value =>
            assert(key == fixture_arg_value(keys[visited]));
            assert(value == fixture_arg_value(values[visited]));
            visited++;
        };
        assert(visited == keys.len);
        var all_count = 0;
        let fully_visited = W2Http::ArgsAll(args) { key, value =>
            all_count++;
            true
        };
        assert(fully_visited && all_count == keys.len);
        var stopped_count = 0;
        let completed_after_stop = W2Http::ArgsAll(args) { key, value =>
            stopped_count++;
            false
        };
        assert(!completed_after_stop && stopped_count == 1);
        assert(W2Http::ArgsString(args) == fields[5]);
        assert(W2Http::ArgsQueryString(args) == fields[5]);
        var appended: u8[>..] = [];
        appended.append("prefix:");
        W2Http::ArgsAppendBytes(args, appended);
        assert(appended == str("prefix:", fields[5]));
        cases++;
    }
    assert(cases == 4);

    let sort_fixture = L::ReadFile("W/args_sort_parity.tsv");
    assert(sort_fixture.len > 0);
    let sort_lines = S::Split(sort_fixture, "\n");
    var sort_cases = 0;
    var sort_args = W2Http::Args { .. };
    W2Http::ArgsInit(sort_args);
    for line in sort_lines {
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 3);
        let input = fixture_arg_value(fields[0]);
        W2Http::ArgsParse(sort_args, input);
        W2Http::ArgsSort(sort_args) { left, right => args_test_compare_bytes(left, right) };
        assert(W2Http::ArgsString(sort_args) == fixture_arg_value(fields[1]));
        W2Http::ArgsParse(sort_args, input);
        W2Http::ArgsSortKeys(sort_args) { left, right => args_test_compare_bytes(left, right) };
        assert(W2Http::ArgsString(sort_args) == fixture_arg_value(fields[2]));
        sort_cases++;
    }
    assert(sort_cases == 3);

    let write_fixture = L::ReadFile("W/args_write_to_parity.tsv");
    assert(write_fixture.len > 0);
    let write_lines = S::Split(write_fixture, "\n");
    var write_cases = 0;
    var write_args = W2Http::Args { .. };
    W2Http::ArgsInit(write_args);
    for line in write_lines {
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 4);
        W2Http::ArgsParse(write_args, fixture_arg_value(fields[0]));
        let want_query = fixture_arg_value(fields[1]);
        let reported_count = if fields[2] == "full" { want_query.len } else { S::ToI(fields[2]) };
        let want_failed = fields[3] == "true";
        var calls = 0;
        var observed: u8[>..] = [];
        let written, failed = W2Http::ArgsWriteTo(write_args) { data =>
            calls++;
            observed = copy(data);
            W2Http::ArgsWriterResult { written: reported_count, has_error: want_failed }
        };
        assert(calls == 1);
        assert(observed == want_query);
        assert(written == reported_count);
        assert(failed == want_failed);
        write_cases++;
    }
    assert(write_cases == 5);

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

    let typed_fixture = L::ReadFile("W/query_typed_parity.tsv");
    assert(typed_fixture.len > 0);
    let typed_lines = S::Split(typed_fixture, "\n");
    var typed_cases = 0;
    for line in typed_lines {
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 7);
        let query_at = find(fields[0], "?");
        assert(query_at >= 0);
        var typed_args = W2Http::Args { .. };
        W2Http::ArgsInit(typed_args);
        W2Http::ArgsParse(typed_args, fields[0][query_at + 1..]);
        assert(W2Http::ArgsGetBool(typed_args, fields[1]) == (fields[2] == "true"));
        let uint_value, uint_ok = W2Http::ArgsGetUint(typed_args, fields[1]);
        let want_uint = S::ToI(fields[3]);
        let want_uint_ok = fields[4] == "true";
        assert(uint_value == want_uint && uint_ok == want_uint_ok);
        assert(W2Http::ArgsGetUintOrZero(typed_args, fields[1]) == (if want_uint_ok { want_uint } else { 0 }));
        let ufloat_value, ufloat_ok = W2Http::ArgsGetUfloat(typed_args, fields[1]);
        let want_ufloat = S::ToF(fields[5]);
        let want_ufloat_ok = fields[6] == "true";
        assert(ufloat_value == want_ufloat && ufloat_ok == want_ufloat_ok);
        let want_ufloat_zero = if want_ufloat_ok { want_ufloat } else { 0.0 };
        assert(W2Http::ArgsGetUfloatOrZero(typed_args, fields[1]) == want_ufloat_zero);
        typed_cases++;
    }
    assert(typed_cases == 28);

    let accessor_fixture = L::ReadFile("W/query_accessors_parity.tsv");
    assert(accessor_fixture.len > 0);
    let accessor_lines = S::Split(accessor_fixture, "\n");
    var accessor_cases = 0;
    for line in accessor_lines {
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 5);
        let query_at = find(fields[0], "?");
        assert(query_at >= 0);
        var accessor_args = W2Http::Args { .. };
        W2Http::ArgsInit(accessor_args);
        W2Http::ArgsParse(accessor_args, fields[0][query_at + 1..]);
        let want_str = fixture_arg_value(fields[2]);
        assert(W2Http::ArgsGetStr(accessor_args, fields[1]) == want_str);
        assert(W2Http::ArgsGetInt(accessor_args, fields[1]) == S::ToI(fields[3]));
        assert(W2Http::ArgsGetFloat(accessor_args, fields[1]) == S::ToF(fields[4]));
        accessor_cases++;
    }
    assert(accessor_cases == 10);

    W2Http::ArgsReset(args);
    W2Http::ArgsSetUint(args, "count", 42);
    assert(W2Http::ArgsString(args) == "count=42");
    let count, count_ok = W2Http::ArgsGetUint(args, "count");
    assert(count_ok && count == 42);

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
