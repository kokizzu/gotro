package W

import (
	"encoding/json"
	"os"
	"strconv"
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
	argsContents, err := os.ReadFile("posts_args_parity.tsv")
	if err != nil {
		t.Fatal(err)
	}
	for lineNumber, line := range strings.Split(string(argsContents), "\n") {
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.Split(line, "|")
		if len(fields) != 5 {
			t.Fatalf("Args fixture line %d has %d fields: %q", lineNumber+1, len(fields), line)
		}
		ctx := &Context{RequestCtx: newTestRequestCtx("POST", "/posts", fields[0], "application/x-www-form-urlencoded")}
		args := ctx.Posts().Args
		wantFound := fields[2] == "true"
		if got := args.Has(fields[1]); got != wantFound {
			t.Errorf("Args.Has(%q) = %t, want %t on line %d", fields[1], got, wantFound, lineNumber+1)
		}
		wantFirst := fields[3]
		if wantFirst == "@empty@" {
			wantFirst = ""
		}
		if wantFirst == "@absent@" {
			wantFirst = ""
		}
		if got := string(args.Peek(fields[1])); got != wantFirst {
			t.Errorf("Args.Peek(%q) = %q, want %q on line %d", fields[1], got, wantFirst, lineNumber+1)
		}
		values := args.PeekMulti(fields[1])
		if fields[4] == "-" {
			if len(values) != 0 {
				t.Errorf("Args.PeekMulti(%q) = %q, want no values on line %d", fields[1], values, lineNumber+1)
			}
			continue
		}
		wantValues := strings.Split(fields[4], ",")
		if len(values) != len(wantValues) {
			t.Errorf("Args.PeekMulti(%q) returned %d values, want %d on line %d", fields[1], len(values), len(wantValues), lineNumber+1)
			continue
		}
		for index, want := range wantValues {
			if want == "@empty@" {
				want = ""
			}
			if got := string(values[index]); got != want {
				t.Errorf("Args.PeekMulti(%q)[%d] = %q, want %q on line %d", fields[1], index, got, want, lineNumber+1)
			}
		}
	}
	getCtx := &Context{RequestCtx: newTestRequestCtx("GET", "/posts?name=query", "name=body&name=again", "application/x-www-form-urlencoded")}
	getArgs := getCtx.Posts().Args
	if got := string(getArgs.Peek("name")); got != "body" {
		t.Errorf("GET PostArgs.Peek(name) = %q, want body", got)
	}
	getValues := getArgs.PeekMulti("name")
	if len(getValues) != 2 || string(getValues[0]) != "body" || string(getValues[1]) != "again" {
		t.Errorf("GET PostArgs.PeekMulti(name) = %q, want [body again]", getValues)
	}
	queryOnlyCtx := &Context{RequestCtx: newTestRequestCtx("GET", "/posts?name=query", "", "application/x-www-form-urlencoded")}
	if got := queryOnlyCtx.Posts().Args.Has("name"); got {
		t.Error("PostArgs.Has(name) = true for a query-only argument")
	}
	textCtx := &Context{RequestCtx: newTestRequestCtx("POST", "/posts", "name=body", "text/plain")}
	if got := textCtx.Posts().Args.Has("name"); got {
		t.Error("PostArgs.Has(name) = true for a non-form content type")
	}
	typedContents, err := os.ReadFile("posts_typed_parity.tsv")
	if err != nil {
		t.Fatal(err)
	}
	for lineNumber, line := range strings.Split(string(typedContents), "\n") {
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.Split(line, "|")
		if len(fields) != 7 {
			t.Fatalf("typed Posts fixture line %d has %d fields: %q", lineNumber+1, len(fields), line)
		}
		ctx := &Context{RequestCtx: newTestRequestCtx("POST", "/posts", fields[0], "application/x-www-form-urlencoded")}
		args := ctx.Posts().Args
		if got, want := args.GetBool(fields[1]), fields[2] == "true"; got != want {
			t.Errorf("typed Posts fixture line %d GetBool(%q) = %t, want %t", lineNumber+1, fields[1], got, want)
		}
		wantUint, err := strconv.Atoi(fields[3])
		if err != nil {
			t.Fatalf("typed Posts fixture line %d has invalid expected uint: %v", lineNumber+1, err)
		}
		wantUintOK := fields[4] == "true"
		gotUint, uintErr := args.GetUint(fields[1])
		if (uintErr == nil) != wantUintOK || gotUint != wantUint {
			t.Errorf("typed Posts fixture line %d GetUint(%q) = %d, ok=%t; want %d, ok=%t", lineNumber+1, fields[1], gotUint, uintErr == nil, wantUint, wantUintOK)
		}
		wantUintZero := wantUint
		if !wantUintOK {
			wantUintZero = 0
		}
		if got := args.GetUintOrZero(fields[1]); got != wantUintZero {
			t.Errorf("typed Posts fixture line %d GetUintOrZero(%q) = %d, want %d", lineNumber+1, fields[1], got, wantUintZero)
		}
		wantUfloat, err := strconv.ParseFloat(fields[5], 64)
		if err != nil {
			t.Fatalf("typed Posts fixture line %d has invalid expected ufloat: %v", lineNumber+1, err)
		}
		wantUfloatOK := fields[6] == "true"
		gotUfloat, ufloatErr := args.GetUfloat(fields[1])
		if (ufloatErr == nil) != wantUfloatOK || gotUfloat != wantUfloat {
			t.Errorf("typed Posts fixture line %d GetUfloat(%q) = %g, ok=%t; want %g, ok=%t", lineNumber+1, fields[1], gotUfloat, ufloatErr == nil, wantUfloat, wantUfloatOK)
		}
		wantUfloatZero := wantUfloat
		if !wantUfloatOK {
			wantUfloatZero = 0
		}
		if got := args.GetUfloatOrZero(fields[1]); got != wantUfloatZero {
			t.Errorf("typed Posts fixture line %d GetUfloatOrZero(%q) = %g, want %g", lineNumber+1, fields[1], got, wantUfloatZero)
		}
	}
}
