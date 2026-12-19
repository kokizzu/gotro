package W

import (
	"os"
	"strconv"
	"strings"
	"testing"

	"github.com/kokizzu/gotro/M"
)

func TestPostsFormatSharedParityFixture(t *testing.T) {
	contents, err := os.ReadFile("posts_format_parity.tsv")
	if err != nil {
		t.Fatal(err)
	}

	for lineNumber, line := range strings.Split(string(contents), "\n") {
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.Split(line, "\t")
		if len(fields) != 4 {
			t.Fatalf("fixture line %d has %d fields: %q", lineNumber+1, len(fields), line)
		}

		posts := M.SS{}
		if fields[1] != "@empty@" {
			for _, entry := range strings.Split(fields[1], ";") {
				keyValue := strings.SplitN(entry, "=", 2)
				if len(keyValue) != 2 {
					t.Fatalf("fixture line %d has invalid entry %q", lineNumber+1, entry)
				}
				posts[keyValue[0]] = expandPostsFormatValue(t, keyValue[1], lineNumber+1)
			}
		}

		post := &Posts{SS: posts}
		wantInline := expandPostsFormatExpected(fields[2])
		if got := post.String(); got != wantInline {
			t.Errorf("fixture line %d Posts.String() = %q, want %q", lineNumber+1, got, wantInline)
		}
		wantNewline := expandPostsFormatExpected(fields[3])
		if got := post.NewlineString(); got != wantNewline {
			t.Errorf("fixture line %d Posts.NewlineString() = %q, want %q", lineNumber+1, got, wantNewline)
		}
	}
}

func expandPostsFormatValue(t *testing.T, value string, lineNumber int) string {
	t.Helper()
	if strings.HasPrefix(value, "@x") && strings.HasSuffix(value, "@") {
		count, err := strconv.Atoi(value[2 : len(value)-1])
		if err != nil {
			t.Fatalf("fixture line %d has invalid repeat marker %q", lineNumber, value)
		}
		return strings.Repeat("x", count)
	}
	return value
}

func expandPostsFormatExpected(value string) string {
	value = strings.ReplaceAll(value, "@x64...@", strings.Repeat("x", 64)+"...")
	value = strings.ReplaceAll(value, "@x64@", strings.Repeat("x", 64))
	value = strings.ReplaceAll(value, "@x65@", strings.Repeat("x", 65))
	value = strings.ReplaceAll(value, "@x4096...@", strings.Repeat("x", 4096)+"...")
	value = strings.ReplaceAll(value, "@stars65@", strings.Repeat("*", 65))
	value = strings.ReplaceAll(value, "@stars4097@", strings.Repeat("*", 4097))
	value = strings.ReplaceAll(value, "@empty@", "")
	value = strings.ReplaceAll(value, `\n`, "\n")
	return strings.ReplaceAll(value, `\t`, "\t")
}
