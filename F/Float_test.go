package F

import (
	"math"
	"strconv"
	"testing"
)

func TestIfHelpers(t *testing.T) {
	if If(true, 1.5) != 1.5 || If(false, 1.5) != 0 {
		t.Fatalf("If mismatch")
	}
	if IfElse(true, 1.5, 2.5) != 1.5 || IfElse(false, 1.5, 2.5) != 2.5 {
		t.Fatalf("IfElse mismatch")
	}
}

func TestStringAndDateConverters(t *testing.T) {
	if got := ToS(123.456); got != `123.456` {
		t.Fatalf("ToS mismatch: %q", got)
	}
	if got := ToStr(123.456); got != `123.46` {
		t.Fatalf("ToStr mismatch: %q", got)
	}
	if got := ToIsoDateStr(0); got != `1970-01-01T00:00:00Z` {
		t.Fatalf("ToIsoDateStr mismatch: %q", got)
	}
	if got := ToDateStr(86400); got != `1970-01-02` {
		t.Fatalf("ToDateStr mismatch: %q", got)
	}
	if got := ToIsoDateStr(-0.9); got != `1970-01-01T00:00:00Z` {
		t.Fatalf("ToIsoDateStr should truncate fractional seconds toward zero: %q", got)
	}
	if got := ToDateStr(-86399.9); got != `1969-12-31` {
		t.Fatalf("ToDateStr should truncate fractional seconds toward zero: %q", got)
	}
	for _, tc := range []struct {
		seconds float64
		iso     string
		date    string
	}{
		{-62167219200, `0000-01-01T00:00:00Z`, `0000-01-01`},
		{-62198755200, `-0001-01-01T00:00:00Z`, `-0001-01-01`},
	} {
		if got := ToIsoDateStr(tc.seconds); got != tc.iso {
			t.Errorf("ToIsoDateStr(%g) = %q, want %q", tc.seconds, got, tc.iso)
		}
		if got := ToDateStr(tc.seconds); got != tc.date {
			t.Errorf("ToDateStr(%g) = %q, want %q", tc.seconds, got, tc.date)
		}
	}
}

func TestFloatStringRounding(t *testing.T) {
	cases := []struct {
		value float64
		want  string
	}{
		{3.125, `3.12`},
		{3.375, `3.38`},
		{2.675, `2.67`},
		{1.005, `1.00`},
		{-3.125, `-3.12`},
		{math.Copysign(0, -1), `-0.00`},
		{math.NaN(), `NaN`},
		{math.Inf(1), `+Inf`},
		{math.Inf(-1), `-Inf`},
		{9e13, `90000000000000.00`},
		{90000000000000.015625, `90000000000000.02`},
		{90000000000000.125, `90000000000000.12`},
		{90000000000000.140625, `90000000000000.14`},
		{90000000000000.375, `90000000000000.38`},
		{90000000000000.625, `90000000000000.62`},
		{90000000000000.875, `90000000000000.88`},
		{1000000000000000.125, `1000000000000000.12`},
		{1125899906842623.875, `1125899906842623.88`},
		{1125899906842624, `1125899906842624.00`},
		{-90000000000000.015625, `-90000000000000.02`},
		{-90000000000000.125, `-90000000000000.12`},
		{-90000000000000.140625, `-90000000000000.14`},
		{-90000000000000.375, `-90000000000000.38`},
		{-90000000000000.625, `-90000000000000.62`},
		{-90000000000000.875, `-90000000000000.88`},
		{-1000000000000000.125, `-1000000000000000.12`},
		{-1125899906842623.875, `-1125899906842623.88`},
		{-1125899906842624, `-1125899906842624.00`},
	}
	for _, tc := range cases {
		if got := ToStr(tc.value); got != tc.want {
			t.Errorf("ToStr(%v) mismatch: want=%q got=%q", tc.value, tc.want, got)
		}
	}

	if got := ToS(1.0); got != `1` {
		t.Errorf("ToS(1.0) mismatch: want=%q got=%q", `1`, got)
	}
	if got := ToS(1e20); got != `100000000000000000000` {
		t.Errorf("ToS(1e20) mismatch: %q", got)
	}
	if got := ToS(1e-7); got != `0.0000001` {
		t.Errorf("ToS(1e-7) mismatch: %q", got)
	}
	if got := ToS(math.Copysign(0, -1)); got != `-0` {
		t.Errorf("ToS(-0) mismatch: %q", got)
	}
	if got := ToS(math.SmallestNonzeroFloat64); len(got) != 326 || got[:2] != `0.` || got[len(got)-1:] != `5` {
		t.Errorf("ToS(smallest subnormal) malformed fixed output: len=%d value=%q", len(got), got)
	}
	if got := ToS(math.MaxFloat64); len(got) != 309 || got[:17] != `17976931348623157` || got[len(got)-1:] != `0` {
		t.Errorf("ToS(max finite) malformed fixed output: len=%d prefix=%q", len(got), got[:min(len(got), 17)])
	}

	for _, value := range []float64{1.7e308, -1.7e308} {
		want := strconv.FormatFloat(value, 'f', 2, 64)
		if got := ToStr(value); got != want {
			t.Errorf("ToStr(%g) mismatch: want finite standard formatting, got %q", value, got)
		}
	}
}
