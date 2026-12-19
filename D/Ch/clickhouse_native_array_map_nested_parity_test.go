package Ch

import (
	"encoding/json"
	"os"
	"reflect"
	"strings"
	"testing"

	"github.com/ClickHouse/clickhouse-go/v2/lib/column"
)

const arrayMapNestedType = "Tuple(values Array(Map(String, Map(Int32, Nullable(String)))))"

type arrayMapNestedRow struct {
	Values []map[string]map[int32]*string `json:"values"`
}

func TestClickHouseArrayMapNestedJSONParity(t *testing.T) {
	fixture, err := os.ReadFile("Native/testdata/array_map_nested.jsonl")
	if err != nil {
		t.Fatal(err)
	}
	wantLines := strings.Split(strings.TrimSpace(string(fixture)), "\n")
	if len(wantLines) != 2 {
		t.Fatalf("fixture has %d rows, want 2", len(wantLines))
	}

	ctx := &column.ServerContext{}
	root, err := column.Type(arrayMapNestedType).Column("", ctx)
	if err != nil {
		t.Fatal(err)
	}
	value := "one"
	rows := []map[string]any{
		{"values": []map[string]map[int32]*string{
			{"empty": {}, "inner": {-2: nil, 1: &value}},
			{},
		}},
		{"values": []map[string]map[int32]*string{}},
	}
	for i, row := range rows {
		if err := root.AppendRow(row); err != nil {
			t.Fatalf("append row %d: %v", i, err)
		}
		var rowValue arrayMapNestedRow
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
