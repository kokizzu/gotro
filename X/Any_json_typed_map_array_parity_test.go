package X

import (
	"bufio"
	"encoding/json"
	"math"
	"os"
	"strings"
	"testing"
)

func jsonTypedMapArrayFixtureValue(name string) any {
	switch name {
	case "bool-slice":
		return map[string][]bool{"values": {true, false}}
	case "int8-slice":
		return map[string][]int8{"values": {-7, 2}}
	case "int16-slice":
		return map[string][]int16{"values": {-256, 3}}
	case "int32-slice":
		return map[string][]int32{"values": {-257, 4}}
	case "int64-slice":
		return map[string][]int64{"values": {math.MinInt64, 10}}
	case "int64-empty-and-numbers":
		return map[string][]int64{"empty": {}, "numbers": {2, 10}}
	case "uint16-slice":
		return map[string][]uint16{"values": {256, 6}}
	case "uint32-slice":
		return map[string][]uint32{"values": {65536, 7}}
	case "uint64-slice":
		return map[string][]uint64{"values": {^uint64(0), 8}}
	case "float32-slice":
		return map[string][]float32{"values": {0.1, 12}}
	case "float64-slice":
		return map[string][]float64{"values": {1e-8, 12.5}}
	case "string-slice":
		return map[string][]string{"values": {"alpha", "beta"}}
	case "nested-int64-slice":
		return map[string][][]int64{"values": {{1, 2}, {3}}}
	case "empty-int64-slice":
		return map[string][]int64{"values": {}}
	case "fixed-int64-array":
		return map[string][2]int64{"values": {2, 10}}
	case "fixed-bool-array":
		return map[string][2]bool{"values": {true, false}}
	case "fixed-float32-array":
		return map[string][2]float32{"values": {0.1, 12}}
	case "fixed-float64-array":
		return map[string][2]float64{"values": {1e-8, 12.5}}
	case "fixed-string-array":
		return map[string][2]string{"values": {"alpha", "beta"}}
	case "fixed-byte-array":
		return map[string][2]uint8{"values": {0, 255}}
	case "signed-key-fixed-array":
		return map[int64][2]string{2: {"one", "two"}}
	case "byte-slice-dynamic-any":
		return map[string]any{"bytes": []byte{0, 255}}
	case "nil-slice-dynamic-any":
		return map[string]any{"values": []int64(nil)}
	default:
		panic("unknown typed JSON array fixture case: " + name)
	}
}

func TestToJsonTypedMapArrayValuesParity(t *testing.T) {
	file, err := os.Open("testdata/typed_map_array_json.tsv")
	if err != nil {
		t.Fatalf("open shared typed JSON array fixture: %v", err)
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
			t.Fatalf("typed JSON array fixture line %d has %d fields, want 2", lineNumber, len(fields))
		}
		var want string
		if err := json.Unmarshal([]byte(fields[1]), &want); err != nil {
			t.Fatalf("decode typed JSON array fixture case %q: %v", fields[0], err)
		}
		t.Run(fields[0], func(t *testing.T) {
			value := jsonTypedMapArrayFixtureValue(fields[0])
			if got := ToJson(value); got != want {
				t.Errorf("ToJson(%T) = %q, want %q", value, got, want)
			}
			if got := ToJson5(value); got != want {
				t.Errorf("ToJson5(%T) = %q, want %q", value, got, want)
			}
		})
		caseCount++
	}
	if err := scanner.Err(); err != nil {
		t.Fatalf("read typed JSON array fixture: %v", err)
	}
	if caseCount != 23 {
		t.Fatalf("shared typed JSON array fixture has %d cases, want 23", caseCount)
	}
}

func TestToJsonTypedMapArrayRejectsNonFiniteFloat(t *testing.T) {
	value := map[string][]float64{"values": {math.NaN()}}
	if got := ToJson(value); got != "" {
		t.Errorf("ToJson(non-finite array) = %q, want empty output", got)
	}
	if got := ToJson5(value); got != "" {
		t.Errorf("ToJson5(non-finite array) = %q, want empty output", got)
	}
	if got := ToJsonPretty(value); got != "" {
		t.Errorf("ToJsonPretty(non-finite array) = %q, want empty output", got)
	}
}
