import std;
import A from "../A";
import os;

namespace L;

let WebBR: const u8[:] = "\n<br/>";

root struct CpuMeter {
    previous_total:   i64  = -1,
    previous_idle:    i64  = -1,
    last_call_second: i64  = -1,
    cached_percent:   f64  = 0.0,
    has_baseline:     bool = false,
    has_cached:       bool = false,
}

root struct RamMeter {
    last_call_second: i64  = -1,
    cached_percent:   f64  = 0.0,
    has_cached:       bool = false,
}

struct CallSiteInfo {
    FileName: const u8[:],
    Line:     i64,
}

// CallSite captures the Goose source file and line at the call expression.
// Goose does not expose a runtime stack walk, so this reports one frame.
fn CallSite(file_name: const u8[:] = src_file(), line: i64 = src_line()) -> CallSiteInfo {
    return CallSiteInfo { FileName: file_name, Line: line };
}

fn CallSiteString(info: CallSiteInfo) -> u8[>..] {
    var result: u8[>..] = [];
    result.append(info.FileName);
    result.push(':');
    format_int(result, info.Line);
    return result;
}

fn FormatCallSiteMessage(
    message:   const u8[:],
    file_name: const u8[:] = src_file(),
    line:      i64         = src_line(),
) -> u8[>..] {
    return str(CallSiteString(CallSite(file_name, line)), ": ", message);
}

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

fn path_uses_backslash_separator() -> bool {
    var program_dir: u8[>..] = [];
    // Goose's path helpers accept backslashes everywhere; Go follows the host OS.
    // Keep the former behavior only when the runtime cannot reveal its path style.
    if !resource_dir(program_dir) || program_dir.len == 0 { return true; }
    return program_dir[0] == '\\' || (program_dir.len >= 2 && program_dir[1] == ':');
}

fn path_parent(path: u8[:], backslash_is_separator: bool) -> const u8[:] {
    var separator = -1;
    for index in path.len {
        if path[index] == '/' || (backslash_is_separator && path[index] == '\\') { separator = index; }
    }
    if separator < 0 { return path[..0]; }
    if separator == 0 { return path[..1]; }
    if separator == 2 && path.len >= 3 && path[1] == ':' { return path[..3]; }
    return path[..separator];
}

recursive fn create_dir_recursive(path: u8[:], backslash_is_separator: bool) -> bool {
    if path.len == 0 { return false; }
    if is_dir(path) { return true; }
    if make_dir(path) { return true; }

    let parent = path_parent(path, backslash_is_separator);
    if parent.len == 0 || parent == path { return false; }
    if !create_dir_recursive(parent, backslash_is_separator) { return false; }
    return make_dir(path) || is_dir(path);
}

fn CreateDir(path: u8[:]) -> bool {
    return create_dir_recursive(path, path_uses_backslash_separator());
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

// ReadFileLines matches Go's callback form while streaming each line. Each
// callback receives its trailing newline when present; the final partial line
// is also delivered.
fn ReadFileLines<F: fn(u8[:]) -> bool>(path: u8[:]) -> bool {
    return ReadFileLinesEach(path) { line => F(line) };
}

fn Print(message: u8[:], file_name: const u8[:] = src_file(), line: i64 = src_line()) {
    print(FormatCallSiteMessage(message, file_name, line));
}

fn PrintParent(message: u8[:], file_name: const u8[:] = src_file(), line: i64 = src_line()) {
    print(FormatCallSiteMessage(message, file_name, line));
}

fn Describe(message: u8[:], file_name: const u8[:] = src_file(), line: i64 = src_line()) {
    print(FormatCallSiteMessage(message, file_name, line));
}

fn ParentDescribe(message: u8[:], file_name: const u8[:] = src_file(), line: i64 = src_line()) {
    print(FormatCallSiteMessage(message, file_name, line));
}

fn IsError(
    is_error:  bool,
    message:   u8[:],
    file_name: const u8[:] = src_file(),
    line:      i64         = src_line(),
) -> bool {
    if is_error { write_stderr(str(FormatCallSiteMessage(message, file_name, line), "\n")); }
    return is_error;
}

fn DefaultIsError(
    is_error:  bool,
    message:   u8[:],
    file_name: const u8[:] = src_file(),
    line:      i64         = src_line(),
) -> bool {
    return IsError(is_error, message, file_name, line);
}

fn CheckIf(
    is_error:  bool,
    message:   u8[:],
    file_name: const u8[:] = src_file(),
    line:      i64         = src_line(),
) -> bool {
    return IsError(is_error, message, file_name, line);
}

fn PanicIf(
    is_error:  bool,
    message:   u8[:],
    file_name: const u8[:] = src_file(),
    line:      i64         = src_line(),
) {
    if is_error { abort(FormatCallSiteMessage(message, file_name, line)); }
}

fn Panic(message: u8[:], file_name: const u8[:] = src_file(), line: i64 = src_line()) {
    abort(FormatCallSiteMessage(message, file_name, line));
}

fn FormatTrace(file_name: const u8[:], line: i64) -> u8[>..] {
    return str(" [TRACE] ", file_name, ":", line, " ");
}

// Trace prints the source location when enabled. Goose has no runtime function
// name or package-global DEBUG flag, so callers pass the flag explicitly.
fn Trace(enabled: bool, file_name: const u8[:] = src_file(), line: i64 = src_line()) {
    if !enabled { return; }
    print(FormatTrace(file_name, line));
}

fn log_elapsed(
    start_clock_ns: i64,
    name:           u8[:],
    minimum_ms:     f64,
    file_name:      const u8[:],
    line:           i64,
) -> f64 {
    let elapsed_ms = (clock_ns() - start_clock_ns) / 1000000.0;
    if elapsed_ms < minimum_ms { return elapsed_ms; }

    {
        var message: u8[>..] = [];
        message.append(CallSiteString(CallSite(file_name, line)));
        format(message, ": ", name, " ");
        format_flt(message, elapsed_ms, 2);
        format(message, " ms\n");
        write_stderr(message);
    }
    return elapsed_ms;
}

fn TimeTrack(start_clock_ns: i64, name: u8[:], file_name: const u8[:] = src_file(), line: i64 = src_line()) -> f64 {
    return log_elapsed(start_clock_ns, name, 100.0, file_name, line);
}

fn LogTrack(start_clock_ns: i64, name: u8[:], file_name: const u8[:] = src_file(), line: i64 = src_line()) -> f64 {
    return log_elapsed(start_clock_ns, name, 100.0, file_name, line);
}

// TimeTrackWithMinimum is TimeTrack with a caller-selected log threshold in ms.
fn TimeTrackWithMinimum(
    start_clock_ns: i64,
    name:           u8[:],
    minimum_ms:     f64,
    file_name:      const u8[:] = src_file(),
    line:           i64         = src_line(),
) -> f64 {
    return log_elapsed(start_clock_ns, name, minimum_ms, file_name, line);
}

// LogTrackWithMinimum is LogTrack with a caller-selected log threshold in ms.
fn LogTrackWithMinimum(
    start_clock_ns: i64,
    name:           u8[:],
    minimum_ms:     f64,
    file_name:      const u8[:] = src_file(),
    line:           i64         = src_line(),
) -> f64 {
    return log_elapsed(start_clock_ns, name, minimum_ms, file_name, line);
}

// PercentCPUFromStat computes CPU utilization from Linux aggregate /proc/stat
// snapshots. A new meter's first snapshot establishes its baseline and returns
// zero; later samples use the delta since that baseline.
fn PercentCPUFromStat(meter: CpuMeter&, stat: const u8[:]) -> f64 {
    let newline = find(stat, "\n");
    let line = if newline >= 0 { stat[..newline] } else { stat };
    let fields = words(line);
    if fields.len < 5 || fields[0] != "cpu" { return -1.0; }

    var total: i64 = 0;
    var idle:  i64 = 0;
    var counters = fields.len - 1;
    if counters > 8 { counters = 8; }
    for index in counters {
        let value, ok = parse_int(fields[index + 1]);
        if !ok || value < 0 { return -1.0; }
        total += value;
        if index == 3 || index == 4 { idle += value; }
    }

    if !meter.has_baseline {
        if meter.previous_total < 0 {
            meter.previous_total = total;
            meter.previous_idle = idle;
            meter.has_baseline = true;
            return 0.0;
        }
        meter.has_baseline = true;
    }

    let total_delta = total - meter.previous_total;
    let idle_delta = idle - meter.previous_idle;
    meter.previous_total = total;
    meter.previous_idle = idle;
    if total_delta <= 0 || idle_delta < 0 || idle_delta > total_delta { return -1.0; }

    let total_f: f64 = total_delta;
    let busy_f:  f64 = total_delta - idle_delta;
    return busy_f * 100.0 / total_f;
}

fn meter_has_cached_sample(has_cached: bool, last_call_second: i64, cached_percent: f64) -> bool {
    return has_cached || last_call_second != -1 || cached_percent != 0.0;
}

// PercentCPU samples aggregate Linux CPU counters. Keep one CpuMeter per
// caller because Goose modules do not expose Go-style mutable package globals.
// Like Gotro's helper, repeated calls in one wall-clock second return the cache.
fn PercentCPU(meter: CpuMeter&) -> f64 {
    let now_second = time_ns() / 1000000000;
    if meter_has_cached_sample(meter.has_cached, meter.last_call_second, meter.cached_percent) && now_second <= meter.last_call_second { return meter.cached_percent; }

    var stat: u8[>..] = [];
    if !read_file("/proc/stat", stat) { return -1.0; }
    let percent = PercentCPUFromStat(meter, stat);
    if percent >= 0.0 {
        meter.last_call_second = now_second;
        meter.cached_percent = percent;
        meter.has_cached = true;
    }
    return percent;
}

// PercentCPUWithMeter mirrors Go's caller-owned sampler name.
fn PercentCPUWithMeter(meter: CpuMeter&) -> f64 {
    return PercentCPU(meter);
}

fn PercentRAM() -> f64 {
    var meminfo: u8[>..] = [];
    if !read_file("/proc/meminfo", meminfo) { return -1.0; }
    return PercentRAMFromMemInfo(meminfo);
}

// PercentRAMCached samples memory usage and caches successful results for one
// wall-clock second. Keep one RamMeter per caller because Goose has no mutable
// package globals like Gotro's RAM_PERCENT and LAST_RAM_CALL.
fn PercentRAMCached(meter: RamMeter&) -> f64 {
    let now_second = time_ns() / 1000000000;
    if meter_has_cached_sample(meter.has_cached, meter.last_call_second, meter.cached_percent) && now_second <= meter.last_call_second { return meter.cached_percent; }

    var meminfo: u8[>..] = [];
    if !read_file("/proc/meminfo", meminfo) { return -1.0; }
    return PercentRAMFromMemInfoCached(meter, now_second, meminfo);
}

// PercentRAMFromMemInfoCached makes the one-second cache deterministic for
// tests and callers that already have a /proc/meminfo snapshot.
fn PercentRAMFromMemInfoCached(meter: RamMeter&, now_second: i64, meminfo: u8[:]) -> f64 {
    if meter_has_cached_sample(meter.has_cached, meter.last_call_second, meter.cached_percent) && now_second <= meter.last_call_second { return meter.cached_percent; }

    let percent = PercentRAMFromMemInfo(meminfo);
    if percent >= 0.0 {
        meter.last_call_second = now_second;
        meter.cached_percent = percent;
        meter.has_cached = true;
    }
    return percent;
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
