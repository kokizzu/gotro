package main

import (
	"bytes"
	"context"
	"encoding/json"
	"io"
	"mime/multipart"
	"net"
	"net/http"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/gofiber/fiber/v2"
	"github.com/kokizzu/gotro/W2/breeze/domain"
	breeze "github.com/nelthaarion/breeze"
	"github.com/panjf2000/gnet/v2"
)

type runningServer struct {
	client *http.Client
	base   string
	stop   func() error
}

type httpResult struct {
	status  int
	headers http.Header
	body    []byte
}

func TestGeneratedBreezeRoutesMatchFiberAndComposeAppFeatures(t *testing.T) {
	staticDir := t.TempDir()
	if err := os.WriteFile(filepath.Join(staticDir, "hello.txt"), []byte("static fixture"), 0600); err != nil {
		t.Fatal(err)
	}
	fiberServer := startFiberServer(t, staticDir)
	breezeServer := startBreezeServer(t, staticDir, false)

	tests := []struct {
		name        string
		method      string
		path        string
		contentType string
		body        string
		cookie      string
		wantStatus  int
		wantBody    map[string]any
	}{
		{
			name:       "query and cookie",
			method:     http.MethodGet,
			path:       "/api/echo/path-user?name=query-name&count=1",
			cookie:     "sid=incoming-token",
			wantStatus: http.StatusOK,
			wantBody:   map[string]any{"user": "path-user", "name": "query-name", "count": float64(1), "seenCookie": "incoming-token"},
		},
		{
			name:        "JSON overrides query and path overrides JSON",
			method:      http.MethodPost,
			path:        "/api/echo/path-user?name=query-name&count=1",
			contentType: "application/json",
			body:        `{"user":"body-user","name":"body-name","count":2}`,
			wantStatus:  http.StatusOK,
			wantBody:    map[string]any{"user": "path-user", "name": "body-name", "count": float64(2), "seenCookie": ""},
		},
		{
			name:        "form overrides query",
			method:      http.MethodPost,
			path:        "/api/echo/path-user?name=query-name&count=1",
			contentType: "application/x-www-form-urlencoded",
			body:        "name=form-name&count=3",
			wantStatus:  http.StatusOK,
			wantBody:    map[string]any{"user": "path-user", "name": "form-name", "count": float64(3), "seenCookie": ""},
		},
		{
			name:       "exact PATCH method is registered",
			method:     http.MethodPatch,
			path:       "/api/echo/patch-user?name=patch-name&count=4",
			wantStatus: http.StatusOK,
			wantBody:   map[string]any{"user": "patch-user", "name": "patch-name", "count": float64(4), "seenCookie": ""},
		},
		{
			name:       "domain status and response header",
			method:     http.MethodGet,
			path:       "/api/fail",
			wantStatus: http.StatusConflict,
			wantBody:   map[string]any{"error": "deliberate route error"},
		},
		{
			name:        "malformed JSON maps to client error",
			method:      http.MethodPost,
			path:        "/api/echo/path-user",
			contentType: "application/json",
			body:        `{"count":`,
			wantStatus:  http.StatusBadRequest,
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			fiberResult := doRequest(t, fiberServer, tc.method, tc.path, tc.contentType, tc.body, tc.cookie)
			breezeResult := doRequest(t, breezeServer, tc.method, tc.path, tc.contentType, tc.body, tc.cookie)
			if fiberResult.status != tc.wantStatus || breezeResult.status != tc.wantStatus {
				t.Fatalf("status mismatch: Fiber=%d Breeze=%d want=%d; bodies: %s / %s", fiberResult.status, breezeResult.status, tc.wantStatus, fiberResult.body, breezeResult.body)
			}
			fiberBody := decodeJSONMap(t, fiberResult.body)
			breezeBody := decodeJSONMap(t, breezeResult.body)
			if !equalJSONMap(fiberBody, breezeBody) {
				t.Fatalf("response bodies differ: Fiber=%v Breeze=%v", fiberBody, breezeBody)
			}
			if tc.wantBody != nil && !equalJSONMap(fiberBody, tc.wantBody) {
				t.Fatalf("response differs from fixture: got=%v want=%v", fiberBody, tc.wantBody)
			}
			for _, result := range []httpResult{fiberResult, breezeResult} {
				if result.headers.Get("X-App") == "" {
					t.Fatalf("middleware header missing for %s: %#v", tc.name, result.headers)
				}
			}
			if tc.name == "domain status and response header" {
				if fiberResult.headers.Get("X-Route") != "fail" || breezeResult.headers.Get("X-Route") != "fail" {
					t.Fatalf("domain header mismatch: Fiber=%q Breeze=%q", fiberResult.headers.Get("X-Route"), breezeResult.headers.Get("X-Route"))
				}
			}
			if tc.name == "query and cookie" {
				if fiberResult.headers.Get("X-Route") != "echo" || breezeResult.headers.Get("X-Route") != "echo" {
					t.Fatalf("route header missing: Fiber=%q Breeze=%q", fiberResult.headers.Get("X-Route"), breezeResult.headers.Get("X-Route"))
				}
				if !strings.Contains(fiberResult.headers.Get("Set-Cookie"), "sid=rotated-incoming-token") || !strings.Contains(breezeResult.headers.Get("Set-Cookie"), "sid=rotated-incoming-token") {
					t.Fatalf("rotated cookie missing: Fiber=%q Breeze=%q", fiberResult.headers.Get("Set-Cookie"), breezeResult.headers.Get("Set-Cookie"))
				}
			}
		})
	}

	var uploadBody bytes.Buffer
	writer := multipart.NewWriter(&uploadBody)
	if err := writer.WriteField("note", "upload-note"); err != nil {
		t.Fatal(err)
	}
	filePart, err := writer.CreateFormFile("file", "payload.txt")
	if err != nil {
		t.Fatal(err)
	}
	if _, err := filePart.Write([]byte("small upload")); err != nil {
		t.Fatal(err)
	}
	if err := writer.Close(); err != nil {
		t.Fatal(err)
	}
	fiberUpload := doRequest(t, fiberServer, http.MethodPost, "/api/upload", writer.FormDataContentType(), uploadBody.String(), "")
	breezeUpload := doRequest(t, breezeServer, http.MethodPost, "/api/upload", writer.FormDataContentType(), uploadBody.String(), "")
	for _, result := range []httpResult{fiberUpload, breezeUpload} {
		got := decodeJSONMap(t, result.body)
		if result.status != http.StatusOK || got["name"] != "payload.txt" || got["body"] != "small upload" || got["note"] != "upload-note" || got["size"] != float64(len("small upload")) {
			t.Fatalf("upload adapter mismatch: status=%d body=%v", result.status, got)
		}
	}
	if !equalJSONMap(decodeJSONMap(t, fiberUpload.body), decodeJSONMap(t, breezeUpload.body)) {
		t.Fatalf("upload responses differ: Fiber=%s Breeze=%s", fiberUpload.body, breezeUpload.body)
	}

	fiberStatic := doRequest(t, fiberServer, http.MethodGet, "/static/hello.txt", "", "", "")
	breezeStatic := doRequest(t, breezeServer, http.MethodGet, "/static/hello.txt", "", "", "")
	if fiberStatic.status != http.StatusOK || breezeStatic.status != http.StatusOK || string(fiberStatic.body) != "static fixture" || string(breezeStatic.body) != "static fixture" {
		t.Fatalf("static serving mismatch: Fiber=%d %q Breeze=%d %q", fiberStatic.status, fiberStatic.body, breezeStatic.status, breezeStatic.body)
	}
	if fiberStatic.headers.Get("X-App") == "" || breezeStatic.headers.Get("X-App") == "" {
		t.Fatal("middleware was not composed with static serving")
	}

	if err := breezeServer.stop(); err != nil {
		t.Fatalf("Breeze graceful shutdown failed: %v", err)
	}
	if err := fiberServer.stop(); err != nil {
		t.Fatalf("Fiber graceful shutdown failed: %v", err)
	}
}

func BenchmarkMatchedW2EchoRoute(b *testing.B) {
	for _, framework := range []string{"Fiber", "Breeze"} {
		b.Run(framework, func(b *testing.B) {
			staticDir := b.TempDir()
			var server runningServer
			if framework == "Fiber" {
				server = startFiberServer(b, staticDir)
			} else {
				server = startBreezeServer(b, staticDir, true)
			}
			client := server.client
			url := server.base + "/api/echo/bench-user?name=benchmark&count=1"
			b.ReportAllocs()
			b.ResetTimer()
			b.RunParallel(func(pb *testing.PB) {
				for pb.Next() {
					response, err := client.Get(url)
					if err != nil {
						b.Errorf("request failed: %v", err)
						return
					}
					_, _ = io.Copy(io.Discard, response.Body)
					_ = response.Body.Close()
					if response.StatusCode != http.StatusOK {
						b.Errorf("unexpected status %d", response.StatusCode)
						return
					}
				}
			})
			b.StopTimer()
			if err := server.stop(); err != nil {
				b.Fatalf("server shutdown failed: %v", err)
			}
		})
	}
}

func startFiberServer(tb testing.TB, staticDir string) runningServer {
	tb.Helper()
	app := fiber.New(fiber.Config{
		DisableStartupMessage: true,
		ErrorHandler: func(ctx *fiber.Ctx, err error) error {
			ctx.Status(fiber.StatusBadRequest)
			return ctx.JSON(map[string]string{"error": err.Error()})
		},
	})
	app.Use(func(ctx *fiber.Ctx) error {
		err := ctx.Next()
		ctx.Set("X-App", "fiber")
		return err
	})
	webApiInitRoutesWithDomain(app, domain.NewDomain())
	app.Static("/static", staticDir)
	listener, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		tb.Fatal(err)
	}
	address := listener.Addr().String()
	runDone := make(chan error, 1)
	go func() { runDone <- app.Listener(listener) }()
	client := &http.Client{Timeout: 5 * time.Second}
	base := "http://" + address
	waitForHTTPServer(tb, client, base+"/api/echo/ready")
	var once sync.Once
	var stopErr error
	server := runningServer{client: client, base: base, stop: func() error {
		once.Do(func() {
			ctx, cancel := context.WithTimeout(context.Background(), 3*time.Second)
			defer cancel()
			stopErr = app.ShutdownWithContext(ctx)
			select {
			case runErr := <-runDone:
				if stopErr == nil && runErr != nil {
					stopErr = runErr
				}
			case <-ctx.Done():
				stopErr = ctx.Err()
			}
		})
		return stopErr
	}}
	tb.Cleanup(func() { _ = server.stop() })
	return server
}

func startBreezeServer(tb testing.TB, staticDir string, multiCore bool) runningServer {
	tb.Helper()
	port := freePort(tb)
	router := breeze.NewRouter()
	router.Use(func(ctx *breeze.Context) {
		ctx.Next()
		ctx.SetHeader("X-App", "breeze")
	})
	webApiInitBreezeRoutesWithDomain(router, domain.NewDomain())
	router.ServeStatic("/static", staticDir)
	pool := breeze.NewWorkerPool(4)
	app := breeze.New(router, pool)
	runDone := make(chan error, 1)
	go func() { runDone <- app.Run(port, multiCore) }()
	client := &http.Client{Timeout: 5 * time.Second}
	base := "http://127.0.0.1:" + strconv.Itoa(port)
	waitForHTTPServer(tb, client, base+"/api/echo/ready")
	var once sync.Once
	var stopErr error
	server := runningServer{client: client, base: base, stop: func() error {
		once.Do(func() {
			ctx, cancel := context.WithTimeout(context.Background(), 3*time.Second)
			defer cancel()
			stopErr = gnet.Stop(ctx, "tcp://:"+strconv.Itoa(port))
			if stopErr == nil {
				pool.Shutdown(ctx)
			}
			select {
			case runErr := <-runDone:
				if stopErr == nil && runErr != nil {
					stopErr = runErr
				}
			case <-ctx.Done():
				stopErr = ctx.Err()
			}
		})
		return stopErr
	}}
	tb.Cleanup(func() { _ = server.stop() })
	return server
}

func freePort(tb testing.TB) int {
	tb.Helper()
	listener, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		tb.Fatal(err)
	}
	port := listener.Addr().(*net.TCPAddr).Port
	if err := listener.Close(); err != nil {
		tb.Fatal(err)
	}
	return port
}

func waitForHTTPServer(tb testing.TB, client *http.Client, url string) {
	tb.Helper()
	deadline := time.Now().Add(5 * time.Second)
	for time.Now().Before(deadline) {
		response, err := client.Get(url)
		if err == nil {
			_, _ = io.Copy(io.Discard, response.Body)
			_ = response.Body.Close()
			if response.StatusCode == http.StatusOK {
				return
			}
		}
		time.Sleep(10 * time.Millisecond)
	}
	tb.Fatalf("server did not become ready at %s", url)
}

func doRequest(tb testing.TB, server runningServer, method, path, contentType, body, cookie string) httpResult {
	tb.Helper()
	req, err := http.NewRequest(method, server.base+path, strings.NewReader(body))
	if err != nil {
		tb.Fatal(err)
	}
	if contentType != "" {
		req.Header.Set("Content-Type", contentType)
	}
	if cookie != "" {
		req.Header.Set("Cookie", cookie)
	}
	response, err := server.client.Do(req)
	if err != nil {
		tb.Fatal(err)
	}
	defer response.Body.Close()
	responseBody, err := io.ReadAll(response.Body)
	if err != nil {
		tb.Fatal(err)
	}
	return httpResult{status: response.StatusCode, headers: response.Header.Clone(), body: responseBody}
}

func decodeJSONMap(tb testing.TB, data []byte) map[string]any {
	tb.Helper()
	var result map[string]any
	if err := json.Unmarshal(data, &result); err != nil {
		tb.Fatalf("invalid JSON response %q: %v", data, err)
	}
	return result
}

func equalJSONMap(left, right map[string]any) bool {
	leftJSON, _ := json.Marshal(left)
	rightJSON, _ := json.Marshal(right)
	return bytes.Equal(leftJSON, rightJSON)
}
