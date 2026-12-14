package W2

import (
	"bufio"
	"net"
	"os"
	"strings"
	"testing"

	"github.com/kokizzu/gotro/W"
	"github.com/valyala/fasthttp"
)

func TestW2RequestMetadataParity(t *testing.T) {
	fixture, err := os.Open("testdata/request_metadata_parity.txt")
	if err != nil {
		t.Fatalf("open shared Go/Goose fixture: %v", err)
	}
	defer fixture.Close()

	scanner := bufio.NewScanner(fixture)
	caseCount := 0
	for lineNumber := 1; scanner.Scan(); lineNumber++ {
		line := strings.TrimSpace(scanner.Text())
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.Split(line, "|")
		if len(fields) != 4 {
			t.Fatalf("fixture line %d has %d fields, want 4: %q", lineNumber, len(fields), line)
		}

		wantFirstPath := fields[2]
		if wantFirstPath == "-" {
			wantFirstPath = ""
		}
		wantAjax := fields[3] == "true"
		if fields[3] != "true" && fields[3] != "false" {
			t.Fatalf("fixture line %d has invalid is-ajax value %q", lineNumber, fields[3])
		}

		var request fasthttp.Request
		request.Header.SetMethod(fields[0])
		request.SetRequestURI(fields[1])
		requestCtx := &fasthttp.RequestCtx{}
		requestCtx.Init(&request, &net.TCPAddr{IP: net.ParseIP("192.0.2.1"), Port: 80}, nil)
		context := &W.Context{RequestCtx: requestCtx}

		if got := context.RequestURL(); got != fields[1] {
			t.Errorf("fixture line %d RequestURL() = %q, want %q", lineNumber, got, fields[1])
		}
		if got := context.FirstPath(); got != wantFirstPath {
			t.Errorf("fixture line %d FirstPath() = %q, want %q", lineNumber, got, wantFirstPath)
		}
		if got := context.IsAjax(); got != wantAjax {
			t.Errorf("fixture line %d IsAjax() = %t, want %t", lineNumber, got, wantAjax)
		}
		caseCount++
	}
	if err := scanner.Err(); err != nil {
		t.Fatalf("read shared Go/Goose fixture: %v", err)
	}
	if caseCount == 0 {
		t.Fatal("shared Go/Goose fixture contained no cases")
	}
}
