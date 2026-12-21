package Ch

import (
	"encoding/json"
	"os"
	"reflect"
	"strings"
	"testing"

	"github.com/ClickHouse/clickhouse-go/v2/lib/column"
)

const arrayTupleNestedArrayTupleType = "Array(Tuple(id Int32, events Array(Tuple(kind String, score Int16))))"
const deepArrayTupleNestedArrayTupleType = "Array(Tuple(id Int32, events Array(Tuple(kind String, attempts Array(Tuple(code Int16))))))"
const fourLevelArrayTupleNestedArrayTupleType = "Array(Tuple(id Int32, events Array(Tuple(kind String, attempts Array(Tuple(code Int16, details Array(Tuple(value Int16))))))))"
const fiveLevelArrayTupleNestedArrayTupleType = "Array(Tuple(id Int32, events Array(Tuple(kind String, attempts Array(Tuple(code Int16, details Array(Tuple(value Int16, markers Array(Tuple(flag Int16))))))))))"

func TestClickHouseArrayTupleNestedArrayTupleJSONParity(t *testing.T) {
	fixture, err := os.ReadFile("Native/testdata/array_tuple_nested_array_tuple.jsonl")
	if err != nil {
		t.Fatal(err)
	}
	wantLines := strings.Split(strings.TrimSpace(string(fixture)), "\n")
	if len(wantLines) != 2 {
		t.Fatalf("fixture has %d rows, want 2", len(wantLines))
	}

	root, err := column.Type(arrayTupleNestedArrayTupleType).Column("", &column.ServerContext{})
	if err != nil {
		t.Fatal(err)
	}
	rows := [][][]any{
		{
			{int32(1), [][]any{{"riff", int16(31)}, {"solo", int16(32)}}},
			{int32(2), [][]any{}},
		},
		{},
	}
	for i, row := range rows {
		if err := root.AppendRow(row); err != nil {
			t.Fatalf("append row %d: %v", i, err)
		}
		var decoded []map[string]any
		if err := root.ScanRow(&decoded, i); err != nil {
			t.Fatalf("scan row %d: %v", i, err)
		}
		got, err := json.Marshal(decoded)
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

func TestClickHouseDeepArrayTupleJSONParity(t *testing.T) {
	fixture, err := os.ReadFile("Native/testdata/array_tuple_deep_nested_array_tuple.jsonl")
	if err != nil {
		t.Fatal(err)
	}
	wantLines := strings.Split(strings.TrimSpace(string(fixture)), "\n")
	if len(wantLines) != 2 {
		t.Fatalf("fixture has %d rows, want 2", len(wantLines))
	}

	root, err := column.Type(deepArrayTupleNestedArrayTupleType).Column("", &column.ServerContext{})
	if err != nil {
		t.Fatal(err)
	}
	rows := [][][]any{
		{
			{int32(1), [][]any{
				{"riff", [][]any{{int16(11)}}},
				{"solo", [][]any{}},
			}},
		},
		{},
	}
	for i, row := range rows {
		if err := root.AppendRow(row); err != nil {
			t.Fatalf("append row %d: %v", i, err)
		}
		var decoded []map[string]any
		if err := root.ScanRow(&decoded, i); err != nil {
			t.Fatalf("scan row %d: %v", i, err)
		}
		got, err := json.Marshal(decoded)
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

func TestClickHouseFourLevelArrayTupleJSONParity(t *testing.T) {
	fixture, err := os.ReadFile("Native/testdata/array_tuple_four_level_nested_array_tuple.jsonl")
	if err != nil {
		t.Fatal(err)
	}
	wantLines := strings.Split(strings.TrimSpace(string(fixture)), "\n")
	if len(wantLines) != 1 {
		t.Fatalf("fixture has %d rows, want 1", len(wantLines))
	}

	root, err := column.Type(fourLevelArrayTupleNestedArrayTupleType).Column("", &column.ServerContext{})
	if err != nil {
		t.Fatal(err)
	}
	rows := [][][]any{{
		{int32(1), [][]any{
			{"riff", [][]any{
				{int16(11), [][]any{{int16(111)}, {int16(112)}}},
				{int16(12), [][]any{}},
			}},
			{"solo", [][]any{}},
		}},
		{int32(2), [][]any{}},
	}}
	for i, row := range rows {
		if err := root.AppendRow(row); err != nil {
			t.Fatalf("append row %d: %v", i, err)
		}
		var decoded []map[string]any
		if err := root.ScanRow(&decoded, i); err != nil {
			t.Fatalf("scan row %d: %v", i, err)
		}
		got, err := json.Marshal(decoded)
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

func TestClickHouseFiveLevelArrayTupleJSONParity(t *testing.T) {
	fixture, err := os.ReadFile("Native/testdata/array_tuple_five_level_nested_array_tuple.jsonl")
	if err != nil {
		t.Fatal(err)
	}
	wantLines := strings.Split(strings.TrimSpace(string(fixture)), "\n")
	if len(wantLines) != 1 {
		t.Fatalf("fixture has %d rows, want 1", len(wantLines))
	}

	root, err := column.Type(fiveLevelArrayTupleNestedArrayTupleType).Column("", &column.ServerContext{})
	if err != nil {
		t.Fatal(err)
	}
	rows := [][][]any{{
		{int32(1), [][]any{
			{"riff", [][]any{
				{int16(11), [][]any{
					{int16(111), [][]any{{int16(1111)}, {int16(1112)}}},
					{int16(112), [][]any{}},
				}},
				{int16(12), [][]any{}},
			}},
			{"solo", [][]any{}},
		}},
		{int32(2), [][]any{}},
	}}
	for i, row := range rows {
		if err := root.AppendRow(row); err != nil {
			t.Fatalf("append row %d: %v", i, err)
		}
		var decoded []map[string]any
		if err := root.ScanRow(&decoded, i); err != nil {
			t.Fatalf("scan row %d: %v", i, err)
		}
		got, err := json.Marshal(decoded)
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
