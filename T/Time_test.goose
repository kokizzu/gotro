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

    assert(T::Weekday(0) == 4);
    assert(T::Weekday(86400) == 5);
    assert(T::Weekday(-86400) == 3);
    assert(T::Weekday() == T::Weekday(T::Epoch()));
    assert(T::YearDay(1709164800) == 60);
    assert(T::IsValidTimeRange(10, 20, 10) == false);
    assert(T::IsValidTimeRange(10, 20, 15));
    assert(T::IsValidTimeRange(10, 20, 20) == false);
    assert(T::AgeAt(0, 31557600) == 1.0);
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
