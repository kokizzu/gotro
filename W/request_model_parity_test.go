package W

import (
	"os"
	"strconv"
	"strings"
	"testing"

	"github.com/kokizzu/gotro/M"
)

func TestRequestModelSharedParityFixture(t *testing.T) {
	contents, err := os.ReadFile("request_model_parity.tsv")
	if err != nil {
		t.Fatal(err)
	}

	for lineNumber, line := range strings.Split(string(contents), "\n") {
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.Split(line, "|")
		if len(fields) != 8 {
			t.Fatalf("fixture line %d has %d fields: %q", lineNumber+1, len(fields), line)
		}

		ajax := Ajax{}
		if fields[5] != "-" {
			ajax.SX = M.SX{"info": fields[5]}
		}
		var model *RequestModel
		if fields[1] == "id" {
			model = NewRequestModel_ById_ByDbActor_ByAjax(fields[2], fields[4], ajax)
			if model.Id != fields[2] || model.Uniq != "" {
				t.Errorf("fixture %q constructor fields mismatch: %#v", fields[0], model)
			}
		} else if fields[1] == "uniq" {
			model = NewRequestModel_ByUniq_ByDbActor_ByAjax(fields[3], fields[4], ajax)
			if model.Uniq != fields[3] || model.Id != "" {
				t.Errorf("fixture %q constructor fields mismatch: %#v", fields[0], model)
			}
		} else {
			t.Fatalf("fixture %q has unknown constructor %q", fields[0], fields[1])
		}
		if model.DbActor != fields[4] || model.Ajax.SX == nil {
			t.Errorf("fixture %q default fields mismatch: %#v", fields[0], model)
		}
		if fields[5] == "-" {
			if len(model.Ajax.SX) != 0 {
				t.Errorf("fixture %q default Ajax should be empty: %#v", fields[0], model.Ajax.SX)
			}
		} else if model.Ajax.SX["info"] != fields[5] {
			t.Errorf("fixture %q existing Ajax was not preserved: %#v", fields[0], model.Ajax.SX)
		}
		if got, want := model.IdInt(), parseWantInt(t, fields[7], lineNumber+1); got != want {
			t.Errorf("fixture %q IdInt() = %d, want %d", fields[0], got, want)
		}
		model.Ctx = &Context{RequestCtx: newTestRequestCtx(fields[6], "http://example.test/model", "", "")}
		if got, want := model.IsAjax(), fields[6] == "POST"; got != want {
			t.Errorf("fixture %q IsAjax() = %t, want %t", fields[0], got, want)
		}
	}
}

func parseWantInt(t *testing.T, value string, lineNumber int) int64 {
	t.Helper()
	parsed, err := strconv.ParseInt(value, 10, 64)
	if err != nil {
		t.Fatalf("fixture line %d has invalid expected integer %q: %v", lineNumber, value, err)
	}
	return parsed
}
