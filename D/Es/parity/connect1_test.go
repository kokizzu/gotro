package parity_test

import (
	"net/http"
	"net/http/httptest"
	"sync/atomic"
	"testing"

	Es "github.com/kokizzu/gotro/D/Es"
)

func TestConnect1PingsConfiguredRoot(t *testing.T) {
	var getCount atomic.Int64
	var headCount atomic.Int64
	var unexpected atomic.Int64
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path != "/" {
			unexpected.Add(1)
			http.NotFound(w, r)
			return
		}
		switch r.Method {
		case http.MethodHead:
			headCount.Add(1)
			w.WriteHeader(http.StatusOK)
		case http.MethodGet:
			getCount.Add(1)
			w.Header().Set("Content-Type", "application/json")
			_, _ = w.Write([]byte(`{"name":"node","cluster_name":"gotro","version":{"number":"8.0.0"},"tagline":"You Know, for Search"}`))
		default:
			unexpected.Add(1)
			http.NotFound(w, r)
		}
	}))
	defer server.Close()

	client := Es.Connect1(server.URL, false)
	if client == nil {
		t.Fatal("Connect1 returned a nil client")
	}
	client.Stop()

	if getCount.Load() != 1 {
		t.Fatalf("GET / requests = %d, want 1 explicit startup ping", getCount.Load())
	}
	if headCount.Load() == 0 {
		t.Fatal("Connect1 did not perform its client's startup health check")
	}
	if unexpected.Load() != 0 {
		t.Fatalf("unexpected requests = %d", unexpected.Load())
	}
}
