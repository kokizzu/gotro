package Pg

import (
	"errors"
	"strings"
	"testing"
)

func TestPostgreSQLDynamicProjectionChecked(t *testing.T) {
	query := "SELECT $1::text AS sample"
	params := []any{"bound-value"}
	tests := []struct {
		name string
		json string
		call func(*RDBMS, string, ...any) (any, bool, error)
		want string
	}{
		{name: "QArray", json: `[[1,null],["x",true]]`, call: func(db *RDBMS, query string, params ...any) (any, bool, error) {
			return db.QArrayChecked(query, params...)
		}, want: `[[1,null],["x",true]]`},
		{name: "QFirstMap", json: `{"meta":{"enabled":true}}`, call: func(db *RDBMS, query string, params ...any) (any, bool, error) {
			return db.QFirstMapChecked(query, params...)
		}, want: `{"meta":{"enabled":true}}`},
		{name: "QFirstArray", json: `["first",5,null]`, call: func(db *RDBMS, query string, params ...any) (any, bool, error) {
			return db.QFirstArrayChecked(query, params...)
		}, want: `["first",5,null]`},
		{name: "QMapArray", json: `[{"id":1,"meta":{"n":9007199254740993}}]`, call: func(db *RDBMS, query string, params ...any) (any, bool, error) {
			return db.QMapArrayChecked(query, params...)
		}, want: `[{"id":1,"meta":{"n":9007199254740993}}]`},
		{name: "QStrIdxArrMap", json: `{"1":[1,{"a":true}]}`, call: func(db *RDBMS, query string, params ...any) (any, bool, error) {
			return db.QStrIdxArrMapChecked(0, query, params...)
		}, want: `{"1":[1,{"a":true}]}`},
		{name: "QStrShiftArrMap", json: `{"1":[{"a":true}]}`, call: func(db *RDBMS, query string, params ...any) (any, bool, error) {
			return db.QStrShiftArrMapChecked(query, params...)
		}, want: `{"1":[{"a":true}]}`},
		{name: "QStrArrMap", json: `{"1":["one"]}`, call: func(db *RDBMS, query string, params ...any) (any, bool, error) {
			return db.QStrArrMapChecked(query, params...)
		}, want: `{"1":["one"]}`},
		{name: "QStrMapMap", json: `{"one":{"id":"one","meta":{"a":[1,null]}}}`, call: func(db *RDBMS, query string, params ...any) (any, bool, error) {
			return db.QStrMapMapChecked("id", query, params...)
		}, want: `{"one":{"id":"one","meta":{"a":[1,null]}}}`},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			db, state := newDynamicProjectionDB(t, test.json)
			got, valid, err := test.call(db, query, params...)
			if err != nil || !valid {
				t.Fatalf("checked projection = (%#v, %t, %v), want valid result", got, valid, err)
			}
			assertDynamicProjectionJSON(t, got, test.want)
			if !strings.Contains(state.query, query) || len(state.args) != 1 || state.args[0].Value != "bound-value" {
				t.Fatalf("query/args = %q / %#v, want wrapped parameterized query", state.query, state.args)
			}
		})
	}
}

func TestPostgreSQLDynamicProjectionCheckedInvalidJSONAndShapes(t *testing.T) {
	t.Run("malformed projection JSON returns invalid without a query error", func(t *testing.T) {
		db, _ := newDynamicProjectionDB(t, `not-json`)
		got, valid, err := db.QArrayChecked("SELECT 1")
		if err != nil || valid || got != nil {
			t.Fatalf("QArrayChecked() = (%#v, %t, %v), want (nil, false, nil)", got, valid, err)
		}
	})

	t.Run("wrong projection shape returns invalid without a query error", func(t *testing.T) {
		db, _ := newDynamicProjectionDB(t, `[1]`)
		got, valid, err := db.QMapArrayChecked("SELECT 1")
		if err != nil || valid || got != nil {
			t.Fatalf("QMapArrayChecked() = (%#v, %t, %v), want (nil, false, nil)", got, valid, err)
		}
	})

	t.Run("database query error is returned", func(t *testing.T) {
		wantErr := errors.New("query failed")
		state := &checkedArrayState{columns: []string{"value"}, queryErr: wantErr}
		got, valid, err := newCheckedArrayDB(t, state).QArrayChecked("SELECT 1")
		if !errors.Is(err, wantErr) || valid || got != nil {
			t.Fatalf("QArrayChecked() = (%#v, %t, %v), want (nil, false, query error)", got, valid, err)
		}
	})

	t.Run("empty aggregate result is valid", func(t *testing.T) {
		db, _ := newDynamicProjectionDB(t, `[]`)
		got, valid, err := db.QArrayChecked("SELECT 1 WHERE FALSE")
		if err != nil || !valid {
			t.Fatalf("QArrayChecked() = (%#v, %t, %v), want valid empty result", got, valid, err)
		}
		assertDynamicProjectionJSON(t, got, `[]`)
	})
}

func TestPostgreSQLTxDynamicProjectionChecked(t *testing.T) {
	query := "SELECT $1::text AS sample"
	params := []any{"bound-value"}
	t.Run("QFirstMapChecked", func(t *testing.T) {
		db, state := newDynamicProjectionDB(t, `{"id":4,"meta":{"ok":true}}`)
		tx, err := db.Adapter.Beginx()
		if err != nil {
			t.Fatal(err)
		}
		defer func() { _ = tx.Rollback() }()
		got, valid, err := (&Tx{Trans: tx}).QFirstMapChecked(query, params...)
		if err != nil || !valid {
			t.Fatalf("QFirstMapChecked() = (%#v, %t, %v), want valid result", got, valid, err)
		}
		assertDynamicProjectionJSON(t, got, `{"id":4,"meta":{"ok":true}}`)
		if !strings.Contains(state.query, query) || len(state.args) != 1 || state.args[0].Value != "bound-value" {
			t.Fatalf("query/args = %q / %#v, want wrapped parameterized query", state.query, state.args)
		}
	})

	t.Run("QStrArrMapChecked", func(t *testing.T) {
		db, state := newDynamicProjectionDB(t, `{"key":[{"id":4}]}`)
		tx, err := db.Adapter.Beginx()
		if err != nil {
			t.Fatal(err)
		}
		defer func() { _ = tx.Rollback() }()
		got, valid, err := (&Tx{Trans: tx}).QStrArrMapChecked(query, params...)
		if err != nil || !valid {
			t.Fatalf("QStrArrMapChecked() = (%#v, %t, %v), want valid result", got, valid, err)
		}
		assertDynamicProjectionJSON(t, got, `{"key":[{"id":4}]}`)
		if !strings.Contains(state.query, query) || len(state.args) != 1 || state.args[0].Value != "bound-value" {
			t.Fatalf("query/args = %q / %#v, want wrapped parameterized query", state.query, state.args)
		}
	})
}

func TestPostgreSQLTxDynamicProjectionAllShapes(t *testing.T) {
	query := "SELECT $1::text AS sample"
	params := []any{"bound-value"}
	tests := []struct {
		name    string
		json    string
		want    string
		checked func(*Tx, string, ...any) (any, bool, error)
		legacy  func(*Tx, string, ...any) any
	}{
		{
			name: "QArray",
			json: `[[1,null],["x",true]]`, want: `[[1,null],["x",true]]`,
			checked: func(tx *Tx, query string, params ...any) (any, bool, error) {
				return tx.QArrayChecked(query, params...)
			},
			legacy: func(tx *Tx, query string, params ...any) any { return tx.QArray(query, params...) },
		},
		{
			name: "QFirstArray",
			json: `["first",5,null]`, want: `["first",5,null]`,
			checked: func(tx *Tx, query string, params ...any) (any, bool, error) {
				return tx.QFirstArrayChecked(query, params...)
			},
			legacy: func(tx *Tx, query string, params ...any) any { return tx.QFirstArray(query, params...) },
		},
		{
			name: "QMapArray",
			json: `[{"id":1,"meta":{"n":9007199254740993}}]`, want: `[{"id":1,"meta":{"n":9007199254740993}}]`,
			checked: func(tx *Tx, query string, params ...any) (any, bool, error) {
				return tx.QMapArrayChecked(query, params...)
			},
			legacy: func(tx *Tx, query string, params ...any) any { return tx.QMapArray(query, params...) },
		},
		{
			name: "QStrIdxArrMap",
			json: `{"key":[1,{"a":true}]}`, want: `{"key":[1,{"a":true}]}`,
			checked: func(tx *Tx, query string, params ...any) (any, bool, error) {
				return tx.QStrIdxArrMapChecked(1, query, params...)
			},
			legacy: func(tx *Tx, query string, params ...any) any { return tx.QStrIdxArrMap(1, query, params...) },
		},
		{
			name: "QStrShiftArrMap",
			json: `{"key":[{"a":true}]}`, want: `{"key":[{"a":true}]}`,
			checked: func(tx *Tx, query string, params ...any) (any, bool, error) {
				return tx.QStrShiftArrMapChecked(query, params...)
			},
			legacy: func(tx *Tx, query string, params ...any) any { return tx.QStrShiftArrMap(query, params...) },
		},
		{
			name: "QStrMapMap",
			json: `{"key":{"id":"key","meta":{"a":[1,null]}}}`, want: `{"key":{"id":"key","meta":{"a":[1,null]}}}`,
			checked: func(tx *Tx, query string, params ...any) (any, bool, error) {
				return tx.QStrMapMapChecked("id", query, params...)
			},
			legacy: func(tx *Tx, query string, params ...any) any { return tx.QStrMapMap("id", query, params...) },
		},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			db, state := newDynamicProjectionDB(t, test.json)
			transaction, err := db.Adapter.Beginx()
			if err != nil {
				t.Fatal(err)
			}
			defer func() { _ = transaction.Rollback() }()
			tx := &Tx{Trans: transaction}
			got, valid, err := test.checked(tx, query, params...)
			if err != nil || !valid {
				t.Fatalf("checked projection = (%#v, %t, %v), want a valid result", got, valid, err)
			}
			assertDynamicProjectionJSON(t, got, test.want)
			got = test.legacy(tx, query, params...)
			assertDynamicProjectionJSON(t, got, test.want)
			if !strings.Contains(state.query, query) || len(state.args) != 1 || state.args[0].Value != "bound-value" {
				t.Fatalf("query/args = %q / %#v, want wrapped parameterized query", state.query, state.args)
			}
		})
	}
}
