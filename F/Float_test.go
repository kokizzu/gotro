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

	for _, value := range []float64{1.7e308, -1.7e308} {
		want := strconv.FormatFloat(value, 'f', 2, 64)
		if got := ToStr(value); got != want {
			t.Errorf("ToStr(%g) mismatch: want finite standard formatting, got %q", value, got)
		}
	}
}
