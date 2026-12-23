package T

import (
	"math"
	"os"
	"strconv"
	"strings"
	"testing"
	"time"
)

func TestFixedTimeFormatters(t *testing.T) {
	fixed := time.Date(2024, time.February, 29, 23, 59, 58, 123456000, time.UTC)
	if got := ToIsoStr(fixed); got != `2024-02-29T23:59:58.123456` {
		t.Fatalf("ToIsoStr mismatch: %q", got)
	}
	if got := ToIsoStr(time.Unix(0, 123).UTC()); got != `1970-01-01T00:00:00` {
		t.Fatalf("ToIsoStr sub-microsecond mismatch: %q", got)
	}
	if got := ToDateStr(fixed); got != `2024-02-29` {
		t.Fatalf("ToDateStr mismatch: %q", got)
	}
	if got := ToHumanStr(fixed); got != `29-Feb-2024 23:59:58` {
		t.Fatalf("ToHumanStr mismatch: %q", got)
	}
	if got := ToDateHourStr(fixed); got != `2024-02-29 23:59` {
		t.Fatalf("ToDateHourStr mismatch: %q", got)
	}
	if got := ToHhmmssStr(fixed); got != `235958` {
		t.Fatalf("ToHhmmssStr mismatch: %q", got)
	}
	if got := ToDateTimeStr(fixed); got != `2024-02-29 23:59:58` {
		t.Fatalf("ToDateTimeStr mismatch: %q", got)
	}

	if ToIsoStr(EMPTY) != `` || ToDateStr(EMPTY) != `` || ToHumanStr(EMPTY) != `` || ToDateHourStr(EMPTY) != `` || ToHhmmssStr(EMPTY) != `` || ToDateTimeStr(EMPTY) != `` {
		t.Fatalf("empty time should render empty string")
	}
}

func TestIsoNanoFormatAtLocationParity(t *testing.T) {
	location, err := time.LoadLocation("America/New_York")
	if err != nil {
		t.Fatalf("load timezone: %v", err)
	}
	cases := []struct {
		name    string
		seconds int64
		nanos   int64
		want    string
	}{
		{name: "before daylight transition", seconds: 1710053999, nanos: 123456789, want: `2024-03-10T01:59:59.123456`},
		{name: "after daylight transition", seconds: 1710054000, nanos: 987654321, want: `2024-03-10T03:00:00.987654`},
		{name: "negative fractional timestamp", seconds: -1, nanos: 500000000, want: `1969-12-31T18:59:59.5`},
		{name: "submicrosecond fraction", seconds: -1, nanos: 123, want: `1969-12-31T18:59:59`},
		{name: "far future outside UnixNano range", seconds: 253402300799, nanos: 987654321, want: `9999-12-31T18:59:59.987654`},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			got := ToIsoStr(time.Unix(tc.seconds, tc.nanos).In(location))
			if got != tc.want {
				t.Fatalf("ToIsoStr mismatch: got %q, want %q", got, tc.want)
			}
		})
	}
}

func TestLoadLocationUTCNames(t *testing.T) {
	for _, name := range []string{"", "UTC"} {
		location, err := time.LoadLocation(name)
		if err != nil {
			t.Fatalf("time.LoadLocation(%q): %v", name, err)
		}
		if got := location.String(); got != "UTC" {
			t.Errorf("time.LoadLocation(%q).String() = %q, want UTC", name, got)
		}
		if _, offset := time.Unix(0, 0).In(location).Zone(); offset != 0 {
			t.Errorf("time.LoadLocation(%q) epoch offset = %d, want 0", name, offset)
		}
	}
}

func TestLoadLocationZoneinfoOverrideFixture(t *testing.T) {
	if os.Getenv("GOTRO_TIME_ZONEINFO_PARITY") != "1" {
		t.Skip("run through test-time-zoneinfo-parity with its isolated TZif fixture")
	}
	location, err := time.LoadLocation("Gotro/ZoneinfoOverride")
	if err != nil {
		t.Fatalf("time.LoadLocation override: %v", err)
	}
	if _, offset := time.Unix(0, 0).In(location).Zone(); offset != 1234 {
		t.Fatalf("ZONEINFO override offset = %d, want 1234", offset)
	}
}

func TestLoadLocationLocalTZFixture(t *testing.T) {
	if os.Getenv("GOTRO_TIME_LOCAL_TZ_PARITY") != "1" {
		t.Skip("run through test-time-local-tz-parity with isolated TZ settings")
	}
	location, err := time.LoadLocation("Local")
	if err != nil {
		t.Fatalf("time.LoadLocation Local: %v", err)
	}
	if want := os.Getenv("GOTRO_TIME_LOCAL_TZ_EXPECTED_NAME"); location.String() != want {
		t.Fatalf("time.LoadLocation Local name = %q, want %q", location.String(), want)
	}
	checkOffset := func(label string, seconds int64, want int) {
		t.Helper()
		_, got := time.Unix(seconds, 0).In(location).Zone()
		if got != want {
			t.Errorf("Local offset at %d (%s) = %d, want %d", seconds, label, got, want)
		}
	}
	switch os.Getenv("GOTRO_TIME_LOCAL_TZ_CASE") {
	case "unset":
		localtimeData, err := os.ReadFile("/etc/localtime")
		if err != nil {
			t.Fatalf("read system /etc/localtime: %v", err)
		}
		localtime, err := time.LoadLocationFromTZData("Local", localtimeData)
		if err != nil {
			t.Fatalf("parse system /etc/localtime: %v", err)
		}
		for _, seconds := range []int64{0, 1721044800} {
			_, want := time.Unix(seconds, 0).In(localtime).Zone()
			checkOffset("/etc/localtime", seconds, want)
		}
	case "new-york":
		checkOffset("winter", 0, -18000)
		checkOffset("summer", 1721044800, -14400)
	case "custom":
		checkOffset("custom TZif", 0, 1234)
		checkOffset("custom TZif", 1721044800, 1234)
	case "utc":
		checkOffset("UTC fallback", 0, 0)
		checkOffset("UTC fallback", 1721044800, 0)
	default:
		t.Fatalf("unknown local TZ fixture case %q", os.Getenv("GOTRO_TIME_LOCAL_TZ_CASE"))
	}
}

func TestEpochAndUnixConverters(t *testing.T) {
	if got := ToEpoch(`1970-01-02`); got != 86400 {
		t.Fatalf("ToEpoch mismatch: %d", got)
	}
	if got := ToEpoch(`not-a-date`); got != 0 {
		t.Fatalf("ToEpoch invalid input should be 0, got %d", got)
	}

	if got := UnixToFile(0); got != time.Unix(0, 0).Format(FILE) {
		t.Fatalf("UnixToFile mismatch: %q", got)
	}
	if got := UnixToDateTimeStr(86400); got != time.Unix(86400, 0).Format(YMD_HMS) {
		t.Fatalf("UnixToDateTimeStr mismatch: %q", got)
	}
	if got := UnixToDateStr(86400); got != time.Unix(86400, 0).Format(YMD) {
		t.Fatalf("UnixToDateStr mismatch: %q", got)
	}
	if got := UnixToHumanDateStr(86400); got != time.Unix(86400, 0).Format(HUMAN_DATE) {
		t.Fatalf("UnixToHumanDateStr mismatch: %q", got)
	}
	if got := UnixToHumanStr(86400); got != time.Unix(86400, 0).Format(HUMAN) {
		t.Fatalf("UnixToHumanStr mismatch: %q", got)
	}
	negativeHalf := -0.5
	negativeHalfTime := time.Unix(int64(negativeHalf), 0)
	if got := UnixToDateTimeStr(negativeHalf); got != negativeHalfTime.Format(YMD_HMS) {
		t.Fatalf("UnixToDateTimeStr negative fraction mismatch: %q", got)
	}
	if got := UnixToDateStr(negativeHalf); got != negativeHalfTime.Format(YMD) {
		t.Fatalf("UnixToDateStr negative fraction mismatch: %q", got)
	}
	if got := UnixToHumanDateStr(negativeHalf); got != negativeHalfTime.Format(HUMAN_DATE) {
		t.Fatalf("UnixToHumanDateStr negative fraction mismatch: %q", got)
	}
	negativeOneAndHalf := -1.5
	if got := UnixToHumanStr(negativeOneAndHalf); got != time.Unix(int64(negativeOneAndHalf), 0).Format(HUMAN) {
		t.Fatalf("UnixToHumanStr negative fraction mismatch: %q", got)
	}

	for _, extendedYear := range []struct {
		name    string
		seconds int64
	}{
		{name: "five-digit year", seconds: time.Date(10000, time.June, 1, 12, 0, 0, 0, time.UTC).Unix()},
		{name: "negative year", seconds: time.Date(-1, time.June, 1, 12, 0, 0, 0, time.UTC).Unix()},
	} {
		formattedTime := time.Unix(extendedYear.seconds, 0)
		for _, tc := range []struct {
			name string
			got  string
			want string
		}{
			{name: "file", got: UnixToFile(extendedYear.seconds), want: formattedTime.Format(FILE)},
			{name: "date-time", got: UnixToDateTimeStr(float64(extendedYear.seconds)), want: formattedTime.Format(YMD_HMS)},
			{name: "date", got: UnixToDateStr(float64(extendedYear.seconds)), want: formattedTime.Format(YMD)},
			{name: "human date", got: UnixToHumanDateStr(float64(extendedYear.seconds)), want: formattedTime.Format(HUMAN_DATE)},
			{name: "human date-time", got: UnixToHumanStr(float64(extendedYear.seconds)), want: formattedTime.Format(HUMAN)},
		} {
			if tc.got != tc.want {
				t.Errorf("Unix conversion %s %s mismatch: got %q, want %q", extendedYear.name, tc.name, tc.got, tc.want)
			}
		}
	}
}

func TestUnixFloatExtremeBoundaryParity(t *testing.T) {
	cases := []struct {
		name  string
		epoch float64
	}{
		{name: "nearest representable maximum", epoch: math.Nextafter(0x1p63, 0)},
		{name: "near maximum with timezone headroom", epoch: math.Nextafter(0x1p63, 0) - 0x1p20},
		{name: "near minimum inside Go absolute-date range", epoch: -0x1p63 + 10_000_000_000},
		{name: "exact minimum", epoch: -0x1p63},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			seconds := int64(tc.epoch)
			if float64(seconds) != tc.epoch {
				t.Fatalf("boundary epoch %.0f is not exactly representable as int64", tc.epoch)
			}
			formatted := time.Unix(seconds, 0)
			for _, check := range []struct {
				name string
				got  string
				want string
			}{
				{name: "file", got: UnixToFile(seconds), want: formatted.Format(FILE)},
				{name: "date-time", got: UnixToDateTimeStr(tc.epoch), want: formatted.Format(YMD_HMS)},
				{name: "date", got: UnixToDateStr(tc.epoch), want: formatted.Format(YMD)},
				{name: "human date", got: UnixToHumanDateStr(tc.epoch), want: formatted.Format(HUMAN_DATE)},
				{name: "human date-time", got: UnixToHumanStr(tc.epoch), want: formatted.Format(HUMAN)},
			} {
				if check.got != check.want {
					t.Errorf("Unix conversion %s mismatch: got %q, want %q", check.name, check.got, check.want)
				}
			}
		})
	}
}

func TestUnixMinimumUTCFormattingOracle(t *testing.T) {
	minimum := time.Unix(int64(-0x1p63), 0).UTC()
	if got, want := minimum.Format(YMD_HMS), `292277026596-12-04 15:30:08`; got != want {
		t.Fatalf("Go minimum Unix time datetime = %q, want %q", got, want)
	}
	if got, want := time.Unix(int64(-0x1p63), 999999999).UTC().Format(ISO), `292277026596-12-04T15:30:08.999999`; got != want {
		t.Fatalf("Go minimum Unix time ISO = %q, want %q", got, want)
	}
	maximum := time.Unix(int64(0x1p63-1), 0).UTC()
	if got, want := maximum.Format(YMD_HMS), `292277026596-12-04 15:30:07`; got != want {
		t.Fatalf("Go maximum Unix time datetime = %q, want %q", got, want)
	}
}

func TestNowBasedHelpers(t *testing.T) {
	if l := len(DateHhStr()); l != len(`20060102.15`) {
		t.Fatalf("DateHhStr length mismatch: %d", l)
	}
	if l := len(DateHhMmStr()); l != len(`20060102.1504`) {
		t.Fatalf("DateHhMmStr length mismatch: %d", l)
	}
	if l := len(Filename()); l != len(`20060102_150405`) {
		t.Fatalf("Filename length mismatch: %d", l)
	}
	if l := len(HhmmssStr()); l != len(`150405`) {
		t.Fatalf("HhmmssStr length mismatch: %d", l)
	}
	if l := len(LastTwoDigitYear()); l != 2 {
		t.Fatalf("LastTwoDigitYear length mismatch: %d", l)
	}

	if d := DayInt(); d < 1 || d > 31 {
		t.Fatalf("DayInt out of range: %d", d)
	}
	if h := HourInt(); h < 0 || h > 23 {
		t.Fatalf("HourInt out of range: %d", h)
	}
	if m := MonthInt(); m < 1 || m > 12 {
		t.Fatalf("MonthInt out of range: %d", m)
	}
	if y := YearInt(); y < 1970 {
		t.Fatalf("YearInt out of range: %d", y)
	}
	if yd := YearDayInt(); yd < 1 || yd > 366 {
		t.Fatalf("YearDayInt out of range: %d", yd)
	}
	if wd := Weekday(); wd < 0 || wd > 6 {
		t.Fatalf("Weekday out of range: %d", wd)
	}
	if WeekdayStr() == `` {
		t.Fatalf("WeekdayStr should not be empty")
	}
	if DateStr() == `` || DateTimeStr() == `` || IsoStr() == `` || HumanStr() == `` {
		t.Fatalf("date/time string helpers should not return empty")
	}

	now := Epoch()
	after := EpochAfter(2 * time.Second)
	if diff := after - now; diff < 1 || diff > 3 {
		t.Fatalf("EpochAfter diff out of range: %d", diff)
	}
	afterStr, err := strconv.ParseInt(EpochAfterStr(2*time.Second), 10, 64)
	if err != nil {
		t.Fatalf("EpochAfterStr not numeric: %v", err)
	}
	if afterStr <= now {
		t.Fatalf("EpochAfterStr should be in future: now=%d after=%d", now, afterStr)
	}
	if _, err := strconv.ParseInt(EpochStr(), 10, 64); err != nil {
		t.Fatalf("EpochStr not numeric: %v", err)
	}

	nano := UnixNano()
	nanoAfter := UnixNanoAfter(time.Millisecond)
	if nanoAfter <= nano {
		t.Fatalf("UnixNanoAfter should be greater than UnixNano")
	}
}

func TestRangeAndAgeHelpers(t *testing.T) {
	start := time.Unix(10, 0)
	end := time.Unix(20, 0)
	if IsValidTimeRange(start, end, start) {
		t.Fatalf("range should be exclusive on start")
	}
	if !IsValidTimeRange(start, end, time.Unix(15, 0)) {
		t.Fatalf("range should include middle value")
	}
	if IsValidTimeRange(start, end, end) {
		t.Fatalf("range should be exclusive on end")
	}

	preciseStart := time.Unix(10, 100)
	preciseEnd := time.Unix(10, 300)
	if !IsValidTimeRange(preciseStart, preciseEnd, time.Unix(10, 200)) {
		t.Fatalf("range should compare nanoseconds within the same second")
	}
	if IsValidTimeRange(preciseStart, preciseEnd, preciseStart) || IsValidTimeRange(preciseStart, preciseEnd, preciseEnd) {
		t.Fatalf("precise range should be exclusive at both boundaries")
	}
	if !IsValidTimeRange(time.Unix(9, 999999999), time.Unix(10, 1), time.Unix(10, 0)) {
		t.Fatalf("precise range should compare across a second boundary")
	}

	now := time.Now()
	if AgeAt(now, now) != 0 {
		t.Fatalf("AgeAt same time should be 0")
	}
	if Age(now.Add(-365*24*time.Hour)) <= 0 {
		t.Fatalf("Age should be positive for past date")
	}

	Sleep(time.Nanosecond)
	if elapsed := Track(func() {}); elapsed < 0 {
		t.Fatalf("Track should be non-negative")
	}
}

func TestAgeTimestampSharedParity(t *testing.T) {
	contents, err := os.ReadFile("age_timestamp_parity.tsv")
	if err != nil {
		t.Fatal(err)
	}
	cases := 0
	for lineNumber, line := range strings.Split(string(contents), "\n") {
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.Split(line, "|")
		if len(fields) != 5 {
			t.Fatalf("fixture line %d has %d fields: %q", lineNumber+1, len(fields), line)
		}
		parse := func(index int) int64 {
			value, parseErr := strconv.ParseInt(fields[index], 10, 64)
			if parseErr != nil {
				t.Fatalf("fixture line %d field %d: %v", lineNumber+1, index+1, parseErr)
			}
			return value
		}
		birthdate := time.Unix(parse(0), parse(1))
		point := time.Unix(parse(2), parse(3))
		wantHours := parse(4)
		if gotHours := int64(point.Sub(birthdate) / time.Hour); gotHours != wantHours {
			t.Errorf("fixture line %d Go time.Sub hours = %d, want %d", lineNumber+1, gotHours, wantHours)
		}
		wantAge := float64(wantHours) / 24 / 365.25
		if got := AgeAt(birthdate, point); got != wantAge {
			t.Errorf("fixture line %d AgeAt = %.17g, want %.17g", lineNumber+1, got, wantAge)
		}
		cases++
	}
	if cases != 12 {
		t.Fatalf("age timestamp fixture cases = %d, want 12", cases)
	}
}
