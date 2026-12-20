package Ms

import (
	"io"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/meilisearch/meilisearch-go"

	"github.com/kokizzu/gotro/A"
)

func TestMeiliTypedInputSDKBehavior(t *testing.T) {
	var requests []string
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		body, err := io.ReadAll(r.Body)
		if err != nil {
			t.Errorf("read %s %s body: %v", r.Method, r.URL.Path, err)
		}
		requests = append(requests, r.Method+" "+r.URL.Path+"\n"+string(body))
		w.Header().Set("Content-Type", "application/json")
		switch {
		case r.Method == http.MethodPost && r.URL.Path == "/indexes/songs/search":
			_, _ = w.Write([]byte(`{"hits":[]}`))
		case r.Method == http.MethodPost && r.URL.Path == "/indexes/songs/documents":
			w.WriteHeader(http.StatusAccepted)
			_, _ = w.Write([]byte(`{"taskUid":42,"status":"enqueued"}`))
		case r.Method == http.MethodGet && r.URL.Path == "/tasks/42":
			_, _ = w.Write([]byte(`{"uid":42,"status":"succeeded"}`))
		default:
			http.NotFound(w, r)
		}
	}))
	defer server.Close()

	adapter := &Meili{ServiceManager: meilisearch.New(server.URL)}
	request := &meilisearch.SearchRequest{Query: "old", Limit: 2, IndexUID: "wrong"}
	if _, err := adapter.Query("songs", "typed", request); err != nil {
		t.Fatalf("Query returned error: %v", err)
	}
	if request.Query != "typed" || request.IndexUID != "" {
		t.Fatalf("Query request after call = %#v, want q override and cleared IndexUID", request)
	}
	rows := A.MSX{{"id": 2, "name": "typed"}}
	if _, err := adapter.UpsertOne("songs", rows); err != nil {
		t.Fatalf("UpsertOne returned error: %v", err)
	}

	want := []string{
		"POST /indexes/songs/search\n{\"limit\":2,\"q\":\"typed\",\"hybrid\":null}",
		"POST /indexes/songs/documents\n[{\"id\":2,\"name\":\"typed\"}]",
		"GET /tasks/42\n",
	}
	if len(requests) != len(want) {
		t.Fatalf("requests = %d, want %d: %#v", len(requests), len(want), requests)
	}
	for i := range want {
		if requests[i] != want[i] {
			t.Errorf("request %d = %q, want %q", i+1, requests[i], want[i])
		}
	}
}

func TestWaitForTaskReturnsFailedTerminalTask(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodGet || r.URL.Path != "/tasks/42" {
			http.NotFound(w, r)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(`{"taskUid":42,"status":"failed","error":{"message":"invalid document"}}`))
	}))
	defer server.Close()

	task, err := meilisearch.New(server.URL).WaitForTask(42, 0)
	if err != nil {
		t.Fatalf("WaitForTask returned an error for a terminal failed task: %v", err)
	}
	if task == nil || task.Status != meilisearch.TaskStatusFailed {
		t.Fatalf("WaitForTask task = %#v, want failed terminal task", task)
	}
	if task.Error.Message != "invalid document" {
		t.Fatalf("WaitForTask task error message = %q, want %q", task.Error.Message, "invalid document")
	}
}
