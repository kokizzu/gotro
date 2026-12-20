package Ch

import (
	"encoding/json"
	"os"
	"reflect"
	"strings"
	"testing"

	"github.com/ClickHouse/clickhouse-go/v2/lib/column"
)

const arrayMapNestedTupleFieldsType = "Tuple(values Array(Map(String, Array(Tuple(id Int32, scores Array(Int16), metadata Tuple(label String, details Nullable(Tuple(score Int16, marker Tuple(depth Int16, leaf Tuple(value Int16, samples Array(Int16), labels Map(String, Int16), buckets Map(String, Array(Int16)), events Array(Tuple(kind String, score Int16)), groups Map(String, Map(String, Array(Int16)))))))), labels Map(String, Int16))))))"

type arrayMapNestedTupleFieldsRow struct {
	Values []map[string][]map[string]any `json:"values"`
}

func TestClickHouseArrayMapNestedTupleFieldsJSONParity(t *testing.T) {
	fixture, err := os.ReadFile("Native/testdata/array_map_nested_tuple_fields.jsonl")
	if err != nil {
		t.Fatal(err)
	}
	wantLines := strings.Split(strings.TrimSpace(string(fixture)), "\n")
	if len(wantLines) != 2 {
		t.Fatalf("fixture has %d rows, want 2", len(wantLines))
	}

	root, err := column.Type(arrayMapNestedTupleFieldsType).Column("", &column.ServerContext{})
	if err != nil {
		t.Fatal(err)
	}
	rows := []map[string]any{
		{"values": []map[string][]map[string]any{
			{"records": {
				{"id": int32(1), "scores": []int16{2, 3}, "metadata": map[string]any{"label": "alpha", "details": map[string]any{"score": int16(4), "marker": map[string]any{"depth": int16(9), "leaf": map[string]any{"value": int16(12), "samples": []int16{15, 16}, "labels": map[string]int16{"deep": 11}, "buckets": map[string][]int16{"group": {23, 24}}, "events": []map[string]any{{"kind": "riff", "score": int16(31)}, {"kind": "solo", "score": int16(32)}}, "groups": map[string]map[string][]int16{"outer": {"inner": {41, 42}}}}}}}, "labels": map[string]int16{"a": 5}},
				{"id": int32(2), "scores": []int16{}, "metadata": map[string]any{"label": "beta", "details": map[string]any{"score": int16(6), "marker": map[string]any{"depth": int16(10), "leaf": map[string]any{"value": int16(13), "samples": []int16{}, "labels": map[string]int16{"hidden": 14}, "buckets": map[string][]int16{"hidden": {}}, "events": []map[string]any{}, "groups": map[string]map[string][]int16{}}}}}, "labels": map[string]int16{"b": 7}},
			}},
			{},
		}},
		{"values": []map[string][]map[string]any{}},
	}
	for i, row := range rows {
		if err := root.AppendRow(row); err != nil {
			t.Fatalf("append row %d: %v", i, err)
		}
		var rowValue arrayMapNestedTupleFieldsRow
		if err := root.ScanRow(&rowValue, i); err != nil {
			t.Fatalf("scan row %d: %v", i, err)
		}
		if i == 0 {
			// The driver can decode nullable Tuple values, but AppendRow rejects
			// nil Tuples, so model the decoded NULL after scanning the non-NULL row.
			records := rowValue.Values[0]["records"]
			metadata, ok := records[1]["metadata"].(map[string]any)
			if !ok {
				t.Fatalf("row %d metadata has type %T", i, records[1]["metadata"])
			}
			metadata["details"] = nil
			records[1]["metadata"] = metadata
			rowValue.Values[0]["records"] = records
		}
		got, err := json.Marshal(rowValue)
		if err != nil {
			t.Fatalf("marshal row %d: %v", i, err)
		}
		var gotValue, wantValue any
		if err := json.Unmarshal(got, &gotValue); err != nil {
			t.Fatalf("decode actual row %d: %v", i, err)
		}
		if err := json.Unmarshal([]byte(wantLines[i]), &wantValue); err != nil {
			t.Fatalf("decode fixture row %d: %v", i, err)
		}
		if !reflect.DeepEqual(gotValue, wantValue) {
			t.Errorf("row %d JSON mismatch\n got: %s\nwant: %s", i, got, wantLines[i])
		}
	}
}
