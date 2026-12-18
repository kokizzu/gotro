package Pg

import (
	"bytes"
	"reflect"
	"strings"
	"testing"

	"github.com/kokizzu/gotro/M"
)

func TestPostgreSQLDynamicCRUDValues(t *testing.T) {
	values := M.SX{
		"active":         true,
		"created_by":     int64(999),
		"data":           `{"role":"editor"}`,
		"name":           "Mixed insert",
		"nullable_value": nil,
		"score":          int64(31),
		"unique_id":      "mixed-insert-key",
	}

	query, params := GenInsert("sample_records", values)
	columnsText, ok := strings.CutPrefix(query, "INSERT INTO sample_records( ")
	if !ok {
		t.Fatalf("GenInsert() query = %q, missing INSERT prefix", query)
	}
	columnsText, _, ok = strings.Cut(columnsText, " ) VALUES ( ")
	if !ok || len(params) != 7 {
		t.Fatalf("GenInsert() query/params = %q / %#v", query, params)
	}
	columns := strings.Split(columnsText, ", ")
	if len(columns) != len(params) {
		t.Fatalf("GenInsert() has %d columns and %d params: %q / %#v", len(columns), len(params), query, params)
	}
	for index, column := range columns {
		if want, exists := values[column]; !exists || !reflect.DeepEqual(params[index], want) {
			t.Fatalf("GenInsert() parameter for %q = %#v, want %#v", column, params[index], want)
		}
	}

	updateValues := M.SX{
		"active":         false,
		"data":           []byte(`{"role":"admin"}`),
		"name":           "Mixed update",
		"nullable_value": nil,
		"score":          int64(42),
		"unique_id":      "",
		"updated_by":     int64(999),
	}
	updateQuery, updateParams := GenUpdateId("sample_records", 43, updateValues)
	if !strings.HasPrefix(updateQuery, "UPDATE sample_records SET ") || !strings.HasSuffix(updateQuery, " WHERE id = 43") {
		t.Fatalf("GenUpdateId() query = %q", updateQuery)
	}
	setText := strings.TrimSuffix(strings.TrimPrefix(updateQuery, "UPDATE sample_records SET "), " WHERE id = 43")
	assignments := strings.Split(setText, ", ")
	if len(assignments) != len(updateParams) || len(assignments) != len(updateValues)-1 {
		t.Fatalf("GenUpdateId() query/params = %q / %#v", updateQuery, updateParams)
	}
	for index, assignment := range assignments {
		column, _, found := strings.Cut(assignment, " = $")
		if !found || column == "unique_id" {
			t.Fatalf("GenUpdateId() included invalid assignment %q in %q", assignment, updateQuery)
		}
		if want, exists := updateValues[column]; !exists || !reflect.DeepEqual(updateParams[index], want) {
			t.Fatalf("GenUpdateId() parameter for %q = %#v, want %#v", column, updateParams[index], want)
		}
	}
	if !containsBytes(updateParams, []byte(`{"role":"admin"}`)) {
		t.Fatalf("GenUpdateId() lost the binary JSON payload: %#v", updateParams)
	}
}

func containsBytes(values []any, want []byte) bool {
	for _, value := range values {
		if got, ok := value.([]byte); ok && bytes.Equal(got, want) {
			return true
		}
	}
	return false
}
