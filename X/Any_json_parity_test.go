package X

import (
	"bufio"
	"encoding/json"
	"os"
	"strings"
	"testing"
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
