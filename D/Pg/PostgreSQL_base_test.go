package Pg

import (
	"database/sql"
	"encoding/json"
	"reflect"
	"testing"
)

func TestBaseJSONValueHelpersOracle(t *testing.T) {
	base := Base{
		Id:       42,
		Table:    "sample_records",
		UniqueId: sql.NullString{String: "record-key", Valid: true},
		DataStr:  `{"name":"Ada","active":true,"count":7,"ratio":1.25,"items":[1,"two",true],"meta":{"role":"admin"}}`,
	}
	data := base.DataToMap()
	if data.GetStr("name") != "Ada" || !base.GetBool("active") || base.GetInt("count") != 7 || base.GetFloat("ratio") != 1.25 {
		t.Fatalf("Base accessors returned unexpected values: %#v", data)
	}
	if !reflect.DeepEqual(base.GetArr("items"), []any{float64(1), "two", true}) {
		t.Fatalf("Base.GetArr(items) = %#v", base.GetArr("items"))
	}
	if base.GetMSX("meta").GetStr("role") != "admin" {
		t.Fatal("Base.GetMSX(meta) did not return nested map")
	}
	if base.GetId() != 42 || base.GetUniqueId() != "record-key" {
		t.Fatal("Base identity accessors returned unexpected values")
	}
	base.SetVal("extra", "ok")
	encoded := base.MapToData()
	var got map[string]any
	if err := json.Unmarshal([]byte(encoded), &got); err != nil {
		t.Fatalf("Base.MapToData() = %q: %v", encoded, err)
	}
	if got["extra"] != "ok" || got["name"] != "Ada" {
		t.Fatalf("Base.MapToData() lost values: %#v", got)
	}
}
