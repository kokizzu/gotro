import std;
import A from "../A";
import F from "../F";
import L from "../L";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import os;
import S from "../S";
import T from "../T";

fn human_date_from_datetime(human_datetime: const u8[:]) -> u8[>..] {
    let first_dash = find(human_datetime, "-");
    if first_dash < 0 { return []; }
    let after_day = first_dash + 1;
    let second_dash_relative = find(human_datetime[after_day..], "-");
    if second_dash_relative < 0 { return []; }
    let second_dash = after_day + second_dash_relative;
    let space = find(human_datetime, " ");
    if space <= second_dash { return []; }
    return str(human_datetime[..first_dash], " ", human_datetime[after_day..second_dash], " ", human_datetime[second_dash + 1..space]);
}

fn assert_local_offset_matches(unix_seconds: i64, local: T::Location&) {
    let system_offset, system_ok = T::LocalOffsetAt(unix_seconds);
    let tzif_offset, tzif_ok = T::LocationOffsetAt(unix_seconds, local);
    assert(system_ok && tzif_ok && system_offset == tzif_offset);
    let system_wall, system_wall_ok = T::UnixAtLocal(unix_seconds);
    let tzif_wall, tzif_wall_ok = T::UnixAtLocation(unix_seconds, local);
    assert(system_wall_ok && tzif_wall_ok && system_wall == tzif_wall);
}

fn test_local_tz_parity_fixture() {
    var expected_name: u8[>..] = [];
    assert(env("GOTRO_TIME_LOCAL_TZ_EXPECTED_NAME", expected_name));
    var fixture_case: u8[>..] = [];
    assert(env("GOTRO_TIME_LOCAL_TZ_CASE", fixture_case));
    var local = T::Location {};
    assert(T::LoadLocation("Local", local));
    assert(local.Name == expected_name);
    assert_local_offset_matches(0, local);
    assert_local_offset_matches(1721044800, local);

    if fixture_case == "new-york" {
        let winter, winter_ok = T::LocationOffsetAt(0, local);
        let summer, summer_ok = T::LocationOffsetAt(1721044800, local);
        assert(winter_ok && winter == -18000 && summer_ok && summer == -14400);
    } else if fixture_case == "custom" {
        let epoch, epoch_ok = T::LocationOffsetAt(0, local);
        let summer, summer_ok = T::LocationOffsetAt(1721044800, local);
        assert(epoch_ok && epoch == 1234 && summer_ok && summer == 1234);
    } else if fixture_case == "utc" {
        let epoch, epoch_ok = T::LocationOffsetAt(0, local);
        let summer, summer_ok = T::LocationOffsetAt(1721044800, local);
        assert(epoch_ok && epoch == 0 && summer_ok && summer == 0);
    } else {
        assert(fixture_case == "unset");
    }
    print("Goose T.LoadLocation Local TZ fixture: ok");
}

fn main() {
    var local_tz_fixture_enabled: u8[>..] = [];
    if env("GOTRO_TIME_LOCAL_TZ_PARITY", local_tz_fixture_enabled) && local_tz_fixture_enabled == "1" {
        test_local_tz_parity_fixture();
        return;
    }
    var zoneinfo_fixture_enabled: u8[>..] = [];
    if env("GOTRO_TIME_ZONEINFO_PARITY", zoneinfo_fixture_enabled) && zoneinfo_fixture_enabled == "1" {
        var zoneinfo_override = T::Location {};
        assert(T::LoadLocation("Gotro/ZoneinfoOverride", zoneinfo_override));
        let zoneinfo_override_offset, zoneinfo_override_ok = T::LocationOffsetAt(0, zoneinfo_override);
        assert(zoneinfo_override_ok && zoneinfo_override_offset == 1234);
    }

    assert(T::ISO == "2006-01-02T15:04:05.999999");
    assert(T::YMD_HM == "2006-01-02 15:04");
    assert(T::YMD_HMS == "2006-01-02 15:04:05");
    assert(T::YMD == "2006-01-02");
    assert(T::FILE == "20060102_150405");
    assert(T::HUMAN == "2-Jan-2006 15:04:05");
    assert(T::HUMAN_DATE == "2 Jan 2006");
    assert(T::YY == "06");
    assert(T::YMDH == "20060102.15");
    assert(T::YMDHM == "20060102.1504");
    assert(T::HMS == "150405");
    assert(T::EMPTY == -62135596800);
    assert(T::ToDateStr(T::EMPTY) == "");
    assert(T::ToIsoStr(T::EMPTY) == "");
    assert(T::ToDateTimeStr(T::EMPTY) == "");
    assert(T::ToDateHourStr(T::EMPTY) == "");
    assert(T::ToHhmmssStr(T::EMPTY) == "");
    assert(T::ToHumanStr(T::EMPTY) == "");

    var empty_utc = T::Location {};
    assert(T::LoadLocation("", empty_utc));
    assert(empty_utc.Name == "UTC");
    let empty_utc_offset, empty_utc_offset_ok = T::LocationOffsetAt(0, empty_utc);
    assert(empty_utc_offset_ok && empty_utc_offset == 0);
    var named_utc = T::Location {};
    assert(T::LoadLocation("UTC", named_utc));
    assert(named_utc.Name == "UTC");
    let named_utc_offset, named_utc_offset_ok = T::LocationOffsetAt(0, named_utc);
    assert(named_utc_offset_ok && named_utc_offset == 0);

    var local = T::Location {};
    assert(T::LoadLocation("Local", local));

    let epoch = T::ToEpoch("1970-01-01");
    assert(epoch == 0);
    assert(T::ToEpoch("1970-01-02") == 86400);
    assert(T::ToEpoch("2024-02-29") == 1709164800);
    assert(T::ToEpoch("2023-02-29") == 0);
    assert(T::ToEpoch("not-a-date") == 0);
    let before_midnight = T::ToEpoch("2024-02-29") + 86399;
    assert(T::DateHhStrAt(before_midnight) == "20240229.23");
    assert(T::DateHhMmStrAt(before_midnight) == "20240229.2359");
    assert(T::DateHhStrAt(T::EMPTY) == "" && T::DateHhMmStrAt(T::EMPTY) == "");

    assert(T::ToDateStr(0) == "1970-01-01");
    assert(T::ToDateTimeStr(0) == "1970-01-01 00:00:00");
    assert(T::ToIsoStr(0) == "1970-01-01T00:00:00");
    let precise_utc = T::Timestamp { UnixSeconds: 0, Nanoseconds: 123456000 };
    assert(T::ToIsoStr(precise_utc) == "1970-01-01T00:00:00.123456");
    let submicro_utc = T::Timestamp { UnixSeconds: 0, Nanoseconds: 123 };
    assert(T::ToIsoStr(submicro_utc) == "1970-01-01T00:00:00");
    let zero_time = T::Timestamp { UnixSeconds: T::EMPTY, Nanoseconds: 0 };
    assert(T::ToIsoStr(zero_time) == "");
    let fixed_timestamp = T::Timestamp { UnixSeconds: 1709251198, Nanoseconds: 123456000 };
    let invalid_timestamp = T::Timestamp { UnixSeconds: 1709251198, Nanoseconds: 1000000000 };
    assert(T::ToDateStr(fixed_timestamp) == "2024-02-29");
    assert(T::ToDateTimeStr(fixed_timestamp) == "2024-02-29 23:59:58");
    assert(T::ToDateHourStr(fixed_timestamp) == "2024-02-29 23:59");
    assert(T::ToHhmmssStr(fixed_timestamp) == "235958");
    assert(T::ToHumanStr(fixed_timestamp) == "29-Feb-2024 23:59:58");
    assert(T::ToDateStr(invalid_timestamp) == "");
    assert(T::ToDateTimeStr(invalid_timestamp) == "");
    assert(T::ToDateHourStr(invalid_timestamp) == "");
    assert(T::ToHhmmssStr(invalid_timestamp) == "");
    assert(T::ToHumanStr(invalid_timestamp) == "");
    assert(T::ToDateStr(zero_time) == "");
    assert(T::ToDateTimeStr(zero_time) == "");
    assert(T::ToDateHourStr(zero_time) == "");
    assert(T::ToHhmmssStr(zero_time) == "");
    assert(T::ToHumanStr(zero_time) == "");
    assert(T::ToDateHourStr(0) == "1970-01-01 00:00");
    assert(T::ToHhmmssStr(0) == "000000");
    let local_zero_text, local_zero_ok = T::ToDateTimeStrAtLocation(0, local);
    let local_zero_date, local_zero_date_ok = T::ToDateStrAtLocation(0, local);
    let local_zero_human, local_zero_human_ok = T::ToHumanStrAtLocation(0, local);
    let local_zero_file = str(local_zero_text[0..4], local_zero_text[5..7], local_zero_text[8..10], "_", local_zero_text[11..13], local_zero_text[14..16], local_zero_text[17..19]);
    assert(local_zero_ok && local_zero_date_ok && local_zero_human_ok && T::UnixToFile(0) == local_zero_file);
    let local_unix_text, local_unix_text_ok = T::ToDateTimeStrAtLocation(86400, local);
    let local_unix_date, local_unix_date_ok = T::ToDateStrAtLocation(86400, local);
    let local_unix_human, local_unix_human_ok = T::ToHumanStrAtLocation(86400, local);
    assert(local_unix_text_ok && T::UnixToDateTimeStr(86400) == local_unix_text);
    assert(local_unix_date_ok && T::UnixToDateStr(86400) == local_unix_date);
    assert(local_unix_human_ok && T::UnixToHumanStr(86400) == local_unix_human);
    assert(T::UnixToHumanDateStr(86400).len > 0);
    assert(T::UnixToFile(T::EMPTY) == "00010101_000000");
    assert(T::UnixToDateTimeStr(T::EMPTY) == "0001-01-01 00:00:00");
    assert(T::UnixToDateStr(T::EMPTY) == "0001-01-01");
    assert(T::UnixToHumanDateStr(T::EMPTY) == "1 Jan 0001");
    assert(T::UnixToHumanStr(T::EMPTY) == "1-Jan-0001 00:00:00");
    assert(T::UnixToDateTimeStr(T::EMPTY as! f64) == "0001-01-01 00:00:00");
    assert(T::UnixToDateStr(T::EMPTY as! f64) == "0001-01-01");
    assert(T::UnixToHumanDateStr(T::EMPTY as! f64) == "1 Jan 0001");
    assert(T::UnixToHumanStr(T::EMPTY as! f64) == "1-Jan-0001 00:00:00");
    assert(T::Weekday(T::EMPTY) == 1 && T::YearDay(T::EMPTY) == 1);
    assert(T::ToHumanStr(T::EMPTY) == "");
    assert(T::UnixToDateTimeStr(86400.75) == local_unix_text);
    assert(T::UnixToDateTimeStr(-0.5) == local_zero_text);
    assert(T::UnixToDateStr(-0.5) == local_zero_date);
    assert(T::UnixToHumanDateStr(-0.5).len > 0);
    assert(T::UnixToHumanStr(-0.5) == local_zero_human);
    let local_negative_one_human, local_negative_one_human_ok = T::ToHumanStrAtLocation(-1, local);
    assert(local_negative_one_human_ok && T::UnixToHumanStr(-1.5) == local_negative_one_human);
    let extended_year_epoch: i64 = 253415476800;
    let extended_year_date, extended_year_date_ok = T::ToDateStrAtLocation(extended_year_epoch, local);
    let extended_year_datetime, extended_year_datetime_ok = T::ToDateTimeStrAtLocation(extended_year_epoch, local);
    assert(extended_year_date_ok && extended_year_date == "10000-06-01");
    assert(extended_year_datetime_ok && T::UnixToDateStr(extended_year_epoch as! f64) == extended_year_date);
    assert(T::UnixToDateTimeStr(extended_year_epoch as! f64) == extended_year_datetime);
    let extended_year_space = find(extended_year_datetime, " ");
    assert(extended_year_space > 0);
    let extended_year_clock = extended_year_datetime[extended_year_space + 1..];
    let extended_year_file_clock = str(extended_year_clock[0..2], extended_year_clock[3..5], extended_year_clock[6..8]);
    assert(T::UnixToFile(extended_year_epoch) == str("100000601_", extended_year_file_clock));
    assert(T::UnixToHumanDateStr(extended_year_epoch as! f64) == "1 Jun 10000");
    assert(T::UnixToHumanStr(extended_year_epoch as! f64) == str("1-Jun-10000 ", extended_year_clock));
    let negative_year_epoch: i64 = -62185665600;
    let negative_year_date, negative_year_date_ok = T::ToDateStrAtLocation(negative_year_epoch, local);
    let negative_year_datetime, negative_year_datetime_ok = T::ToDateTimeStrAtLocation(negative_year_epoch, local);
    assert(negative_year_date_ok && negative_year_date == "-0001-06-01");
    assert(negative_year_datetime_ok && T::UnixToDateStr(negative_year_epoch as! f64) == negative_year_date);
    let negative_year_space = find(negative_year_datetime, " ");
    assert(negative_year_space > 0);
    let negative_year_clock = negative_year_datetime[negative_year_space + 1..];
    let negative_year_file_clock = str(negative_year_clock[0..2], negative_year_clock[3..5], negative_year_clock[6..8]);
    assert(T::UnixToFile(negative_year_epoch) == str("-00010601_", negative_year_file_clock));
    assert(T::UnixToHumanDateStr(negative_year_epoch as! f64) == "1 Jun -0001");
    assert(T::UnixToHumanStr(negative_year_epoch as! f64) == str("1-Jun--0001 ", negative_year_clock));
    let max_safe_epoch: i64 = 9223372036853726208;
    let max_safe_epoch_float = max_safe_epoch as! f64;
    let max_safe_date, max_safe_date_ok = T::ToDateStrAtLocation(max_safe_epoch, local);
    let max_safe_datetime, max_safe_datetime_ok = T::ToDateTimeStrAtLocation(max_safe_epoch, local);
    let max_safe_human, max_safe_human_ok = T::ToHumanStrAtLocation(max_safe_epoch, local);
    assert(max_safe_date_ok && T::UnixToDateStr(max_safe_epoch_float) == max_safe_date);
    assert(max_safe_datetime_ok && T::UnixToDateTimeStr(max_safe_epoch_float) == max_safe_datetime);
    assert(max_safe_human_ok && T::UnixToHumanStr(max_safe_epoch_float) == max_safe_human);
    assert(T::UnixToHumanDateStr(max_safe_epoch_float) == human_date_from_datetime(max_safe_human));
    let max_representable_epoch: i64 = 9223372036854774784;
    let max_representable_float = max_representable_epoch as! f64;
    let max_representable_offset, max_representable_offset_ok = T::LocationOffsetAt(max_representable_epoch, local);
    let max_representable_local = T::unix_offset_wrapped(max_representable_epoch, max_representable_offset);
    let max_representable_datetime = T::ToDateTimeStr(max_representable_local);
    let max_representable_human = T::ToHumanStr(max_representable_local);
    assert(max_representable_offset_ok && T::UnixToDateTimeStr(max_representable_float) == max_representable_datetime);
    assert(T::UnixToDateStr(max_representable_float) == T::ToDateStr(max_representable_local));
    assert(T::UnixToHumanStr(max_representable_float) == max_representable_human);
    assert(T::UnixToHumanDateStr(max_representable_float) == human_date_from_datetime(max_representable_human));
    let min_safe_epoch: i64 = -9223372026854775808;
    let min_safe_epoch_float = min_safe_epoch as! f64;
    let min_safe_date, min_safe_date_ok = T::ToDateStrAtLocation(min_safe_epoch, local);
    let min_safe_datetime, min_safe_datetime_ok = T::ToDateTimeStrAtLocation(min_safe_epoch, local);
    let min_safe_human, min_safe_human_ok = T::ToHumanStrAtLocation(min_safe_epoch, local);
    assert(min_safe_date_ok && T::UnixToDateStr(min_safe_epoch_float) == min_safe_date);
    assert(min_safe_datetime_ok && T::UnixToDateTimeStr(min_safe_epoch_float) == min_safe_datetime);
    assert(min_safe_human_ok && T::UnixToHumanStr(min_safe_epoch_float) == min_safe_human);
    assert(T::UnixToHumanDateStr(min_safe_epoch_float) == human_date_from_datetime(min_safe_human));
    let min_unix_seconds: i64 = -9223372036854775808;
    let min_epoch_float = min_unix_seconds as! f64;
    let min_local_date, min_local_date_ok = T::ToDateStrAtLocation(min_unix_seconds, local);
    let min_local_datetime, min_local_datetime_ok = T::ToDateTimeStrAtLocation(min_unix_seconds, local);
    let min_local_human, min_local_human_ok = T::ToHumanStrAtLocation(min_unix_seconds, local);
    assert(min_local_date_ok && T::UnixToDateStr(min_epoch_float) == min_local_date);
    assert(min_local_datetime_ok && T::UnixToDateTimeStr(min_epoch_float) == min_local_datetime);
    assert(min_local_human_ok && T::UnixToHumanStr(min_epoch_float) == min_local_human);
    assert(T::UnixToHumanDateStr(min_epoch_float) == human_date_from_datetime(min_local_human));

    let max_unix_seconds: i64 = 9223372036854775807;
    assert(T::ToDateStr(min_unix_seconds) == "292277026596-12-04");
    assert(T::ToDateTimeStr(min_unix_seconds) == "292277026596-12-04 15:30:08");
    assert(T::ToDateHourStr(min_unix_seconds) == "292277026596-12-04 15:30");
    assert(T::ToHhmmssStr(min_unix_seconds) == "153008");
    assert(T::ToIsoStr(min_unix_seconds) == "292277026596-12-04T15:30:08");
    assert(T::ToHumanStr(min_unix_seconds) == "4-Dec-292277026596 15:30:08");
    let min_timestamp = T::Timestamp { UnixSeconds: min_unix_seconds, Nanoseconds: 999999999 };
    assert(T::ToIsoStr(min_timestamp) == "292277026596-12-04T15:30:08.999999");
    assert(T::ToDateHourStr(min_timestamp) == "292277026596-12-04 15:30");
    assert(T::ToDateTimeStr(max_unix_seconds) == "292277026596-12-04 15:30:07");
    assert(T::ToHumanStr(0) == "1-Jan-1970 00:00:00");
    assert(T::ToHumanStr(86400) == "2-Jan-1970 00:00:00");
    assert(T::ToHumanStr(9 * 86400) == "10-Jan-1970 00:00:00");
    assert(T::ToDateTimeStr(-1) == "1969-12-31 23:59:59");
    assert(T::ToHhmmssStr(-1) == "235959");

    let singapore_epoch, singapore_epoch_ok = T::UnixAtOffset(0, 28800);
    assert(singapore_epoch_ok && T::ToDateTimeStr(singapore_epoch) == "1970-01-01 08:00:00");
    let west_epoch, west_epoch_ok = T::UnixAtOffset(0, -18000);
    assert(west_epoch_ok && T::ToDateTimeStr(west_epoch) == "1969-12-31 19:00:00");
    let before_dst, before_dst_ok = T::UnixAtOffset(1710053999, -18000);
    let after_dst, after_dst_ok = T::UnixAtOffset(1710054000, -14400);
    assert(before_dst_ok && T::ToDateTimeStr(before_dst) == "2024-03-10 01:59:59");
    assert(after_dst_ok && T::ToDateTimeStr(after_dst) == "2024-03-10 03:00:00");
    let invalid_offset, invalid_offset_ok = T::UnixAtOffset(0, 86400);
    assert(!invalid_offset_ok && invalid_offset == 0);
    let zero_time, zero_time_ok = T::UnixAtOffset(T::EMPTY, 28800);
    assert(zero_time_ok && zero_time == T::EMPTY && T::ToDateTimeStr(zero_time) == "");
    let max_i64 = 0x7FFFFFFFFFFFFFFF as! i64;
    let min_i64 = -max_i64 - 1;
    let overflow, overflow_ok = T::UnixAtOffset(max_i64, 1);
    let underflow, underflow_ok = T::UnixAtOffset(min_i64, -1);
    assert(!overflow_ok && overflow == 0 && !underflow_ok && underflow == 0);

    assert_local_offset_matches(0, local);
    assert_local_offset_matches(1705320000, local);
    assert_local_offset_matches(1721044800, local);
    assert_local_offset_matches(T::ToEpoch("2050-01-15") + 43200, local);
    assert_local_offset_matches(T::ToEpoch("2050-07-15") + 43200, local);
    var new_york = T::Location {};
    let new_york_ok = T::LoadLocation("America/New_York", new_york);
    assert(new_york_ok);
    let ny_precision, ny_precision_ok = T::ToIsoNanoStrAtLocation(1710053999, 123456789, new_york);
    assert(ny_precision_ok && ny_precision == "2024-03-10T01:59:59.123456");
    let ny_after_dst_precision, ny_after_dst_precision_ok = T::ToIsoNanoStrAtLocation(1710054000, 987654321, new_york);
    assert(ny_after_dst_precision_ok && ny_after_dst_precision == "2024-03-10T03:00:00.987654");
    let ny_negative_precision, ny_negative_precision_ok = T::ToIsoNanoStrAtLocation(-1, 500000000, new_york);
    assert(ny_negative_precision_ok && ny_negative_precision == "1969-12-31T18:59:59.5");
    let ny_submicro_precision, ny_submicro_precision_ok = T::ToIsoNanoStrAtLocation(-1, 123, new_york);
    assert(ny_submicro_precision_ok && ny_submicro_precision == "1969-12-31T18:59:59");
    let ny_far_future_precision, ny_far_future_precision_ok = T::ToIsoNanoStrAtLocation(253402300799, 987654321, new_york);
    assert(ny_far_future_precision_ok && ny_far_future_precision == "9999-12-31T18:59:59.987654");
    let invalid_subseconds, invalid_subseconds_ok = T::ToIsoNanoStrAtLocation(0, 1000000000, new_york);
    assert(!invalid_subseconds_ok && invalid_subseconds.len == 0);
    let new_york_winter, winter_ok = T::LocationOffsetAt(1705320000, new_york);
    let new_york_summer, summer_ok = T::LocationOffsetAt(1721044800, new_york);
    assert(winter_ok && new_york_winter == -18000);
    assert(summer_ok && new_york_summer == -14400);
    let before_ny_spring, before_ny_spring_ok = T::UnixAtLocation(1710053999, new_york);
    let after_ny_spring, after_ny_spring_ok = T::UnixAtLocation(1710054000, new_york);
    assert(before_ny_spring_ok && T::ToDateTimeStr(before_ny_spring) == "2024-03-10 01:59:59");
    assert(after_ny_spring_ok && T::ToDateTimeStr(after_ny_spring) == "2024-03-10 03:00:00");
    let before_ny_fall, before_ny_fall_ok = T::UnixAtLocation(1730613599, new_york);
    let after_ny_fall, after_ny_fall_ok = T::UnixAtLocation(1730613600, new_york);
    assert(before_ny_fall_ok && T::ToDateTimeStr(before_ny_fall) == "2024-11-03 01:59:59");
    assert(after_ny_fall_ok && T::ToDateTimeStr(after_ny_fall) == "2024-11-03 01:00:00");
    let ny_epoch_iso, ny_epoch_iso_ok = T::ToIsoStrAtLocation(0, new_york);
    let ny_epoch_date, ny_epoch_date_ok = T::ToDateStrAtLocation(0, new_york);
    let ny_epoch_human, ny_epoch_human_ok = T::ToHumanStrAtLocation(0, new_york);
    let ny_epoch_hour, ny_epoch_hour_ok = T::ToDateHourStrAtLocation(0, new_york);
    let ny_epoch_clock, ny_epoch_clock_ok = T::ToHhmmssStrAtLocation(0, new_york);
    let ny_epoch_weekday, ny_epoch_weekday_ok = T::WeekdayAtLocation(0, new_york);
    let ny_epoch_yearday, ny_epoch_yearday_ok = T::YearDayAtLocation(0, new_york);
    assert(ny_epoch_iso_ok && ny_epoch_iso == "1969-12-31T19:00:00");
    assert(ny_epoch_date_ok && ny_epoch_date == "1969-12-31");
    assert(ny_epoch_human_ok && ny_epoch_human == "31-Dec-1969 19:00:00");
    assert(ny_epoch_hour_ok && ny_epoch_hour == "1969-12-31 19:00");
    assert(ny_epoch_clock_ok && ny_epoch_clock == "190000");
    assert(ny_epoch_weekday_ok && ny_epoch_weekday == 3 && ny_epoch_yearday_ok && ny_epoch_yearday == 365);
    let ny_spring_text, ny_spring_text_ok = T::ToDateTimeStrAtLocation(1710054000, new_york);
    assert(ny_spring_text_ok && ny_spring_text == "2024-03-10 03:00:00");
    let ny_zero_text, ny_zero_text_ok = T::ToDateTimeStrAtLocation(T::EMPTY, new_york);
    assert(ny_zero_text_ok && ny_zero_text == "");
    let march_2050 = T::ToEpoch("2050-03-01");
    let march_first_sunday = march_2050 + ((7 - T::Weekday(march_2050)) % 7) * 86400;
    let ny_2050_start = march_first_sunday + 7 * 86400 + 7 * 3600;
    let november_2050 = T::ToEpoch("2050-11-01");
    let november_first_sunday = november_2050 + ((7 - T::Weekday(november_2050)) % 7) * 86400;
    let ny_2050_end = november_first_sunday + 6 * 3600;
    let ny_before_future_start, ny_before_future_start_ok = T::LocationOffsetAt(ny_2050_start - 1, new_york);
    let ny_after_future_start, ny_after_future_start_ok = T::LocationOffsetAt(ny_2050_start, new_york);
    let ny_before_future_end, ny_before_future_end_ok = T::LocationOffsetAt(ny_2050_end - 1, new_york);
    let ny_after_future_end, ny_after_future_end_ok = T::LocationOffsetAt(ny_2050_end, new_york);
    assert(ny_before_future_start_ok && ny_before_future_start == -18000);
    assert(ny_after_future_start_ok && ny_after_future_start == -14400);
    assert(ny_before_future_end_ok && ny_before_future_end == -14400);
    assert(ny_after_future_end_ok && ny_after_future_end == -18000);
    var sydney = T::Location {};
    assert(T::LoadLocation("Australia/Sydney", sydney));
    let april_2050 = T::ToEpoch("2050-04-01");
    let april_first_sunday = april_2050 + ((7 - T::Weekday(april_2050)) % 7) * 86400;
    let sydney_2050_end = april_first_sunday - 8 * 3600;
    let october_2050 = T::ToEpoch("2050-10-01");
    let october_first_sunday = october_2050 + ((7 - T::Weekday(october_2050)) % 7) * 86400;
    let sydney_2050_start = october_first_sunday - 8 * 3600;
    let sydney_january, sydney_january_ok = T::LocationOffsetAt(T::ToEpoch("2050-01-01"), sydney);
    let sydney_before_future_end, sydney_before_future_end_ok = T::LocationOffsetAt(sydney_2050_end - 1, sydney);
    let sydney_after_future_end, sydney_after_future_end_ok = T::LocationOffsetAt(sydney_2050_end, sydney);
    let sydney_before_future_start, sydney_before_future_start_ok = T::LocationOffsetAt(sydney_2050_start - 1, sydney);
    let sydney_after_future_start, sydney_after_future_start_ok = T::LocationOffsetAt(sydney_2050_start, sydney);
    assert(sydney_january_ok && sydney_january == 39600);
    assert(sydney_before_future_end_ok && sydney_before_future_end == 39600);
    assert(sydney_after_future_end_ok && sydney_after_future_end == 36000);
    assert(sydney_before_future_start_ok && sydney_before_future_start == 36000);
    assert(sydney_after_future_start_ok && sydney_after_future_start == 39600);
    var chatham = T::Location {};
    assert(T::LoadLocation("Pacific/Chatham", chatham));
    let chatham_summer, chatham_summer_ok = T::LocationOffsetAt(T::ToEpoch("2050-01-01"), chatham);
    let chatham_winter, chatham_winter_ok = T::LocationOffsetAt(T::ToEpoch("2050-07-01"), chatham);
    assert(chatham_summer_ok && chatham_summer == 49500);
    assert(chatham_winter_ok && chatham_winter == 45900);
    let april_first_sunday_2050 = april_first_sunday;
    let chatham_2050_end = april_first_sunday_2050 - 10 * 3600;
    let september_2050 = T::ToEpoch("2050-09-01");
    let september_first_sunday = september_2050 + ((7 - T::Weekday(september_2050)) % 7) * 86400;
    let october_first_2050 = T::ToEpoch("2050-10-01");
    let september_fifth_sunday = september_first_sunday + 28 * 86400;
    let september_last_sunday = if september_fifth_sunday < october_first_2050 { september_fifth_sunday } else { september_fifth_sunday - 7 * 86400 };
    let chatham_2050_start = september_last_sunday - 10 * 3600;
    let chatham_before_end, chatham_before_end_ok = T::LocationOffsetAt(chatham_2050_end - 1, chatham);
    let chatham_after_end, chatham_after_end_ok = T::LocationOffsetAt(chatham_2050_end, chatham);
    let chatham_before_start, chatham_before_start_ok = T::LocationOffsetAt(chatham_2050_start - 1, chatham);
    let chatham_after_start, chatham_after_start_ok = T::LocationOffsetAt(chatham_2050_start, chatham);
    assert(chatham_before_end_ok && chatham_before_end == 49500);
    assert(chatham_after_end_ok && chatham_after_end == 45900);
    assert(chatham_before_start_ok && chatham_before_start == 45900);
    assert(chatham_after_start_ok && chatham_after_start == 49500);
    var fixed_zone = T::Location {};
    assert(T::LoadLocation("Etc/GMT0", fixed_zone));
    let fixed_future, fixed_future_ok = T::LocationOffsetAt(T::ToEpoch("2050-07-01"), fixed_zone);
    assert(fixed_future_ok && fixed_future == 0);
    test_posix_footer_rule_kinds();
    let empty_local, empty_local_ok = T::UnixAtLocation(T::EMPTY, new_york);
    assert(empty_local_ok && empty_local == T::EMPTY);
    var invalid_location = T::Location {};
    assert(!T::LoadLocation("../etc/passwd", invalid_location));
    let invalid_offset, invalid_location_ok = T::LocationOffsetAt(0, invalid_location);
    assert(!invalid_location_ok && invalid_offset == 0);
    let invalid_local, invalid_local_ok = T::UnixAtLocation(T::EMPTY, invalid_location);
    assert(!invalid_local_ok && invalid_local == 0);
    assert(!T::ParseLocationData("broken", "not TZif", invalid_location));

    assert(T::Weekday(0) == 4);
    assert(T::Weekday(86400) == 5);
    assert(T::Weekday(-86400) == 3);
    let local_epoch, local_epoch_ok = T::UnixAtLocal(T::Epoch());
    assert(local_epoch_ok && T::Weekday() == T::Weekday(local_epoch));
    assert(T::YearDay(1709164800) == 60);
    assert(T::IsValidTimeRange(10, 20, 10) == false);
    assert(T::IsValidTimeRange(10, 20, 15));
    assert(T::IsValidTimeRange(10, 20, 20) == false);
    let precise_start = T::Timestamp { UnixSeconds: 10, Nanoseconds: 100 };
    let precise_end = T::Timestamp { UnixSeconds: 10, Nanoseconds: 300 };
    let precise_mid = T::Timestamp { UnixSeconds: 10, Nanoseconds: 200 };
    assert(T::IsValidTimeRange(precise_start, precise_end, precise_mid));
    assert(!T::IsValidTimeRange(precise_start, precise_end, precise_start));
    assert(!T::IsValidTimeRange(precise_start, precise_end, precise_end));
    let before_second = T::Timestamp { UnixSeconds: 9, Nanoseconds: 999999999 };
    let after_second = T::Timestamp { UnixSeconds: 10, Nanoseconds: 1 };
    let at_second = T::Timestamp { UnixSeconds: 10, Nanoseconds: 0 };
    assert(T::IsValidTimeRange(before_second, after_second, at_second));
    assert(T::AgeAt(0, 31557600) == 1.0);
    let max_duration_age = 2562047.0 / 24.0 / 365.25;
    assert(T::AgeAt(0, 10000000000) == max_duration_age);
    assert(T::AgeAt(-4000000000000, 4000000000000) == max_duration_age);
    assert(T::AgeAt(4000000000000, -4000000000000) == -max_duration_age);
    let age = T::Age(0);
    let age_at_now = T::AgeAt(0, T::Epoch());
    assert(age > age_at_now - 0.001 && age < age_at_now + 0.001);

    let age_fixture = L::ReadFile("T/age_timestamp_parity.tsv");
    assert(age_fixture.len > 0);
    let age_lines = S::Split(age_fixture, "\n");
    var age_cases = 0;
    for line in age_lines {
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 5);
        let birthdate = T::Timestamp {
            UnixSeconds: S::ToI(fields[0]),
            Nanoseconds: S::ToI(fields[1]),
        };
        let point = T::Timestamp {
            UnixSeconds: S::ToI(fields[2]),
            Nanoseconds: S::ToI(fields[3]),
        };
        let hours = S::ToI(fields[4]) as! f64;
        let want_age = hours / 24.0 / 365.25;
        assert(T::AgeAtTimestamp(birthdate, point) == want_age);
        assert(T::AgeAt(birthdate, point) == want_age);
        age_cases++;
    }
    assert(age_cases == 12);
    let now_nanoseconds = time_ns();
    let now_seconds = now_nanoseconds / 1000000000;
    let now_fraction = now_nanoseconds % 1000000000;
    let now_timestamp = T::Timestamp { UnixSeconds: now_seconds, Nanoseconds: now_fraction };
    assert(T::AgeTimestamp(now_timestamp) == 0.0);
    assert(T::Age(now_timestamp) == T::AgeTimestamp(now_timestamp));
    let past_timestamp = T::Timestamp { UnixSeconds: -31536000, Nanoseconds: 0 };
    assert(T::Age(past_timestamp) > 0.0);

    assert(T::ToIsoNanoStr(0) == "1970-01-01T00:00:00");
    assert(T::ToIsoNanoStr(123456000) == "1970-01-01T00:00:00.123456");
    assert(T::ToIsoNanoStr(-1) == "1969-12-31T23:59:59.999999");
    let now = T::Epoch();
    assert(now > 0 && T::EpochStr().len > 0);
    assert(T::EpochAfter(2000000000) >= now + 1);
    assert(T::EpochAfterStr(2000000000).len > 0);
    assert(T::UnixNanoAfter(1000000) > T::UnixNano());
    assert(T::IsoStr().len >= 19);
    assert(T::DateStr().len == 10 && T::DateTimeStr().len == 19);
    let human_length = T::HumanStr().len;
    assert(human_length >= 19 && human_length <= 20 && T::HhmmssStr().len == 6);
    assert(T::DateHhStr().len == 11 && T::DateHhMmStr().len == 13);
    assert(T::DayInt() >= 1 && T::DayInt() <= 31);
    assert(T::MonthInt() >= 1 && T::MonthInt() <= 12);
    assert(T::YearInt() >= 1970 && T::YearDayInt() >= 1);
    assert(T::HourInt() >= 0 && T::HourInt() <= 23);
    assert(T::WeekdayStr().len > 0 && T::LastTwoDigitYear().len == 2);
    assert(T::Filename().len == 15);
    T::Sleep(1000000);
    let tracked_ns = T::Track() { T::Sleep(1000000); };
    assert(tracked_ns >= 1000000);
    let random_sleep_start = clock_ns();
    T::RandomSleep();
    assert(clock_ns() - random_sleep_start >= 400000000);

    print("Gotro Goose T time tests: ok");
}

fn test_posix_footer_rule_kinds() {
    var julian_location = T::Location {};
    let julian_data = test_tzif_v2("STD0DST,J60/2,J300/2");
    assert(T::ParseLocationData("posix-julian", julian_data, julian_location));
    let julian_before, julian_before_ok = T::LocationOffsetAt(T::ToEpoch("2052-03-01") + 7199, julian_location);
    let julian_after, julian_after_ok = T::LocationOffsetAt(T::ToEpoch("2052-03-01") + 7200, julian_location);
    assert(julian_before_ok && julian_before == 0);
    assert(julian_after_ok && julian_after == 3600);

    var day_of_year_location = T::Location {};
    let day_of_year_data = test_tzif_v2("STD0DST,59/2,300/2");
    assert(T::ParseLocationData("posix-day-of-year", day_of_year_data, day_of_year_location));
    let day_of_year_before, day_of_year_before_ok = T::LocationOffsetAt(T::ToEpoch("2052-02-29") + 7199, day_of_year_location);
    let day_of_year_after, day_of_year_after_ok = T::LocationOffsetAt(T::ToEpoch("2052-02-29") + 7200, day_of_year_location);
    assert(day_of_year_before_ok && day_of_year_before == 0);
    assert(day_of_year_after_ok && day_of_year_after == 3600);

    var default_rule_location = T::Location {};
    let default_rule_data = test_tzif_v2("<S>0<D>");
    assert(T::ParseLocationData("posix-default-rules", default_rule_data, default_rule_location));
    let default_standard, default_standard_ok = T::LocationOffsetAt(T::ToEpoch("2050-01-01"), default_rule_location);
    let default_daylight, default_daylight_ok = T::LocationOffsetAt(T::ToEpoch("2050-07-01"), default_rule_location);
    assert(default_standard_ok && default_standard == 0);
    assert(default_daylight_ok && default_daylight == 3600);

    var zero_length_daylight_location = T::Location {};
    let zero_length_daylight_data = test_tzif_v2("STD0DST,M3.2.0/2,M3.2.0/3");
    assert(T::ParseLocationData("posix-zero-length-daylight", zero_length_daylight_data, zero_length_daylight_location));
    let zero_length_daylight, zero_length_daylight_ok = T::LocationOffsetAt(T::ToEpoch("2050-07-01"), zero_length_daylight_location);
    assert(zero_length_daylight_ok && zero_length_daylight == 0);

    var signed_time_location = T::Location {};
    let signed_time_data = test_tzif_v2("STD0DST,M3.2.0/-2,M11.1.0/26");
    assert(T::ParseLocationData("posix-signed-times", signed_time_data, signed_time_location));
    let march_2050 = T::ToEpoch("2050-03-01");
    let march_first_sunday = march_2050 + ((7 - T::Weekday(march_2050)) % 7) * 86400;
    let signed_start = march_first_sunday + 7 * 86400 - 2 * 3600;
    let november_2050 = T::ToEpoch("2050-11-01");
    let november_first_sunday = november_2050 + ((7 - T::Weekday(november_2050)) % 7) * 86400;
    let signed_end = november_first_sunday + 25 * 3600;
    let signed_before_start, signed_before_start_ok = T::LocationOffsetAt(signed_start - 1, signed_time_location);
    let signed_after_start, signed_after_start_ok = T::LocationOffsetAt(signed_start, signed_time_location);
    let signed_before_end, signed_before_end_ok = T::LocationOffsetAt(signed_end - 1, signed_time_location);
    let signed_after_end, signed_after_end_ok = T::LocationOffsetAt(signed_end, signed_time_location);
    assert(signed_before_start_ok && signed_before_start == 0);
    assert(signed_after_start_ok && signed_after_start == 3600);
    assert(signed_before_end_ok && signed_before_end == 3600);
    assert(signed_after_end_ok && signed_after_end == 0);

    let invalid_footer_data = test_tzif_v2("STD0DST,M13.2.0,M11.1.0");
    assert(T::ParseLocationData("posix-invalid-fallback", invalid_footer_data, julian_location));
    assert(!julian_location.FooterValid);
    let invalid_footer_offset, invalid_footer_ok = T::LocationOffsetAt(T::ToEpoch("2052-07-01"), julian_location);
    assert(invalid_footer_ok && invalid_footer_offset == 0);
}

fn test_tzif_v2(footer: const u8[:]) -> u8[>..] {
    var data: u8[>..] = [];
    for header in 2 {
        data.append("TZif2");
        for _ in 15 { data.push(0); }
        for count in 6 {
            for byte in 3 { data.push(0); }
            data.push(if count == 4 || count == 5 { 1 } else { 0 });
        }
        for _ in 7 { data.push(0); }
    }
    data.push('\n');
    data.append(footer);
    data.push('\n');
    return data;
}
