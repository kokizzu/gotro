package W

import (
	"os"
	"strings"
	"testing"

	"github.com/kokizzu/gotro/M"
)

func TestPostsBoolSharedParityFixture(t *testing.T) {
	contents, err := os.ReadFile("posts_bool_parity.tsv")
	if err != nil {
		t.Fatal(err)
	}

	for lineNumber, line := range strings.Split(string(contents), "\n") {
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.Split(line, "|")
		if len(fields) != 2 {
			t.Fatalf("fixture line %d has %d fields: %q", lineNumber+1, len(fields), line)
		}
		value := fields[0]
		if value == "@empty@" {
			value = ""
		}
		posts := Posts{SS: M.SS{"value": value}}
		if got, want := posts.GetBool("value"), fields[1] == "true"; got != want {
			t.Errorf("fixture line %d Posts.GetBool(%q) = %t, want %t", lineNumber+1, value, got, want)
		}
	}
}
