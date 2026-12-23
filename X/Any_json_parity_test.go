package X

import (
	"bufio"
	"encoding/json"
	"math"
	"os"
	"strings"
	"testing"

	gojson "github.com/goccy/go-json"
	"github.com/kokizzu/gotro/M"
)

func anyJSONParityFixtureValue(name string) any {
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
	case "float32":
		return float32(0.1)
	case "string":
		return `quote" slash\ line` + "\n"
	case "binary":
		return []byte("bytes")
	case "invalid-utf8":
		return string([]byte{0xff})
	case "unicode-separators":
		return "\u2028\u2029"
	case "empty-array":
		return []any{}
	case "empty-map":
		return map[string]any{}
	case "array":
		return []any{int64(1), "two", nil}
	case "string-map":
		return map[string]any{"z": true, "a": "value"}
	case "nested-string-map":
		return map[string]any{"z": map[string]any{"b": 2, "a": 1}, "a": []any{nil, "x"}}
	case "html-map":
		return map[string]any{"<x>&": "<y>"}
	case "integer-map":
		return map[int64]any{7: "seven"}
	case "integer-key-order":
		return map[int64]any{2: "two", 10: "ten"}
	case "uint-key-map":
		return map[uint64]any{8: "eight"}
	case "nested-integer-map":
		return map[string]any{"x": map[int64]any{2: "two"}}
	default:
		panic("unknown JSON parity fixture case: " + name)
	}
}

func TestAnyJsonParityFixture(t *testing.T) {
	file, err := os.Open("testdata/any_json_parity.tsv")
	if err != nil {
		t.Fatalf("open shared Go/Goose JSON fixture: %v", err)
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
		if got := ToJson(anyJSONParityFixtureValue(fields[0])); got != want {
			t.Errorf("ToJson case %q = %q, want %q", fields[0], got, want)
		}
		caseCount++
	}
	if err := scanner.Err(); err != nil {
		t.Fatalf("read shared Go/Goose JSON fixture: %v", err)
	}
	if caseCount != 20 {
		t.Fatalf("shared Go/Goose JSON fixture has %d cases, want 20", caseCount)
	}
}

func TestToJsonTypedMapParity(t *testing.T) {
	tests := []struct {
		name  string
		value any
		want  string
	}{
		{name: "integer-bool", value: M.IB{7: true}, want: `{"7":true}`},
		{name: "string-int", value: M.SI{"identifier": 7}, want: `{"identifier":7}`},
		{name: "integer-int-sorted", value: M.II{10: 10, 2: 2}, want: `{"10":10,"2":2}`},
		{name: "integer-string", value: M.IS{7: "seven"}, want: `{"7":"seven"}`},
		{name: "string-string-sorted", value: M.SS{"z": "last", "a": "first"}, want: `{"a":"first","z":"last"}`},
		{name: "string-bool", value: M.SB{"enabled": true}, want: `{"enabled":true}`},
		{name: "string-float", value: M.SF{"rate": 1.5}, want: `{"rate":1.5}`},
		{name: "signed-int-float32", value: map[int64]float32{7: 0.1}, want: `{"7":0.1}`},
		{name: "unsigned-int-string", value: map[uint64]string{^uint64(0): "max"}, want: `{"18446744073709551615":"max"}`},
		{name: "string-int8", value: map[string]int8{"small": -8}, want: `{"small":-8}`},
		{name: "signed-int32-key", value: map[int32]bool{2: true}, want: `{"2":true}`},
		{name: "unsigned-byte-key", value: map[uint8]string{5: "five"}, want: `{"5":"five"}`},
		{name: "signed-byte-key", value: map[int8]bool{-2: true}, want: `{"-2":true}`},
		{name: "signed-short-key", value: map[int16]string{3: "short"}, want: `{"3":"short"}`},
		{name: "unsigned-short-key", value: map[uint16]int32{4: 4}, want: `{"4":4}`},
		{name: "unsigned-int32-key", value: map[uint32]string{^uint32(0): "max32"}, want: `{"4294967295":"max32"}`},
		{name: "signed-byte-scalar", value: int8(-8), want: `-8`},
		{name: "signed-short-scalar", value: int16(-16), want: `-16`},
		{name: "signed-int32-scalar", value: int32(-32), want: `-32`},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			if got := ToJson(test.value); got != test.want {
				t.Fatalf("ToJson(%T) = %q, want %q", test.value, got, test.want)
			}
		})
	}
}

func TestToJsonTypedSliceParity(t *testing.T) {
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
		{name: "string", value: []string{"quote\"", "line\n", "<tag>&\u2028", string([]byte{0xff})}},
		{name: "nil", value: []int64(nil)},
		{name: "empty", value: []int64{}},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			want, err := json.Marshal(test.value)
			if err != nil {
				t.Fatalf("json.Marshal(%T): %v", test.value, err)
			}
			if got := ToJson(test.value); got != string(want) {
				t.Fatalf("ToJson(%T) = %q, want %q", test.value, got, want)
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
		want, _ := gojson.Marshal(test.value)
		if string(want) != test.want {
			t.Fatalf("goccy json.Marshal(%T) = %q, want documented Go output %q", test.value, want, test.want)
		}
		if got := ToJson(test.value); got != test.want {
			t.Errorf("ToJson(%T) = %q, want %q", test.value, got, test.want)
		}
	}
}
