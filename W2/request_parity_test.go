package W2

import (
	"bufio"
	"bytes"
	"compress/gzip"
	"context"
	"crypto/tls"
	"crypto/x509"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"mime"
	"mime/multipart"
	"net"
	"net/http"
	"net/http/cookiejar"
	"net/http/httptest"
	"net/http/httptrace"
	"net/textproto"
	"net/url"
	"os"
	"os/exec"
	"reflect"
	"slices"
	"sort"
	"strconv"
	"strings"
	"sync/atomic"
	"testing"
	"time"

	"github.com/kokizzu/gotro/W"
	"github.com/valyala/fasthttp"
	"golang.org/x/text/unicode/norm"
)

func TestW2GooseNetHTTPFixtureCoverage(t *testing.T) {
	entries, err := os.ReadDir("testdata")
	if err != nil {
		t.Fatalf("read net/http fixture directory: %v", err)
	}
	goSource, err := os.ReadFile("request_parity_test.go")
	if err != nil {
		t.Fatalf("read Go parity tests: %v", err)
	}
	goSourceText := string(goSource)
	gooseTestPaths := []string{
		"RequestParity_test.goose",
		"RequestParseForm_test.goose",
		"RequestHost_test.goose",
		"http/client/Redirect_integration.goose",
		"http/client/Socks5_integration.goose",
	}
	var gooseSources strings.Builder
	for _, path := range gooseTestPaths {
		source, err := os.ReadFile(path)
		if err != nil {
			t.Fatalf("read Goose parity tests %s: %v", path, err)
		}
		gooseSources.Write(source)
	}
	gooseSourceText := gooseSources.String()

	fixtureCount := 0
	missingReferences := 0
	for _, entry := range entries {
		name := entry.Name()
		if entry.IsDir() || !strings.HasPrefix(name, "net_http_") {
			continue
		}
		fixtureCount++
		goReferences := []string{strconv.Quote(name), strconv.Quote("testdata/" + name)}
		goReferenceFound := false
		for _, reference := range goReferences {
			if strings.Contains(goSourceText, reference) {
				goReferenceFound = true
				break
			}
		}
		if !goReferenceFound {
			missingReferences++
			t.Errorf("net/http fixture %s has no Go parity test reference", name)
		}
		gooseReference := strconv.Quote("W2/testdata/" + name)
		if !strings.Contains(gooseSourceText, gooseReference) {
			missingReferences++
			t.Errorf("net/http fixture %s has no Goose parity or integration reference", name)
		}
	}
	if fixtureCount == 0 {
		t.Fatal("no net/http parity fixtures found")
	}
	if missingReferences == 0 {
		t.Logf("verified Go and Goose references for all %d net/http fixtures", fixtureCount)
	}
}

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

func TestW2RequestMetadataHostProtoParity(t *testing.T) {
	for line, fields := range readParityRows(t, "request_context_host_proto.tsv", 5) {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			raw := strings.ReplaceAll(fields[1], `\r\n`, "\r\n")
			request := fasthttp.AcquireRequest()
			t.Cleanup(func() { fasthttp.ReleaseRequest(request) })
			if err := request.Read(bufio.NewReader(strings.NewReader(raw))); err != nil {
				t.Fatalf("parse request: %v", err)
			}
			requestCtx := &fasthttp.RequestCtx{}
			requestCtx.Init(request, &net.TCPAddr{IP: net.ParseIP("192.0.2.1"), Port: 80}, nil)
			context := &W.Context{RequestCtx: requestCtx}
			if got := string(context.RequestCtx.Host()); got != fields[2] {
				t.Errorf("fasthttp RequestCtx.Host() = %q, want %q", got, fields[2])
			}
			if got := context.Host(); got != fields[3] {
				t.Errorf("W.Context.Host() = %q, want %q", got, fields[3])
			}
			if got := context.Proto(); got != fields[4] {
				t.Errorf("W.Context.Proto() = %q, want %q", got, fields[4])
			}
		})
	}
}

type w2ParityProfile struct {
	Display string  `json:"display"`
	Scores  []int64 `json:"scores"`
}

type w2ParityRequest struct {
	SessionToken string          `json:"sessionToken" query:"sessionToken"`
	Count        int64           `json:"count" query:"count"`
	Profile      w2ParityProfile `json:"profile"`
}

func readParityRows(t *testing.T, name string, columns int) [][]string {
	t.Helper()
	file, err := os.Open("testdata/" + name)
	if err != nil {
		t.Fatalf("open shared Go/Goose fixture %s: %v", name, err)
	}
	defer file.Close()

	var rows [][]string
	scanner := bufio.NewScanner(file)
	for lineNumber := 1; scanner.Scan(); lineNumber++ {
		line := strings.TrimSpace(scanner.Text())
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.Split(line, "\t")
		if len(fields) != columns {
			t.Fatalf("fixture %s line %d has %d columns, want %d", name, lineNumber, len(fields), columns)
		}
		rows = append(rows, fields)
	}
	if err := scanner.Err(); err != nil {
		t.Fatalf("read shared Go/Goose fixture %s: %v", name, err)
	}
	if len(rows) == 0 {
		t.Fatalf("shared Go/Goose fixture %s contained no cases", name)
	}
	return rows
}

func TestW2SharedRequestBindingParity(t *testing.T) {
	for line, fields := range readParityRows(t, "request_binding_parity.tsv", 7) {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			requestURL, err := url.ParseRequestURI(fields[0])
			if err != nil {
				t.Fatalf("parse request target: %v", err)
			}
			var got w2ParityRequest
			query := requestURL.Query()
			if value := query.Get("sessionToken"); value != "" {
				got.SessionToken = value
			}
			if value := query.Get("count"); value != "" {
				got.Count, err = strconv.ParseInt(value, 10, 64)
				if err != nil {
					t.Fatalf("parse query count: %v", err)
				}
			}
			if fields[1] != "-" {
				if err := json.Unmarshal([]byte(fields[1]), &got); err != nil {
					t.Fatalf("decode JSON body: %v", err)
				}
			}
			if fields[2] != "-" {
				got.SessionToken = fields[2]
			}
			wantCount, err := strconv.ParseInt(fields[4], 10, 64)
			if err != nil {
				t.Fatalf("invalid expected count: %v", err)
			}
			var wantScores []int64
			if fields[6] != "-" {
				for _, raw := range strings.Split(fields[6], ",") {
					score, err := strconv.ParseInt(raw, 10, 64)
					if err != nil {
						t.Fatalf("invalid expected score: %v", err)
					}
					wantScores = append(wantScores, score)
				}
			}
			if got.SessionToken != fields[3] || got.Count != wantCount || got.Profile.Display != fields[5] || fmt.Sprint(got.Profile.Scores) != fmt.Sprint(wantScores) {
				t.Fatalf("bound result = %+v, want token=%q count=%d display=%q scores=%v", got, fields[3], wantCount, fields[5], wantScores)
			}
		})
	}

}

func TestW2GotroRequestHeadersParity(t *testing.T) {
	for line, fields := range readParityRows(t, "net_http_gotro_request_headers.tsv", 9) {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			raw := strings.ReplaceAll(fields[1], `\r\n`, "\r\n")
			raw = strings.ReplaceAll(raw, "@SP", " ")
			raw = strings.ReplaceAll(raw, "@TAB", "\t")
			req := fasthttp.AcquireRequest()
			t.Cleanup(func() { fasthttp.ReleaseRequest(req) })
			if fields[0] == "empty-special-fields" {
				// fasthttp rejects a wire HTTP/1.1 request with an empty Host;
				// exercise the resulting empty header state directly instead.
				req.Header.SetMethod("GET")
				req.SetRequestURI("/")
				req.Header.Set("X-Empty", "")
			} else if err := req.Read(bufio.NewReader(strings.NewReader(raw))); err != nil {
				t.Fatalf("parse fasthttp request: %v", err)
			}
			rctx := &fasthttp.RequestCtx{}
			rctx.Init(req, nil, nil)
			got := (&W.Context{RequestCtx: rctx}).Headers()
			if fields[2] == "@absent" {
				if _, found := got["cookie"]; found {
					t.Errorf("W.Context.Headers() unexpectedly contains cookie=%q", got.GetStr("cookie"))
				}
			} else if value := got.GetStr("cookie"); value != fields[2] {
				t.Errorf("W.Context.Headers()[cookie] = %q, want %q", value, fields[2])
			}
			if fields[3] == "@absent" {
				if _, found := got["x-repeat"]; found {
					t.Errorf("W.Context.Headers() unexpectedly contains x-repeat=%q", got.GetStr("x-repeat"))
				}
			} else if value := got.GetStr("x-repeat"); value != fields[3] {
				t.Errorf("W.Context.Headers()[x-repeat] = %q, want %q", value, fields[3])
			}
			wantPresent := make(map[string]bool)
			if fields[4] != "-" {
				for _, key := range strings.Split(fields[4], ",") {
					wantPresent[key] = true
				}
			}
			for _, key := range []string{"host", "user-agent", "content-type", "trailer", "x-empty", "cookie", "x-repeat", "content-length", "transfer-encoding", "connection"} {
				_, found := got[key]
				if found != wantPresent[key] {
					t.Errorf("W.Context.Headers() contains %q = %t, want %t", key, found, wantPresent[key])
				}
			}
			for index, key := range []string{"content-length", "transfer-encoding"} {
				want := fields[5+index]
				if want == "@absent" {
					if _, found := got[key]; found {
						t.Errorf("W.Context.Headers() unexpectedly contains %s=%q", key, got.GetStr(key))
					}
				} else if value := got.GetStr(key); value != want {
					t.Errorf("W.Context.Headers()[%s] = %q, want %q", key, value, want)
				}
			}
			if fields[7] == "@absent" {
				if _, found := got["trailer"]; found {
					t.Errorf("W.Context.Headers() unexpectedly contains trailer=%q", got.GetStr("trailer"))
				}
			} else if value := got.GetStr("trailer"); value != fields[7] {
				t.Errorf("W.Context.Headers()[trailer] = %q, want %q", value, fields[7])
			}
			wantConnection := strings.ReplaceAll(fields[8], "@SP", " ")
			if wantConnection == "@absent" {
				if _, found := got["connection"]; found {
					t.Errorf("W.Context.Headers() unexpectedly contains connection=%q", got.GetStr("connection"))
				}
			} else if value := got.GetStr("connection"); value != wantConnection {
				t.Errorf("W.Context.Headers()[connection] = %q, want %q", value, wantConnection)
			}
		})
	}
	t.Run("cached-mutable-snapshot", func(t *testing.T) {
		req := fasthttp.AcquireRequest()
		t.Cleanup(func() { fasthttp.ReleaseRequest(req) })
		req.Header.SetMethod("GET")
		req.SetRequestURI("/")
		req.Header.Set("X-Mode", "original")
		rctx := &fasthttp.RequestCtx{}
		rctx.Init(req, nil, nil)
		ctx := &W.Context{RequestCtx: rctx}
		headers := ctx.Headers()
		if got := headers.GetStr("x-mode"); got != "original" {
			t.Fatalf("initial W.Context.Headers()[x-mode] = %q, want original", got)
		}
		headers["x-mode"] = "caller"
		req.Header.Set("X-Mode", "request-changed")
		if got := ctx.Headers().GetStr("x-mode"); got != "caller" {
			t.Fatalf("cached W.Context.Headers()[x-mode] = %q, want caller", got)
		}
	})
}

func TestW2RequestContextCookieParity(t *testing.T) {
	for line, fields := range readParityRows(t, "request_context_cookie.tsv", 4) {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			raw := strings.ReplaceAll(fields[1], `\r\n`, "\r\n")
			raw = strings.ReplaceAll(raw, `\t`, "\t")
			raw = strings.ReplaceAll(raw, "@TAB", "\t")
			req := fasthttp.AcquireRequest()
			t.Cleanup(func() { fasthttp.ReleaseRequest(req) })
			if err := req.Read(bufio.NewReader(strings.NewReader(raw))); err != nil {
				t.Fatalf("parse fasthttp request: %v", err)
			}
			requestCtx := &fasthttp.RequestCtx{}
			requestCtx.Init(req, nil, nil)
			ctx := &W.Context{RequestCtx: requestCtx}
			got := ctx.Request.Header.Cookie(fields[2])
			if fields[3] == "@none" {
				if got != nil {
					t.Errorf("fasthttp RequestHeader.Cookie(%q) = %q, want absent", fields[2], got)
				}
				return
			}
			want := strings.ReplaceAll(fields[3], "@TAB", "\t")
			if string(got) != want {
				t.Errorf("fasthttp RequestHeader.Cookie(%q) = %q, want %q", fields[2], got, want)
			}
		})
	}
}

func TestW2SharedNetHTTPRequestParity(t *testing.T) {
	file, err := os.Open("testdata/net_http_request_parity.txt")
	if err != nil {
		t.Fatalf("open shared Go/Goose net/http fixture: %v", err)
	}
	defer file.Close()

	parseValues := func(raw string) []string {
		if raw == "-" {
			return nil
		}
		values := strings.Split(raw, ",")
		for i := range values {
			if values[i] == "@empty" {
				values[i] = ""
			} else if values[i] == "@space" {
				values[i] = " "
			}
		}
		return values
	}
	parseValue := func(raw string) (string, bool) {
		if raw == "-" {
			return "", false
		}
		if raw == "@empty" {
			return "", true
		}
		return raw, true
	}

	scanner := bufio.NewScanner(file)
	caseCount := 0
	for lineNumber := 1; scanner.Scan(); lineNumber++ {
		line := strings.TrimSpace(scanner.Text())
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.Split(line, "|")
		if len(fields) != 9 {
			t.Fatalf("fixture line %d has %d fields, want 9", lineNumber, len(fields))
		}
		body := strings.ReplaceAll(fields[3], `\r\n`, "\r\n")
		request := httptest.NewRequest(fields[0], fields[1], strings.NewReader(body))
		if fields[2] != "-" {
			request.Header.Set("Content-Type", fields[2])
		}
		request.Header.Add("X-Repeat", "first")
		request.Header.Add("x-repeat", "second")
		request.Header.Add("X-Comma", "first, second")
		request.Header.Add("x-comma", "third")
		request.Header.Add("X-Empty", "")

		queryValues := request.URL.Query()[fields[4]]
		wantQueryValues := parseValues(fields[5])
		if got, want := queryValues, wantQueryValues; !slices.Equal(got, want) {
			t.Errorf("fixture line %d URL query values = %q, want %q", lineNumber, got, want)
		}
		wantQueryValue := ""
		if len(wantQueryValues) > 0 {
			wantQueryValue = wantQueryValues[0]
		}
		if got := request.URL.Query().Get(fields[4]); got != wantQueryValue {
			t.Errorf("fixture line %d URL query value = %q, want %q", lineNumber, got, wantQueryValue)
		}
		if got, want := request.Header.Values("x-repeat"), parseValues(fields[8]); !slices.Equal(got, want) {
			t.Errorf("fixture line %d repeated header values = %q, want %q", lineNumber, got, want)
		}
		if got, want := request.Header.Values("x-comma"), []string{"first, second", "third"}; !slices.Equal(got, want) {
			t.Errorf("fixture line %d comma-containing header values = %q, want %q", lineNumber, got, want)
		}
		if got, want := request.Header.Values("x-empty"), []string{""}; !slices.Equal(got, want) {
			t.Errorf("fixture line %d empty header values = %q, want %q", lineNumber, got, want)
		}

		formValue := request.FormValue(fields[4])
		wantFormValue, wantFormFound := parseValue(fields[6])
		_, formFound := request.Form[fields[4]]
		if formFound != wantFormFound || formValue != wantFormValue {
			t.Errorf("fixture line %d FormValue = (%q, present=%t), want (%q, present=%t)", lineNumber, formValue, formFound, wantFormValue, wantFormFound)
		}

		postFormValue := request.PostFormValue(fields[4])
		wantPostFormValue, wantPostFormFound := parseValue(fields[7])
		_, postFormFound := request.PostForm[fields[4]]
		if postFormFound != wantPostFormFound || postFormValue != wantPostFormValue {
			t.Errorf("fixture line %d PostFormValue = (%q, present=%t), want (%q, present=%t)", lineNumber, postFormValue, postFormFound, wantPostFormValue, wantPostFormFound)
		}
		caseCount++
	}
	if err := scanner.Err(); err != nil {
		t.Fatalf("read shared Go/Goose net/http fixture: %v", err)
	}
	if caseCount == 0 {
		t.Fatal("shared Go/Goose net/http fixture contained no cases")
	}
	if caseCount != 50 {
		t.Fatalf("shared Go/Goose net/http fixture has %d cases, want 50", caseCount)
	}
}

func TestW2SharedNetHTTPRequestFieldsParity(t *testing.T) {
	for line, fields := range readDelimitedParityRows(t, "net_http_request_fields_parity.tsv", 6, "|") {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			rawRequest := strings.ReplaceAll(fields[0], "\\r\\n", "\r\n")
			request, err := http.ReadRequest(bufio.NewReader(strings.NewReader(rawRequest)))
			if err != nil {
				t.Fatalf("parse request fields: %v", err)
			}
			if request.Method != fields[1] {
				t.Errorf("Method = %q, want %q", request.Method, fields[1])
			}
			if request.RequestURI != fields[2] {
				t.Errorf("RequestURI = %q, want %q", request.RequestURI, fields[2])
			}
			if request.Host != fields[3] {
				t.Errorf("Host = %q, want %q", request.Host, fields[3])
			}
			wantUserAgent := fields[4]
			if wantUserAgent == "-" {
				wantUserAgent = ""
			}
			if request.UserAgent() != wantUserAgent {
				t.Errorf("UserAgent() = %q, want %q", request.UserAgent(), wantUserAgent)
			}
			wantReferer := fields[5]
			if wantReferer == "-" {
				wantReferer = ""
			}
			if request.Referer() != wantReferer {
				t.Errorf("Referer() = %q, want %q", request.Referer(), wantReferer)
			}
		})
	}
}

func TestW2SharedNetHTTPParseFormParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_parse_form.tsv", 8, "|")
	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			body := fields[4]
			if body == "-" {
				body = ""
			}
			req := httptest.NewRequest(fields[1], fields[2], strings.NewReader(body))
			if fields[3] != "-" {
				req.Header.Set("Content-Type", fields[3])
			}
			err := req.ParseForm()
			if gotValid, wantValid := err == nil, fields[7] == "true"; gotValid != wantValid {
				t.Fatalf("ParseForm valid=%t (error=%v), want valid=%t", gotValid, err, wantValid)
			}
			gotForm, err := json.Marshal(req.Form)
			if err != nil {
				t.Fatalf("marshal ParseForm Form: %v", err)
			}
			if got := string(gotForm); got != fields[5] {
				t.Errorf("ParseForm Form = %s, want %s", got, fields[5])
			}
			gotPostForm, err := json.Marshal(req.PostForm)
			if err != nil {
				t.Fatalf("marshal ParseForm PostForm: %v", err)
			}
			if got := string(gotPostForm); got != fields[6] {
				t.Errorf("ParseForm PostForm = %s, want %s", got, fields[6])
			}
		})
	}
	if len(rows) != 15 {
		t.Fatalf("shared ParseForm fixture has %d cases, want 15", len(rows))
	}
}

func TestW2SharedNetHTTPReadRequestFieldsParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_readrequest_fields_parity.tsv", 21, "|")
	if len(rows) != 10 {
		t.Fatalf("shared ReadRequest field cases = %d, want 10", len(rows))
	}
	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			rawRequest := strings.ReplaceAll(fields[1], "\\r\\n", "\r\n")
			wireBody := fields[16]
			if wireBody == "-" {
				wireBody = ""
			} else {
				wireBody = strings.ReplaceAll(wireBody, "\\r\\n", "\r\n")
				wireBody = strings.ReplaceAll(wireBody, "@LF", "\n")
			}
			rawRequest += wireBody
			reader := bufio.NewReader(strings.NewReader(rawRequest))
			request, err := http.ReadRequest(reader)
			if err != nil {
				t.Fatalf("net/http.ReadRequest: %v", err)
			}
			defer request.Body.Close()
			cloned := request.Clone(context.Background())
			if cloned == request || cloned.URL == request.URL || cloned.Method != request.Method ||
				cloned.RequestURI != request.RequestURI || cloned.ProtoMajor != request.ProtoMajor ||
				cloned.ProtoMinor != request.ProtoMinor || cloned.Close != request.Close ||
				cloned.ContentLength != request.ContentLength ||
				!slices.Equal(cloned.TransferEncoding, request.TransferEncoding) ||
				!reflect.DeepEqual(cloned.Header, request.Header) || !reflect.DeepEqual(cloned.Trailer, request.Trailer) {
				t.Fatalf("Request.Clone changed parsed request fields: clone=%#v original=%#v", cloned, request)
			}
			if cloned.Body != request.Body {
				t.Fatal("Request.Clone did not preserve the shallow Body reference")
			}
			clonedPath := cloned.URL.Path
			request.URL.Path = "/mutated"
			if cloned.URL.Path != clonedPath {
				t.Errorf("mutating original URL changed cloned path to %q", cloned.URL.Path)
			}

			if request.Method != fields[2] || request.RequestURI != fields[3] || request.Host != fields[4] {
				t.Errorf("method/URI/host = %q/%q/%q, want %q/%q/%q", request.Method, request.RequestURI, request.Host, fields[2], fields[3], fields[4])
			}
			wantProtoMajor, err := strconv.Atoi(fields[5])
			if err != nil {
				t.Fatalf("invalid ProtoMajor fixture value %q: %v", fields[5], err)
			}
			wantProtoMinor, err := strconv.Atoi(fields[6])
			if err != nil {
				t.Fatalf("invalid ProtoMinor fixture value %q: %v", fields[6], err)
			}
			if request.ProtoMajor != wantProtoMajor || request.ProtoMinor != wantProtoMinor {
				t.Errorf("protocol = HTTP/%d.%d, want HTTP/%d.%d", request.ProtoMajor, request.ProtoMinor, wantProtoMajor, wantProtoMinor)
			}
			wantClose, err := strconv.ParseBool(fields[7])
			if err != nil {
				t.Fatalf("invalid Close fixture value %q: %v", fields[7], err)
			}
			if request.Close != wantClose {
				t.Errorf("Close = %t, want %t", request.Close, wantClose)
			}
			wantContentLength, err := strconv.ParseInt(fields[8], 10, 64)
			if err != nil {
				t.Fatalf("invalid ContentLength fixture value %q: %v", fields[8], err)
			}
			if request.ContentLength != wantContentLength {
				t.Errorf("ContentLength = %d, want %d", request.ContentLength, wantContentLength)
			}
			wantTransferEncoding := fields[9]
			if wantTransferEncoding == "-" {
				wantTransferEncoding = ""
			}
			if got := strings.Join(request.TransferEncoding, ","); got != wantTransferEncoding {
				t.Errorf("TransferEncoding = %q, want %q", got, wantTransferEncoding)
			}
			wantExpect := fields[15]
			if wantExpect == "-" {
				wantExpect = ""
			}
			if got := request.Header.Get("Expect"); got != wantExpect {
				t.Errorf("Header.Get(Expect) = %q, want %q", got, wantExpect)
			}
			wantBody := fields[17]
			if wantBody == "-" {
				wantBody = ""
			} else {
				wantBody = strings.ReplaceAll(wantBody, "@LF", "\n")
			}
			gotBody, err := io.ReadAll(request.Body)
			if err != nil {
				t.Fatalf("read request body: %v", err)
			}
			if string(gotBody) != wantBody {
				t.Errorf("body = %q, want %q", gotBody, wantBody)
			}
			wantUnread := fields[20]
			if wantUnread == "-" {
				wantUnread = ""
			}
			gotUnread, err := io.ReadAll(reader)
			if err != nil {
				t.Fatalf("read bytes after request body: %v", err)
			}
			if string(gotUnread) != wantUnread {
				t.Errorf("bytes after request body = %q, want %q", gotUnread, wantUnread)
			}
			if fields[18] == "-" {
				if len(request.Trailer) != 0 {
					t.Errorf("trailers = %v, want none", request.Trailer)
				}
			} else if got := request.Trailer.Get(fields[18]); got != fields[19] {
				t.Errorf("trailer %q = %q, want %q", fields[18], got, fields[19])
			}
		})
	}
}

func TestW2SharedNetHTTPRequestProtoMajorParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_request_proto_major.tsv", 5, "|")
	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			rawRequest := strings.ReplaceAll(fields[1], "\\r\\n", "\r\n")
			request, err := http.ReadRequest(bufio.NewReader(strings.NewReader(rawRequest)))
			if err != nil {
				t.Fatalf("net/http.ReadRequest: %v", err)
			}
			defer request.Body.Close()
			wantMajor, err := strconv.Atoi(fields[3])
			if err != nil {
				t.Fatalf("invalid ProtoMajor fixture value %q: %v", fields[3], err)
			}
			wantMinor, err := strconv.Atoi(fields[4])
			if err != nil {
				t.Fatalf("invalid ProtoMinor fixture value %q: %v", fields[4], err)
			}
			if request.Method != fields[2] || request.ProtoMajor != wantMajor || request.ProtoMinor != wantMinor {
				t.Fatalf("net/http request method/protocol = %q/HTTP/%d.%d, want %q/HTTP/%d.%d", request.Method, request.ProtoMajor, request.ProtoMinor, fields[2], wantMajor, wantMinor)
			}
			for _, threshold := range []struct{ major, minor int }{{1, 0}, {1, 1}, {1, 2}, {2, 0}, {2, 1}} {
				want := wantMajor > threshold.major || wantMajor == threshold.major && wantMinor >= threshold.minor
				if got := request.ProtoAtLeast(threshold.major, threshold.minor); got != want {
					t.Errorf("ProtoAtLeast(%d, %d) = %t, want %t for HTTP/%d.%d", threshold.major, threshold.minor, got, want, wantMajor, wantMinor)
				}
			}
		})
	}
	if len(rows) != 4 {
		t.Fatalf("Request ProtoMajor fixture cases = %d, want 4", len(rows))
	}
}

func TestW2SharedNetHTTPRequestURLPartsParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_request_url_parts.tsv", 5, "|")
	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			rawRequest := fields[1] + " " + fields[2] + " HTTP/1.1\r\nHost: example.com\r\n\r\n"
			request, err := http.ReadRequest(bufio.NewReader(strings.NewReader(rawRequest)))
			if err != nil {
				t.Fatalf("net/http.ReadRequest: %v", err)
			}
			defer request.Body.Close()
			wantQuery := fields[4]
			if wantQuery == "-" {
				wantQuery = ""
			}
			if request.URL.Path != fields[3] || request.URL.RawQuery != wantQuery {
				t.Errorf("net/http URL path/query = %q/%q, want %q/%q", request.URL.Path, request.URL.RawQuery, fields[3], wantQuery)
			}
		})
	}
	if len(rows) != 7 {
		t.Fatalf("Request URL parts fixture cases = %d, want 7", len(rows))
	}
}

func TestW2SharedNetHTTPRequestHeaderCloneParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_request_header_clone.tsv", 4, "|")
	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			headerBlock := strings.ReplaceAll(fields[1], `\r\n`, "\r\n")
			headerBlock = strings.ReplaceAll(headerBlock, `\t`, "\t")
			rawRequest := "GET / HTTP/1.1\r\n" + headerBlock + "\r\n\r\n"
			request, err := http.ReadRequest(bufio.NewReader(strings.NewReader(rawRequest)))
			if err != nil {
				t.Fatalf("net/http.ReadRequest: %v", err)
			}
			defer request.Body.Close()
			cloned := request.Header.Clone()
			got, found := cloned[fields[2]]
			if fields[3] == "@missing" {
				if found {
					t.Errorf("Header.Clone contains absent key %q with %q", fields[2], got)
				}
				return
			}
			var want []string
			if fields[3] == "@empty" {
				want = []string{""}
			} else {
				want = strings.Split(fields[3], ",")
			}
			if !found || !slices.Equal(got, want) {
				t.Errorf("Header.Clone[%q] = %q, present=%t, want %q", fields[2], got, found, want)
			}
			if len(got) > 0 {
				original := request.Header[fields[2]][0]
				got[0] = "clone-mutated"
				if request.Header[fields[2]][0] != original {
					t.Errorf("mutating cloned %q also changed the original header", fields[2])
				}
			}
		})
	}
	if len(rows) != 6 {
		t.Fatalf("Request Header.Clone fixture cases = %d, want 6", len(rows))
	}
}

func TestW2SharedNetHTTPRequestCloneParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_request_header_clone.tsv", 4, "|")
	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			headerBlock := strings.ReplaceAll(fields[1], `\r\n`, "\r\n")
			headerBlock = strings.ReplaceAll(headerBlock, `\t`, "\t")
			rawRequest := "GET / HTTP/1.1\r\n" + headerBlock + "\r\n\r\n"
			request, err := http.ReadRequest(bufio.NewReader(strings.NewReader(rawRequest)))
			if err != nil {
				t.Fatalf("net/http.ReadRequest: %v", err)
			}
			defer request.Body.Close()
			cloned := request.Clone(context.Background())
			if cloned == request || cloned.URL == request.URL || cloned.Method != request.Method ||
				cloned.RequestURI != request.RequestURI || cloned.ProtoMinor != request.ProtoMinor ||
				cloned.ContentLength != request.ContentLength || cloned.Close != request.Close ||
				!reflect.DeepEqual(cloned.Header, request.Header) {
				t.Fatalf("Request.Clone did not preserve request fields: clone=%#v original=%#v", cloned, request)
			}
			clonedPath := cloned.URL.Path
			request.URL.Path = "/mutated"
			if cloned.URL.Path != clonedPath {
				t.Errorf("mutating original URL changed cloned path to %q", cloned.URL.Path)
			}
			if fields[2] != "Host" && fields[3] != "@missing" {
				clonedValues := slices.Clone(cloned.Header[fields[2]])
				request.Header.Set(fields[2], "mutated")
				if !slices.Equal(cloned.Header[fields[2]], clonedValues) {
					t.Errorf("mutating original header %q changed clone to %q", fields[2], cloned.Header[fields[2]])
				}
			}
		})
	}
	if len(rows) != 6 {
		t.Fatalf("Request.Clone fixture cases = %d, want 6", len(rows))
	}
}

func TestW2SharedNetHTTPRequestURLStructParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_request_url_struct.tsv", 20, "|")
	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			rawRequest := fields[1] + " " + fields[2] + " HTTP/1.1\r\nHost: fallback.example\r\n\r\n"
			request, err := http.ReadRequest(bufio.NewReader(strings.NewReader(rawRequest)))
			if err != nil {
				t.Fatalf("net/http.ReadRequest: %v", err)
			}
			defer request.Body.Close()
			want := func(index int) string {
				if fields[index] == "-" {
					return ""
				}
				return fields[index]
			}
			wantBool := func(index int) bool {
				value, err := strconv.ParseBool(fields[index])
				if err != nil {
					t.Fatalf("invalid boolean fixture value at field %d: %q", index, fields[index])
				}
				return value
			}
			var username, password string
			var hasUser, hasPassword bool
			if request.URL.User != nil {
				username = request.URL.User.Username()
				password, hasPassword = request.URL.User.Password()
				hasUser = true
			}
			if request.URL.Scheme != want(3) || request.URL.Opaque != want(4) ||
				username != want(5) || password != want(6) || hasUser != wantBool(7) ||
				hasPassword != wantBool(8) || request.URL.Host != want(9) ||
				request.URL.Path != want(10) || request.URL.RawPath != want(11) ||
				request.URL.OmitHost != wantBool(12) || request.URL.ForceQuery != wantBool(13) ||
				request.URL.RawQuery != want(14) || request.URL.Fragment != want(15) ||
				request.URL.RawFragment != want(16) {
				t.Errorf("URL = %#v (user=%q password=%q passwordSet=%t), want scheme=%q opaque=%q user=%q password=%q hasUser=%t hasPassword=%t host=%q path=%q rawPath=%q omitHost=%t forceQuery=%t rawQuery=%q fragment=%q rawFragment=%q",
					request.URL, username, password, hasPassword, want(3), want(4), want(5), want(6), wantBool(7), wantBool(8), want(9), want(10), want(11), wantBool(12), wantBool(13), want(14), want(15), want(16))
			}
			if request.URL.IsAbs() != wantBool(17) || request.URL.Hostname() != want(18) || request.URL.Port() != want(19) {
				t.Errorf("URL helpers = (%t, %q, %q), want (%t, %q, %q)",
					request.URL.IsAbs(), request.URL.Hostname(), request.URL.Port(), wantBool(17), want(18), want(19))
			}
		})
	}
	if len(rows) != 21 {
		t.Fatalf("Request URL struct fixture cases = %d, want 21", len(rows))
	}
}

func TestW2SharedNetHTTPRequestURLResolveReferenceParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_request_url_resolve.tsv", 4, "|")
	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			base, err := url.Parse(fields[1])
			if err != nil {
				t.Fatalf("parse base URL: %v", err)
			}
			reference, err := url.Parse(fields[2])
			if err != nil {
				t.Fatalf("parse reference URL: %v", err)
			}
			if got := base.String(); got != fields[1] {
				t.Errorf("parsed base URL = %q, want %q", got, fields[1])
			}
			if got := reference.String(); got != fields[2] {
				t.Errorf("parsed reference URL = %q, want %q", got, fields[2])
			}
			if got := base.ResolveReference(reference).String(); got != fields[3] {
				t.Errorf("ResolveReference(%q) = %q, want %q", fields[2], got, fields[3])
			}
			if got, err := base.Parse(fields[2]); err != nil || got.String() != fields[3] {
				t.Errorf("Parse(%q) = (%q, %v), want (%q, nil)", fields[2], got, err, fields[3])
			}
		})
	}
	if len(rows) != 37 {
		t.Fatalf("URL ResolveReference fixture cases = %d, want 37", len(rows))
	}
	invalidRows := readDelimitedParityRows(t, "net_http_request_url_invalid.tsv", 2, "|")
	if len(invalidRows) != 31 {
		t.Fatalf("invalid URL fixture cases = %d, want 31", len(invalidRows))
	}
	for _, fields := range invalidRows {
		if _, err := url.Parse(fields[1]); err == nil {
			t.Errorf("url.Parse(%q) accepted malformed URL (%s)", fields[1], fields[0])
		}
	}
	if _, err := url.Parse("/bad\npath"); err == nil {
		t.Error("url.Parse accepted a control byte in path")
	}
	if parsed, err := url.Parse("/?tag=%ZZ"); err != nil || parsed.String() != "/?tag=%ZZ" {
		t.Errorf("url.Parse of malformed query = (%v, %v), want raw query preserved", parsed, err)
	}
}

func TestW2SharedNetHTTPRequestURLParseRequestURIParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_request_url_parse_request_uri.tsv", 15, "|")
	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			parsed, err := url.ParseRequestURI(fields[1])
			if fields[2] != "true" {
				if err == nil {
					t.Errorf("url.ParseRequestURI(%q) succeeded, want an error", fields[1])
				}
				return
			}
			if err != nil {
				t.Fatalf("url.ParseRequestURI(%q): %v", fields[1], err)
			}
			want := func(index int) string {
				if fields[index] == "-" {
					return ""
				}
				return fields[index]
			}
			wantBool := func(index int) bool {
				value, parseErr := strconv.ParseBool(fields[index])
				if parseErr != nil {
					t.Fatalf("invalid bool fixture field %d: %q", index, fields[index])
				}
				return value
			}
			username, password := "", ""
			hasUser, hasPassword := false, false
			if parsed.User != nil {
				username = parsed.User.Username()
				password, hasPassword = parsed.User.Password()
				hasUser = true
			}
			if parsed.Scheme != want(3) || parsed.Opaque != want(4) ||
				username != want(5) || password != want(6) || hasUser != wantBool(7) ||
				hasPassword != wantBool(8) || parsed.Host != want(9) || parsed.Path != want(10) ||
				parsed.RawPath != want(11) || parsed.OmitHost != wantBool(12) ||
				parsed.ForceQuery != wantBool(13) || parsed.RawQuery != want(14) ||
				parsed.Fragment != "" || parsed.RawFragment != "" {
				t.Errorf("parsed request URI = %#v, user=%q password=%q hasUser=%t hasPassword=%t", parsed, username, password, hasUser, hasPassword)
			}
		})
	}
	if len(rows) != 25 {
		t.Fatalf("URL ParseRequestURI fixture cases = %d, want 25", len(rows))
	}
}

func TestW2SharedNetHTTPRequestURLJoinPathParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_request_url_join_path.tsv", 7, "|")
	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			baseText := fields[1]
			if baseText == "@empty" {
				baseText = ""
			}
			var elements []string
			for _, raw := range fields[2:6] {
				if raw == "-" {
					continue
				}
				if raw == "@empty" {
					raw = ""
				}
				elements = append(elements, raw)
			}

			base, err := url.Parse(baseText)
			if err != nil {
				t.Fatalf("url.Parse(%q): %v", baseText, err)
			}
			joined, err := url.JoinPath(baseText, elements...)
			if fields[6] == "@error" {
				if err == nil {
					t.Fatalf("url.JoinPath(%q, %q) succeeded, want invalid escaped-path error", baseText, elements)
				}
				if got := base.JoinPath(elements...).String(); got != base.String() {
					t.Errorf("URL.JoinPath(%q) = %q after invalid element, want unchanged %q", elements, got, base.String())
				}
				return
			}
			if err != nil {
				t.Fatalf("url.JoinPath(%q, %q): %v", baseText, elements, err)
			}
			want := fields[6]
			if want == "@empty" {
				want = ""
			}
			if joined != want {
				t.Errorf("url.JoinPath(%q, %q) = %q, want %q", baseText, elements, joined, want)
			}
			if got := base.JoinPath(elements...).String(); got != want {
				t.Errorf("URL.JoinPath(%q) = %q, want %q", elements, got, want)
			}
		})
	}
	if len(rows) != 29 {
		t.Fatalf("URL JoinPath fixture cases = %d, want 29", len(rows))
	}
	if _, err := url.JoinPath("https://example.test/%ZZ"); err == nil {
		t.Error("url.JoinPath accepted a base URL with an invalid path escape")
	}
}

func TestW2SharedNetHTTPRequestURLParseFieldsParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_request_url_parse_fields.tsv", 16, "|")
	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			parsed, err := url.Parse(fields[1])
			if err != nil {
				t.Fatalf("url.Parse(%q): %v", fields[1], err)
			}
			want := func(index int) string {
				if fields[index] == "-" {
					return ""
				}
				return fields[index]
			}
			wantBool := func(index int) bool {
				value, parseErr := strconv.ParseBool(fields[index])
				if parseErr != nil {
					t.Fatalf("invalid bool fixture field %d: %q", index, fields[index])
				}
				return value
			}
			username, password := "", ""
			hasUser, hasPassword := false, false
			if parsed.User != nil {
				username = parsed.User.Username()
				password, hasPassword = parsed.User.Password()
				hasUser = true
			}
			if parsed.Scheme != want(2) || parsed.Opaque != want(3) ||
				username != want(4) || password != want(5) || hasUser != wantBool(6) ||
				hasPassword != wantBool(7) || parsed.Host != want(8) || parsed.Path != want(9) ||
				parsed.RawPath != want(10) || parsed.OmitHost != wantBool(11) ||
				parsed.ForceQuery != wantBool(12) || parsed.RawQuery != want(13) ||
				parsed.Fragment != want(14) || parsed.RawFragment != want(15) {
				t.Errorf("parsed URL = %#v, user=%q password=%q hasPassword=%t; want scheme=%q opaque=%q user=%q password=%q hasUser=%t hasPassword=%t host=%q path=%q rawPath=%q omitHost=%t forceQuery=%t rawQuery=%q fragment=%q rawFragment=%q",
					parsed, username, password, hasPassword, want(2), want(3), want(4), want(5),
					wantBool(6), wantBool(7), want(8), want(9), want(10), wantBool(11),
					wantBool(12), want(13), want(14), want(15))
			}
		})
	}
	if len(rows) != 13 {
		t.Fatalf("URL parse field fixture cases = %d, want 13", len(rows))
	}
}

func TestW2SharedNetHTTPRequestURLEscapedPathParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_request_url_escaped_path.tsv", 4, "|")
	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			rawRequest := fields[1] + " " + fields[2] + " HTTP/1.1\r\nHost: fallback.example\r\n\r\n"
			request, err := http.ReadRequest(bufio.NewReader(strings.NewReader(rawRequest)))
			if err != nil {
				t.Fatalf("net/http.ReadRequest: %v", err)
			}
			defer request.Body.Close()
			want := fields[3]
			if want == "-" {
				want = ""
			}
			if got := request.URL.EscapedPath(); got != want {
				t.Errorf("URL.EscapedPath() = %q, want %q", got, want)
			}
		})
	}
	if len(rows) != 16 {
		t.Fatalf("request URL EscapedPath cases = %d, want 16", len(rows))
	}
	if got := (&url.URL{Path: "/café"}).EscapedPath(); got != "/caf%C3%A9" {
		t.Errorf("EscapedPath for raw UTF-8 Path = %q, want %q", got, "/caf%C3%A9")
	}
}

func TestW2SharedNetHTTPRequestRawUTF8TargetParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_request_raw_utf8_target.tsv", 5, "|")
	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			rawRequest := "GET " + fields[1] + " HTTP/1.1\r\nHost: fallback.example\r\nX-Original: untouched\r\n\r\n"
			request, err := http.ReadRequest(bufio.NewReader(strings.NewReader(rawRequest)))
			if err != nil {
				t.Fatalf("net/http.ReadRequest: %v", err)
			}
			defer request.Body.Close()
			wantHost := request.URL.Host
			if wantHost == "" {
				wantHost = "fallback.example"
			}
			if request.RequestURI != fields[1] || request.Host != wantHost || request.Header.Get("X-Original") != "untouched" || request.URL.Path != fields[2] || request.URL.EscapedPath() != fields[3] {
				t.Errorf("request URI/host/header/path/escaped path = %q/%q/%q/%q/%q, want %q/%q/%q/%q/%q", request.RequestURI, request.Host, request.Header.Get("X-Original"), request.URL.Path, request.URL.EscapedPath(), fields[1], wantHost, "untouched", fields[2], fields[3])
			}
			wantQuery := fields[4]
			if wantQuery == "-" {
				wantQuery = ""
			}
			if request.URL.RawQuery != wantQuery {
				t.Errorf("URL.RawQuery = %q, want %q", request.URL.RawQuery, wantQuery)
			}
		})
	}
	if len(rows) != 3 {
		t.Fatalf("raw UTF-8 request-target cases = %d, want 3", len(rows))
	}
}

func TestW2SharedNetHTTPRequestURLRequestURIParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_request_url_request_uri.tsv", 4, "|")
	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			rawRequest := fields[1] + " " + fields[2] + " HTTP/1.1\r\nHost: fallback.example\r\n\r\n"
			request, err := http.ReadRequest(bufio.NewReader(strings.NewReader(rawRequest)))
			if err != nil {
				t.Fatalf("net/http.ReadRequest: %v", err)
			}
			defer request.Body.Close()
			if got := request.URL.RequestURI(); got != fields[3] {
				t.Errorf("URL.RequestURI() = %q, want %q", got, fields[3])
			}
		})
	}
	if len(rows) != 13 {
		t.Fatalf("request URL RequestURI cases = %d, want 13", len(rows))
	}

	for name, test := range map[string]struct {
		url  url.URL
		want string
	}{
		"empty-path-query":    {url.URL{RawQuery: "q=1"}, "/?q=1"},
		"forced-empty-query":  {url.URL{ForceQuery: true}, "/?"},
		"opaque-double-slash": {url.URL{Scheme: "http", Opaque: "//example.test/path", RawQuery: "q=1"}, "http://example.test/path?q=1"},
	} {
		t.Run(name, func(t *testing.T) {
			if got := test.url.RequestURI(); got != test.want {
				t.Errorf("URL.RequestURI() = %q, want %q", got, test.want)
			}
		})
	}
}

func TestW2SharedNetHTTPRequestURLEscapedFragmentParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_request_url_escaped_fragment.tsv", 4, "|")
	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			parsedURL := url.URL{Fragment: fields[1], RawFragment: fields[2]}
			if got := parsedURL.EscapedFragment(); got != fields[3] {
				t.Errorf("URL.EscapedFragment() = %q, want %q", got, fields[3])
			}
		})
	}
	if len(rows) != 14 {
		t.Fatalf("request URL escaped-fragment cases = %d, want 14", len(rows))
	}
}

func TestW2SharedNetHTTPRequestURLStringParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_request_url_string.tsv", 16, "|")
	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			value := func(field string) string {
				if field == "-" {
					return ""
				}
				return field
			}
			var user *url.Userinfo
			if fields[5] == "1" {
				if fields[6] == "1" {
					user = url.UserPassword(value(fields[3]), value(fields[4]))
				} else {
					user = url.User(value(fields[3]))
				}
			}
			parsedURL := url.URL{
				Scheme: value(fields[1]), Opaque: value(fields[2]), User: user, Host: value(fields[7]),
				Path: value(fields[8]), RawPath: value(fields[9]), OmitHost: fields[10] == "1",
				ForceQuery: fields[11] == "1", RawQuery: value(fields[12]),
				Fragment: value(fields[13]), RawFragment: value(fields[14]),
			}
			want := value(fields[15])
			if got := parsedURL.String(); got != want {
				t.Errorf("URL.String() = %q, want %q", got, want)
			}
			marshaled, err := parsedURL.MarshalBinary()
			if err != nil || !bytes.Equal(marshaled, []byte(want)) {
				t.Errorf("URL.MarshalBinary() = (%q, %v), want (%q, nil)", marshaled, err, want)
			}
			appended, err := parsedURL.AppendBinary([]byte("prefix:"))
			if err != nil || !bytes.Equal(appended, []byte("prefix:"+want)) {
				t.Errorf("URL.AppendBinary() = (%q, %v), want (%q, nil)", appended, err, "prefix:"+want)
			}
			unmarshaled := url.URL{Scheme: "old", Host: "old.example", Path: "/old"}
			if err := unmarshaled.UnmarshalBinary([]byte(want)); err != nil {
				t.Fatalf("URL.UnmarshalBinary(%q): %v", want, err)
			}
			wantURL, err := url.Parse(want)
			if err != nil {
				t.Fatalf("url.Parse(%q): %v", want, err)
			}
			if !reflect.DeepEqual(unmarshaled, *wantURL) {
				t.Errorf("URL.UnmarshalBinary(%q) = %#v, want %#v", want, unmarshaled, *wantURL)
			}
		})
	}
	if len(rows) != 17 {
		t.Fatalf("request URL String cases = %d, want 17", len(rows))
	}
	unchanged := url.URL{Scheme: "https", Host: "kept.example", Path: "/before"}
	before := unchanged
	if err := unchanged.UnmarshalBinary([]byte("http://[::1")); err == nil {
		t.Fatal("URL.UnmarshalBinary accepted an invalid URL")
	}
	if !reflect.DeepEqual(unchanged, before) {
		t.Errorf("URL.UnmarshalBinary changed the receiver on error: got %#v, want %#v", unchanged, before)
	}
}

func TestW2SharedNetHTTPRequestURLRedactedParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_request_url_redacted.tsv", 14, "|")
	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			value := func(field string) string {
				if field == "-" {
					return ""
				}
				return field
			}
			var user *url.Userinfo
			if fields[5] == "1" {
				if fields[6] == "1" {
					user = url.UserPassword(value(fields[3]), value(fields[4]))
				} else {
					user = url.User(value(fields[3]))
				}
			}
			parsedURL := url.URL{
				Scheme: value(fields[1]), Opaque: value(fields[2]), User: user,
				Host: value(fields[7]), Path: value(fields[8]), ForceQuery: fields[9] == "1",
				RawQuery: value(fields[10]), Fragment: value(fields[11]), RawFragment: value(fields[12]),
			}
			if got, want := parsedURL.Redacted(), value(fields[13]); got != want {
				t.Errorf("URL.Redacted() = %q, want %q", got, want)
			}
		})
	}
	if len(rows) != 9 {
		t.Fatalf("request URL Redacted cases = %d, want 9", len(rows))
	}
}

func TestW2SharedNetHTTPCrossOriginProtectionParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_cross_origin_parity.tsv", 9, "|")
	if len(rows) != 49 {
		t.Fatalf("shared CrossOriginProtection cases = %d, want 49", len(rows))
	}
	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			protection := http.NewCrossOriginProtection()
			if fields[6] != "-" {
				for _, origin := range strings.Split(fields[6], "~") {
					if err := protection.AddTrustedOrigin(origin); err != nil {
						t.Fatalf("AddTrustedOrigin(%q): %v", origin, err)
					}
				}
			}
			if fields[7] != "-" {
				for _, pattern := range strings.Split(fields[7], "~") {
					protection.AddInsecureBypassPattern(pattern)
				}
			}

			request := httptest.NewRequest(fields[1], "https://"+fields[2]+fields[3], nil)
			request.URL.Scheme = ""
			request.URL.Host = ""
			if fields[4] != "-" {
				request.Header.Set("Sec-Fetch-Site", fields[4])
			}
			if fields[5] != "-" {
				request.Header.Set("Origin", fields[5])
			}

			recorder := httptest.NewRecorder()
			handler := protection.Handler(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
				w.WriteHeader(http.StatusOK)
			}))
			handler.ServeHTTP(recorder, request)
			wantStatus, err := strconv.Atoi(fields[8])
			if err != nil {
				t.Fatalf("invalid status fixture value %q: %v", fields[8], err)
			}
			if recorder.Code != wantStatus {
				t.Errorf("status = %d, want %d", recorder.Code, wantStatus)
			}
		})
	}
}

func TestW2SharedNetHTTPCrossOriginTrustedOriginValidationParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_cross_origin_trusted_origin.tsv", 2, "|")
	if len(rows) != 20 {
		t.Fatalf("shared trusted-origin validation cases = %d, want 20", len(rows))
	}
	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			origin := fields[0]
			if origin == "@empty" {
				origin = ""
			}
			err := http.NewCrossOriginProtection().AddTrustedOrigin(origin)
			if got, want := err == nil, fields[1] == "true"; got != want {
				t.Errorf("AddTrustedOrigin accepted=%t, want %t (error=%v)", got, want, err)
			}
		})
	}
}

func TestW2SharedNetHTTPHeaderParity(t *testing.T) {
	for line, fields := range readDelimitedParityRows(t, "net_http_header_parity.tsv", 4, "|") {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			headerBlock := fields[0]
			if headerBlock == "-" {
				headerBlock = ""
			} else {
				headerBlock = strings.ReplaceAll(headerBlock, `\r\n`, "\r\n")
			}
			requestText := "GET / HTTP/1.1\r\nHost: example.test\r\n" + headerBlock + "\r\n"
			request, err := http.ReadRequest(bufio.NewReader(strings.NewReader(requestText)))
			if err != nil {
				t.Fatalf("parse raw request headers: %v", err)
			}
			want := make([]string, 0, 2)
			for _, field := range fields[2:] {
				if field != "@none" {
					if field == "@empty" {
						field = ""
					}
					want = append(want, field)
				}
			}
			if got := request.Header.Values(fields[1]); !slices.Equal(got, want) {
				t.Fatalf("header values for %q = %q, want %q", fields[1], got, want)
			}
			wantFirst := ""
			if len(want) > 0 {
				wantFirst = want[0]
			}
			if got := request.Header.Get(fields[1]); got != wantFirst {
				t.Errorf("Header.Get(%q) = %q, want first value %q", fields[1], got, wantFirst)
			}
		})
	}
}

func TestW2SharedNetHTTPHeaderTokenParity(t *testing.T) {
	cases := readDelimitedParityRows(t, "net_http_header_has_token.tsv", 4, "|")
	if len(cases) != 32 {
		t.Fatalf("shared Header.hasToken cases = %d, want 32", len(cases))
	}
	for _, fields := range cases {
		t.Run(fields[0], func(t *testing.T) {
			header := make(http.Header)
			for _, value := range strings.Split(fields[1], "~") {
				if value == "@empty" {
					value = ""
				} else {
					value = decodeResponseHeaderFixtureEscapes(value)
				}
				header.Add("Connection", value)
			}
			token := fields[2]
			if token == "@empty" {
				token = ""
			}
			got := netHTTPHasToken(header.Get("Connection"), token)
			want := fields[3] == "true"
			if got != want {
				t.Fatalf("net/http hasToken(%q, %q) = %t, want %t", header.Get("Connection"), fields[2], got, want)
			}
		})
	}
}

// netHTTPHasToken is the unexported net/http.hasToken contract tested against
// the standard-library hasTokenTests table in W2/testdata/net_http_header_has_token.tsv.
func netHTTPHasToken(value, token string) bool {
	if token == "" || len(token) > len(value) {
		return false
	}
	for start := 0; start+len(token) <= len(value); start++ {
		if start > 0 && !netHTTPHeaderTokenBoundary(value[start-1]) {
			continue
		}
		end := start + len(token)
		if end < len(value) && !netHTTPHeaderTokenBoundary(value[end]) {
			continue
		}
		equal := true
		for offset := 0; offset < len(token); offset++ {
			if netHTTPASCIILower(value[start+offset]) != netHTTPASCIILower(token[offset]) {
				equal = false
				break
			}
		}
		if equal {
			return true
		}
	}
	return false
}

func netHTTPHeaderTokenBoundary(value byte) bool {
	return value == ' ' || value == ',' || value == '\t'
}

func netHTTPASCIILower(value byte) byte {
	if value >= 'A' && value <= 'Z' {
		return value + ('a' - 'A')
	}
	return value
}

func TestW2SharedNetHTTPHeaderWriteSubsetParity(t *testing.T) {
	cases := readDelimitedParityRows(t, "net_http_header_write_parity.tsv", 3, "|")
	fieldRows := readDelimitedParityRows(t, "net_http_header_write_fields.tsv", 3, "|")
	if len(cases) != 8 {
		t.Fatalf("shared Header.WriteSubset cases = %d, want 8", len(cases))
	}
	for line, fields := range cases {
		t.Run(fields[0], func(t *testing.T) {
			header := make(http.Header)
			for _, row := range fieldRows {
				if row[0] != fields[0] {
					continue
				}
				name := decodeResponseHeaderFixtureEscapes(row[1])
				if row[2] == "@nil-values" {
					header[name] = nil
					continue
				}
				if row[2] == "@empty-list" {
					header[name] = []string{}
					continue
				}
				value := row[2]
				if value == "@empty" {
					value = ""
				} else {
					value = strings.ReplaceAll(value, `\r\n`, "\r\n")
				}
				header[name] = append(header[name], value)
			}
			exclude := make(map[string]bool)
			if fields[1] != "-" {
				for _, name := range strings.Split(fields[1], ",") {
					exclude[name] = true
				}
			}
			var got strings.Builder
			if err := header.WriteSubset(&got, exclude); err != nil {
				t.Fatalf("Go Header.WriteSubset: %v", err)
			}
			want := fields[2]
			if want == "@empty" {
				want = ""
			} else {
				want = decodeResponseHeaderFixtureEscapes(want)
			}
			if got.String() != want {
				t.Fatalf("Go Header.WriteSubset = %q, want %q (fixture row %d)", got.String(), want, line+1)
			}
		})
	}
}

func TestW2SharedNetHTTPParserParity(t *testing.T) {
	for line, fields := range readDelimitedParityRows(t, "net_http_parse_parity.txt", 3, "|") {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			rawRequest := fields[2]
			if rawRequest == "@empty" {
				rawRequest = ""
			} else {
				rawRequest = strings.ReplaceAll(rawRequest, `\r\n`, "\r\n")
			}
			_, err := http.ReadRequest(bufio.NewReader(strings.NewReader(rawRequest)))
			gotAccepted := err == nil
			wantAccepted := fields[0] == "ok"
			if (fields[0] != "ok" && fields[0] != "error") || (fields[1] != "ok" && fields[1] != "error") {
				t.Fatalf("unknown Go or Goose parse outcome %q/%q", fields[0], fields[1])
			}
			if gotAccepted != wantAccepted {
				t.Fatalf("net/http.ReadRequest accepted=%t (error=%v), want accepted=%t", gotAccepted, err, wantAccepted)
			}
			if wantAccepted {
				headEnd := strings.Index(rawRequest, "\r\n\r\n")
				if headEnd < 0 {
					t.Fatal("accepted request has no complete header terminator")
				}
				for cut := 0; cut < headEnd+4; cut++ {
					prefix := rawRequest[:cut]
					if _, err := http.ReadRequest(bufio.NewReader(strings.NewReader(prefix))); err == nil {
						t.Fatalf("net/http.ReadRequest accepted truncated header prefix of %d/%d bytes", cut, headEnd+4)
					}
				}
				if _, err := http.ReadRequest(bufio.NewReader(strings.NewReader(rawRequest[:headEnd+4]))); err != nil {
					t.Fatalf("net/http.ReadRequest rejected complete header: %v", err)
				}
			}
		})
	}
	testW2SharedNetHTTPParserFramingParity(t)
}

func testW2SharedNetHTTPParserFramingParity(t *testing.T) {
	t.Helper()
	rows := readDelimitedParityRows(t, "net_http_request_transfer_parity.tsv", 9, "|")
	if len(rows) != 20 {
		t.Fatalf("shared request framing cases = %d, want 20", len(rows))
	}
	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			headers := ""
			if fields[1] != "-" {
				headers = strings.ReplaceAll(fields[1], `\r\n`, "\r\n")
				headers = strings.ReplaceAll(headers, "@empty", "")
				headers = strings.ReplaceAll(headers, "@VTAB", "\x0b")
			}
			rawRequest := "POST / HTTP/1.1\r\nHost: example.test\r\n"
			if headers != "" {
				rawRequest += headers + "\r\n"
			}
			rawRequest += "\r\n"
			request, err := http.ReadRequest(bufio.NewReader(strings.NewReader(rawRequest)))
			wantAccepted := fields[3] == "ok"
			if (fields[3] != "ok" && fields[3] != "error") ||
				(fields[5] != "-" && fields[5] != "chunked") {
				t.Fatalf("invalid Go framing expectation %q/%q", fields[3], fields[5])
			}
			if (err == nil) != wantAccepted {
				t.Fatalf("net/http.ReadRequest accepted=%t (error=%v), want accepted=%t", err == nil, err, wantAccepted)
			}
			if !wantAccepted {
				return
			}
			defer request.Body.Close()
			wantLength, parseErr := strconv.ParseInt(fields[4], 10, 64)
			if parseErr != nil {
				t.Fatalf("parse expected Content-Length %q: %v", fields[4], parseErr)
			}
			if request.ContentLength != wantLength {
				t.Fatalf("net/http ContentLength = %d, want %d", request.ContentLength, wantLength)
			}
			gotTransferEncoding := strings.Join(request.TransferEncoding, ",")
			wantTransferEncoding := ""
			if fields[5] != "-" {
				wantTransferEncoding = fields[5]
			}
			if gotTransferEncoding != wantTransferEncoding {
				t.Fatalf("net/http TransferEncoding = %q, want %q", gotTransferEncoding, wantTransferEncoding)
			}
		})
	}
}

func TestW2SharedNetHTTPMultipartFileParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_multipart_file_parity.tsv", 7, "|")
	for line, fields := range rows {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			body := strings.ReplaceAll(fields[2], `\r\n`, "\r\n")
			request := httptest.NewRequest("POST", "/upload", strings.NewReader(body))
			request.Header.Set("Content-Type", fields[0])

			file, header, err := request.FormFile(fields[1])
			wantOK := fields[3] == "true"
			if fields[3] != "true" && fields[3] != "false" {
				t.Fatalf("invalid expected multipart-file result %q", fields[3])
			}
			if !wantOK {
				if err == nil || file != nil || header != nil {
					t.Fatalf("FormFile(%q) = (%v, %v, %v), want missing/invalid file", fields[1], file, header, err)
				}
				return
			}
			if err != nil || file == nil || header == nil {
				t.Fatalf("FormFile(%q) = (%v, %v, %v), want file", fields[1], file, header, err)
			}
			content, readErr := io.ReadAll(file)
			closeErr := file.Close()
			if readErr != nil || closeErr != nil {
				t.Fatalf("read/close multipart file: read=%v close=%v", readErr, closeErr)
			}
			if header.Filename != fields[4] || header.Header.Get("Content-Type") != fields[5] || string(content) != fields[6] {
				t.Fatalf("FormFile(%q) = filename %q, content type %q, content %q; want %q, %q, %q",
					fields[1], header.Filename, header.Header.Get("Content-Type"), string(content), fields[4], fields[5], fields[6])
			}
		})
	}
	if len(rows) != 10 {
		t.Fatalf("shared Go/Goose multipart-file fixture has %d cases, want 10", len(rows))
	}
}

func TestW2SharedNetHTTPMultipartRequestParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_multipart_request_parity.tsv", 14, "|")
	for line, fields := range rows {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			body := strings.ReplaceAll(fields[3], `\r\n`, "\r\n")
			request := httptest.NewRequest(fields[0], fields[1], strings.NewReader(body))
			request.Header.Set("Content-Type", fields[2])

			formValue := request.FormValue(fields[4])
			_, formFound := request.Form[fields[4]]
			postFormValue := request.PostFormValue(fields[4])
			_, postFormFound := request.PostForm[fields[4]]
			wantFormFound := fields[5] == "true"
			wantPostFormFound := fields[7] == "true"
			if (fields[5] != "true" && fields[5] != "false") || (fields[7] != "true" && fields[7] != "false") {
				t.Fatalf("invalid form-presence expectations %q/%q", fields[5], fields[7])
			}
			wantFormValue := fields[6]
			if wantFormValue == "@empty" || wantFormValue == "-" {
				wantFormValue = ""
			}
			wantPostFormValue := fields[8]
			if wantPostFormValue == "@empty" || wantPostFormValue == "-" {
				wantPostFormValue = ""
			}
			if formFound != wantFormFound || formValue != wantFormValue {
				t.Errorf("FormValue(%q) = (%q, present=%t), want (%q, present=%t)", fields[4], formValue, formFound, wantFormValue, wantFormFound)
			}
			if postFormFound != wantPostFormFound || postFormValue != wantPostFormValue {
				t.Errorf("PostFormValue(%q) = (%q, present=%t), want (%q, present=%t)", fields[4], postFormValue, postFormFound, wantPostFormValue, wantPostFormFound)
			}

			file, header, err := request.FormFile(fields[9])
			wantFileFound := fields[10] == "true"
			if fields[10] != "true" && fields[10] != "false" {
				t.Fatalf("invalid multipart-file expectation %q", fields[10])
			}
			if !wantFileFound {
				if err == nil || file != nil || header != nil {
					t.Fatalf("FormFile(%q) = (%v, %v, %v), want missing file", fields[9], file, header, err)
				}
				return
			}
			if err != nil || file == nil || header == nil {
				t.Fatalf("FormFile(%q) = (%v, %v, %v), want file", fields[9], file, header, err)
			}
			content, readErr := io.ReadAll(file)
			closeErr := file.Close()
			if readErr != nil || closeErr != nil {
				t.Fatalf("read/close multipart file: read=%v close=%v", readErr, closeErr)
			}
			if header.Filename != fields[11] || header.Header.Get("Content-Type") != fields[12] || string(content) != fields[13] {
				t.Fatalf("FormFile(%q) = filename %q, content type %q, content %q; want %q, %q, %q",
					fields[9], header.Filename, header.Header.Get("Content-Type"), string(content), fields[11], fields[12], fields[13])
			}
		})
	}
	if len(rows) != 4 {
		t.Fatalf("shared Go/Goose multipart-request fixture has %d cases, want 4", len(rows))
	}
}

func TestW2SharedNetHTTPCookieParity(t *testing.T) {
	for line, fields := range readDelimitedParityRows(t, "net_http_cookie_parity.tsv", 5, "|") {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			cookieHeaders := fields[0]
			if cookieHeaders == "-" {
				cookieHeaders = ""
			} else {
				cookieHeaders = strings.ReplaceAll(cookieHeaders, `\r\n`, "\r\n")
			}
			requestText := "GET / HTTP/1.1\r\nHost: example.test\r\n" + cookieHeaders + "\r\n"
			request, err := http.ReadRequest(bufio.NewReader(strings.NewReader(requestText)))
			if err != nil {
				t.Fatalf("parse raw request cookies: %v", err)
			}
			wantValues := make([]string, 0, 3)
			for _, field := range fields[2:] {
				if field == "@none" {
					continue
				}
				if field == "@empty" {
					field = ""
				}
				wantValues = append(wantValues, field)
			}
			cookies := request.CookiesNamed(fields[1])
			gotValues := make([]string, len(cookies))
			for i, cookie := range cookies {
				gotValues[i] = cookie.Value
			}
			if !slices.Equal(gotValues, wantValues) {
				t.Fatalf("CookiesNamed(%q) = %q, want %q", fields[1], gotValues, wantValues)
			}
			cookie, err := request.Cookie(fields[1])
			if len(wantValues) == 0 {
				if err == nil || cookie != nil {
					t.Fatalf("Cookie(%q) = %#v, %v, want missing cookie", fields[1], cookie, err)
				}
			} else if err != nil || cookie == nil || cookie.Value != wantValues[0] {
				t.Fatalf("Cookie(%q) = %#v, %v, want first value %q", fields[1], cookie, err, wantValues[0])
			}
		})
	}
}

func TestW2SharedNetHTTPRequestCookiesNamedParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_request_cookies_named.tsv", 12, "|")
	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			headerBlock := fields[1]
			if headerBlock == "-" {
				headerBlock = ""
			} else {
				headerBlock = strings.ReplaceAll(headerBlock, `\r\n`, "\r\n")
				headerBlock = strings.ReplaceAll(headerBlock, `\t`, "\t")
			}
			rawRequest := "GET / HTTP/1.1\r\nHost: example.test\r\n" + headerBlock + "\r\n"
			request, err := http.ReadRequest(bufio.NewReader(strings.NewReader(rawRequest)))
			if err != nil {
				t.Fatalf("net/http.ReadRequest: %v", err)
			}
			defer request.Body.Close()

			var cookies []*http.Cookie
			if fields[2] == "" {
				cookies = request.Cookies()
				if named := request.CookiesNamed(""); len(named) != 0 {
					t.Fatalf("CookiesNamed(\"\") returned %d cookies, want none", len(named))
				}
			} else {
				cookies = request.CookiesNamed(fields[2])
			}
			wantCount := 0
			for index := 3; index < len(fields); index += 3 {
				if fields[index] != "@none" {
					wantCount++
				}
			}
			if len(cookies) != wantCount {
				t.Fatalf("CookiesNamed(%q) returned %d cookies, want %d: %#v", fields[2], len(cookies), wantCount, cookies)
			}
			cookieIndex := 0
			for index := 3; index < len(fields); index += 3 {
				if fields[index] == "@none" {
					continue
				}
				wantValue := fields[index+1]
				if wantValue == "@empty" {
					wantValue = ""
				}
				wantQuoted, err := strconv.ParseBool(fields[index+2])
				if err != nil {
					t.Fatalf("invalid quoted fixture value %q: %v", fields[index+2], err)
				}
				got := cookies[cookieIndex]
				if got.Name != fields[index] || got.Value != wantValue || got.Quoted != wantQuoted {
					t.Errorf("CookiesNamed(%q)[%d] = {%q, %q, quoted=%t}, want {%q, %q, quoted=%t}",
						fields[2], cookieIndex, got.Name, got.Value, got.Quoted, fields[index], wantValue, wantQuoted)
				}
				cookieIndex++
			}
		})
	}
}

func TestW2NetHTTPRequestCookieLimitParity(t *testing.T) {
	t.Setenv("GODEBUG", "")
	rows := readDelimitedParityRows(t, "net_http_request_cookie_limit.tsv", 8, "|")
	for line, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			requestText := strings.Builder{}
			requestText.WriteString("GET / HTTP/1.1\r\nHost: example.test\r\n")
			counts := [2]int{}
			for index := range counts {
				count, err := strconv.Atoi(fields[index+1])
				if err != nil || count < 0 {
					t.Fatalf("fixture line %d has invalid cookie count %q", line+1, fields[index+1])
				}
				counts[index] = count
				if count == 0 {
					continue
				}
				requestText.WriteString("Cookie: ")
				if index == 0 {
					appendNetHTTPCookiePairs(&requestText, count, fields[3], fields[4])
				} else {
					appendNetHTTPCookiePairs(&requestText, count, fields[4], fields[4])
				}
				requestText.WriteString("\r\n")
			}
			requestText.WriteString("\r\n")

			request, err := http.ReadRequest(bufio.NewReader(strings.NewReader(requestText.String())))
			if err != nil {
				t.Fatalf("parse request with %d and %d cookie pairs: %v", counts[0], counts[1], err)
			}
			wantCount, err := strconv.Atoi(fields[6])
			if err != nil {
				t.Fatalf("fixture line %d has invalid expected count %q", line+1, fields[6])
			}
			cookies := request.CookiesNamed(fields[5])
			if len(cookies) != wantCount || len(request.Cookies()) != wantCount {
				t.Fatalf("CookiesNamed/Cookies count = %d/%d, want %d", len(cookies), len(request.Cookies()), wantCount)
			}
			cookie, err := request.Cookie(fields[5])
			if fields[7] == "@none" {
				if err == nil || cookie != nil {
					t.Fatalf("Cookie(%q) = %#v, %v, want no cookie", fields[5], cookie, err)
				}
			} else if err != nil || cookie == nil || cookie.Value != fields[7] {
				t.Fatalf("Cookie(%q) = %#v, %v; want first value %q", fields[5], cookie, err, fields[7])
			}
		})
	}
}

func TestW2NetHTTPCookieGODEBUGLimitParity(t *testing.T) {
	t.Setenv("GODEBUG", "httpcookiemaxnum=1")
	if cookies, err := http.ParseCookie("a=1; b=2"); err == nil || len(cookies) != 0 {
		t.Fatalf("ParseCookie with limit 1 = (%#v, %v), want limit error", cookies, err)
	}
	request := &http.Request{Header: http.Header{"Cookie": []string{"a=1; b=2"}}}
	if cookies := request.Cookies(); len(cookies) != 0 {
		t.Fatalf("Request.Cookies with limit 1 returned %d cookies, want none", len(cookies))
	}
	response := &http.Response{Header: http.Header{"Set-Cookie": []string{"a=1", "b=2"}}}
	if cookies := response.Cookies(); len(cookies) != 0 {
		t.Fatalf("Response.Cookies with limit 1 returned %d cookies, want none", len(cookies))
	}

	t.Setenv("GODEBUG", "httpcookiemaxnum=0")
	if cookies, err := http.ParseCookie("a=1; b=2"); err != nil || len(cookies) != 2 {
		t.Fatalf("ParseCookie with unlimited cookies = (%#v, %v), want two cookies", cookies, err)
	}
	if cookies := request.Cookies(); len(cookies) != 2 {
		t.Fatalf("Request.Cookies with unlimited cookies returned %d, want two", len(cookies))
	}
	if cookies := response.Cookies(); len(cookies) != 2 {
		t.Fatalf("Response.Cookies with unlimited cookies returned %d, want two", len(cookies))
	}

	t.Setenv("GODEBUG", "httpcookiemaxnum=1,httpcookiemaxnum=0")
	if cookies, err := http.ParseCookie("a=1; b=2"); err != nil || len(cookies) != 2 {
		t.Fatalf("ParseCookie with last duplicate limit = (%#v, %v), want two cookies", cookies, err)
	}
	t.Setenv("GODEBUG", "httpcookiemaxnum=-1")
	if cookies, err := http.ParseCookie("a=1"); err == nil || len(cookies) != 0 {
		t.Fatalf("ParseCookie with negative limit = (%#v, %v), want limit error", cookies, err)
	}
	if cookies := request.Cookies(); len(cookies) != 0 {
		t.Fatalf("Request.Cookies with negative limit returned %d, want none", len(cookies))
	}
	if cookies := response.Cookies(); len(cookies) != 0 {
		t.Fatalf("Response.Cookies with negative limit returned %d, want none", len(cookies))
	}
	t.Setenv("GODEBUG", "httpcookiemaxnum=invalid")
	if cookies, err := http.ParseCookie("a=1; b=2"); err != nil || len(cookies) != 2 {
		t.Fatalf("ParseCookie with invalid limit = (%#v, %v), want default limit", cookies, err)
	}
}

func appendNetHTTPCookiePairs(out *strings.Builder, count int, firstName, restName string) {
	for index := range count {
		if index > 0 {
			out.WriteString("; ")
		}
		name := restName
		if index == 0 {
			name = firstName
		}
		out.WriteString(name)
		out.WriteByte('=')
		out.WriteString(strconv.Itoa(index))
	}
}

func TestW2SharedNetHTTPBasicAuthParity(t *testing.T) {
	for line, fields := range readDelimitedParityRows(t, "net_http_basic_auth_parity.txt", 4, "|") {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			headerBlock := fields[0]
			if headerBlock == "-" {
				headerBlock = ""
			} else {
				headerBlock = strings.ReplaceAll(headerBlock, `\r\n`, "\r\n")
			}
			requestText := "GET / HTTP/1.1\r\nHost: example.test\r\n" + headerBlock + "\r\n"
			request, err := http.ReadRequest(bufio.NewReader(strings.NewReader(requestText)))
			if err != nil {
				t.Fatalf("parse raw Basic authorization: %v", err)
			}
			username, password, ok := request.BasicAuth()
			wantOK := fields[3] == "true"
			if fields[3] != "true" && fields[3] != "false" {
				t.Fatalf("invalid Basic authorization result %q", fields[3])
			}
			if ok != wantOK || username != fields[1] || password != fields[2] {
				t.Fatalf("BasicAuth() = (%q, %q, %t), want (%q, %q, %t)", username, password, ok, fields[1], fields[2], wantOK)
			}
		})
	}
}

func TestW2SharedNetHTTPSetBasicAuthParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_set_basic_auth.tsv", 3, "|")
	if len(rows) != 4 {
		t.Fatalf("shared SetBasicAuth cases = %d, want 4", len(rows))
	}
	for line, fields := range rows {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			request, err := http.NewRequest(http.MethodGet, "http://example.test/", nil)
			if err != nil {
				t.Fatal(err)
			}
			request.SetBasicAuth(fields[0], fields[1])
			if got := request.Header.Get("Authorization"); got != fields[2] {
				t.Fatalf("SetBasicAuth header = %q, want %q", got, fields[2])
			}
		})
	}
}

func TestW2SharedNetHTTPAddCookieParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_add_cookie.tsv", 6, "|")
	if len(rows) != 8 {
		t.Fatalf("shared AddCookie cases = %d, want 8 rows covering four Go cases", len(rows))
	}
	for line, fields := range rows {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			request, err := http.NewRequest(http.MethodGet, "http://example.test/", nil)
			if err != nil {
				t.Fatal(err)
			}
			if fields[1] != "-" {
				request.Header.Set("Cookie", fields[1])
			}
			if fields[2] != "@none" {
				request.AddCookie(&http.Cookie{Name: fields[2], Value: fields[3], Quoted: fields[4] == "true"})
			}
			want := fields[5]
			if want == "@empty" {
				want = ""
			}
			if got := request.Header.Get("Cookie"); got != want {
				t.Fatalf("AddCookie header = %q, want %q", got, want)
			}
		})
	}
}

func TestW2SharedNetHTTPCookieValidParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_cookie_valid.tsv", 11, "|")
	if len(rows) != 12 {
		t.Fatalf("shared Cookie.Valid cases = %d, want 12", len(rows))
	}
	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			var cookie *http.Cookie
			if fields[1] != "true" {
				value := fields[3]
				if value == "@empty" {
					value = ""
				}
				cookie = &http.Cookie{
					Name:        fields[2],
					Value:       value,
					Path:        optionalField(fields[4]),
					Domain:      optionalField(fields[5]),
					Secure:      fields[8] == "true",
					Partitioned: fields[9] == "true",
				}
				if fields[6] == "true" {
					year := mustAtoi(t, fields[7])
					cookie.Expires = time.Date(year, time.January, 1, 0, 0, 0, 0, time.UTC)
				}
			}
			got := cookie.Valid() == nil
			want := fields[10] == "true"
			if got != want {
				t.Fatalf("Cookie.Valid() = %t, want %t", got, want)
			}
		})
	}
}

func TestW2SharedNetHTTPCookieParseParity(t *testing.T) {
	t.Setenv("GODEBUG", "")
	rows := readDelimitedParityRows(t, "net_http_parse_cookie.tsv", 9, "|")
	if len(rows) != 10 {
		t.Fatalf("shared ParseCookie cases = %d, want 10", len(rows))
	}
	errorText := map[string]string{
		"blank": "http: blank cookie",
		"equal": "http: '=' not found in cookie",
		"name":  "http: invalid cookie name",
		"value": "http: invalid cookie value",
	}
	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			line := fields[1]
			if line == "@empty" {
				line = ""
			}
			cookies, err := http.ParseCookie(line)
			if fields[2] != "ok" {
				wantError, ok := errorText[fields[2]]
				if !ok {
					t.Fatalf("unknown expected ParseCookie error %q", fields[2])
				}
				if err == nil || err.Error() != wantError || len(cookies) != 0 {
					t.Fatalf("ParseCookie result = (%#v, %v), want no cookies and %q", cookies, err, wantError)
				}
				return
			}
			if err != nil {
				t.Fatalf("ParseCookie(%q) error = %v", line, err)
			}
			wantCount := 0
			for _, base := range []int{3, 6} {
				if fields[base] != "-" {
					wantCount++
				}
			}
			if len(cookies) != wantCount {
				t.Fatalf("ParseCookie(%q) returned %d cookies, want %d", line, len(cookies), wantCount)
			}
			for index, base := range []int{3, 6} {
				if base >= len(fields) || fields[base] == "-" {
					continue
				}
				wantValue := fields[base+1]
				if wantValue == "@empty" {
					wantValue = ""
				}
				if cookies[index].Name != fields[base] || cookies[index].Value != wantValue || cookies[index].Quoted != (fields[base+2] == "true") {
					t.Fatalf("cookie %d = %+v, want name=%q value=%q quoted=%s", index, cookies[index], fields[base], wantValue, fields[base+2])
				}
			}
		})
	}

	for _, count := range []int{3000, 3001} {
		var line strings.Builder
		for i := 0; i < count; i++ {
			if i > 0 {
				line.WriteByte(';')
			}
			line.WriteString("a=")
		}
		cookies, err := http.ParseCookie(line.String())
		if count == 3000 {
			if err != nil || len(cookies) != count {
				t.Fatalf("ParseCookie with %d values returned %d cookies, %v", count, len(cookies), err)
			}
		} else if err == nil || err.Error() != "http: number of cookies exceeded limit" || len(cookies) != 0 {
			t.Fatalf("ParseCookie with %d values returned %d cookies, %v; want limit error", count, len(cookies), err)
		}
	}
}

func TestW2SharedNetHTTPSetCookieParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_set_cookie_parse.tsv", 16, "|")
	if len(rows) != 36 {
		t.Fatalf("shared ParseSetCookie cases = %d, want 36", len(rows))
	}
	errorText := map[string]string{
		"blank": "http: blank cookie",
		"equal": "http: '=' not found in cookie",
		"name":  "http: invalid cookie name",
		"value": "http: invalid cookie value",
	}
	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			line := fields[1]
			if line == "@empty" {
				line = ""
			}
			cookie, err := http.ParseSetCookie(line)
			if fields[2] != "ok" {
				wantError, ok := errorText[fields[2]]
				if !ok {
					t.Fatalf("unknown expected ParseSetCookie error %q", fields[2])
				}
				if err == nil || err.Error() != wantError || cookie != nil {
					t.Fatalf("ParseSetCookie error result = (%#v, %v), want nil and %q", cookie, err, wantError)
				}
				return
			}
			if err != nil || cookie == nil {
				t.Fatalf("ParseSetCookie(%q) = (%#v, %v), want cookie", line, cookie, err)
			}
			wantValue := fields[4]
			if wantValue == "@empty" {
				wantValue = ""
			}
			wantPath, wantDomain, wantRawExpires, wantExpires := fields[6], fields[7], fields[13], fields[14]
			for _, value := range []*string{&wantPath, &wantDomain, &wantRawExpires, &wantExpires} {
				if *value == "-" {
					*value = ""
				}
			}
			wantMaxAge, err := strconv.Atoi(fields[8])
			if err != nil {
				t.Fatalf("invalid fixture MaxAge %q: %v", fields[8], err)
			}
			wantSameSite, err := strconv.Atoi(fields[11])
			if err != nil {
				t.Fatalf("invalid fixture SameSite %q: %v", fields[11], err)
			}
			wantUnparsed := []string(nil)
			if fields[15] != "-" {
				wantUnparsed = strings.Split(fields[15], "~")
			}
			gotExpires := ""
			if !cookie.Expires.IsZero() {
				gotExpires = cookie.Expires.UTC().Format("2006-01-02 15:04:05")
			}
			if cookie.Raw != line || cookie.Name != fields[3] || cookie.Value != wantValue || cookie.Quoted != (fields[5] == "true") ||
				cookie.Path != wantPath || cookie.Domain != wantDomain || cookie.MaxAge != wantMaxAge ||
				cookie.Secure != (fields[9] == "true") || cookie.HttpOnly != (fields[10] == "true") || int(cookie.SameSite) != wantSameSite ||
				cookie.Partitioned != (fields[12] == "true") || cookie.RawExpires != wantRawExpires || gotExpires != wantExpires ||
				!slices.Equal(cookie.Unparsed, wantUnparsed) {
				t.Fatalf("ParseSetCookie(%q) = %+v (expires=%q), want fields name=%q value=%q quoted=%s path=%q domain=%q max-age=%d secure=%s http-only=%s same-site=%d partitioned=%s raw-expires=%q expires=%q unparsed=%q",
					line, cookie, gotExpires, fields[3], wantValue, fields[5], wantPath, wantDomain, wantMaxAge, fields[9], fields[10], wantSameSite, fields[12], wantRawExpires, wantExpires, wantUnparsed)
			}
		})
	}
}

func TestW2SharedNetHTTPSetCookieWriteParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_set_cookie_write.tsv", 11, "|")
	if len(rows) != 30 {
		t.Fatalf("shared Cookie.String cases = %d, want 30", len(rows))
	}
	fixtureValue := func(value string) string {
		if value == "@empty" || value == "-" {
			return ""
		}
		return value
	}
	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			maxAge, err := strconv.Atoi(fields[2])
			if err != nil {
				t.Fatalf("invalid fixture MaxAge %q: %v", fields[2], err)
			}
			goMaxAge := maxAge
			if maxAge == -1 {
				goMaxAge = 0
			} else if maxAge == 0 {
				goMaxAge = -1
			}
			var expires time.Time
			if fields[5] != "-" {
				expires, err = time.Parse(http.TimeFormat, fields[5])
				if err != nil {
					t.Fatalf("invalid fixture Expires %q: %v", fields[5], err)
				}
			}
			sameSite := http.SameSiteDefaultMode
			switch fields[8] {
			case "Lax":
				sameSite = http.SameSiteLaxMode
			case "Strict":
				sameSite = http.SameSiteStrictMode
			case "None":
				sameSite = http.SameSiteNoneMode
			}
			cookie := &http.Cookie{
				Name:        fixtureValue(fields[0]),
				Value:       fixtureValue(fields[1]),
				MaxAge:      goMaxAge,
				Path:        fixtureValue(fields[3]),
				Domain:      fixtureValue(fields[4]),
				Expires:     expires,
				Secure:      fields[6] == "true",
				HttpOnly:    fields[7] == "true",
				SameSite:    sameSite,
				Partitioned: fields[9] == "true",
			}
			want := fixtureValue(fields[10])
			if got := cookie.String(); got != want {
				t.Fatalf("Cookie.String() = %q, want %q", got, want)
			}
			if want != "" {
				recorder := httptest.NewRecorder()
				http.SetCookie(recorder, cookie)
				if got := recorder.Header().Get("Set-Cookie"); got != want {
					t.Fatalf("http.SetCookie header = %q, want %q", got, want)
				}
			}
		})
	}
}

func TestW2SharedNetHTTPResponseCookiesParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_response_cookies.tsv", 4, "|")
	if len(rows) != 4 {
		t.Fatalf("shared Response.Cookies cases = %d, want 4", len(rows))
	}
	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			response := &http.Response{Header: make(http.Header)}
			if fields[1] != "-" {
				for _, line := range strings.Split(fields[1], "~") {
					response.Header.Add("Set-Cookie", line)
				}
			}
			got := response.Cookies()
			wantCount, err := strconv.Atoi(fields[2])
			if err != nil {
				t.Fatalf("invalid fixture cookie count %q: %v", fields[2], err)
			}
			var wantRaw []string
			if fields[3] != "-" {
				wantRaw = strings.Split(fields[3], "~")
			}
			if len(got) != wantCount || len(got) != len(wantRaw) {
				t.Fatalf("Response.Cookies() returned %d cookies, want count %d and raw entries %d", len(got), wantCount, len(wantRaw))
			}
			for i := range got {
				if got[i].Raw != wantRaw[i] {
					t.Fatalf("Response.Cookies()[%d].Raw = %q, want %q", i, got[i].Raw, wantRaw[i])
				}
			}
		})
	}

	// Go's default limit is 3000 response cookie fields; avoid storing a large
	// repeated fixture while checking the same boundary in both implementations.
	response := &http.Response{Header: make(http.Header)}
	for range 3001 {
		response.Header.Add("Set-Cookie", "a=")
	}
	if got := response.Cookies(); len(got) != 0 {
		t.Fatalf("Response.Cookies() with 3001 fields returned %d cookies, want 0", len(got))
	}
}

func TestW2SharedNetHTTPRequestWriteHeadParity(t *testing.T) {
	cases := readDelimitedParityRows(t, "net_http_request_write_head.tsv", 6, "|")
	fieldRows := readDelimitedParityRows(t, "net_http_request_write_fields.tsv", 3, "|")
	if len(cases) != 16 {
		t.Fatalf("shared Request.Write head cases = %d, want 16", len(cases))
	}
	for line, fields := range cases {
		t.Run(fields[0], func(t *testing.T) {
			method := fields[1]
			if method == "-" {
				method = ""
			}
			var request *http.Request
			var err error
			if fields[0] == "star-request" {
				request, err = http.ReadRequest(bufio.NewReader(strings.NewReader("M-SEARCH * HTTP/1.1\r\n\r\n")))
				if err == nil {
					request.Body = nil
				}
			} else {
				request, err = http.NewRequest(method, fields[2], nil)
			}
			if err != nil {
				t.Fatalf("prepare Request.Write case: %v", err)
			}
			switch fields[0] {
			case "host-header-ignored":
				request.Header.Set("Host", "bad.example.com")
			case "opaque-path":
				request, err = http.NewRequest(method, "http://www.google.com/", nil)
				if err != nil {
					t.Fatal(err)
				}
				request.URL.Opaque = "/%2F/%2F/"
			case "opaque-absolute":
				request, err = http.NewRequest(method, "http://x.google.com/", nil)
				if err != nil {
					t.Fatal(err)
				}
				request.URL.Opaque = "//y.google.com/%2F/%2F/"
			case "connect-default":
				request, err = http.NewRequest("CONNECT", "https://proxy.com", nil)
				if err != nil {
					t.Fatal(err)
				}
			case "connect-opaque":
				request, err = http.NewRequest("CONNECT", "https://proxy.com", nil)
				if err != nil {
					t.Fatal(err)
				}
				request.URL.Opaque = "backend:443"
			case "ipv6-zone-from-url":
				request.URL.Host = "[fe80::1%en0]"
			case "ipv6-zone-from-host":
				request.URL.Host = "www.example.com"
				request.Host = "[fe80::1%en0]:8080"
			}
			if fields[3] != "-" {
				if fields[0] != "ipv6-zone-from-url" && fields[0] != "ipv6-zone-from-host" &&
					fields[0] != "opaque-path" && fields[0] != "opaque-absolute" &&
					fields[0] != "connect-default" && fields[0] != "connect-opaque" {
					request.Host = decodeResponseHeaderFixtureEscapes(fields[3])
				}
			}
			if fields[4] != "-" {
				request.Header.Set("User-Agent", decodeResponseHeaderFixtureEscapes(fields[4]))
			}
			for _, row := range fieldRows {
				if row[0] != fields[0] {
					continue
				}
				if row[2] == "@nil-values" {
					request.Header[row[1]] = nil
				} else if row[2] == "@empty-list" {
					request.Header[row[1]] = []string{}
				} else {
					value := row[2]
					if value == "@empty" {
						value = ""
					}
					request.Header[row[1]] = append(request.Header[row[1]], value)
				}
			}
			var got strings.Builder
			if err := request.Write(&got); err != nil {
				t.Fatalf("Request.Write: %v", err)
			}
			want := decodeResponseHeaderFixtureEscapes(fields[5])
			if got.String() != want {
				t.Fatalf("Request.Write = %q, want %q (fixture row %d)", got.String(), want, line+1)
			}
		})
	}
}

func TestW2SharedNetHTTPRequestWriteBodyParity(t *testing.T) {
	cases := readDelimitedParityRows(t, "net_http_request_write_body.tsv", 11, "|")
	if len(cases) != 12 {
		t.Fatalf("shared Request.Write body cases = %d, want 12", len(cases))
	}
	for _, fields := range cases {
		t.Run(fields[0], func(t *testing.T) {
			request, err := http.NewRequest(fields[1], fields[2], nil)
			if err != nil {
				t.Fatalf("NewRequest: %v", err)
			}
			if fields[3] != "-" {
				request.Header.Set("Content-Type", fields[3])
			}
			if fields[4] != "-" {
				request.Header.Set(fields[4], fields[5])
			}
			if fields[6] != "-" {
				body := []byte(fields[6])
				if fields[6] == "@empty" {
					body = []byte{}
				}
				request.Body = io.NopCloser(bytes.NewReader(body))
				request.ContentLength = int64(len(body))
			}
			if fields[7] == "chunked" {
				request.ContentLength = -1
				request.TransferEncoding = []string{"chunked"}
			}

			var wire bytes.Buffer
			if err := request.Write(&wire); err != nil {
				t.Fatalf("Request.Write: %v", err)
			}
			headEnd := bytes.Index(wire.Bytes(), []byte("\r\n\r\n"))
			if headEnd < 0 {
				t.Fatalf("Request.Write omitted the header terminator: %q", wire.String())
			}
			head := string(wire.Bytes()[:headEnd])
			body := wire.Bytes()[headEnd+4:]
			frame := "none"
			for _, line := range strings.Split(head, "\r\n") {
				switch {
				case line == "Transfer-Encoding: chunked":
					frame = "chunked"
				case strings.HasPrefix(line, "Content-Length: "):
					frame = "length:" + strings.TrimPrefix(line, "Content-Length: ")
				}
			}
			if frame != fields[7] {
				t.Fatalf("Request.Write framing = %q, want %q (head %q)", frame, fields[7], head)
			}
			wantBody := []byte(nil)
			if fields[6] != "-" {
				wantBody = []byte(fields[6])
				if fields[6] == "@empty" {
					wantBody = []byte{}
				}
			}
			if fields[7] == "chunked" {
				if len(wantBody) == 0 {
					if fields[10] != "0" {
						t.Fatalf("empty chunk size = %q, want 0", fields[10])
					}
					wantBody = []byte("0\r\n\r\n")
				} else {
					wantBody = []byte(fields[10] + "\r\n" + string(wantBody) + "\r\n0\r\n\r\n")
				}
			}
			if !bytes.Equal(body, wantBody) {
				t.Fatalf("Request.Write body = %q, want %q", body, wantBody)
			}
		})
	}
}

func TestW2SharedNetHTTPRequestWriteCloseParity(t *testing.T) {
	cases := readDelimitedParityRows(t, "net_http_request_write_close.tsv", 8, "|")
	if len(cases) != 5 {
		t.Fatalf("shared close-aware Request.Write cases = %d, want 5", len(cases))
	}
	for _, fields := range cases {
		t.Run(fields[0], func(t *testing.T) {
			newRequest := func() *http.Request {
				request, err := http.NewRequest(fields[1], fields[2], nil)
				if err != nil {
					t.Fatalf("NewRequest: %v", err)
				}
				request.Close = fields[3] == "true"
				if fields[4] != "-" {
					body := []byte(fields[4])
					if fields[4] == "@empty" {
						body = []byte{}
					}
					request.Body = io.NopCloser(bytes.NewReader(body))
					request.ContentLength = int64(len(body))
				}
				if fields[5] == "true" {
					request.ContentLength = -1
					request.TransferEncoding = []string{"chunked"}
				}
				return request
			}

			wantRequest := decodeResponseHeaderFixtureEscapes(fields[6])
			var requestWire bytes.Buffer
			if err := newRequest().Write(&requestWire); err != nil {
				t.Fatalf("Request.Write: %v", err)
			}
			if requestWire.String() != wantRequest {
				t.Fatalf("Request.Write = %q, want %q", requestWire.String(), wantRequest)
			}

			wantProxy := decodeResponseHeaderFixtureEscapes(fields[7])
			var proxyWire bytes.Buffer
			if err := newRequest().WriteProxy(&proxyWire); err != nil {
				t.Fatalf("Request.WriteProxy: %v", err)
			}
			if proxyWire.String() != wantProxy {
				t.Fatalf("Request.WriteProxy = %q, want %q", proxyWire.String(), wantProxy)
			}
		})
	}
}

func TestW2SharedNetHTTPRequestWriteProxyParity(t *testing.T) {
	cases := readDelimitedParityRows(t, "net_http_request_write_proxy.tsv", 11, "|")
	if len(cases) != 10 {
		t.Fatalf("shared Request.WriteProxy cases = %d, want 10", len(cases))
	}
	for _, fields := range cases {
		t.Run(fields[0], func(t *testing.T) {
			request, err := http.NewRequest(fields[1], fields[2], nil)
			if err != nil {
				t.Fatalf("NewRequest: %v", err)
			}
			if fields[7] == "none" {
				request.URL.Scheme = ""
			}
			if fields[8] == "true" {
				request.URL.Path = ""
				request.URL.RawPath = ""
			}
			if fields[3] != "-" {
				request.Host = decodeResponseHeaderFixtureEscapes(fields[3])
			}
			if fields[4] != "-" {
				body := []byte(fields[4])
				if fields[4] == "@empty" {
					body = []byte{}
				}
				request.Body = io.NopCloser(bytes.NewReader(body))
				request.ContentLength = int64(len(body))
			}
			if fields[5] == "chunked" {
				request.ContentLength = -1
				request.TransferEncoding = []string{"chunked"}
			}

			var wire bytes.Buffer
			err = request.WriteProxy(&wire)
			if fields[9] == "invalid-host" {
				if err == nil || !strings.Contains(err.Error(), "invalid Host header") {
					t.Fatalf("Request.WriteProxy error = %v, want invalid Host header", err)
				}
				if wire.Len() != 0 {
					t.Fatalf("Request.WriteProxy wrote %q before rejecting invalid Host", wire.String())
				}
				return
			}
			if err != nil {
				t.Fatalf("Request.WriteProxy: %v", err)
			}
			headEnd := bytes.Index(wire.Bytes(), []byte("\r\n\r\n"))
			if headEnd < 0 {
				t.Fatalf("Request.WriteProxy omitted the header terminator: %q", wire.String())
			}
			head := string(wire.Bytes()[:headEnd])
			body := wire.Bytes()[headEnd+4:]
			requestLine := strings.SplitN(head, "\r\n", 2)[0]
			if requestLine != fields[10] {
				t.Fatalf("Request.WriteProxy line = %q, want %q", requestLine, fields[10])
			}
			frame := "none"
			for _, line := range strings.Split(head, "\r\n") {
				switch {
				case line == "Transfer-Encoding: chunked":
					frame = "chunked"
				case strings.HasPrefix(line, "Content-Length: "):
					frame = "length:" + strings.TrimPrefix(line, "Content-Length: ")
				}
			}
			if frame != fields[5] {
				t.Fatalf("Request.WriteProxy framing = %q, want %q (head %q)", frame, fields[5], head)
			}
			wantBody := []byte(nil)
			if fields[4] != "-" && fields[4] != "@empty" {
				wantBody = []byte(fields[4])
			}
			if fields[5] == "chunked" {
				if len(wantBody) == 0 {
					if fields[6] != "0" {
						t.Fatalf("empty chunk size = %q, want 0", fields[6])
					}
					wantBody = []byte("0\r\n\r\n")
				} else {
					wantBody = []byte(fields[6] + "\r\n" + string(wantBody) + "\r\n0\r\n\r\n")
				}
			}
			if !bytes.Equal(body, wantBody) {
				t.Fatalf("Request.WriteProxy body = %q, want %q", body, wantBody)
			}
		})
	}
}

func TestW2SharedNetHTTPValidRequestHostParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_valid_request_host.tsv", 3, "|")
	if len(rows) != 18 {
		t.Fatalf("shared valid request host cases = %d, want 18", len(rows))
	}
	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			want, err := strconv.ParseBool(fields[2])
			if err != nil {
				t.Fatalf("invalid expected validity %q: %v", fields[2], err)
			}
			host := decodeResponseHeaderFixtureEscapes(fields[1])
			request, err := http.NewRequest("GET", "http://example.test/path", nil)
			if err != nil {
				t.Fatalf("NewRequest: %v", err)
			}
			request.Host = host
			var wire bytes.Buffer
			err = request.WriteProxy(&wire)
			got := err == nil
			if got != want {
				t.Fatalf("Request.WriteProxy host %q accepted=%t, error=%v, want accepted=%t", host, got, err, want)
			}
			if want && wire.Len() == 0 {
				t.Fatal("Request.WriteProxy accepted host without writing a request")
			}
			if !want && (wire.Len() != 0 || !strings.Contains(err.Error(), "invalid Host header")) {
				t.Fatalf("Request.WriteProxy invalid-host result = %q, %v; want error before writing", wire.String(), err)
			}
		})
	}
}

func readDelimitedParityRows(t *testing.T, name string, columns int, delimiter string) [][]string {
	t.Helper()
	file, err := os.Open("testdata/" + name)
	if err != nil {
		t.Fatalf("open shared Go/Goose fixture %s: %v", name, err)
	}
	defer file.Close()

	var rows [][]string
	scanner := bufio.NewScanner(file)
	for lineNumber := 1; scanner.Scan(); lineNumber++ {
		line := strings.TrimSpace(scanner.Text())
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.Split(line, delimiter)
		if len(fields) != columns {
			t.Fatalf("fixture %s line %d has %d columns, want %d", name, lineNumber, len(fields), columns)
		}
		rows = append(rows, fields)
	}
	if err := scanner.Err(); err != nil {
		t.Fatalf("read shared Go/Goose fixture %s: %v", name, err)
	}
	if len(rows) == 0 {
		t.Fatalf("shared Go/Goose fixture %s contained no cases", name)
	}
	return rows
}

func TestW2SharedResponseParity(t *testing.T) {
	rows := readParityRows(t, "response_parity.tsv", 7)
	if len(rows) != 9 {
		t.Fatalf("shared response cases = %d, want 9", len(rows))
	}
	for line, fields := range rows {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			status, err := strconv.Atoi(fields[0])
			if err != nil {
				t.Fatalf("invalid status: %v", err)
			}
			maxAge := 0
			if fields[3] != "-" {
				maxAge, err = strconv.Atoi(fields[3])
				if err != nil {
					t.Fatalf("invalid max age: %v", err)
				}
			}
			recorder := httptest.NewRecorder()
			if fields[2] != "-" {
				cookie := &http.Cookie{Name: "sid", Value: fields[2], Path: "/", HttpOnly: true, SameSite: http.SameSiteLaxMode}
				if fields[2] == "LOGOUT" {
					cookie.Value = ""
					cookie.MaxAge = -1
				} else {
					cookie.MaxAge = maxAge
				}
				http.SetCookie(recorder, cookie)
			}
			if fields[1] != "-" {
				http.Redirect(recorder, httptest.NewRequest(http.MethodGet, "http://example.test/source", nil), fields[1], status)
			} else {
				recorder.WriteHeader(status)
			}
			if recorder.Code != mustAtoi(t, fields[4]) || recorder.Header().Get("Location") != optionalField(fields[5]) {
				t.Fatalf("Go response status/location = %d/%q, want %s/%q", recorder.Code, recorder.Header().Get("Location"), fields[4], optionalField(fields[5]))
			}
			gotCookie := "-"
			if cookie := recorder.Header().Get("Set-Cookie"); cookie != "" {
				gotCookie = cookie
			}
			if gotCookie != "-" && canonicalCookie(gotCookie) != canonicalCookie(fields[6]) {
				t.Fatalf("Go Set-Cookie = %q, want %q", gotCookie, fields[6])
			}
			if gotCookie == "-" && fields[6] != "-" {
				t.Fatalf("Go Set-Cookie = %q, want %q", gotCookie, fields[6])
			}
		})
	}
}

func TestW2SharedResponseStatusLineParity(t *testing.T) {
	for line, fields := range readDelimitedParityRows(t, "net_http_response_status_parity.tsv", 3, "|") {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			status := mustAtoi(t, fields[0])
			minor := mustAtoi(t, fields[2])
			wantText := optionalField(fields[1])
			if got := http.StatusText(status); got != wantText {
				t.Fatalf("http.StatusText(%d) = %q, fixture says %q", status, got, wantText)
			}
			if wantText == "" {
				wantText = fmt.Sprintf("status code %d", status)
			}

			response := &http.Response{
				StatusCode: status,
				ProtoMajor: 1,
				ProtoMinor: minor,
				Header:     make(http.Header),
				Body:       http.NoBody,
			}
			var wire strings.Builder
			if err := response.Write(&wire); err != nil {
				t.Fatalf("write Go HTTP response: %v", err)
			}
			gotLine, _, ok := strings.Cut(wire.String(), "\r\n")
			if !ok {
				t.Fatalf("Go response has no status line: %q", wire.String())
			}
			gotLine += "\r\n"
			wantLine := fmt.Sprintf("HTTP/1.%d %03d %s\r\n", minor, status, wantText)
			if gotLine != wantLine {
				t.Fatalf("Go response status line = %q, want %q", gotLine, wantLine)
			}
		})
	}
}

func TestW2SharedResponseWriteParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_response_write.tsv", 7, "|")
	if len(rows) != 5 {
		t.Fatalf("shared Response.Write cases = %d, want 5", len(rows))
	}
	for line, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			status := mustAtoi(t, fields[1])
			minor := mustAtoi(t, fields[2])
			contentLength := int64(-1)
			if fields[4] != "-" {
				contentLength = int64(mustAtoi(t, fields[4]))
			}
			body := fields[5]
			if body == "@empty" {
				body = ""
			}
			response := &http.Response{
				StatusCode:    status,
				ProtoMajor:    1,
				ProtoMinor:    minor,
				ContentLength: contentLength,
				Body:          io.NopCloser(strings.NewReader(body)),
				Header:        make(http.Header),
				Request:       &http.Request{Method: fields[3]},
			}
			var got strings.Builder
			if err := response.Write(&got); err != nil {
				t.Fatalf("write Go HTTP response: %v", err)
			}
			want := decodeResponseHeaderFixtureEscapes(fields[6])
			if got.String() != want {
				t.Fatalf("Go Response.Write = %q, want %q (fixture row %d)", got.String(), want, line+1)
			}
		})
	}
}

func TestW2SharedResponseCloseHeaderParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_response_close_header.tsv", 7, "|")
	if len(rows) != 1 {
		t.Fatalf("shared response close-header cases = %d, want 1", len(rows))
	}
	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			raw := strings.NewReplacer(`\r`, "\r", `\n`, "\n").Replace(fields[6])
			response, err := http.ReadResponse(bufio.NewReader(strings.NewReader(raw)), nil)
			if err != nil {
				t.Fatalf("Go ReadResponse: %v", err)
			}
			var first bytes.Buffer
			if err := response.Write(&first); err != nil {
				t.Fatalf("first Go Response.Write: %v", err)
			}
			if response.Body != nil {
				_ = response.Body.Close()
			}
			response, err = http.ReadResponse(bufio.NewReader(&first), nil)
			if err != nil {
				t.Fatalf("second Go ReadResponse: %v", err)
			}
			var second strings.Builder
			if err := response.Write(&second); err != nil {
				t.Fatalf("second Go Response.Write: %v", err)
			}
			if response.Body != nil {
				_ = response.Body.Close()
			}
			if got := strings.Count(second.String(), "Connection: close\r\n"); got != 1 {
				t.Fatalf("Go Response.Write emitted %d Connection: close headers; wire=%q", got, second.String())
			}
		})
	}
}

func TestW2SharedNetHTTPRedirectParity(t *testing.T) {
	for line, fields := range readDelimitedParityRows(t, "net_http_redirect_parity.txt", 9, "|") {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			status := mustAtoi(t, fields[3])
			recorder := httptest.NewRecorder()
			if fields[4] == "true" {
				recorder.Header()["Content-Type"] = []string{fields[5]}
			}
			requestPath, err := url.PathUnescape(fields[1])
			if err != nil {
				requestPath = fields[1]
			}
			request := &http.Request{Method: fields[0], URL: &url.URL{Path: requestPath, RawPath: fields[1]}}
			http.Redirect(recorder, request, fields[2], status)

			if recorder.Code != status {
				t.Fatalf("redirect status = %d, want %d", recorder.Code, status)
			}
			if got := recorder.Header().Get("Location"); got != fields[6] {
				t.Fatalf("redirect Location = %q, want %q", got, fields[6])
			}
			if fields[7] == "@present-empty" {
				if _, ok := recorder.Header()["Content-Type"]; !ok {
					t.Fatal("redirect lost explicitly present empty Content-Type")
				}
			} else if got := recorder.Header().Get("Content-Type"); got != optionalField(fields[7]) {
				t.Fatalf("redirect Content-Type = %q, want %q", got, optionalField(fields[7]))
			}
			wantBody := fields[8]
			if wantBody == "@skip" {
				return
			} else if wantBody == "@empty" {
				wantBody = ""
			} else {
				wantBody = strings.ReplaceAll(wantBody, "@NL@", "\n")
			}
			if got := recorder.Body.String(); got != wantBody {
				t.Fatalf("redirect body = %q, want %q", got, wantBody)
			}
		})
	}
}

func TestW2SharedNetHTTPRedirectClientPolicyParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_client_redirect_policy.tsv", 7, "|")
	if len(rows) != 45 {
		t.Fatalf("shared redirect client policy cases = %d, want 45", len(rows))
	}
	for _, fields := range rows {
		fields := fields
		t.Run(fields[0], func(t *testing.T) {
			status := mustAtoi(t, fields[2])
			bodyPresent := fields[3] == "true"
			follow := fields[5] == "true"
			replayBody := fields[6] == "true"
			server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
				body, _ := io.ReadAll(r.Body)
				if r.URL.Path == "/start" {
					w.Header().Set("Location", "/final")
					w.WriteHeader(status)
					_, _ = io.WriteString(w, "redirect response")
					return
				}
				w.Header().Set("X-Observed-Method", r.Method)
				w.Header().Set("X-Observed-Body", string(body))
				w.Header().Set("X-Observed-Content-Type", r.Header.Get("Content-Type"))
				w.WriteHeader(http.StatusOK)
				if r.Method != http.MethodHead {
					_, _ = fmt.Fprintf(w, "%s|%s", r.Method, body)
				}
			}))
			defer server.Close()

			requestBody := ""
			if bodyPresent {
				requestBody = "payload"
			}
			request, err := http.NewRequest(fields[1], server.URL+"/start", strings.NewReader(requestBody))
			if err != nil {
				t.Fatalf("make initial request: %v", err)
			}
			request.Header.Set("Content-Type", "application/test")
			response, err := server.Client().Do(request)
			if err != nil {
				t.Fatalf("Go net/http redirect request: %v", err)
			}
			defer response.Body.Close()
			if follow {
				if response.StatusCode != http.StatusOK {
					t.Fatalf("final status = %d, want 200", response.StatusCode)
				}
				wantBody := ""
				wantContentType := ""
				if replayBody {
					wantContentType = "application/test"
					if bodyPresent {
						wantBody = "payload"
					}
				}
				if got := response.Header.Get("X-Observed-Method"); got != fields[4] {
					t.Errorf("redirect method = %q, want %q", got, fields[4])
				}
				if got := response.Header.Get("X-Observed-Body"); got != wantBody {
					t.Errorf("redirect body = %q, want %q", got, wantBody)
				}
				if got := response.Header.Get("X-Observed-Content-Type"); got != wantContentType {
					t.Errorf("redirect Content-Type = %q, want %q", got, wantContentType)
				}
			} else if response.StatusCode != status {
				t.Fatalf("unfollowed status = %d, want %d", response.StatusCode, status)
			}
		})
	}
}

func TestW2SharedNetHTTPClientRedirectNoLocationParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_client_redirect_no_location.tsv", 4, "|")
	if len(rows) != 2 {
		t.Fatalf("shared redirect-without-Location cases = %d, want 2", len(rows))
	}
	statuses := make(map[string]int, len(rows))
	for _, fields := range rows {
		statuses[fields[2]] = mustAtoi(t, fields[1])
	}
	var requests atomic.Int64
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		var fields []string
		for _, row := range rows {
			if row[2] == r.URL.Path {
				fields = row
				break
			}
		}
		if fields == nil {
			http.NotFound(w, r)
			return
		}
		if r.Method != http.MethodGet || r.Body == nil || r.ContentLength != 0 {
			t.Errorf("redirect-without-Location request = %s %s content-length %d, want empty GET", r.Method, r.URL.Path, r.ContentLength)
		}
		requests.Add(1)
		w.Header().Set("Foo", "Bar")
		w.WriteHeader(statuses[r.URL.Path])
		_, _ = io.WriteString(w, fields[3])
	}))
	defer server.Close()
	for _, fields := range rows {
		response, err := server.Client().Get(server.URL + fields[2])
		if err != nil {
			t.Fatalf("Go net/http %s response without Location: %v", fields[0], err)
		}
		body, readErr := io.ReadAll(response.Body)
		response.Body.Close()
		if readErr != nil || response.StatusCode != mustAtoi(t, fields[1]) || response.Header.Get("Foo") != "Bar" || string(body) != fields[3] {
			t.Errorf("%s response = status %d Foo=%q body=%q read error %v, want status %s Foo=Bar body=%q",
				fields[0], response.StatusCode, response.Header.Get("Foo"), body, readErr, fields[1], fields[3])
		}
	}
	if got := requests.Load(); got != int64(len(rows)) {
		t.Errorf("redirect-without-Location peer requests = %d, want %d", got, len(rows))
	}
}

func TestW2SharedNetHTTPRedirectCheckRedirectParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_client_redirect_callback.tsv", 8, "|")
	if len(rows) != 5 {
		t.Fatalf("shared CheckRedirect cases = %d, want 5", len(rows))
	}
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path == "/callback-post-start" && r.Method != http.MethodPost {
			t.Errorf("initial callback method = %s, want POST", r.Method)
		}
		if r.URL.Path == "/callback-post-final" && r.Method != http.MethodGet {
			t.Errorf("redirected callback method = %s, want GET", r.Method)
		}
		switch r.URL.Path {
		case "/callback-use-last":
			w.Header().Set("Location", "/callback-unused-final")
			w.WriteHeader(http.StatusFound)
			_, _ = io.WriteString(w, "callback-last-body")
		case "/callback-reject":
			w.Header().Set("Location", "/callback-reject-final")
			w.WriteHeader(http.StatusFound)
			_, _ = io.WriteString(w, "callback-reject-body")
		case "/callback-chain-start":
			w.Header().Set("Location", "/callback-chain-middle")
			w.WriteHeader(http.StatusFound)
			_, _ = io.WriteString(w, "callback-chain-hop-one")
		case "/callback-chain-middle":
			w.Header().Set("Location", "/callback-chain-final")
			w.WriteHeader(http.StatusFound)
			_, _ = io.WriteString(w, "callback-chain-hop-two")
		case "/callback-chain-final":
			_, _ = io.WriteString(w, "callback-final-body")
		case "/callback-post-start":
			w.Header().Set("Location", "/callback-post-final")
			w.WriteHeader(http.StatusMovedPermanently)
			_, _ = io.WriteString(w, "callback-post-redirect")
		case "/callback-post-final":
			_, _ = io.WriteString(w, "callback-post-final-body")
		case "/callback-long":
			hop := mustAtoi(t, r.URL.Query().Get("hop"))
			if hop < 15 {
				w.Header().Set("Location", fmt.Sprintf("/callback-long?hop=%d", hop+1))
				w.WriteHeader(http.StatusFound)
				_, _ = io.WriteString(w, "callback-long-redirect")
			} else {
				_, _ = io.WriteString(w, "callback-long-final")
			}
		default:
			http.NotFound(w, r)
		}
	}))
	defer server.Close()

	for _, fields := range rows {
		fields := fields
		t.Run(fields[0], func(t *testing.T) {
			wantCallbacks := mustAtoi(t, fields[6])
			callbackCount := 0
			rejectErr := errors.New(fields[7])
			client := server.Client()
			client.CheckRedirect = func(request *http.Request, via []*http.Request) error {
				if request.Response == nil || request.Response.StatusCode != http.StatusFound && request.Response.StatusCode != http.StatusMovedPermanently {
					t.Errorf("callback response = %v, want redirect response", request.Response)
				}
				if len(via) != callbackCount+1 {
					t.Errorf("callback via count = %d, want %d", len(via), callbackCount+1)
				}
				wantFrom := fields[1]
				wantTo := "/callback-unused-final"
				wantFromMethod := fields[2]
				wantToMethod := fields[2]
				if fields[0] == "reject-redirect" {
					wantTo = "/callback-reject-final"
				}
				if fields[0] == "follow-two-hop" {
					if callbackCount == 0 {
						wantTo = "/callback-chain-middle"
					} else {
						wantFrom = "/callback-chain-middle"
						wantTo = "/callback-chain-final"
					}
				}
				if fields[0] == "follow-method-change" {
					wantTo = "/callback-post-final"
					wantToMethod = http.MethodGet
				}
				if fields[0] == "custom-policy-over-default-limit" {
					wantFrom = fmt.Sprintf("/callback-long?hop=%d", callbackCount)
					wantTo = fmt.Sprintf("/callback-long?hop=%d", callbackCount+1)
				}
				if len(via) > 0 {
					if got := via[len(via)-1].URL.RequestURI(); got != wantFrom {
						t.Errorf("callback from URL = %q, want %q", got, wantFrom)
					}
					if got := via[len(via)-1].Method; got != wantFromMethod {
						t.Errorf("callback from method = %q, want %q", got, wantFromMethod)
					}
				}
				if request.URL.RequestURI() != wantTo || request.Method != wantToMethod {
					t.Errorf("callback next request = %s %s, want %s %s", request.Method, request.URL.RequestURI(), wantToMethod, wantTo)
				}
				callbackCount++
				switch fields[3] {
				case "use-response":
					return http.ErrUseLastResponse
				case "reject":
					return rejectErr
				default:
					return nil
				}
			}

			request, err := http.NewRequest(fields[2], server.URL+fields[1], nil)
			if err != nil {
				t.Fatalf("make request: %v", err)
			}
			response, err := client.Do(request)
			if callbackCount != wantCallbacks {
				t.Errorf("CheckRedirect calls = %d, want %d", callbackCount, wantCallbacks)
			}
			if fields[3] == "reject" {
				if err == nil || response == nil || !strings.Contains(err.Error(), fields[7]) {
					t.Fatalf("Do = response %v, error %v; want response and callback error %q", response, err, fields[7])
				}
			} else if err != nil {
				t.Fatalf("Do: %v", err)
			}
			if response == nil {
				t.Fatal("Do returned a nil response")
			}
			defer response.Body.Close()
			if got, want := response.StatusCode, mustAtoi(t, fields[4]); got != want {
				t.Fatalf("status = %d, want %d", got, want)
			}
			if fields[5] != "-" {
				body, readErr := io.ReadAll(response.Body)
				if readErr != nil || string(body) != fields[5] {
					t.Errorf("body = %q, %v; want %q", body, readErr, fields[5])
				}
			}
		})
	}
}

func TestW2SharedNetHTTPClientExpect100ContinueParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_client_expect_continue.tsv", 6, "|")
	if len(rows) != 6 {
		t.Fatalf("shared Expect: 100-continue cases = %d, want 6", len(rows))
	}
	for _, fields := range rows {
		fields := fields
		t.Run(fields[0], func(t *testing.T) {
			listener, err := net.Listen("tcp", "127.0.0.1:0")
			if err != nil {
				t.Fatalf("listen: %v", err)
			}
			defer listener.Close()
			serverErr := make(chan error, 1)
			go func() {
				conn, err := listener.Accept()
				if err != nil {
					serverErr <- err
					return
				}
				defer conn.Close()
				_ = conn.SetDeadline(time.Now().Add(3 * time.Second))
				reader := bufio.NewReader(conn)
				request, err := http.ReadRequest(reader)
				if err != nil {
					serverErr <- fmt.Errorf("read request: %w", err)
					return
				}
				if request.Method != http.MethodPut || request.Header.Get("Expect") != "100-continue" {
					serverErr <- fmt.Errorf("request = %s with Expect %q", request.Method, request.Header.Get("Expect"))
					return
				}
				status, _ := strconv.Atoi(fields[2])
				closeResponse := fields[3] == "true"
				writeResponse := func() error {
					if _, err := fmt.Fprintf(conn, "HTTP/1.1 %d %s\r\nContent-Length: 0\r\n", status, http.StatusText(status)); err != nil {
						return err
					}
					if closeResponse {
						if _, err := io.WriteString(conn, "Connection: close\r\n"); err != nil {
							return err
						}
					}
					_, err := io.WriteString(conn, "\r\n")
					return err
				}
				if fields[0] == "send-on-continue" || fields[0] == "default-client-send-on-continue" {
					if _, err := io.WriteString(conn, "HTTP/1.1 100 Continue\r\n\r\n"); err != nil {
						serverErr <- err
						return
					}
				} else if fields[0] != "send-after-timeout" {
					if err := writeResponse(); err != nil {
						serverErr <- err
						return
					}
				}

				if fields[4] == "-" {
					if buffered := reader.Buffered(); buffered != 0 {
						serverErr <- fmt.Errorf("body bytes already buffered for close response: %d", buffered)
						return
					}
					_ = conn.SetReadDeadline(time.Now().Add(250 * time.Millisecond))
					if got, err := reader.ReadByte(); err == nil {
						serverErr <- fmt.Errorf("unexpected request body byte %q", got)
						return
					} else if timeoutErr, ok := err.(net.Error); !ok || !timeoutErr.Timeout() {
						if !errors.Is(err, io.EOF) {
							serverErr <- fmt.Errorf("read after close response: %w", err)
							return
						}
					}
				} else {
					body := make([]byte, len(fields[4]))
					started := time.Now()
					if _, err := io.ReadFull(request.Body, body); err != nil {
						serverErr <- fmt.Errorf("read request body: %w", err)
						return
					}
					if string(body) != fields[4] {
						serverErr <- fmt.Errorf("body = %q, want %q", body, fields[4])
						return
					}
					minimumDelay, _ := strconv.Atoi(fields[5])
					if elapsed := time.Since(started).Milliseconds(); elapsed < int64(minimumDelay) {
						serverErr <- fmt.Errorf("body arrived after %dms, want at least %dms", elapsed, minimumDelay)
						return
					}
					if fields[0] == "send-after-timeout" {
						if err := writeResponse(); err != nil {
							serverErr <- err
							return
						}
					} else if fields[0] == "send-on-continue" || fields[0] == "default-client-send-on-continue" {
						if err := writeResponse(); err != nil {
							serverErr <- err
							return
						}
					}
				}
				serverErr <- nil
			}()

			timeoutMS := mustAtoi(t, fields[1])
			transport := &http.Transport{ExpectContinueTimeout: time.Duration(timeoutMS) * time.Millisecond}
			request, err := http.NewRequest(http.MethodPut, "http://"+listener.Addr().String()+"/expect", strings.NewReader("request body"))
			if err != nil {
				t.Fatalf("make request: %v", err)
			}
			request.Header.Set("Expect", "100-continue")
			response, err := transport.RoundTrip(request)
			if err != nil {
				t.Fatalf("RoundTrip: %v", err)
			}
			if response.StatusCode != mustAtoi(t, fields[2]) {
				t.Errorf("status = %d, want %s", response.StatusCode, fields[2])
			}
			_ = response.Body.Close()
			transport.CloseIdleConnections()
			if err := <-serverErr; err != nil {
				t.Errorf("server oracle: %v", err)
			}
		})
	}
}

func TestW2SharedNetHTTPRedirectSequenceParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_client_redirect_sequence.tsv", 6, "|")
	if len(rows) != 16 {
		t.Fatalf("shared redirect sequence cases = %d, want 16", len(rows))
	}
	for _, fields := range rows {
		fields := fields
		t.Run(fields[0], func(t *testing.T) {
			statuses := []int{}
			if fields[2] != "-" {
				for _, part := range strings.Split(fields[2], ",") {
					statuses = append(statuses, mustAtoi(t, part))
				}
			}
			var server *httptest.Server
			var trace []string
			server = httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
				body, _ := io.ReadAll(r.Body)
				trace = append(trace, fmt.Sprintf("%s:%s:%s", r.Method, body, r.Header.Get("Content-Type")))
				hop := mustAtoi(t, r.URL.Query().Get("hop"))
				if hop < len(statuses) {
					status := statuses[hop]
					if status >= 300 && status < 400 {
						w.Header().Set("Location", fmt.Sprintf("%s/sequence/%s?hop=%d", server.URL, fields[0], hop+1))
					}
					w.WriteHeader(status)
					_, _ = io.WriteString(w, "redirect")
					return
				}
				w.WriteHeader(http.StatusOK)
				_, _ = io.WriteString(w, "done")
			}))
			defer server.Close()

			request, err := http.NewRequest(fields[1], server.URL+"/sequence/"+fields[0]+"?hop=0", strings.NewReader(fields[3]))
			if err != nil {
				t.Fatalf("make initial request: %v", err)
			}
			request.Header.Set("Content-Type", "application/test")
			response, err := server.Client().Do(request)
			if err != nil {
				t.Fatalf("Go net/http redirect sequence: %v", err)
			}
			defer response.Body.Close()
			if response.StatusCode != mustAtoi(t, fields[5]) {
				t.Errorf("final status = %d, want %s", response.StatusCode, fields[5])
			}
			if got := strings.Join(trace, ";"); got != fields[4] {
				t.Errorf("request trace = %q, want %q", got, fields[4])
			}
		})
	}
}

func TestW2SharedNetHTTPClientHeadContentLengthParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_client_head.tsv", 4, "|")
	if len(rows) != 3 {
		t.Fatalf("shared client HEAD cases = %d, want 3", len(rows))
	}
	for _, fields := range rows {
		fields := fields
		t.Run(fields[0], func(t *testing.T) {
			server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
				if value := r.URL.Query().Get("cl"); value != "" {
					w.Header().Set("Content-Length", value)
				}
			}))
			defer server.Close()

			url := server.URL + "/head"
			if fields[1] != "@empty" {
				url += "?cl=" + fields[1]
			}
			request, err := http.NewRequest(http.MethodHead, url, nil)
			if err != nil {
				t.Fatalf("make HEAD request: %v", err)
			}
			response, err := server.Client().Do(request)
			if err != nil {
				t.Fatalf("Go net/http HEAD request: %v", err)
			}
			defer response.Body.Close()
			if response.StatusCode != http.StatusOK {
				t.Fatalf("HEAD status = %d, want 200", response.StatusCode)
			}
			wantHeaderLength := fields[2]
			if wantHeaderLength == "@empty" {
				wantHeaderLength = ""
			}
			if got := response.Header.Get("Content-Length"); got != wantHeaderLength {
				t.Errorf("HEAD Content-Length header = %q, want %q", got, wantHeaderLength)
			}
			if response.ContentLength != int64(mustAtoi(t, fields[3])) {
				t.Errorf("HEAD ContentLength = %d, want %s", response.ContentLength, fields[3])
			}
			body, err := io.ReadAll(response.Body)
			if err != nil || len(body) != 0 {
				t.Errorf("HEAD body = %q, err %v; want empty", body, err)
			}
		})
	}
}

func TestW2SharedNetHTTPClientCookieJarParity(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		want := map[string]string{}
		switch r.URL.Path {
		case "/cookie-jar-start":
			want = map[string]string{"explicit": "one", "explicit2": "two"}
			w.Header().Add("Set-Cookie", "session=one; Path=/")
			w.Header().Set("Location", "/cookie-jar-middle")
			w.WriteHeader(http.StatusFound)
			return
		case "/cookie-jar-middle":
			want = map[string]string{"explicit": "one", "session": "one"}
			w.Header().Add("Set-Cookie", "session=two; Path=/")
			w.Header().Add("Set-Cookie", `branch="two words"; Path=/`)
			w.Header().Add("Set-Cookie", "bad name=ignored; Path=/")
			w.Header().Set("Location", "/cookie-jar-final")
			w.WriteHeader(http.StatusFound)
			return
		case "/cookie-jar-final":
			want = map[string]string{"explicit": "one", "session": "two", "branch": "two words"}
		default:
			http.Error(w, "unexpected path", http.StatusNotFound)
			return
		}

		got := make(map[string]string)
		for _, cookie := range r.Cookies() {
			got[cookie.Name] = cookie.Value
		}
		if len(got) != len(want) {
			http.Error(w, fmt.Sprintf("cookies = %#v, want %#v", got, want), http.StatusBadRequest)
			return
		}
		for name, value := range want {
			if got[name] != value {
				http.Error(w, fmt.Sprintf("cookie %q = %q, want %q", name, got[name], value), http.StatusBadRequest)
				return
			}
		}
		if r.URL.Path == "/cookie-jar-final" {
			w.Header().Set("X-Seen-Cookie", r.Header.Get("Cookie"))
			_, _ = io.WriteString(w, "cookie-jar-ok")
		}
	}))
	defer server.Close()

	jar, err := cookiejar.New(nil)
	if err != nil {
		t.Fatalf("create cookie jar: %v", err)
	}
	client := &http.Client{Jar: jar}
	request, err := http.NewRequest(http.MethodGet, server.URL+"/cookie-jar-start", nil)
	if err != nil {
		t.Fatalf("create cookie-jar request: %v", err)
	}
	request.Header.Add("Cookie", "explicit=one")
	request.Header.Add("Cookie", "explicit2=two")
	response, err := client.Do(request)
	if err != nil {
		t.Fatalf("follow CookieJar redirects: %v", err)
	}
	defer response.Body.Close()
	body, err := io.ReadAll(response.Body)
	if err != nil {
		t.Fatalf("read final CookieJar response: %v", err)
	}
	if response.StatusCode != http.StatusOK || string(body) != "cookie-jar-ok" {
		t.Fatalf("final CookieJar response = %d %q, want 200 cookie-jar-ok", response.StatusCode, body)
	}
	if got, want := response.Header.Get("X-Seen-Cookie"), `explicit=one; session=two; branch="two words"`; got != want {
		t.Errorf("final Cookie header = %q, want %q", got, want)
	}
}

func TestW2SharedNetHTTPClientCookieJarExplicitMutationParity(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch r.URL.Path {
		case "/cookie-jar-override-start":
			if got, want := r.Header.Get("Cookie"), `manual=old; keep=one; same="z"; same=a`; got != want {
				http.Error(w, fmt.Sprintf("initial Cookie = %q, want %q", got, want), http.StatusBadRequest)
				return
			}
			w.Header().Add("Set-Cookie", "manual=one; Path=/")
			w.Header().Set("Location", "/cookie-jar-override-middle")
			w.WriteHeader(http.StatusFound)
		case "/cookie-jar-override-middle":
			if got, want := r.Header.Get("Cookie"), "keep=one; same=a; same=z; manual=one"; got != want {
				http.Error(w, fmt.Sprintf("updated Cookie = %q, want %q", got, want), http.StatusBadRequest)
				return
			}
			w.Header().Add("Set-Cookie", "manual=two; Path=/")
			w.Header().Add("Set-Cookie", "keep=; Max-Age=0; Path=/")
			w.Header().Set("Location", "/cookie-jar-override-final")
			w.WriteHeader(http.StatusFound)
		case "/cookie-jar-override-final":
			if got, want := r.Header.Get("Cookie"), "same=a; same=z; manual=two"; got != want {
				http.Error(w, fmt.Sprintf("final Cookie = %q, want %q", got, want), http.StatusBadRequest)
				return
			}
			w.Header().Set("X-Seen-Cookie", r.Header.Get("Cookie"))
			_, _ = io.WriteString(w, "cookie-jar-override-ok")
		default:
			http.Error(w, "unexpected path", http.StatusNotFound)
		}
	}))
	defer server.Close()

	jar, err := cookiejar.New(nil)
	if err != nil {
		t.Fatalf("create cookie jar: %v", err)
	}
	client := &http.Client{Jar: jar}
	request, err := http.NewRequest(http.MethodGet, server.URL+"/cookie-jar-override-start", nil)
	if err != nil {
		t.Fatalf("create CookieJar override request: %v", err)
	}
	request.Header.Set("Cookie", `manual=old; keep=one; same="z"; same=a`)
	response, err := client.Do(request)
	if err != nil {
		t.Fatalf("follow CookieJar override redirects: %v", err)
	}
	defer response.Body.Close()
	body, err := io.ReadAll(response.Body)
	if err != nil {
		t.Fatalf("read final CookieJar override response: %v", err)
	}
	if response.StatusCode != http.StatusOK || string(body) != "cookie-jar-override-ok" {
		t.Fatalf("final CookieJar override response = %d %q, want 200 cookie-jar-override-ok", response.StatusCode, body)
	}
	if got, want := response.Header.Get("X-Seen-Cookie"), "same=a; same=z; manual=two"; got != want {
		t.Errorf("final Cookie header = %q, want %q", got, want)
	}
}

func TestW2SharedNetHTTPClientCookieJarHostScopeParity(t *testing.T) {
	var port string
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch r.URL.Path {
		case "/cookie-jar-host-start":
			if !strings.HasPrefix(r.Host, "cookie-a.example.test:") || r.Header.Get("Cookie") != "" {
				http.Error(w, fmt.Sprintf("first host/cookie = %q/%q", r.Host, r.Header.Get("Cookie")), http.StatusBadRequest)
				return
			}
			http.SetCookie(w, &http.Cookie{Name: "scope", Value: "alpha", Path: "/"})
			w.Header().Set("Location", fmt.Sprintf("http://cookie-b.example.test:%s/cookie-jar-host-middle", port))
			w.WriteHeader(http.StatusFound)
		case "/cookie-jar-host-middle":
			if !strings.HasPrefix(r.Host, "cookie-b.example.test:") || r.Header.Get("Cookie") != "" {
				http.Error(w, fmt.Sprintf("B host received A cookie: %q/%q", r.Host, r.Header.Get("Cookie")), http.StatusBadRequest)
				return
			}
			http.SetCookie(w, &http.Cookie{Name: "scope", Value: "beta", Path: "/"})
			w.Header().Set("Location", fmt.Sprintf("http://cookie-a.example.test:%s/cookie-jar-host-return", port))
			w.WriteHeader(http.StatusFound)
		case "/cookie-jar-host-return":
			if !strings.HasPrefix(r.Host, "cookie-a.example.test:") || r.Header.Get("Cookie") != "scope=alpha" {
				http.Error(w, fmt.Sprintf("A host cookie = %q/%q, want scope=alpha", r.Host, r.Header.Get("Cookie")), http.StatusBadRequest)
				return
			}
			w.Header().Set("Location", fmt.Sprintf("http://cookie-b.example.test:%s/cookie-jar-host-final", port))
			w.WriteHeader(http.StatusFound)
		case "/cookie-jar-host-final":
			if !strings.HasPrefix(r.Host, "cookie-b.example.test:") || r.Header.Get("Cookie") != "scope=beta" {
				http.Error(w, fmt.Sprintf("B host cookie = %q/%q, want scope=beta", r.Host, r.Header.Get("Cookie")), http.StatusBadRequest)
				return
			}
			w.Header().Set("X-Seen-Cookie", r.Header.Get("Cookie"))
			_, _ = io.WriteString(w, "cookie-jar-host-ok")
		default:
			http.Error(w, "unexpected path", http.StatusNotFound)
		}
	}))
	defer server.Close()

	serverURL, err := url.Parse(server.URL)
	if err != nil {
		t.Fatalf("parse test server URL: %v", err)
	}
	port = serverURL.Port()
	jar, err := cookiejar.New(nil)
	if err != nil {
		t.Fatalf("create cookie jar: %v", err)
	}
	dialer := &net.Dialer{}
	transport := &http.Transport{DialContext: func(ctx context.Context, network, _ string) (net.Conn, error) {
		return dialer.DialContext(ctx, network, server.Listener.Addr().String())
	}}
	defer transport.CloseIdleConnections()
	client := &http.Client{Transport: transport, Jar: jar}
	response, err := client.Get(fmt.Sprintf("http://cookie-a.example.test:%s/cookie-jar-host-start", port))
	if err != nil {
		t.Fatalf("follow host-scoped CookieJar redirects: %v", err)
	}
	defer response.Body.Close()
	body, err := io.ReadAll(response.Body)
	if err != nil {
		t.Fatalf("read host-scoped CookieJar response: %v", err)
	}
	if response.StatusCode != http.StatusOK || string(body) != "cookie-jar-host-ok" {
		t.Fatalf("host-scoped CookieJar response = %d %q, want 200 cookie-jar-host-ok", response.StatusCode, body)
	}
	if got, want := response.Header.Get("X-Seen-Cookie"), "scope=beta"; got != want {
		t.Errorf("final host-scoped Cookie header = %q, want %q", got, want)
	}
}

func TestW2SharedCookieJarStorageParity(t *testing.T) {
	jar, err := cookiejar.New(nil)
	if err != nil {
		t.Fatalf("create cookie jar: %v", err)
	}
	rows := readDelimitedParityRows(t, "net_http_cookiejar.tsv", 4, "|")
	if len(rows) != 262 {
		t.Fatalf("shared CookieJar cases = %d, want 262", len(rows))
	}
	for index, row := range rows {
		action, rawURL, value := row[0], row[2], row[3]
		switch action {
		case "reset":
			jar, err = cookiejar.New(nil)
			if err != nil {
				t.Fatalf("reset cookie jar at fixture row %d: %v", index+1, err)
			}
		case "set":
			u, parseErr := url.Parse(rawURL)
			if parseErr != nil {
				t.Fatalf("parse cookie URL at fixture row %d: %v", index+1, parseErr)
			}
			cookie, parseErr := http.ParseSetCookie(value)
			if parseErr != nil {
				// net/http's response-cookie parser drops malformed Set-Cookie
				// fields before calling CookieJar.SetCookies.
				continue
			}
			jar.SetCookies(u, []*http.Cookie{cookie})
		case "get":
			u, parseErr := url.Parse(rawURL)
			if parseErr != nil {
				t.Fatalf("parse cookie lookup URL at fixture row %d: %v", index+1, parseErr)
			}
			request := &http.Request{Header: make(http.Header)}
			for _, cookie := range jar.Cookies(u) {
				request.AddCookie(cookie)
			}
			want := value
			if want == "-" {
				want = ""
			}
			if got := request.Header.Get("Cookie"); got != want {
				t.Errorf("fixture row %d (%s %s): Cookie = %q, want %q", index+1, action, rawURL, got, want)
			}
		default:
			t.Fatalf("unknown action %q at fixture row %d", action, index+1)
		}
	}
}

type w2CustomCookieJarPSL struct{}

func (w2CustomCookieJarPSL) String() string { return "w2-custom-cookie-jar-psl" }

func (w2CustomCookieJarPSL) PublicSuffix(domain string) string {
	domain = strings.ToLower(domain)
	if domain == "deep.www.ck" || strings.HasSuffix(domain, ".deep.www.ck") {
		return "www.ck"
	}
	if domain == "www.ck" || strings.HasSuffix(domain, ".www.ck") {
		return "ck"
	}
	if domain == "co.uk" || strings.HasSuffix(domain, ".co.uk") {
		return "co.uk"
	}
	if strings.HasSuffix(domain, ".ck") {
		prefix := strings.TrimSuffix(domain, ".ck")
		labelStart := strings.LastIndex(prefix, ".") + 1
		return domain[labelStart:]
	}
	return domain[strings.LastIndex(domain, ".")+1:]
}

func TestW2CustomCookieJarPublicSuffixPolicy(t *testing.T) {
	jar, err := cookiejar.New(&cookiejar.Options{PublicSuffixList: w2CustomCookieJarPSL{}})
	if err != nil {
		t.Fatalf("create custom-PSL cookie jar: %v", err)
	}
	set := func(rawURL, line string) {
		t.Helper()
		u, err := url.Parse(rawURL)
		if err != nil {
			t.Fatalf("parse cookie set URL %q: %v", rawURL, err)
		}
		cookie, err := http.ParseSetCookie(line)
		if err != nil {
			t.Fatalf("parse Set-Cookie %q: %v", line, err)
		}
		jar.SetCookies(u, []*http.Cookie{cookie})
	}
	header := func(rawURL string) string {
		t.Helper()
		u, err := url.Parse(rawURL)
		if err != nil {
			t.Fatalf("parse cookie lookup URL %q: %v", rawURL, err)
		}
		request := &http.Request{Header: make(http.Header)}
		for _, cookie := range jar.Cookies(u) {
			request.AddCookie(cookie)
		}
		return request.Header.Get("Cookie")
	}

	set("http://foo.bar.co.uk/", "rejected=one; Domain=co.uk; Path=/")
	if got := header("http://foo.bar.co.uk/"); got != "" {
		t.Fatalf("public-suffix cookie header = %q, want empty", got)
	}
	set("http://foo.bar.co.uk/", "shared=ok; Domain=bar.co.uk; Path=/")
	if got := header("http://sub.bar.co.uk/"); got != "shared=ok" {
		t.Fatalf("registrable-domain cookie header = %q, want shared=ok", got)
	}
	if got := header("http://else.co.uk/"); got != "" {
		t.Fatalf("cross-site cookie header = %q, want empty", got)
	}
	set("http://a.b.ck/", "wild=bad; Domain=b.ck; Path=/")
	if got := header("http://a.b.ck/"); got != "" {
		t.Fatalf("wildcard-public-suffix cookie header = %q, want empty", got)
	}
	set("http://www.ck/", "exception=ok; Domain=www.ck; Path=/")
	if got := header("http://sub.www.ck/"); got != "exception=ok" {
		t.Fatalf("PSL exception cookie header = %q, want exception=ok", got)
	}
	set("http://a.deep.www.ck/", "nested=ok; Domain=www.ck; Path=/")
	if got := header("http://sub.deep.www.ck/"); got != "nested=ok" {
		t.Fatalf("nested PSL exception cookie header = %q, want nested=ok", got)
	}
	if got := header("http://sub.www.ck/"); got != "exception=ok" {
		t.Fatalf("nested PSL exception cookie leaked across sites: %q", got)
	}
	set("http://co.uk/", "root=only; Domain=co.uk; Path=/")
	if got := header("http://co.uk/"); got != "root=only" {
		t.Fatalf("cookie on public-suffix host = %q, want root=only", got)
	}
	if got := header("http://foo.co.uk/"); got != "" {
		t.Fatalf("public-suffix host cookie leaked to subdomain: %q", got)
	}

	redirectJar, err := cookiejar.New(&cookiejar.Options{PublicSuffixList: w2CustomCookieJarPSL{}})
	if err != nil {
		t.Fatalf("create redirect custom-PSL cookie jar: %v", err)
	}
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, request *http.Request) {
		if request.Host != "foo.bar.co.uk" || request.Header.Get("Cookie") != "" {
			http.Error(w, fmt.Sprintf("request Host/Cookie = %q/%q", request.Host, request.Header.Get("Cookie")), http.StatusBadRequest)
			return
		}
		if request.URL.Path == "/psl-start" {
			http.SetCookie(w, &http.Cookie{Name: "blocked", Value: "bad", Domain: "co.uk", Path: "/"})
			http.Redirect(w, request, "/psl-final", http.StatusFound)
			return
		}
		if request.URL.Path == "/psl-final" {
			w.Header().Set("X-Seen-Cookie", "absent")
			_, _ = io.WriteString(w, "cookie-jar-psl-ok")
			return
		}
		http.NotFound(w, request)
	}))
	defer server.Close()
	transport := &http.Transport{DialContext: func(ctx context.Context, network, _ string) (net.Conn, error) {
		return (&net.Dialer{}).DialContext(ctx, network, server.Listener.Addr().String())
	}}
	defer transport.CloseIdleConnections()
	response, err := (&http.Client{Transport: transport, Jar: redirectJar}).Get("http://foo.bar.co.uk/psl-start")
	if err != nil {
		t.Fatalf("follow custom-PSL cookie redirect: %v", err)
	}
	defer response.Body.Close()
	body, err := io.ReadAll(response.Body)
	if err != nil {
		t.Fatalf("read custom-PSL cookie redirect response: %v", err)
	}
	if response.StatusCode != http.StatusOK || string(body) != "cookie-jar-psl-ok" || response.Header.Get("X-Seen-Cookie") != "absent" {
		t.Fatalf("custom-PSL redirect response = %d %q cookie=%q", response.StatusCode, body, response.Header.Get("X-Seen-Cookie"))
	}
}

func TestW2SharedNetHTTPClientHostRedirectParity(t *testing.T) {
	var serverURL string
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch r.URL.Path {
		case "/host-copy-start":
			if got, want := r.Host, "virtual.example.test"; got != want || r.Header.Get("Cookie") != "" {
				http.Error(w, fmt.Sprintf("initial Host/Cookie = %q/%q", got, r.Header.Get("Cookie")), http.StatusBadRequest)
				return
			}
			http.SetCookie(w, &http.Cookie{Name: "host", Value: "virtual", Path: "/"})
			w.Header().Set("Location", "/host-copy-middle")
			w.WriteHeader(http.StatusFound)
		case "/host-copy-middle":
			if got, want := r.Host, "virtual.example.test"; got != want || r.Header.Get("Cookie") != "host=virtual" {
				http.Error(w, fmt.Sprintf("relative redirect Host/Cookie = %q/%q", got, r.Header.Get("Cookie")), http.StatusBadRequest)
				return
			}
			w.Header().Set("Location", serverURL+"/host-copy-final")
			w.WriteHeader(http.StatusFound)
		case "/host-copy-final":
			parsedURL, err := url.Parse(serverURL)
			if err != nil {
				http.Error(w, "invalid local server URL", http.StatusInternalServerError)
				return
			}
			if got, want := r.Host, parsedURL.Host; got != want || r.Header.Get("Cookie") != "" {
				http.Error(w, fmt.Sprintf("absolute redirect Host/Cookie = %q/%q, want %q/no cookie", got, r.Header.Get("Cookie"), want), http.StatusBadRequest)
				return
			}
			_, _ = io.WriteString(w, "host-copy-ok")
		default:
			http.Error(w, "unexpected path", http.StatusNotFound)
		}
	}))
	defer server.Close()
	serverURL = server.URL

	request, err := http.NewRequest(http.MethodGet, serverURL+"/host-copy-start", nil)
	if err != nil {
		t.Fatalf("create custom-Host redirect request: %v", err)
	}
	request.Host = "virtual.example.test"
	jar, err := cookiejar.New(nil)
	if err != nil {
		t.Fatalf("create custom-Host CookieJar: %v", err)
	}
	response, err := (&http.Client{Jar: jar}).Do(request)
	if err != nil {
		t.Fatalf("follow custom-Host redirects: %v", err)
	}
	defer response.Body.Close()
	body, err := io.ReadAll(response.Body)
	if err != nil {
		t.Fatalf("read custom-Host response: %v", err)
	}
	if response.StatusCode != http.StatusOK || string(body) != "host-copy-ok" {
		t.Fatalf("custom-Host response = %d %q, want 200 host-copy-ok", response.StatusCode, body)
	}
}

func TestW2SharedNetHTTPClientRedirectBodyReuseParity(t *testing.T) {
	var firstRemoteAddr string
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch r.URL.Path {
		case "/redirect-body-start":
			firstRemoteAddr = r.RemoteAddr
			http.Redirect(w, r, "/redirect-body-final", http.StatusFound)
		case "/redirect-body-final":
			if r.RemoteAddr != firstRemoteAddr {
				http.Error(w, fmt.Sprintf("redirect used a new connection: %q, want %q", r.RemoteAddr, firstRemoteAddr), http.StatusBadRequest)
				return
			}
			_, _ = io.WriteString(w, "redirect-body-reused")
		default:
			http.Error(w, "unexpected path", http.StatusNotFound)
		}
	}))
	defer server.Close()

	response, err := (&http.Client{}).Get(server.URL + "/redirect-body-start")
	if err != nil {
		t.Fatalf("follow redirect with a response body: %v", err)
	}
	defer response.Body.Close()
	body, err := io.ReadAll(response.Body)
	if err != nil {
		t.Fatalf("read redirect body reuse response: %v", err)
	}
	if response.StatusCode != http.StatusOK || string(body) != "redirect-body-reused" {
		t.Fatalf("redirect body reuse response = %d %q, want 200 redirect-body-reused", response.StatusCode, body)
	}
}

func TestW2SharedNetHTTPClientUserAgentParity(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		values, ok := r.Header[http.CanonicalHeaderKey("User-Agent")]
		if !ok {
			_, _ = io.WriteString(w, "missing")
			return
		}
		if len(values) == 0 {
			_, _ = io.WriteString(w, "empty")
			return
		}
		_, _ = io.WriteString(w, values[0])
	}))
	defer server.Close()

	cases := []struct {
		name         string
		userAgent    string
		headerValues []string
		setHeader    bool
		nilHeader    bool
		wantBody     string
	}{
		{name: "default", wantBody: "Go-http-client/1.1"},
		{name: "explicit", userAgent: "custom-agent/1", setHeader: true, wantBody: "custom-agent/1"},
		{name: "first explicit value", headerValues: []string{"first-agent", "second-agent"}, wantBody: "first-agent"},
		{name: "empty suppresses default", setHeader: true, wantBody: "missing"},
		{name: "nil suppresses default", nilHeader: true, wantBody: "missing"},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			request, err := http.NewRequest(http.MethodGet, server.URL, nil)
			if err != nil {
				t.Fatalf("create request: %v", err)
			}
			if tc.nilHeader {
				request.Header[http.CanonicalHeaderKey("User-Agent")] = nil
			} else if tc.headerValues != nil {
				request.Header[http.CanonicalHeaderKey("User-Agent")] = tc.headerValues
			} else if tc.setHeader {
				request.Header.Set("User-Agent", tc.userAgent)
			}
			response, err := (&http.Client{}).Do(request)
			if err != nil {
				t.Fatalf("send request: %v", err)
			}
			defer response.Body.Close()
			body, err := io.ReadAll(response.Body)
			if err != nil {
				t.Fatalf("read response: %v", err)
			}
			if got := string(body); got != tc.wantBody {
				t.Fatalf("User-Agent result = %q, want %q", got, tc.wantBody)
			}
		})
	}
}

func TestW2SharedNetHTTPClientConnectionCloseParity(t *testing.T) {
	cases := []struct {
		name          string
		requestClose  bool
		responseClose bool
	}{
		{name: "request Connection close", requestClose: true},
		{name: "response Connection close", responseClose: true},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			var remotePorts []string
			server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
				if tc.requestClose && r.Header.Get("Connection") != "close" {
					http.Error(w, "request did not ask to close the connection", http.StatusBadRequest)
					return
				}
				_, port, err := net.SplitHostPort(r.RemoteAddr)
				if err != nil {
					http.Error(w, "invalid remote address", http.StatusInternalServerError)
					return
				}
				remotePorts = append(remotePorts, port)
				if tc.responseClose {
					w.Header().Set("Connection", "close")
				}
				_, _ = io.WriteString(w, port)
			}))
			defer server.Close()

			client := &http.Client{}
			for i := 0; i < 2; i++ {
				request, err := http.NewRequest(http.MethodGet, server.URL, nil)
				if err != nil {
					t.Fatalf("create request %d: %v", i+1, err)
				}
				if tc.requestClose {
					request.Header.Set("Connection", "close")
				}
				response, err := client.Do(request)
				if err != nil {
					t.Fatalf("send request %d: %v", i+1, err)
				}
				body, err := io.ReadAll(response.Body)
				_ = response.Body.Close()
				if err != nil {
					t.Fatalf("read response %d: %v", i+1, err)
				}
				if response.StatusCode != http.StatusOK || len(body) == 0 {
					t.Fatalf("response %d = %d %q, want 200 and a remote port", i+1, response.StatusCode, body)
				}
			}
			if len(remotePorts) != 2 || remotePorts[0] == remotePorts[1] {
				t.Fatalf("server remote ports = %v, want two distinct connections", remotePorts)
			}
		})
	}
}

func TestW2SharedNetHTTPClientConnectionReuseParity(t *testing.T) {
	for _, path := range []string{"/connection-reuse-fixed", "/connection-reuse-chunked"} {
		t.Run(strings.TrimPrefix(path, "/connection-reuse-"), func(t *testing.T) {
			var remotePorts []string
			server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
				_, port, err := net.SplitHostPort(r.RemoteAddr)
				if err != nil {
					http.Error(w, "invalid remote address", http.StatusInternalServerError)
					return
				}
				remotePorts = append(remotePorts, port)
				if path == "/connection-reuse-fixed" {
					w.Header().Set("Content-Length", "6")
				} else {
					w.WriteHeader(http.StatusOK)
					w.(http.Flusher).Flush()
				}
				_, _ = io.WriteString(w, "foobar")
			}))
			defer server.Close()

			client := &http.Client{}
			responses := make([]*http.Response, 0, 3)
			for i := 0; i < 3; i++ {
				response, err := client.Get(server.URL + path)
				if err != nil {
					t.Fatalf("request %d: %v", i+1, err)
				}
				responses = append(responses, response)
				body, err := io.ReadAll(response.Body)
				if err != nil || string(body) != "foobar" {
					t.Fatalf("response %d = %q, %v; want foobar", i+1, body, err)
				}
			}
			for _, response := range responses {
				_ = response.Body.Close()
			}
			if len(remotePorts) != 3 || remotePorts[0] != remotePorts[1] || remotePorts[1] != remotePorts[2] {
				t.Fatalf("server remote ports = %v, want one reused connection", remotePorts)
			}
		})
	}
	t.Run("no-content", func(t *testing.T) {
		var remotePorts []string
		server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			_, port, err := net.SplitHostPort(r.RemoteAddr)
			if err != nil {
				http.Error(w, "invalid remote address", http.StatusInternalServerError)
				return
			}
			remotePorts = append(remotePorts, port)
			w.WriteHeader(http.StatusNoContent)
		}))
		defer server.Close()
		transport := &http.Transport{}
		defer transport.CloseIdleConnections()
		client := &http.Client{Transport: transport}
		for i := 0; i < 4; i++ {
			response, err := client.Get(server.URL)
			if err != nil {
				t.Fatalf("request %d: %v", i+1, err)
			}
			body, readErr := io.ReadAll(response.Body)
			closeErr := response.Body.Close()
			if readErr != nil || closeErr != nil || response.StatusCode != http.StatusNoContent || len(body) != 0 {
				t.Fatalf("response %d = status %d body %q read %v close %v; want empty 204", i+1, response.StatusCode, body, readErr, closeErr)
			}
		}
		if len(remotePorts) != 4 || remotePorts[0] != remotePorts[1] || remotePorts[1] != remotePorts[2] || remotePorts[2] != remotePorts[3] {
			t.Fatalf("204 response remote ports = %v, want one reused connection", remotePorts)
		}
	})
}

func TestW2SharedNetHTTPClientCloseIdleConnectionsParity(t *testing.T) {
	var remotePorts []string
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		_, port, err := net.SplitHostPort(r.RemoteAddr)
		if err != nil {
			http.Error(w, "invalid remote address", http.StatusInternalServerError)
			return
		}
		remotePorts = append(remotePorts, port)
		_, _ = io.WriteString(w, "close-idle-ok")
	}))
	defer server.Close()

	client := &http.Client{}
	for i := 0; i < 2; i++ {
		if i == 1 {
			client.CloseIdleConnections()
		}
		response, err := client.Get(server.URL)
		if err != nil {
			t.Fatalf("request %d: %v", i+1, err)
		}
		body, err := io.ReadAll(response.Body)
		_ = response.Body.Close()
		if err != nil || response.StatusCode != http.StatusOK || string(body) != "close-idle-ok" {
			t.Fatalf("response %d = %d %q, %v", i+1, response.StatusCode, body, err)
		}
	}
	if len(remotePorts) != 2 || remotePorts[0] == remotePorts[1] {
		t.Fatalf("server remote ports = %v, want CloseIdleConnections to force a new connection", remotePorts)
	}
}

func TestW2SharedNetHTTPClientRequestTrailersParity(t *testing.T) {
	cases := readDelimitedParityRows(t, "net_http_client_request_trailers.tsv", 7, "|")
	if len(cases) != 6 {
		t.Fatalf("shared client request trailer cases = %d, want 6", len(cases))
	}
	var received atomic.Int64
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		received.Add(1)
		body, err := io.ReadAll(r.Body)
		if err != nil {
			http.Error(w, "failed to read body", http.StatusBadRequest)
			return
		}
		keys := make([]string, 0, len(r.Trailer))
		for name := range r.Trailer {
			keys = append(keys, name)
		}
		sort.Strings(keys)
		values := make([]string, 0, len(keys))
		for _, name := range keys {
			values = append(values, fmt.Sprintf("%s#%d=%s", name, len(r.Trailer[name]), strings.Join(r.Trailer[name], ",")))
		}
		_, _ = fmt.Fprintf(w, "%s|%s|%s", body, strings.Join(keys, ","), strings.Join(values, ";"))
	}))
	defer server.Close()

	for _, fields := range cases {
		t.Run(fields[0], func(t *testing.T) {
			request, err := http.NewRequest(http.MethodPost, server.URL+"/"+fields[0], strings.NewReader(fields[1]))
			if err != nil {
				t.Fatalf("NewRequest: %v", err)
			}
			request.ContentLength = -1
			request.Trailer = make(http.Header)
			for _, pair := range strings.Split(fields[2], ";") {
				name, value, ok := strings.Cut(pair, "=")
				if !ok {
					t.Fatalf("invalid trailer fixture pair %q", pair)
				}
				decode := func(value string) string {
					return strings.NewReplacer("\\r", "\r", "\\n", "\n").Replace(value)
				}
				name = decode(name)
				if value == "@none" {
					request.Trailer[name] = nil
				} else {
					request.Trailer.Add(name, decode(value))
				}
			}

			response, err := http.DefaultClient.Do(request)
			if fields[3] != "-" {
				if err == nil {
					t.Fatalf("Client.Do accepted invalid request trailer; response = %#v", response)
				}
				if !strings.Contains(err.Error(), fields[3]) {
					t.Fatalf("Client.Do error = %q, want substring %q", err, fields[3])
				}
				if response != nil {
					t.Fatalf("Client.Do returned response for invalid trailer: %#v", response)
				}
				return
			}
			if err != nil {
				t.Fatalf("Client.Do: %v", err)
			}
			body, readErr := io.ReadAll(response.Body)
			_ = response.Body.Close()
			if readErr != nil || response.StatusCode != http.StatusOK {
				t.Fatalf("response = %d %q, read error %v", response.StatusCode, body, readErr)
			}
			want := strings.Join([]string{fields[4], fields[5], fields[6]}, "|")
			if string(body) != want {
				t.Fatalf("request trailer result = %q, want %q", body, want)
			}
		})
	}
	if got := received.Load(); got != 1 {
		t.Fatalf("server received %d requests, want only the valid trailer request", got)
	}
}

func TestW2SharedNetHTTPClientHeadChunkedResponseParity(t *testing.T) {
	var remotePorts []string
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodHead {
			http.Error(w, "expected HEAD", http.StatusMethodNotAllowed)
			return
		}
		_, port, err := net.SplitHostPort(r.RemoteAddr)
		if err != nil {
			http.Error(w, "invalid remote address", http.StatusInternalServerError)
			return
		}
		remotePorts = append(remotePorts, port)
		w.Header().Set("Transfer-Encoding", "chunked")
		w.WriteHeader(http.StatusOK)
	}))
	defer server.Close()

	client := &http.Client{}
	for i := 0; i < 2; i++ {
		response, err := client.Head(server.URL)
		if err != nil {
			t.Fatalf("HEAD request %d: %v", i+1, err)
		}
		body, readErr := io.ReadAll(response.Body)
		_ = response.Body.Close()
		if readErr != nil || response.StatusCode != http.StatusOK || len(body) != 0 {
			t.Fatalf("HEAD response %d = %d %q, %v", i+1, response.StatusCode, body, readErr)
		}
	}
	if len(remotePorts) != 2 || remotePorts[0] != remotePorts[1] {
		t.Fatalf("server remote ports = %v, want chunked HEAD responses to leave the connection reusable", remotePorts)
	}
}

func TestW2SharedNetHTTPClientInvalidHeadersParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_client_invalid_headers.tsv", 3, "|")
	if len(rows) != 9 {
		t.Fatalf("shared invalid-header cases = %d, want 9", len(rows))
	}
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		_, _ = io.WriteString(w, "header-ok")
	}))
	defer server.Close()

	dialCount := 0
	transport := &http.Transport{
		DisableKeepAlives: true,
		DialContext: func(ctx context.Context, network, address string) (net.Conn, error) {
			dialCount++
			return (&net.Dialer{}).DialContext(ctx, network, address)
		},
	}
	defer transport.CloseIdleConnections()
	client := &http.Client{Transport: transport}
	validCount := 0
	for _, fields := range rows {
		name := strings.NewReplacer("<NUL>", "\x00", "<LF>", "\n").Replace(fields[0])
		value := strings.NewReplacer("<NUL>", "\x00", "<LF>", "\n").Replace(fields[1])
		request, err := http.NewRequest(http.MethodGet, server.URL, nil)
		if err != nil {
			t.Fatalf("make request: %v", err)
		}
		request.Header[name] = []string{value}

		beforeDial := dialCount
		response, err := client.Do(request)
		wantValid := fields[2] == "true"
		if wantValid {
			if err != nil {
				t.Errorf("valid header %q=%q: %v", fields[0], fields[1], err)
				continue
			}
			body, readErr := io.ReadAll(response.Body)
			_ = response.Body.Close()
			if readErr != nil || response.StatusCode != http.StatusOK || string(body) != "header-ok" {
				t.Errorf("valid header response = %d %q, %v", response.StatusCode, body, readErr)
			}
			validCount++
			continue
		}
		if response != nil {
			_ = response.Body.Close()
		}
		if err == nil {
			t.Errorf("invalid header %q=%q unexpectedly succeeded", fields[0], fields[1])
		}
		if dialCount != beforeDial {
			t.Errorf("invalid header %q=%q dialed before rejection", fields[0], fields[1])
		}
	}
	if dialCount != validCount {
		t.Errorf("dial count = %d, want %d successful valid-header requests", dialCount, validCount)
	}
}

func TestW2SharedNetHTTPClientEmptyBodyReuseParity(t *testing.T) {
	const requests = 100
	remotePorts := make(chan string, requests)
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		_, port, err := net.SplitHostPort(r.RemoteAddr)
		if err != nil {
			http.Error(w, "invalid remote address", http.StatusInternalServerError)
			return
		}
		remotePorts <- port
	}))
	defer server.Close()

	client := server.Client()
	firstPort := ""
	for i := 0; i < requests; i++ {
		response, err := client.Get(server.URL)
		if err != nil {
			t.Fatalf("GET %d: %v", i+1, err)
		}
		body, readErr := io.ReadAll(response.Body)
		_ = response.Body.Close()
		if readErr != nil || response.StatusCode != http.StatusOK || len(body) != 0 {
			t.Fatalf("empty response %d = %d %q, %v", i+1, response.StatusCode, body, readErr)
		}
		port := <-remotePorts
		if i == 0 {
			firstPort = port
		} else if port != firstPort {
			t.Fatalf("request %d remote port = %s, first port = %s; empty response connection was not reused", i+1, port, firstPort)
		}
	}
}

func TestW2SharedNetHTTPClientEmptyMethodParity(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		_, _ = io.WriteString(w, r.Method)
	}))
	defer server.Close()

	request, err := http.NewRequest(http.MethodGet, server.URL, nil)
	if err != nil {
		t.Fatalf("make request: %v", err)
	}
	request.Method = ""
	response, err := server.Client().Do(request)
	if err != nil {
		t.Fatalf("Do with empty method: %v", err)
	}
	defer response.Body.Close()
	body, err := io.ReadAll(response.Body)
	if err != nil || response.StatusCode != http.StatusOK || string(body) != http.MethodGet {
		t.Fatalf("response = %d %q, %v; want 200 GET", response.StatusCode, body, err)
	}
}

func TestW2SharedNetHTTPClientMethodValidationParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_client_method.tsv", 3, "|")
	if len(rows) != 6 {
		t.Fatalf("shared HTTP method cases = %d, want 6", len(rows))
	}
	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			method := strings.NewReplacer(`\r`, "\r", `\n`, "\n").Replace(fields[1])
			_, err := http.NewRequest(method, "http://example.test/", nil)
			if fields[2] == "valid" {
				if err != nil {
					t.Fatalf("NewRequest(%q): %v", method, err)
				}
			} else if err == nil {
				t.Fatalf("NewRequest(%q) succeeded, want invalid-method error", method)
			}
		})
	}
}

func TestW2SharedNetHTTPClientAlphaPortParity(t *testing.T) {
	var requestCount atomic.Int32
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		requestCount.Add(1)
		_, _ = io.WriteString(w, "unexpected request")
	}))
	defer server.Close()

	var dialCount atomic.Int32
	transport := &http.Transport{
		DialContext: func(ctx context.Context, network, address string) (net.Conn, error) {
			dialCount.Add(1)
			return (&net.Dialer{}).DialContext(ctx, network, address)
		},
	}
	defer transport.CloseIdleConnections()
	client := &http.Client{Transport: transport}
	invalidURL := server.URL + "abc/bad-port"
	response, err := client.Get(invalidURL)
	if response != nil {
		_ = response.Body.Close()
	}
	if err == nil || !strings.Contains(err.Error(), "invalid port") {
		t.Fatalf("GET %q error = %v; want invalid port", invalidURL, err)
	}
	if dialCount.Load() != 0 || requestCount.Load() != 0 {
		t.Fatalf("invalid port reached dial/server: %d dials, %d requests", dialCount.Load(), requestCount.Load())
	}
}

func TestW2SharedNetHTTPClientNoHostParity(t *testing.T) {
	var dialCount atomic.Int32
	transport := &http.Transport{
		DialContext: func(ctx context.Context, network, address string) (net.Conn, error) {
			dialCount.Add(1)
			return (&net.Dialer{}).DialContext(ctx, network, address)
		},
	}
	defer transport.CloseIdleConnections()
	client := &http.Client{Transport: transport}
	request := &http.Request{
		Method: http.MethodGet,
		URL:    &url.URL{Scheme: "http"},
		Header: make(http.Header),
	}
	response, err := client.Do(request)
	if response != nil {
		_ = response.Body.Close()
	}
	if err == nil || !strings.Contains(err.Error(), "no Host in request URL") {
		t.Fatalf("request without host error = %v; want no Host in request URL", err)
	}
	if dialCount.Load() != 0 {
		t.Fatalf("request without host dialed %d times", dialCount.Load())
	}
}

func TestW2SharedNetHTTPClientResponseSequencesParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_client_response_sequences.tsv", 9, "|")
	responses := make(map[string]string, len(rows))
	fixtures := make(map[string][]string, len(rows))
	for _, fields := range rows {
		responses[fields[0]] = expandW2HTTPResponseSequence(fields[3])
		fixtures[fields[0]] = fields
	}
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		name := strings.TrimPrefix(r.URL.Path, "/")
		raw, ok := responses[name]
		if !ok {
			http.Error(w, "unknown response sequence fixture", http.StatusNotFound)
			return
		}
		fields := fixtures[name]
		body, err := io.ReadAll(r.Body)
		wantBody := ""
		if fields[2] != "-" {
			wantBody = fields[2]
		}
		if err != nil || r.Method != fields[1] || string(body) != wantBody {
			t.Errorf("request %s = %s %q, %v; want %s %q", name, r.Method, body, err, fields[1], wantBody)
		}
		conn, writer, err := w.(http.Hijacker).Hijack()
		if err != nil {
			t.Errorf("hijack response sequence peer: %v", err)
			return
		}
		defer conn.Close()
		if name == "exact-header-limit" {
			if _, err := writer.WriteString(raw[:len(raw)-2]); err != nil {
				t.Errorf("write split response header prefix: %v", err)
				return
			}
			if err := writer.Flush(); err != nil {
				t.Errorf("flush split response header prefix: %v", err)
				return
			}
			time.Sleep(5 * time.Millisecond)
			if _, err := writer.WriteString(raw[len(raw)-2:]); err != nil {
				t.Errorf("write split response header terminator: %v", err)
				return
			}
		} else if _, err := writer.WriteString(raw); err != nil {
			t.Errorf("write raw response sequence: %v", err)
			return
		}
		if err := writer.Flush(); err != nil {
			t.Errorf("flush raw response sequence: %v", err)
		}
	}))
	defer server.Close()

	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			client := server.Client()
			if fields[8] != "-" {
				limit, err := strconv.ParseInt(fields[8], 10, 64)
				if err != nil || limit <= 0 {
					t.Fatalf("invalid response header limit %q", fields[8])
				}
				transport := &http.Transport{MaxResponseHeaderBytes: limit}
				defer transport.CloseIdleConnections()
				client = &http.Client{Transport: transport}
			}
			requestBody := ""
			if fields[2] != "-" {
				requestBody = fields[2]
			}
			request, err := http.NewRequest(fields[1], server.URL+"/"+fields[0], strings.NewReader(requestBody))
			if err != nil {
				t.Fatalf("make request: %v", err)
			}
			if fields[2] == "-" {
				request.Body = nil
			}
			got1xx := 0
			if fields[0] == "deliver-ten-1xx" || fields[0] == "reject-first-1xx" {
				request = request.WithContext(httptrace.WithClientTrace(request.Context(), &httptrace.ClientTrace{
					Got1xxResponse: func(code int, header textproto.MIMEHeader) error {
						got1xx++
						if code != 123 || header.Get("X-Header") != strings.Repeat("a", 100) {
							return fmt.Errorf("Got1xxResponse = %d, %q", code, header.Get("X-Header"))
						}
						if fields[0] == "reject-first-1xx" {
							return errors.New("stop after first informational response")
						}
						return nil
					},
				}))
			}
			response, err := client.Do(request)
			if fields[0] == "reject-first-1xx" {
				if err == nil || response != nil || got1xx != 1 {
					t.Fatalf("Do = response %v, error %v, callbacks %d; want callback abort after one 1xx", response, err, got1xx)
				}
				return
			}
			if fields[4] == "error" {
				if err == nil || response != nil {
					t.Fatalf("Do = response %v, error %v; want no response and an error", response, err)
				}
				if fields[0] == "large-over-header-limit" &&
					!strings.Contains(err.Error(), "server response headers exceeded 524288 bytes") {
					t.Fatalf("large response-header error = %v; want configured 512 KiB limit", err)
				}
				return
			}
			if err != nil {
				t.Fatalf("Do: %v", err)
			}
			defer response.Body.Close()
			wantStatus, err := strconv.Atoi(fields[4])
			if err != nil {
				t.Fatalf("invalid status fixture %q: %v", fields[4], err)
			}
			if response.StatusCode != wantStatus {
				t.Fatalf("status = %d, want %d", response.StatusCode, wantStatus)
			}
			if fields[0] == "deliver-ten-1xx" && got1xx != 10 {
				t.Errorf("Got1xxResponse calls = %d, want 10", got1xx)
			}
			if fields[5] != "-" && response.Header.Get(fields[5]) != fields[6] {
				t.Errorf("final header %s = %q, want %q", fields[5], response.Header.Get(fields[5]), fields[6])
			}
			if fields[0] == "ignore-123" && response.Header.Get("Foo") != "" {
				t.Errorf("interim Foo header leaked into final response: %q", response.Header.Get("Foo"))
			}
			if wantStatus != http.StatusSwitchingProtocols {
				body, readErr := io.ReadAll(response.Body)
				wantBody := fields[7]
				if wantBody == "-" {
					wantBody = ""
				}
				if readErr != nil || string(body) != wantBody {
					t.Errorf("body = %q, %v; want %q", body, readErr, wantBody)
				}
			}
		})
	}
}

func expandW2HTTPResponseSequence(raw string) string {
	switch raw {
	case "@header-476":
		return "HTTP/1.1 204 No Content\r\nX-Pad: " + strings.Repeat("a", 476) + "\r\n\r\n"
	case "@header-477":
		return "HTTP/1.1 204 No Content\r\nX-Pad: " + strings.Repeat("a", 477) + "\r\n\r\n"
	case "@header-1048576":
		return "HTTP/1.1 204 No Content\r\nX-Pad: " + strings.Repeat("a", 1<<20) + "\r\n\r\n"
	case "@six-1xx":
		var response strings.Builder
		for range 6 {
			response.WriteString("HTTP/1.1 123 Interim\r\nX-Pad: ")
			response.WriteString(strings.Repeat("a", 80))
			response.WriteString("\r\n\r\n")
		}
		response.WriteString("HTTP/1.1 204 No Content\r\n\r\n")
		return response.String()
	case "@ten-1xx-large":
		var response strings.Builder
		for range 10 {
			response.WriteString("HTTP/1.1 123 Interim\r\nX-Header: ")
			response.WriteString(strings.Repeat("a", 100))
			response.WriteString("\r\n\r\n")
		}
		response.WriteString("HTTP/1.1 204 No Content\r\n\r\n")
		return response.String()
	default:
		return strings.NewReplacer("<CRLF>", "\r\n").Replace(raw)
	}
}

func TestW2SharedNetHTTPClientIDNAParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_idna.tsv", 3, "|")
	if len(rows) != 5 {
		t.Fatalf("shared IDNA cases = %d, want 5", len(rows))
	}
	var port string
	wantHosts := make(map[string]string, len(rows))
	for index, fields := range rows {
		wantHosts[fmt.Sprintf("/idna/%d", index)] = fields[1]
	}
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		wantHost, ok := wantHosts[r.URL.Path]
		if !ok {
			http.NotFound(w, r)
			return
		}
		wantHost = net.JoinHostPort(wantHost, port)
		if r.Host != wantHost {
			t.Errorf("request Host = %q, want IDNA host %q", r.Host, wantHost)
		}
		_, _ = io.WriteString(w, "idna-ok")
	}))
	defer server.Close()
	_, port, err := net.SplitHostPort(server.Listener.Addr().String())
	if err != nil {
		t.Fatalf("server listener address: %v", err)
	}
	for index, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			var dialCount atomic.Int32
			transport := &http.Transport{DialContext: func(ctx context.Context, network, address string) (net.Conn, error) {
				wantAddress := net.JoinHostPort(fields[2], port)
				if network != "tcp" || address != wantAddress {
					return nil, fmt.Errorf("DialContext = %s %q, want tcp %q", network, address, wantAddress)
				}
				dialCount.Add(1)
				return (&net.Dialer{}).DialContext(ctx, network, server.Listener.Addr().String())
			}}
			defer transport.CloseIdleConnections()
			client := &http.Client{Transport: transport}
			url := fmt.Sprintf("http://%s:%s/idna/%d", fields[0], port, index)
			request, err := http.NewRequest(http.MethodGet, url, nil)
			if err != nil {
				t.Fatalf("make Unicode-host request: %v", err)
			}
			var gotConn string
			request = request.WithContext(httptrace.WithClientTrace(request.Context(), &httptrace.ClientTrace{
				GetConn: func(hostPort string) { gotConn = hostPort },
			}))
			response, err := client.Do(request)
			if err != nil {
				t.Fatalf("Do: %v", err)
			}
			body, readErr := io.ReadAll(response.Body)
			_ = response.Body.Close()
			wantConn := net.JoinHostPort(fields[2], port)
			if readErr != nil || response.StatusCode != http.StatusOK || string(body) != "idna-ok" {
				t.Fatalf("response = %d %q, %v", response.StatusCode, body, readErr)
			}
			if gotConn != wantConn || dialCount.Load() != 1 {
				t.Errorf("GetConn = %q, dials = %d; want %q and one custom dial", gotConn, dialCount.Load(), wantConn)
			}
		})
	}

	const unicodeHost = "гофер.го"
	const asciiHost = "xn--c1ae0ajs.xn--c1aw"
	var serverPort string
	tlsServer := httptest.NewUnstartedServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Host != net.JoinHostPort(asciiHost, serverPort) {
			t.Errorf("TLS request Host = %q, want IDNA host %q", r.Host, net.JoinHostPort(asciiHost, serverPort))
		}
		if r.TLS == nil || r.TLS.ServerName != asciiHost {
			t.Errorf("TLS ServerName = %v, want %q", r.TLS, asciiHost)
		}
		_, _ = io.WriteString(w, "idna-tls-ok")
	}))
	tlsServer.StartTLS()
	defer tlsServer.Close()
	_, serverPort, err = net.SplitHostPort(tlsServer.Listener.Addr().String())
	if err != nil {
		t.Fatalf("TLS server listener address: %v", err)
	}
	transport := &http.Transport{
		TLSClientConfig: &tls.Config{InsecureSkipVerify: true}, // local fixture; handler checks the SNI name
		DialContext: func(ctx context.Context, network, address string) (net.Conn, error) {
			wantAddress := net.JoinHostPort(asciiHost, serverPort)
			if network != "tcp" || address != wantAddress {
				return nil, fmt.Errorf("TLS DialContext = %s %q, want tcp %q", network, address, wantAddress)
			}
			return (&net.Dialer{}).DialContext(ctx, network, tlsServer.Listener.Addr().String())
		},
	}
	defer transport.CloseIdleConnections()
	request, err := http.NewRequest(http.MethodGet, "https://"+unicodeHost+":"+serverPort+"/idna-tls", nil)
	if err != nil {
		t.Fatalf("make Unicode-host TLS request: %v", err)
	}
	var gotTLSConn string
	request = request.WithContext(httptrace.WithClientTrace(request.Context(), &httptrace.ClientTrace{
		GetConn: func(hostPort string) { gotTLSConn = hostPort },
	}))
	response, err := (&http.Client{Transport: transport}).Do(request)
	if err != nil {
		t.Fatalf("IDNA TLS request: %v", err)
	}
	body, readErr := io.ReadAll(response.Body)
	_ = response.Body.Close()
	if readErr != nil || response.StatusCode != http.StatusOK || string(body) != "idna-tls-ok" {
		t.Fatalf("IDNA TLS response = %d %q, %v", response.StatusCode, body, readErr)
	}
	if gotTLSConn != net.JoinHostPort(asciiHost, serverPort) {
		t.Errorf("TLS GetConn = %q, want %q", gotTLSConn, net.JoinHostPort(asciiHost, serverPort))
	}
}

func TestW2NetHTTPClientIDNAIgnoredCodepoints(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		_, _ = io.WriteString(w, "idna-ignored-ok")
	}))
	defer server.Close()
	_, port, err := net.SplitHostPort(server.Listener.Addr().String())
	if err != nil {
		t.Fatalf("server listener address: %v", err)
	}
	ignored := []rune{0x00AD, 0x034F, 0x200B, 0x2060, 0xFE00, 0xFE0F, 0xFEFF}
	for _, codepoint := range ignored {
		t.Run(fmt.Sprintf("U+%04X", codepoint), func(t *testing.T) {
			host := "soft" + string(codepoint) + "hyphen.example"
			var dialAddress string
			transport := &http.Transport{
				DisableKeepAlives: true,
				DialContext: func(ctx context.Context, network, address string) (net.Conn, error) {
					dialAddress = address
					return (&net.Dialer{}).DialContext(ctx, network, server.Listener.Addr().String())
				},
			}
			defer transport.CloseIdleConnections()
			request, err := http.NewRequest(http.MethodGet, "http://"+host+":"+port+"/", nil)
			if err != nil {
				t.Fatalf("make Unicode-host request: %v", err)
			}
			response, err := (&http.Client{Transport: transport}).Do(request)
			if err != nil {
				t.Fatalf("Do: %v", err)
			}
			body, readErr := io.ReadAll(response.Body)
			_ = response.Body.Close()
			if readErr != nil || response.StatusCode != http.StatusOK || string(body) != "idna-ignored-ok" {
				t.Fatalf("response = %d %q, %v", response.StatusCode, body, readErr)
			}
			wantAddress := net.JoinHostPort("softhyphen.example", port)
			if dialAddress != wantAddress {
				t.Fatalf("DialContext address = %q, want ignored-codepoint host %q", dialAddress, wantAddress)
			}
		})
	}
}

func TestW2NetHTTPClientIDNACanonicalNormalization(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		_, _ = io.WriteString(w, "idna-normalization-ok")
	}))
	defer server.Close()
	_, port, err := net.SplitHostPort(server.Listener.Addr().String())
	if err != nil {
		t.Fatalf("server listener address: %v", err)
	}
	dialAddressForHost := func(t *testing.T, host string) string {
		t.Helper()
		var dialAddress string
		transport := &http.Transport{
			DisableKeepAlives: true,
			DialContext: func(ctx context.Context, network, address string) (net.Conn, error) {
				dialAddress = address
				return (&net.Dialer{}).DialContext(ctx, network, server.Listener.Addr().String())
			},
		}
		defer transport.CloseIdleConnections()
		request, err := http.NewRequest(http.MethodGet, "http://"+host+":"+port+"/", nil)
		if err != nil {
			t.Fatalf("make Unicode-host request for %q: %v", host, err)
		}
		response, err := (&http.Client{Transport: transport}).Do(request)
		if err != nil {
			t.Fatalf("Do for %q: %v", host, err)
		}
		body, readErr := io.ReadAll(response.Body)
		_ = response.Body.Close()
		if readErr != nil || response.StatusCode != http.StatusOK || string(body) != "idna-normalization-ok" {
			t.Fatalf("response for %q = %d %q, %v", host, response.StatusCode, body, readErr)
		}
		return dialAddress
	}
	cases := []struct {
		name        string
		precomposed string
		decomposed  string
	}{
		{name: "Latin composition", precomposed: "bücher.example", decomposed: "bu\u0308cher.example"},
		{name: "canonical mark ordering", precomposed: "ḉ.example", decomposed: "c\u0301\u0327.example"},
		{name: "Hangul composition", precomposed: "각.example", decomposed: "\u1100\u1161\u11A8.example"},
	}
	for _, test := range cases {
		t.Run(test.name, func(t *testing.T) {
			want := dialAddressForHost(t, test.precomposed)
			got := dialAddressForHost(t, test.decomposed)
			if got != want {
				t.Fatalf("decomposed DialContext address = %q, precomposed address = %q", got, want)
			}
		})
	}
}

func TestW2NetHTTPClientIDNAUTS46CompatibilityMapping(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		_, _ = io.WriteString(w, "idna-mapping-ok")
	}))
	defer server.Close()
	_, port, err := net.SplitHostPort(server.Listener.Addr().String())
	if err != nil {
		t.Fatalf("server listener address: %v", err)
	}
	dialAddressForHost := func(host string) string {
		t.Helper()
		var dialAddress string
		transport := &http.Transport{
			DisableKeepAlives: true,
			DialContext: func(ctx context.Context, network, address string) (net.Conn, error) {
				dialAddress = address
				conn, err := (&net.Dialer{}).DialContext(ctx, network, server.Listener.Addr().String())
				return conn, err
			},
		}
		defer transport.CloseIdleConnections()
		request, err := http.NewRequest(http.MethodGet, "http://"+host+":"+port+"/", nil)
		if err != nil {
			t.Fatalf("make request for %q: %v", host, err)
		}
		response, err := (&http.Client{Transport: transport}).Do(request)
		if err != nil {
			t.Fatalf("Do for %q: %v", host, err)
		}
		body, readErr := io.ReadAll(response.Body)
		_ = response.Body.Close()
		if readErr != nil || response.StatusCode != http.StatusOK || string(body) != "idna-mapping-ok" {
			t.Fatalf("response for %q = %d %q, %v", host, response.StatusCode, body, readErr)
		}
		return dialAddress
	}
	compatibilityRunes := []rune{
		0x00AA, 0x00BA, 0x00B5, 0x2160, 0xFB01, 0x00B2, 0x00B3,
		0x00B9, 0x207F, 0xFB02, 0xFB03, 0x2163, 0x2121,
		0x0132, 0x0133, 0xFB00, 0xFB04, 0x2161, 0x2165, 0x2460,
	}
	for _, codepoint := range compatibilityRunes {
		input := string(codepoint)
		want := strings.ToLower(norm.NFKC.String(input))
		if got, wantAddress := dialAddressForHost(input+".example"), dialAddressForHost(want+".example"); got != wantAddress {
			t.Errorf("lookup host for U+%04X = %q, NFKC mapping %q = %q", codepoint, got, want, wantAddress)
		}
	}

	deviations := []struct {
		input  string
		alabel string
	}{
		{input: "ß", alabel: "xn--zca"},
		{input: "ς", alabel: "xn--3xa"},
	}
	for _, test := range deviations {
		if mapped := norm.NFKC.String(test.input); mapped != test.input {
			t.Fatalf("NFKC unexpectedly changed deviation %q to %q", test.input, mapped)
		}
		if got, want := dialAddressForHost(test.input+".example"), dialAddressForHost(test.alabel+".example"); got != want {
			t.Errorf("Go lookup deviation %q resolved to %q, want preserved A-label %q", test.input, got, want)
		}
	}
}

func TestW2NetHTTPClientIDNALookupErrorFallback(t *testing.T) {
	for _, host := range []string{
		"\u0378.example",
		"\u0380.example",
		"\u2FE0.example",
		"\uFDD0.example",
		"\uE000.example", "\uF8FF.example",
		"\U000F0000.example", "\U000FFFFD.example",
		"\U00100000.example", "\U0010FFFD.example",
	} {
		t.Run(host, func(t *testing.T) {
			server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
				_, _ = io.WriteString(w, "idna-fallback-ok")
			}))
			defer server.Close()
			_, port, err := net.SplitHostPort(server.Listener.Addr().String())
			if err != nil {
				t.Fatalf("server listener address: %v", err)
			}
			var dialAddress string
			transport := &http.Transport{
				DisableKeepAlives: true,
				DialContext: func(ctx context.Context, network, address string) (net.Conn, error) {
					dialAddress = address
					return (&net.Dialer{}).DialContext(ctx, network, server.Listener.Addr().String())
				},
			}
			defer transport.CloseIdleConnections()
			request, err := http.NewRequest(http.MethodGet, "http://"+host+":"+port+"/", nil)
			if err != nil {
				t.Fatalf("make request: %v", err)
			}
			response, err := (&http.Client{Transport: transport}).Do(request)
			if err != nil {
				t.Fatalf("Do with an IDNA lookup error: %v", err)
			}
			body, readErr := io.ReadAll(response.Body)
			_ = response.Body.Close()
			if readErr != nil || response.StatusCode != http.StatusOK || string(body) != "idna-fallback-ok" {
				t.Fatalf("response = %d %q, %v", response.StatusCode, body, readErr)
			}
			if want := net.JoinHostPort(host, port); dialAddress != want {
				t.Fatalf("DialContext address = %q, want raw host fallback %q", dialAddress, want)
			}
		})
	}
}

func TestW2SharedNetHTTPClientHostSanitizationParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_client_host_sanitization.tsv", 3, "|")
	if len(rows) != 2 {
		t.Fatalf("shared Host sanitization cases = %d, want 2", len(rows))
	}
	type hostObservation struct {
		host  string
		xEvil string
	}
	observations := make(chan hostObservation, len(rows))
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		observations <- hostObservation{host: r.Host, xEvil: r.Header.Get("X-Evil")}
		_, _ = io.WriteString(w, "host-sanitized")
	}))
	defer server.Close()

	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			host := strings.NewReplacer(`\\r`, "\r", `\\n`, "\n").Replace(fields[1])
			wantHost := fields[2]
			if wantHost == "@empty" {
				wantHost = ""
			}
			request, err := http.NewRequest(http.MethodGet, server.URL+"/host-sanitization", nil)
			if err != nil {
				t.Fatalf("make request: %v", err)
			}
			request.Host = host
			response, err := server.Client().Do(request)
			if err != nil {
				t.Fatalf("Go net/http sanitized Host request: %v", err)
			}
			body, readErr := io.ReadAll(response.Body)
			_ = response.Body.Close()
			if readErr != nil || response.StatusCode != http.StatusOK || string(body) != "host-sanitized" {
				t.Fatalf("sanitized Host response = %d %q, %v", response.StatusCode, body, readErr)
			}
			got := <-observations
			if got.host != wantHost {
				t.Errorf("server observed Host = %q, want %q", got.host, wantHost)
			}
			if got.xEvil != "" {
				t.Errorf("sanitized request carried injected X-Evil header %q", got.xEvil)
			}
		})
	}
}

func TestW2SharedNetHTTPClientGzipParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_client_gzip.tsv", 10, "|")
	if len(rows) != 16 {
		t.Fatalf("shared gzip cases = %d, want 16", len(rows))
	}
	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			wireBody, decodedBody := netHTTPGzipParityBody(t, fields[5])
			wantStatus := http.StatusOK
			if fields[3] != "@none" {
				wantStatus = http.StatusPartialContent
			}
			server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
				if r.Method != fields[1] {
					t.Errorf("request method = %q, want %q", r.Method, fields[1])
				}
				if got, want := r.Header.Values("Accept-Encoding"), gzipParityHeaderValues(fields[7]); !slices.Equal(got, want) {
					t.Errorf("Accept-Encoding values = %#v, want %#v", got, want)
				}
				if got := r.Header.Get("Range"); got != optionalParityValue(fields[3]) {
					t.Errorf("Range = %q, want %q", got, optionalParityValue(fields[3]))
				}
				if fields[4] != "@none" {
					w.Header().Set("Content-Encoding", fields[4])
				}
				w.Header().Set("Content-Type", "text/plain")
				if fields[6] == "length" {
					w.Header().Set("Content-Length", strconv.Itoa(len(wireBody)))
				}
				w.WriteHeader(wantStatus)
				if fields[1] == http.MethodHead {
					return
				}
				if fields[6] == "chunked" {
					w.(http.Flusher).Flush()
				}
				_, _ = w.Write(wireBody)
			}))
			defer server.Close()

			request, err := http.NewRequest(fields[1], server.URL+"/gzip/"+fields[0], nil)
			if err != nil {
				t.Fatalf("create gzip request: %v", err)
			}
			switch fields[2] {
			case "@none":
			case "@empty":
				request.Header["Accept-Encoding"] = []string{""}
			case "@empty+br":
				request.Header["Accept-Encoding"] = []string{"", "br"}
			default:
				request.Header.Set("Accept-Encoding", fields[2])
			}
			if fields[3] != "@none" {
				request.Header.Set("Range", fields[3])
			}
			wantOriginalAcceptEncoding := []string(nil)
			switch fields[2] {
			case "@empty":
				wantOriginalAcceptEncoding = []string{""}
			case "@empty+br":
				wantOriginalAcceptEncoding = []string{"", "br"}
			case "@none":
			default:
				wantOriginalAcceptEncoding = []string{fields[2]}
			}

			response, err := server.Client().Do(request)
			if err != nil {
				t.Fatalf("send gzip request: %v", err)
			}
			body, readErr := io.ReadAll(response.Body)
			_ = response.Body.Close()
			wantDecode := fields[9] == "yes"
			if fields[8] == "error" {
				if readErr == nil {
					t.Fatal("reading malformed gzip body succeeded")
				}
			} else {
				if readErr != nil {
					t.Fatalf("read response body: %v", readErr)
				}
				wantBody := decodedBody
				if fields[8] == "compressed" {
					wantBody = wireBody
				}
				if fields[8] == "empty" {
					wantBody = nil
				}
				if !bytes.Equal(body, wantBody) {
					t.Fatalf("response body = %x, want %x (%s)", body, wantBody, fields[8])
				}
			}
			if response.StatusCode != wantStatus {
				t.Errorf("status = %d, want %d", response.StatusCode, wantStatus)
			}
			if response.Uncompressed != wantDecode {
				t.Errorf("Uncompressed = %t, want %t", response.Uncompressed, wantDecode)
			}
			wantContentEncoding := optionalParityValue(fields[4])
			wantContentLength := ""
			if fields[6] == "length" {
				wantContentLength = strconv.Itoa(len(wireBody))
			}
			if wantDecode {
				wantContentEncoding = ""
				wantContentLength = ""
				if response.ContentLength != -1 {
					t.Errorf("decoded ContentLength = %d, want -1", response.ContentLength)
				}
			} else if fields[6] == "length" && response.ContentLength != int64(len(wireBody)) {
				t.Errorf("ContentLength = %d, want %d", response.ContentLength, len(wireBody))
			}
			if got := response.Header.Get("Content-Encoding"); got != wantContentEncoding {
				t.Errorf("Content-Encoding = %q, want %q", got, wantContentEncoding)
			}
			if got := response.Header.Get("Content-Length"); got != wantContentLength {
				t.Errorf("Content-Length header = %q, want %q", got, wantContentLength)
			}
			if got := response.Header.Get("Content-Type"); got != "text/plain" {
				t.Errorf("Content-Type = %q, want text/plain", got)
			}
			if got := request.Header.Values("Accept-Encoding"); !slices.Equal(got, wantOriginalAcceptEncoding) {
				t.Errorf("request Accept-Encoding was mutated to %#v, want %#v", got, wantOriginalAcceptEncoding)
			}
		})
	}

	for _, framing := range []string{"length", "chunked"} {
		t.Run("gzip-connection-reuse-"+framing, func(t *testing.T) {
			wireBody, wantBody := netHTTPGzipParityBody(t, "gzip")
			var remoteAddresses []string
			server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
				if got := r.Header.Get("Accept-Encoding"); got != "gzip" {
					t.Errorf("Accept-Encoding = %q, want gzip", got)
				}
				remoteAddresses = append(remoteAddresses, r.RemoteAddr)
				w.Header().Set("Content-Encoding", "gzip")
				w.Header().Set("Content-Type", "text/plain")
				if framing == "length" {
					w.Header().Set("Content-Length", strconv.Itoa(len(wireBody)))
				}
				w.WriteHeader(http.StatusOK)
				if framing == "chunked" {
					w.(http.Flusher).Flush()
				}
				_, _ = w.Write(wireBody)
			}))
			defer server.Close()
			transport := &http.Transport{}
			defer transport.CloseIdleConnections()
			client := &http.Client{Transport: transport}
			for range 2 {
				response, err := client.Get(server.URL)
				if err != nil {
					t.Fatalf("request %d: %v", len(remoteAddresses)+1, err)
				}
				body, readErr := io.ReadAll(response.Body)
				_ = response.Body.Close()
				if readErr != nil || !bytes.Equal(body, wantBody) || !response.Uncompressed {
					t.Fatalf("response = %q, %v, Uncompressed=%t", body, readErr, response.Uncompressed)
				}
			}
			if len(remoteAddresses) != 2 || remoteAddresses[0] != remoteAddresses[1] {
				t.Errorf("gzip responses used connections %v, want one reused connection", remoteAddresses)
			}
		})
	}
}

func netHTTPGzipParityBody(t *testing.T, kind string) ([]byte, []byte) {
	t.Helper()
	compress := func(input []byte) []byte {
		t.Helper()
		var output bytes.Buffer
		writer := gzip.NewWriter(&output)
		if _, err := writer.Write(input); err != nil {
			t.Fatalf("write gzip fixture: %v", err)
		}
		if err := writer.Close(); err != nil {
			t.Fatalf("finish gzip fixture: %v", err)
		}
		return output.Bytes()
	}
	plain := []byte("gzip parity payload 0123456789")
	switch kind {
	case "plain":
		return plain, plain
	case "gzip":
		return compress(plain), plain
	case "members":
		first, second := []byte("first-member-"), []byte("second-member")
		return append(compress(first), compress(second)...), append(first, second...)
	case "nested":
		inner := compress(plain)
		return compress(inner), inner
	case "short":
		return []byte{0x1f, 0x8b}, nil
	case "bad-crc":
		bad := compress(plain)
		bad[len(bad)-8] ^= 0xff
		return bad, nil
	default:
		t.Fatalf("unknown gzip fixture payload kind %q", kind)
		return nil, nil
	}
}

func optionalParityValue(value string) string {
	if value == "@none" {
		return ""
	}
	return value
}

func gzipParityHeaderValues(value string) []string {
	if value == "@none" {
		return nil
	}
	values := strings.Split(value, ";")
	for index, headerValue := range values {
		if headerValue == "@empty" {
			values[index] = ""
		}
	}
	return values
}

func TestW2SharedNetHTTPClientTLSParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_client_tls.tsv", 5, "|")
	if len(rows) != 6 {
		t.Fatalf("shared client TLS cases = %d, want 6", len(rows))
	}
	server := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path == "/tls-server-name-override" && (r.TLS == nil || r.TLS.ServerName != "example.com") {
			t.Errorf("TLS ServerName = %v, want example.com for override case", r.TLS)
		}
		_, _ = io.WriteString(w, "tls-ok")
	}))
	defer server.Close()
	plainServer := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		_, _ = io.WriteString(w, "plain-http")
	}))
	defer plainServer.Close()

	serverClient := server.Client()
	serverTransport, ok := serverClient.Transport.(*http.Transport)
	if !ok {
		t.Fatalf("httptest client transport has type %T, want *http.Transport", serverClient.Transport)
	}
	untrustedTransport := serverTransport.Clone()
	untrustedTransport.TLSClientConfig = serverTransport.TLSClientConfig.Clone()
	untrustedTransport.TLSClientConfig.RootCAs = nil
	defer untrustedTransport.CloseIdleConnections()

	wrongHostTransport := serverTransport.Clone()
	wrongHostTransport.DialContext = func(ctx context.Context, network, _ string) (net.Conn, error) {
		return (&net.Dialer{}).DialContext(ctx, network, server.Listener.Addr().String())
	}
	defer wrongHostTransport.CloseIdleConnections()

	for _, fields := range rows {
		fields := fields
		t.Run(fields[0], func(t *testing.T) {
			parsed, err := url.Parse(server.URL)
			if err != nil {
				t.Fatalf("parse test server URL: %v", err)
			}
			if fields[0] == "https-to-http" {
				parsed, err = url.Parse(plainServer.URL)
				if err != nil {
					t.Fatalf("parse plain test server URL: %v", err)
				}
				parsed.Scheme = "https"
			}
			if fields[1] != "127.0.0.1" {
				parsed.Host = net.JoinHostPort(fields[1], parsed.Port())
			}
			parsed.Path = "/tls"
			if strings.HasPrefix(fields[0], "server-name-override") {
				parsed.Path = "/tls-server-name-override"
			}
			client := &http.Client{Timeout: 3 * time.Second}
			switch fields[2] {
			case "test-ca":
				client.Transport = serverTransport
			case "system":
				client.Transport = untrustedTransport
			default:
				t.Fatalf("unknown TLS trust mode %q", fields[2])
			}
			if fields[0] == "trusted-wrong-host" {
				client.Transport = wrongHostTransport
			}
			if fields[4] != "-" {
				serverNameOverrideTransport := serverTransport.Clone()
				serverNameOverrideTransport.TLSClientConfig = serverTransport.TLSClientConfig.Clone()
				serverNameOverrideTransport.TLSClientConfig.ServerName = fields[4]
				serverNameOverrideTransport.DialContext = func(ctx context.Context, network, _ string) (net.Conn, error) {
					return (&net.Dialer{}).DialContext(ctx, network, server.Listener.Addr().String())
				}
				defer serverNameOverrideTransport.CloseIdleConnections()
				client.Transport = serverNameOverrideTransport
			}

			response, requestErr := client.Get(parsed.String())
			if fields[3] == "success" {
				if requestErr != nil {
					t.Fatalf("trusted TLS request: %v", requestErr)
				}
				defer response.Body.Close()
				body, readErr := io.ReadAll(response.Body)
				if readErr != nil || response.StatusCode != http.StatusOK || string(body) != "tls-ok" {
					t.Fatalf("trusted TLS response = status %d body %q error %v, want 200 tls-ok", response.StatusCode, body, readErr)
				}
				return
			}

			if requestErr == nil {
				if response != nil {
					_ = response.Body.Close()
				}
				t.Fatal("TLS request unexpectedly succeeded")
			}
			switch fields[3] {
			case "tls-error":
				switch fields[0] {
				case "untrusted-ip":
					var unknownAuthority x509.UnknownAuthorityError
					if !errors.As(requestErr, &unknownAuthority) {
						t.Fatalf("untrusted TLS error = %v, want an unknown-authority error", requestErr)
					}
				case "trusted-wrong-host", "server-name-override-mismatch":
					var hostname x509.HostnameError
					if !errors.As(requestErr, &hostname) {
						t.Fatalf("wrong-host TLS error = %v, want a hostname-verification error", requestErr)
					}
				default:
					t.Fatalf("unexpected TLS-error fixture %q", fields[0])
				}
			case "protocol-error":
				if fields[0] != "https-to-http" || !strings.Contains(requestErr.Error(), "HTTP response to HTTPS client") {
					t.Fatalf("unexpected protocol-error fixture %q", fields[0])
				}
			default:
				t.Fatalf("unknown TLS expectation %q", fields[3])
			}
		})
	}
}

func TestW2SharedNetHTTPClientHTTPProxyParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_client_proxy.tsv", 7, "|")
	if len(rows) != 3 {
		t.Fatalf("shared HTTP proxy cases = %d, want 3", len(rows))
	}
	var requestIndex atomic.Int64
	proxyHandler := func(secure bool) http.HandlerFunc {
		return func(w http.ResponseWriter, r *http.Request) {
			index := int(requestIndex.Add(1) - 1)
			if index >= len(rows) {
				t.Errorf("unexpected proxy request %s %s", r.Method, r.RequestURI)
				return
			}
			fields := rows[index]
			body, err := io.ReadAll(r.Body)
			if err != nil {
				t.Errorf("read proxy request body: %v", err)
			}
			wantBody := optionalParityValue(fields[4])
			wantProxyAuth := optionalParityValue(fields[5])
			if (fields[1] == "https") != secure || r.Method != fields[2] || r.RequestURI != fields[3] || r.Host != mustURLHost(t, fields[3]) ||
				string(body) != wantBody || r.Header.Get("Proxy-Authorization") != wantProxyAuth {
				t.Errorf("proxy request = TLS=%t %s %s Host=%q Proxy-Authorization=%q body=%q; want TLS=%t %s %s Host=%q Proxy-Authorization=%q body=%q",
					secure, r.Method, r.RequestURI, r.Host, r.Header.Get("Proxy-Authorization"), body,
					fields[1] == "https", fields[2], fields[3], mustURLHost(t, fields[3]), wantProxyAuth, wantBody)
			}
			_, _ = io.WriteString(w, fields[6])
		}
	}
	proxy := httptest.NewServer(proxyHandler(false))
	defer proxy.Close()
	tlsProxy := httptest.NewTLSServer(proxyHandler(true))
	defer tlsProxy.Close()
	for _, fields := range rows {
		fields := fields
		t.Run(fields[0], func(t *testing.T) {
			proxyURL := proxy.URL
			if fields[1] == "https" {
				proxyURL = tlsProxy.URL
			}
			parsedProxy, err := url.Parse(proxyURL)
			if err != nil {
				t.Fatalf("parse proxy URL: %v", err)
			}
			transport := &http.Transport{Proxy: http.ProxyURL(parsedProxy)}
			if fields[1] == "https" {
				trustedTransport, ok := tlsProxy.Client().Transport.(*http.Transport)
				if !ok {
					t.Fatalf("TLS proxy client transport has type %T, want *http.Transport", tlsProxy.Client().Transport)
				}
				transport = trustedTransport.Clone()
				transport.Proxy = http.ProxyURL(parsedProxy)
			}
			defer transport.CloseIdleConnections()
			client := &http.Client{Transport: transport, Timeout: 3 * time.Second}
			requestBody := optionalParityValue(fields[4])
			request, err := http.NewRequest(fields[2], fields[3], strings.NewReader(requestBody))
			if err != nil {
				t.Fatalf("make proxy request: %v", err)
			}
			if fields[5] != "@none" {
				request.Header.Set("Proxy-Authorization", fields[5])
			}
			response, err := client.Do(request)
			if err != nil {
				t.Fatalf("Go net/http proxy request: %v", err)
			}
			defer response.Body.Close()
			body, readErr := io.ReadAll(response.Body)
			if readErr != nil || response.StatusCode != http.StatusOK || string(body) != fields[6] {
				t.Fatalf("proxy response = status %d body %q error %v, want 200 %q", response.StatusCode, body, readErr, fields[6])
			}
		})
	}
	if got := requestIndex.Load(); got != int64(len(rows)) {
		t.Errorf("proxy requests = %d, want %d", got, len(rows))
	}
}

func TestW2SharedNetHTTPClientSOCKS5ProxyParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_client_socks5.tsv", 11, "|")
	proxyURL, stopProxy := startW2SOCKS5Proxy(t)
	defer stopProxy()

	for _, fields := range rows {
		fields := fields
		t.Run(fields[0], func(t *testing.T) {
			handler := http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
				if r.Method != fields[3] || r.URL.Path != fields[4] {
					t.Errorf("target request = %s %s, want %s %s", r.Method, r.URL.Path, fields[3], fields[4])
				}
				w.Header().Set(fields[6], fields[7])
				w.WriteHeader(mustAtoi(t, fields[5]))
			})
			var target *httptest.Server
			if fields[1] == "https" {
				target = httptest.NewTLSServer(handler)
			} else {
				target = httptest.NewServer(handler)
			}
			defer target.Close()

			proxyAuthority := strings.TrimPrefix(proxyURL, "socks5://")
			if fields[9] != "-" {
				proxyAuthority = fields[9] + ":" + fields[10] + "@" + proxyAuthority
			}
			caseProxyURL := fields[8] + "://" + proxyAuthority
			parsedProxy, err := url.Parse(caseProxyURL)
			if err != nil {
				t.Fatalf("parse SOCKS5 proxy URL: %v", err)
			}
			transport := &http.Transport{Proxy: http.ProxyURL(parsedProxy)}
			if fields[1] == "https" {
				trusted, ok := target.Client().Transport.(*http.Transport)
				if !ok {
					t.Fatalf("TLS target transport has type %T, want *http.Transport", target.Client().Transport)
				}
				transport = trusted.Clone()
				transport.Proxy = http.ProxyURL(parsedProxy)
			}
			defer transport.CloseIdleConnections()
			client := &http.Client{Transport: transport, Timeout: 3 * time.Second}
			targetURL := strings.Replace(target.URL, "127.0.0.1", fields[2], 1) + fields[4]
			request, err := http.NewRequest(fields[3], targetURL, nil)
			if err != nil {
				t.Fatalf("make SOCKS5 request: %v", err)
			}
			response, err := client.Do(request)
			if err != nil {
				t.Fatalf("Go net/http SOCKS5 request: %v", err)
			}
			defer response.Body.Close()
			if response.StatusCode != mustAtoi(t, fields[5]) || response.Header.Get(fields[6]) != fields[7] {
				t.Errorf("SOCKS5 response = %d %q, want %s %q", response.StatusCode, response.Header.Get(fields[6]), fields[5], fields[7])
			}
		})
	}
	t.Run("client-timeout", func(t *testing.T) {
		server := httptest.NewServer(http.HandlerFunc(func(_ http.ResponseWriter, request *http.Request) {
			<-request.Context().Done()
		}))
		defer server.Close()

		parsedProxy, err := url.Parse(proxyURL)
		if err != nil {
			t.Fatalf("parse SOCKS5 proxy URL: %v", err)
		}
		transport := &http.Transport{Proxy: http.ProxyURL(parsedProxy)}
		defer transport.CloseIdleConnections()
		client := &http.Client{Transport: transport, Timeout: 500 * time.Millisecond}
		response, requestErr := client.Get(server.URL + "/socks5/client-timeout")
		if response != nil {
			_ = response.Body.Close()
		}
		requireNetHTTPTimeout(t, requestErr)
	})
}

func TestW2SharedNetHTTPProxyFromEnvironmentParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_proxy_from_environment.tsv", 11, "|")
	for _, fields := range rows {
		fields := fields
		t.Run(fields[0], func(t *testing.T) {
			env := make([]string, 0, len(os.Environ())+9)
			for _, item := range os.Environ() {
				key, _, ok := strings.Cut(item, "=")
				if !ok {
					continue
				}
				switch strings.ToUpper(key) {
				case "HTTP_PROXY", "HTTPS_PROXY", "NO_PROXY", "REQUEST_METHOD", "GOTRO_W2_PROXY_REFERENCE", "GOTRO_W2_PROXY_URL":
					continue
				}
				env = append(env, item)
			}
			setEnv := func(key, value string) {
				if value != "-" {
					env = append(env, key+"="+value)
				}
			}
			for _, pair := range [][2]string{
				{"HTTP_PROXY", fields[2]}, {"http_proxy", fields[3]},
				{"HTTPS_PROXY", fields[4]}, {"https_proxy", fields[5]},
				{"NO_PROXY", fields[6]}, {"no_proxy", fields[7]},
				{"REQUEST_METHOD", fields[8]},
				{"GOTRO_W2_PROXY_REFERENCE", "1"}, {"GOTRO_W2_PROXY_URL", fields[1]},
			} {
				setEnv(pair[0], pair[1])
			}
			command := exec.Command(os.Args[0], "-test.run=^TestW2ProxyFromEnvironmentReferenceChild$")
			command.Env = env
			output, err := command.CombinedOutput()
			if err != nil {
				t.Fatalf("net/http ProxyFromEnvironment reference failed: %v\n%s", err, output)
			}
			const prefix = "GOTRO_PROXY_RESULT="
			got := ""
			for _, line := range strings.Split(string(output), "\n") {
				if strings.HasPrefix(line, prefix) {
					got = strings.TrimPrefix(line, prefix)
				}
			}
			if got == "" {
				t.Fatalf("net/http ProxyFromEnvironment emitted no result:\n%s", output)
			}
			want := fields[9]
			if fields[10] == "error" {
				want = "<error>"
			}
			if got != want {
				t.Fatalf("net/http ProxyFromEnvironment(%q) = %q, want %q", fields[1], got, want)
			}
		})
	}
}

func TestW2ProxyFromEnvironmentReferenceChild(t *testing.T) {
	if os.Getenv("GOTRO_W2_PROXY_REFERENCE") != "1" {
		return
	}
	request, err := http.NewRequest(http.MethodGet, os.Getenv("GOTRO_W2_PROXY_URL"), nil)
	if err != nil {
		t.Fatalf("make net/http proxy reference request: %v", err)
	}
	proxy, err := http.ProxyFromEnvironment(request)
	if err != nil {
		fmt.Println("GOTRO_PROXY_RESULT=<error>")
		return
	}
	if proxy == nil {
		fmt.Println("GOTRO_PROXY_RESULT=<nil>")
		return
	}
	fmt.Printf("GOTRO_PROXY_RESULT=%s\n", proxy.String())
}

func TestW2SharedNetHTTPClientHTTPProxyURLCredentialsParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_client_proxy_url_credentials.tsv", 8, "|")
	if len(rows) != 2 {
		t.Fatalf("shared proxy URL credential cases = %d, want 2", len(rows))
	}
	var targetRequests atomic.Int64
	target := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		fields := rows[1]
		if r.Method != fields[3] || r.URL.Path != fields[4] || r.Header.Get("Proxy-Authorization") != "" {
			t.Errorf("tunneled request = %s %s Proxy-Authorization=%q; want %s %s and no proxy auth",
				r.Method, r.URL, r.Header.Get("Proxy-Authorization"), fields[3], fields[4])
		}
		targetRequests.Add(1)
		_, _ = io.WriteString(w, fields[7])
	}))
	defer target.Close()
	targetURL, err := url.Parse(target.URL)
	if err != nil {
		t.Fatalf("parse TLS target URL: %v", err)
	}
	var proxyRequestIndex atomic.Int64
	proxy := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		index := int(proxyRequestIndex.Add(1) - 1)
		if index >= len(rows) {
			t.Errorf("unexpected proxy request %s %s", r.Method, r.RequestURI)
			return
		}
		fields := rows[index]
		if r.Header.Get("Proxy-Authorization") != fields[5] {
			t.Errorf("proxy authorization = %q, want URL credentials %q", r.Header.Get("Proxy-Authorization"), fields[5])
		}
		if fields[0] == "http" {
			wantURL := "http://origin.test" + fields[4]
			if r.Method != fields[3] || r.URL.String() != wantURL || r.Host != "origin.test" {
				t.Errorf("HTTP proxy request = %s %q Host=%q, want %s %q Host=origin.test",
					r.Method, r.URL, r.Host, fields[3], wantURL)
			}
			_, _ = io.WriteString(w, fields[7])
			return
		}
		if fields[0] != "https" || r.Method != http.MethodConnect || r.RequestURI != targetURL.Host || r.Host != targetURL.Host {
			t.Errorf("HTTPS proxy request = %s %q Host=%q, want CONNECT %q", r.Method, r.RequestURI, r.Host, targetURL.Host)
			return
		}
		hijacker, ok := w.(http.Hijacker)
		if !ok {
			t.Error("proxy response writer does not support hijacking")
			return
		}
		clientConn, buffered, err := hijacker.Hijack()
		if err != nil {
			t.Errorf("hijack credential CONNECT: %v", err)
			return
		}
		defer clientConn.Close()
		targetConn, err := net.Dial("tcp", target.Listener.Addr().String())
		if err != nil {
			t.Errorf("dial TLS target: %v", err)
			return
		}
		defer targetConn.Close()
		if _, err := io.WriteString(clientConn, "HTTP/1.1 200 Connection Established\r\n\r\n"); err != nil {
			t.Errorf("write CONNECT success: %v", err)
			return
		}
		go func() { _, _ = io.Copy(targetConn, buffered) }()
		_, _ = io.Copy(clientConn, targetConn)
	}))
	defer proxy.Close()
	for _, fields := range rows {
		fields := fields
		t.Run(fields[0], func(t *testing.T) {
			username, err := url.PathUnescape(fields[1])
			if err != nil {
				t.Fatalf("decode proxy username: %v", err)
			}
			password, err := url.PathUnescape(fields[2])
			if err != nil {
				t.Fatalf("decode proxy password: %v", err)
			}
			proxyURL, err := url.Parse(proxy.URL)
			if err != nil {
				t.Fatalf("parse proxy URL: %v", err)
			}
			proxyURL.User = url.UserPassword(username, password)
			transport := &http.Transport{Proxy: http.ProxyURL(proxyURL)}
			requestURL := "http://origin.test" + fields[4]
			if fields[0] == "https" {
				targetTransport, ok := target.Client().Transport.(*http.Transport)
				if !ok {
					t.Fatalf("TLS target transport has type %T, want *http.Transport", target.Client().Transport)
				}
				transport = targetTransport.Clone()
				transport.Proxy = http.ProxyURL(proxyURL)
				transport.ProxyConnectHeader = http.Header{"Proxy-Authorization": {fields[6]}}
				requestURL = target.URL + fields[4]
			} else {
				transport.Proxy = http.ProxyURL(proxyURL)
			}
			defer transport.CloseIdleConnections()
			request, err := http.NewRequest(fields[3], requestURL, nil)
			if err != nil {
				t.Fatalf("create proxied request: %v", err)
			}
			if fields[0] == "http" && fields[6] != "@none" {
				request.Header.Set("Proxy-Authorization", fields[6])
			}
			response, requestErr := (&http.Client{Transport: transport, Timeout: 3 * time.Second}).Do(request)
			if requestErr != nil {
				t.Fatalf("request through credentialed proxy: %v", requestErr)
			}
			defer response.Body.Close()
			body, readErr := io.ReadAll(response.Body)
			if readErr != nil || response.StatusCode != http.StatusOK || string(body) != fields[7] {
				t.Fatalf("proxy response = status %d body %q error %v, want 200 %q", response.StatusCode, body, readErr, fields[7])
			}
		})
	}
	if got := proxyRequestIndex.Load(); got != int64(len(rows)) {
		t.Errorf("proxy requests = %d, want %d", got, len(rows))
	}
	if got := targetRequests.Load(); got != 1 {
		t.Errorf("tunneled origin requests = %d, want 1", got)
	}
}

func TestW2SharedNetHTTPClientURLUserinfoAuthorizationParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_client_url_userinfo_authorization.tsv", 13, "|")
	if len(rows) != 9 {
		t.Fatalf("shared URL userinfo authorization cases = %d, want 9", len(rows))
	}
	var httpServer *httptest.Server
	var httpPort string
	var httpRequests atomic.Int64
	httpServer = httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		var fields []string
		final := false
		for _, row := range rows {
			if row[1] != "http" {
				continue
			}
			if r.URL.Path == row[4] {
				fields = row
				break
			}
			if row[11] != "@none" && r.URL.Path == row[11] {
				fields = row
				final = true
				break
			}
		}
		if fields == nil {
			http.Error(w, "unexpected URL userinfo path", http.StatusNotFound)
			return
		}
		wantHost := "auth.test"
		wantAuthorization := fields[5]
		if final {
			wantAuthorization = fields[12]
			if fields[8] != "same" {
				wantHost = fields[8]
			}
		} else if fields[6] != "@none" && fields[6] != "@empty" {
			wantAuthorization = fields[6]
		}
		if wantAuthorization == "@none" {
			wantAuthorization = ""
		}
		wantPath := fields[4]
		if final {
			wantPath = fields[11]
		}
		if r.Method != http.MethodGet || r.RequestURI != wantPath || r.Host != wantHost+":"+httpPort ||
			r.Header.Get("Authorization") != wantAuthorization {
			t.Errorf("%s request = %s RequestURI=%q Host=%q Authorization=%q, want GET %q Host=%s:%s Authorization=%q",
				fields[0], r.URL.Path, r.RequestURI, r.Host, r.Header.Get("Authorization"), wantPath, wantHost,
				httpPort, wantAuthorization)
		}
		httpRequests.Add(1)
		if !final && fields[8] != "@none" {
			redirectHost := fields[8]
			if redirectHost == "same" {
				redirectHost = "auth.test"
			}
			userinfo := ""
			if fields[9] != "@none" {
				userinfo = fields[9] + ":" + fields[10] + "@"
			}
			location := fmt.Sprintf("http://%s%s:%s%s", userinfo, redirectHost, httpPort, fields[11])
			w.Header().Set("Location", location)
			w.WriteHeader(http.StatusFound)
			_, _ = io.WriteString(w, "redirecting")
			return
		}
		_, _ = io.WriteString(w, fields[7])
	}))
	defer httpServer.Close()
	_, httpPort, err := net.SplitHostPort(httpServer.Listener.Addr().String())
	if err != nil {
		t.Fatalf("split HTTP test server address: %v", err)
	}
	httpTransport := &http.Transport{DialContext: func(ctx context.Context, network, _ string) (net.Conn, error) {
		return (&net.Dialer{}).DialContext(ctx, network, httpServer.Listener.Addr().String())
	}}
	defer httpTransport.CloseIdleConnections()
	httpClient := &http.Client{Transport: httpTransport, Timeout: 3 * time.Second}
	var httpsServer *httptest.Server
	var httpsRequests atomic.Int64
	httpsServer = httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		fields := rows[len(rows)-1]
		if r.Method != http.MethodGet || r.URL.Path != fields[4] || r.RequestURI != fields[4] ||
			r.Host != httpsServer.Listener.Addr().String() ||
			r.Header.Get("Authorization") != fields[5] || r.Header.Get("Proxy-Authorization") != "" {
			t.Errorf("HTTPS URL userinfo request = %s %s Host=%q Authorization=%q Proxy-Authorization=%q",
				r.Method, r.URL.Path, r.Host, r.Header.Get("Authorization"), r.Header.Get("Proxy-Authorization"))
		}
		httpsRequests.Add(1)
		_, _ = io.WriteString(w, fields[7])
	}))
	defer httpsServer.Close()
	httpsHost := httpsServer.Listener.Addr().String()
	for _, fields := range rows {
		if fields[1] == "https" {
			requestURL := fmt.Sprintf("https://%s:%s@%s%s", fields[2], fields[3], httpsHost, fields[4])
			response, err := httpsServer.Client().Get(requestURL)
			if err != nil {
				t.Fatalf("Go net/http HTTPS URL userinfo request: %v", err)
			}
			body, readErr := io.ReadAll(response.Body)
			response.Body.Close()
			if readErr != nil || response.StatusCode != http.StatusOK || string(body) != fields[7] {
				t.Fatalf("HTTPS URL userinfo response = %d %q error %v, want 200 %q", response.StatusCode, body, readErr, fields[7])
			}
			continue
		}
		requestURL := fmt.Sprintf("http://%s:%s@auth.test:%s%s", fields[2], fields[3], httpPort, fields[4])
		request, err := http.NewRequest(http.MethodGet, requestURL, nil)
		if err != nil {
			t.Fatalf("create URL userinfo request: %v", err)
		}
		if fields[6] != "@none" {
			value := fields[6]
			if value == "@empty" {
				value = ""
			}
			request.Header.Set("Authorization", value)
		}
		response, err := httpClient.Do(request)
		if err != nil {
			t.Fatalf("Go net/http URL userinfo request %s: %v", fields[0], err)
		}
		body, readErr := io.ReadAll(response.Body)
		response.Body.Close()
		if readErr != nil || response.StatusCode != http.StatusOK || string(body) != fields[7] {
			t.Fatalf("URL userinfo response %s = %d %q error %v, want 200 %q", fields[0], response.StatusCode, body, readErr, fields[7])
		}
	}
	if got := httpRequests.Load(); got != 12 {
		t.Errorf("HTTP URL userinfo requests = %d, want 12", got)
	}
	if got := httpsRequests.Load(); got != 1 {
		t.Errorf("HTTPS URL userinfo requests = %d, want 1", got)
	}
}

func TestW2SharedNetHTTPClientHTTPProxyConnectParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_client_proxy_connect.tsv", 13, "|")
	if len(rows) != 7 {
		t.Fatalf("shared HTTP proxy CONNECT cases = %d, want 7", len(rows))
	}
	var targetRequests atomic.Int64
	target := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if !((r.Method == "GET" && (r.URL.Path == "/proxy-connect/tls" || r.URL.Path == "/proxy-connect/redirect")) || (r.Method == "HEAD" && r.URL.Path == "/")) {
			t.Errorf("unexpected tunneled target request = %s %s", r.Method, r.URL)
		}
		if r.Header.Get("X-Proxy-Mode") != "" {
			t.Errorf("CONNECT-only X-Proxy-Mode reached tunneled origin: %q", r.Header.Get("X-Proxy-Mode"))
		}
		targetRequests.Add(1)
		w.Header().Set("Connection", "close")
		if r.URL.Path == "/proxy-connect/redirect" {
			w.Header().Set("Location", "https://redirect.invalid/proxy-connect/tls")
			w.WriteHeader(http.StatusFound)
			_, _ = io.WriteString(w, "redirect-connect-body")
			return
		}
		if r.Method != "HEAD" {
			_, _ = io.WriteString(w, "tls-proxy-connect-ok")
		}
	}))
	defer target.Close()
	targetURL, err := url.Parse(target.URL)
	if err != nil {
		t.Fatalf("parse TLS target URL: %v", err)
	}
	proxyRequests := make(chan string, len(rows))
	var proxyRequestIndex atomic.Int64
	var getConnectHeaderCalls atomic.Int64
	proxy := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodConnect {
			t.Errorf("proxy request = %s %s, want CONNECT", r.Method, r.RequestURI)
			return
		}
		index := int(proxyRequestIndex.Add(1) - 1)
		if index >= len(rows) {
			t.Errorf("unexpected CONNECT request %s", r.RequestURI)
			return
		}
		if rows[index][7] != "none" && (r.Header.Get("User-Agent") != rows[index][8] || r.Header.Get("X-Proxy-Mode") != rows[index][9]) {
			t.Errorf("CONNECT headers = User-Agent %q X-Proxy-Mode %q, want %q / %q",
				r.Header.Get("User-Agent"), r.Header.Get("X-Proxy-Mode"), rows[index][8], rows[index][9])
		}
		wantProxyAuthorization := rows[index][12]
		if wantProxyAuthorization == "@none" {
			wantProxyAuthorization = ""
		}
		if r.Header.Get("Proxy-Authorization") != wantProxyAuthorization {
			t.Errorf("CONNECT Proxy-Authorization = %q, want %q", r.Header.Get("Proxy-Authorization"), wantProxyAuthorization)
		}
		proxyRequests <- r.RequestURI
		if rows[index][5] == "proxy-error" {
			w.WriteHeader(http.StatusProxyAuthRequired)
			return
		}
		hijacker, ok := w.(http.Hijacker)
		if !ok {
			t.Error("HTTP proxy response writer does not support hijacking")
			return
		}
		clientConn, buffered, err := hijacker.Hijack()
		if err != nil {
			t.Errorf("hijack proxy connection: %v", err)
			return
		}
		defer clientConn.Close()
		targetConn, err := net.Dial("tcp", target.Listener.Addr().String())
		if err != nil {
			t.Errorf("dial TLS target: %v", err)
			return
		}
		defer targetConn.Close()
		if _, err := io.WriteString(clientConn, "HTTP/1.1 200 Connection Established\r\n\r\n"); err != nil {
			t.Errorf("write CONNECT response: %v", err)
			return
		}
		go func() { _, _ = io.Copy(targetConn, buffered) }()
		_, _ = io.Copy(clientConn, targetConn)
	}))
	defer proxy.Close()
	proxyURL, err := url.Parse(proxy.URL)
	if err != nil {
		t.Fatalf("parse proxy URL: %v", err)
	}
	targetTransport, ok := target.Client().Transport.(*http.Transport)
	if !ok {
		t.Fatalf("TLS target transport has type %T, want *http.Transport", target.Client().Transport)
	}
	for _, fields := range rows {
		fields := fields
		t.Run(fields[0], func(t *testing.T) {
			requestProxyURL := *proxyURL
			if fields[12] != "@none" {
				requestProxyURL.User = url.UserPassword("aladdin", "opensesame")
			}
			requestURL := *targetURL
			requestURL.Host = net.JoinHostPort(fields[2], targetURL.Port())
			requestURL.Path = fields[3]
			transport := targetTransport.Clone()
			transport.Proxy = http.ProxyURL(&requestProxyURL)
			switch fields[7] {
			case "static":
				transport.ProxyConnectHeader = http.Header{
					"User-Agent":   {fields[8]},
					"X-Proxy-Mode": {fields[9]},
				}
			case "dynamic":
				transport.ProxyConnectHeader = http.Header{
					"User-Agent":   {fields[10]},
					"X-Proxy-Mode": {fields[11]},
				}
				transport.GetProxyConnectHeader = func(_ context.Context, gotProxy *url.URL, gotTarget string) (http.Header, error) {
					getConnectHeaderCalls.Add(1)
					if gotProxy.String() != proxyURL.String() || gotTarget != net.JoinHostPort(fields[2], targetURL.Port()) {
						t.Errorf("GetProxyConnectHeader arguments = %q, %q; want %q, %q",
							gotProxy, gotTarget, proxyURL, net.JoinHostPort(fields[2], targetURL.Port()))
					}
					return http.Header{
						"User-Agent":   {fields[8]},
						"X-Proxy-Mode": {fields[9]},
					}, nil
				}
			case "none":
			default:
				t.Fatalf("unknown CONNECT header mode %q", fields[7])
			}
			originalConnectHeader := transport.ProxyConnectHeader.Clone()
			if fields[4] == "system" {
				transport.TLSClientConfig = targetTransport.TLSClientConfig.Clone()
				transport.TLSClientConfig.RootCAs = nil
			} else if fields[4] != "test-ca" {
				t.Fatalf("unknown target trust mode %q", fields[4])
			}
			defer transport.CloseIdleConnections()
			client := &http.Client{Transport: transport, Timeout: 3 * time.Second}
			if fields[5] == "redirect-stop" {
				client.CheckRedirect = func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }
			}
			request, err := http.NewRequest(fields[1], requestURL.String(), nil)
			if err != nil {
				t.Fatalf("make tunneled request: %v", err)
			}
			response, requestErr := client.Do(request)
			if fields[5] == "proxy-error" {
				if requestErr == nil {
					if response != nil {
						_ = response.Body.Close()
					}
					t.Fatal("CONNECT proxy rejection unexpectedly succeeded")
				}
				if fields[12] != "@none" && !reflect.DeepEqual(transport.ProxyConnectHeader, originalConnectHeader) {
					t.Errorf("failed CONNECT mutated ProxyConnectHeader: got %v, want %v", transport.ProxyConnectHeader, originalConnectHeader)
				}
				return
			}
			if fields[5] == "redirect-stop" {
				if requestErr != nil {
					t.Fatalf("dynamic CONNECT redirect response: %v", requestErr)
				}
				defer response.Body.Close()
				body, readErr := io.ReadAll(response.Body)
				if readErr != nil || response.StatusCode != http.StatusFound || string(body) != fields[6] {
					t.Fatalf("dynamic CONNECT redirect = status %d body %q error %v, want 302 %q",
						response.StatusCode, body, readErr, fields[6])
				}
				return
			}
			if fields[5] == "success" {
				if requestErr != nil {
					t.Fatalf("trusted CONNECT request: %v", requestErr)
				}
				defer response.Body.Close()
				body, readErr := io.ReadAll(response.Body)
				wantBody := fields[6]
				if wantBody == "-" {
					wantBody = ""
				}
				if readErr != nil || response.StatusCode != http.StatusOK || string(body) != wantBody {
					t.Fatalf("CONNECT response = status %d body %q error %v, want 200 %q", response.StatusCode, body, readErr, wantBody)
				}
				return
			}
			if requestErr == nil {
				if response != nil {
					_ = response.Body.Close()
				}
				t.Fatal("CONNECT request unexpectedly succeeded")
			}
			switch fields[0] {
			case "untrusted-ip":
				var unknownAuthority x509.UnknownAuthorityError
				if !errors.As(requestErr, &unknownAuthority) {
					t.Fatalf("untrusted CONNECT target error = %v, want unknown authority", requestErr)
				}
			case "trusted-wrong-host":
				var hostname x509.HostnameError
				if !errors.As(requestErr, &hostname) {
					t.Fatalf("wrong-host CONNECT target error = %v, want hostname verification error", requestErr)
				}
			default:
				t.Fatalf("unknown CONNECT error fixture %q", fields[0])
			}
		})
	}
	for _, fields := range rows {
		wantAuthority := net.JoinHostPort(fields[2], targetURL.Port())
		if got := <-proxyRequests; got != wantAuthority {
			t.Errorf("proxy CONNECT target = %q, want %q", got, wantAuthority)
		}
	}
	if got := targetRequests.Load(); got != 4 {
		t.Errorf("TLS target requests = %d, want four trusted requests", got)
	}
	if got := getConnectHeaderCalls.Load(); got != 2 {
		t.Errorf("GetProxyConnectHeader calls = %d, want two", got)
	}
}

func TestW2SharedNetHTTPClientHTTPProxyConnectResponseCallbackParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_client_proxy_connect_response.tsv", 8, "|")
	if len(rows) != 2 {
		t.Fatalf("shared CONNECT response callback cases = %d, want 2", len(rows))
	}
	var targetRequests atomic.Int64
	target := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodHead || r.URL.Path != "/" {
			t.Errorf("tunneled target request = %s %s, want HEAD /", r.Method, r.URL)
		}
		targetRequests.Add(1)
		w.Header().Set("Connection", "close")
		w.WriteHeader(http.StatusOK)
	}))
	defer target.Close()
	targetURL, err := url.Parse(target.URL)
	if err != nil {
		t.Fatalf("parse TLS target URL: %v", err)
	}
	proxyRequests := make(chan struct{}, len(rows))
	callbackErrorConnectionClosed := make(chan struct{}, 1)
	var proxyRequestIndex atomic.Int64
	proxy := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodConnect {
			t.Errorf("proxy request = %s %s, want CONNECT", r.Method, r.RequestURI)
			return
		}
		index := int(proxyRequestIndex.Add(1) - 1)
		if index >= len(rows) {
			t.Errorf("unexpected CONNECT request %s", r.RequestURI)
			return
		}
		fields := rows[index]
		wantAuthority := net.JoinHostPort(fields[6], targetURL.Port())
		if r.RequestURI != wantAuthority || r.Host != wantAuthority {
			t.Errorf("CONNECT authority/Host = %q/%q, want %q", r.RequestURI, r.Host, wantAuthority)
		}
		proxyRequests <- struct{}{}
		hijacker, ok := w.(http.Hijacker)
		if !ok {
			t.Error("HTTP proxy response writer does not support hijacking")
			return
		}
		clientConn, buffered, err := hijacker.Hijack()
		if err != nil {
			t.Errorf("hijack proxy connection: %v", err)
			return
		}
		if fields[1] != "200" {
			_, writeErr := fmt.Fprintf(clientConn,
				"HTTP/1.1 %s Forbidden\r\nX-Proxy-Response: %s\r\nContent-Length: 0\r\n\r\n",
				fields[1], fields[2],
			)
			if writeErr != nil {
				t.Errorf("write CONNECT rejection: %v", writeErr)
				_ = clientConn.Close()
				return
			}
			go func() {
				_, _ = io.Copy(io.Discard, buffered)
				callbackErrorConnectionClosed <- struct{}{}
			}()
			return
		}
		defer clientConn.Close()
		targetConn, err := net.Dial("tcp", target.Listener.Addr().String())
		if err != nil {
			t.Errorf("dial TLS target: %v", err)
			return
		}
		defer targetConn.Close()
		if _, err := fmt.Fprintf(clientConn,
			"HTTP/1.1 200 Connection Established\r\nX-Proxy-Response: %s\r\n\r\n", fields[2],
		); err != nil {
			t.Errorf("write CONNECT success: %v", err)
			return
		}
		go func() { _, _ = io.Copy(targetConn, buffered) }()
		_, _ = io.Copy(clientConn, targetConn)
	}))
	defer proxy.Close()
	proxyURL, err := url.Parse(proxy.URL)
	if err != nil {
		t.Fatalf("parse proxy URL: %v", err)
	}
	targetTransport, ok := target.Client().Transport.(*http.Transport)
	if !ok {
		t.Fatalf("TLS target transport has type %T, want *http.Transport", target.Client().Transport)
	}
	var callbackCalls atomic.Int64
	for _, fields := range rows {
		fields := fields
		t.Run(fields[0], func(t *testing.T) {
			transport := targetTransport.Clone()
			transport.Proxy = http.ProxyURL(proxyURL)
			transport.OnProxyConnectResponse = func(_ context.Context, gotProxy *url.URL, connectRequest *http.Request, connectResponse *http.Response) error {
				callbackCalls.Add(1)
				if gotProxy.String() != proxyURL.String() {
					t.Errorf("OnProxyConnectResponse proxy URL = %q, want %q", gotProxy, proxyURL)
				}
				if "https://"+connectRequest.URL.String() != target.URL {
					t.Errorf("CONNECT request URL = %q, want target %q", connectRequest.URL, target.URL)
				}
				wantStatus, _ := strconv.Atoi(fields[1])
				if connectRequest.Method != http.MethodConnect || connectResponse.StatusCode != wantStatus ||
					connectResponse.Header.Get("X-Proxy-Response") != fields[2] {
					t.Errorf("CONNECT response callback saw %s status %d header %q; want CONNECT %d %q",
						connectRequest.Method, connectResponse.StatusCode, connectResponse.Header.Get("X-Proxy-Response"),
						wantStatus, fields[2])
				}
				if fields[3] == "error" {
					return errors.New(fields[4])
				}
				return nil
			}
			defer transport.CloseIdleConnections()
			client := &http.Client{Transport: transport, Timeout: 3 * time.Second}
			response, requestErr := client.Head(target.URL + fields[7])
			if fields[3] == "success" {
				if requestErr != nil {
					t.Fatalf("HEAD through CONNECT response callback: %v", requestErr)
				}
				if response.StatusCode != http.StatusOK {
					t.Errorf("tunneled response status = %d, want 200", response.StatusCode)
				}
				_ = response.Body.Close()
				return
			}
			if requestErr == nil || !strings.Contains(requestErr.Error(), fields[4]) {
				if response != nil {
					_ = response.Body.Close()
				}
				t.Fatalf("callback rejection error = %v, want substring %q", requestErr, fields[4])
			}
			select {
			case <-callbackErrorConnectionClosed:
			case <-time.After(3 * time.Second):
				t.Fatal("proxy connection stayed open after OnProxyConnectResponse returned an error")
			}
		})
	}
	for range rows {
		select {
		case <-proxyRequests:
		case <-time.After(3 * time.Second):
			t.Fatal("proxy did not receive both CONNECT requests")
		}
	}
	if got := callbackCalls.Load(); got != int64(len(rows)) {
		t.Errorf("OnProxyConnectResponse calls = %d, want %d", got, len(rows))
	}
	if got := proxyRequestIndex.Load(); got != int64(len(rows)) {
		t.Errorf("CONNECT requests = %d, want %d", got, len(rows))
	}
	if got := targetRequests.Load(); got != 1 {
		t.Errorf("TLS target requests = %d, want only the accepted callback request", got)
	}
}

func TestW2SharedNetHTTPClientHTTPProxyConnectHeaderLimitParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_client_proxy_connect_header_limit.tsv", 5, "|")
	if len(rows) != 1 {
		t.Fatalf("shared CONNECT header limit cases = %d, want 1", len(rows))
	}
	for _, fields := range rows {
		fields := fields
		t.Run(fields[0], func(t *testing.T) {
			limit, err := strconv.ParseInt(fields[1], 10, 64)
			if err != nil || limit <= 0 {
				t.Fatalf("invalid response header limit %q", fields[1])
			}
			listener, err := net.Listen("tcp", "127.0.0.1:0")
			if err != nil {
				t.Fatalf("listen for infinite-header proxy: %v", err)
			}
			defer listener.Close()
			proxyURL, err := url.Parse("http://" + listener.Addr().String())
			if err != nil {
				t.Fatalf("parse proxy URL: %v", err)
			}
			serverDone := make(chan error, 1)
			accepted := make(chan net.Conn, 1)
			go func() {
				conn, err := listener.Accept()
				if err != nil {
					serverDone <- fmt.Errorf("accept proxy connection: %w", err)
					return
				}
				accepted <- conn
				defer conn.Close()
				request, err := http.ReadRequest(bufio.NewReader(conn))
				if err != nil {
					serverDone <- fmt.Errorf("read CONNECT request: %w", err)
					return
				}
				if request.Method != http.MethodConnect || request.Host != fields[4] {
					serverDone <- fmt.Errorf("proxy request = %s Host=%q, want CONNECT Host=%q", request.Method, request.Host, fields[4])
					return
				}
				infiniteBytes := bytes.Repeat([]byte("infinite stream of bytes"), 1024)
				for {
					if _, err := conn.Write(infiniteBytes); err != nil {
						serverDone <- nil
						return
					}
				}
			}()

			transport := &http.Transport{
				Proxy:                  http.ProxyURL(proxyURL),
				MaxResponseHeaderBytes: limit,
			}
			defer transport.CloseIdleConnections()
			client := &http.Client{Transport: transport, Timeout: 5 * time.Second}
			request, err := http.NewRequest(fields[2], fields[3], nil)
			if err != nil {
				t.Fatalf("create request: %v", err)
			}
			started := time.Now()
			response, requestErr := client.Do(request)
			elapsed := time.Since(started)
			if response != nil {
				_ = response.Body.Close()
			}
			if requestErr == nil {
				t.Fatal("request through an infinite CONNECT response unexpectedly succeeded")
			}
			if elapsed >= 3*time.Second {
				t.Fatalf("infinite CONNECT response took %s to fail, want under 3s: %v", elapsed, requestErr)
			}
			select {
			case serverErr := <-serverDone:
				if serverErr != nil {
					t.Fatal(serverErr)
				}
			case <-time.After(3 * time.Second):
				select {
				case conn := <-accepted:
					_ = conn.Close()
				default:
				}
				t.Fatal("proxy connection remained open after the CONNECT response limit was exceeded")
			}
		})
	}
}

func TestW2SharedNetHTTPClientHTTPProxyConnectTimeoutParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_client_proxy_connect_timeout.tsv", 6, "|")
	if len(rows) != 3 {
		t.Fatalf("shared CONNECT timeout cases = %d, want 3", len(rows))
	}
	for _, fields := range rows {
		fields := fields
		t.Run(fields[0], func(t *testing.T) {
			timeout := time.Duration(mustAtoi(t, fields[1])) * time.Millisecond
			if timeout <= 0 {
				t.Fatalf("invalid CONNECT timeout %q", fields[1])
			}
			listener, err := net.Listen("tcp", "127.0.0.1:0")
			if err != nil {
				t.Fatalf("listen for stalled CONNECT proxy: %v", err)
			}
			defer listener.Close()
			proxyURL, err := url.Parse("http://" + listener.Addr().String())
			if err != nil {
				t.Fatalf("parse proxy URL: %v", err)
			}
			serverDone := make(chan error, 1)
			accepted := make(chan net.Conn, 1)
			go func() {
				conn, err := listener.Accept()
				if err != nil {
					serverDone <- fmt.Errorf("accept proxy connection: %w", err)
					return
				}
				accepted <- conn
				defer conn.Close()
				_ = conn.SetReadDeadline(time.Now().Add(3 * time.Second))
				reader := bufio.NewReader(conn)
				request, err := http.ReadRequest(reader)
				if err != nil {
					serverDone <- fmt.Errorf("read CONNECT request: %w", err)
					return
				}
				if request.Method != http.MethodConnect || request.Host != fields[4] {
					serverDone <- fmt.Errorf("proxy request = %s Host=%q, want CONNECT Host=%q", request.Method, request.Host, fields[4])
					return
				}
				var oneByte [1]byte
				if _, err := reader.Read(oneByte[:]); err != io.EOF {
					serverDone <- fmt.Errorf("proxy read after CONNECT = %v, want EOF after client timeout", err)
					return
				}
				serverDone <- nil
			}()

			transport := &http.Transport{Proxy: http.ProxyURL(proxyURL)}
			client := &http.Client{Transport: transport}
			proxyCallbackCalled := false
			if fields[5] == "session" {
				transport.DialContext = func(ctx context.Context, network, address string) (net.Conn, error) {
					conn, err := (&net.Dialer{}).DialContext(ctx, network, address)
					if err != nil {
						return nil, err
					}
					if err := conn.SetReadDeadline(time.Now().Add(timeout)); err != nil {
						_ = conn.Close()
						return nil, err
					}
					return conn, nil
				}
			} else if fields[5] == "client" || fields[5] == "client-callback" {
				client.Timeout = timeout
				if fields[5] == "client-callback" {
					transport.OnProxyConnectResponse = func(_ context.Context, _ *url.URL, _ *http.Request, _ *http.Response) error {
						proxyCallbackCalled = true
						return nil
					}
				}
			} else {
				t.Fatalf("unknown timeout source %q", fields[5])
			}
			defer transport.CloseIdleConnections()
			request, err := http.NewRequest(fields[2], fields[3], nil)
			if err != nil {
				t.Fatalf("create request: %v", err)
			}
			response, requestErr := client.Do(request)
			if response != nil {
				_ = response.Body.Close()
				t.Fatalf("stalled CONNECT returned response %d", response.StatusCode)
			}
			var timeoutErr net.Error
			if !errors.As(requestErr, &timeoutErr) || !timeoutErr.Timeout() {
				t.Fatalf("stalled CONNECT error = %v, want a timed-out proxy read", requestErr)
			}
			if fields[5] == "client" || fields[5] == "client-callback" {
				if proxyCallbackCalled {
					t.Fatal("proxy response callback ran before the stalled CONNECT timed out")
				}
				// Keep this case focused on Client.Timeout's returned error. Close
				// the test peer after the call so an unanswered CONNECT cannot leave
				// the test server blocked on its socket read.
				select {
				case conn := <-accepted:
					_ = conn.Close()
				case <-time.After(time.Second):
					t.Fatal("proxy did not accept the client-timeout CONNECT")
				}
				return
			}
			select {
			case serverErr := <-serverDone:
				if serverErr != nil {
					t.Fatal(serverErr)
				}
			case <-time.After(3 * time.Second):
				t.Fatal("proxy connection remained open after the CONNECT request timed out")
			}
		})
	}
}

func mustURLHost(t *testing.T, rawURL string) string {
	t.Helper()
	parsed, err := url.Parse(rawURL)
	if err != nil {
		t.Fatalf("parse fixture target URL %q: %v", rawURL, err)
	}
	return parsed.Host
}

func TestW2SharedNetHTTPClientTimeoutParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_client_timeout.tsv", 5, "|")
	if len(rows) != 2 {
		t.Fatalf("shared client timeout cases = %d, want 2", len(rows))
	}
	for _, fields := range rows {
		fields := fields
		t.Run(fields[0], func(t *testing.T) {
			timeout := time.Duration(mustAtoi(t, fields[2])) * time.Millisecond
			delay := time.Duration(mustAtoi(t, fields[3])) * time.Millisecond
			switch fields[1] {
			case "headers":
				if fields[4] != "timeout-before-response" {
					t.Fatalf("header timeout expectation = %q", fields[4])
				}
			case "body":
				if fields[4] != "timeout-during-body" {
					t.Fatalf("body timeout expectation = %q", fields[4])
				}
			default:
				t.Fatalf("unknown timeout phase %q", fields[1])
			}
			server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
				waitForClientOrDelay := func() bool {
					timer := time.NewTimer(delay)
					defer timer.Stop()
					select {
					case <-r.Context().Done():
						return false
					case <-timer.C:
						return true
					}
				}

				if fields[1] == "headers" {
					if !waitForClientOrDelay() {
						return
					}
					_, _ = io.WriteString(w, "late")
					return
				}
				w.Header().Set("Content-Length", "8")
				w.WriteHeader(http.StatusOK)
				_, _ = io.WriteString(w, "part")
				w.(http.Flusher).Flush()
				if waitForClientOrDelay() {
					_, _ = io.WriteString(w, "done")
				}
			}))
			defer server.Close()

			client := &http.Client{Timeout: timeout}
			response, requestErr := client.Get(server.URL + "/timeout")
			if fields[1] == "headers" {
				if response != nil {
					_ = response.Body.Close()
				}
				requireNetHTTPTimeout(t, requestErr)
				return
			}
			if requestErr != nil {
				t.Fatalf("request returned before body read: %v", requestErr)
			}
			defer response.Body.Close()
			body, readErr := io.ReadAll(response.Body)
			requireNetHTTPTimeout(t, readErr)
			if string(body) != "part" {
				t.Fatalf("partial body = %q, want %q", body, "part")
			}
		})
	}
}

func TestW2SharedNetHTTPClientTimeoutBudgetParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_client_timeout_budget.tsv", 5, "|")
	if len(rows) != 4 {
		t.Fatalf("shared client timeout budget cases = %d, want 4", len(rows))
	}
	var redirectRequests atomic.Int32
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		name := strings.TrimPrefix(r.URL.Path, "/client-timeout/")
		caseName := name
		if name == "redirect-final" {
			caseName = "redirect-total"
		}
		var fields []string
		for _, row := range rows {
			if row[0] == caseName {
				fields = row
				break
			}
		}
		if fields == nil {
			http.NotFound(w, r)
			return
		}
		phase := fields[1]
		if name == "redirect-final" {
			phase = name
		}
		if phase == "redirect" || phase == "redirect-final" {
			redirectRequests.Add(1)
		}
		delay := time.Duration(mustAtoi(t, fields[3])) * time.Millisecond
		if fields[1] == "body" {
			w.Header().Set("Content-Length", "8")
			w.WriteHeader(http.StatusOK)
			_, _ = io.WriteString(w, "part")
			w.(http.Flusher).Flush()
			select {
			case <-r.Context().Done():
			case <-time.After(delay):
				_, _ = io.WriteString(w, "done")
			}
			return
		}
		select {
		case <-r.Context().Done():
			return
		case <-time.After(delay):
		}
		switch phase {
		case "headers":
			_, _ = io.WriteString(w, "late")
		case "fast":
			_, _ = io.WriteString(w, "fast")
		case "redirect":
			w.Header().Set("Location", "/client-timeout/redirect-final")
			w.Header().Set("Content-Length", "0")
			w.WriteHeader(http.StatusFound)
		case "redirect-final":
			_, _ = io.WriteString(w, "final")
		default:
			t.Errorf("unknown client timeout phase %q", fields[1])
		}
	}))
	defer server.Close()

	for _, fields := range rows {
		fields := fields
		t.Run(fields[0], func(t *testing.T) {
			if fields[0] == "redirect-total" {
				redirectRequests.Store(0)
			}
			timeout := time.Duration(mustAtoi(t, fields[2])) * time.Millisecond
			client := &http.Client{Timeout: timeout}
			response, requestErr := client.Get(server.URL + "/client-timeout/" + fields[0])
			if fields[4] == "timeout" {
				if fields[1] == "body" {
					if response == nil || requestErr != nil {
						t.Fatalf("body timeout request = (%v, %v), want headers before the body timeout", response, requestErr)
					}
					body, readErr := io.ReadAll(response.Body)
					_ = response.Body.Close()
					requireNetHTTPTimeout(t, readErr)
					if string(body) != "part" {
						t.Fatalf("partial body = %q, want %q", body, "part")
					}
					return
				}
				if response != nil {
					_ = response.Body.Close()
				}
				requireNetHTTPTimeout(t, requestErr)
				if fields[0] == "redirect-total" && redirectRequests.Load() != 2 {
					t.Fatalf("redirect hops reached before total timeout = %d, error=%v response=%v, want both hops", redirectRequests.Load(), requestErr, response)
				}
				return
			}
			if requestErr != nil {
				t.Fatalf("request returned an unexpected error: %v", requestErr)
			}
			defer response.Body.Close()
			body, readErr := io.ReadAll(response.Body)
			if readErr != nil || response.StatusCode != http.StatusOK || string(body) != "fast" {
				t.Fatalf("response = %d %q, %v; want 200 %q", response.StatusCode, body, readErr, "fast")
			}
		})
	}
}

func TestW2SharedNetHTTPResponseHeaderTimeoutParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_response_header_timeout.tsv", 5, "|")
	if len(rows) != 8 {
		t.Fatalf("shared response-header timeout cases = %d, want 8", len(rows))
	}

	type responseHeaderTimeoutSpec struct {
		fields []string
		delay  time.Duration
	}
	specs := make(map[string]responseHeaderTimeoutSpec, len(rows))
	for _, fields := range rows {
		specs[fields[0]] = responseHeaderTimeoutSpec{
			fields: fields,
			delay:  time.Duration(mustAtoi(t, fields[3])) * time.Millisecond,
		}
	}
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		name := strings.TrimPrefix(r.URL.Path, "/response-header-timeout/")
		spec, ok := specs[name]
		phase := ""
		if name == "redirect-final" {
			spec, ok = specs["redirect-chain"]
			phase = "redirect-final"
		}
		if !ok {
			http.NotFound(w, r)
			return
		}
		fields := spec.fields
		delay := spec.delay
		if phase == "" {
			phase = fields[1]
		}
		wait := func() bool {
			timer := time.NewTimer(delay)
			defer timer.Stop()
			select {
			case <-r.Context().Done():
				return false
			case <-timer.C:
				return true
			}
		}
		switch phase {
		case "fast":
			_, _ = io.WriteString(w, "fast")
		case "headers":
			if wait() {
				_, _ = io.WriteString(w, "late")
			}
		case "body":
			w.Header().Set("Content-Length", "8")
			w.WriteHeader(http.StatusOK)
			_, _ = io.WriteString(w, "part")
			w.(http.Flusher).Flush()
			if wait() {
				_, _ = io.WriteString(w, "done")
			}
		case "informational":
			hijacker, ok := w.(http.Hijacker)
			if !ok {
				t.Error("HTTP server does not support connection hijacking for informational-header test")
				return
			}
			connection, buffered, hijackErr := hijacker.Hijack()
			if hijackErr != nil {
				t.Errorf("hijack informational-header connection: %v", hijackErr)
				return
			}
			defer connection.Close()
			_, _ = buffered.WriteString("HTTP/1.1 103 Early Hints\r\nLink: </style.css>; rel=preload\r\n\r\n")
			_ = buffered.Flush()
			if wait() {
				_, _ = buffered.WriteString("HTTP/1.1 200 OK\r\nContent-Length: 4\r\n\r\nlate")
				_ = buffered.Flush()
			}
		case "redirect":
			if wait() {
				w.Header().Set("Location", "/response-header-timeout/redirect-final")
				w.WriteHeader(http.StatusFound)
			}
		case "redirect-final":
			if wait() {
				_, _ = io.WriteString(w, "redirected")
			}
		case "partial":
			hijacker, ok := w.(http.Hijacker)
			if !ok {
				t.Error("HTTP server does not support connection hijacking for partial-header test")
				return
			}
			connection, buffered, hijackErr := hijacker.Hijack()
			if hijackErr != nil {
				t.Errorf("hijack partial-header connection: %v", hijackErr)
				return
			}
			defer connection.Close()
			_, _ = buffered.WriteString("HTTP/1.1 200 OK\r\nContent-Length: 4\r\nX-Test:")
			_ = buffered.Flush()
			if !wait() {
				return
			}
			_, _ = buffered.WriteString(" value\r\n")
			_ = buffered.Flush()
			if !wait() {
				return
			}
			_, _ = buffered.WriteString("\r\npart")
			_ = buffered.Flush()
		default:
			t.Errorf("unknown response-header timeout phase %q", fields[1])
		}
	}))
	defer server.Close()

	transport := &http.Transport{
		ResponseHeaderTimeout: time.Duration(mustAtoi(t, rows[0][2])) * time.Millisecond,
	}
	defer transport.CloseIdleConnections()
	client := &http.Client{Transport: transport}
	for _, fields := range rows {
		fields := fields
		t.Run(fields[0], func(t *testing.T) {
			timeoutMS := mustAtoi(t, fields[2])
			requestClient := client
			var disabledTransport *http.Transport
			if timeoutMS == 0 {
				disabledTransport = &http.Transport{}
				defer disabledTransport.CloseIdleConnections()
				requestClient = &http.Client{Transport: disabledTransport}
			}
			response, requestErr := requestClient.Get(server.URL + "/response-header-timeout/" + fields[0])
			if fields[4] == "timeout" {
				if response != nil {
					_ = response.Body.Close()
					t.Fatalf("timed-out request returned status %d", response.StatusCode)
				}
				requireNetHTTPTimeout(t, requestErr)
				if !strings.Contains(requestErr.Error(), "timeout awaiting response headers") {
					t.Fatalf("response-header timeout error = %v", requestErr)
				}
				return
			}
			if requestErr != nil {
				t.Fatalf("request returned an unexpected error: %v", requestErr)
			}
			defer response.Body.Close()
			body, readErr := io.ReadAll(response.Body)
			if readErr != nil {
				t.Fatalf("read response body: %v", readErr)
			}
			wantBody := "fast"
			if fields[1] == "body" {
				wantBody = "partdone"
			} else if fields[1] == "headers" {
				wantBody = "late"
			} else if fields[1] == "redirect" {
				wantBody = "redirected"
			}
			if response.StatusCode != http.StatusOK || string(body) != wantBody {
				t.Fatalf("response = %d %q, want 200 %q", response.StatusCode, body, wantBody)
			}
		})
	}
}

func TestW2SharedNetHTTPClientTLSHandshakeTimeoutParity(t *testing.T) {
	listener, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatalf("listen for stalled TLS peer: %v", err)
	}
	defer listener.Close()
	accepted := make(chan struct{}, 2)
	stopPeer := make(chan struct{})
	go func() {
		for range 2 {
			conn, acceptErr := listener.Accept()
			if acceptErr != nil {
				return
			}
			accepted <- struct{}{}
			go func() {
				defer conn.Close()
				<-stopPeer
			}()
		}
	}()
	defer close(stopPeer)

	transport := &http.Transport{Proxy: nil, TLSHandshakeTimeout: 250 * time.Millisecond}
	defer transport.CloseIdleConnections()
	client := &http.Client{Transport: transport}
	response, requestErr := client.Get("https://" + listener.Addr().String() + "/handshake-timeout")
	if response != nil {
		_ = response.Body.Close()
		t.Fatal("TLS handshake timeout returned a response")
	}
	requireNetHTTPTimeout(t, requestErr)
	if !strings.Contains(requestErr.Error(), "TLS handshake timeout") {
		t.Fatalf("TLS handshake error = %v, want timeout", requestErr)
	}
	clientTimeout := &http.Client{Timeout: 250 * time.Millisecond}
	response, requestErr = clientTimeout.Get("https://" + listener.Addr().String() + "/client-timeout")
	if response != nil {
		_ = response.Body.Close()
		t.Fatal("overall client timeout returned a response from the stalled TLS peer")
	}
	requireNetHTTPTimeout(t, requestErr)
	if !strings.Contains(requestErr.Error(), "Client.Timeout") {
		t.Fatalf("overall TLS client timeout error = %v, want Client.Timeout", requestErr)
	}
	select {
	case <-accepted:
	case <-time.After(time.Second):
		t.Fatal("first TLS client never reached the stalled peer")
	}
	select {
	case <-accepted:
	case <-time.After(time.Second):
		t.Fatal("overall-timeout TLS client never reached the stalled peer")
	}
}

func TestW2SharedNetHTTPClientTimeoutBudgetWithOptionsParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_client_timeout_options.tsv", 5, "|")
	if len(rows) != 5 {
		t.Fatalf("shared client timeout option cases = %d, want 5", len(rows))
	}
	delays := make(map[string]time.Duration, len(rows)+1)
	for _, fields := range rows {
		delays[fields[1]] = time.Duration(mustAtoi(t, fields[3])) * time.Millisecond
		if fields[0] == "redirect-policy" || fields[0] == "cookie-jar" {
			delays["/client-timeout-options/redirect-final?case="+fields[0]] = delays[fields[1]]
		}
	}
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		wait := func(delay time.Duration) bool {
			timer := time.NewTimer(delay)
			defer timer.Stop()
			select {
			case <-r.Context().Done():
				return false
			case <-timer.C:
				return true
			}
		}
		switch r.URL.Path {
		case "/client-timeout-options/redirect-policy", "/client-timeout-options/cookie-jar":
			if !wait(delays[r.URL.Path]) {
				return
			}
			if r.URL.Path == "/client-timeout-options/cookie-jar" {
				http.SetCookie(w, &http.Cookie{Name: "timeout", Value: "option", Path: "/"})
			}
			w.Header().Set("Location", "/client-timeout-options/redirect-final?case="+strings.TrimPrefix(r.URL.Path, "/client-timeout-options/"))
			w.WriteHeader(http.StatusFound)
		case "/client-timeout-options/redirect-final":
			if r.URL.Query().Get("case") == "cookie-jar" {
				if cookie, err := r.Cookie("timeout"); err != nil || cookie.Value != "option" {
					t.Errorf("redirect CookieJar value = (%v, %v), want option", cookie, err)
					return
				}
			}
			if wait(delays[r.URL.RequestURI()]) {
				_, _ = io.WriteString(w, "final")
			}
		case "/client-timeout-options/during-body":
			w.Header().Set("Content-Length", "8")
			w.WriteHeader(http.StatusOK)
			_, _ = io.WriteString(w, "part")
			w.(http.Flusher).Flush()
			if wait(delays[r.URL.Path]) {
				_, _ = io.WriteString(w, "done")
			}
		case "/client-timeout-options/before-headers":
			requestBody, err := io.ReadAll(r.Body)
			if err != nil {
				t.Errorf("read timeout request body/trailers: %v", err)
				return
			}
			if string(requestBody) != "payload" || r.Trailer.Get("X-Request-Trailer") != "request-trailer" {
				t.Errorf("timeout request body/trailer = %q/%q, want payload/request-trailer", requestBody, r.Trailer.Get("X-Request-Trailer"))
				return
			}
			if wait(delays[r.URL.Path]) {
				_, _ = io.WriteString(w, "late")
			}
		case "/client-timeout-options/informational":
			w.WriteHeader(http.StatusEarlyHints)
			if wait(delays[r.URL.Path]) {
				_, _ = io.WriteString(w, "late")
			}
		case "/client-timeout/redirect-total":
			if !wait(600 * time.Millisecond) {
				return
			}
			w.Header().Set("Location", "/client-timeout/redirect-final")
			w.WriteHeader(http.StatusFound)
		case "/client-timeout/redirect-final":
			if wait(600 * time.Millisecond) {
				_, _ = io.WriteString(w, "final")
			}
		case "/client-timeout/during-body":
			w.Header().Set("Content-Length", "8")
			w.WriteHeader(http.StatusOK)
			_, _ = io.WriteString(w, "part")
			w.(http.Flusher).Flush()
			if wait(500 * time.Millisecond) {
				_, _ = io.WriteString(w, "done")
			}
		case "/client-timeout/before-headers":
			requestBody, err := io.ReadAll(r.Body)
			if err != nil {
				t.Errorf("read request body before delayed response: %v", err)
				return
			}
			if string(requestBody) != "payload" || r.Trailer.Get("X-Request-Trailer") != "request-trailer" {
				t.Errorf("request body/trailer = %q/%q, want payload/request-trailer", requestBody, r.Trailer.Get("X-Request-Trailer"))
				return
			}
			if wait(500 * time.Millisecond) {
				_, _ = io.WriteString(w, "late")
			}
		case "/response-header-timeout/informational":
			w.WriteHeader(http.StatusEarlyHints)
			w.(http.Flusher).Flush()
			if wait(600 * time.Millisecond) {
				_, _ = io.WriteString(w, "late")
			}
		default:
			http.NotFound(w, r)
		}
	}))
	defer server.Close()

	for _, fields := range rows {
		fields := fields
		t.Run(fields[0], func(t *testing.T) {
			timeout := time.Duration(mustAtoi(t, fields[2])) * time.Millisecond
			client := &http.Client{Timeout: timeout}
			var redirectCallbacks atomic.Int32
			if fields[0] == "redirect-policy" {
				client.CheckRedirect = func(_ *http.Request, _ []*http.Request) error {
					redirectCallbacks.Add(1)
					return nil
				}
			}
			if fields[0] == "cookie-jar" {
				jar, err := cookiejar.New(nil)
				if err != nil {
					t.Fatalf("create cookie jar: %v", err)
				}
				client.Jar = jar
			}
			method := http.MethodGet
			requestBody := io.Reader(nil)
			if fields[0] == "request-trailers" {
				method = http.MethodPost
				requestBody = strings.NewReader("payload")
			}
			request, err := http.NewRequest(method, server.URL+fields[1], requestBody)
			if err != nil {
				t.Fatalf("create request: %v", err)
			}
			if fields[0] == "request-trailers" {
				request.Trailer = http.Header{"X-Request-Trailer": {"request-trailer"}}
				request.TransferEncoding = []string{"chunked"}
			}
			var got1xxCallbacks atomic.Int32
			if fields[0] == "got1xx" {
				trace := &httptrace.ClientTrace{Got1xxResponse: func(_ int, _ textproto.MIMEHeader) error {
					got1xxCallbacks.Add(1)
					return nil
				}}
				request = request.WithContext(httptrace.WithClientTrace(request.Context(), trace))
			}
			response, requestErr := client.Do(request)
			if fields[0] == "response-trailers" {
				if requestErr != nil || response == nil {
					t.Fatalf("body-timeout request = (%v, %v), want response headers before body timeout", response, requestErr)
				}
				body, readErr := io.ReadAll(response.Body)
				_ = response.Body.Close()
				requireNetHTTPTimeout(t, readErr)
				if string(body) != "part" {
					t.Fatalf("partial body = %q, want %q", body, "part")
				}
				return
			}
			if response != nil {
				_ = response.Body.Close()
			}
			requireNetHTTPTimeout(t, requestErr)
			if fields[0] == "redirect-policy" && redirectCallbacks.Load() != 1 {
				t.Fatalf("CheckRedirect callbacks = %d, want 1 before total timeout", redirectCallbacks.Load())
			}
			if fields[0] == "got1xx" && got1xxCallbacks.Load() != 1 {
				t.Fatalf("Got1xxResponse callbacks = %d, want 1 before total timeout", got1xxCallbacks.Load())
			}
		})
	}
}

func requireNetHTTPTimeout(t *testing.T, err error) {
	t.Helper()
	if err == nil {
		t.Fatal("request did not time out")
	}
	var networkError net.Error
	if !errors.Is(err, context.DeadlineExceeded) && !(errors.As(err, &networkError) && networkError.Timeout()) {
		t.Fatalf("request error = %v, want a timeout", err)
	}
}

func TestW2SharedNetHTTPRedirectInvalidLocationParity(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		w.Header().Set("Location", "http://[")
		w.WriteHeader(http.StatusFound)
		_, _ = io.WriteString(w, "invalid-location")
	}))
	defer server.Close()

	response, err := server.Client().Get(server.URL)
	if err == nil || response != nil {
		t.Fatalf("Go net/http invalid redirect Location = (%v, %v), want nil response and error", response, err)
	}
}

func TestW2SharedNetHTTPRedirectClientDoesNotRestoreDroppedBody(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		body, _ := io.ReadAll(r.Body)
		switch r.URL.Path {
		case "/start":
			if r.Method != http.MethodPost || string(body) != "payload" || r.Header.Get("Content-Type") != "application/test" ||
				r.Header.Get("Content-Encoding") != "gzip" || r.Header.Get("Content-Language") != "en" || r.Header.Get("Content-Location") != "/payload" {
				t.Errorf("initial request = %s %q with headers %v, want POST payload and body headers", r.Method, body, r.Header)
			}
			http.Redirect(w, r, "/middle", http.StatusMovedPermanently)
		case "/middle":
			if r.Method != http.MethodGet || len(body) != 0 || r.Header.Get("Content-Type") != "" ||
				r.Header.Get("Content-Encoding") != "" || r.Header.Get("Content-Language") != "" || r.Header.Get("Content-Location") != "" {
				t.Errorf("middle request = %s %q with body headers %v, want bodyless GET", r.Method, body, r.Header)
			}
			http.Redirect(w, r, "/final", http.StatusTemporaryRedirect)
		case "/final":
			w.Header().Set("X-Observed-Method", r.Method)
			w.Header().Set("X-Observed-Body", string(body))
			w.Header().Set("X-Observed-Content-Type", r.Header.Get("Content-Type"))
			w.Header().Set("X-Observed-Content-Encoding", r.Header.Get("Content-Encoding"))
			w.Header().Set("X-Observed-Content-Language", r.Header.Get("Content-Language"))
			w.Header().Set("X-Observed-Content-Location", r.Header.Get("Content-Location"))
			w.WriteHeader(http.StatusOK)
		default:
			http.NotFound(w, r)
		}
	}))
	defer server.Close()

	request, err := http.NewRequest(http.MethodPost, server.URL+"/start", strings.NewReader("payload"))
	if err != nil {
		t.Fatal(err)
	}
	request.Header.Set("Content-Type", "application/test")
	request.Header.Set("Content-Encoding", "gzip")
	request.Header.Set("Content-Language", "en")
	request.Header.Set("Content-Location", "/payload")
	response, err := server.Client().Do(request)
	if err != nil {
		t.Fatalf("Go net/http multi-hop redirect: %v", err)
	}
	defer response.Body.Close()
	if response.StatusCode != http.StatusOK || response.Header.Get("X-Observed-Method") != http.MethodGet ||
		response.Header.Get("X-Observed-Body") != "" || response.Header.Get("X-Observed-Content-Type") != "" ||
		response.Header.Get("X-Observed-Content-Encoding") != "" || response.Header.Get("X-Observed-Content-Language") != "" ||
		response.Header.Get("X-Observed-Content-Location") != "" {
		t.Fatalf("Go redirect restored dropped body headers: status=%d method=%q body=%q type=%q encoding=%q language=%q location=%q", response.StatusCode,
			response.Header.Get("X-Observed-Method"), response.Header.Get("X-Observed-Body"), response.Header.Get("X-Observed-Content-Type"),
			response.Header.Get("X-Observed-Content-Encoding"), response.Header.Get("X-Observed-Content-Language"), response.Header.Get("X-Observed-Content-Location"))
	}
}

type w2RedirectCaptureTransport struct {
	location string
	requests []*http.Request
}

func (transport *w2RedirectCaptureTransport) RoundTrip(request *http.Request) (*http.Response, error) {
	copy := request.Clone(request.Context())
	copy.Header = request.Header.Clone()
	transport.requests = append(transport.requests, copy)
	status := http.StatusOK
	header := make(http.Header)
	if len(transport.requests) == 1 {
		status = http.StatusFound
		header.Set("Location", transport.location)
	}
	return &http.Response{
		Status:     fmt.Sprintf("%d %s", status, http.StatusText(status)),
		StatusCode: status,
		Header:     header,
		Body:       io.NopCloser(strings.NewReader("")),
		Request:    request,
	}, nil
}

type w2RedirectSequenceTransport struct {
	locations []string
	requests  []*http.Request
}

func (transport *w2RedirectSequenceTransport) RoundTrip(request *http.Request) (*http.Response, error) {
	copy := request.Clone(request.Context())
	copy.Header = request.Header.Clone()
	transport.requests = append(transport.requests, copy)
	status := http.StatusOK
	header := make(http.Header)
	if redirectIndex := len(transport.requests) - 1; redirectIndex < len(transport.locations) {
		status = http.StatusFound
		header.Set("Location", transport.locations[redirectIndex])
	}
	return &http.Response{
		Status:     fmt.Sprintf("%d %s", status, http.StatusText(status)),
		StatusCode: status,
		Header:     header,
		Body:       io.NopCloser(strings.NewReader("")),
		Request:    request,
	}, nil
}

func TestW2SharedNetHTTPRedirectRefererParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_client_redirect_referer.tsv", 4, "|")
	if len(rows) != 14 {
		t.Fatalf("shared redirect Referer cases = %d, want 14", len(rows))
	}
	for _, fields := range rows {
		fields := fields
		t.Run(strconv.Itoa(len(fields))+"/"+fields[0], func(t *testing.T) {
			location := fields[1]
			if location == "@empty" {
				location = ""
			}
			transport := &w2RedirectCaptureTransport{location: location}
			client := &http.Client{Transport: transport}
			request, err := http.NewRequest(http.MethodGet, fields[0], nil)
			if err != nil {
				t.Fatalf("make initial request: %v", err)
			}
			if fields[2] != "@empty" {
				request.Header.Set("Referer", fields[2])
			}
			response, err := client.Do(request)
			if err != nil {
				t.Fatalf("Go net/http redirect request: %v", err)
			}
			_ = response.Body.Close()
			if len(transport.requests) != 2 {
				t.Fatalf("redirect request count = %d, want 2", len(transport.requests))
			}
			want := fields[3]
			if want == "@empty" {
				want = ""
			}
			if got := transport.requests[1].Header.Get("Referer"); got != want {
				t.Errorf("redirect Referer = %q, want %q", got, want)
			}
		})
	}
}

func TestW2SharedNetHTTPRedirectRefererAfterDowngradeParity(t *testing.T) {
	for _, test := range []struct {
		name, explicit, want string
	}{
		{name: "generated", want: "http://middle.example/path"},
		{name: "explicit", explicit: "https://caller.example/original", want: "https://caller.example/original"},
	} {
		t.Run(test.name, func(t *testing.T) {
			transport := &w2RedirectSequenceTransport{locations: []string{
				"http://middle.example/path",
				"https://final.example/done",
			}}
			client := &http.Client{Transport: transport}
			request, err := http.NewRequest(http.MethodGet, "https://start.example/start", nil)
			if err != nil {
				t.Fatalf("make initial request: %v", err)
			}
			if test.explicit != "" {
				request.Header.Set("Referer", test.explicit)
			}
			response, err := client.Do(request)
			if err != nil {
				t.Fatalf("Go net/http redirect chain: %v", err)
			}
			_ = response.Body.Close()
			if len(transport.requests) != 3 {
				t.Fatalf("redirect request count = %d, want 3", len(transport.requests))
			}
			wantFirst := test.explicit
			if got := transport.requests[1].Header.Get("Referer"); got != wantFirst {
				t.Errorf("HTTPS-to-HTTP Referer = %q, want %q", got, wantFirst)
			}
			if got := transport.requests[2].Header.Get("Referer"); got != test.want {
				t.Errorf("HTTP-to-HTTPS Referer after downgrade = %q, want %q", got, test.want)
			}
		})
	}
}

func TestW2SharedNetHTTPRedirectSensitiveHeadersParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_client_redirect_sensitive_headers.tsv", 3, "|")
	if len(rows) != 18 {
		t.Fatalf("shared sensitive-header redirect cases = %d, want 18", len(rows))
	}
	for _, fields := range rows {
		fields := fields
		t.Run(fields[0]+"-to-"+fields[1], func(t *testing.T) {
			transport := &w2RedirectCaptureTransport{location: fields[1]}
			client := &http.Client{Transport: transport}
			request, err := http.NewRequest(http.MethodGet, fields[0], nil)
			if err != nil {
				t.Fatalf("make initial request: %v", err)
			}
			request.Header.Set("Authorization", "Bearer fixture")
			request.Header.Set("Www-Authenticate", `Basic realm="fixture"`)
			request.Header.Set("Cookie", "session=fixture")
			request.Header.Set("Cookie2", `$Version="1"`)
			request.Header.Set("Proxy-Authorization", "Basic cHJveHk6Zml4dHVyZQ==")
			request.Header.Set("Proxy-Authenticate", `Basic realm="proxy-fixture"`)
			response, err := client.Do(request)
			if err != nil {
				t.Fatalf("Go net/http redirect request: %v", err)
			}
			_ = response.Body.Close()
			if len(transport.requests) != 2 {
				t.Fatalf("redirect request count = %d, want 2", len(transport.requests))
			}
			wantForward := fields[2] == "true"
			for _, header := range []string{
				"Authorization", "Www-Authenticate", "Cookie", "Cookie2", "Proxy-Authorization", "Proxy-Authenticate",
			} {
				got := transport.requests[1].Header.Get(header) != ""
				if got != wantForward {
					t.Errorf("redirect %s forwarded = %t, want %t", header, got, wantForward)
				}
			}
		})
	}
}

func TestW2SharedNetHTTPParseHTTPVersionParity(t *testing.T) {
	for line, fields := range readDelimitedParityRows(t, "net_http_parse_http_version.tsv", 4, "|") {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			major, minor, ok := http.ParseHTTPVersion(fields[0])
			wantMajor := mustAtoi(t, fields[1])
			wantMinor := mustAtoi(t, fields[2])
			wantOK := fields[3] == "true"
			if major != wantMajor || minor != wantMinor || ok != wantOK {
				t.Fatalf("ParseHTTPVersion(%q) = (%d, %d, %t), want (%d, %d, %t)", fields[0], major, minor, ok, wantMajor, wantMinor, wantOK)
			}
		})
	}
}

func TestW2SharedNetHTTPByteRangeParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_byte_ranges.tsv", 4, "|")
	for line, fields := range rows {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			size := int64(mustAtoi(t, fields[1]))
			valid, gotRanges := serveContentRanges(t, fields[0], size)
			if want := fields[2] == "true"; valid != want {
				t.Fatalf("net/http.ServeContent range validity = %t, want %t", valid, want)
			}
			wantRanges := []string(nil)
			if fields[3] != "-" {
				wantRanges = strings.Split(fields[3], ",")
			}
			if !slices.Equal(gotRanges, wantRanges) {
				t.Fatalf("net/http.ServeContent ranges = %v, want %v", gotRanges, wantRanges)
			}
		})
	}
	if len(rows) != 48 {
		t.Fatalf("byte-range fixture cases = %d, want 48", len(rows))
	}
}

func TestW2SharedNetHTTPByteRangeLimitParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_byte_range_limits.tsv", 2, "|")
	if len(rows) != 2 {
		t.Fatalf("shared byte-range limit cases = %d, want 2", len(rows))
	}
	for _, fields := range rows {
		count := mustAtoi(t, fields[0])
		want := mustAtoi(t, fields[1])
		spec := strings.TrimSuffix(strings.Repeat("0-0,", count), ",")
		valid, ranges := serveContentRanges(t, "bytes="+spec, 1000)
		if !valid || len(ranges) != want {
			t.Errorf("net/http.ServeContent with %d ranges = (%t, %d ranges), want (true, %d ranges)", count, valid, len(ranges), want)
		}
	}
}

// serveContentRanges uses Go's public ServeContent path as the reference
// implementation, including its response behavior for malformed and
// unsatisfiable Range headers.
func serveContentRanges(t *testing.T, rangeHeader string, size int64) (bool, []string) {
	t.Helper()
	req := httptest.NewRequest(http.MethodGet, "http://example.test/content", nil)
	if rangeHeader != "" {
		req.Header.Set("Range", rangeHeader)
	}
	recorder := httptest.NewRecorder()
	content := strings.NewReader(strings.Repeat("x", int(size)))
	http.ServeContent(recorder, req, "content.bin", time.Time{}, content)
	response := recorder.Result()
	defer response.Body.Close()

	if response.StatusCode == http.StatusRequestedRangeNotSatisfiable {
		return false, nil
	}
	if response.StatusCode != http.StatusPartialContent {
		return true, nil
	}
	contentType, params, err := mime.ParseMediaType(response.Header.Get("Content-Type"))
	if err != nil {
		t.Fatalf("parse ServeContent Content-Type: %v", err)
	}
	if contentType != "multipart/byteranges" {
		return true, []string{formatContentRange(t, response.Header.Get("Content-Range"))}
	}
	reader := multipart.NewReader(response.Body, params["boundary"])
	var ranges []string
	for {
		part, err := reader.NextPart()
		if err == io.EOF {
			break
		}
		if err != nil {
			t.Fatalf("read ServeContent multipart range: %v", err)
		}
		ranges = append(ranges, formatContentRange(t, part.Header.Get("Content-Range")))
		_ = part.Close()
	}
	return true, ranges
}

func formatContentRange(t *testing.T, value string) string {
	t.Helper()
	var start, end, size int64
	if count, err := fmt.Sscanf(value, "bytes %d-%d/%d", &start, &end, &size); err != nil || count != 3 {
		t.Fatalf("parse Go Content-Range %q: count=%d err=%v", value, count, err)
	}
	return fmt.Sprintf("%d:%d", start, end-start+1)
}

func TestW2SharedNetHTTPServeContentParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_serve_content.tsv", 13, "|")
	for line, fields := range rows {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			got := serveContentFixtureOutcome(t, fields)
			if want := fields[6:]; !slices.Equal(got, want) {
				t.Errorf("net/http.ServeContent outcome = %q, want %q", got, want)
			}
		})
	}
	if len(rows) != 83 {
		t.Fatalf("ServeContent fixture cases = %d, want 83", len(rows))
	}
}

func TestW2SharedNetHTTPServeContentHeadParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_serve_content.tsv", 13, "|")
	headCases := 0
	for line, fields := range rows {
		if fields[0] != "GET" || (fields[6] != "200" && fields[6] != "206" && fields[6] != "304") || fields[7] == "@multipart" {
			continue
		}
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			headFields := slices.Clone(fields)
			headFields[0] = "HEAD"
			headFields[12] = "-"
			got := serveContentFixtureOutcome(t, headFields)
			want := slices.Clone(fields[6:])
			want[6] = "-"
			if !slices.Equal(got, want) {
				t.Errorf("net/http.ServeContent HEAD outcome = %q, want %q", got, want)
			}
		})
		headCases++
	}
	if headCases != 58 {
		t.Fatalf("paired ServeContent HEAD cases = %d, want 58", headCases)
	}
}

func TestW2SharedNetHTTPServeContentHeadServerParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_serve_content.tsv", 13, "|")
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		index, err := strconv.Atoi(r.URL.Query().Get("i"))
		if err != nil || index < 0 || index >= len(rows) {
			http.Error(w, "bad fixture index", http.StatusBadRequest)
			return
		}
		fields := rows[index]
		content := []byte(nil)
		if fields[1] != "-" {
			content = []byte(fields[1])
		}
		modtime := time.Time{}
		if fields[3] != "-" {
			modtime, err = time.Parse(time.RFC1123, fields[3])
			if err != nil {
				http.Error(w, "bad fixture modtime", http.StatusInternalServerError)
				return
			}
		}
		if fields[5] != "-" {
			for _, encoded := range strings.Split(fields[5], "~") {
				name, value, ok := strings.Cut(encoded, "=")
				if ok {
					w.Header().Set(name, value)
				}
			}
		}
		http.ServeContent(w, r, fields[2], modtime, bytes.NewReader(content))
	}))
	defer server.Close()

	edgeCases := 0
	for index, fields := range rows {
		if fields[0] != "GET" || ((fields[6] != "412" && fields[6] != "416") && fields[7] != "@multipart") {
			continue
		}
		t.Run(strconv.Itoa(index+1), func(t *testing.T) {
			request := func(method string) (*http.Response, []byte) {
				t.Helper()
				req, err := http.NewRequest(method, fmt.Sprintf("%s/?i=%d", server.URL, index), nil)
				if err != nil {
					t.Fatalf("build %s request: %v", method, err)
				}
				setServeContentFixtureHeaders(t, req.Header, fields[4])
				resp, err := server.Client().Do(req)
				if err != nil {
					t.Fatalf("send %s request: %v", method, err)
				}
				body, readErr := io.ReadAll(resp.Body)
				closeErr := resp.Body.Close()
				if readErr != nil || closeErr != nil {
					t.Fatalf("read %s body: read=%v close=%v", method, readErr, closeErr)
				}
				return resp, body
			}

			getResponse, getBody := request(http.MethodGet)
			headResponse, headBody := request(http.MethodHead)
			if getResponse.StatusCode != mustAtoi(t, fields[6]) || headResponse.StatusCode != getResponse.StatusCode {
				t.Fatalf("GET/HEAD statuses = %d/%d, want %s", getResponse.StatusCode, headResponse.StatusCode, fields[6])
			}
			for _, name := range []string{"Content-Type", "Content-Range", "Accept-Ranges", "Last-Modified", "ETag", "Cache-Control", "Content-Encoding"} {
				if name == "Content-Type" && fields[7] == "@multipart" {
					continue // Go generates a fresh multipart boundary for each request.
				}
				if !slices.Equal(getResponse.Header.Values(name), headResponse.Header.Values(name)) {
					t.Errorf("GET/HEAD %s = %q/%q", name, getResponse.Header.Values(name), headResponse.Header.Values(name))
				}
			}
			if fields[6] != "412" && fields[6] != "416" && fields[7] != "@multipart" && getResponse.ContentLength != headResponse.ContentLength {
				t.Errorf("GET/HEAD Content-Length = %d/%d", getResponse.ContentLength, headResponse.ContentLength)
			}
			if got := serveContentFixtureValue(getResponse.Header.Get("Content-Range")); got != fields[8] {
				t.Errorf("Content-Range = %q, want %q", got, fields[8])
			}
			if got := serveContentFixtureValue(getResponse.Header.Get("Accept-Ranges")); got != fields[9] {
				t.Errorf("Accept-Ranges = %q, want %q", got, fields[9])
			}
			if got := serveContentFixtureValue(getResponse.Header.Get("Last-Modified")); got != fields[10] {
				t.Errorf("Last-Modified = %q, want %q", got, fields[10])
			}
			if fields[7] == "@multipart" {
				for _, response := range []*http.Response{getResponse, headResponse} {
					if !strings.HasPrefix(response.Header.Get("Content-Type"), "multipart/byteranges; boundary=") {
						t.Errorf("multipart Content-Type = %q", response.Header.Get("Content-Type"))
					}
				}
				_, params, err := mime.ParseMediaType(getResponse.Header.Get("Content-Type"))
				if err != nil {
					t.Fatalf("parse multipart Content-Type: %v", err)
				}
				reader := multipart.NewReader(bytes.NewReader(getBody), params["boundary"])
				var parts []string
				for {
					part, err := reader.NextPart()
					if err == io.EOF {
						break
					}
					if err != nil {
						t.Fatalf("read multipart part: %v", err)
					}
					partBody, err := io.ReadAll(part)
					if err != nil {
						t.Fatalf("read multipart part body: %v", err)
					}
					parts = append(parts, part.Header.Get("Content-Range")+"="+string(partBody))
				}
				if got := strings.Join(parts, "~"); got != fields[12] {
					t.Errorf("multipart GET parts = %q, want %q", got, fields[12])
				}
			} else {
				wantBody := fields[12]
				if wantBody == "-" {
					wantBody = ""
				} else {
					wantBody = strings.ReplaceAll(wantBody, "\\n", "\n")
				}
				if string(getBody) != wantBody {
					t.Errorf("GET body = %q, want %q", getBody, wantBody)
				}
			}
			if len(headBody) != 0 {
				t.Errorf("HEAD response body = %q, want empty", headBody)
			}
		})
		edgeCases++
	}
	if edgeCases != 14 {
		t.Fatalf("live ServeContent HEAD edge cases = %d, want 14", edgeCases)
	}
}

func serveContentFixtureOutcome(t *testing.T, fields []string) []string {
	t.Helper()
	content := []byte(nil)
	if fields[1] != "-" {
		content = []byte(fields[1])
	}
	modtime := time.Time{}
	if fields[3] != "-" {
		var err error
		modtime, err = time.Parse(time.RFC1123, fields[3])
		if err != nil {
			t.Fatalf("parse ServeContent fixture modtime %q: %v", fields[3], err)
		}
	}
	request := httptest.NewRequest(fields[0], "http://example.test/content", nil)
	setServeContentFixtureHeaders(t, request.Header, fields[4])
	recorder := httptest.NewRecorder()
	setServeContentFixtureHeaders(t, recorder.Header(), fields[5])
	http.ServeContent(recorder, request, fields[2], modtime, bytes.NewReader(content))
	response := recorder.Result()
	defer response.Body.Close()
	body, err := io.ReadAll(response.Body)
	if err != nil {
		t.Fatalf("read ServeContent oracle body: %v", err)
	}
	contentType := response.Header.Get("Content-Type")
	contentLength := response.Header.Get("Content-Length")
	bodySummary := strings.ReplaceAll(string(body), "\n", "\\n")
	if strings.HasPrefix(contentType, "multipart/byteranges; boundary=") {
		_, params, err := mime.ParseMediaType(contentType)
		if err != nil {
			t.Fatalf("parse multipart ServeContent type %q: %v", contentType, err)
		}
		reader := multipart.NewReader(bytes.NewReader(body), params["boundary"])
		var parts []string
		for {
			part, err := reader.NextPart()
			if err == io.EOF {
				break
			}
			if err != nil {
				t.Fatalf("read multipart ServeContent part: %v", err)
			}
			partBody, err := io.ReadAll(part)
			if err != nil {
				t.Fatalf("read multipart ServeContent part body: %v", err)
			}
			parts = append(parts, part.Header.Get("Content-Range")+"="+string(partBody))
		}
		contentType = "@multipart"
		contentLength = "@multipart"
		bodySummary = strings.Join(parts, "~")
	}
	return []string{
		strconv.Itoa(response.StatusCode),
		serveContentFixtureValue(contentType),
		serveContentFixtureValue(response.Header.Get("Content-Range")),
		serveContentFixtureValue(response.Header.Get("Accept-Ranges")),
		serveContentFixtureValue(response.Header.Get("Last-Modified")),
		serveContentFixtureValue(contentLength),
		serveContentFixtureValue(bodySummary),
	}
}

func setServeContentFixtureHeaders(t *testing.T, header http.Header, encoded string) {
	t.Helper()
	if encoded == "-" {
		return
	}
	for _, field := range strings.Split(encoded, "~") {
		name, value, ok := strings.Cut(field, "=")
		if !ok {
			t.Fatalf("invalid ServeContent fixture header %q", field)
		}
		header.Set(name, value)
	}
}

func serveContentFixtureValue(value string) string {
	if value == "" {
		return "-"
	}
	return value
}

func TestW2SharedNetHTTPServeContentErrorHeadersParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_serve_content_error_headers.tsv", 18, "|")
	t.Setenv("GODEBUG", "httpservecontentkeepheaders=1")
	for line, fields := range rows {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			if fields[0] != "true" {
				t.Fatalf("keep-error-headers = %q, want true", fields[0])
			}
			content := []byte(fields[2])
			modtime := time.Time{}
			if fields[4] != "-" {
				var err error
				modtime, err = time.Parse(time.RFC1123, fields[4])
				if err != nil {
					t.Fatalf("parse modtime %q: %v", fields[4], err)
				}
			}
			server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
				setServeContentFixtureHeaders(t, w.Header(), fields[6])
				http.ServeContent(w, r, fields[3], modtime, bytes.NewReader(content))
			}))
			defer server.Close()

			request, err := http.NewRequest(fields[1], server.URL+"/content", nil)
			if err != nil {
				t.Fatalf("create request: %v", err)
			}
			request.Header.Set("Accept-Encoding", "identity")
			setServeContentFixtureHeaders(t, request.Header, fields[5])
			response, err := server.Client().Do(request)
			if err != nil {
				t.Fatalf("request Go ServeContent oracle: %v", err)
			}
			defer response.Body.Close()
			body, err := io.ReadAll(response.Body)
			if err != nil {
				t.Fatalf("read Go ServeContent error response: %v", err)
			}
			got := []string{
				strconv.Itoa(response.StatusCode), response.Header.Get("Content-Type"),
				response.Header.Get("Content-Range"), response.Header.Get("Content-Encoding"),
				response.Header.Get("ETag"), response.Header.Get("Last-Modified"),
				response.Header.Get("Cache-Control"), response.Header.Get("Content-Length"),
				response.Header.Get("Other-Header"), response.Header.Get("X-Content-Type-Options"),
				strings.ReplaceAll(string(body), "\n", `\n`),
			}
			if want := fields[7:]; !slices.Equal(got, want) {
				t.Fatalf("net/http.ServeContent keep-error-headers = %q, want %q", got, want)
			}
		})
	}
	if len(rows) != 1 {
		t.Fatalf("ServeContent keep-error-headers cases = %d, want 1", len(rows))
	}
}

func TestW2SharedNetHTTPServeMuxPatternParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_servemux_patterns.tsv", 7, "|")
	for line, fields := range rows {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			pattern := fields[0]
			if pattern == "@empty" {
				pattern = ""
			}
			valid, matched, gotValues := serveMuxPatternOutcome(pattern, fields[1], fields[2], fields[3])
			if want := fields[4] == "true"; valid != want {
				t.Fatalf("net/http.ServeMux pattern validity = %t, want %t", valid, want)
			}
			if want := fields[5] == "true"; matched != want {
				t.Fatalf("net/http.ServeMux handler match = %t, want %t", matched, want)
			}
			wantValues := []string(nil)
			if fields[6] != "-" {
				for _, pair := range strings.Split(fields[6], ",") {
					name, value, ok := strings.Cut(pair, "=")
					if !ok {
						t.Fatalf("invalid path-value fixture pair %q", pair)
					}
					if value == "@empty" {
						value = ""
					}
					wantValues = append(wantValues, name, value)
				}
			}
			if !slices.Equal(gotValues, wantValues) {
				t.Fatalf("net/http.ServeMux PathValue pairs = %v, want %v", gotValues, wantValues)
			}
		})
	}
	if len(rows) != 95 {
		t.Fatalf("ServeMux pattern fixture cases = %d, want 95", len(rows))
	}
}

func serveMuxPatternOutcome(pattern, method, host, requestPath string) (valid, matched bool, pathValues []string) {
	defer func() {
		if recover() != nil {
			valid = false
			matched = false
			pathValues = nil
		}
	}()

	mux := http.NewServeMux()
	names := serveMuxPatternWildcardNames(pattern)
	mux.HandleFunc(pattern, func(w http.ResponseWriter, request *http.Request) {
		matched = true
		for _, name := range names {
			pathValues = append(pathValues, name, request.PathValue(name))
		}
	})
	valid = true
	var request *http.Request
	if method == "CONNECT" {
		request = httptest.NewRequest(method, requestPath, nil)
		request.Host = host
	} else {
		request = httptest.NewRequest(method, "http://"+host+requestPath, nil)
	}
	mux.ServeHTTP(httptest.NewRecorder(), request)
	return valid, matched, pathValues
}

func serveMuxPatternWildcardNames(pattern string) []string {
	fields := strings.Fields(pattern)
	if len(fields) == 0 {
		return nil
	}
	path := fields[len(fields)-1]
	if !strings.HasPrefix(path, "/") {
		if slash := strings.IndexByte(path, '/'); slash >= 0 {
			path = path[slash:]
		}
	}
	var names []string
	for _, segment := range strings.Split(path, "/") {
		if len(segment) < 3 || segment[0] != '{' || segment[len(segment)-1] != '}' || segment == "{$}" {
			continue
		}
		name := segment[1 : len(segment)-1]
		name = strings.TrimSuffix(name, "...")
		names = append(names, name)
	}
	return names
}

func TestW2SharedNetHTTPServeMuxRouteSelectionParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_servemux_routes.tsv", 6, "|")
	for line, fields := range rows {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			patterns := strings.Split(fields[0], "~")
			valid, gotIndex, gotValues, gotPattern := serveMuxRoutesOutcome(patterns, fields[1], fields[2], fields[3])
			if !valid {
				t.Fatal("Go net/http.ServeMux rejected a valid, non-conflicting fixture pattern set")
			}
			wantIndex := -1
			if fields[4] != "-" {
				wantIndex = mustAtoi(t, fields[4])
			}
			if gotIndex != wantIndex {
				t.Fatalf("net/http.ServeMux selected pattern %d, want %d", gotIndex, wantIndex)
			}
			wantPattern := ""
			if wantIndex >= 0 {
				wantPattern = patterns[wantIndex]
			}
			if gotPattern != wantPattern {
				t.Fatalf("net/http.Request.Pattern = %q, want %q", gotPattern, wantPattern)
			}
			wantValues := []string(nil)
			if fields[5] != "-" {
				for _, pair := range strings.Split(fields[5], ",") {
					name, value, ok := strings.Cut(pair, "=")
					if !ok {
						t.Fatalf("invalid route-selection PathValue pair %q", pair)
					}
					wantValues = append(wantValues, name, value)
				}
			}
			if !slices.Equal(gotValues, wantValues) {
				t.Fatalf("net/http.ServeMux selected PathValues = %v, want %v", gotValues, wantValues)
			}
		})
	}
	if len(rows) != 12 {
		t.Fatalf("ServeMux route-selection fixture cases = %d, want 12", len(rows))
	}
}

func TestW2SharedNetHTTPSetPathValueParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_set_path_value.tsv", 12, "|")
	for line, fields := range rows {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			var matched bool
			var afterFirst, afterSecond string
			apply := func(request *http.Request) {
				if fields[4] != "@none" {
					request.SetPathValue(fields[4], fields[5])
				}
				afterFirst = request.PathValue(fields[8])
				if fields[6] != "@none" {
					request.SetPathValue(fields[6], fields[7])
				}
				afterSecond = request.PathValue(fields[8])
			}

			if fields[0] == "-" {
				apply(&http.Request{})
			} else {
				mux := http.NewServeMux()
				mux.HandleFunc(fields[0], func(_ http.ResponseWriter, request *http.Request) {
					matched = true
					apply(request)
				})
				request := httptest.NewRequest(fields[1], "http://"+fields[2]+fields[3], nil)
				mux.ServeHTTP(httptest.NewRecorder(), request)
			}

			if want := fields[11] == "true"; matched != want {
				t.Fatalf("net/http.ServeMux match = %t, want %t", matched, want)
			}
			if afterFirst != fields[9] || afterSecond != fields[10] {
				t.Fatalf("net/http.Request.SetPathValue probes = %q, %q; want %q, %q", afterFirst, afterSecond, fields[9], fields[10])
			}
		})
	}
	if len(rows) != 7 {
		t.Fatalf("SetPathValue fixture cases = %d, want 7", len(rows))
	}
}

func serveMuxRoutesOutcome(patterns []string, method, host, requestPath string) (valid bool, routeIndex int, pathValues []string, selectedPattern string) {
	routeIndex = -1
	defer func() {
		if recover() != nil {
			valid = false
			routeIndex = -1
			pathValues = nil
			selectedPattern = ""
		}
	}()

	mux := http.NewServeMux()
	for index, pattern := range patterns {
		handlerIndex := index
		names := serveMuxPatternWildcardNames(pattern)
		mux.HandleFunc(pattern, func(w http.ResponseWriter, request *http.Request) {
			routeIndex = handlerIndex
			selectedPattern = request.Pattern
			for _, name := range names {
				pathValues = append(pathValues, name, request.PathValue(name))
			}
		})
	}
	valid = true
	request := httptest.NewRequest(method, "http://"+host+requestPath, nil)
	mux.ServeHTTP(httptest.NewRecorder(), request)
	return valid, routeIndex, pathValues, selectedPattern
}

func TestW2SharedNetHTTPServeMuxMethodParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_servemux_methods.tsv", 6, "|")
	for line, fields := range rows {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			patterns := strings.Split(fields[0], "~")
			status, allow := serveMuxMethodOutcome(patterns, fields[1], fields[2], fields[3])
			if want := mustAtoi(t, fields[4]); status != want {
				t.Fatalf("net/http.ServeMux status = %d, want %d", status, want)
			}
			wantAllow := fields[5]
			if wantAllow == "-" {
				wantAllow = ""
			}
			if allow != wantAllow {
				t.Fatalf("net/http.ServeMux Allow = %q, want %q", allow, wantAllow)
			}
		})
	}
	if len(rows) != 8 {
		t.Fatalf("ServeMux method fixture cases = %d, want 8", len(rows))
	}
}

func serveMuxMethodOutcome(patterns []string, method, host, requestPath string) (int, string) {
	mux := http.NewServeMux()
	for _, pattern := range patterns {
		mux.HandleFunc(pattern, func(w http.ResponseWriter, _ *http.Request) {
			w.WriteHeader(http.StatusNoContent)
		})
	}
	recorder := httptest.NewRecorder()
	request := httptest.NewRequest(method, "http://"+host+requestPath, nil)
	mux.ServeHTTP(recorder, request)
	return recorder.Code, recorder.Header().Get("Allow")
}

func TestW2SharedNetHTTPServeMuxConflictParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_servemux_conflicts.tsv", 2, "|")
	for line, fields := range rows {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			patterns := strings.Split(fields[0], "~")
			if got, want := serveMuxPatternsValid(patterns), fields[1] == "true"; got != want {
				t.Fatalf("net/http.ServeMux accepts pattern set = %t, want %t", got, want)
			}
		})
	}
	if len(rows) != 30 {
		t.Fatalf("ServeMux conflict fixture cases = %d, want 30", len(rows))
	}
}

func TestW2SharedNetHTTPServeMuxRedirectParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_servemux_redirects.tsv", 6, "|")
	for line, fields := range rows {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			patterns := []string(nil)
			if fields[0] != "-" {
				patterns = strings.Split(fields[0], "~")
			}
			status, location := serveMuxRedirectOutcome(patterns, fields[1], fields[2], fields[3])
			if want := mustAtoi(t, fields[4]); status != want {
				t.Errorf("net/http.ServeMux status = %d, want %d (location %q)", status, want, location)
			}
			wantLocation := fields[5]
			if wantLocation == "-" {
				wantLocation = ""
			}
			if location != wantLocation {
				t.Errorf("net/http.ServeMux Location = %q, want %q", location, wantLocation)
			}
		})
	}
	if len(rows) != 47 {
		t.Fatalf("ServeMux redirect fixture cases = %d, want 47", len(rows))
	}
}

func serveMuxRedirectOutcome(patterns []string, method, host, requestTarget string) (int, string) {
	mux := http.NewServeMux()
	for _, pattern := range patterns {
		mux.HandleFunc(pattern, func(w http.ResponseWriter, _ *http.Request) {
			w.WriteHeader(http.StatusNoContent)
		})
	}
	recorder := httptest.NewRecorder()
	var request *http.Request
	if method == "CONNECT" {
		if requestTarget == "@empty" {
			request = &http.Request{Method: method, Host: host, URL: &url.URL{}}
		} else {
			request = httptest.NewRequest(method, requestTarget, nil)
			request.Host = host
		}
	} else {
		request = httptest.NewRequest(method, "http://"+host+requestTarget, nil)
	}
	mux.ServeHTTP(recorder, request)
	return recorder.Code, recorder.Header().Get("Location")
}

func serveMuxPatternsValid(patterns []string) (valid bool) {
	defer func() {
		if recover() != nil {
			valid = false
		}
	}()
	mux := http.NewServeMux()
	for _, pattern := range patterns {
		mux.HandleFunc(pattern, func(http.ResponseWriter, *http.Request) {})
	}
	return true
}

func TestW2SharedNetHTTPDetectContentTypeParity(t *testing.T) {
	caseCount := 0
	for line, fields := range readDelimitedParityRows(t, "net_http_detect_content_type.tsv", 2, "|") {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			data, err := strconv.Unquote(fields[0])
			if err != nil {
				t.Fatalf("decode sniff fixture string: %v", err)
			}
			if got := http.DetectContentType([]byte(data)); got != fields[1] {
				t.Fatalf("DetectContentType(%q) = %q, want %q", data, got, fields[1])
			}
		})
		caseCount++
	}
	if caseCount != 50 {
		t.Fatalf("DetectContentType fixture cases = %d, want 50", caseCount)
	}

	data := []byte(strings.Repeat("A", 512) + "\x89PNG\r\n\x1a\n")
	if got := http.DetectContentType(data); got != "text/plain; charset=utf-8" {
		t.Fatalf("DetectContentType beyond 512-byte limit = %q, want text/plain", got)
	}
}

type w2SniffByteAtATimeReader struct {
	data []byte
}

func (r *w2SniffByteAtATimeReader) Read(p []byte) (int, error) {
	if len(p) == 0 {
		return 0, nil
	}
	if len(r.data) == 0 {
		return 0, io.EOF
	}
	p[0] = r.data[0]
	r.data = r.data[1:]
	return 1, nil
}

func TestW2SharedNetHTTPContentTypeSniffBoundaries(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_content_type_boundaries.tsv", 8, "|")
	type testCase struct {
		name, responseType string
		body               []byte
	}
	cases := make([]testCase, 0, len(rows))
	for line, fields := range rows {
		prefixCount, err := strconv.Atoi(fields[2])
		if err != nil || prefixCount < 0 {
			t.Fatalf("fixture row %d has invalid prefix length %q", line+1, fields[2])
		}
		middle, err := strconv.Unquote(fields[3])
		if err != nil {
			t.Fatalf("fixture row %d has invalid middle: %v", line+1, err)
		}
		prefixByte := byte('A')
		if fields[1] == "space" {
			prefixByte = ' '
		} else if fields[1] != "A" {
			t.Fatalf("fixture row %d has unknown prefix byte %q", line+1, fields[1])
		}
		suffixCount, err := strconv.Atoi(fields[5])
		if err != nil || suffixCount < 0 || (fields[4] != "A" && fields[4] != "space") {
			t.Fatalf("fixture row %d has invalid suffix specification", line+1)
		}
		suffixByte := byte('A')
		if fields[4] == "space" {
			suffixByte = ' '
		}
		body := append(bytes.Repeat([]byte{prefixByte}, prefixCount), []byte(middle)...)
		body = append(body, bytes.Repeat([]byte{suffixByte}, suffixCount)...)
		if got := http.DetectContentType(body); got != fields[6] {
			t.Errorf("fixture row %d DetectContentType(%q) = %q, want %q", line+1, fields[0], got, fields[6])
		}
		cases = append(cases, testCase{name: fields[0], responseType: fields[7], body: body})
	}
	if len(cases) != 13 {
		t.Fatalf("content-type boundary fixture cases = %d, want 13", len(cases))
	}

	type readerOnly struct{ io.Reader }
	modes := []string{"write", "bytewise", "copy-buffer", "copy-reader", "copy-one-byte-reader"}
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		index, err := strconv.Atoi(r.URL.Query().Get("case"))
		if err != nil || index < 0 || index >= len(cases) {
			http.Error(w, "bad sniff case", http.StatusBadRequest)
			return
		}
		body := cases[index].body
		switch r.URL.Query().Get("mode") {
		case "write":
			_, _ = w.Write(body)
		case "bytewise":
			for _, b := range body {
				_, _ = w.Write([]byte{b})
			}
		case "copy-buffer":
			_, _ = io.Copy(w, bytes.NewBuffer(body))
		case "copy-reader":
			_, _ = io.Copy(w, readerOnly{bytes.NewBuffer(body)})
		case "copy-one-byte-reader":
			_, _ = io.Copy(w, &w2SniffByteAtATimeReader{data: bytes.Clone(body)})
		default:
			http.Error(w, "bad write mode", http.StatusBadRequest)
		}
	}))
	defer server.Close()

	client := server.Client()
	for index, testCase := range cases {
		for _, mode := range modes {
			response, err := client.Get(fmt.Sprintf("%s/?case=%d&mode=%s", server.URL, index, mode))
			if err != nil {
				t.Fatalf("GET %s via %s: %v", testCase.name, mode, err)
			}
			body, readErr := io.ReadAll(response.Body)
			closeErr := response.Body.Close()
			if readErr != nil || closeErr != nil {
				t.Fatalf("read %s via %s: read=%v close=%v", testCase.name, mode, readErr, closeErr)
			}
			want := testCase.responseType
			if want == "@none@" {
				want = ""
			}
			if got := response.Header.Get("Content-Type"); got != want {
				t.Errorf("%s via %s Content-Type = %q, want %q", testCase.name, mode, got, want)
			}
			if want == "" {
				if _, present := response.Header["Content-Type"]; present {
					t.Errorf("%s via %s unexpectedly has Content-Type: %#v", testCase.name, mode, response.Header["Content-Type"])
				}
			}
			if !bytes.Equal(body, testCase.body) {
				t.Errorf("%s via %s response body = %q, want %q", testCase.name, mode, body, testCase.body)
			}
		}
	}
}

func TestW2SharedNetHTTPResponseWriterContentTypeParity(t *testing.T) {
	type sniffCase struct {
		body []byte
		want string
	}
	rows := readDelimitedParityRows(t, "net_http_detect_content_type.tsv", 2, "|")
	cases := make([]sniffCase, 0, len(rows))
	for line, fields := range rows {
		body, err := strconv.Unquote(fields[0])
		if err != nil {
			t.Fatalf("decode response sniff fixture row %d: %v", line+1, err)
		}
		want := fields[1]
		if len(body) == 0 {
			want = ""
		}
		cases = append(cases, sniffCase{body: []byte(body), want: want})
	}
	if len(cases) != 50 {
		t.Fatalf("response sniff fixture cases = %d, want 50", len(cases))
	}
	encodingRows := readDelimitedParityRows(t, "net_http_content_encoding_sniff.tsv", 4, "|")
	if len(encodingRows) != 5 {
		t.Fatalf("Content-Encoding sniff cases = %d, want 5", len(encodingRows))
	}

	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, request *http.Request) {
		if request.URL.Path == "/content-encoding-sniff" {
			index, err := strconv.Atoi(request.URL.Query().Get("i"))
			if err != nil || index < 0 || index >= len(encodingRows) {
				http.Error(w, "bad content-encoding case", http.StatusBadRequest)
				return
			}
			fields := encodingRows[index]
			if fields[1] != "@none@" {
				value := fields[1]
				if value == "@empty@" {
					value = ""
				}
				w.Header().Set("Content-Encoding", value)
			}
			body, err := strconv.Unquote(fields[2])
			if err != nil {
				http.Error(w, "bad content-encoding body", http.StatusBadRequest)
				return
			}
			_, _ = w.Write([]byte(body))
			return
		}
		if request.URL.Path == "/explicit-empty-content-type" {
			w.Header()["Content-Type"] = []string{""}
			_, _ = w.Write([]byte("<html><body>explicit empty</body></html>"))
			return
		}
		if request.URL.Path == "/sniff-limit" {
			body := append(bytes.Repeat([]byte{'A'}, 512), []byte("\x89PNG\r\n\x1a\n")...)
			_, _ = w.Write(body)
			return
		}
		if request.URL.Path == "/bodyless" {
			status, err := strconv.Atoi(request.URL.Query().Get("status"))
			if err != nil || (status != http.StatusNoContent && status != http.StatusNotModified) {
				http.Error(w, "bad bodyless status", http.StatusBadRequest)
				return
			}
			w.WriteHeader(status)
			_, _ = w.Write([]byte("<html><body>must be suppressed</body></html>"))
			return
		}
		if request.URL.Path == "/bodyless-explicit-content-type" {
			w.Header().Set("Content-Type", "foo/bar")
			w.WriteHeader(http.StatusNoContent)
			return
		}
		index, err := strconv.Atoi(request.URL.Query().Get("i"))
		if err != nil || index < 0 || index >= len(cases) {
			http.Error(w, "bad case index", http.StatusBadRequest)
			return
		}
		_, _ = w.Write(cases[index].body)
	}))
	defer server.Close()

	for index, testCase := range cases {
		response, err := http.Get(fmt.Sprintf("%s/?i=%d", server.URL, index))
		if err != nil {
			t.Fatalf("GET response sniff case %d: %v", index, err)
		}
		body, readErr := io.ReadAll(response.Body)
		closeErr := response.Body.Close()
		if readErr != nil || closeErr != nil {
			t.Fatalf("read response sniff case %d: read=%v close=%v", index, readErr, closeErr)
		}
		if got := response.Header.Get("Content-Type"); got != testCase.want {
			t.Errorf("response Content-Type case %d = %q, want %q", index, got, testCase.want)
		}
		if !bytes.Equal(body, testCase.body) {
			t.Errorf("response body case %d = %q, want %q", index, body, testCase.body)
		}
	}

	limitBody := append(bytes.Repeat([]byte{'A'}, 512), []byte("\x89PNG\r\n\x1a\n")...)
	response, err := http.Get(server.URL + "/sniff-limit")
	if err != nil {
		t.Fatalf("GET response sniff cutoff case: %v", err)
	}
	body, readErr := io.ReadAll(response.Body)
	closeErr := response.Body.Close()
	if readErr != nil || closeErr != nil {
		t.Fatalf("read response sniff cutoff: read=%v close=%v", readErr, closeErr)
	}
	if got := response.Header.Get("Content-Type"); got != "text/plain; charset=utf-8" {
		t.Fatalf("response sniff cutoff Content-Type = %q, want text/plain; charset=utf-8", got)
	}
	if !bytes.Equal(body, limitBody) {
		t.Fatalf("response sniff cutoff body length = %d, want %d", len(body), len(limitBody))
	}

	for _, status := range []int{http.StatusNoContent, http.StatusNotModified} {
		response, err := http.Get(fmt.Sprintf("%s/bodyless?status=%d", server.URL, status))
		if err != nil {
			t.Fatalf("GET bodyless status %d: %v", status, err)
		}
		body, readErr := io.ReadAll(response.Body)
		closeErr := response.Body.Close()
		if readErr != nil || closeErr != nil {
			t.Fatalf("read bodyless status %d: read=%v close=%v", status, readErr, closeErr)
		}
		if response.StatusCode != status || len(body) != 0 || response.Header.Get("Content-Type") != "" {
			t.Fatalf("bodyless status %d = status %d, body %q, Content-Type %q", status, response.StatusCode, body, response.Header.Get("Content-Type"))
		}
		if _, present := response.Header["Content-Length"]; present {
			t.Fatalf("bodyless status %d unexpectedly has Content-Length", status)
		}
	}

	response, err = http.Get(server.URL + "/bodyless-explicit-content-type")
	if err != nil {
		t.Fatalf("GET bodyless explicit Content-Type: %v", err)
	}
	body, readErr = io.ReadAll(response.Body)
	closeErr = response.Body.Close()
	if readErr != nil || closeErr != nil {
		t.Fatalf("read bodyless explicit Content-Type: read=%v close=%v", readErr, closeErr)
	}
	if response.StatusCode != http.StatusNoContent || len(body) != 0 || response.Header.Get("Content-Type") != "foo/bar" {
		t.Fatalf("bodyless explicit Content-Type = status %d, body %q, Content-Type %q", response.StatusCode, body, response.Header.Get("Content-Type"))
	}
	if _, present := response.Header["Content-Length"]; present {
		t.Fatal("bodyless explicit Content-Type unexpectedly has Content-Length")
	}

	response, err = http.Get(server.URL + "/explicit-empty-content-type")
	if err != nil {
		t.Fatalf("GET explicit-empty Content-Type case: %v", err)
	}
	body, readErr = io.ReadAll(response.Body)
	closeErr = response.Body.Close()
	if readErr != nil || closeErr != nil {
		t.Fatalf("read explicit-empty Content-Type response: read=%v close=%v", readErr, closeErr)
	}
	values, present := response.Header["Content-Type"]
	if !present || !slices.Equal(values, []string{""}) {
		t.Fatalf("explicit-empty Content-Type = %q (present=%t), want one present empty value", values, present)
	}
	if got, want := string(body), "<html><body>explicit empty</body></html>"; got != want {
		t.Fatalf("explicit-empty Content-Type body = %q, want %q", got, want)
	}

	for index, fields := range encodingRows {
		body, err := strconv.Unquote(fields[2])
		if err != nil {
			t.Fatalf("decode Content-Encoding sniff body row %d: %v", index+1, err)
		}
		response, err := http.Get(fmt.Sprintf("%s/content-encoding-sniff?i=%d", server.URL, index))
		if err != nil {
			t.Fatalf("GET Content-Encoding sniff row %d: %v", index+1, err)
		}
		responseBody, readErr := io.ReadAll(response.Body)
		closeErr := response.Body.Close()
		if readErr != nil || closeErr != nil {
			t.Fatalf("read Content-Encoding sniff row %d: read=%v close=%v", index+1, readErr, closeErr)
		}
		wantEncoding := fields[1]
		wantEncodingPresent := wantEncoding != "@none@"
		if wantEncoding == "@none@" || wantEncoding == "@empty@" {
			wantEncoding = ""
		}
		gotEncoding, gotEncodingPresent := response.Header["Content-Encoding"]
		if gotEncodingPresent != wantEncodingPresent || (gotEncodingPresent && !slices.Equal(gotEncoding, []string{wantEncoding})) {
			t.Errorf("Content-Encoding row %d = %q (present=%t), want %q (present=%t)", index+1, gotEncoding, gotEncodingPresent, wantEncoding, wantEncodingPresent)
		}
		wantContentType := fields[3]
		if wantContentType == "@none@" {
			wantContentType = ""
		}
		if got := response.Header.Get("Content-Type"); got != wantContentType {
			t.Errorf("Content-Type row %d = %q, want %q", index+1, got, wantContentType)
		}
		if !bytes.Equal(responseBody, []byte(body)) {
			t.Errorf("body row %d = %q, want %q", index+1, responseBody, body)
		}
	}
}

func TestW2SharedNetHTTPErrorParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_error_parity.tsv", 8, "|")
	for line, fields := range rows {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			status := mustAtoi(t, fields[0])
			message := strings.ReplaceAll(fields[1], "@NL@", "\n")
			server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
				for index, name := range []string{"Content-Length", "Content-Type", "X-Content-Type-Options", "Other", "Content-Encoding"} {
					value := fields[index+2]
					if value != "@none@" {
						w.Header().Set(name, value)
					}
				}
				http.Error(w, message, status)
			}))
			defer server.Close()

			transport := &http.Transport{DisableCompression: true}
			client := &http.Client{Transport: transport}
			defer transport.CloseIdleConnections()
			request, err := http.NewRequest(fields[7], server.URL, nil)
			if err != nil {
				t.Fatalf("create %s error-fixture request: %v", fields[7], err)
			}
			response, err := client.Do(request)
			if err != nil {
				t.Fatalf("send error-fixture request: %v", err)
			}
			defer response.Body.Close()
			body, err := io.ReadAll(response.Body)
			if err != nil {
				t.Fatalf("read error response: %v", err)
			}

			wantBody := message + "\n"
			wantWireBody := wantBody
			wantLength := len(wantBody)
			if fields[7] == http.MethodHead {
				wantWireBody = ""
			} else if status == http.StatusNoContent {
				wantWireBody = ""
				wantLength = 0
			}
			if response.StatusCode != status || string(body) != wantWireBody {
				t.Fatalf("http.Error response = status %d, body %q; want %d, %q", response.StatusCode, body, status, wantWireBody)
			}
			if got := response.Header.Get("Content-Type"); got != "text/plain; charset=utf-8" {
				t.Fatalf("Content-Type = %q, want text/plain; charset=utf-8", got)
			}
			if got := response.Header.Get("X-Content-Type-Options"); got != "nosniff" {
				t.Fatalf("X-Content-Type-Options = %q, want nosniff", got)
			}
			if got := response.Header.Get("Other"); got != optionalErrorHeader(fields[5]) {
				t.Fatalf("Other = %q, want %q", got, optionalErrorHeader(fields[5]))
			}
			if got := response.Header.Get("Content-Encoding"); got != optionalErrorHeader(fields[6]) {
				t.Fatalf("Content-Encoding = %q, want %q", got, optionalErrorHeader(fields[6]))
			}
			if response.ContentLength != int64(wantLength) {
				t.Fatalf("Content-Length = %d, want %d", response.ContentLength, wantLength)
			}
		})
	}
}

func TestW2SharedNetHTTPTransferEncodingResponseParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_transfer_encoding_response.tsv", 6, "|")
	if len(rows) != 6 {
		t.Fatalf("shared Transfer-Encoding response cases = %d, want 6", len(rows))
	}
	for line, fields := range rows {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			body := []byte(fields[3])
			wantBody, err := strconv.Unquote(fields[5])
			if err != nil {
				t.Fatalf("unquote expected Transfer-Encoding body: %v", err)
			}
			server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
				w.Header().Set("Transfer-Encoding", fields[2])
				status, _ := strconv.Atoi(fields[1])
				if status != http.StatusOK {
					w.WriteHeader(status)
				}
				_, _ = w.Write(body)
			}))
			defer server.Close()

			conn, err := net.Dial("tcp", server.Listener.Addr().String())
			if err != nil {
				t.Fatalf("dial net/http response fixture: %v", err)
			}
			defer conn.Close()
			if err := conn.SetDeadline(time.Now().Add(5 * time.Second)); err != nil {
				t.Fatalf("set response fixture deadline: %v", err)
			}
			if _, err := io.WriteString(conn, fields[0]+" / HTTP/1.1\r\nHost: example.test\r\nConnection: close\r\n\r\n"); err != nil {
				t.Fatalf("write raw response fixture request: %v", err)
			}

			reader := bufio.NewReader(conn)
			var headers strings.Builder
			for {
				line, err := reader.ReadString('\n')
				if err != nil {
					t.Fatalf("read raw response headers: %v", err)
				}
				if line == "\r\n" {
					break
				}
				headers.WriteString(line)
			}
			var transferEncodings []string
			for _, headerLine := range strings.Split(headers.String(), "\r\n") {
				name, value, ok := strings.Cut(headerLine, ":")
				if ok && strings.EqualFold(name, "Transfer-Encoding") {
					transferEncodings = append(transferEncodings, strings.TrimSpace(value))
				}
			}
			var wantTransferEncodings []string
			if fields[4] != "-" {
				wantTransferEncodings = strings.Split(fields[4], ",")
			}
			if !slices.Equal(transferEncodings, wantTransferEncodings) {
				t.Errorf("Transfer-Encoding values = %q, want %q; headers: %s", transferEncodings, wantTransferEncodings, headers.String())
			}
			for _, forbidden := range []string{"Content-Length:", "Content-Type:"} {
				if strings.Contains(strings.ToLower(headers.String()), strings.ToLower(forbidden)) {
					t.Errorf("%s status %s Transfer-Encoding %q response unexpectedly contains %s: %s", fields[0], fields[1], fields[2], forbidden, headers.String())
				}
			}
			responseBody, err := io.ReadAll(reader)
			if err != nil {
				t.Fatalf("read raw Transfer-Encoding response body: %v", err)
			}
			if string(responseBody) != wantBody {
				t.Errorf("raw Transfer-Encoding response body = %q, want %q", responseBody, wantBody)
			}
		})
	}
}

func TestW2SharedNetHTTPIdentityResponseParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_identity_response.tsv", 4, "|")
	if len(rows) != 2 {
		t.Fatalf("shared identity response cases = %d, want 2", len(rows))
	}
	for line, fields := range rows {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
				w.Header().Set("Content-Length", fields[1])
				transferEncoding := fields[0]
				if transferEncoding == "@empty" {
					transferEncoding = ""
				}
				w.Header().Set("Transfer-Encoding", transferEncoding)
				_, _ = io.WriteString(w, fields[2])
			}))
			defer server.Close()

			response, err := server.Client().Get(server.URL)
			if err != nil {
				t.Fatalf("request live net/http identity response: %v", err)
			}
			defer response.Body.Close()
			if len(response.TransferEncoding) != 0 {
				t.Errorf("TransferEncoding = %v, want no transfer coding", response.TransferEncoding)
			}
			if response.ContentLength != 3 || response.Header.Get("Content-Length") != "3" {
				t.Errorf("Content-Length = %d (%q), want 3", response.ContentLength, response.Header.Get("Content-Length"))
			}
			wantContentType := fields[3]
			if wantContentType == "-" {
				wantContentType = ""
			}
			if got := response.Header.Get("Content-Type"); got != wantContentType {
				t.Errorf("Content-Type = %q, want %q", got, wantContentType)
			}
			body, err := io.ReadAll(response.Body)
			if err != nil {
				t.Fatalf("read identity response body: %v", err)
			}
			if string(body) != fields[2] {
				t.Errorf("body = %q, want %q", body, fields[2])
			}
		})
	}
}

func TestW2SharedNetHTTPContentLengthZeroParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_content_length_zero.tsv", 2, "|")
	if len(rows) != 2 {
		t.Fatalf("shared empty-response framing cases = %d, want 2", len(rows))
	}
	server := httptest.NewServer(http.HandlerFunc(func(http.ResponseWriter, *http.Request) {}))
	defer server.Close()

	for line, fields := range rows {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			conn, err := net.Dial("tcp", server.Listener.Addr().String())
			if err != nil {
				t.Fatalf("dial empty-response fixture: %v", err)
			}
			defer conn.Close()
			if err := conn.SetDeadline(time.Now().Add(5 * time.Second)); err != nil {
				t.Fatalf("set empty-response deadline: %v", err)
			}
			request := "GET / " + fields[0] + "\r\nConnection: keep-alive\r\nHost: foo\r\n\r\n"
			if _, err := io.WriteString(conn, request); err != nil {
				t.Fatalf("write empty-response request: %v", err)
			}

			reader := bufio.NewReader(conn)
			var headers strings.Builder
			for {
				line, err := reader.ReadString('\n')
				if err != nil {
					t.Fatalf("read empty-response headers: %v", err)
				}
				if line == "\r\n" {
					break
				}
				headers.WriteString(line)
			}
			if !strings.Contains(headers.String(), "Content-Length: 0\r\n") {
				t.Errorf("%s empty response headers lack Content-Length: 0: %s", fields[0], headers.String())
			}
			if strings.Contains(strings.ToLower(headers.String()), "transfer-encoding:") {
				t.Errorf("%s empty response unexpectedly has Transfer-Encoding: %s", fields[0], headers.String())
			}
		})
	}
}

func TestW2SharedNetHTTPDisableContentLengthParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_disable_content_length.tsv", 7, "|")
	if len(rows) != 5 {
		t.Fatalf("shared disabled Content-Length response cases = %d, want 5", len(rows))
	}
	for line, fields := range rows {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			minor := mustAtoi(t, fields[1])
			status := mustAtoi(t, fields[2])
			body := fields[3]
			if body == "@empty" {
				body = ""
			}
			server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
				w.Header()["Content-Length"] = nil
				if status != http.StatusOK {
					w.WriteHeader(status)
				}
				_, _ = io.WriteString(w, body)
			}))
			defer server.Close()

			var response *http.Response
			var err error
			if minor == 0 {
				conn, err := net.Dial("tcp", server.Listener.Addr().String())
				if err != nil {
					t.Fatalf("dial HTTP/1.0 disabled-length oracle: %v", err)
				}
				defer conn.Close()
				if err := conn.SetDeadline(time.Now().Add(5 * time.Second)); err != nil {
					t.Fatalf("set HTTP/1.0 disabled-length deadline: %v", err)
				}
				if _, err := io.WriteString(conn, "GET / HTTP/1.0\r\nHost: example.test\r\n\r\n"); err != nil {
					t.Fatalf("write HTTP/1.0 disabled-length request: %v", err)
				}
				request := &http.Request{Method: fields[0], ProtoMajor: 1, ProtoMinor: 0}
				response, err = http.ReadResponse(bufio.NewReader(conn), request)
			} else {
				request, err := http.NewRequest(fields[0], server.URL, nil)
				if err != nil {
					t.Fatalf("create disabled-length request: %v", err)
				}
				response, err = server.Client().Do(request)
			}
			if err != nil {
				t.Fatalf("request live net/http disabled-length response: %v", err)
			}
			defer response.Body.Close()
			if response.StatusCode != status {
				t.Errorf("status = %d, want %d", response.StatusCode, status)
			}
			if _, present := response.Header["Content-Length"]; present {
				t.Errorf("Content-Length unexpectedly present: %q", response.Header["Content-Length"])
			}
			wantTransferEncoding := []string(nil)
			if fields[5] != "-" {
				wantTransferEncoding = []string{fields[5]}
			}
			if fields[5] == "chunked" && response.ContentLength != -1 {
				t.Errorf("chunked response ContentLength = %d, want -1", response.ContentLength)
			}
			if !slices.Equal(response.TransferEncoding, wantTransferEncoding) {
				t.Errorf("TransferEncoding = %q, want %q", response.TransferEncoding, wantTransferEncoding)
			}
			wantContentType := fields[4]
			if wantContentType == "-" {
				wantContentType = ""
			}
			if got := response.Header.Get("Content-Type"); got != wantContentType {
				t.Errorf("Content-Type = %q, want %q", got, wantContentType)
			}
			got, err := io.ReadAll(response.Body)
			if err != nil {
				t.Fatalf("read disabled-length response: %v", err)
			}
			wantBody := body
			if fields[0] == http.MethodHead || status == http.StatusNoContent {
				wantBody = ""
			}
			if string(got) != wantBody {
				t.Errorf("body = %q, want %q", got, wantBody)
			}
		})
	}
}

func TestW2SharedNetHTTPServerRequestStatusParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_server_request_status.tsv", 4, "|")
	if len(rows) != 96 {
		t.Fatalf("shared server request status cases = %d, want 96", len(rows))
	}
	connectRequests := make(chan [4]string, 1)
	absoluteRequests := make(chan [3]string, 1)
	uriFallbackRequests := make(chan [6]string, 4)
	oddHostRequests := make(chan [2]string, 1)
	notifyRequests := make(chan [3]string, 1)
	priRequests := make(chan [5]string, 1)
	queryRequests := make(chan [4]string, 1)
	http10TransferRequests := make(chan [5]string, 1)
	chunkedContentLengthRequests := make(chan [5]string, 1)
	lfLineEndingRequests := make(chan [8]string, 1)
	lfBodyRequests := make(chan [3]string, 1)
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, request *http.Request) {
		if request.Method == http.MethodConnect {
			connectRequests <- [4]string{request.Method, request.RequestURI, request.Host, request.Header.Get("X-Request-Test")}
		}
		if request.RequestURI == "http://url.example/path?q=1" {
			absoluteRequests <- [3]string{request.Method, request.RequestURI, request.Host}
		}
		if request.RequestURI == "http:opaque?x=1" ||
			request.RequestURI == "http:/path?x=1" ||
			request.RequestURI == "http:///path?x=1" ||
			request.RequestURI == "http://user@/path?x=1" {
			uriFallbackRequests <- [6]string{
				request.RequestURI,
				request.Host,
				request.UserAgent(),
				request.URL.Opaque,
				request.URL.Path,
				strconv.FormatBool(request.URL.OmitHost),
			}
		}
		if request.RequestURI == "/host-unusual" || request.RequestURI == "/host-single" {
			oddHostRequests <- [2]string{request.Method, request.Host}
		}
		if request.Method == "NOTIFY" {
			notifyRequests <- [3]string{request.Method, request.RequestURI, request.Host}
		}
		if request.Method == "PRI" {
			priRequests <- [5]string{request.Method, request.RequestURI, request.Proto, request.Host, strconv.FormatBool(request.Close)}
		}
		if strings.Contains(request.RequestURI, "bad=%ZZ&good=query") {
			err := request.ParseForm()
			queryRequests <- [4]string{request.Method, request.RequestURI, request.Form.Get("good"), strconv.FormatBool(err == nil)}
		}
		if strings.Contains(request.URL.Path, "http10") {
			_, hasTransferEncoding := request.Header["Transfer-Encoding"]
			http10TransferRequests <- [5]string{
				request.Proto,
				strconv.FormatInt(request.ContentLength, 10),
				strings.Join(request.TransferEncoding, ","),
				strconv.FormatBool(hasTransferEncoding),
				request.Header.Get("Transfer-Encoding"),
			}
		}
		if request.URL.Path == "/transfer-chunked-content-length-http11" {
			_, hasContentLength := request.Header["Content-Length"]
			_, hasTransferEncoding := request.Header["Transfer-Encoding"]
			chunkedContentLengthRequests <- [5]string{
				strconv.FormatInt(request.ContentLength, 10),
				strings.Join(request.TransferEncoding, ","),
				strconv.FormatBool(hasContentLength),
				strconv.FormatBool(hasTransferEncoding),
				request.Header.Get("Content-Length"),
			}
		}
		if request.URL.Path == "/lf-only" {
			_, hasHost := request.Header["Host"]
			cookieValue := ""
			if cookie, err := request.Cookie("sid"); err == nil {
				cookieValue = cookie.Value
			}
			lfLineEndingRequests <- [8]string{
				request.Method,
				request.RequestURI,
				request.Proto,
				request.Host,
				request.UserAgent(),
				request.Header.Get("X-Request-Test"),
				cookieValue,
				strconv.FormatBool(hasHost),
			}
		}
		if request.URL.Path == "/lf-body" {
			body, err := io.ReadAll(request.Body)
			if err != nil {
				t.Errorf("read LF-only request body: %v", err)
			}
			lfBodyRequests <- [3]string{string(body), strconv.FormatInt(request.ContentLength, 10), request.Proto}
		}
		w.WriteHeader(http.StatusOK)
	}))
	defer server.Close()
	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			requestText := decodeResponseHeaderFixtureEscapes(fields[1])
			switch fields[1] {
			case "@oversize":
				requestText = "GET / HTTP/1.1\r\nHost: foo\r\nFoo: " + strings.Repeat("x", 1<<21) + "\r\n\r\n"
			case "@large-header":
				requestText = "GET / HTTP/1.1\r\nHost: foo\r\nX-Large: " + strings.Repeat("x", 9000) + "\r\n\r\n"
			case "@many-headers":
				var request strings.Builder
				request.WriteString("GET / HTTP/1.1\r\nHost: foo\r\n")
				for range 101 {
					request.WriteString("X: y\r\n")
				}
				request.WriteString("\r\n")
				requestText = request.String()
			case "@long-line":
				requestText = "GET /" + strings.Repeat("x", 9000) + " HTTP/1.1\r\nHost: foo\r\n\r\n"
			case "@long-method":
				requestText = strings.Repeat("M", 17) + " / HTTP/1.1\r\nHost: foo\r\n\r\n"
			case "@long-method-malformed-query":
				requestText = strings.Repeat("M", 17) + " /items?bad=%ZZ&good=query HTTP/1.1\r\nHost: foo\r\n\r\n"
			case "@large-body":
				body := strings.Repeat("x", (1<<20)+1)
				requestText = fmt.Sprintf("POST / HTTP/1.1\r\nHost: foo\r\nContent-Length: %d\r\n\r\n%s", len(body), body)
			case "@content-length-max":
				requestText = "POST / HTTP/1.1\r\nHost: foo\r\nContent-Length: 9223372036854775807\r\n\r\n"
			case "@content-length-long-leading-zero":
				requestText = "POST / HTTP/1.1\r\nHost: foo\r\nContent-Length: 0000000000000000003\r\n\r\nabc"
			case "@content-length-different-text":
				requestText = "POST / HTTP/1.1\r\nHost: foo\r\nContent-Length: 03\r\nContent-Length: 3\r\n\r\n"
			case "@chunked-content-length":
				requestText = "POST /transfer-chunked-content-length-http11 HTTP/1.1\r\nHost: foo\r\nTransfer-Encoding: chunked\r\nContent-Length: 3\r\n\r\n3\r\nabc\r\n0\r\n\r\n"
			case "@transfer-empty-http11":
				requestText = "POST /transfer-empty-http11 HTTP/1.1\r\nHost: foo\r\nTransfer-Encoding: \r\n\r\n"
			case "@transfer-empty-http10":
				requestText = "POST /transfer-empty-http10 HTTP/1.0\r\nHost: foo\r\nTransfer-Encoding: \r\n\r\n"
			case "@transfer-unsupported-http10":
				requestText = "POST /transfer-unsupported-http10 HTTP/1.0\r\nHost: foo\r\nTransfer-Encoding: gzip\r\n\r\n"
			case "@transfer-invalid-value-http10":
				requestText = "POST /transfer-invalid-value-http10 HTTP/1.0\r\nHost: foo\r\nTransfer-Encoding: \x00chunked\r\n\r\n"
			case "@transfer-chunked-http10":
				requestText = "POST /transfer-chunked-http10 HTTP/1.0\r\nHost: foo\r\nTransfer-Encoding: chunked\r\n\r\n"
			case "@transfer-chunked-length-http10":
				requestText = "POST /transfer-chunked-length-http10 HTTP/1.0\r\nHost: foo\r\nTransfer-Encoding: chunked\r\nContent-Length: 3\r\n\r\nabc"
			}
			conn, err := net.Dial("tcp", server.Listener.Addr().String())
			if err != nil {
				t.Fatalf("dial live net/http server: %v", err)
			}
			defer conn.Close()
			if err := conn.SetDeadline(time.Now().Add(5 * time.Second)); err != nil {
				t.Fatalf("set server request status deadline: %v", err)
			}
			if _, err := io.WriteString(conn, requestText); err != nil && fields[0] != "header-over-limit" {
				t.Fatalf("write raw request: %v", err)
			}
			response, err := http.ReadResponse(bufio.NewReader(conn), nil)
			if err != nil {
				t.Fatalf("read live net/http server response: %v", err)
			}
			defer response.Body.Close()
			if got, want := response.StatusCode, mustAtoi(t, fields[2]); got != want {
				t.Errorf("net/http server status = %d, want %d", got, want)
			}
			if fields[0] == "host-connect-authority" || fields[0] == "host-connect-authority-with-host" ||
				fields[0] == "host-connect-authority-mismatched-host" ||
				fields[0] == "host-connect-path-with-host" {
				select {
				case got := <-connectRequests:
					want := [4]string{"CONNECT", "golang.org:443", "golang.org:443", "retained"}
					if fields[0] == "host-connect-path-with-host" {
						want = [4]string{"CONNECT", "/_goRPC_", "example.test", "retained"}
					}
					if got != want {
						t.Errorf("net/http CONNECT method/request URI/Host/X-Request-Test = %q/%q/%q/%q, want %q/%q/%q/%q",
							got[0], got[1], got[2], got[3], want[0], want[1], want[2], want[3])
					}
				case <-time.After(time.Second):
					t.Fatal("net/http server handler did not receive CONNECT request")
				}
			}
			if fields[0] == "request-absolute-uri-with-host" {
				select {
				case got := <-absoluteRequests:
					want := [3]string{"GET", "http://url.example/path?q=1", "url.example"}
					if got != want {
						t.Errorf("net/http absolute target method/RequestURI/Host = %q/%q/%q, want %q/%q/%q",
							got[0], got[1], got[2], want[0], want[1], want[2])
					}
				case <-time.After(time.Second):
					t.Fatal("net/http server handler did not receive absolute-form request")
				}
			}
			if fields[0] == "request-opaque-uri-host-fallback" ||
				fields[0] == "request-empty-authority-uri-path" ||
				fields[0] == "request-empty-authority-uri-slashes" ||
				fields[0] == "request-uri-userinfo-with-empty-host" {
				select {
				case got := <-uriFallbackRequests:
					var want [6]string
					switch fields[0] {
					case "request-opaque-uri-host-fallback":
						want = [6]string{"http:opaque?x=1", "opaque-host.example", "opaque-agent", "opaque", "", "false"}
					case "request-empty-authority-uri-path":
						want = [6]string{"http:/path?x=1", "empty-authority.example", "empty-authority-agent", "", "/path", "true"}
					case "request-empty-authority-uri-slashes":
						want = [6]string{"http:///path?x=1", "empty-slashes.example", "empty-slashes-agent", "", "/path", "false"}
					case "request-uri-userinfo-with-empty-host":
						want = [6]string{"http://user@/path?x=1", "userinfo-host.example", "userinfo-agent", "", "/path", "false"}
					default:
						t.Fatalf("unexpected URI fallback case %q", fields[0])
					}
					if got != want {
						t.Errorf("net/http no-authority URI/Host/UserAgent/Opaque/Path/OmitHost = %q, want %q", got, want)
					}
				case <-time.After(time.Second):
					t.Fatal("net/http server handler did not receive no-authority URI request")
				}
			}
			if fields[0] == "host-lenient-valid-host-bytes" || fields[0] == "host-lenient-single-character" {
				select {
				case got := <-oddHostRequests:
					want := [2]string{"GET", "foo!$%&()*+,-.:;=[]'_~bar"}
					if fields[0] == "host-lenient-single-character" {
						want = [2]string{"GET", "!"}
					}
					if got != want {
						t.Errorf("net/http lenient Host method/value = %q/%q, want %q/%q",
							got[0], got[1], want[0], want[1])
					}
				case <-time.After(time.Second):
					t.Fatal("net/http server handler did not receive lenient Host request")
				}
			}
			if fields[0] == "host-unknown-method-notify-star" {
				select {
				case got := <-notifyRequests:
					want := [3]string{"NOTIFY", "*", "example.test"}
					if got != want {
						t.Errorf("net/http unknown-method method/request URI/Host = %q/%q/%q, want %q/%q/%q",
							got[0], got[1], got[2], want[0], want[1], want[2])
					}
				case <-time.After(time.Second):
					t.Fatal("net/http server handler did not receive NOTIFY request")
				}
			}
			if fields[0] == "host-http2-upgrade-preface" {
				select {
				case got := <-priRequests:
					want := [5]string{"PRI", "*", "HTTP/2.0", "", "true"}
					if got != want {
						t.Errorf("net/http PRI method/request URI/protocol/Host/Close = %q/%q/%q/%q/%q, want %q/%q/%q/%q/%q",
							got[0], got[1], got[2], got[3], got[4], want[0], want[1], want[2], want[3], want[4])
					}
				case <-time.After(time.Second):
					t.Fatal("net/http server handler did not receive PRI request")
				}
			}
			if fields[0] == "host-malformed-query-percent-escape" || fields[0] == "long-method-with-malformed-query" {
				select {
				case got := <-queryRequests:
					wantMethod := "GET"
					if fields[0] == "long-method-with-malformed-query" {
						wantMethod = strings.Repeat("M", 17)
					}
					want := [4]string{wantMethod, "/items?bad=%ZZ&good=query", "query", "false"}
					if got != want {
						t.Errorf("net/http malformed-query method/URI/good/valid = %q/%q/%q/%q, want %q/%q/%q/%q",
							got[0], got[1], got[2], got[3], want[0], want[1], want[2], want[3])
					}
				case <-time.After(time.Second):
					t.Fatal("net/http server handler did not receive malformed-query request")
				}
			}
			if strings.HasPrefix(fields[0], "transfer-coding-") && strings.HasSuffix(fields[0], "-http10") && fields[2] == "200" {
				wantLength := "0"
				if fields[0] == "transfer-coding-chunked-content-length-http10" {
					wantLength = "3"
				}
				select {
				case got := <-http10TransferRequests:
					want := [5]string{"HTTP/1.0", wantLength, "", "false", ""}
					if got != want {
						t.Errorf("net/http HTTP/1.0 transfer metadata = %q, want %q", got, want)
					}
				case <-time.After(time.Second):
					t.Fatal("net/http server handler did not receive HTTP/1.0 transfer request")
				}
			}
			if fields[0] == "request-chunked-with-content-length" {
				select {
				case got := <-chunkedContentLengthRequests:
					want := [5]string{"-1", "chunked", "false", "false", ""}
					if got != want {
						t.Errorf("net/http chunked Content-Length metadata = %q, want %q", got, want)
					}
				case <-time.After(time.Second):
					t.Fatal("net/http server handler did not receive chunked Content-Length request")
				}
			}
			if fields[0] == "request-lf-only-line-endings" {
				select {
				case got := <-lfLineEndingRequests:
					want := [8]string{"GET", "/lf-only", "HTTP/1.1", "foo", "w2-parity", "retained", "abc", "false"}
					if got != want {
						t.Errorf("net/http LF-only request metadata = %q, want %q", got, want)
					}
				case <-time.After(time.Second):
					t.Fatal("net/http server handler did not receive LF-only request")
				}
			}
			if fields[0] == "request-lf-only-body-preserved" {
				select {
				case got := <-lfBodyRequests:
					want := [3]string{"A\nB", "3", "HTTP/1.1"}
					if got != want {
						t.Errorf("net/http LF-only body/content length/protocol = %q, want %q", got, want)
					}
				case <-time.After(time.Second):
					t.Fatal("net/http server handler did not receive LF-only body request")
				}
			}
		})
	}
}

func optionalErrorHeader(value string) string {
	if value == "@none@" {
		return ""
	}
	return value
}

func TestW2SharedResponseFramingParity(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		status, err := strconv.Atoi(strings.TrimPrefix(r.URL.Path, "/"))
		if err != nil {
			http.Error(w, "invalid fixture status", http.StatusBadRequest)
			return
		}
		w.WriteHeader(status)
		_, _ = io.WriteString(w, "body")
	}))
	defer server.Close()

	client := server.Client()
	client.CheckRedirect = func(_ *http.Request, _ []*http.Request) error { return http.ErrUseLastResponse }
	caseCount := 0
	for line, fields := range readDelimitedParityRows(t, "net_http_response_status_parity.tsv", 3, "|") {
		status := mustAtoi(t, fields[0])
		if status < 200 { // Informational responses are interim on a real server.
			continue
		}
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			resp, err := client.Get(server.URL + "/" + fields[0])
			if err != nil {
				t.Fatalf("request Go response for status %d: %v", status, err)
			}
			body, readErr := io.ReadAll(resp.Body)
			closeErr := resp.Body.Close()
			if readErr != nil {
				t.Fatalf("read Go response body for status %d: %v", status, readErr)
			}
			if closeErr != nil {
				t.Fatalf("close Go response body for status %d: %v", status, closeErr)
			}
			if resp.StatusCode != status {
				t.Fatalf("Go server status = %d, want %d", resp.StatusCode, status)
			}

			bodyless := status == http.StatusNoContent || status == http.StatusNotModified
			if bodyless {
				if resp.Header.Get("Content-Length") != "" || len(body) != 0 {
					t.Fatalf("Go response for bodyless status %d has length %q and body %q", status, resp.Header.Get("Content-Length"), body)
				}
			} else {
				if resp.Header.Get("Content-Length") != "4" || string(body) != "body" {
					t.Fatalf("Go response framing for status %d = length %q, body %q; want length 4 and body", status, resp.Header.Get("Content-Length"), body)
				}
			}
		})
		caseCount++
	}
	if caseCount != 61 {
		t.Fatalf("shared Go response framing cases = %d, want 61 non-informational statuses", caseCount)
	}
}

func TestW2SharedNetHTTPResponseReadParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_read_response.tsv", 15, "|")
	if len(rows) != 45 {
		t.Fatalf("shared response-read cases = %d, want 45", len(rows))
	}
	for line, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			closed := fields[2] == "true"
			head := fields[3] == "true"
			if (fields[2] != "true" && fields[2] != "false") || (fields[3] != "true" && fields[3] != "false") {
				t.Fatalf("fixture line %d has invalid close/head flags", line+1)
			}
			if _, err := strconv.ParseInt(fields[4], 10, 64); err != nil {
				t.Fatalf("fixture line %d has invalid max-body value %q: %v", line+1, fields[4], err)
			}

			raw := strings.NewReplacer(`\r`, "\r", `\n`, "\n").Replace(fields[14])
			reader := bufio.NewReader(strings.NewReader(raw))
			request := &http.Request{Method: fields[1]}
			var response *http.Response
			var gotBody []byte
			var readErr error
			for {
				response, readErr = http.ReadResponse(reader, request)
				if readErr != nil {
					break
				}
				// The goose-http reader returns the final response after skipping
				// informational responses; consume the same sequence with Go.
				if response.StatusCode >= 100 && response.StatusCode < 200 && response.StatusCode != http.StatusSwitchingProtocols {
					if response.Body != nil {
						if _, err := io.Copy(io.Discard, response.Body); err != nil {
							readErr = err
							break
						}
						if err := response.Body.Close(); err != nil {
							readErr = err
							break
						}
					}
					continue
				}
				if response.Body != nil {
					gotBody, readErr = io.ReadAll(response.Body)
					if err := response.Body.Close(); readErr == nil {
						readErr = err
					}
				}
				break
			}

			wantMalformed := fields[5] == "malformed"
			if fields[5] == "short-body" {
				if !errors.Is(readErr, io.ErrUnexpectedEOF) {
					t.Fatalf("Go response body error = %v, want io.ErrUnexpectedEOF", readErr)
				}
				if response == nil {
					t.Fatal("Go ReadResponse returned no response for the short body")
				}
				if string(gotBody) != fields[8] {
					t.Fatalf("Go short response body = %q, want %q", gotBody, fields[8])
				}
				wantStatus, err := strconv.Atoi(fields[7])
				if err != nil {
					t.Fatalf("invalid fixture status %q: %v", fields[7], err)
				}
				wantContentLength, err := strconv.ParseInt(fields[12], 10, 64)
				if err != nil {
					t.Fatalf("invalid fixture content length %q: %v", fields[12], err)
				}
				if response.StatusCode != wantStatus || response.ContentLength != wantContentLength || response.Header.Get("Content-Length") != fields[10] {
					t.Fatalf("Go short response status/length/header = %d/%d/%q, want %d/%d/%q", response.StatusCode, response.ContentLength, response.Header.Get("Content-Length"), wantStatus, wantContentLength, fields[10])
				}
				return
			}
			if wantMalformed {
				if readErr == nil {
					status := 0
					if response != nil {
						status = response.StatusCode
					}
					t.Fatalf("Go ReadResponse/body accepted malformed fixture with status %d and body %q", status, gotBody)
				}
				return
			}
			if readErr != nil {
				t.Fatalf("Go ReadResponse/body: %v", readErr)
			}
			if response == nil {
				t.Fatal("Go ReadResponse returned no response")
			}
			status, err := strconv.Atoi(fields[7])
			if err != nil {
				t.Fatalf("invalid fixture status %q: %v", fields[7], err)
			}
			if response.StatusCode != status {
				t.Fatalf("Go response status = %d, want %d", response.StatusCode, status)
			}
			wantBody := fields[8]
			if wantBody == "@empty" {
				wantBody = ""
			} else {
				wantBody = strings.NewReplacer("@CR@", "\r", "@NL@", "\n").Replace(wantBody)
			}
			if string(gotBody) != wantBody {
				t.Fatalf("Go response body = %q, want %q", gotBody, wantBody)
			}
			if len(response.TransferEncoding) > 0 && response.TransferEncoding[0] == "chunked" && response.Header.Get("Trailer") != "" {
				t.Fatalf("Go response Header retains Trailer declaration %q", response.Header.Get("Trailer"))
			}
			if fields[9] != "-" && response.Header.Get("X-Case") != fields[9] {
				t.Fatalf("Go X-Case = %q, want %q", response.Header.Get("X-Case"), fields[9])
			}
			if fields[10] != "-" {
				if response.Header.Get("Content-Length") != fields[10] {
					t.Fatalf("Go Content-Length header = %q, want %q", response.Header.Get("Content-Length"), fields[10])
				}
			}
			contentLength, err := strconv.ParseInt(fields[12], 10, 64)
			if err != nil {
				t.Fatalf("invalid fixture parsed ContentLength %q: %v", fields[12], err)
			}
			if response.ContentLength != contentLength {
				t.Fatalf("Go parsed ContentLength = %d, want %d", response.ContentLength, contentLength)
			}
			if fields[13] != "-" {
				wantPairs := strings.Split(fields[13], ";")
				wantValuesByName := map[string][]string{}
				for _, pair := range wantPairs {
					name, value, ok := strings.Cut(pair, "=")
					if !ok || name == "" {
						t.Fatalf("invalid trailer fixture value %q", pair)
					}
					if value == "@empty" {
						value = ""
					}
					wantValuesByName[name] = append(wantValuesByName[name], value)
				}
				for name, wantValues := range wantValuesByName {
					gotValues := response.Trailer.Values(name)
					if len(gotValues) != len(wantValues) {
						t.Fatalf("Go response trailer %q = %q, want %q", name, gotValues, wantValues)
					}
					for index, wantValue := range wantValues {
						if gotValues[index] != wantValue {
							t.Fatalf("Go response trailer %q = %q, want %q", name, gotValues, wantValues)
						}
					}
				}
			}
			if fields[0] == "chunked-empty-trailer" {
				if values, present := response.Trailer["X-Empty"]; !present || len(values) != 0 {
					t.Fatalf("Go declared empty trailer = %q, present=%t; want empty value list", values, present)
				}
			}
			if fields[0] == "chunked-multiple-declared-trailers" {
				if values, present := response.Trailer["X-Empty"]; !present || len(values) != 0 {
					t.Fatalf("Go skipped declared trailer = %q, present=%t; want empty value list", values, present)
				}
			}
			if head != (fields[1] == "HEAD") {
				t.Fatalf("fixture HEAD flag %t does not match method %q", head, fields[1])
			}
			if fields[6] == "close" && !closed {
				t.Fatalf("fixture marks response %q as close-delimited without a closed connection", fields[0])
			}
		})
	}
}

func TestW2SharedResponseBodyBoundaryParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_response_body_boundary.tsv", 4, "|")
	if len(rows) != 2 {
		t.Fatalf("shared response-body boundary cases = %d, want 2", len(rows))
	}
	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			firstRaw := strings.NewReplacer(`\r`, "\r", `\n`, "\n").Replace(fields[2])
			nextRaw := strings.NewReplacer(`\r`, "\r", `\n`, "\n").Replace(fields[3])
			reader := bufio.NewReader(strings.NewReader(firstRaw + nextRaw))
			request := &http.Request{Method: http.MethodGet}
			response, err := http.ReadResponse(reader, request)
			if err != nil {
				t.Fatalf("first Go ReadResponse: %v", err)
			}
			prefix := make([]byte, 2)
			if n, err := io.ReadFull(response.Body, prefix); err != nil || n != len(prefix) || string(prefix) != fields[1][:2] {
				t.Fatalf("partial Go body read = %q, %d, %v", prefix[:n], n, err)
			}
			if err := response.Body.Close(); err != nil {
				t.Fatalf("close partially read Go body: %v", err)
			}
			next, err := http.ReadResponse(reader, request)
			if err != nil {
				t.Fatalf("following Go ReadResponse after close: %v", err)
			}
			if next.StatusCode != http.StatusCreated {
				t.Fatalf("following response status = %d, want %d", next.StatusCode, http.StatusCreated)
			}
			body, err := io.ReadAll(next.Body)
			if err != nil {
				t.Fatalf("read following Go body: %v", err)
			}
			if string(body) != "next" {
				t.Fatalf("following Go body = %q, want %q", body, "next")
			}
			if err := next.Body.Close(); err != nil {
				t.Fatalf("close following Go body: %v", err)
			}
		})
	}
}

func TestW2SharedNetHTTPResponseReadErrorsParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_read_response_errors.tsv", 6, "|")
	if len(rows) != 40 {
		t.Fatalf("shared response-read error cases = %d, want 40", len(rows))
	}
	for line, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			if fields[1] != "true" && fields[1] != "false" {
				t.Fatalf("fixture line %d has invalid closed flag %q", line+1, fields[1])
			}
			raw := strings.NewReplacer(`\r`, "\r", `\n`, "\n", `\t`, "\t").Replace(fields[5])
			response, err := http.ReadResponse(bufio.NewReader(strings.NewReader(raw)), nil)
			switch fields[2] {
			case "incomplete":
				if !errors.Is(err, io.ErrUnexpectedEOF) {
					t.Fatalf("Go ReadResponse error = %v, want io.ErrUnexpectedEOF", err)
				}
				return
			case "malformed":
				if err == nil || errors.Is(err, io.ErrUnexpectedEOF) {
					t.Fatalf("Go ReadResponse error = %v, want malformed-response error", err)
				}
				return
			case "response":
				if err != nil {
					t.Fatalf("Go ReadResponse: %v", err)
				}
			default:
				t.Fatalf("fixture line %d has unknown Go outcome %q", line+1, fields[2])
			}
			if response == nil {
				t.Fatal("Go ReadResponse returned no response")
			}
			status, err := strconv.Atoi(fields[4])
			if err != nil {
				t.Fatalf("fixture line %d has invalid status %q: %v", line+1, fields[4], err)
			}
			if response.StatusCode != status {
				t.Fatalf("Go response status = %d, want %d", response.StatusCode, status)
			}
			if response.Body != nil {
				_ = response.Body.Close()
			}
		})
	}
}

func TestW2SharedNetHTTPInvalidResponseHeaderParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_invalid_response_header.tsv", 8, "|")
	if len(rows) != 4 {
		t.Fatalf("shared invalid response-header cases = %d, want 4", len(rows))
	}
	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			raw := strings.NewReplacer(`\r`, "\r", `\n`, "\n").Replace(fields[1])
			response, err := http.ReadResponse(bufio.NewReader(strings.NewReader(raw)), &http.Request{Method: http.MethodGet})
			if err != nil {
				t.Fatalf("Go ReadResponse: %v", err)
			}
			defer response.Body.Close()
			if response.StatusCode != http.StatusOK {
				t.Fatalf("Go response status = %d, want 200", response.StatusCode)
			}
			for _, index := range []int{2, 4, 6} {
				if fields[index] == "-" {
					continue
				}
				want := fields[index+1]
				if want == "@absent" {
					want = ""
				}
				if got := response.Header.Get(fields[index]); got != want {
					t.Errorf("Go Header.Get(%q) = %q, want %q", fields[index], got, want)
				}
			}
		})
	}
}

func TestW2SharedNetHTTPResponseHeaderFoldParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_response_header_fold.tsv", 4, "|")
	if len(rows) != 3 {
		t.Fatalf("shared folded response-header cases = %d, want 3", len(rows))
	}
	for _, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			raw := strings.NewReplacer(`\r`, "\r", `\n`, "\n", `\t`, "\t").Replace(fields[1])
			response, err := http.ReadResponse(bufio.NewReader(strings.NewReader(raw)), &http.Request{Method: http.MethodGet})
			if err != nil {
				t.Fatalf("Go ReadResponse: %v", err)
			}
			defer response.Body.Close()
			if got := response.Header.Get(fields[2]); got != fields[3] {
				t.Fatalf("Go Header.Get(%q) = %q, want %q", fields[2], got, fields[3])
			}
		})
	}
}

func TestW2SharedNetHTTPResponseLocationParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_response_location.tsv", 5, "|")
	if len(rows) != 12 {
		t.Fatalf("shared Response.Location cases = %d, want 12", len(rows))
	}
	for line, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			response := &http.Response{Header: make(http.Header)}
			if fields[1] != "@empty" {
				response.Header.Set("Location", fields[1])
			}
			if fields[2] != "@empty" {
				base, err := url.Parse(fields[2])
				if err != nil {
					t.Fatalf("fixture line %d has invalid request URL %q: %v", line+1, fields[2], err)
				}
				response.Request = &http.Request{URL: base}
			}

			got, err := response.Location()
			if fields[4] == "missing" {
				if err != http.ErrNoLocation {
					t.Fatalf("Go Response.Location error = %v, want %v", err, http.ErrNoLocation)
				}
				return
			}
			if fields[4] != "ok" {
				t.Fatalf("fixture line %d has unknown expected error %q", line+1, fields[4])
			}
			if err != nil {
				t.Fatalf("Go Response.Location: %v", err)
			}
			if got.String() != fields[3] {
				t.Fatalf("Go Response.Location = %q, want %q", got.String(), fields[3])
			}
		})
	}
}

func TestW2SharedNetHTTPParseTimeParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "net_http_parse_time.tsv", 3, "|")
	if len(rows) != 16 {
		t.Fatalf("shared ParseTime cases = %d, want 16", len(rows))
	}
	for line, fields := range rows {
		t.Run(fields[0], func(t *testing.T) {
			value := fields[1]
			if value == "@empty" {
				value = ""
			}
			got, err := http.ParseTime(value)
			if fields[2] == "@error" {
				if err == nil {
					t.Fatalf("Go http.ParseTime accepted fixture line %d: %q", line+1, value)
				}
				return
			}
			if err != nil {
				t.Fatalf("Go http.ParseTime rejected fixture line %d: %q: %v", line+1, value, err)
			}
			if formatted := got.UTC().Format("2006-01-02 15:04:05"); formatted != fields[2] {
				t.Fatalf("Go http.ParseTime = %q, want %q", formatted, fields[2])
			}
		})
	}
}

func TestW2SharedResponseHeadParity(t *testing.T) {
	for line, fields := range readDelimitedParityRows(t, "net_http_response_head_parity.tsv", 4, "|") {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			status := mustAtoi(t, fields[0])
			contentLength := mustAtoi(t, fields[3])
			if len(fields[2]) != contentLength {
				t.Fatalf("fixture body length = %d, want %d", len(fields[2]), contentLength)
			}

			server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
				w.Header().Set("Content-Type", fields[1])
				w.WriteHeader(status)
				_, _ = io.WriteString(w, fields[2])
			}))
			defer server.Close()

			resp, err := server.Client().Head(server.URL)
			if err != nil {
				t.Fatalf("send Go HEAD request: %v", err)
			}
			body, readErr := io.ReadAll(resp.Body)
			closeErr := resp.Body.Close()
			if readErr != nil {
				t.Fatalf("read Go HEAD response: %v", readErr)
			}
			if closeErr != nil {
				t.Fatalf("close Go HEAD response: %v", closeErr)
			}
			if resp.StatusCode != status || resp.Header.Get("Content-Type") != fields[1] {
				t.Fatalf("Go HEAD status/content-type = %d/%q, want %d/%q", resp.StatusCode, resp.Header.Get("Content-Type"), status, fields[1])
			}
			if resp.ContentLength != int64(contentLength) || resp.Header.Get("Content-Length") != fields[3] {
				t.Fatalf("Go HEAD Content-Length = %d/%q, want %d", resp.ContentLength, resp.Header.Get("Content-Length"), contentLength)
			}
			if len(body) != 0 {
				t.Fatalf("Go HEAD response body = %q, want empty", body)
			}
		})
	}
}

func TestW2SharedResponseHeaderParity(t *testing.T) {
	for line, fields := range readDelimitedParityRows(t, "net_http_response_header_parity.tsv", 3, "|") {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			header := make(http.Header)
			if fields[0] != "-" {
				header.Set("Location", decodeResponseHeaderFixtureEscapes(fields[0]))
			}
			if fields[1] != "-" {
				header.Set("X-Request-ID", decodeResponseHeaderFixtureEscapes(fields[1]))
			}

			var got strings.Builder
			if err := header.Write(&got); err != nil {
				t.Fatalf("write Go response headers: %v", err)
			}
			want := decodeResponseHeaderFixtureEscapes(fields[2])
			if got.String() != want {
				t.Fatalf("Go Header.Write = %q, fixture expects %q", got.String(), want)
			}
		})
	}
}

func TestW2SharedResponseCookieParity(t *testing.T) {
	rows := readDelimitedParityRows(t, "response_cookie_parity.tsv", 12, "\t")
	if len(rows) != 32 {
		t.Fatalf("shared response-cookie cases = %d, want 32", len(rows))
	}
	for line, fields := range rows {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			cookie := &http.Cookie{
				Name:  fields[7],
				Value: decodeCookieFixtureEscapes(fields[0]),
				Path:  decodeCookieFixtureEscapes(fields[3]),
			}
			var err error
			if fields[8] != "-" {
				cookie.Domain = fields[8]
			}
			if fields[9] != "-" {
				cookie.Expires, err = time.Parse(http.TimeFormat, fields[9])
				if err != nil {
					t.Fatalf("parse cookie expiry %q: %v", fields[9], err)
				}
			}
			cookie.Secure, err = strconv.ParseBool(fields[4])
			if err != nil {
				t.Fatalf("invalid Secure value: %v", err)
			}
			cookie.HttpOnly, err = strconv.ParseBool(fields[5])
			if err != nil {
				t.Fatalf("invalid HttpOnly value: %v", err)
			}
			switch fields[6] {
			case "-":
				cookie.SameSite = http.SameSiteDefaultMode
			case "Lax":
				cookie.SameSite = http.SameSiteLaxMode
			case "Strict":
				cookie.SameSite = http.SameSiteStrictMode
			case "None":
				cookie.SameSite = http.SameSiteNoneMode
			case "Unknown":
				cookie.SameSite = http.SameSite(99)
			default:
				t.Fatalf("unsupported SameSite fixture value %q", fields[6])
			}
			if fields[10] != "true" && fields[10] != "false" {
				t.Fatalf("invalid Partitioned fixture value %q", fields[10])
			}
			cookie.Partitioned = fields[10] == "true"
			if fields[0] == "LOGOUT" {
				cookie.Value = ""
				cookie.MaxAge = -1
			} else if fields[1] != "-" {
				maxAge := mustAtoi(t, fields[1])
				if maxAge <= 0 {
					cookie.MaxAge = -1
				} else {
					cookie.MaxAge = maxAge
				}
			} else if days := mustAtoi(t, fields[2]); days > 0 {
				cookie.MaxAge = days * 86400
			}
			recorder := httptest.NewRecorder()
			http.SetCookie(recorder, cookie)
			got := recorder.Header().Get("Set-Cookie")
			if fields[11] == "-" {
				if got != "" {
					t.Fatalf("Go Set-Cookie = %q, want no header", got)
				}
			} else if got != fields[11] {
				t.Fatalf("Go Set-Cookie = %q, want %q", got, fields[11])
			}
		})
	}
}

func TestW2SharedTraceParity(t *testing.T) {
	for line, fields := range readParityRows(t, "trace_parity.tsv", 5) {
		t.Run(strconv.Itoa(line+1), func(t *testing.T) {
			var value any
			switch fields[0] {
			case "action":
				value = []string{fields[1]}
			case "change":
				value = [][]string{{fields[1], fields[2], fields[3]}}
			default:
				t.Fatalf("unknown trace fixture kind %q", fields[0])
			}
			got, err := json.Marshal(value)
			if err != nil {
				t.Fatalf("marshal Go trace: %v", err)
			}
			if string(got) != fields[4] {
				t.Fatalf("Go trace JSON = %s, want %s", got, fields[4])
			}
		})
	}
}

func mustAtoi(t *testing.T, value string) int {
	t.Helper()
	parsed, err := strconv.Atoi(value)
	if err != nil {
		t.Fatalf("invalid fixture integer %q: %v", value, err)
	}
	return parsed
}

func startW2SOCKS5Proxy(t *testing.T) (string, func()) {
	t.Helper()
	listener, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatalf("listen for SOCKS5 proxy: %v", err)
	}
	acceptDone := make(chan struct{})
	go func() {
		defer close(acceptDone)
		for {
			connection, acceptErr := listener.Accept()
			if acceptErr != nil {
				return
			}
			go serveW2SOCKS5Connection(t, connection)
		}
	}()
	stop := func() {
		_ = listener.Close()
		<-acceptDone
	}
	return "socks5://" + listener.Addr().String(), stop
}

func serveW2SOCKS5Connection(t *testing.T, client net.Conn) {
	defer client.Close()
	_ = client.SetDeadline(time.Now().Add(5 * time.Second))
	var greeting [2]byte
	if _, err := io.ReadFull(client, greeting[:]); err != nil {
		t.Errorf("read SOCKS5 greeting: %v", err)
		return
	}
	if greeting[0] != 5 || greeting[1] == 0 {
		t.Errorf("SOCKS5 greeting = %v, want version 5 and at least one method", greeting)
		return
	}
	methods := make([]byte, int(greeting[1]))
	if _, err := io.ReadFull(client, methods); err != nil {
		t.Errorf("read SOCKS5 methods: %v", err)
		return
	}
	noAuth := slices.Contains(methods, byte(0))
	usernamePassword := slices.Contains(methods, byte(2))
	method := byte(0xff)
	if usernamePassword {
		method = 2
	} else if noAuth {
		method = 0
	}
	if _, err := client.Write([]byte{5, method}); err != nil || method == 0xff {
		if err != nil {
			t.Errorf("write SOCKS5 method selection: %v", err)
		}
		return
	}
	if method == 2 {
		var authHeader [2]byte
		if _, err := io.ReadFull(client, authHeader[:]); err != nil {
			t.Errorf("read SOCKS5 username/password header: %v", err)
			return
		}
		username := make([]byte, int(authHeader[1]))
		if authHeader[0] != 1 || len(username) == 0 {
			t.Errorf("SOCKS5 username/password header = %v, want version 1 and nonempty username", authHeader)
			return
		}
		if _, err := io.ReadFull(client, username); err != nil {
			t.Errorf("read SOCKS5 username: %v", err)
			return
		}
		var passwordLength [1]byte
		if _, err := io.ReadFull(client, passwordLength[:]); err != nil {
			t.Errorf("read SOCKS5 password length: %v", err)
			return
		}
		password := make([]byte, int(passwordLength[0]))
		if len(password) == 0 {
			t.Errorf("SOCKS5 password is empty, want the shared authenticated test credential")
			return
		}
		if _, err := io.ReadFull(client, password); err != nil {
			t.Errorf("read SOCKS5 password: %v", err)
			return
		}
		if string(username) != "test@user" || string(password) != "p:ss" {
			t.Errorf("SOCKS5 credentials did not match the percent-decoded shared fixture")
			_, _ = client.Write([]byte{1, 1})
			return
		}
		if _, err := client.Write([]byte{1, 0}); err != nil {
			t.Errorf("write SOCKS5 authentication success: %v", err)
			return
		}
	}

	var request [4]byte
	if _, err := io.ReadFull(client, request[:]); err != nil {
		t.Errorf("read SOCKS5 CONNECT header: %v", err)
		return
	}
	if request[0] != 5 || request[1] != 1 || request[2] != 0 {
		t.Errorf("SOCKS5 CONNECT header = %v, want version 5, CONNECT, reserved 0", request)
		return
	}
	var host string
	switch request[3] {
	case 1:
		var address [4]byte
		if _, err := io.ReadFull(client, address[:]); err != nil {
			t.Errorf("read SOCKS5 IPv4 address: %v", err)
			return
		}
		host = net.IP(address[:]).String()
	case 4:
		var address [16]byte
		if _, err := io.ReadFull(client, address[:]); err != nil {
			t.Errorf("read SOCKS5 IPv6 address: %v", err)
			return
		}
		host = net.IP(address[:]).String()
	case 3:
		var size [1]byte
		if _, err := io.ReadFull(client, size[:]); err != nil {
			t.Errorf("read SOCKS5 domain length: %v", err)
			return
		}
		address := make([]byte, int(size[0]))
		if _, err := io.ReadFull(client, address); err != nil {
			t.Errorf("read SOCKS5 domain: %v", err)
			return
		}
		host = string(address)
	default:
		t.Errorf("SOCKS5 address type = %d, want IPv4, IPv6, or domain", request[3])
		return
	}
	var portBytes [2]byte
	if _, err := io.ReadFull(client, portBytes[:]); err != nil {
		t.Errorf("read SOCKS5 port: %v", err)
		return
	}
	port := int(portBytes[0])<<8 | int(portBytes[1])
	connectHost := host
	if host == "localhost" {
		connectHost = "127.0.0.1"
	}
	target, err := net.DialTimeout("tcp", net.JoinHostPort(connectHost, strconv.Itoa(port)), 2*time.Second)
	if err != nil {
		_, _ = client.Write([]byte{5, 5, 0, 1, 0, 0, 0, 0, 0, 0})
		t.Errorf("connect SOCKS5 target %s:%d: %v", host, port, err)
		return
	}
	defer target.Close()
	if _, err = client.Write([]byte{5, 0, 0, 1, 0, 0, 0, 0, 0, 0}); err != nil {
		t.Errorf("write SOCKS5 CONNECT success: %v", err)
		return
	}
	_ = client.SetDeadline(time.Time{})
	_ = target.SetDeadline(time.Now().Add(5 * time.Second))
	go func() { _, _ = io.Copy(target, client) }()
	_, _ = io.Copy(client, target)
}

func optionalField(value string) string {
	if value == "-" {
		return ""
	}
	return value
}

func canonicalCookie(value string) string {
	parts := strings.Split(value, "; ")
	sort.Strings(parts)
	return strings.Join(parts, "; ")
}

func decodeCookieFixtureEscapes(value string) string {
	return strings.NewReplacer(`\x00`, "\x00", `\x7f`, "\x7f", `\x80`, "\x80").Replace(value)
}

func decodeResponseHeaderFixtureEscapes(value string) string {
	return strings.NewReplacer(
		`\r`, "\r", `\n`, "\n", `\t`, "\t",
		`\x00`, "\x00", `\x06`, "\x06", `\x7f`, "\x7f", `\xff`, "\xff",
	).Replace(value)
}
