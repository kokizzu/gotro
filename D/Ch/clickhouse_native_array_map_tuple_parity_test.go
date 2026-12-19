package Ch

import (
	"encoding/json"
	"os"
	"reflect"
	"strings"
	"testing"

	"github.com/ClickHouse/clickhouse-go/v2/lib/column"
)

const arrayMapTupleType = "Tuple(values Array(Map(String, Tuple(caption String, score Int32))))"

type arrayMapTupleRow struct {
	Values []map[string]map[string]any `json:"values"`
}

func TestClickHouseArrayMapTupleJSONParity(t *testing.T) {
	fixture, err := os.ReadFile("Native/testdata/array_map_tuple.jsonl")
	if err != nil {
		t.Fatal(err)
	}
	wantLines := strings.Split(strings.TrimSpace(string(fixture)), "\n")
	if len(wantLines) != 2 {
		t.Fatalf("fixture has %d rows, want 2", len(wantLines))
	}

	ctx := &column.ServerContext{}
	root, err := column.Type(arrayMapTupleType).Column("", ctx)
	if err != nil {
		t.Fatal(err)
	}
	rows := []map[string]any{
		{"values": []map[string]map[string]any{
			{
				"first":  {"caption": "one", "score": int32(10)},
				"second": {"caption": "two", "score": int32(20)},
			},
			{},
		}},
		{"values": []map[string]map[string]any{}},
	}
	for i, row := range rows {
		if err := root.AppendRow(row); err != nil {
			t.Fatalf("append row %d: %v", i, err)
		}
		var rowValue arrayMapTupleRow
		if err := root.ScanRow(&rowValue, i); err != nil {
			t.Fatalf("scan row %d: %v", i, err)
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
