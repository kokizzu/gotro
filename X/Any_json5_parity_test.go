package X

import (
	"bufio"
	"encoding/json"
	"math"
	"os"
	"strings"
	"testing"
	"time"

	"github.com/kokizzu/gotro/M"
)

func anyJSON5ParityFixtureValue(name string) any {
	switch name {
	case "null":
		return nil
	case "bool":
		return true
	case "int":
		return int64(-7)
	case "uint":
		return uint64(^uint64(0))
	case "float":
		return 12.5
	case "large-float":
		return 1e20
	case "integral-float":
		return 1000.0
	case "negative-zero-float":
		return math.Copysign(0, -1)
	case "small-float":
		return 1e-7
	case "float32-decimal":
		return float32(0.1)
	case "nan":
		return math.NaN()
	case "positive-infinity":
		return math.Inf(1)
	case "negative-infinity":
		return math.Inf(-1)
	case "string":
		return `quote" slash\ line` + "\n"
	case "binary":
		return []byte("bytes")
	case "timestamp":
		return time.Date(2024, time.March, 1, 2, 3, 4, 123456789, time.UTC)
	case "empty-array":
		return []any{}
	case "empty-map":
		return map[string]any{}
	case "array":
		return []any{int64(1), "two", nil}
	case "string-map":
		return map[string]any{"z": true, "a": "value"}
	case "nested-string-map":
		return map[string]any{"z": []any{nil, "x"}, "a": true}
	case "html-map":
		return map[string]any{"<x>&": "<y>"}
	case "integer-map":
		return map[int64]any{7: "seven"}
	case "uint-key-map":
		return map[uint64]any{8: "eight"}
	case "integer-map-array":
		return map[int64]any{1: []any{nil, "x"}}
	case "nested-integer-map":
		return map[int64]any{1: map[int64]any{2: "x"}}
	case "integer-map-float":
		return map[int64]any{7: math.Copysign(0, -1)}
	case "nested-integer-map-float":
		return map[int64]any{1: map[int64]any{2: 1e-7}}
	case "string-map-float":
		return map[string]any{"number": 1e20}
	default:
		panic("unknown JSON5 parity fixture case: " + name)
	}
}

func TestAnyJson5ParityFixture(t *testing.T) {
	file, err := os.Open("testdata/any_json5_parity.tsv")
	if err != nil {
		t.Fatalf("open shared Go/Goose JSON5 fixture: %v", err)
	}
	defer file.Close()

	scanner := bufio.NewScanner(file)
	caseCount := 0
	for lineNumber := 1; scanner.Scan(); lineNumber++ {
		line := scanner.Text()
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.SplitN(line, "\t", 2)
		if len(fields) != 2 {
			t.Fatalf("fixture line %d has %d fields, want 2", lineNumber, len(fields))
		}
		var want string
		if err := json.Unmarshal([]byte(fields[1]), &want); err != nil {
			t.Fatalf("fixture line %d has invalid JSON-encoded output: %v", lineNumber, err)
		}
		if got := ToJson5(anyJSON5ParityFixtureValue(fields[0])); got != want {
			t.Errorf("ToJson5 case %q = %q, want %q", fields[0], got, want)
		}
		caseCount++
	}
	if err := scanner.Err(); err != nil {
		t.Fatalf("read shared Go/Goose JSON5 fixture: %v", err)
	}
	if caseCount != 29 {
		t.Fatalf("shared Go/Goose JSON5 fixture has %d cases, want 29", caseCount)
	}
}

func TestToJson5TypedMapParity(t *testing.T) {
	tests := []struct {
		name  string
		value any
		want  string
	}{
		{name: "integer-bool-special", value: M.IB{7: true}, want: `{7:true}`},
		{name: "string-int-special", value: M.SI{"identifier": 7}, want: `{'identifier':7}`},
		{name: "integer-int-json-fallback", value: M.II{10: 10, 2: 2}, want: `{"10":10,"2":2}`},
		{name: "integer-string-json-fallback", value: M.IS{7: "seven"}, want: `{"7":"seven"}`},
		{name: "string-string-json-fallback", value: M.SS{"z": "last", "a": "first"}, want: `{"a":"first","z":"last"}`},
		{name: "string-bool-json-fallback", value: M.SB{"enabled": true}, want: `{"enabled":true}`},
		{name: "string-float-json-fallback", value: M.SF{"rate": 1.5}, want: `{"rate":1.5}`},
		{name: "signed-int-float32-json-fallback", value: map[int64]float32{7: 0.1}, want: `{"7":0.1}`},
		{name: "unsigned-int-string-json-fallback", value: map[uint64]string{^uint64(0): "max"}, want: `{"18446744073709551615":"max"}`},
		{name: "string-int8-json-fallback", value: map[string]int8{"small": -8}, want: `{"small":-8}`},
		{name: "signed-int32-key-json-fallback", value: map[int32]bool{2: true}, want: `{"2":true}`},
		{name: "unsigned-byte-key-json-fallback", value: map[uint8]string{5: "five"}, want: `{"5":"five"}`},
		{name: "signed-byte-key-json-fallback", value: map[int8]bool{-2: true}, want: `{"-2":true}`},
		{name: "signed-short-key-json-fallback", value: map[int16]string{3: "short"}, want: `{"3":"short"}`},
		{name: "unsigned-short-key-json-fallback", value: map[uint16]int32{4: 4}, want: `{"4":4}`},
		{name: "unsigned-int32-key-json-fallback", value: map[uint32]string{^uint32(0): "max32"}, want: `{"4294967295":"max32"}`},
		{name: "signed-byte-scalar", value: int8(-8), want: `-8`},
		{name: "signed-short-scalar", value: int16(-16), want: `-16`},
		{name: "signed-int32-scalar", value: int32(-32), want: `-32`},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			if got := ToJson5(test.value); got != test.want {
				t.Fatalf("ToJson5(%T) = %q, want %q", test.value, got, test.want)
			}
		})
	}
}

func TestToJson5TypedSliceParity(t *testing.T) {
	tests := []struct {
		name  string
		value any
	}{
		{name: "int8", value: []int8{-7, 2}},
		{name: "int16", value: []int16{-256, 3}},
		{name: "int32", value: []int32{-257, 4}},
		{name: "int64", value: []int64{1, -2}},
		{name: "uint16", value: []uint16{256, 6}},
		{name: "uint32", value: []uint32{65536, 7}},
		{name: "uint64", value: []uint64{0, ^uint64(0)}},
		{name: "float32", value: []float32{0.1, 12.0}},
		{name: "float64", value: []float64{1.5, -2.25}},
		{name: "bool", value: []bool{true, false}},
		{name: "string", value: []string{"quote\"", "line\n"}},
		{name: "nil", value: []int64(nil)},
		{name: "empty", value: []int64{}},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			want, err := json.Marshal(test.value)
			if err != nil {
				t.Fatalf("json.Marshal(%T): %v", test.value, err)
			}
			if got := ToJson5(test.value); got != string(want) {
				t.Fatalf("ToJson5(%T) = %q, want %q", test.value, got, want)
			}
		})
	}
	for _, test := range []struct {
		value any
		want  string
	}{
		{value: []float32{float32(math.NaN())}, want: "[NaN]"},
		{value: []float64{math.NaN()}, want: ""},
	} {
		if got := ToJson5(test.value); got != test.want {
			t.Errorf("ToJson5(%T) = %q, want %q", test.value, got, test.want)
		}
	}
}
