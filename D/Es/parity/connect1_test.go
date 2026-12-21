package parity_test

import (
	"io"
	"net/http"
	"net/http/httptest"
	"sync/atomic"
	"testing"

	Es "github.com/kokizzu/gotro/D/Es"
	"github.com/kokizzu/gotro/M"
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

func TestQueryRawSerializesGoSearchMap(t *testing.T) {
	const wantBody = `{"query":{"match":{"title":"goose"}},"size":10}`
	queryBodies := make(chan string, 1)
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path == "/" {
			if r.Method == http.MethodGet {
				w.Header().Set("Content-Type", "application/json")
				_, _ = w.Write([]byte(`{"name":"node","cluster_name":"gotro","version":{"number":"8.0.0"},"tagline":"You Know, for Search"}`))
			} else if r.Method == http.MethodHead {
				w.WriteHeader(http.StatusOK)
			} else {
				http.NotFound(w, r)
			}
			return
		}
		if r.Method != http.MethodPost || r.URL.Path != "/catalog/_search" {
			http.NotFound(w, r)
			return
		}
		body, err := io.ReadAll(r.Body)
		if err != nil {
			http.Error(w, err.Error(), http.StatusBadRequest)
			return
		}
		queryBodies <- string(body)
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(`{"hits":{"hits":[{"_id":"1","_source":{"title":"Goose"}}]}}`))
	}))
	defer server.Close()

	client := Es.Connect1(server.URL, false)
	defer client.Stop()
	adapter := &Es.Adapter{Client: client}
	var ids []string
	result := adapter.QueryRaw("catalog", M.SX{
		"size": 10,
		"query": M.SX{
			"match": M.SX{"title": "goose"},
		},
	}, func(id string, rawJSON []byte) bool {
		ids = append(ids, id)
		return false
	})
	if result == nil || len(ids) != 1 || ids[0] != "1" {
		t.Fatalf("QueryRaw result/callback = (%v, %v), want a result and hit id 1", result != nil, ids)
	}
	if got := <-queryBodies; got != wantBody {
		t.Fatalf("QueryRaw JSON body = %q, want %q", got, wantBody)
	}
}
