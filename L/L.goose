import std;
import A from "../A";
import os;

namespace L;

fn FileExists(path: u8[:]) -> bool {
    return file_exists(path) || is_dir(path);
}

fn FileEmpty(path: u8[:]) -> bool {
    if is_dir(path) { return false; }
    var first_byte: u8[>..] = [];
    return read_file(path, 0, 1, first_byte) <= 0;
}

fn CreateFile(path: u8[:], content: u8[:]) -> bool {
    return write_file(path, content);
}

fn CreateDir(path: u8[:]) -> bool {
    return make_dir(path);
}

fn ReadFile(path: u8[:]) -> u8[>..] {
    var content: u8[>..] = [];
    if !read_file(path, content) { return []; }
    return content;
}

// ReadFileLines returns each line with its newline when present. A final line
// without a newline is retained as well.
fn ReadFileLines(path: u8[:]) -> A::StringList {
    let content = ReadFile(path);
    var result = A::NewStringList();
    var start = 0;
    for index in content.len {
        if content[index] == '\n' {
            A::StringListPush(result, content[start..index + 1]);
            start = index + 1;
        }
    }
    if start < content.len { A::StringListPush(result, content[start..]); }
    return result;
}

// ReadFileLinesEach streams lines to F and stops when F returns true. Each
// line includes its newline when present; a final unterminated line is kept.
fn ReadFileLinesEach<F: fn(u8[:]) -> bool>(path: u8[:]) -> bool {
    var offset = 0;
    var line: u8[>..] = [];
    while true {
        var chunk: u8[>..] = [];
        let count = read_file(path, offset, 4096, chunk);
        if count < 0 { return false; }
        if count == 0 { break; }

        var start = 0;
        for index in count {
            if chunk[index] == '\n' {
                line.append(chunk[start..index + 1]);
                if F(line) { return true; }
                line = [];
                start = index + 1;
            }
        }
        line.append(chunk[start..count]);
        offset += count;
    }
    if line.len > 0 { F(line); }
    return true;
}

fn Print(message: u8[:]) {
    print(message);
}

fn PrintParent(message: u8[:]) {
    print(message);
}

fn Describe(message: u8[:]) {
    print(message);
}

fn ParentDescribe(message: u8[:]) {
    print(message);
}

fn IsError(is_error: bool, message: u8[:]) -> bool {
    if is_error { write_stderr(str(message, "\n")); }
    return is_error;
}

fn CheckIf(is_error: bool, message: u8[:]) -> bool {
    return IsError(is_error, message);
}

fn PanicIf(is_error: bool, message: u8[:]) {
    if is_error { abort(message); }
}

fn Panic(message: u8[:]) {
    abort(message);
}

fn TimeTrack(start_clock_ns: i64, name: u8[:]) -> f64 {
    let elapsed_ms = (clock_ns() - start_clock_ns) / 1000000.0;
    if elapsed_ms >= 100.0 {
        var message: u8[>..] = [];
        format(message, name, " ");
        format_flt(message, elapsed_ms, 2);
        format(message, " ms\n");
        write_stderr(message);
    }
    return elapsed_ms;
}

fn LogTrack(start_clock_ns: i64, name: u8[:]) -> f64 {
    return TimeTrack(start_clock_ns, name);
}

fn PercentRAM() -> f64 {
    var meminfo: u8[>..] = [];
    if !read_file("/proc/meminfo", meminfo) { return -1.0; }
    return PercentRAMFromMemInfo(meminfo);
}

fn PercentRAMFromMemInfo(meminfo: u8[:]) -> f64 {
    var total_kib:     i64 = -1;
    var available_kib: i64 = -1;
    for line in split(meminfo, "\n") {
        let colon = find(line, ":");
        if colon < 0 { continue; }
        let fields = words(line[colon + 1..]);
        if fields.len == 0 { continue; }
        let value, ok = parse_int(fields[0]);
        if !ok { continue; }
        let name = trim(line[..colon]);
        if name == "MemTotal" { total_kib = value; }
        if name == "MemAvailable" { available_kib = value; }
    }
    if total_kib <= 0 || available_kib < 0 || available_kib > total_kib { return -1.0; }
    let total:     f64 = total_kib;
    let available: f64 = available_kib;
    let used = (total - available) / total;
    return used * 100.0;
}
