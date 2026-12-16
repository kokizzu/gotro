package X

import (
	"bufio"
	"encoding/json"
	"os"
	"strings"
	"testing"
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
	if caseCount != 17 {
		t.Fatalf("shared Go/Goose pretty JSON fixture has %d cases, want 17", caseCount)
	}
}
