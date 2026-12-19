package W

import (
	"bufio"
	"net"
	"os"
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
