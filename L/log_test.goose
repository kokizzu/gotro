import std;
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import L from "../L";
import S from "../S";
import LLog from "./log";
import T from "../T";
import X from "../X";
import hash from "github.com/kaitk/goose-hash@v0.0.4";

fn assert_level_color(logger: LLog::Logger&, level: LLog::Level, color: const u8[:]) {
    var args_builder = X::AnyArrayBegin();
    let value = X::AnyInt(7);
    assert(X::AnyArrayAppend(args_builder, value));
    let args = X::AnyArrayFinish(args_builder);
    let record, valid = LLog::FormatRecord(logger, level, "entry", args, "log.goose", 1);
    let expected = str(color, LLog::LevelName(level), " entry\n\t7\x1b[0m\n");
    assert(valid && record == expected);
}

fn main() {
    var logger = LLog::NewLogger(LLog::Level.Notice, true, false);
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

    var no_location = LLog::NewLogger(LLog::Level.Debug, false, false);
    let plain, plain_ok = LLog::FormatRecord(
        no_location,
        LLog::Level.Info,
        "started",
        empty_args,
        "api.goose",
        44,
    );
    assert(plain_ok && plain == "INFO started\n");

    var timestamped = LLog::NewLogger(LLog::Level.Info, false);
    let timestamped_record, timestamped_ok = LLog::format_record_at(
        timestamped,
        LLog::Level.Info,
        "started",
        empty_args,
        "api.goose",
        44,
        1709258584123456789,
    );
    let timestamp_prefix = str(T::UnixToDateTimeStr(1709258584), ".123 INFO started\n");
    assert(timestamped_ok && timestamped_record == timestamp_prefix);
    let current_record, current_record_ok = LLog::FormatRecord(
        timestamped,
        LLog::Level.Info,
        "started",
        empty_args,
        "api.goose",
        44,
    );
    assert(current_record_ok && current_record.len > 23 && current_record[23..] == " INFO started\n");
    assert(LLog::Log(timestamped, LLog::Level.Info, "logged", empty_args, "api.goose", 44));

    let negative_timestamp, negative_timestamp_ok = LLog::format_record_at(
        timestamped,
        LLog::Level.Info,
        "before epoch",
        empty_args,
        "api.goose",
        45,
        -1,
    );
    let negative_prefix = str(T::UnixToDateTimeStr(-1), ".999 INFO before epoch\n");
    if !negative_timestamp_ok || negative_timestamp != negative_prefix {
        print("negative timestamp actual=", negative_timestamp, " expected=", negative_prefix);
    }
    assert(negative_timestamp_ok && negative_timestamp == negative_prefix);

    var timestamp_disabled = LLog::NewLogger(LLog::Level.Info, false, false);
    let no_timestamp, no_timestamp_ok = LLog::format_record_at(
        timestamp_disabled,
        LLog::Level.Info,
        "started",
        empty_args,
        "api.goose",
        44,
        1709258584123456789,
    );
    assert(no_timestamp_ok && no_timestamp == "INFO started\n");

    var colored_logger = LLog::NewLogger(LLog::Level.Debug, false, false, true);
    assert_level_color(colored_logger, LLog::Level.Debug, "\x1b[36m");
    assert_level_color(colored_logger, LLog::Level.Info, "");
    assert_level_color(colored_logger, LLog::Level.Notice, "\x1b[32m");
    assert_level_color(colored_logger, LLog::Level.Warning, "\x1b[33m");
    assert_level_color(colored_logger, LLog::Level.Error, "\x1b[31m");
    assert_level_color(colored_logger, LLog::Level.Critical, "\x1b[35m");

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
