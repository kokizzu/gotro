package X

import (
	"bufio"
	"encoding/json"
	"os"
	"strings"
	"testing"
)

func anyYAMLFixtureValue(name string) any {
	switch name {
	case "null":
		return nil
	case "bool":
		return true
	case "int":
		return int64(-7)
	case "uint":
		return ^uint64(0)
	case "float":
		return float64(12.5)
	case "float32":
		return float32(1.2)
	case "float32-integral":
		return float32(12.0)
	case "float32-array":
		return []any{float32(1.2), float32(12.0)}
	case "float32-key-map":
		return map[any]any{float32(1.2): "float32"}
	case "plain-string":
		return "hello"
	case "empty-string":
		return ""
	case "keyword-string":
		return "true"
	case "special-string":
		return "hello: # quoted \"text\""
	case "float-integral":
		return float64(12)
	case "float-exponent":
		return float64(1e20)
	case "float-small":
		return float64(1e-8)
	case "yes-string":
		return "yes"
	case "colon-string":
		return "a:b"
	case "time-string":
		return "12:34"
	case "hyphen-string":
		return "-hello"
	case "exponent-string":
		return "1e+20"
	case "tilde-string":
		return "~"
	case "inf-string":
		return ".inf"
	case "binary":
		return []byte{0, 0xff, 'A'}
	case "empty-array":
		return []any{}
	case "empty-map":
		return map[string]any{}
	case "array":
		return []any{int64(-3), true, "two"}
	case "nested":
		return map[string]any{
			"items": []any{"alpha", int64(2), map[string]any{"name": "first", "active": true}},
			"title": "demo",
		}
	case "nested-array":
		return []any{[]any{int64(1), int64(2)}, []any{int64(3), int64(4)}}
	case "nested-map":
		return map[string]any{"outer": map[string]any{"value": "nested"}}
	case "mixed-key-map":
		return map[any]any{
			int64(-2):     "negative",
			float64(1.5):  "half",
			float64(1e20): "huge",
			uint64(7):     "seven",
			false:         "disabled",
			"name":        "mixed",
			true:          "enabled",
		}
	default:
		panic("unknown YAML fixture case: " + name)
	}
}

func TestAnyYamlParityFixture(t *testing.T) {
	file, err := os.Open("testdata/any_yaml_parity.tsv")
	if err != nil {
		t.Fatalf("open shared Go/Goose YAML fixture: %v", err)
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
			t.Fatalf("fixture line %d has invalid JSON-encoded YAML text: %v", lineNumber, err)
		}
		if got := ToYaml(anyYAMLFixtureValue(fields[0])); got != want {
			t.Errorf("ToYaml case %q = %q, want %q", fields[0], got, want)
		}
		caseCount++
	}
	if err := scanner.Err(); err != nil {
		t.Fatalf("read shared Go/Goose YAML fixture: %v", err)
	}
	if caseCount == 0 {
		t.Fatal("shared Go/Goose YAML fixture contained no cases")
	}
}
