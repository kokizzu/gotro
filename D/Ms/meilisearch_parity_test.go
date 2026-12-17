package Ms

import (
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/meilisearch/meilisearch-go"
)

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
