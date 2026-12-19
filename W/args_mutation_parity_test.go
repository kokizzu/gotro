package W

import (
	"bytes"
	"errors"
	"os"
	"strconv"
	"strings"
	"testing"

	"github.com/valyala/fasthttp"
)

func TestArgsMutationSharedParity(t *testing.T) {
	contents, err := os.ReadFile("args_mutation_parity.tsv")
	if err != nil {
		t.Fatal(err)
	}

	for lineNumber, line := range strings.Split(string(contents), "\n") {
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.Split(line, "|")
		if len(fields) != 6 {
			t.Fatalf("fixture line %d has %d fields: %q", lineNumber+1, len(fields), line)
		}
		var args fasthttp.Args
		args.Parse(fields[0])
		if got, want := args.Len(), mustAtoi(t, fields[1]); got != want {
			t.Errorf("fixture line %d Len() = %d, want %d", lineNumber+1, got, want)
		}
		wantKeys := strings.Split(fields[2], ",")
		wantValues := strings.Split(fields[3], ",")
		if len(wantKeys) != len(wantValues) || len(wantKeys) != args.Len() {
			t.Fatalf("fixture line %d has inconsistent expected entry counts", lineNumber+1)
		}
		index := 0
		args.VisitAll(func(key, value []byte) {
			wantKey := fixtureArgValue(wantKeys[index])
			wantValue := fixtureArgValue(wantValues[index])
			if got := string(key); got != wantKey {
				t.Errorf("fixture line %d key[%d] = %q, want %q", lineNumber+1, index, got, wantKey)
			}
			if got := string(value); got != wantValue {
				t.Errorf("fixture line %d value[%d] = %q, want %q", lineNumber+1, index, got, wantValue)
			}
			index++
		})
		allIndex := 0
		for key, value := range args.All() {
			if got, want := string(key), fixtureArgValue(wantKeys[allIndex]); got != want {
				t.Errorf("fixture line %d All() key[%d] = %q, want %q", lineNumber+1, allIndex, got, want)
			}
			if got, want := string(value), fixtureArgValue(wantValues[allIndex]); got != want {
				t.Errorf("fixture line %d All() value[%d] = %q, want %q", lineNumber+1, allIndex, got, want)
			}
			allIndex++
		}
		if allIndex != len(wantKeys) {
			t.Errorf("fixture line %d All() visited %d entries, want %d", lineNumber+1, allIndex, len(wantKeys))
		}
		stoppedEarly := 0
		for range args.All() {
			stoppedEarly++
			break
		}
		if got, want := stoppedEarly, 1; got != want {
			t.Errorf("fixture line %d All() early stop count = %d, want %d", lineNumber+1, got, want)
		}
		if got := args.String(); got != fields[5] {
			t.Errorf("fixture line %d String() = %q, want %q", lineNumber+1, got, fields[5])
		}
		if got := string(args.QueryString()); got != fields[5] {
			t.Errorf("fixture line %d QueryString() = %q, want %q", lineNumber+1, got, fields[5])
		}
		if got := string(args.AppendBytes([]byte("prefix:"))); got != "prefix:"+fields[5] {
			t.Errorf("fixture line %d AppendBytes(prefix) = %q, want %q", lineNumber+1, got, "prefix:"+fields[5])
		}
		wantFlag := false
		for _, key := range wantKeys {
			if fixtureArgValue(key) == "flag" {
				wantFlag = true
				break
			}
		}
		if got := args.Has("flag"); got != wantFlag {
			t.Errorf("fixture line %d Has(flag) = %t, want %t", lineNumber+1, got, wantFlag)
		}
	}

	var args fasthttp.Args
	args.Parse("a=first&flag&empty=&a=second&=x&&")
	args.Add("a", "third")
	args.Set("a", "updated")
	if got := args.String(); got != "a=updated&flag&empty=&a=second&=x&a=third" {
		t.Fatalf("Args.Set() result = %q, want first duplicate updated in place", got)
	}
	if got := args.PeekMulti("a"); len(got) != 3 || string(got[0]) != "updated" || string(got[1]) != "second" || string(got[2]) != "third" {
		t.Fatalf("PeekMulti(a) = %q, want [updated second third]", got)
	}
	args.SetNoValue("empty")
	args.AddNoValue("bare")
	args.Set("flag", "on")
	args.Del("a")
	const want = "flag=on&empty&=x&bare"
	if got := args.String(); got != want {
		t.Fatalf("mutated Args.String() = %q, want %q", got, want)
	}
	if got := args.Peek("empty"); len(got) != 0 || !args.Has("empty") {
		t.Fatalf("Peek(empty) = %q, Has(empty) = %t; want present empty no-value entry", got, args.Has("empty"))
	}
	if got := args.PeekMulti("flag"); len(got) != 1 || string(got[0]) != "on" {
		t.Fatalf("PeekMulti(flag) = %q, want [on]", got)
	}
	var copied fasthttp.Args
	args.CopyTo(&copied)
	args.Add("source-only", "1")
	copied.Set("flag", "copy")
	if got := copied.String(); got != "flag=copy&empty&=x&bare" {
		t.Fatalf("CopyTo result = %q, want independent copied entries", got)
	}
	if got := args.String(); got != "flag=on&empty&=x&bare&source-only=1" {
		t.Fatalf("source after independent copy mutation = %q", got)
	}
	args.CopyTo(&args)
	if got := args.String(); got != "flag=on&empty&=x&bare&source-only=1" {
		t.Fatalf("CopyTo self-copy changed the source: %q", got)
	}
	args.Reset()
	if args.Len() != 0 || args.String() != "" {
		t.Fatalf("Reset() left entries behind: %q", args.String())
	}
	args.Parse("stale=value")
	args.Parse("")
	if args.Len() != 0 {
		t.Fatalf("Parse(empty) did not reset previous values: %q", args.String())
	}
	args.Set("fresh", "value")
	args.SetNoValue("bare")
	args.Del("missing")
	if got := args.String(); got != "fresh=value&bare" {
		t.Fatalf("Set on absent keys or Del on missing key = %q", got)
	}
	args.Del("fresh")
	if got := args.String(); got != "bare" {
		t.Fatalf("Del(fresh) = %q, want bare", got)
	}
	args.Reset()
	args.SetUint("count", 42)
	if got := args.String(); got != "count=42" {
		t.Fatalf("SetUint(count, 42) = %q", got)
	}
	if got, err := args.GetUint("count"); err != nil || got != 42 {
		t.Fatalf("GetUint(count) = %d, %v", got, err)
	}
	if got := args.GetUintOrZero("missing"); got != 0 {
		t.Fatalf("GetUintOrZero(missing) = %d, want 0", got)
	}
}

func TestArgsRequestSharedParity(t *testing.T) {
	ctx := newTestRequestCtx("GET", "/path?q=first&flag&empty=&q=second&=x", "", "")
	if got := ctx.QueryArgs().String(); got != "q=first&flag&empty=&q=second&=x" {
		t.Fatalf("QueryArgs() = %q", got)
	}
	ctx = newTestRequestCtx("GET", "/path?q=query", "q=body&flag&empty=", "application/x-www-form-urlencoded")
	if got := ctx.PostArgs().String(); got != "q=body&flag&empty=" {
		t.Fatalf("PostArgs() = %q, want body-only form args", got)
	}
	ctx = newTestRequestCtx("POST", "/path", "q=ignored", "text/plain")
	if got := ctx.PostArgs().String(); got != "" {
		t.Fatalf("PostArgs() for text/plain = %q, want empty", got)
	}
}

func TestArgsSortSharedParity(t *testing.T) {
	contents, err := os.ReadFile("args_sort_parity.tsv")
	if err != nil {
		t.Fatal(err)
	}
	for lineNumber, line := range strings.Split(string(contents), "\n") {
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.Split(line, "|")
		if len(fields) != 3 {
			t.Fatalf("fixture line %d has %d fields: %q", lineNumber+1, len(fields), line)
		}
		input := fixtureArgValue(fields[0])
		var args fasthttp.Args
		args.Parse(input)
		args.Sort(bytes.Compare)
		if got, want := args.String(), fixtureArgValue(fields[1]); got != want {
			t.Errorf("fixture line %d Sort() = %q, want %q", lineNumber+1, got, want)
		}
		args.Parse(input)
		args.SortKeys(bytes.Compare)
		if got, want := args.String(), fixtureArgValue(fields[2]); got != want {
			t.Errorf("fixture line %d SortKeys() = %q, want %q", lineNumber+1, got, want)
		}
	}
}

type argsWriteToTestWriter func([]byte) (int, error)

func (writer argsWriteToTestWriter) Write(data []byte) (int, error) {
	return writer(data)
}

func TestArgsWriteToSharedParity(t *testing.T) {
	contents, err := os.ReadFile("args_write_to_parity.tsv")
	if err != nil {
		t.Fatal(err)
	}
	cases := 0
	for lineNumber, line := range strings.Split(string(contents), "\n") {
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.Split(line, "|")
		if len(fields) != 4 {
			t.Fatalf("fixture line %d has %d fields: %q", lineNumber+1, len(fields), line)
		}
		var args fasthttp.Args
		args.Parse(fixtureArgValue(fields[0]))
		wantQuery := fixtureArgValue(fields[1])
		if got := args.String(); got != wantQuery {
			t.Fatalf("fixture line %d query = %q, want %q", lineNumber+1, got, wantQuery)
		}

		wantCount := len(wantQuery)
		if fields[2] != "full" {
			wantCount = mustAtoi(t, fields[2])
		}
		wantError := fields[3] == "true"
		calls := 0
		var gotBytes []byte
		gotCount, gotError := args.WriteTo(argsWriteToTestWriter(func(data []byte) (int, error) {
			calls++
			gotBytes = append(gotBytes[:0], data...)
			if wantError {
				return wantCount, errors.New("writer failure")
			}
			return wantCount, nil
		}))
		if calls != 1 {
			t.Errorf("fixture line %d WriteTo calls = %d, want exactly one", lineNumber+1, calls)
		}
		if got := string(gotBytes); got != wantQuery {
			t.Errorf("fixture line %d bytes = %q, want %q", lineNumber+1, got, wantQuery)
		}
		if gotCount != int64(wantCount) {
			t.Errorf("fixture line %d count = %d, want %d", lineNumber+1, gotCount, wantCount)
		}
		if (gotError != nil) != wantError {
			t.Errorf("fixture line %d error = %v, want error=%t", lineNumber+1, gotError, wantError)
		}
		cases++
	}
	if cases != 5 {
		t.Fatalf("WriteTo fixture cases = %d, want 5", cases)
	}
}

func fixtureArgValue(value string) string {
	if value == "@empty@" {
		return ""
	}
	return value
}

func mustAtoi(t *testing.T, value string) int {
	t.Helper()
	result, err := strconv.Atoi(value)
	if err != nil {
		t.Fatalf("invalid integer fixture field %q: %v", value, err)
	}
	return result
}
