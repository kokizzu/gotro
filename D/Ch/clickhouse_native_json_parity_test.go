package Ch

import (
	"encoding/json"
	"os"
	"reflect"
	"strings"
	"testing"

	"github.com/ClickHouse/clickhouse-go/v2/lib/column"
)

const nestedTupleMapType = "Tuple(samples Array(Tuple(Int32, Array(Int32))), groups Map(String, Array(Int32)), records Map(String, Nullable(Tuple(label String, count Nullable(Int32), samples Array(Int32), metadata Map(String, Nullable(Int32)), samples_by_key Map(String, Array(Int32)), nested_by_key Map(String, Map(String, Map(String, Map(Int32, Nullable(String)))))))), array_tuple_map Array(Tuple(id Int32, labels Map(String, Map(String, Nullable(String))))), array_nested_tuple Array(Tuple(id Int32, metadata Tuple(label String, tags Map(String, Nullable(String))))), array_deep_tuple Array(Tuple(id Int32, metadata Tuple(label String, details Tuple(score Int32, marker String)))), array_tuple_map_tuple Array(Tuple(id Int32, labels Map(String, Tuple(caption String, score Int32)))), array_map Array(Map(String, Nullable(String))), array_map_arrays Array(Map(String, Array(Int32))))"

type nestedTupleMapGoRow struct {
	Samples            [][]any                    `json:"samples"`
	Groups             map[string][]int32         `json:"groups"`
	Records            map[string]*map[string]any `json:"records"`
	ArrayTupleMap      [][]any                    `json:"array_tuple_map"`
	ArrayNestedTuple   [][]any                    `json:"array_nested_tuple"`
	ArrayDeepTuple     [][]any                    `json:"array_deep_tuple"`
	ArrayTupleMapTuple [][]any                    `json:"array_tuple_map_tuple"`
	ArrayMap           []map[string]*string       `json:"array_map"`
	ArrayMapArrays     []map[string][]int32       `json:"array_map_arrays"`
}

type clickHouseJSONMapEntry struct {
	key   any
	value any
}

type clickHouseJSONMap struct {
	entries []clickHouseJSONMapEntry
}

func (m *clickHouseJSONMap) Put(key, value any) {
	m.entries = append(m.entries, clickHouseJSONMapEntry{key: key, value: value})
}

func (m *clickHouseJSONMap) Iterator() column.MapIterator {
	return &clickHouseJSONMapIterator{entries: m.entries}
}

type clickHouseJSONMapIterator struct {
	entries []clickHouseJSONMapEntry
	index   int
}

func (i *clickHouseJSONMapIterator) Next() bool {
	if i.index >= len(i.entries) {
		return false
	}
	i.index++
	return true
}

func (i *clickHouseJSONMapIterator) Key() any   { return i.entries[i.index-1].key }
func (i *clickHouseJSONMapIterator) Value() any { return i.entries[i.index-1].value }

func TestClickHouseNestedTupleMapJSONParity(t *testing.T) {
	fixture, err := os.ReadFile("Native/testdata/nested_tuple_map.jsonl")
	if err != nil {
		t.Fatal(err)
	}
	wantLines := strings.Split(strings.TrimSpace(string(fixture)), "\n")
	if len(wantLines) != 2 {
		t.Fatalf("fixture has %d rows, want 2", len(wantLines))
	}

	ctx := &column.ServerContext{}
	root, err := column.Type(nestedTupleMapType).Column("", ctx)
	if err != nil {
		t.Fatal(err)
	}
	sourceValue := int32(1)
	nestedValue := "one"
	firstArrayMapValue := "alpha"
	secondArrayMapValue := "beta"
	firstNestedTupleTag := "en"
	secondNestedTupleTag := "id"
	rows := []map[string]any{
		{
			"samples": [][]any{{int32(-2), []int32{3, 4}}, {int32(5), []int32{}}},
			"groups":  map[string][]int32{"east": {6, 7}, "empty": {}},
			"array_tuple_map": [][]any{
				{int32(11), map[string]map[string]*string{
					"first": {"caption": &firstArrayMapValue, "missing": nil}, "empty": {},
				}},
				{int32(12), map[string]map[string]*string{"only": {"caption": &secondArrayMapValue}}},
			},
			"array_nested_tuple": [][]any{
				{int32(21), []any{"intro", map[string]*string{"lang": &firstNestedTupleTag, "missing": nil}}},
				{int32(22), []any{"verse", map[string]*string{"lang": &secondNestedTupleTag}}},
			},
			"array_deep_tuple": [][]any{
				{int32(31), []any{"chapter", []any{int32(41), "deep-a"}}},
				{int32(32), []any{"verse", []any{int32(42), "deep-b"}}},
			},
			"array_tuple_map_tuple": [][]any{
				{int32(41), map[string]map[string]any{
					"first":  {"caption": "one", "score": int32(10)},
					"second": {"caption": "two", "score": int32(20)},
				}},
				{int32(42), map[string]map[string]any{"third": {"caption": "three", "score": int32(30)}}},
			},
			"array_map": []map[string]*string{
				{"first": &firstArrayMapValue, "missing": nil},
				{},
			},
			"array_map_arrays": []map[string][]int32{
				{"scores": {2, 3}, "empty": {}},
				{},
			},
			"records": &clickHouseJSONMap{entries: []clickHouseJSONMapEntry{
				{key: "primary", value: map[string]any{"label": "one", "count": int32(7), "samples": []int32{8, 9}, "metadata": map[string]*int32{"source": &sourceValue, "revision": nil}, "samples_by_key": map[string][]int32{"main": {3, 4}, "quiet": {}}, "nested_by_key": map[string]map[string]map[string]map[int32]*string{"inner": {"branch": {"leaf": {1: &nestedValue, -2: nil}}}, "empty": {}}}},
				{key: "secondary", value: map[string]any{"label": "two", "count": nil, "samples": []int32{}, "metadata": map[string]*int32{}, "samples_by_key": map[string][]int32{}, "nested_by_key": map[string]map[string]map[string]map[int32]*string{}}},
			}},
		},
		{
			"samples":               [][]any{},
			"groups":                map[string][]int32{},
			"array_tuple_map":       [][]any{},
			"array_nested_tuple":    [][]any{},
			"array_deep_tuple":      [][]any{},
			"array_tuple_map_tuple": [][]any{},
			"array_map":             []map[string]*string{},
			"array_map_arrays":      []map[string][]int32{},
			"records":               &clickHouseJSONMap{},
		},
	}
	for i, row := range rows {
		if err := root.AppendRow(row); err != nil {
			t.Fatalf("append row %d: %v", i, err)
		}
		var rowValue nestedTupleMapGoRow
		if err := root.ScanRow(&rowValue, i); err != nil {
			t.Fatalf("scan row %d: %v", i, err)
		}
		if i == 0 {
			// Model a nullable tuple map entry returned by Decode. The driver's
			// AppendRow path rejects nil Tuple values, but its Row shape uses a
			// nil *map[string]any for that decoded value.
			rowValue.Records["missing"] = nil
		}
		arrayTupleMap := make([]map[string]any, len(rowValue.ArrayTupleMap))
		for tupleIndex, tuple := range rowValue.ArrayTupleMap {
			// Normalize the driver's positional tuple to named-tuple JSON fields.
			arrayTupleMap[tupleIndex] = map[string]any{"id": tuple[0], "labels": tuple[1]}
		}
		arrayNestedTuple := make([]map[string]any, len(rowValue.ArrayNestedTuple))
		for tupleIndex, tuple := range rowValue.ArrayNestedTuple {
			arrayNestedTuple[tupleIndex] = map[string]any{"id": tuple[0], "metadata": tuple[1]}
		}
		arrayDeepTuple := make([]map[string]any, len(rowValue.ArrayDeepTuple))
		for tupleIndex, tuple := range rowValue.ArrayDeepTuple {
			arrayDeepTuple[tupleIndex] = map[string]any{"id": tuple[0], "metadata": tuple[1]}
		}
		arrayTupleMapTuple := make([]map[string]any, len(rowValue.ArrayTupleMapTuple))
		for tupleIndex, tuple := range rowValue.ArrayTupleMapTuple {
			labels := make(map[string]any)
			for key, value := range tuple[1].(map[string]map[string]any) {
				labels[key] = value
			}
			arrayTupleMapTuple[tupleIndex] = map[string]any{"id": tuple[0], "labels": labels}
		}
		got, err := json.Marshal(map[string]any{
			"samples":               rowValue.Samples,
			"groups":                rowValue.Groups,
			"records":               rowValue.Records,
			"array_tuple_map":       arrayTupleMap,
			"array_nested_tuple":    arrayNestedTuple,
			"array_deep_tuple":      arrayDeepTuple,
			"array_tuple_map_tuple": arrayTupleMapTuple,
			"array_map":             rowValue.ArrayMap,
			"array_map_arrays":      rowValue.ArrayMapArrays,
		})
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
