package W

import (
	"strings"
	"testing"

	"github.com/kokizzu/gotro/M"
	"github.com/valyala/fasthttp"
)

func TestRequestDiagnosticsParity(t *testing.T) {
	request := &fasthttp.RequestCtx{}
	request.Request.Header.SetMethod("POST")
	request.Request.SetRequestURI("/items/42?tab=active")
	request.Request.Header.Set("Referer", "https://ref.example/")

	session := &Session{
		UserAgent: "Agent/1",
		IpAddr:    "192.0.2.5",
		Key:       "token",
		SX: M.SX{
			"email": "ada@example.test",
			"id":    "7",
			"role":  "admin",
		},
	}
	posts := &Posts{SS: M.SS{"a": "one", "pass": "secret", "z": "last"}}
	ctx := &Context{RequestCtx: request, Session: session, Title: "Inventory", PostCache: posts}

	if got, want := session.String(), "email ada@example.test | id 7 | role admin | "; got != want {
		t.Fatalf("Session.String() = %q, want %q", got, want)
	}
	if got, want := session.NewlineString(), "email ada@example.test\n\tid 7\n\trole admin\n\t"; got != want {
		t.Fatalf("Session.NewlineString() = %q, want %q", got, want)
	}
	if got, want := session.HeaderString(), "7\n\tUserAgent: Agent/1\n\tSessionKey: token"; got != want {
		t.Fatalf("Session.HeaderString() = %q, want %q", got, want)
	}
	previousWebmasters := Webmasters
	defer func() { Webmasters = previousWebmasters }()
	Webmasters = M.SS{"ada@example.test": "site team"}
	if !ctx.IsWebMaster() {
		t.Fatal("Context.IsWebMaster() = false for a configured session email")
	}
	Webmasters = M.SS{"other@example.test": "site team"}
	if ctx.IsWebMaster() {
		t.Fatal("Context.IsWebMaster() = true for an unconfigured session email")
	}
	Webmasters = M.SS{"ada@example.test": ""}
	if ctx.IsWebMaster() {
		t.Fatal("Context.IsWebMaster() = true for an empty configured webmaster value")
	}

	wantLog := "192.0.2.5 | 7\n\tUserAgent: Agent/1\n\tSessionKey: token\n" +
		"Referrer: https://ref.example/\nPOST /items/42\n\ta one\n\tpass ******\n\tz last\n\t" +
		"\nSession:\n\temail ada@example.test\n\tid 7\n\trole admin\n\t"
	if got := ctx.RequestLogStr(); got != wantLog {
		t.Fatalf("RequestLogStr() = %q, want %q", got, wantLog)
	}

	const fixedTime = "2026-12-21 17:00:00"
	wantDebug := "192.0.2.5\n<br/>Agent/1\n<br/>Inventory\n<br/>" + fixedTime +
		"\n<br/>POST /items/42\n<br/>Session: email ada@example.test | id 7 | role admin | " +
		"\n<br/>a one | pass ****** | z last | \n<br/>\n<br/>"
	debugParts := strings.Split(ctx.RequestDebugStr(), "\n<br/>")
	if len(debugParts) != 9 {
		t.Fatalf("RequestDebugStr() split into %d parts, want 9: %q", len(debugParts), debugParts)
	}
	debugParts[3] = fixedTime
	if got := strings.Join(debugParts, "\n<br/>"); got != wantDebug {
		t.Fatalf("RequestDebugStr() = %q, want %q", got, wantDebug)
	}

	wantHTML := "Request Path: /items/42?tab=active\n<br/>Server Time: " + fixedTime +
		"\n<br/>Session: email ada@example.test | id 7 | role admin | \n<br/>"
	htmlParts := strings.Split(ctx.RequestHtmlStr(), "\n<br/>")
	if len(htmlParts) != 4 {
		t.Fatalf("RequestHtmlStr() split into %d parts, want 4: %q", len(htmlParts), htmlParts)
	}
	htmlParts[1] = "Server Time: " + fixedTime
	if got := strings.Join(htmlParts, "\n<br/>"); got != wantHTML {
		t.Fatalf("RequestHtmlStr() = %q, want %q", got, wantHTML)
	}
}
