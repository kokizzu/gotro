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

func TestPostgreSQLQuoteAliases(t *testing.T) {
	tests := []struct {
		name string
		got  string
		want string
	}{
		{name: "Z", got: Z(" <tag> "), want: "'&lt;tag&gt;'"},
		{name: "ZZ", got: ZZ(` "quoted" `), want: `"&quot;quoted&quot;"`},
		{name: "ZJ", got: ZJ("a\"b\n"), want: `"a\"b\n"`},
		{name: "ZI", got: ZI(-42), want: "'-42'"},
		{name: "ZLIKE", got: ZLIKE(" a\"b% "), want: `'%a&quot;b\%%'`},
		{name: "ZJLIKE", got: ZJLIKE(" a\"b% "), want: `'%a"b\%%'`},
		{name: "ZS", got: ZS(" <x> "), want: "' &lt;x&gt; '"},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			if test.got != test.want {
				t.Fatalf("%s = %q, want %q", test.name, test.got, test.want)
			}
		})
	}
}
