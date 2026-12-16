package X

import (
	"bufio"
	"encoding/json"
	"os"
	"strings"
	"testing"
)

func anyJSONParseParityFixtureInput(name string) []byte {
	switch name {
	case "duplicate-key":
		return []byte(`{"count":1,"count":2}`)
	case "nested-duplicate-key":
		return []byte(`{"nested":{"a":1,"a":2}}`)
	case "invalid-utf8-value":
		return []byte{'{', '"', 'x', '"', ':', '"', 0xff, '"', '}'}
	case "invalid-utf8-key":
		return []byte{'{', '"', 0xff, '"', ':', '1', '}'}
	case "normalized-key-collision":
		return []byte{'{', '"', 0xff, '"', ':', '1', ',', '"', 0xef, 0xbf, 0xbd, '"', ':', '2', '}'}
	case "fraction-trailing-zero":
		return []byte("1.2300")
	case "exponent-integral":
		return []byte("1e+03")
	case "negative-zero-integer":
		return []byte("-0")
	case "negative-zero-fraction":
		return []byte("-0.0")
	case "smallest-subnormal":
		return []byte("5e-324")
	case "overflowing-exponent":
		return []byte("1e400")
	case "underflowing-exponent":
		return []byte("1e-4000")
	case "negative-underflowing-exponent":
		return []byte("-1e-4000")
	case "small-exponent-boundary":
		return []byte("1e-6")
	case "small-exponent-scientific":
		return []byte("1e-7")
	case "large-exponent-scientific":
		return []byte("1e21")
	case "fraction-rounding":
		return []byte("1.234567890123456789")
	case "maximum-finite-float":
		return []byte("1.7976931348623157e308")
	case "fixed-large-fraction":
		return []byte("1.23e20")
	case "fixed-small-fraction":
		return []byte("1.23e-6")
	case "nested-numeric-edges":
		return []byte(`{"values":[-0,1e-6,1e-21,1e21,1.23e20,-1e-4000]}`)
	default:
		panic("unknown JSON parse parity fixture case: " + name)
	}
}

func TestAnyJsonParseParityFixture(t *testing.T) {
	file, err := os.Open("testdata/any_json_parse_parity.tsv")
	if err != nil {
		t.Fatalf("open shared Go/Goose JSON parse fixture: %v", err)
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
		input := anyJSONParseParityFixtureInput(fields[0])
		if fields[1] == "!invalid-json-number" {
			var decoded any
			if err := json.Unmarshal(input, &decoded); err == nil {
				t.Errorf("encoding/json accepted invalid numeric case %q", fields[0])
			}
			caseCount++
			continue
		}
		var want string
		if err := json.Unmarshal([]byte(fields[1]), &want); err != nil {
			t.Fatalf("fixture line %d has invalid JSON-encoded output: %v", lineNumber, err)
		}
		var decoded any
		if err := json.Unmarshal(input, &decoded); err != nil {
			t.Errorf("encoding/json case %q: %v", fields[0], err)
			caseCount++
			continue
		}
		if got := ToJson(decoded); got != want {
			t.Errorf("ToJson case %q = %q, want %q", fields[0], got, want)
		}
		caseCount++
	}
	if err := scanner.Err(); err != nil {
		t.Fatalf("read shared Go/Goose JSON parse fixture: %v", err)
	}
	if caseCount != 21 {
		t.Fatalf("shared Go/Goose JSON parse fixture has %d cases, want 21", caseCount)
	}
}
