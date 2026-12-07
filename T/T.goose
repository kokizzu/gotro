import std;
import F from "../F";
import L from "../L";
import os;

namespace T;

let ISO:        const u8[:] = "2006-01-02T15:04:05.999999";
let YMD_HM:     const u8[:] = "2006-01-02 15:04";
let YMD_HMS:    const u8[:] = "2006-01-02 15:04:05";
let YMD:        const u8[:] = "2006-01-02";
let FILE:       const u8[:] = "20060102_150405";
let HUMAN:      const u8[:] = "2-Jan-2006 15:04:05";
let HUMAN_DATE: const u8[:] = "2 Jan 2006";
let YY:         const u8[:] = "06";
let YMDH:       const u8[:] = "20060102.15";
let YMDHM:      const u8[:] = "20060102.1504";
let HMS:        const u8[:] = "150405";
// Go's zero time.Time represented as UTC Unix seconds.
let EMPTY: i64 = -62135596800;

// Location keeps the offsets and explicit transition table from a TZif file.
// The name and all table entries are owned by this value.
root struct Location {
    Name:            u8[>..]   = [],
    Offsets:         i64[>..]  = [],
    IsDST:           bool[>..] = [],
    Transitions:     i64[>..]  = [],
    TransitionTypes: u8[>..]   = [],
    DefaultType:     i64       = 0,
}

// Goose time helpers use Unix seconds in UTC, which keeps the representation
// explicit and independent of a host timezone.
// UnixAtOffset adds a caller-supplied fixed UTC offset so the existing UTC
// formatters can render local wall time. The input offset must be less than
// 24 hours in either direction; callers must resolve timezone and DST rules.
fn UnixAtOffset(unix_seconds: i64, utc_offset_seconds: i64) -> i64, bool {
    if utc_offset_seconds <= -86400 || utc_offset_seconds >= 86400 { return 0, false; }
    if unix_seconds == EMPTY { return EMPTY, true; }

    let max_i64 = 0x7FFFFFFFFFFFFFFF as! i64;
    let min_i64 = -max_i64 - 1;
    if utc_offset_seconds > 0 && unix_seconds > max_i64 - utc_offset_seconds { return 0, false; }
    if utc_offset_seconds < 0 && unix_seconds < min_i64 - utc_offset_seconds { return 0, false; }
    return unix_seconds + utc_offset_seconds, true;
}

// LoadLocation reads an IANA TZif file from the host zoneinfo database.
// Local reads /etc/localtime. The explicit transition table is honored; the
// optional POSIX rule footer used for dates beyond that table is not parsed.
fn LoadLocation(name: const u8[:], out: Location&) -> bool {
    clear_location(out);
    if name == "Local" {
        return load_location_file("Local", "/etc/localtime", out);
    }
    if !valid_location_name(name) { return false; }

    if LoadLocationFrom("/usr/share/zoneinfo", name, out) { return true; }
    if LoadLocationFrom("/usr/share/lib/zoneinfo", name, out) { return true; }
    return LoadLocationFrom("/usr/lib/zoneinfo", name, out);
}

// LoadLocationFrom reads name beneath root, which is useful with a packaged
// zoneinfo database or an application's own copy.
fn LoadLocationFrom(root: const u8[:], name: const u8[:], out: Location&) -> bool {
    clear_location(out);
    if root.len == 0 || !valid_location_name(name) { return false; }
    return load_location_file(name, str(root, "/", name), out);
}

fn load_location_file(name: const u8[:], path: const u8[:], out: Location&) -> bool {
    let data = L::ReadFile(path);
    if data.len == 0 { return false; }
    return ParseLocationData(name, data, out);
}

// ParseLocationData reads the TZif v1/v2/v3/v4 transition table used by Go's
// time package. Transition timestamps are Unix seconds and type offsets are
// seconds east of UTC. POSIX footer rules after the last transition are not
// expanded, so offsets beyond the explicit table stay at its final type.
fn ParseLocationData(name: const u8[:], data: u8[:], out: Location&) -> bool {
    clear_location(out);
    if data.len < 44 || data[0..4] != "TZif" { return false; }
    let version = data[4];
    if version != 0 && version != '2' && version != '3' && version != '4' { return false; }

    let first_counts, first_counts_ok = tzif_counts(data, 0);
    if !first_counts_ok { return false; }
    var header = 0;
    var time_width = 4;
    var counts = first_counts;
    if version != 0 {
        let first_block_size = tzif_block_size(first_counts, 4);
        if first_block_size < 0 { return false; }
        header = 44 + first_block_size;
        if header + 44 > data.len || data[header..header + 4] != "TZif" { return false; }
        if data[header + 4] != version { return false; }
        let second_counts, second_counts_ok = tzif_counts(data, header);
        if !second_counts_ok { return false; }
        counts = second_counts;
        time_width = 8;
    }

    let ttisgmtcnt = counts[0];
    let ttisstdcnt = counts[1];
    let leapcnt = counts[2];
    let timecnt = counts[3];
    let typecnt = counts[4];
    let charcnt = counts[5];
    if typecnt == 0 || typecnt > 256 || timecnt > 1000000 || charcnt > 1000000 || leapcnt > 1000000 { return false; }
    if (ttisgmtcnt != 0 && ttisgmtcnt != typecnt) || (ttisstdcnt != 0 && ttisstdcnt != typecnt) { return false; }
    let block_size = tzif_block_size(counts, time_width);
    let block_start = header + 44;
    if block_size < 0 || block_start + block_size > data.len { return false; }

    let transition_type_start = block_start + timecnt * time_width;
    let type_info_start = transition_type_start + timecnt;
    out.Name = str(name);
    out.Offsets = [];
    out.IsDST = [];
    out.Transitions = [];
    out.TransitionTypes = [];
    out.DefaultType = 0;

    for index in typecnt {
        let record = type_info_start + index * 6;
        let offset = tzif_signed32(data, record);
        let is_dst = data[record + 4];
        let abbreviation_index = data[record + 5] as i64;
        if is_dst > 1 || abbreviation_index >= charcnt { return false; }
        out.Offsets.push(offset);
        out.IsDST.push(is_dst == 1);
    }

    // A file can begin with a daylight type. Use its first standard type
    // before the first explicit transition, matching the TZif default rule.
    if out.IsDST[0] {
        var index = 0;
        while index < typecnt && out.IsDST[index] { index += 1; }
        if index < typecnt { out.DefaultType = index; }
    }

    var previous_transition = 0;
    for index in timecnt {
        let transition = if time_width == 8 {
            tzif_signed64(data, block_start + index * 8)
        } else {
            tzif_signed32(data, block_start + index * 4)
        };
        if index > 0 && transition <= previous_transition { return false; }
        let transition_type = data[transition_type_start + index];
        if transition_type >= typecnt { return false; }
        out.Transitions.push(transition);
        out.TransitionTypes.push(transition_type);
        previous_transition = transition;
    }
    return true;
}

fn LocationOffsetAt(unix_seconds: i64, location: Location&) -> i64, bool {
    if location.Offsets.len == 0 || location.Transitions.len != location.TransitionTypes.len || location.DefaultType < 0 || location.DefaultType >= location.Offsets.len { return 0, false; }
    var low = 0;
    var high = location.Transitions.len;
    while low < high {
        let middle = low + (high - low) / 2;
        if location.Transitions[middle] <= unix_seconds { low = middle + 1; }
        else { high = middle; }
    }
    var type_index = location.DefaultType;
    if low > 0 { type_index = location.TransitionTypes[low - 1]; }
    if type_index < 0 || type_index >= location.Offsets.len { return 0, false; }
    return location.Offsets[type_index], true;
}

// UnixAtLocation converts Unix seconds to local wall-clock seconds. Feed the
// result to the existing UTC formatters to render the location's local time.
fn UnixAtLocation(unix_seconds: i64, location: Location&) -> i64, bool {
    let offset, ok = LocationOffsetAt(unix_seconds, location);
    if !ok { return 0, false; }
    return UnixAtOffset(unix_seconds, offset);
}

fn valid_location_name(name: const u8[:]) -> bool {
    if name.len == 0 || name[0] == '/' || name[0] == '\\' { return false; }
    var segment_start = 0;
    for index in name.len {
        let char = name[index];
        if char == 0 || char == '\\' || char == ':' { return false; }
        if char == '/' {
            if name[segment_start..index] == ".." || name[segment_start..index].len == 0 { return false; }
            segment_start = index + 1;
        }
    }
    return name[segment_start..].len > 0 && name[segment_start..] != "..";
}

fn clear_location(location: Location&) {
    location.Name = [];
    location.Offsets = [];
    location.IsDST = [];
    location.Transitions = [];
    location.TransitionTypes = [];
    location.DefaultType = 0;
}

fn tzif_counts(data: u8[:], header: i64) -> i64[6], bool {
    if header < 0 || header + 44 > data.len || data[header..header + 4] != "TZif" { return [0, 0, 0, 0, 0, 0], false; }
    var result: i64[6] = [0, 0, 0, 0, 0, 0];
    for index in 6 {
        let offset = header + 20 + index * 4;
        result[index] = tzif_unsigned32(data, offset) as! i64;
    }
    return result, true;
}

fn tzif_block_size(counts: i64[6], time_width: i64) -> i64 {
    for count in counts { if count < 0 || count > 1000000 { return -1; } }
    if time_width != 4 && time_width != 8 { return -1; }
    let size = counts[3] * time_width + counts[3] + counts[4] * 6 + counts[5] + counts[2] * (time_width + 4) + counts[1] + counts[0];
    if size < 0 { return -1; }
    return size;
}

fn tzif_unsigned32(data: u8[:], offset: i64) -> u64 {
    var bits: u64 = 0;
    for byte in 4 { bits = (bits << 8) | data[offset + byte]; }
    return bits;
}

fn tzif_signed32(data: u8[:], offset: i64) -> i64 {
    return tzif_unsigned32(data, offset) as! i32;
}

fn tzif_signed64(data: u8[:], offset: i64) -> i64 {
    var bits: u64 = 0;
    for byte in 8 { bits = (bits << 8) | data[offset + byte]; }
    return bits as! i64;
}

fn ToDateStr(unix_seconds: i64) -> u8[>..] {
    if unix_seconds == EMPTY { return []; }
    return unix_date_str(unix_seconds);
}

fn ToIsoStr(unix_seconds: i64) -> u8[>..] {
    if unix_seconds == EMPTY { return []; }
    let date_time = ToDateTimeStr(unix_seconds);
    return str(date_time[0..10], "T", date_time[11..]);
}

fn ToDateTimeStr(unix_seconds: i64) -> u8[>..] {
    if unix_seconds == EMPTY { return []; }
    return unix_datetime_str(unix_seconds);
}

fn unix_date_str(unix_seconds: i64) -> u8[>..] {
    return F::ToDateStr(unix_seconds);
}

fn unix_datetime_str(unix_seconds: i64) -> u8[>..] {
    let date = unix_date_str(unix_seconds);
    let day_start = floor_div(unix_seconds, 86400) * 86400;
    let second_of_day = unix_seconds - day_start;
    var result: u8[>..] = [];
    result.append(date);
    result.push(' ');
    format_int(result, second_of_day / 3600, 10, 2, '0');
    result.push(':');
    format_int(result, (second_of_day / 60) % 60, 10, 2, '0');
    result.push(':');
    format_int(result, second_of_day % 60, 10, 2, '0');
    return result;
}

fn ToDateHourStr(unix_seconds: i64) -> u8[>..] {
    if unix_seconds == EMPTY { return []; }
    let text = ToDateTimeStr(unix_seconds);
    return str(text[0..16]);
}

fn ToHhmmssStr(unix_seconds: i64) -> u8[>..] {
    if unix_seconds == EMPTY { return []; }
    let day_start = floor_div(unix_seconds, 86400) * 86400;
    let second_of_day = unix_seconds - day_start;
    var result: u8[>..] = [];
    format_int(result, second_of_day / 3600, 10, 2, '0');
    format_int(result, (second_of_day / 60) % 60, 10, 2, '0');
    format_int(result, second_of_day % 60, 10, 2, '0');
    return result;
}

fn UnixToFile(unix_seconds: i64) -> u8[>..] {
    let text = unix_datetime_str(unix_seconds);
    var result: u8[>..] = [];
    result.append(text[0..4]);
    result.append(text[5..7]);
    result.append(text[8..10]);
    result.push('_');
    result.append(text[11..13]);
    result.append(text[14..16]);
    result.append(text[17..19]);
    return result;
}

fn UnixToDateTimeStr(unix_seconds: i64) -> u8[>..] {
    return unix_datetime_str(unix_seconds);
}

fn UnixToDateTimeStr(unix_seconds: f64) -> u8[>..] {
    return unix_datetime_str(unix_seconds as! i64);
}

fn UnixToDateStr(unix_seconds: i64) -> u8[>..] {
    return unix_date_str(unix_seconds);
}

fn UnixToDateStr(unix_seconds: f64) -> u8[>..] {
    return unix_date_str(unix_seconds as! i64);
}

fn UnixToHumanDateStr(unix_seconds: i64) -> u8[>..] {
    let text = unix_date_str(unix_seconds);
    let year, year_ok = parse_int(text[0..4]);
    let month, month_ok = parse_int(text[5..7]);
    let day, day_ok = parse_int(text[8..10]);
    assert(year_ok && month_ok && day_ok);
    var result: u8[>..] = [];
    format_int(result, day);
    result.push(' ');
    result.append(month_name(month));
    result.push(' ');
    format_int(result, year, 10, 4, '0');
    return result;
}

fn UnixToHumanDateStr(unix_seconds: f64) -> u8[>..] {
    return UnixToHumanDateStr(unix_seconds as! i64);
}

fn UnixToHumanStr(unix_seconds: i64) -> u8[>..] {
    let date = unix_date_str(unix_seconds);
    let year, year_ok = parse_int(date[0..4]);
    let month, month_ok = parse_int(date[5..7]);
    let day, day_ok = parse_int(date[8..10]);
    assert(year_ok && month_ok && day_ok);
    let time = unix_datetime_str(unix_seconds);
    var result: u8[>..] = [];
    format_int(result, day);
    result.push('-');
    result.append(month_name(month));
    result.push('-');
    format_int(result, year, 10, 4, '0');
    result.append(time[10..]);
    return result;
}

fn UnixToHumanStr(unix_seconds: f64) -> u8[>..] {
    return UnixToHumanStr(unix_seconds as! i64);
}

fn ToHumanStr(unix_seconds: i64) -> u8[>..] {
    if unix_seconds == EMPTY { return []; }
    return UnixToHumanStr(unix_seconds);
}

fn ToEpoch(date: u8[:]) -> i64 {
    if date.len != 10 || date[4] != '-' || date[7] != '-' { return 0; }
    let year, year_ok = parse_int(date[0..4]);
    let month, month_ok = parse_int(date[5..7]);
    let day, day_ok = parse_int(date[8..10]);
    if !year_ok || !month_ok || !day_ok { return 0; }
    if month < 1 || month > 12 || day < 1 { return 0; }
    let days_in_month = month_days(year, month);
    if day > days_in_month { return 0; }
    return days_from_civil(year, month, day) * 86400;
}

fn IsValidTimeRange(start: i64, end: i64, check: i64) -> bool {
    return check > start && check < end;
}

fn Weekday(unix_seconds: i64) -> i64 {
    let days = floor_div(unix_seconds, 86400);
    var weekday = (days + 4) % 7;
    if weekday < 0 { weekday += 7; }
    return weekday;
}

fn Weekday() -> i64 {
    return Weekday(Epoch());
}

fn YearDay(unix_seconds: i64) -> i64 {
    let date = unix_date_str(unix_seconds);
    let year, year_ok = parse_int(date[0..4]);
    assert(year_ok);
    let start = days_from_civil(year, 1, 1) * 86400;
    return floor_div(unix_seconds, 86400) - floor_div(start, 86400) + 1;
}

fn AgeAt(birthdate: i64, point: i64) -> f64 {
    let elapsed_hours = (point - birthdate) / 3600;
    return elapsed_hours / 24.0 / 365.25;
}

fn Age(birthdate: i64) -> f64 {
    let elapsed_hours = (Epoch() - birthdate) / 3600;
    return elapsed_hours / 24.0 / 365.25;
}

fn UnixNano() -> i64 {
    return time_ns();
}

fn UnixNanoAfter(duration_ns: i64) -> i64 {
    return time_ns() + duration_ns;
}

fn Epoch() -> i64 {
    return floor_div(time_ns(), 1000000000);
}

fn EpochAfter(duration_ns: i64) -> i64 {
    return floor_div(time_ns() + duration_ns, 1000000000);
}

fn EpochStr() -> u8[>..] {
    return str(Epoch());
}

fn EpochAfterStr(duration_ns: i64) -> u8[>..] {
    return str(EpochAfter(duration_ns));
}

fn IsoStr() -> u8[>..] {
    return ToIsoNanoStr(time_ns());
}

fn ToIsoNanoStr(unix_nanoseconds: i64) -> u8[>..] {
    let seconds = floor_div(unix_nanoseconds, 1000000000);
    let nanoseconds = unix_nanoseconds - seconds * 1000000000;
    var result: u8[>..] = [];
    result.append(ToIsoStr(seconds));
    let micros = nanoseconds / 1000;
    if micros > 0 {
        var fraction: u8[>..] = [];
        format_int(fraction, micros, 10, 6, '0');
        while fraction.len > 0 && fraction[fraction.len - 1] == '0' { fraction.resize(fraction.len - 1, 0); }
        result.push('.');
        result.append(fraction);
    }
    return result;
}

fn DateStr() -> u8[>..] {
    return ToDateStr(Epoch());
}

fn DateTimeStr() -> u8[>..] {
    return ToDateTimeStr(Epoch());
}

fn HumanStr() -> u8[>..] {
    return UnixToHumanStr(Epoch());
}

fn HhmmssStr() -> u8[>..] {
    return ToHhmmssStr(Epoch());
}

fn DateHhStr() -> u8[>..] {
    let date = ToDateStr(Epoch());
    let time = ToDateTimeStr(Epoch());
    var result: u8[>..] = [];
    result.append(date[0..4]);
    result.append(date[5..7]);
    result.append(date[8..10]);
    result.push('.');
    result.append(time[11..13]);
    return result;
}

fn DateHhMmStr() -> u8[>..] {
    let date = ToDateStr(Epoch());
    let time = ToDateTimeStr(Epoch());
    var result: u8[>..] = [];
    result.append(date[0..4]);
    result.append(date[5..7]);
    result.append(date[8..10]);
    result.push('.');
    result.append(time[11..13]);
    result.append(time[14..16]);
    return result;
}

fn DayInt() -> i64 {
    let date = ToDateStr(Epoch());
    let day, ok = parse_int(date[8..10]);
    assert(ok);
    return day;
}

fn MonthInt() -> i64 {
    let date = ToDateStr(Epoch());
    let month, ok = parse_int(date[5..7]);
    assert(ok);
    return month;
}

fn YearInt() -> i64 {
    let date = ToDateStr(Epoch());
    let year, ok = parse_int(date[0..4]);
    assert(ok);
    return year;
}

fn YearDayInt() -> i64 {
    return YearDay(Epoch());
}

fn HourInt() -> i64 {
    let time = ToDateTimeStr(Epoch());
    let hour, ok = parse_int(time[11..13]);
    assert(ok);
    return hour;
}

fn WeekdayStr() -> u8[:] {
    let weekday = Weekday(Epoch());
    if weekday == 0 { return "Sunday"; }
    if weekday == 1 { return "Monday"; }
    if weekday == 2 { return "Tuesday"; }
    if weekday == 3 { return "Wednesday"; }
    if weekday == 4 { return "Thursday"; }
    if weekday == 5 { return "Friday"; }
    return "Saturday";
}

fn LastTwoDigitYear() -> u8[>..] {
    var result: u8[>..] = [];
    format_int(result, YearInt() % 100, 10, 2, '0');
    return result;
}

fn Filename() -> u8[>..] {
    return UnixToFile(Epoch());
}

fn Sleep(duration_ns: i64) {
    if duration_ns > 0 { sleep(duration_ns / 1000000000.0); }
}

fn RandomSleep() {
    let duration_ns = (random_seed() % 1600000000) as! i64 + 400000000;
    Sleep(duration_ns);
}

fn Track<Task: fn()>() -> i64 {
    let start = clock_ns();
    Task();
    let elapsed_ns = clock_ns() - start;
    L::ParentDescribe(str("done in ", F::ToStr(elapsed_ns / 1000000000.0), "s"));
    return elapsed_ns;
}

fn month_name(month: i64) -> u8[:] {
    if month == 1 { return "Jan"; }
    if month == 2 { return "Feb"; }
    if month == 3 { return "Mar"; }
    if month == 4 { return "Apr"; }
    if month == 5 { return "May"; }
    if month == 6 { return "Jun"; }
    if month == 7 { return "Jul"; }
    if month == 8 { return "Aug"; }
    if month == 9 { return "Sep"; }
    if month == 10 { return "Oct"; }
    if month == 11 { return "Nov"; }
    if month == 12 { return "Dec"; }
    return "";
}

fn month_days(year: i64, month: i64) -> i64 {
    if month == 2 {
        if year % 400 == 0 || (year % 4 == 0 && year % 100 != 0) { return 29; }
        return 28;
    }
    if month == 4 || month == 6 || month == 9 || month == 11 { return 30; }
    return 31;
}

fn days_from_civil(year: i64, month: i64, day: i64) -> i64 {
    var adjusted_year = year;
    if month <= 2 { adjusted_year -= 1; }
    let era = floor_div(adjusted_year, 400);
    let year_of_era = adjusted_year - era * 400;
    let adjusted_month = if month > 2 { month - 3 } else { month + 9 };
    let day_of_year = (153 * adjusted_month + 2) / 5 + day - 1;
    let day_of_era = year_of_era * 365 + year_of_era / 4 - year_of_era / 100 + day_of_year;
    return era * 146097 + day_of_era - 719468;
}

fn floor_div(value: i64, divisor: i64) -> i64 {
    let quotient = value / divisor;
    let remainder = value % divisor;
    if value < 0 && remainder != 0 { return quotient - 1; }
    return quotient;
}
