package W

import (
	"encoding/json"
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

func TestPostsJsonSharedParityFixture(t *testing.T) {
	contents, err := os.ReadFile("posts_json_parity.tsv")
	if err != nil {
		t.Fatal(err)
	}

	for lineNumber, line := range strings.Split(string(contents), "\n") {
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.Split(line, "|")
		if len(fields) != 4 {
			t.Fatalf("fixture line %d has %d fields: %q", lineNumber+1, len(fields), line)
		}
		value := fields[1]
		if value == "@empty@" {
			value = ""
		}
		posts := Posts{SS: M.SS{"value": value}}
		var got any
		switch fields[0] {
		case "map":
			got = posts.GetJsonMap("value")
		case "strarr":
			got = posts.GetJsonStrArr("value")
		case "intarr":
			got = posts.GetJsonIntArr("value")
		case "objarr":
			got = posts.GetJsonObjArr("value")
		default:
			t.Fatalf("fixture line %d has unknown helper %q", lineNumber+1, fields[0])
		}
		encoded, err := json.Marshal(got)
		if err != nil {
			t.Fatalf("fixture line %d marshal: %v", lineNumber+1, err)
		}
		if string(encoded) != fields[3] {
			t.Errorf("fixture line %d %s(%q) = %s, want %s", lineNumber+1, fields[0], value, encoded, fields[3])
		}
	}
}

func TestPostsFieldsSharedParityFixture(t *testing.T) {
	contents, err := os.ReadFile("posts_fields_parity.tsv")
	if err != nil {
		t.Fatal(err)
	}

	for lineNumber, line := range strings.Split(string(contents), "\n") {
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.Split(line, "|")
		if len(fields) != 5 {
			t.Fatalf("fixture line %d has %d fields: %q", lineNumber+1, len(fields), line)
		}
		body := strings.ReplaceAll(fields[2], "\\r\\n", "\r\n")
		ctx := &Context{RequestCtx: newTestRequestCtx(fields[0], "/posts", body, fields[1])}
		posts := &Posts{}
		posts.FromContext(ctx)
		encoded, err := json.Marshal(posts.SS)
		if err != nil {
			t.Fatalf("fixture line %d marshal: %v", lineNumber+1, err)
		}
		if string(encoded) != fields[4] {
			t.Errorf("fixture line %d Posts.FromContext = %s, want %s", lineNumber+1, encoded, fields[4])
		}
	}
	ctx := &Context{RequestCtx: newTestRequestCtx("POST", "/posts", "name=original", "application/x-www-form-urlencoded")}
	posts := ctx.Posts()
	posts.SS["name"] = "caller"
	ctx.RequestCtx.Request.SetBodyString("name=request-changed")
	if got := ctx.Posts().GetStr("name"); got != "caller" {
		t.Fatalf("cached Posts value after caller and request mutation = %q, want caller", got)
	}
}
