package Pg

import (
	"database/sql/driver"
	"errors"
	"reflect"
	"testing"
)

func TestPostgreSQLCheckedTwoColumnMaps(t *testing.T) {
	t.Run("integer integer forwards parameters and keeps the last duplicate", func(t *testing.T) {
		state := &checkedArrayState{
			columns: []string{"key", "value"},
			rows:    [][]driver.Value{{int64(7), int64(1)}, {int64(7), int64(2)}, {int64(8), int64(3)}},
		}
		got, valid, err := newCheckedArrayDB(t, state).QIntIntMapChecked("SELECT key, value WHERE key=$1", int64(7))
		want := map[int64]int64{7: 2, 8: 3}
		if err != nil || !valid || !reflect.DeepEqual(map[int64]int64(got), want) {
			t.Fatalf("QIntIntMapChecked() = (%v, %t, %v), want (%v, true, nil)", got, valid, err, want)
		}
		if state.query != "SELECT key, value WHERE key=$1" || len(state.args) != 1 || state.args[0].Value != int64(7) {
			t.Fatalf("query/args = %q / %#v, want bound integer parameter", state.query, state.args)
		}
	})

	t.Run("integer string keeps the last duplicate", func(t *testing.T) {
		state := &checkedArrayState{
			columns: []string{"key", "value"},
			rows:    [][]driver.Value{{int64(7), []byte("first")}, {int64(7), []byte("last")}},
		}
		got, valid, err := newCheckedArrayDB(t, state).QIntStrMapChecked("SELECT key, value")
		if err != nil || !valid || !reflect.DeepEqual(map[int64]string(got), map[int64]string{7: "last"}) {
			t.Fatalf("QIntStrMapChecked() = (%v, %t, %v), want map[7:last], true, nil", got, valid, err)
		}
	})

	t.Run("string integer keeps the last duplicate", func(t *testing.T) {
		state := &checkedArrayState{
			columns: []string{"key", "value"},
			rows:    [][]driver.Value{{[]byte("seven"), int64(1)}, {[]byte("seven"), int64(2)}},
		}
		got, valid, err := newCheckedArrayDB(t, state).QStrIntMapChecked("SELECT key, value")
		if err != nil || !valid || !reflect.DeepEqual(map[string]int64(got), map[string]int64{"seven": 2}) {
			t.Fatalf("QStrIntMapChecked() = (%v, %t, %v), want map[seven:2], true, nil", got, valid, err)
		}
	})

	t.Run("string string keeps the last duplicate", func(t *testing.T) {
		state := &checkedArrayState{
			columns: []string{"key", "value"},
			rows:    [][]driver.Value{{[]byte("seven"), []byte("first")}, {[]byte("seven"), []byte("last")}},
		}
		got, valid, err := newCheckedArrayDB(t, state).QStrStrMapChecked("SELECT key, value")
		if err != nil || !valid || !reflect.DeepEqual(map[string]string(got), map[string]string{"seven": "last"}) {
			t.Fatalf("QStrStrMapChecked() = (%v, %t, %v), want map[seven:last], true, nil", got, valid, err)
		}
	})

	t.Run("boolean values use PostgreSQL text form", func(t *testing.T) {
		state := &checkedArrayState{
			columns: []string{"key", "value"},
			rows:    [][]driver.Value{{true, false}},
		}
		got, valid, err := newCheckedArrayDB(t, state).QStrStrMapChecked("SELECT key, value")
		if err != nil || !valid || !reflect.DeepEqual(map[string]string(got), map[string]string{"t": "f"}) {
			t.Fatalf("QStrStrMapChecked() = (%v, %t, %v), want map[t:f], true, nil", got, valid, err)
		}
	})

	t.Run("invalid fields preserve Goose zero values and invalidate map", func(t *testing.T) {
		intIntState := &checkedArrayState{
			columns: []string{"key", "value"},
			rows:    [][]driver.Value{{int64(1), int64(10)}, {[]byte("bad"), int64(20)}, {int64(2), []byte("bad")}},
		}
		intInt, intIntValid, intIntErr := newCheckedArrayDB(t, intIntState).QIntIntMapChecked("SELECT key, value")
		if intIntErr != nil || intIntValid || !reflect.DeepEqual(map[int64]int64(intInt), map[int64]int64{0: 0, 1: 10, 2: 0}) {
			t.Fatalf("QIntIntMapChecked() = (%v, %t, %v), want zero-valued invalid entries and false validity", intInt, intIntValid, intIntErr)
		}

		intStrState := &checkedArrayState{
			columns: []string{"key", "value"},
			rows:    [][]driver.Value{{int64(1), "first"}, {int64(1), nil}, {[]byte("bad"), "ignored"}},
		}
		intStr, intStrValid, intStrErr := newCheckedArrayDB(t, intStrState).QIntStrMapChecked("SELECT key, value")
		if intStrErr != nil || intStrValid || !reflect.DeepEqual(map[int64]string(intStr), map[int64]string{0: "", 1: ""}) {
			t.Fatalf("QIntStrMapChecked() = (%v, %t, %v), want zero-valued invalid entries and false validity", intStr, intStrValid, intStrErr)
		}

		strIntState := &checkedArrayState{
			columns: []string{"key", "value"},
			rows:    [][]driver.Value{{"name", []byte("bad")}, {nil, int64(9)}},
		}
		strInt, strIntValid, strIntErr := newCheckedArrayDB(t, strIntState).QStrIntMapChecked("SELECT key, value")
		if strIntErr != nil || strIntValid || !reflect.DeepEqual(map[string]int64(strInt), map[string]int64{"": 0, "name": 0}) {
			t.Fatalf("QStrIntMapChecked() = (%v, %t, %v), want zero-valued invalid entries and false validity", strInt, strIntValid, strIntErr)
		}

		strStrState := &checkedArrayState{
			columns: []string{"key", "value"},
			rows:    [][]driver.Value{{"name", nil}, {nil, "ignored"}},
		}
		strStr, strStrValid, strStrErr := newCheckedArrayDB(t, strStrState).QStrStrMapChecked("SELECT key, value")
		if strStrErr != nil || strStrValid || !reflect.DeepEqual(map[string]string(strStr), map[string]string{"": "", "name": ""}) {
			t.Fatalf("QStrStrMapChecked() = (%v, %t, %v), want zero-valued invalid entries and false validity", strStr, strStrValid, strStrErr)
		}
	})

	t.Run("wrong field count contributes zero entries and empty result is valid", func(t *testing.T) {
		state := &checkedArrayState{columns: []string{"key"}, rows: [][]driver.Value{{int64(7)}}}
		got, valid, err := newCheckedArrayDB(t, state).QIntIntMapChecked("SELECT key")
		if err != nil || valid || !reflect.DeepEqual(map[int64]int64(got), map[int64]int64{0: 0}) {
			t.Fatalf("QIntIntMapChecked(wrong columns) = (%v, %t, %v), want map[0:0], false, nil", got, valid, err)
		}

		emptyState := &checkedArrayState{columns: []string{"key", "value"}}
		empty, emptyValid, emptyErr := newCheckedArrayDB(t, emptyState).QStrStrMapChecked("SELECT key, value WHERE FALSE")
		if emptyErr != nil || !emptyValid || len(empty) != 0 {
			t.Fatalf("QStrStrMapChecked(empty) = (%v, %t, %v), want empty, true, nil", empty, emptyValid, emptyErr)
		}
	})

	t.Run("query and later row errors return partial map", func(t *testing.T) {
		wantErr := errors.New("row transport failed")
		state := &checkedArrayState{
			columns: []string{"key", "value"},
			rows:    [][]driver.Value{{int64(7), int64(70)}},
			nextErr: wantErr,
		}
		got, valid, err := newCheckedArrayDB(t, state).QIntIntMapChecked("SELECT key, value")
		if !errors.Is(err, wantErr) || valid || !reflect.DeepEqual(map[int64]int64(got), map[int64]int64{7: 70}) {
			t.Fatalf("QIntIntMapChecked() = (%v, %t, %v), want partial map, false, row error", got, valid, err)
		}

		queryErr := errors.New("query rejected")
		queryState := &checkedArrayState{queryErr: queryErr}
		queryGot, queryValid, queryGotErr := newCheckedArrayDB(t, queryState).QStrIntMapChecked("SELECT key, value")
		if !errors.Is(queryGotErr, queryErr) || queryValid || len(queryGot) != 0 {
			t.Fatalf("QStrIntMapChecked(query error) = (%v, %t, %v), want empty map, false, query error", queryGot, queryValid, queryGotErr)
		}
	})

	t.Run("nil receivers and transaction return checked results", func(t *testing.T) {
		var db *RDBMS
		if got, valid, err := db.QIntIntMapChecked("SELECT 1, 2"); err == nil || valid || len(got) != 0 {
			t.Fatalf("nil RDBMS QIntIntMapChecked() = (%v, %t, %v), want empty map, false, error", got, valid, err)
		}
		var tx *Tx
		if got, valid, err := tx.QStrStrMapChecked("SELECT 'a', 'b'"); err == nil || valid || len(got) != 0 {
			t.Fatalf("nil Tx QStrStrMapChecked() = (%v, %t, %v), want empty map, false, error", got, valid, err)
		}

		state := &checkedArrayState{columns: []string{"key", "value"}, rows: [][]driver.Value{{int64(4), int64(40)}}}
		activeDB := newCheckedArrayDB(t, state)
		rawTx, err := activeDB.Adapter.Beginx()
		if err != nil {
			t.Fatal(err)
		}
		defer func() { _ = rawTx.Rollback() }()
		tx = &Tx{Trans: rawTx}
		intInt, valid, err := tx.QIntIntMapChecked("SELECT key, value")
		if err != nil || !valid || intInt[4] != 40 || len(intInt) != 1 {
			t.Fatalf("Tx.QIntIntMapChecked() = (%v, %t, %v), want map[4:40], true, nil", intInt, valid, err)
		}

		state.rows = [][]driver.Value{{int64(4), []byte("forty")}}
		intStr, valid, err := tx.QIntStrMapChecked("SELECT key, value")
		if err != nil || !valid || intStr[4] != "forty" || len(intStr) != 1 {
			t.Fatalf("Tx.QIntStrMapChecked() = (%v, %t, %v), want map[4:forty], true, nil", intStr, valid, err)
		}

		state.rows = [][]driver.Value{{[]byte("name"), int64(5)}}
		strInt, valid, err := tx.QStrIntMapChecked("SELECT key, value")
		if err != nil || !valid || strInt["name"] != 5 || len(strInt) != 1 {
			t.Fatalf("Tx.QStrIntMapChecked() = (%v, %t, %v), want map[name:5], true, nil", strInt, valid, err)
		}

		state.rows = [][]driver.Value{{[]byte("name"), []byte("admin")}}
		strStr, valid, err := tx.QStrStrMapChecked("SELECT key, value")
		if err != nil || !valid || strStr["name"] != "admin" || len(strStr) != 1 {
			t.Fatalf("Tx.QStrStrMapChecked() = (%v, %t, %v), want map[name:admin], true, nil", strStr, valid, err)
		}
	})
}
