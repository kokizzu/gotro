package X

import (
	"bufio"
	"bytes"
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
		var want string
		if err := json.Unmarshal([]byte(fields[1]), &want); err != nil {
			t.Fatalf("fixture line %d has invalid JSON-encoded output: %v", lineNumber, err)
		}
		var decoded any
		input := anyJSONParseParityFixtureInput(fields[0])
		if err := json.Unmarshal(input, &decoded); err != nil {
			t.Errorf("encoding/json case %q: %v", fields[0], err)
		} else {
			standard, err := json.Marshal(decoded)
			if err != nil {
				t.Errorf("json.Marshal case %q: %v", fields[0], err)
			} else if !bytes.Equal(standard, []byte(want)) {
				t.Errorf("Go oracle case %q = %s, want fixture %s", fields[0], standard, want)
			}
		}
		if got := ToJson(decoded); got != want {
			t.Errorf("ToJson case %q = %q, want %q", fields[0], got, want)
		}
		caseCount++
	}
	if err := scanner.Err(); err != nil {
		t.Fatalf("read shared Go/Goose JSON parse fixture: %v", err)
	}
	if caseCount != 5 {
		t.Fatalf("shared Go/Goose JSON parse fixture has %d cases, want 5", caseCount)
	}
}
