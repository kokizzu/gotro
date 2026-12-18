import std;
import T from "../../T";
import X from "../../X";

namespace LLog;

enum Level {
    Debug,
    Info,
    Notice,
    Warning,
    Error,
    Critical,
}

// Logger keeps its configuration with the caller instead of using process-wide
// mutable logging state. Records are written to stderr by Log.
struct Logger {
    minimum_level:     Level = Level.Debug,
    include_call_site: bool  = true,
    include_timestamp: bool  = true,
    include_color:     bool  = false,
}

fn NewLogger(
    minimum_level:     Level = Level.Debug,
    include_call_site: bool  = true,
    include_timestamp: bool  = true,
    include_color:     bool  = false,
) -> Logger {
    return Logger {
        minimum_level:     minimum_level,
        include_call_site: include_call_site,
        include_timestamp: include_timestamp,
        include_color:     include_color,
        ..
    };
}

fn level_rank(level: Level) -> i64 {
    if level == Level.Debug { return 0; }
    if level == Level.Info { return 1; }
    if level == Level.Notice { return 2; }
    if level == Level.Warning { return 3; }
    if level == Level.Error { return 4; }
    return 5;
}

fn LevelName(level: Level) -> const u8[:] {
    if level == Level.Debug { return "DEBUG"; }
    if level == Level.Info { return "INFO"; }
    if level == Level.Notice { return "NOTICE"; }
    if level == Level.Warning { return "WARNING"; }
    if level == Level.Error { return "ERROR"; }
    return "CRITICAL";
}

fn level_color(level: Level) -> const u8[:] {
    if level == Level.Debug { return "\x1b[36m"; }
    if level == Level.Notice { return "\x1b[32m"; }
    if level == Level.Warning { return "\x1b[33m"; }
    if level == Level.Error { return "\x1b[31m"; }
    if level == Level.Critical { return "\x1b[35m"; }
    return "";
}

fn ShouldLog(logger: Logger&, level: Level) -> bool {
    return level_rank(level) >= level_rank(logger.minimum_level);
}

fn timestamp_floor_seconds(unix_nanoseconds: i64) -> i64 {
    var seconds = unix_nanoseconds / 1000000000;
    if unix_nanoseconds < 0 && seconds * 1000000000 != unix_nanoseconds { seconds--; }
    return seconds;
}

fn format_timestamp(unix_nanoseconds: i64) -> u8[>..] {
    let seconds = timestamp_floor_seconds(unix_nanoseconds);
    let nanoseconds = unix_nanoseconds - seconds * 1000000000;
    var result = T::UnixToDateTimeStr(seconds);
    result.push('.');
    format_int(result, nanoseconds / 1000000, 10, 3, '0');
    return result;
}

// format_record_at renders a record for a supplied instant for deterministic
// timestamp checks.
fn format_record_at(
    logger:           Logger&,
    level:            Level,
    message:          const u8[:],
    arguments:        X::Any&,
    file_name:        const u8[:],
    line:             i64,
    unix_nanoseconds: i64,
) -> u8[>..], bool {
    if !ShouldLog(logger, level) { return [], true; }

    let count, is_array = X::AnyArrayLen(arguments);
    if !is_array { return [], false; }

    var result: u8[>..] = [];
    if logger.include_color { result.append(level_color(level)); }
    if logger.include_timestamp {
        result.append(format_timestamp(unix_nanoseconds));
        result.push(' ');
    }
    result.append(LevelName(level));
    if logger.include_call_site {
        result.push(' ');
        result.append(file_name);
        result.push(':');
        format_int(result, line);
    }
    result.push(' ');
    result.append(message);
    result.push('\n');

    for index in count {
        let value, value_ok = X::AnyArrayAt(arguments, index);
        if !value_ok { return [], false; }
        let json, json_ok = X::AnyToJson(value);
        if !json_ok { return [], false; }
        result.push('\t');
        result.append(json);
        result.push('\n');
    }
    if logger.include_color {
        if result.len > 0 && result[result.len - 1] == '\n' {
            result.resize(result.len - 1, 0);
            result.append("\x1b[0m\n");
        } else {
            result.append("\x1b[0m");
        }
    }
    return result, true;
}

// FormatRecord renders one message and a MessagePack-backed Any array. Each
// argument is written as JSON on its own indented line. Explicit file/line
// arguments support forwarding helpers; by default Goose captures the caller.
// Its local millisecond timestamp matches Go's L logger and can be disabled
// with NewLogger(minimum_level, include_call_site, false). Go-compatible ANSI
// level colors can be enabled with NewLogger(..., true).
fn FormatRecord(
    logger:    Logger&,
    level:     Level,
    message:   const u8[:],
    arguments: X::Any&,
    file_name: const u8[:] = src_file(),
    line:      i64         = src_line(),
) -> u8[>..], bool {
    return format_record_at(logger, level, message, arguments, file_name, line, T::UnixNano());
}

// Log writes a record to stderr when the configured level permits it. It
// returns false when filtered or when the dynamic arguments are invalid.
fn Log(
    logger:    Logger&,
    level:     Level,
    message:   const u8[:],
    arguments: X::Any&,
    file_name: const u8[:] = src_file(),
    line:      i64         = src_line(),
) -> bool {
    if !ShouldLog(logger, level) { return false; }
    let record, valid = FormatRecord(logger, level, message, arguments, file_name, line);
    if !valid { return false; }
    write_stderr(record);
    return true;
}
