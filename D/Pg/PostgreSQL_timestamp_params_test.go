package Pg

import (
	"reflect"
	"testing"
	"time"

	"github.com/kokizzu/gotro/M"
	"github.com/lib/pq"
)

func TestPQTimestampParameterTextOracle(t *testing.T) {
	tests := []struct {
		name        string
		when        time.Time
		unixSeconds int64
		nanoseconds int
		want        string
	}{
		{
			name:        "UTC nanoseconds",
			when:        time.Date(2024, time.February, 29, 12, 34, 56, 123456789, time.UTC),
			unixSeconds: 1709210096,
			nanoseconds: 123456789,
			want:        "2024-02-29 12:34:56.123456789Z",
		},
		{
			name:        "non-UTC location",
			when:        time.Date(2024, time.February, 29, 15, 4, 56, 123456789, time.FixedZone("UTC+02:30", 2*60*60+30*60)),
			unixSeconds: 1709210096,
			nanoseconds: 123456789,
			want:        "2024-02-29 15:04:56.123456789+02:30",
		},
		{
			name:        "pre-epoch",
			when:        time.Unix(-1, 987654321).UTC(),
			unixSeconds: -1,
			nanoseconds: 987654321,
			want:        "1969-12-31 23:59:59.987654321Z",
		},
		{
			name:        "BC",
			when:        time.Date(0, time.January, 2, 3, 4, 5, 1000000, time.UTC),
			unixSeconds: -62167121755,
			nanoseconds: 1000000,
			want:        "0001-01-02 03:04:05.001Z BC",
		},
	}

	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			if test.when.Unix() != test.unixSeconds || test.when.Nanosecond() != test.nanoseconds {
				t.Fatalf("timestamp fixture = (%d, %d), want (%d, %d)", test.when.Unix(), test.when.Nanosecond(), test.unixSeconds, test.nanoseconds)
			}
			values := M.SX{"created_at": test.when}
			_, params := GenInsert("events", values)
			if len(params) != 1 || !reflect.DeepEqual(params[0], test.when) {
				t.Fatalf("GenInsert() timestamp parameter = %#v, want %#v", params, test.when)
			}
			parameterTime, ok := params[0].(time.Time)
			if !ok {
				t.Fatalf("GenInsert() timestamp parameter has type %T, want time.Time", params[0])
			}
			got := string(pq.FormatTimestamp(parameterTime))
			if got != test.want {
				t.Fatalf("lib/pq timestamp parameter text = %q, want %q", got, test.want)
			}
			parsed, err := pq.ParseTimestamp(nil, got)
			if err != nil || !parsed.Equal(test.when) {
				t.Fatalf("lib/pq timestamp text parses to (%v, %v), want instant %v", parsed, err, test.when)
			}
		})
	}
}
