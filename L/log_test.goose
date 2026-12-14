import std;
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import S from "../S";
import LLog from "./log";
import X from "../X";
import hash from "github.com/kaitk/goose-hash@v0.0.4";

fn main() {
    var logger = LLog::NewLogger(LLog::Level.Notice);
    assert(!LLog::ShouldLog(logger, LLog::Level.Debug));
    assert(LLog::ShouldLog(logger, LLog::Level.Notice));
    assert(LLog::ShouldLog(logger, LLog::Level.Critical));

    var values = X::AnyArrayBegin();
    let integer = X::AnyInt(7);
    let text = X::AnyString("ready");
    let object, object_ok = X::AnyMapFromJson("{\"ok\":true}");
    assert(object_ok);
    assert(X::AnyArrayAppend(values, integer));
    assert(X::AnyArrayAppend(values, text));
    assert(X::AnyArrayAppend(values, object));
    let args = X::AnyArrayFinish(values);
    var empty_builder = X::AnyArrayBegin();
    let empty_args = X::AnyArrayFinish(empty_builder);

    let record, record_ok = LLog::FormatRecord(
        logger,
        LLog::Level.Error,
        "database query failed",
        args,
        "api.goose",
        42,
    );
    assert(record_ok);
    assert(record == "ERROR api.goose:42 database query failed\n\t7\n\t\"ready\"\n\t{\"ok\":true}\n");
    assert(!LLog::Log(logger, LLog::Level.Debug, "hidden", args, "api.goose", 42));
    assert(LLog::Log(logger, LLog::Level.Warning, "cache miss", empty_args, "api.goose", 42));

    let filtered, filtered_ok = LLog::FormatRecord(
        logger,
        LLog::Level.Debug,
        "hidden",
        args,
        "api.goose",
        43,
    );
    assert(filtered_ok && filtered.len == 0);

    var no_location = LLog::NewLogger(LLog::Level.Debug, false);
    let plain, plain_ok = LLog::FormatRecord(
        no_location,
        LLog::Level.Info,
        "started",
        empty_args,
        "api.goose",
        44,
    );
    assert(plain_ok && plain == "INFO started\n");

    let invalid_args = X::AnyNull();
    let invalid, invalid_ok = LLog::FormatRecord(
        logger,
        LLog::Level.Error,
        "bad values",
        invalid_args,
        "api.goose",
        45,
    );
    assert(!invalid_ok && invalid.len == 0);
}
