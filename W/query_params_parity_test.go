package W

import (
	"bufio"
	"net"
	"os"
	"strconv"
	"strings"
	"testing"

	"github.com/valyala/fasthttp"
)

func TestQueryParamsSharedParityFixture(t *testing.T) {
	contents, err := os.ReadFile("query_params_parity.tsv")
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
		want := fields[2]
		if want == "@empty@" || want == "@absent@" {
			want = ""
		}
		wireRequest := "GET " + fields[0] + " HTTP/1.1\r\nHost: example.test\r\n\r\n"
		var request fasthttp.Request
		if err := request.Read(bufio.NewReader(strings.NewReader(wireRequest))); err != nil {
			t.Fatalf("fixture line %d request parse failed: %v", lineNumber+1, err)
		}
		requestCtx := &fasthttp.RequestCtx{}
		requestCtx.Init(&request, &net.TCPAddr{IP: net.ParseIP("127.0.0.1"), Port: 6789}, nil)
		ctx := &Context{RequestCtx: requestCtx}
		if got := ctx.QueryParams().GetStr(fields[1]); got != want {
			t.Errorf("fixture line %d QueryParams.GetStr(%q) = %q, want %q", lineNumber+1, fields[1], got, want)
		}
		args := ctx.QueryParams().Args
		wantFound := fields[4] == "true"
		if got := args.Has(fields[1]); got != wantFound {
			t.Errorf("fixture line %d QueryParams.Has(%q) = %t, want %t", lineNumber+1, fields[1], got, wantFound)
		}
		values := args.PeekMulti(fields[1])
		if fields[3] == "-" {
			if len(values) != 0 {
				t.Errorf("fixture line %d QueryParams.PeekMulti(%q) = %q, want no values", lineNumber+1, fields[1], values)
			}
			continue
		}
		wantValues := strings.Split(fields[3], ",")
		if len(values) != len(wantValues) {
			t.Errorf("fixture line %d QueryParams.PeekMulti(%q) returned %d values, want %d", lineNumber+1, fields[1], len(values), len(wantValues))
			continue
		}
		for index, wantValue := range wantValues {
			if wantValue == "@empty@" {
				wantValue = ""
			}
			if got := string(values[index]); got != wantValue {
				t.Errorf("fixture line %d QueryParams.PeekMulti(%q)[%d] = %q, want %q", lineNumber+1, fields[1], index, got, wantValue)
			}
		}
	}
}

func TestQueryTypedSharedParityFixture(t *testing.T) {
	contents, err := os.ReadFile("query_typed_parity.tsv")
	if err != nil {
		t.Fatal(err)
	}

	for lineNumber, line := range strings.Split(string(contents), "\n") {
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.Split(line, "|")
		if len(fields) != 7 {
			t.Fatalf("typed fixture line %d has %d fields: %q", lineNumber+1, len(fields), line)
		}
		ctx := &Context{RequestCtx: newTestRequestCtx("GET", fields[0], "", "")}
		args := ctx.QueryParams().Args
		wantBool := fields[2] == "true"
		if got := args.GetBool(fields[1]); got != wantBool {
			t.Errorf("typed fixture line %d GetBool(%q) = %t, want %t", lineNumber+1, fields[1], got, wantBool)
		}
		wantUint, err := strconv.Atoi(fields[3])
		if err != nil {
			t.Fatalf("typed fixture line %d has invalid expected uint: %v", lineNumber+1, err)
		}
		wantUintOK := fields[4] == "true"
		gotUint, uintErr := args.GetUint(fields[1])
		if (uintErr == nil) != wantUintOK || gotUint != wantUint {
			t.Errorf("typed fixture line %d GetUint(%q) = %d, ok=%t; want %d, ok=%t", lineNumber+1, fields[1], gotUint, uintErr == nil, wantUint, wantUintOK)
		}
		wantUintZero := wantUint
		if !wantUintOK {
			wantUintZero = 0
		}
		if got := args.GetUintOrZero(fields[1]); got != wantUintZero {
			t.Errorf("typed fixture line %d GetUintOrZero(%q) = %d, want %d", lineNumber+1, fields[1], got, wantUintZero)
		}
		wantUfloat, err := strconv.ParseFloat(fields[5], 64)
		if err != nil {
			t.Fatalf("typed fixture line %d has invalid expected ufloat: %v", lineNumber+1, err)
		}
		wantUfloatOK := fields[6] == "true"
		gotUfloat, ufloatErr := args.GetUfloat(fields[1])
		if (ufloatErr == nil) != wantUfloatOK || gotUfloat != wantUfloat {
			t.Errorf("typed fixture line %d GetUfloat(%q) = %g, ok=%t; want %g, ok=%t", lineNumber+1, fields[1], gotUfloat, ufloatErr == nil, wantUfloat, wantUfloatOK)
		}
		wantUfloatZero := wantUfloat
		if !wantUfloatOK {
			wantUfloatZero = 0
		}
		if got := args.GetUfloatOrZero(fields[1]); got != wantUfloatZero {
			t.Errorf("typed fixture line %d GetUfloatOrZero(%q) = %g, want %g", lineNumber+1, fields[1], got, wantUfloatZero)
		}
	}
}

func TestQueryParamsTypedAccessorsSharedParity(t *testing.T) {
	contents, err := os.ReadFile("query_accessors_parity.tsv")
	if err != nil {
		t.Fatal(err)
	}
	cases := 0
	for lineNumber, line := range strings.Split(string(contents), "\n") {
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.Split(line, "|")
		if len(fields) != 5 {
			t.Fatalf("fixture line %d has %d fields, want 5: %q", lineNumber+1, len(fields), line)
		}
		ctx := &Context{RequestCtx: newTestRequestCtx("GET", fields[0], "", "")}
		params := ctx.QueryParams()
		wantStr := fields[2]
		if wantStr == "@empty@" {
			wantStr = ""
		}
		if got := params.GetStr(fields[1]); got != wantStr {
			t.Errorf("fixture line %d GetStr = %q, want %q", lineNumber+1, got, wantStr)
		}
		wantInt, err := strconv.ParseInt(fields[3], 10, 64)
		if err != nil {
			t.Fatalf("fixture line %d has invalid expected integer: %v", lineNumber+1, err)
		}
		if got := params.GetInt(fields[1]); got != wantInt {
			t.Errorf("fixture line %d GetInt = %d, want %d", lineNumber+1, got, wantInt)
		}
		wantFloat, err := strconv.ParseFloat(fields[4], 64)
		if err != nil {
			t.Fatalf("fixture line %d has invalid expected float: %v", lineNumber+1, err)
		}
		if got := params.GetFloat(fields[1]); got != wantFloat {
			t.Errorf("fixture line %d GetFloat = %g, want %g", lineNumber+1, got, wantFloat)
		}
		cases++
	}
	if cases == 0 {
		t.Fatal("no QueryParams typed accessor parity cases")
	}
}
