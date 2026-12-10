package W2

import (
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"reflect"
	"strings"
	"testing"
)

func TestNewGooseGraphqlResolversPostsArgumentsAndExpandsPath(t *testing.T) {
	type requestBody map[string]any
	var received requestBody
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodPost {
			t.Errorf("method = %q, want POST", r.Method)
		}
		if r.URL.Path != "/api/users/42/ada%20lovelace" && r.URL.Path != "/api/users/42/ada lovelace" {
			t.Errorf("path = %q, want expanded route path", r.URL.Path)
		}
		if got := r.Header.Get("Authorization"); got != "Bearer request-token" {
			t.Errorf("authorization = %q, want forwarded token", got)
		}
		if got := r.Header.Get("Content-Type"); got != "application/json" {
			t.Errorf("content type = %q, want application/json", got)
		}
		if err := json.NewDecoder(r.Body).Decode(&received); err != nil {
			t.Errorf("decode request body: %v", err)
		}
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(`{"user":{"id":42,"name":"Ada"},"largeId":18446744073709551615,"ok":true}`))
	}))
	defer server.Close()

	resolvers, err := NewGooseGraphqlResolvers(GooseGraphqlResolverOptions{
		BaseURL:   server.URL,
		ApiPrefix: "/api",
		Client:    server.Client(),
		Headers: func(context.Context, string) (http.Header, error) {
			return http.Header{"Authorization": []string{"Bearer request-token"}}, nil
		},
	}, []GooseGraphqlResolverSpec{{Name: "GetUser", Path: "/users/:userId<int>/:slug"}})
	if err != nil {
		t.Fatalf("NewGooseGraphqlResolvers: %v", err)
	}

	got, err := resolvers["GetUser"](context.Background(), map[string]any{
		"userId": int64(42),
		"slug":   "ada lovelace",
		"limit":  3,
	})
	if err != nil {
		t.Fatalf("resolver call: %v", err)
	}
	want := map[string]any{
		"user":    map[string]any{"id": json.Number("42"), "name": "Ada"},
		"largeId": json.Number("18446744073709551615"),
		"ok":      true,
	}
	if !reflect.DeepEqual(got, want) {
		t.Fatalf("resolver result = %#v, want %#v", got, want)
	}
	if !reflect.DeepEqual(map[string]any(received), map[string]any{"userId": float64(42), "slug": "ada lovelace", "limit": float64(3)}) {
		t.Fatalf("request body = %#v", received)
	}
}

func TestNewGooseGraphqlResolversRejectsUnsafeOrInvalidRoutes(t *testing.T) {
	for _, test := range []struct {
		name  string
		route []GooseGraphqlResolverSpec
	}{
		{name: "duplicate operation", route: []GooseGraphqlResolverSpec{{Name: "Read", Path: "/read"}, {Name: "Read", Path: "/other"}}},
		{name: "empty operation", route: []GooseGraphqlResolverSpec{{Path: "/read"}}},
		{name: "absolute route", route: []GooseGraphqlResolverSpec{{Name: "Read", Path: "https://example.invalid/read"}}},
		{name: "query string", route: []GooseGraphqlResolverSpec{{Name: "Read", Path: "/read?mode=full"}}},
		{name: "dot segment", route: []GooseGraphqlResolverSpec{{Name: "Read", Path: "/read/../other"}}},
	} {
		t.Run(test.name, func(t *testing.T) {
			_, err := NewGooseGraphqlResolvers(GooseGraphqlResolverOptions{BaseURL: "http://localhost"}, test.route)
			if err == nil {
				t.Fatal("expected invalid route configuration to fail")
			}
		})
	}
}

func TestGooseGraphqlResolverRejectsMissingPathArgumentsAndWildcards(t *testing.T) {
	requests := 0
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		requests++
		_, _ = w.Write([]byte(`{"ok":true}`))
	}))
	defer server.Close()
	resolvers, err := NewGooseGraphqlResolvers(GooseGraphqlResolverOptions{BaseURL: server.URL, Client: server.Client()}, []GooseGraphqlResolverSpec{
		{Name: "ByID", Path: "/items/:id"},
		{Name: "Assets", Path: "/assets/*filepath"},
	})
	if err != nil {
		t.Fatalf("NewGooseGraphqlResolvers: %v", err)
	}
	if _, err := resolvers["ByID"](context.Background(), nil); err == nil || !strings.Contains(err.Error(), "id") {
		t.Fatalf("missing path argument error = %v, want id context", err)
	}
	if _, err := resolvers["Assets"](context.Background(), nil); err == nil || !strings.Contains(err.Error(), "wildcard") {
		t.Fatalf("wildcard path error = %v, want custom-resolver guidance", err)
	}
	if requests != 0 {
		t.Fatalf("request count = %d, want no request for invalid args/routes", requests)
	}
}

func TestExpandGooseGraphqlPathHandlesConstraintsAndRejectsTraversal(t *testing.T) {
	for _, test := range []struct {
		name string
		path string
		args map[string]any
		want string
		bad  bool
	}{
		{name: "typed parameter", path: "/users/:id<int>", args: map[string]any{"id": 42}, want: "/users/42"},
		{name: "embedded parameters", path: "/files/:name.:extension", args: map[string]any{"name": "song one", "extension": "mp3"}, want: "/files/song one.mp3"},
		{name: "regex plus is not wildcard", path: "/codes/:code<regex(^[A-Z]+$)>", args: map[string]any{"code": "AB+CD"}, want: "/codes/AB+CD"},
		{name: "optional parameter", path: "/middle/:id?/posts", want: "/middle//posts"},
		{name: "path traversal", path: "/users/:id", args: map[string]any{"id": "../admin"}, bad: true},
	} {
		t.Run(test.name, func(t *testing.T) {
			got, err := expandGooseGraphqlPath(test.path, test.args)
			if test.bad {
				if err == nil {
					t.Fatalf("expandGooseGraphqlPath(%q) = %q, want error", test.path, got)
				}
				return
			}
			if err != nil {
				t.Fatalf("expandGooseGraphqlPath(%q): %v", test.path, err)
			}
			if got != test.want {
				t.Fatalf("expandGooseGraphqlPath(%q) = %q, want %q", test.path, got, test.want)
			}
		})
	}
}

func TestGooseGraphqlResolverRejectsNonSuccessAndNonObjectResponses(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch r.URL.Path {
		case "/api/fail":
			w.WriteHeader(http.StatusUnauthorized)
			_, _ = w.Write([]byte("do not include this response body in errors"))
		case "/api/array":
			_, _ = w.Write([]byte(`[1,2,3]`))
		default:
			_, _ = w.Write([]byte(`{"ok":true}`))
		}
	}))
	defer server.Close()
	resolvers, err := NewGooseGraphqlResolvers(GooseGraphqlResolverOptions{BaseURL: server.URL, Client: server.Client()}, []GooseGraphqlResolverSpec{
		{Name: "Fail", Path: "/fail"},
		{Name: "Array", Path: "/array"},
	})
	if err != nil {
		t.Fatalf("NewGooseGraphqlResolvers: %v", err)
	}
	if _, err := resolvers["Fail"](context.Background(), nil); err == nil || !strings.Contains(err.Error(), "401") || strings.Contains(err.Error(), "do not include") {
		t.Fatalf("non-success error = %v, want sanitized HTTP status", err)
	}
	if _, err := resolvers["Array"](context.Background(), nil); err == nil || !strings.Contains(err.Error(), "JSON object") {
		t.Fatalf("non-object response error = %v, want JSON object requirement", err)
	}
}
