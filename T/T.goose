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
// Go's time.Time absSec shift: unixToInternal + internalToAbsolute.
const UNIX_TO_ABSOLUTE_SECONDS: u64 = 9223372028741760000;

// Timestamp is an absolute Unix instant with a normalized nanosecond part.
// It preserves the sub-second precision needed by Go's time.Duration ages.
struct Timestamp {
    UnixSeconds: i64 = 0,
    Nanoseconds: i64 = 0,
}

fn timestamp_is_zero(timestamp: Timestamp) -> bool {
    return timestamp.UnixSeconds == EMPTY && timestamp.Nanoseconds == 0;
}

fn timestamp_has_valid_nanoseconds(timestamp: Timestamp) -> bool {
    return timestamp.Nanoseconds >= 0 && timestamp.Nanoseconds < 1000000000;
}

extern fn gotro_t_local_offset(unix_seconds: i64, utc_offset_seconds: i64&) -> i32;

const PosixRuleJulian:    i64 = 1;
const PosixRuleDayOfYear: i64 = 2;
const PosixRuleMonthWeek: i64 = 3;

struct PosixRule {
    kind:    i64 = 0,
    day:     i64 = 0,
    week:    i64 = 0,
    month:   i64 = 0,
    weekday: i64 = 0,
    seconds: i64 = 0,
}

// Location keeps the offsets and explicit transition table from a TZif file.
// The name and all table entries are owned by this value.
root struct Location {
    Name:            u8[>..]   = [],
    Offsets:         i64[>..]  = [],
    IsDST:           bool[>..] = [],
    Transitions:     i64[>..]  = [],
    TransitionTypes: u8[>..]   = [],
    DefaultType:     i64       = 0,
    FooterValid:     bool      = false,
    FooterHasDST:    bool      = false,
    FooterStdOffset: i64       = 0,
    FooterDstOffset: i64       = 0,
    FooterStart:     PosixRule = PosixRule {},
    FooterEnd:       PosixRule = PosixRule {},
}

// Goose time values use Unix seconds. Direct To* formatters render UTC, while
// current-time and UnixTo* helpers use the host's local zone, matching Go.
// UnixAtOffset adds a caller-supplied fixed UTC offset so UTC formatters can
// render local wall time. The offset must be under 24 hours in either
// direction; callers must resolve timezone and DST rules.
fn UnixAtOffset(unix_seconds: i64, utc_offset_seconds: i64) -> i64, bool {
    if utc_offset_seconds <= -86400 || utc_offset_seconds >= 86400 { return 0, false; }
    if unix_seconds == EMPTY { return EMPTY, true; }

    let max_i64 = 0x7FFFFFFFFFFFFFFF as! i64;
    let min_i64 = -max_i64 - 1;
    if utc_offset_seconds > 0 && unix_seconds > max_i64 - utc_offset_seconds { return 0, false; }
    if utc_offset_seconds < 0 && unix_seconds < min_i64 - utc_offset_seconds { return 0, false; }
    return unix_seconds + utc_offset_seconds, true;
}

// LoadLocation follows Go's Unix search order: UTC names, Local, ZONEINFO,
// then the standard system zoneinfo directories. ZONEINFO may name a
// directory or Go-compatible uncompressed zip file.
fn LoadLocation(name: const u8[:], out: Location&) -> bool {
    clear_location(out);
    if name.len == 0 || name == "UTC" {
        init_utc_location(out);
        return true;
    }
    if name == "Local" {
        var tz: u8[>..] = [];
        if !env("TZ", tz) { return load_location_file("Local", "/etc/localtime", out); }
        if tz.len > 0 && tz[0] == ':' { return load_local_tz(tz[1..], out); }
        return load_local_tz(tz, out);
    }
    if !valid_location_name(name) { return false; }

    var zoneinfo_root: u8[>..] = [];
    if env("ZONEINFO", zoneinfo_root) && zoneinfo_root.len > 0 && LoadLocationFrom(zoneinfo_root, name, out) { return true; }
    if LoadLocationFrom("/usr/share/zoneinfo", name, out) { return true; }
    if LoadLocationFrom("/usr/share/lib/zoneinfo", name, out) { return true; }
    return LoadLocationFrom("/usr/lib/zoneinfo", name, out);
}

fn load_local_tz(tz: const u8[:], out: Location&) -> bool {
    if tz.len == 0 || tz == "UTC" {
        init_utc_location(out);
        return true;
    }
    if tz[0] == '/' {
        let location_name = if tz == "/etc/localtime" { "Local" } else { tz };
        if load_location_file(location_name, tz, out) { return true; }
        init_utc_location(out);
        return true;
    }
    if LoadLocationFrom("/usr/share/zoneinfo", tz, out) { return true; }
    if LoadLocationFrom("/usr/share/lib/zoneinfo", tz, out) { return true; }
    if LoadLocationFrom("/usr/lib/locale/TZ", tz, out) { return true; }
    if LoadLocationFrom("/etc/zoneinfo", tz, out) { return true; }
    init_utc_location(out);
    return true;
}

// LoadLocationFrom reads name beneath a directory root or from an uncompressed
// zip file whose path ends in .zip.
fn LoadLocationFrom(root: const u8[:], name: const u8[:], out: Location&) -> bool {
    clear_location(out);
    if root.len == 0 || !valid_location_name(name) { return false; }
    if root.len >= 4 && root[root.len - 4..] == ".zip" { return load_location_zip_file(name, root, out); }
    return load_location_file(name, str(root, "/", name), out);
}

fn init_utc_location(location: Location&) {
    clear_location(location);
    location.Name = "UTC";
    location.Offsets.push(0);
    location.IsDST.push(false);
}

// Go's time package also accepts uncompressed ZIP entries for zoneinfo data.
fn load_location_zip_file(name: const u8[:], zip_path: const u8[:], out: Location&) -> bool {
    let data = L::ReadFile(zip_path);
    if data.len < 22 { return false; }
    let end_record = data.len - 22;
    let end_signature, signature_ok = location_zip_u32(data, end_record);
    let comment_length, comment_length_ok = location_zip_u16(data, end_record + 20);
    if !signature_ok || end_signature != 0x06054B50 || !comment_length_ok || comment_length != 0 { return false; }

    let entry_count, entry_count_ok = location_zip_u16(data, end_record + 10);
    let directory_size, directory_size_ok = location_zip_u32(data, end_record + 12);
    let directory_offset, directory_offset_ok = location_zip_u32(data, end_record + 16);
    if !entry_count_ok || !directory_size_ok || !directory_offset_ok || directory_offset + directory_size > end_record { return false; }

    var cursor = directory_offset;
    let directory_end = directory_offset + directory_size;
    for _ in entry_count {
        if cursor + 46 > directory_end { return false; }
        let signature, signature_ok = location_zip_u32(data, cursor);
        if !signature_ok || signature != 0x02014B50 { return false; }
        let method, method_ok = location_zip_u16(data, cursor + 10);
        let uncompressed_size, uncompressed_size_ok = location_zip_u32(data, cursor + 24);
        let name_length, name_length_ok = location_zip_u16(data, cursor + 28);
        let extra_length, extra_length_ok = location_zip_u16(data, cursor + 30);
        let entry_comment_length, entry_comment_length_ok = location_zip_u16(data, cursor + 32);
        let local_offset, local_offset_ok = location_zip_u32(data, cursor + 42);
        if !method_ok || !uncompressed_size_ok || !name_length_ok || !extra_length_ok || !entry_comment_length_ok || !local_offset_ok {
            return false;
        }
        let entry_end = cursor + 46 + name_length + extra_length + entry_comment_length;
        if entry_end > directory_end { return false; }
        let entry_name = data[cursor + 46..cursor + 46 + name_length];
        cursor = entry_end;
        if entry_name != name { continue; }
        if method != 0 || local_offset + 30 > data.len { return false; }

        let local_signature, local_signature_ok = location_zip_u32(data, local_offset);
        let local_method, local_method_ok = location_zip_u16(data, local_offset + 8);
        let local_name_length, local_name_length_ok = location_zip_u16(data, local_offset + 26);
        let local_extra_length, local_extra_length_ok = location_zip_u16(data, local_offset + 28);
        if !local_signature_ok || !local_method_ok || !local_name_length_ok || !local_extra_length_ok
            || local_signature != 0x04034B50 || local_method != method || local_name_length != name_length {
            return false;
        }
        let local_name_end = local_offset + 30 + local_name_length;
        let zone_start = local_name_end + local_extra_length;
        if local_name_end > data.len || zone_start < local_name_end || zone_start + uncompressed_size > data.len
            || data[local_offset + 30..local_name_end] != name {
            return false;
        }
        return ParseLocationData(name, data[zone_start..zone_start + uncompressed_size], out);
    }
    return false;
}

fn location_zip_u16(data: u8[:], offset: i64) -> i64, bool {
    if offset < 0 || offset + 2 > data.len { return 0, false; }
    return data[offset] | ((data[offset + 1] as i64) << 8), true;
}

fn location_zip_u32(data: u8[:], offset: i64) -> i64, bool {
    if offset < 0 || offset + 4 > data.len { return 0, false; }
    return data[offset] | ((data[offset + 1] as i64) << 8) | ((data[offset + 2] as i64) << 16)
        | ((data[offset + 3] as i64) << 24), true;
}

fn load_location_file(name: const u8[:], path: const u8[:], out: Location&) -> bool {
    let data = L::ReadFile(path);
    if data.len == 0 { return false; }
    return ParseLocationData(name, data, out);
}

// ParseLocationData reads the TZif v1/v2/v3/v4 transition table used by Go's
// time package. Transition timestamps are Unix seconds and type offsets are
// seconds east of UTC. The POSIX footer is parsed for dates beyond the final
// explicit transition.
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
    if version != 0 {
        let footer_start = block_start + block_size;
        if footer_start < data.len && data[footer_start] == '\n' {
            var footer_end = footer_start + 1;
            while footer_end < data.len && data[footer_end] != '\n' { footer_end += 1; }
            if footer_end < data.len && footer_end > footer_start + 1 {
                parse_posix_footer(data[footer_start + 1..footer_end], out);
            }
        }
    }
    return true;
}

fn LocationOffsetAt(unix_seconds: i64, location: Location&) -> i64, bool {
    if location.Offsets.len == 0 || location.Transitions.len != location.TransitionTypes.len || location.DefaultType < 0 || location.DefaultType >= location.Offsets.len { return 0, false; }
    if location.FooterValid && (location.Transitions.len == 0 || unix_seconds > location.Transitions[location.Transitions.len - 1]) {
        return posix_footer_offset(unix_seconds, location);
    }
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

// LocalOffsetAt asks the platform C runtime for the local timezone offset at
// this instant. The runtime keeps its timezone data cached, so this does not
// parse TZif data on each call.
fn LocalOffsetAt(unix_seconds: i64) -> i64, bool {
    var offset = 0;
    if gotro_t_local_offset(unix_seconds, offset) != 1 { return 0, false; }
    return offset, true;
}

fn local_offset_for_formatting(unix_seconds: i64) -> i64, bool {
    let offset, system_ok = LocalOffsetAt(unix_seconds);
    if system_ok { return offset, true; }

    // libc's tm year is too narrow for the full int64 Unix range. Fall back
    // to the TZif footer already supported by Location when localtime_r fails.
    var local: Location = Location {};
    if !LoadLocation("Local", local) { return 0, false; }
    return LocationOffsetAt(unix_seconds, local);
}

// UnixAtLocal converts Unix seconds to local wall-clock seconds, matching
// time.Unix(...).In(time.Local). Feed the result to UTC formatters.
fn UnixAtLocal(unix_seconds: i64) -> i64, bool {
    let offset, ok = local_offset_for_formatting(unix_seconds);
    if !ok { return 0, false; }
    return UnixAtOffset(unix_seconds, offset);
}

fn local_unix_seconds(unix_seconds: i64) -> i64 {
    let offset, ok = local_offset_for_formatting(unix_seconds);
    if !ok { return unix_seconds; }
    let local_seconds, fits = UnixAtOffset(unix_seconds, offset);
    if fits { return local_seconds; }
    return unix_offset_wrapped(unix_seconds, offset);
}

fn unix_offset_wrapped(unix_seconds: i64, offset: i64) -> i64 {
    if offset >= 0 { return ((unix_seconds as! u64) + (offset as! u64)) as! i64; }
    return ((unix_seconds as! u64) - ((-offset) as! u64)) as! i64;
}

// The Go time.Time formatters use the time value's location. These variants
// retain Goose's explicit Unix-second representation while matching that
// behavior when callers pass the corresponding Location.
fn ToIsoStrAtLocation(unix_seconds: i64, location: Location&) -> u8[>..], bool {
    let local_seconds, ok = UnixAtLocation(unix_seconds, location);
    if !ok { return [], false; }
    return ToIsoStr(local_seconds), true;
}

fn ToDateStrAtLocation(unix_seconds: i64, location: Location&) -> u8[>..], bool {
    let local_seconds, ok = UnixAtLocation(unix_seconds, location);
    if !ok { return [], false; }
    return ToDateStr(local_seconds), true;
}

fn ToDateTimeStrAtLocation(unix_seconds: i64, location: Location&) -> u8[>..], bool {
    let local_seconds, ok = UnixAtLocation(unix_seconds, location);
    if !ok { return [], false; }
    return ToDateTimeStr(local_seconds), true;
}

fn ToHumanStrAtLocation(unix_seconds: i64, location: Location&) -> u8[>..], bool {
    let local_seconds, ok = UnixAtLocation(unix_seconds, location);
    if !ok { return [], false; }
    return ToHumanStr(local_seconds), true;
}

fn ToDateHourStrAtLocation(unix_seconds: i64, location: Location&) -> u8[>..], bool {
    let local_seconds, ok = UnixAtLocation(unix_seconds, location);
    if !ok { return [], false; }
    return ToDateHourStr(local_seconds), true;
}

fn ToHhmmssStrAtLocation(unix_seconds: i64, location: Location&) -> u8[>..], bool {
    let local_seconds, ok = UnixAtLocation(unix_seconds, location);
    if !ok { return [], false; }
    return ToHhmmssStr(local_seconds), true;
}

fn WeekdayAtLocation(unix_seconds: i64, location: Location&) -> i64, bool {
    let local_seconds, ok = UnixAtLocation(unix_seconds, location);
    if !ok { return 0, false; }
    return Weekday(local_seconds), true;
}

fn YearDayAtLocation(unix_seconds: i64, location: Location&) -> i64, bool {
    let local_seconds, ok = UnixAtLocation(unix_seconds, location);
    if !ok { return 0, false; }
    return YearDay(local_seconds), true;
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
    location.FooterValid = false;
    location.FooterHasDST = false;
    location.FooterStdOffset = 0;
    location.FooterDstOffset = 0;
    location.FooterStart = PosixRule {};
    location.FooterEnd = PosixRule {};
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

fn parse_posix_footer(text: const u8[:], location: Location&) -> bool {
    var index, name_ok = posix_name_end(text, 0);
    if !name_ok { return false; }
    let standard_posix_offset, next_index, standard_ok = posix_clock(text, index);
    if !standard_ok { return false; }
    index = next_index;
    let standard_offset = -standard_posix_offset;
    var daylight_offset = standard_offset + 3600;
    var start_rule = PosixRule {};
    var end_rule = PosixRule {};

    if index == text.len {
        location.FooterStdOffset = standard_offset;
        location.FooterDstOffset = standard_offset;
        location.FooterHasDST = false;
        location.FooterStart = start_rule;
        location.FooterEnd = end_rule;
        location.FooterValid = true;
        return true;
    }

    index, name_ok = posix_name_end(text, index);
    if !name_ok { return false; }
    if index < text.len && text[index] != ',' && text[index] != ';' {
        let daylight_posix_offset, next_daylight_index, daylight_ok = posix_clock(text, index);
        if !daylight_ok { return false; }
        daylight_offset = -daylight_posix_offset;
        index = next_daylight_index;
    }

    if index == text.len {
        // Go's tzset uses these defaults when a daylight name has no rules.
        start_rule = PosixRule { kind: PosixRuleMonthWeek, month: 3, week: 2, weekday: 0, seconds: 7200 };
        end_rule = PosixRule { kind: PosixRuleMonthWeek, month: 11, week: 1, weekday: 0, seconds: 7200 };
    } else {
        if text[index] != ',' && text[index] != ';' { return false; }
        index += 1;
        let parsed_start, next_start_index, start_ok = posix_rule(text, index);
        if !start_ok || next_start_index >= text.len || text[next_start_index] != ',' { return false; }
        index = next_start_index + 1;
        let parsed_end, next_end_index, end_ok = posix_rule(text, index);
        if !end_ok || next_end_index != text.len { return false; }
        start_rule = parsed_start;
        end_rule = parsed_end;
    }

    location.FooterStdOffset = standard_offset;
    location.FooterDstOffset = daylight_offset;
    location.FooterHasDST = true;
    location.FooterStart = start_rule;
    location.FooterEnd = end_rule;
    location.FooterValid = true;
    return true;
}

fn posix_name_end(text: const u8[:], start: i64) -> i64, bool {
    if start < 0 || start >= text.len { return start, false; }
    if text[start] == '<' {
        var end = start + 1;
        while end < text.len && text[end] != '>' { end += 1; }
        if end >= text.len || end == start + 1 { return start, false; }
        return end + 1, true;
    }
    var end = start;
    while end < text.len {
        let char = text[end];
        if (char >= '0' && char <= '9') || char == '+' || char == '-' || char == ',' || char == ';' { break; }
        end += 1;
    }
    if end - start < 3 { return start, false; }
    return end, true;
}

fn posix_number(text: const u8[:], start: i64, minimum: i64, maximum: i64) -> i64, i64, bool {
    if start < 0 || start >= text.len { return 0, start, false; }
    var index = start;
    var value: i64 = 0;
    while index < text.len {
        let char = text[index];
        if char < '0' || char > '9' { break; }
        let digit = (char as! i64) - 48;
        if value > (maximum - digit) / 10 { return 0, index, false; }
        value = value * 10 + digit;
        index += 1;
    }
    if index == start || value < minimum { return 0, start, false; }
    return value, index, true;
}

// posix_clock parses the POSIX-signed hour[:minute[:second]] form used for
// both UTC offsets and transition times. Offsets are negated by the caller.
fn posix_clock(text: const u8[:], start: i64) -> i64, i64, bool {
    if start < 0 || start >= text.len { return 0, start, false; }
    var index = start;
    var sign: i64 = 1;
    if text[index] == '+' { index += 1; }
    else if text[index] == '-' { sign = -1; index += 1; }
    let hours, after_hours, hours_ok = posix_number(text, index, 0, 168);
    if !hours_ok { return 0, start, false; }
    index = after_hours;
    var seconds = hours * 3600;
    if index < text.len && text[index] == ':' {
        let minutes, after_minutes, minutes_ok = posix_number(text, index + 1, 0, 59);
        if !minutes_ok { return 0, start, false; }
        seconds += minutes * 60;
        index = after_minutes;
        if index < text.len && text[index] == ':' {
            let extra_seconds, after_seconds, seconds_ok = posix_number(text, index + 1, 0, 59);
            if !seconds_ok { return 0, start, false; }
            seconds += extra_seconds;
            index = after_seconds;
        }
    }
    return seconds * sign, index, true;
}

fn posix_rule(text: const u8[:], start: i64) -> PosixRule, i64, bool {
    var rule = PosixRule { seconds: 7200 };
    if start < 0 || start >= text.len { return rule, start, false; }
    var index = start;
    if text[index] == 'J' {
        let day, next_index, ok = posix_number(text, index + 1, 1, 365);
        if !ok { return rule, start, false; }
        rule.kind = PosixRuleJulian;
        rule.day = day;
        index = next_index;
    } else if text[index] == 'M' {
        let month, after_month, month_ok = posix_number(text, index + 1, 1, 12);
        if !month_ok || after_month >= text.len || text[after_month] != '.' { return rule, start, false; }
        let week, after_week, week_ok = posix_number(text, after_month + 1, 1, 5);
        if !week_ok || after_week >= text.len || text[after_week] != '.' { return rule, start, false; }
        let weekday, after_weekday, weekday_ok = posix_number(text, after_week + 1, 0, 6);
        if !weekday_ok { return rule, start, false; }
        rule.kind = PosixRuleMonthWeek;
        rule.month = month;
        rule.week = week;
        rule.weekday = weekday;
        index = after_weekday;
    } else {
        let day, next_index, ok = posix_number(text, index, 0, 365);
        if !ok { return rule, start, false; }
        rule.kind = PosixRuleDayOfYear;
        rule.day = day;
        index = next_index;
    }

    if index < text.len && text[index] == '/' {
        let seconds, next_index, ok = posix_clock(text, index + 1);
        if !ok { return rule, start, false; }
        rule.seconds = seconds;
        index = next_index;
    }
    return rule, index, true;
}

fn posix_footer_offset(unix_seconds: i64, location: Location&) -> i64, bool {
    if !location.FooterHasDST { return location.FooterStdOffset, true; }
    let year = civil_year_from_unix(unix_seconds);
    let start, start_ok = posix_transition(year, location.FooterStart, location.FooterStdOffset);
    let end, end_ok = posix_transition(year, location.FooterEnd, location.FooterDstOffset);
    if !start_ok || !end_ok { return 0, false; }
    if start == end { return location.FooterStdOffset, true; }
    if start < end {
        if unix_seconds >= start && unix_seconds < end { return location.FooterDstOffset, true; }
        return location.FooterStdOffset, true;
    }
    // In southern-hemisphere rules the daylight interval spans New Year.
    if unix_seconds >= start || unix_seconds < end { return location.FooterDstOffset, true; }
    return location.FooterStdOffset, true;
}

fn posix_transition(year: i64, rule: PosixRule, offset_before_transition: i64) -> i64, bool {
    var day_index: i64 = 0;
    if rule.kind == PosixRuleJulian {
        day_index = rule.day - 1;
        if is_leap_year(year) && rule.day >= 60 { day_index += 1; }
    } else if rule.kind == PosixRuleDayOfYear {
        day_index = rule.day;
    } else if rule.kind == PosixRuleMonthWeek {
        let first_day = days_from_civil(year, rule.month, 1);
        var first_weekday = (first_day + 4) % 7;
        if first_weekday < 0 { first_weekday += 7; }
        let month_day = 1 + (rule.weekday - first_weekday + 7) % 7 + (rule.week - 1) * 7;
        let actual_month_day = if month_day > month_days(year, rule.month) { month_day - 7 } else { month_day };
        day_index = days_from_civil(year, rule.month, actual_month_day) - days_from_civil(year, 1, 1);
    } else {
        return 0, false;
    }

    let year_days = days_from_civil(year, 1, 1);
    let max_i64 = 0x7FFFFFFFFFFFFFFF as! i64;
    let min_i64 = -max_i64 - 1;
    if year_days > max_i64 / 86400 || year_days < min_i64 / 86400 { return 0, false; }
    let year_start = year_days * 86400;
    let day_seconds = day_index * 86400;
    let delta = day_seconds + rule.seconds - offset_before_transition;
    if delta > 0 && year_start > max_i64 - delta { return 0, false; }
    if delta < 0 && year_start < min_i64 - delta { return 0, false; }
    return year_start + delta, true;
}

fn civil_year_from_unix(unix_seconds: i64) -> i64 {
    let days = floor_div(unix_seconds, 86400);
    let shifted = days + 719468;
    let era = floor_div(shifted, 146097);
    let day_of_era = shifted - era * 146097;
    let year_of_era = (day_of_era - day_of_era / 1460 + day_of_era / 36524 - day_of_era / 146096) / 365;
    var year = year_of_era + era * 400;
    let day_of_year = day_of_era - (365 * year_of_era + year_of_era / 4 - year_of_era / 100);
    let month_prime = (5 * day_of_year + 2) / 153;
    let month = if month_prime < 10 { month_prime + 3 } else { month_prime - 9 };
    if month <= 2 { year += 1; }
    return year;
}

fn is_leap_year(year: i64) -> bool {
    return year % 400 == 0 || (year % 4 == 0 && year % 100 != 0);
}

fn ToDateStr(unix_seconds: i64) -> u8[>..] {
    if unix_seconds == EMPTY { return []; }
    return unix_date_str(unix_seconds);
}

// ToDateStr formats a UTC Timestamp, ignoring sub-second precision.
fn ToDateStr(timestamp: Timestamp) -> u8[>..] {
    if timestamp_is_zero(timestamp) || !timestamp_has_valid_nanoseconds(timestamp) { return []; }
    return unix_date_str(timestamp.UnixSeconds);
}

fn ToIsoStr(unix_seconds: i64) -> u8[>..] {
    if unix_seconds == EMPTY { return []; }
    let date_time = ToDateTimeStr(unix_seconds);
    let separator = find(date_time, " ");
    if separator < 0 { return []; }
    return str(date_time[..separator], "T", date_time[separator + 1..]);
}

// ToIsoStr preserves Go's six-digit fractional precision for a UTC Timestamp.
fn ToIsoStr(timestamp: Timestamp) -> u8[>..] {
    if timestamp_is_zero(timestamp) || !timestamp_has_valid_nanoseconds(timestamp) { return []; }
    let date_time = unix_datetime_str(timestamp.UnixSeconds);
    let separator = find(date_time, " ");
    if separator < 0 { return []; }
    var result = str(date_time[..separator], "T", date_time[separator + 1..]);
    append_iso_fraction(result, timestamp.Nanoseconds);
    return result;
}

fn ToDateTimeStr(unix_seconds: i64) -> u8[>..] {
    if unix_seconds == EMPTY { return []; }
    return unix_datetime_str(unix_seconds);
}

// ToDateTimeStr formats a UTC Timestamp, ignoring sub-second precision.
fn ToDateTimeStr(timestamp: Timestamp) -> u8[>..] {
    if timestamp_is_zero(timestamp) || !timestamp_has_valid_nanoseconds(timestamp) { return []; }
    return unix_datetime_str(timestamp.UnixSeconds);
}

fn unix_date_str(unix_seconds: i64) -> u8[>..] {
    // Go's March-based absolute calendar preserves its int64 edge behavior;
    // the unsigned day arithmetic also avoids floor-day multiplication overflow.
    let absolute_days = unix_absolute_seconds(unix_seconds) / 86400;
    let d = absolute_days * 4 + 3;
    let century = d / 146097;
    let century_day = (d % 146097) | 3;
    let year_of_century = century_day / 1461;
    let absolute_day_of_year = (century_day % 1461) / 4;
    let month_day = 5 * absolute_day_of_year + 461;
    let absolute_month = month_day / 153;
    let day = (month_day % 153) / 5 + 1;
    let jan_feb = if absolute_day_of_year >= 306 { 1 } else { 0 };
    let year = (century * 100) as! i64 - 292277022400 + year_of_century as! i64 + jan_feb;
    let month = absolute_month as! i64 - jan_feb * 12;
    let year_width = if year < 0 { 5 } else { 4 };
    var result: u8[>..] = [];
    format_int(result, year, 10, year_width, '0');
    result.push('-');
    format_int(result, month, 10, 2, '0');
    result.push('-');
    format_int(result, day as! i64, 10, 2, '0');
    return result;
}

fn unix_datetime_str(unix_seconds: i64) -> u8[>..] {
    let date = unix_date_str(unix_seconds);
    let second_of_day = unix_absolute_seconds(unix_seconds) % 86400;
    var result: u8[>..] = [];
    result.append(date);
    result.push(' ');
    format_int(result, (second_of_day / 3600) as! i64, 10, 2, '0');
    result.push(':');
    format_int(result, ((second_of_day / 60) % 60) as! i64, 10, 2, '0');
    result.push(':');
    format_int(result, (second_of_day % 60) as! i64, 10, 2, '0');
    return result;
}

fn unix_absolute_seconds(unix_seconds: i64) -> u64 {
    if unix_seconds >= 0 { return (unix_seconds as! u64) + UNIX_TO_ABSOLUTE_SECONDS; }
    // Avoid negating MinInt64 while producing Go's modulo-2^64 absolute value.
    let magnitude = ((-(unix_seconds + 1)) as! u64) + 1;
    if magnitude <= UNIX_TO_ABSOLUTE_SECONDS { return UNIX_TO_ABSOLUTE_SECONDS - magnitude; }
    let wrapped_magnitude = magnitude - UNIX_TO_ABSOLUTE_SECONDS;
    return 0xFFFFFFFFFFFFFFFF - wrapped_magnitude + 1;
}

fn ToDateHourStr(unix_seconds: i64) -> u8[>..] {
    if unix_seconds == EMPTY { return []; }
    let text = ToDateTimeStr(unix_seconds);
    let separator = find(text, " ");
    if separator < 0 { return []; }
    return str(text[..separator + 6]);
}

// ToDateHourStr formats a UTC Timestamp, ignoring sub-second precision.
fn ToDateHourStr(timestamp: Timestamp) -> u8[>..] {
    if timestamp_is_zero(timestamp) || !timestamp_has_valid_nanoseconds(timestamp) { return []; }
    let text = unix_datetime_str(timestamp.UnixSeconds);
    let separator = find(text, " ");
    if separator < 0 { return []; }
    return str(text[..separator + 6]);
}

fn ToHhmmssStr(unix_seconds: i64) -> u8[>..] {
    if unix_seconds == EMPTY { return []; }
    let second_of_day = unix_absolute_seconds(unix_seconds) % 86400;
    var result: u8[>..] = [];
    format_int(result, (second_of_day / 3600) as! i64, 10, 2, '0');
    format_int(result, ((second_of_day / 60) % 60) as! i64, 10, 2, '0');
    format_int(result, (second_of_day % 60) as! i64, 10, 2, '0');
    return result;
}

// ToHhmmssStr formats a UTC Timestamp, ignoring sub-second precision.
fn ToHhmmssStr(timestamp: Timestamp) -> u8[>..] {
    if timestamp_is_zero(timestamp) || !timestamp_has_valid_nanoseconds(timestamp) { return []; }
    return ToHhmmssStr(timestamp.UnixSeconds);
}

fn UnixToFile(unix_seconds: i64) -> u8[>..] {
    let text = unix_datetime_str(local_unix_seconds(unix_seconds));
    let space = find(text, " ");
    assert(space > 0);
    let year, month, day = unix_date_components(text[..space]);
    let clock = text[space + 1..];
    return str(year, month, day, "_", clock[0..2], clock[3..5], clock[6..8]);
}

fn UnixToDateTimeStr(unix_seconds: i64) -> u8[>..] {
    return unix_datetime_str(local_unix_seconds(unix_seconds));
}

fn UnixToDateTimeStr(unix_seconds: f64) -> u8[>..] {
    return unix_datetime_str(local_unix_seconds(unix_seconds as! i64));
}

fn UnixToDateStr(unix_seconds: i64) -> u8[>..] {
    return unix_date_str(local_unix_seconds(unix_seconds));
}

fn UnixToDateStr(unix_seconds: f64) -> u8[>..] {
    return unix_date_str(local_unix_seconds(unix_seconds as! i64));
}

fn UnixToHumanDateStr(unix_seconds: i64) -> u8[>..] {
    let text = unix_date_str(local_unix_seconds(unix_seconds));
    let year, month_text, day_text = unix_date_components(text);
    let month, month_ok = parse_int(month_text);
    let day, day_ok = parse_int(day_text);
    assert(month_ok && day_ok);
    var result: u8[>..] = [];
    format_int(result, day);
    result.push(' ');
    result.append(month_name(month));
    result.push(' ');
    result.append(year);
    return result;
}

fn UnixToHumanDateStr(unix_seconds: f64) -> u8[>..] {
    return UnixToHumanDateStr(unix_seconds as! i64);
}

fn UnixToHumanStr(unix_seconds: i64) -> u8[>..] {
    return unix_to_human_str(local_unix_seconds(unix_seconds));
}

fn UnixToHumanStr(unix_seconds: f64) -> u8[>..] {
    return UnixToHumanStr(unix_seconds as! i64);
}

fn unix_to_human_str(unix_seconds: i64) -> u8[>..] {
    let time = unix_datetime_str(unix_seconds);
    let space = find(time, " ");
    assert(space > 0);
    let year, month_text, day_text = unix_date_components(time[..space]);
    let month, month_ok = parse_int(month_text);
    let day, day_ok = parse_int(day_text);
    assert(month_ok && day_ok);
    var result: u8[>..] = [];
    format_int(result, day);
    result.push('-');
    result.append(month_name(month));
    result.push('-');
    result.append(year);
    result.push(' ');
    result.append(time[space + 1..]);
    return result;
}

fn unix_date_components(date: const u8[:]) -> const u8[:], const u8[:], const u8[:] {
    assert(date.len > 0);
    var year_end = find(date, "-");
    if date[0] == '-' { year_end = find(date[1..], "-") + 1; }
    assert(year_end > 0 && year_end + 1 < date.len);
    let month_separator = find(date[year_end + 1..], "-");
    assert(month_separator > 0);
    let month_end = year_end + 1 + month_separator;
    return date[..year_end], date[year_end + 1..month_end], date[month_end + 1..];
}

fn ToHumanStr(unix_seconds: i64) -> u8[>..] {
    if unix_seconds == EMPTY { return []; }
    return unix_to_human_str(unix_seconds);
}

// ToHumanStr formats a UTC Timestamp, ignoring sub-second precision.
fn ToHumanStr(timestamp: Timestamp) -> u8[>..] {
    if timestamp_is_zero(timestamp) || !timestamp_has_valid_nanoseconds(timestamp) { return []; }
    return unix_to_human_str(timestamp.UnixSeconds);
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

fn timestamp_before(first: Timestamp, second: Timestamp) -> bool {
    return first.UnixSeconds < second.UnixSeconds ||
        (first.UnixSeconds == second.UnixSeconds && first.Nanoseconds < second.Nanoseconds);
}

// IsValidTimeRange compares UTC instants with exclusive boundaries.
fn IsValidTimeRange(start: Timestamp, end: Timestamp, check: Timestamp) -> bool {
    assert(timestamp_has_valid_nanoseconds(start));
    assert(timestamp_has_valid_nanoseconds(end));
    assert(timestamp_has_valid_nanoseconds(check));
    return timestamp_before(start, check) && timestamp_before(check, end);
}

fn Weekday(unix_seconds: i64) -> i64 {
    let days = floor_div(unix_seconds, 86400);
    var weekday = (days + 4) % 7;
    if weekday < 0 { weekday += 7; }
    return weekday;
}

fn Weekday() -> i64 {
    return Weekday(local_unix_seconds(Epoch()));
}

fn YearDay(unix_seconds: i64) -> i64 {
    let date = unix_date_str(unix_seconds);
    let year, year_ok = parse_int(date[0..4]);
    assert(year_ok);
    let start = days_from_civil(year, 1, 1) * 86400;
    return floor_div(unix_seconds, 86400) - floor_div(start, 86400) + 1;
}

fn AgeAt(birthdate: i64, point: i64) -> f64 {
    let elapsed_hours = elapsed_hours_saturated(point, birthdate);
    return elapsed_hours / 24.0 / 365.25;
}

// AgeAtTimestamp matches Go AgeAt using nanosecond-resolution UTC instants.
// Nanoseconds must be in [0, 1_000_000_000), as in time.Time.
fn AgeAtTimestamp(birthdate: Timestamp, point: Timestamp) -> f64 {
    assert(birthdate.Nanoseconds >= 0 && birthdate.Nanoseconds < 1000000000);
    assert(point.Nanoseconds >= 0 && point.Nanoseconds < 1000000000);
    let elapsed_hours = elapsed_timestamp_hours_saturated(point, birthdate);
    return elapsed_hours / 24.0 / 365.25;
}

// AgeAt matches Go's time.Time API using nanosecond-resolution UTC instants.
fn AgeAt(birthdate: Timestamp, point: Timestamp) -> f64 {
    return AgeAtTimestamp(birthdate, point);
}

// AgeTimestamp computes age at the current system time with nanosecond
// precision, matching Go Age's time.Since behavior.
fn AgeTimestamp(birthdate: Timestamp) -> f64 {
    let now_nanoseconds = time_ns();
    let now_seconds = floor_div(now_nanoseconds, 1000000000);
    let now_fraction = now_nanoseconds - now_seconds * 1000000000;
    return AgeAtTimestamp(
        birthdate,
        Timestamp { UnixSeconds: now_seconds, Nanoseconds: now_fraction },
    );
}

fn Age(birthdate: i64) -> f64 {
    let elapsed_hours = elapsed_hours_saturated(Epoch(), birthdate);
    return elapsed_hours / 24.0 / 365.25;
}

// Age matches Go's time.Time API using a nanosecond-resolution UTC instant.
fn Age(birthdate: Timestamp) -> f64 {
    return AgeTimestamp(birthdate);
}

fn elapsed_timestamp_hours_saturated(later: Timestamp, earlier: Timestamp) -> i64 {
    let later_is_at_or_after = later.UnixSeconds > earlier.UnixSeconds ||
        (later.UnixSeconds == earlier.UnixSeconds && later.Nanoseconds >= earlier.Nanoseconds);
    if later_is_at_or_after {
        return positive_timestamp_hours(later, earlier);
    }
    return -positive_timestamp_hours(earlier, later);
}

fn positive_timestamp_hours(later: Timestamp, earlier: Timestamp) -> i64 {
    const max_hours: i64 = 2562047;
    let max_i64 = 0x7FFFFFFFFFFFFFFF as! i64;
    if earlier.UnixSeconds < 0 && later.UnixSeconds > max_i64 + earlier.UnixSeconds {
        return max_hours;
    }
    var elapsed_seconds = later.UnixSeconds - earlier.UnixSeconds;
    if later.Nanoseconds < earlier.Nanoseconds { elapsed_seconds--; }
    if elapsed_seconds >= 9223372036 { return max_hours; }
    return elapsed_seconds / 3600;
}

// Go's time.Sub saturates at time.Duration's range before Age/AgeAt divide
// by one hour. Match that limit and avoid overflowing the Unix-second delta.
fn elapsed_hours_saturated(later: i64, earlier: i64) -> i64 {
    const max_hours: i64 = 2562047;
    let max_i64 = 0x7FFFFFFFFFFFFFFF as! i64;
    let min_i64 = -max_i64 - 1;

    if later >= earlier {
        if earlier < 0 && later > max_i64 + earlier { return max_hours; }
        let hours = (later - earlier) / 3600;
        return if hours > max_hours { max_hours } else { hours };
    }

    if earlier > 0 && later < min_i64 + earlier { return -max_hours; }
    let hours = (later - earlier) / 3600;
    return if hours < -max_hours { -max_hours } else { hours };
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
    return iso_nano_str(time_ns(), true);
}

fn ToIsoNanoStr(unix_nanoseconds: i64) -> u8[>..] {
    return iso_nano_str(unix_nanoseconds, false);
}

// ToIsoNanoStrAtLocation formats Unix seconds and nanoseconds in an IANA
// location, preserving Go's full time.Time range and six-digit ISO precision.
// Fractional seconds are truncated to six digits with trailing zeros omitted.
fn ToIsoNanoStrAtLocation(unix_seconds: i64, nanoseconds: i64, location: Location&) -> u8[>..], bool {
    if nanoseconds < 0 || nanoseconds >= 1000000000 { return [], false; }
    let local_seconds, ok = UnixAtLocation(unix_seconds, location);
    if !ok { return [], false; }
    var result = ToIsoStr(local_seconds);
    append_iso_fraction(result, nanoseconds);
    return result, true;
}

fn iso_nano_str(unix_nanoseconds: i64, use_local_zone: bool) -> u8[>..] {
    var seconds = floor_div(unix_nanoseconds, 1000000000);
    let nanoseconds = unix_nanoseconds - seconds * 1000000000;
    if use_local_zone { seconds = local_unix_seconds(seconds); }
    var result: u8[>..] = [];
    result.append(ToIsoStr(seconds));
    append_iso_fraction(result, nanoseconds);
    return result;
}

fn append_iso_fraction(result: u8[>..]&, nanoseconds: i64) {
    let micros = nanoseconds / 1000;
    if micros > 0 {
        var fraction: u8[>..] = [];
        format_int(fraction, micros, 10, 6, '0');
        while fraction.len > 0 && fraction[fraction.len - 1] == '0' { fraction.resize(fraction.len - 1, 0); }
        result.push('.');
        result.append(fraction);
    }
}

fn DateStr() -> u8[>..] {
    return ToDateStr(local_unix_seconds(Epoch()));
}

fn DateTimeStr() -> u8[>..] {
    return ToDateTimeStr(local_unix_seconds(Epoch()));
}

fn HumanStr() -> u8[>..] {
    return UnixToHumanStr(Epoch());
}

fn HhmmssStr() -> u8[>..] {
    return ToHhmmssStr(local_unix_seconds(Epoch()));
}

fn DateHhStrAt(unix_seconds: i64) -> u8[>..] {
    if unix_seconds == EMPTY { return []; }
    let date_time = ToDateTimeStr(unix_seconds);
    return str(date_time[0..4], date_time[5..7], date_time[8..10], ".", date_time[11..13]);
}

fn DateHhMmStrAt(unix_seconds: i64) -> u8[>..] {
    if unix_seconds == EMPTY { return []; }
    let date_time = ToDateTimeStr(unix_seconds);
    return str(date_time[0..4], date_time[5..7], date_time[8..10], ".", date_time[11..13], date_time[14..16]);
}

fn DateHhStr() -> u8[>..] {
    return DateHhStrAt(local_unix_seconds(Epoch()));
}

fn DateHhMmStr() -> u8[>..] {
    return DateHhMmStrAt(local_unix_seconds(Epoch()));
}

fn DayInt() -> i64 {
    let date = ToDateStr(local_unix_seconds(Epoch()));
    let day, ok = parse_int(date[8..10]);
    assert(ok);
    return day;
}

fn MonthInt() -> i64 {
    let date = ToDateStr(local_unix_seconds(Epoch()));
    let month, ok = parse_int(date[5..7]);
    assert(ok);
    return month;
}

fn YearInt() -> i64 {
    let date = ToDateStr(local_unix_seconds(Epoch()));
    let year, ok = parse_int(date[0..4]);
    assert(ok);
    return year;
}

fn YearDayInt() -> i64 {
    return YearDay(local_unix_seconds(Epoch()));
}

fn HourInt() -> i64 {
    let time = ToDateTimeStr(local_unix_seconds(Epoch()));
    let hour, ok = parse_int(time[11..13]);
    assert(ok);
    return hour;
}

fn WeekdayStr() -> u8[:] {
    let weekday = Weekday(local_unix_seconds(Epoch()));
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
