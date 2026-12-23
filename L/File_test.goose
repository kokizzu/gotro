import std;
import A from "../A";
import L from "../L";
import process from "github.com/rekanalar/goose-process@v1.0.0";
import LProcess from "./Process";
import os;

fn main() {
    assert(L::WebBR == "\n<br/>");
    var cpu_meter = L::CpuMeter { .. };
    assert(L::PercentCPUFromStat(cpu_meter, "cpu 100 0 30 800 20 0 0 0 90 0\n") == 0.0);
    assert(L::PercentCPUFromStat(cpu_meter, "cpu 110 0 35 830 25 0 0 0 190 0\n") == 30.0);
    assert(L::PercentCPUFromStat(cpu_meter, "cpu 1 2\n") == -1.0);
    assert(L::PercentCPUFromStat(cpu_meter, "cpu 1 2 bad 4 5\n") == -1.0);
    var overflow_cpu_meter = L::CpuMeter { .. };
    assert(L::PercentCPUFromStat(overflow_cpu_meter, "cpu 9223372036854775807 0 0 0 0 0 0 0\n") == 0.0);
    assert(L::PercentCPUFromStat(overflow_cpu_meter, "cpu 9223372036854775807 0 0 0 0 0 0 2\n") == 100.0);
    assert(L::PercentCPUFromStat(overflow_cpu_meter, "cpu 9223372036854775807 0 0 0 0 0 0 4\n") == 100.0);
    var system_cpu_meter = L::CpuMeter { .. };
    let current_cpu = L::PercentCPU(system_cpu_meter);
    assert(current_cpu == -1.0 || (current_cpu >= 0.0 && current_cpu <= 100.0));
    var cached_cpu_meter = L::CpuMeter {
        last_call_second: time_ns() / 1000000000 + 1,
        cached_percent:   42.5,
        ..
    };
    assert(L::PercentCPUWithMeter(cached_cpu_meter) == 42.5);

    assert(L::PercentRAMFromMemInfo("MemFree: 10 kB\nMemAvailable: 25 kB\nMemTotal: 100 kB\n") == 75.0);
    assert(L::PercentRAMFromMemInfo("MemTotal: 100 kB\n") == -1.0);
    assert(L::PercentRAMFromMemInfo("MemTotal: invalid kB\nMemAvailable: 25 kB\n") == -1.0);
    assert(L::PercentRAMFromMemInfo("MemAvailable: 101 kB\nMemTotal: 100 kB\n") == -1.0);
    let current_ram = L::PercentRAM();
    assert(current_ram == -1.0 || (current_ram >= 0.0 && current_ram <= 100.0));
    var ram_meter = L::RamMeter { .. };
    assert(L::PercentRAMFromMemInfoCached(ram_meter, 10, "MemTotal: 100 kB\nMemAvailable: 25 kB\n") == 75.0);
    assert(L::PercentRAMFromMemInfoCached(ram_meter, 10, "MemTotal: 200 kB\nMemAvailable: 50 kB\n") == 75.0);
    assert(L::PercentRAMFromMemInfoCached(ram_meter, 11, "MemTotal: 100 kB\nMemAvailable: 50 kB\n") == 50.0);
    assert(L::PercentRAMFromMemInfoCached(ram_meter, 12, "MemTotal: invalid kB\n") == -1.0);
    assert(ram_meter.cached_percent == 50.0 && ram_meter.last_call_second == 11);
    assert(L::PercentRAMFromMemInfoCached(ram_meter, 12, "MemTotal: 200 kB\nMemAvailable: 100 kB\n") == 50.0);
    assert(ram_meter.cached_percent == 50.0 && ram_meter.last_call_second == 12);
    var pre_epoch_ram_meter = L::RamMeter { .. };
    assert(L::PercentRAMFromMemInfoCached(pre_epoch_ram_meter, -2, "MemTotal: 100 kB\nMemAvailable: 25 kB\n") == 75.0);
    assert(L::PercentRAMFromMemInfoCached(pre_epoch_ram_meter, -2, "MemTotal: 100 kB\nMemAvailable: 50 kB\n") == 75.0);
    assert(L::PercentRAMFromMemInfoCached(pre_epoch_ram_meter, -1, "MemTotal: 100 kB\nMemAvailable: 50 kB\n") == 50.0);
    let current_cached_ram = L::PercentRAMCached(ram_meter);
    assert(current_cached_ram == -1.0 || (current_cached_ram >= 0.0 && current_cached_ram <= 100.0));

    let suffix = str(time_ns());
    let path = str("/tmp/gotro-goose-file-", suffix, ".txt");
    assert(!L::FileExists(path));
    assert(!L::FileExists(str(path, "\x00")));
    assert(L::FileEmpty(path));
    assert(L::FileEmpty(str(path, "\x00")));
    assert(L::CreateFile(path, "line1\nline2\nlast"));
    assert(L::FileExists(path));
    assert(!L::FileEmpty(path));
    var unreadable_args: const u8[:][>..] = ["000", path];
    let unreadable_mode = LProcess::RunCmd("/usr/bin/chmod", unreadable_args);
    assert(unreadable_mode.status == process::ENDED && unreadable_mode.code == 0);
    let unreadable_is_empty = L::FileEmpty(path);
    var readable_args: const u8[:][>..] = ["644", path];
    let readable_mode = LProcess::RunCmd("/usr/bin/chmod", readable_args);
    assert(readable_mode.status == process::ENDED && readable_mode.code == 0 && unreadable_is_empty);
    assert(L::ReadFile(path) == "line1\nline2\nlast");

    let lines = L::ReadFileLines(path);
    assert(A::StringListLen(lines) == 3);
    assert(A::StringListAt(lines, 0) == "line1\n");
    assert(A::StringListAt(lines, 1) == "line2\n");
    assert(A::StringListAt(lines, 2) == "last");

    let chunk_path = str("/tmp/gotro-goose-long-lines-", suffix, ".txt");
    var chunk_content: u8[>..] = [];
    for _ in 4095 { chunk_content.push('a'); }
    chunk_content.push('\n');
    for _ in 4096 { chunk_content.push('b'); }
    chunk_content.push('\n');
    chunk_content.append("last");
    assert(L::CreateFile(chunk_path, chunk_content));
    var chunk_line = 0;
    assert(L::ReadFileLinesEach(chunk_path) { line =>
        if chunk_line == 0 { assert(line.len == 4096 && line[4095] == '\n'); }
        else if chunk_line == 1 { assert(line.len == 4097 && line[4096] == '\n'); }
        else if chunk_line == 2 { assert(line == "last"); }
        else { assert(false); }
        chunk_line += 1;
        false
    });
    assert(chunk_line == 3);
    assert(delete_file(chunk_path));

    var streamed_lines = A::NewStringList();
    assert(L::ReadFileLines(path) { line =>
        A::StringListPush(streamed_lines, line);
        false
    });
    assert(A::StringListLen(streamed_lines) == 3);
    assert(A::StringListAt(streamed_lines, 0) == "line1\n");
    assert(A::StringListAt(streamed_lines, 1) == "line2\n");
    assert(A::StringListAt(streamed_lines, 2) == "last");
    var streamed_count = 0;
    assert(L::ReadFileLines(path) {
        streamed_count += 1;
        true
    });
    assert(streamed_count == 1);
    var seen = 0;
    assert(L::ReadFileLinesEach(path) { line =>
        seen += 1;
        assert(line == "line1\n");
        true
    });
    assert(seen == 1);
    assert(L::ReadFileLinesEach(path) { line => false });
    assert(L::ReadFileLinesEach(path) { line => line == "last" });
    assert(delete_file(path));

    let empty_path = str("/tmp/gotro-goose-empty-", suffix, ".txt");
    assert(L::CreateFile(empty_path, ""));
    assert(L::FileEmpty(empty_path));
    assert(delete_file(empty_path));

    let dir = str("/tmp/gotro-goose-dir-", suffix);
    let nested_dir = str(dir, "/one/two");
    assert(L::CreateDir(nested_dir));
    assert(is_dir(nested_dir));
    assert(delete_dir(nested_dir));
    assert(delete_dir(str(dir, "/one")));
    assert(delete_dir(dir));
    assert(L::CreateDir(dir));
    assert(L::FileExists(dir));
    assert(!L::FileEmpty(dir));
    var directory_read_callback_calls = 0;
    assert(!L::ReadFileLines(dir) {
        directory_read_callback_calls += 1;
        false
    });
    assert(directory_read_callback_calls == 0);
    assert(delete_dir(dir));

    let backslash_root = str("/tmp/gotro-goose-backslash-", suffix);
    if resource_dir()[0] == '/' {
        assert(L::CreateDir(backslash_root));
        let literal_backslash_dir = str(backslash_root, "/section/one\\two/three");
        assert(L::CreateDir(literal_backslash_dir));
        assert(is_dir(literal_backslash_dir));
        let extra_backslash_parent = is_dir(str(backslash_root, "/section/one"));
        assert(delete_dir(literal_backslash_dir));
        assert(delete_dir(str(backslash_root, "/section/one\\two")));
        if extra_backslash_parent { assert(delete_dir(str(backslash_root, "/section/one"))); }
        assert(delete_dir(str(backslash_root, "/section")));
        assert(delete_dir(backslash_root));
        assert(!extra_backslash_parent);
    }

    assert(!L::IsError(false, "ignored"));
    assert(!L::CheckIf(false, "ignored"));
    assert(!L::DefaultIsError(false, "ignored"));
    assert(L::DefaultIsError(true, "expected test error", "L/File_test.goose", 99));
    L::PanicIf(false, "ignored");
    assert(L::FormatTrace("trace.goose", 17) == " [TRACE] trace.goose:17 ");
    L::Trace(false, "trace.goose", 17);
    L::Trace(true, "trace.goose", 17);
    let elapsed_ms = L::TimeTrack(clock_ns() - 1000000, "test");
    assert(elapsed_ms >= 0.0);
    let logged_ms = L::LogTrack(clock_ns() - 1000000, "test");
    assert(logged_ms >= 0.0);
    let quiet_ms = L::TimeTrackWithMinimum(clock_ns() - 1000000, "quiet", 1000000000.0, "test.goose", 21);
    assert(quiet_ms > 0.0);
    let verbose_ms = L::LogTrackWithMinimum(clock_ns() - 1000000, "verbose", -1.0, "test.goose", 22);
    assert(verbose_ms > 0.0);

    print("Gotro Goose L file tests: ok");
}
