package X

import (
	"bufio"
	"encoding/json"
	"math"
	"os"
	"strings"
	"testing"
	"time"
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
