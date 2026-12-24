package X

import (
	"bufio"
	"encoding/json"
	"math"
	"os"
	"strings"
	"testing"

	"github.com/kokizzu/gotro/A"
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
	case "float-nan-key-map":
		return map[any]any{math.NaN(): "nan"}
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

	scalarCases := []struct {
		name  string
		value any
		want  string
	}{
		{name: "string", value: "hello", want: "hello\n"},
		{name: "bool", value: true, want: "true\n"},
		{name: "int8", value: int8(-7), want: "-7\n"},
		{name: "int16", value: int16(-256), want: "-256\n"},
		{name: "int32", value: int32(-257), want: "-257\n"},
		{name: "int64", value: int64(-9223372036854775808), want: "-9223372036854775808\n"},
		{name: "uint8", value: uint8(255), want: "255\n"},
		{name: "uint16", value: uint16(256), want: "256\n"},
		{name: "uint32", value: uint32(65536), want: "65536\n"},
		{name: "uint64", value: ^uint64(0), want: "18446744073709551615\n"},
		{name: "float32", value: float32(1.2), want: "1.2\n"},
		{name: "float64", value: float64(12.5), want: "12.5\n"},
	}
	for _, tc := range scalarCases {
		t.Run("scalar/"+tc.name, func(t *testing.T) {
			if got := ToYaml(tc.value); got != tc.want {
				t.Fatalf("ToYaml(%T) = %q, want %q", tc.value, got, tc.want)
			}
		})
	}
}

func TestToYamlTypedSliceParity(t *testing.T) {
	tests := []struct {
		name  string
		value any
		want  string
	}{
		{name: "bool", value: []bool{true, false}, want: "- true\n- false\n"},
		{name: "int8", value: []int8{-7, 2}, want: "- -7\n- 2\n"},
		{name: "int64", value: []int64{-7, 2}, want: "- -7\n- 2\n"},
		{name: "uint64", value: []uint64{0, ^uint64(0)}, want: "- 0\n- 18446744073709551615\n"},
		{name: "float32", value: []float32{1.2, 12}, want: "- 1.2\n- 12.0\n"},
		{name: "float64", value: []float64{1e-8, 12.5}, want: "- 1e-08\n- 12.5\n"},
		{name: "string", value: []string{"alpha", "true", "a:b"}, want: "- alpha\n- \"true\"\n- a:b\n"},
		{name: "empty", value: []int64{}, want: "[]\n"},
		{name: "nil", value: []int64(nil), want: "[]\n"},
		{name: "empty-strings", value: []string{}, want: "[]\n"},
		{name: "nested-slices", value: [][]int64{{1, 2}, {3, 4}}, want: "- - 1\n  - 2\n- - 3\n  - 4\n"},
		{name: "nested-fixed-arrays", value: [2][2]int64{{1, 2}, {3, 4}}, want: "- - 1\n  - 2\n- - 3\n  - 4\n"},
		{name: "packed-any-nil", value: A.X(nil), want: "[]\n"},
		{name: "packed-any-empty", value: A.X{}, want: "[]\n"},
		{name: "packed-any-mixed-nested", value: A.X{-3, true, "two", []any{int64(1), int64(2)}, map[string]any{"name": "first"}}, want: "- -3\n- true\n- two\n- - 1\n  - 2\n- name: first\n"},
		{name: "packed-msx-nil", value: A.MSX(nil), want: "[]\n"},
		{name: "packed-msx-empty", value: A.MSX{}, want: "[]\n"},
		{name: "packed-msx-nil-map-and-nested-values", value: A.MSX{nil, map[string]any{"id": int64(7), "tags": []any{"a", int64(2)}}}, want: "- {}\n- id: 7\n  tags:\n  - a\n  - 2\n"},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			if got := ToYaml(test.value); got != test.want {
				t.Fatalf("ToYaml(%T) = %q, want %q", test.value, got, test.want)
			}
		})
	}
}

func TestToYamlTypedMapParity(t *testing.T) {
	tests := []struct {
		name  string
		value any
		want  string
	}{
		{name: "boolean-key", value: map[bool]string{true: "enabled"}, want: "\"true\": enabled\n"},
		{name: "boolean-keys-sorted", value: map[bool]string{false: "disabled", true: "enabled"}, want: "\"false\": disabled\n\"true\": enabled\n"},
		{name: "float32-key", value: map[float32]string{1.5: "f32"}, want: "\"1.5\": f32\n"},
		{name: "float32-integral-keys-text-sorted", value: map[float32]string{10: "ten", 2: "two"}, want: "\"10\": ten\n\"2\": two\n"},
		{name: "float64-decimal-key", value: map[float64]string{1.5: "f64"}, want: "\"1.5\": f64\n"},
		{name: "float64-key", value: map[float64]string{1e20: "huge"}, want: "1e+20: huge\n"},
		{name: "float64-keys-text-sorted", value: map[float64]string{10: "ten", 2: "two"}, want: "\"10\": ten\n\"2\": two\n"},
		{name: "float32-nan-key", value: map[float32]string{float32(math.NaN()): "nan"}, want: "NaN: null\n"},
		{name: "float32-positive-infinity-key", value: map[float32]string{float32(math.Inf(1)): "positive"}, want: "+Inf: positive\n"},
		{name: "float32-negative-infinity-key", value: map[float32]string{float32(math.Inf(-1)): "negative"}, want: "-Inf: negative\n"},
		{name: "float64-positive-infinity-key", value: map[float64]string{math.Inf(1): "positive"}, want: "+Inf: positive\n"},
		{name: "float64-negative-infinity-key", value: map[float64]string{math.Inf(-1): "negative"}, want: "-Inf: negative\n"},
		{name: "float64-nan-key", value: map[float64]string{math.NaN(): "nan"}, want: "NaN: null\n"},
		{name: "string-keys-sorted", value: map[string]int64{"z": 2, "a": 1}, want: "a: 1\nz: 2\n"},
		{name: "signed-byte-key", value: map[int8]string{-2: "negative"}, want: "\"-2\": negative\n"},
		{name: "signed-short-key", value: map[int16]bool{3: true}, want: "\"3\": true\n"},
		{name: "signed-int32-key", value: map[int32]float32{2: 0.1}, want: "\"2\": 0.1\n"},
		{name: "signed-keys", value: map[int64]string{2: "two", 10: "ten"}, want: "\"10\": ten\n\"2\": two\n"},
		{name: "unsigned-byte-key", value: map[uint8]string{5: "five"}, want: "\"5\": five\n"},
		{name: "unsigned-short-key", value: map[uint16]int32{4: 4}, want: "\"4\": 4\n"},
		{name: "unsigned-int32-key", value: map[uint32]string{^uint32(0): "max32"}, want: "\"4294967295\": max32\n"},
		{name: "unsigned-maximum-key", value: map[uint64]string{^uint64(0): "max"}, want: "\"18446744073709551615\": max\n"},
		{name: "quoted-yaml-key", value: map[string]bool{"true": true}, want: "\"true\": true\n"},
		{name: "non-finite-float-values", value: map[string]float64{"negative": math.Inf(-1), "positive": math.Inf(1), "weird": math.NaN()}, want: "negative: -.inf\npositive: .inf\nweird: .nan\n"},
		{name: "empty-map", value: map[string]int64{}, want: "{}\n"},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			if got := ToYaml(test.value); got != test.want {
				t.Fatalf("ToYaml(%T) = %q, want %q", test.value, got, test.want)
			}
		})
	}
}

func anyYAMLTypedMapArrayFixtureValue(name string) any {
	switch name {
	case "bool-slice":
		return map[string][]bool{"values": {true, false}}
	case "int8-slice":
		return map[string][]int8{"values": {-7, 2}}
	case "int16-slice":
		return map[string][]int16{"values": {-256, 3}}
	case "int32-slice":
		return map[string][]int32{"values": {-257, 4}}
	case "int64-empty-and-numbers":
		return map[string][]int64{"empty": {}, "numbers": {2, 10}}
	case "uint16-slice":
		return map[string][]uint16{"values": {256, 6}}
	case "uint32-slice":
		return map[string][]uint32{"values": {65536, 7}}
	case "uint64-slice":
		return map[string][]uint64{"values": {^uint64(0), 8}}
	case "float32-slice":
		return map[string][]float32{"values": {1.2, 12}}
	case "float64-slice":
		return map[string][]float64{"values": {1e-8, 12.5}}
	case "string-slice":
		return map[string][]string{"values": {"alpha", "beta"}}
	case "nested-int64-slice":
		return map[string][][]int64{"values": {{1, 2}, {3}}}
	case "empty-string-slice":
		return map[string][]string{"values": {}}
	case "nil-int64-slice":
		return map[string][]int64{"values": nil}
	case "non-finite-float-slice":
		return map[string][]float64{"values": {math.Inf(-1), math.NaN(), math.Inf(1)}}
	case "non-finite-float32-slice":
		return map[string][]float32{"values": {float32(math.Inf(-1)), float32(math.NaN()), float32(math.Inf(1))}}
	case "fixed-int64-array":
		return map[string][2]int64{"values": {2, 10}}
	case "fixed-bool-array":
		return map[string][2]bool{"values": {true, false}}
	case "fixed-float32-array":
		return map[string][2]float32{"values": {1.2, 12}}
	case "fixed-float64-array":
		return map[string][2]float64{"values": {1e-8, 12.5}}
	case "fixed-string-array":
		return map[string][2]string{"values": {"alpha", "beta"}}
	default:
		panic("unknown typed YAML array fixture case: " + name)
	}
}

func TestToYamlTypedMapArrayValuesParity(t *testing.T) {
	file, err := os.Open("testdata/any_yaml_typed_map_array_values.tsv")
	if err != nil {
		t.Fatalf("open shared typed YAML array fixture: %v", err)
	}
	defer file.Close()

	scanner := bufio.NewScanner(file)
	caseCount := 0
	for scanner.Scan() {
		line := scanner.Text()
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.Split(line, "\t")
		if len(fields) != 2 {
			t.Fatalf("invalid typed YAML array fixture line %d: expected 2 fields, got %d", caseCount+1, len(fields))
		}
		var want string
		if err := json.Unmarshal([]byte(fields[1]), &want); err != nil {
			t.Fatalf("decode typed YAML array fixture case %q: %v", fields[0], err)
		}
		t.Run(fields[0], func(t *testing.T) {
			value := anyYAMLTypedMapArrayFixtureValue(fields[0])
			if got := ToYaml(value); got != want {
				t.Fatalf("ToYaml(%T) = %q, want %q", value, got, want)
			}
		})
		caseCount++
	}
	if err := scanner.Err(); err != nil {
		t.Fatalf("read shared typed YAML array fixture: %v", err)
	}
	if caseCount != 21 {
		t.Fatalf("shared typed YAML array fixture has %d cases, want 21", caseCount)
	}
}
