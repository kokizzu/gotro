package Pg

import (
	"database/sql/driver"
	"encoding/json"
	"strings"
	"testing"
)

func newDynamicProjectionDB(t *testing.T, result string) (*RDBMS, *checkedArrayState) {
	t.Helper()
	state := &checkedArrayState{
		columns: []string{"value"},
		rows:    [][]driver.Value{{[]byte(result)}},
	}
	return newCheckedArrayDB(t, state), state
}

func assertDynamicProjectionJSON(t *testing.T, value any, want string) {
	t.Helper()
	encoded, err := json.Marshal(value)
	if err != nil {
		t.Fatalf("JSON encoding result: %v", err)
	}
	if string(encoded) != want {
		t.Fatalf("JSON result = %s, want %s", encoded, want)
	}
}

func assertDynamicProjectionQuery(t *testing.T, state *checkedArrayState, sqlFragment string) {
	t.Helper()
	if !strings.Contains(state.query, "SELECT $1::text AS sample") {
		t.Fatalf("query %q does not embed the original parameterized query", state.query)
	}
	if !strings.Contains(state.query, sqlFragment) {
		t.Fatalf("query %q does not contain projection fragment %q", state.query, sqlFragment)
	}
	if len(state.args) != 1 || state.args[0].Value != "bound-value" {
		t.Fatalf("query args = %#v, want the original bound parameter", state.args)
	}
}

func TestPostgreSQLDynamicProjectionJSONParity(t *testing.T) {
	query := "SELECT $1::text AS sample"
	params := []any{"bound-value"}

	t.Run("QArray preserves ordered nested JSON values and NULL", func(t *testing.T) {
		db, state := newDynamicProjectionDB(t, `[[1,"two",null]]`)
		got := db.QArray(query, params...)
		assertDynamicProjectionJSON(t, got, `[[1,"two",null]]`)
		assertDynamicProjectionQuery(t, state, "json_agg(gotro_value.value ORDER BY gotro_value.ordinal)")
	})

	t.Run("QFirstArray preserves nested values", func(t *testing.T) {
		db, state := newDynamicProjectionDB(t, `["first",5,null]`)
		got := db.QFirstArray(query, params...)
		assertDynamicProjectionJSON(t, got, `["first",5,null]`)
		assertDynamicProjectionQuery(t, state, "LIMIT 1")
	})

	t.Run("QFirstMap preserves arrays and nested objects", func(t *testing.T) {
		db, state := newDynamicProjectionDB(t, `{"meta":{"enabled":true},"score":2.5}`)
		got := db.QFirstMap(query, params...)
		assertDynamicProjectionJSON(t, got, `{"meta":{"enabled":true},"score":2.5}`)
		assertDynamicProjectionQuery(t, state, "to_jsonb(gotro_row)")
	})

	t.Run("QMapArray preserves nested values and exact large integers", func(t *testing.T) {
		db, state := newDynamicProjectionDB(t, `[{"id":1,"meta":{"n":9007199254740993}},{"id":2,"meta":null}]`)
		got := db.QMapArray(query, params...)
		assertDynamicProjectionJSON(t, got, `[{"id":1,"meta":{"n":9007199254740993}},{"id":2,"meta":null}]`)
		meta, ok := got[0]["meta"].(map[string]any)
		if !ok {
			t.Fatalf("nested metadata = %#v, want object", got[0]["meta"])
		}
		number, ok := meta["n"].(json.Number)
		if !ok || number.String() != "9007199254740993" {
			t.Fatalf("large integer = %#v, want exact json.Number", meta["n"])
		}
		assertDynamicProjectionQuery(t, state, "jsonb_agg(gotro_data.value ORDER BY gotro_data.ordinal)")
	})

	t.Run("QMapArray preserves exact decimal and out-of-range integer tokens", func(t *testing.T) {
		db, _ := newDynamicProjectionDB(t, `[{"decimal":0.100000000000000005,"wide":18446744073709551616}]`)
		got := db.QMapArray(query, params...)
		assertDynamicProjectionJSON(t, got, `[{"decimal":0.100000000000000005,"wide":18446744073709551616}]`)
		decimal, decimalOK := got[0]["decimal"].(json.Number)
		wide, wideOK := got[0]["wide"].(json.Number)
		if !decimalOK || decimal.String() != "0.100000000000000005" {
			t.Fatalf("decimal = %#v, want exact json.Number", got[0]["decimal"])
		}
		if !wideOK || wide.String() != "18446744073709551616" {
			t.Fatalf("wide integer = %#v, want exact json.Number", got[0]["wide"])
		}
	})

	t.Run("QStrIdxArrMap preserves key-column order and nested values", func(t *testing.T) {
		db, state := newDynamicProjectionDB(t, `{"1":[1,{"a":true}]}`)
		got := db.QStrIdxArrMap(0, query, params...)
		assertDynamicProjectionJSON(t, got, `{"1":[1,{"a":true}]}`)
		assertDynamicProjectionQuery(t, state, "gotro_key.ordinal - 1 = 0")
	})

	t.Run("QStrShiftArrMap excludes the key column", func(t *testing.T) {
		db, state := newDynamicProjectionDB(t, `{"1":[{"a":true}]}`)
		got := db.QStrShiftArrMap(query, params...)
		assertDynamicProjectionJSON(t, got, `{"1":[{"a":true}]}`)
		assertDynamicProjectionQuery(t, state, "gotro_value.ordinal >= 2")
	})

	t.Run("QStrArrMap aliases the shifted projection", func(t *testing.T) {
		db, state := newDynamicProjectionDB(t, `{"1":["one"]}`)
		got := db.QStrArrMap(query, params...)
		assertDynamicProjectionJSON(t, got, `{"1":["one"]}`)
		assertDynamicProjectionQuery(t, state, "gotro_value.ordinal >= 2")
	})

	t.Run("QStrMapMap preserves nested objects", func(t *testing.T) {
		db, state := newDynamicProjectionDB(t, `{"one":{"id":"one","meta":{"a":[1,null]}}}`)
		got := db.QStrMapMap("id", query, params...)
		assertDynamicProjectionJSON(t, got, `{"one":{"id":"one","meta":{"a":[1,null]}}}`)
		assertDynamicProjectionQuery(t, state, "jsonb_object_agg")
		if !strings.Contains(state.query, "ORDER BY gotro_data.ordinal") {
			t.Fatalf("indexed projection does not define duplicate-key order: %q", state.query)
		}
	})
}

func TestPostgreSQLDynamicProjectionEmptyResultsKeepEmptyShapes(t *testing.T) {
	query := "SELECT 1 WHERE FALSE"

	t.Run("row and first-row arrays", func(t *testing.T) {
		for _, test := range []struct {
			name string
			call func(*RDBMS) any
		}{
			{name: "QArray", call: func(db *RDBMS) any { return db.QArray(query) }},
			{name: "QFirstArray", call: func(db *RDBMS) any { return db.QFirstArray(query) }},
		} {
			name, call := test.name, test.call
			t.Run(name, func(t *testing.T) {
				db, _ := newDynamicProjectionDB(t, `[]`)
				assertDynamicProjectionJSON(t, call(db), `[]`)
			})
		}
	})

	t.Run("first-row maps", func(t *testing.T) {
		db, _ := newDynamicProjectionDB(t, `{}`)
		assertDynamicProjectionJSON(t, db.QFirstMap(query), `{}`)
	})

	t.Run("map projections", func(t *testing.T) {
		for _, test := range []struct {
			name string
			call func(*RDBMS) any
		}{
			{name: "QStrIdxArrMap", call: func(db *RDBMS) any { return db.QStrIdxArrMap(0, query) }},
			{name: "QStrShiftArrMap", call: func(db *RDBMS) any { return db.QStrShiftArrMap(query) }},
			{name: "QStrArrMap", call: func(db *RDBMS) any { return db.QStrArrMap(query) }},
			{name: "QStrMapMap", call: func(db *RDBMS) any { return db.QStrMapMap("id", query) }},
		} {
			name, call := test.name, test.call
			t.Run(name, func(t *testing.T) {
				db, _ := newDynamicProjectionDB(t, `{}`)
				assertDynamicProjectionJSON(t, call(db), `{}`)
			})
		}
	})

	t.Run("row map array", func(t *testing.T) {
		db, _ := newDynamicProjectionDB(t, `[]`)
		assertDynamicProjectionJSON(t, db.QMapArray(query), `[]`)
	})
}
