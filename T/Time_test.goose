import std;
import A from "../A";
import F from "../F";
import L from "../L";
import os;
import T from "../T";

fn main() {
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

    let epoch = T::ToEpoch("1970-01-01");
    assert(epoch == 0);
    assert(T::ToEpoch("1970-01-02") == 86400);
    assert(T::ToEpoch("2024-02-29") == 1709164800);
    assert(T::ToEpoch("2023-02-29") == 0);
    assert(T::ToEpoch("not-a-date") == 0);

    assert(T::ToDateStr(0) == "1970-01-01");
    assert(T::ToDateTimeStr(0) == "1970-01-01 00:00:00");
    assert(T::ToIsoStr(0) == "1970-01-01T00:00:00");
    assert(T::ToDateHourStr(0) == "1970-01-01 00:00");
    assert(T::ToHhmmssStr(0) == "000000");
    assert(T::UnixToFile(0) == "19700101_000000");
    assert(T::UnixToDateTimeStr(86400) == "1970-01-02 00:00:00");
    assert(T::UnixToDateStr(86400) == "1970-01-02");
    assert(T::UnixToHumanDateStr(86400) == "2 Jan 1970");
    assert(T::UnixToHumanStr(86400) == "2-Jan-1970 00:00:00");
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
    assert(T::UnixToDateTimeStr(86400.75) == "1970-01-02 00:00:00");
    assert(T::UnixToDateTimeStr(-0.5) == "1970-01-01 00:00:00");
    assert(T::UnixToDateStr(-0.5) == "1970-01-01");
    assert(T::UnixToHumanDateStr(-0.5) == "1 Jan 1970");
    assert(T::UnixToHumanStr(-0.5) == "1-Jan-1970 00:00:00");
    assert(T::UnixToHumanStr(-1.5) == "31-Dec-1969 23:59:59");
    assert(T::ToHumanStr(0) == "1-Jan-1970 00:00:00");
    assert(T::ToHumanStr(86400) == "2-Jan-1970 00:00:00");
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

    var new_york = T::Location {};
    let new_york_ok = T::LoadLocation("America/New_York", new_york);
    assert(new_york_ok);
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
    assert(T::Weekday() == T::Weekday(T::Epoch()));
    assert(T::YearDay(1709164800) == 60);
    assert(T::IsValidTimeRange(10, 20, 10) == false);
    assert(T::IsValidTimeRange(10, 20, 15));
    assert(T::IsValidTimeRange(10, 20, 20) == false);
    assert(T::AgeAt(0, 31557600) == 1.0);
    let max_duration_age = 2562047.0 / 24.0 / 365.25;
    assert(T::AgeAt(0, 10000000000) == max_duration_age);
    assert(T::AgeAt(-4000000000000, 4000000000000) == max_duration_age);
    assert(T::AgeAt(4000000000000, -4000000000000) == -max_duration_age);
    let age = T::Age(0);
    let age_at_now = T::AgeAt(0, T::Epoch());
    assert(age > age_at_now - 0.001 && age < age_at_now + 0.001);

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
    assert(T::HumanStr().len == 19 && T::HhmmssStr().len == 6);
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
