package X

import (
	"bufio"
	"encoding/json"
	"math"
	"os"
	"strings"
	"testing"

	gojson "github.com/goccy/go-json"
)

func anyJSONPrettyFixtureValue(name string) any {
	switch name {
	case "null":
		return nil
	case "bool":
		return true
	case "int":
		return int64(-7)
	case "float":
		return float64(12.5)
	case "float-small":
		return 1e-7
	case "float-large":
		return 1e21
	case "float-integral":
		return 1000.0
	case "float-negative-zero":
		return math.Copysign(0, -1)
	case "float-small-boundary":
		return 1e-6
	case "float-small-exponent":
		return 1e-7
	case "float-large-fixed":
		return 1e20
	case "float32-decimal":
		return float32(0.1)
	case "float32-small-cutoff":
		return float32(1e-6)
	case "float32-large-cutoff":
		return float32(1e21)
	case "float32-negative-zero":
		return float32(math.Copysign(0, -1))
	case "float32-large-fixed":
		return float32(1e20)
	case "float32-small-exponent":
		return float32(1e-7)
	case "float32-maximum":
		return float32(math.MaxFloat32)
	case "uint":
		return uint64(^uint64(0))
	case "html-string":
		return "<tag>&\u2028>"
	case "escaped-string":
		return "quote\" slash\\ tab\t nul\x00"
	case "invalid-utf8":
		return string([]byte{0xff, 'x'})
	case "binary":
		return []byte{0, 0xff, 'A'}
	case "empty-array":
		return []any{}
	case "empty-map":
		return map[string]any{}
	case "array":
		return []any{int64(1), "two", nil}
	case "nested":
		return map[string]any{
			"z": []any{true, float64(3.5)},
			"a": map[string]any{"b": "value"},
		}
	case "integer-map":
		return map[int64]any{7: "seven", -2: "negative"}
	case "binary-key-map":
		return map[string]any{"bin": true}
	case "nested-float32":
		return map[string]any{"f": float32(0.1)}
	default:
		panic("unknown pretty JSON fixture case: " + name)
	}
}

func TestAnyJsonPrettyParityFixture(t *testing.T) {
	file, err := os.Open("testdata/any_json_pretty_parity.tsv")
	if err != nil {
		t.Fatalf("open shared Go/Goose pretty JSON fixture: %v", err)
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
		if got := ToJsonPretty(anyJSONPrettyFixtureValue(fields[0])); got != want {
			t.Errorf("ToJsonPretty case %q = %q, want %q", fields[0], got, want)
		}
		caseCount++
	}
	if err := scanner.Err(); err != nil {
		t.Fatalf("read shared Go/Goose pretty JSON fixture: %v", err)
	}
	if caseCount != 30 {
		t.Fatalf("shared Go/Goose pretty JSON fixture has %d cases, want 30", caseCount)
	}
}

func TestToJsonPrettyTypedMapParity(t *testing.T) {
	tests := []struct {
		name  string
		value any
	}{
		{name: "string-keys-sorted", value: map[string]int64{"z": 2, "a": 1}},
		{name: "signed-int8-keys", value: map[int8]string{-2: "negative", 7: "seven"}},
		{name: "signed-int16-keys", value: map[int16]bool{3: true}},
		{name: "signed-int32-keys", value: map[int32]float32{2: 0.1}},
		{name: "signed-int64-keys-lexical", value: map[int64]int64{2: 2, 10: 10}},
		{name: "unsigned-byte-keys", value: map[uint8]string{5: "five"}},
		{name: "unsigned-short-keys", value: map[uint16]int32{4: 4}},
		{name: "unsigned-int32-keys", value: map[uint32]string{^uint32(0): "max32"}},
		{name: "unsigned-int64-keys", value: map[uint64]string{^uint64(0): "max64"}},
		{name: "empty-map", value: map[string]int64{}},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			want, err := json.MarshalIndent(test.value, "", "  ")
			if err != nil {
				t.Fatalf("MarshalIndent(%T): %v", test.value, err)
			}
			if got := ToJsonPretty(test.value); got != string(want) {
				t.Fatalf("ToJsonPretty(%T) = %q, want %q", test.value, got, want)
			}
		})
	}
}

func TestToJsonPrettyTypedSliceParity(t *testing.T) {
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
		{name: "float32", value: []float32{0.1, 12.0, 1e-7, 1e20}},
		{name: "float64", value: []float64{1.5, -2.25, 1e-7, 1e21}},
		{name: "bool", value: []bool{true, false}},
		{name: "string", value: []string{"quote\"", "line\n", "<tag>&\u2028", string([]byte{0xff})}},
		{name: "byte-slice-base64", value: []byte("hi")},
		{name: "nil", value: []int64(nil)},
		{name: "empty", value: []int64{}},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			want, err := gojson.MarshalIndent(test.value, "", "  ")
			if err != nil {
				t.Fatalf("MarshalIndent(%T): %v", test.value, err)
			}
			if got := ToJsonPretty(test.value); got != string(want) {
				t.Fatalf("ToJsonPretty(%T) = %q, want %q", test.value, got, want)
			}
		})
	}
	for _, test := range []struct {
		value any
		want  string
	}{
		{value: []float32{float32(math.NaN())}, want: "[\n  NaN\n]"},
		{value: []float32{float32(math.Inf(1))}, want: "[\n  +Inf\n]"},
		{value: []float32{float32(math.Inf(-1))}, want: "[\n  -Inf\n]"},
		{value: []float64{math.NaN()}, want: ""},
		{value: []float64{math.Inf(1)}, want: ""},
		{value: []float64{math.Inf(-1)}, want: ""},
	} {
		want, _ := gojson.MarshalIndent(test.value, "", "  ")
		if string(want) != test.want {
			t.Fatalf("goccy MarshalIndent(%T) = %q, want documented Go output %q", test.value, want, test.want)
		}
		if got := ToJsonPretty(test.value); got != test.want {
			t.Errorf("ToJsonPretty(%T) = %q, want %q", test.value, got, test.want)
		}
	}
}
