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
