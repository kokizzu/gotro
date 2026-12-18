package Pg

import (
	"database/sql/driver"
	"errors"
	"reflect"
	"testing"
)

func TestPostgreSQLCheckedPairReaders(t *testing.T) {
	t.Run("integer and string first row forwards parameters", func(t *testing.T) {
		state := &checkedArrayState{
			columns: []string{"id", "name"},
			rows:    [][]driver.Value{{int64(7), []byte("Ada")}, {int64(8), []byte("ignored")}},
		}
		i, s, valid, err := newCheckedArrayDB(t, state).QIntStrChecked("SELECT id, name WHERE id=$1", int64(7))
		if err != nil || !valid || i != 7 || s != "Ada" {
			t.Fatalf("QIntStrChecked() = (%d, %q, %t, %v), want (7, Ada, true, nil)", i, s, valid, err)
		}
		if state.query != "SELECT id, name WHERE id=$1" || len(state.args) != 1 || state.args[0].Value != int64(7) {
			t.Fatalf("query/args = %q / %#v, want bound integer parameter", state.query, state.args)
		}
	})

	t.Run("string and integer first row", func(t *testing.T) {
		state := &checkedArrayState{columns: []string{"name", "score"}, rows: [][]driver.Value{{"Ada", int64(42)}}}
		s, i, valid, err := newCheckedArrayDB(t, state).QStrIntChecked("SELECT name, score")
		if err != nil || !valid || s != "Ada" || i != 42 {
			t.Fatalf("QStrIntChecked() = (%q, %d, %t, %v), want (Ada, 42, true, nil)", s, i, valid, err)
		}
	})

	t.Run("two strings first row", func(t *testing.T) {
		state := &checkedArrayState{columns: []string{"name", "role"}, rows: [][]driver.Value{{[]byte("Ada"), []byte("admin")}}}
		a, b, valid, err := newCheckedArrayDB(t, state).QStrStrChecked("SELECT name, role")
		if err != nil || !valid || a != "Ada" || b != "admin" {
			t.Fatalf("QStrStrChecked() = (%q, %q, %t, %v), want (Ada, admin, true, nil)", a, b, valid, err)
		}
	})

	t.Run("string readers preserve PostgreSQL boolean text", func(t *testing.T) {
		state := &checkedArrayState{
			columns: []string{"first", "second"},
			rows:    [][]driver.Value{{true, false}},
		}
		a, b, valid, err := newCheckedArrayDB(t, state).QStrStrChecked("SELECT first, second")
		if err != nil || !valid || a != "t" || b != "f" {
			t.Fatalf("QStrStrChecked(booleans) = (%q, %q, %t, %v), want (t, f, true, nil)", a, b, valid, err)
		}

		intStringState := &checkedArrayState{columns: []string{"integer", "text"}, rows: [][]driver.Value{{int64(7), true}}}
		integer, text, valid, err := newCheckedArrayDB(t, intStringState).QIntStrChecked("SELECT integer, text")
		if err != nil || !valid || integer != 7 || text != "t" {
			t.Fatalf("QIntStrChecked(boolean) = (%d, %q, %t, %v), want (7, t, true, nil)", integer, text, valid, err)
		}

		stringIntState := &checkedArrayState{columns: []string{"text", "integer"}, rows: [][]driver.Value{{true, int64(8)}}}
		text, integer, valid, err = newCheckedArrayDB(t, stringIntState).QStrIntChecked("SELECT text, integer")
		if err != nil || !valid || text != "t" || integer != 8 {
			t.Fatalf("QStrIntChecked(boolean) = (%q, %d, %t, %v), want (t, 8, true, nil)", text, integer, valid, err)
		}
	})

	t.Run("NULL or invalid fields clear values and invalidate row", func(t *testing.T) {
		cases := []struct {
			name    string
			columns []string
			values  []driver.Value
		}{
			{name: "integer null", columns: []string{"id", "name"}, values: []driver.Value{nil, "Ada"}},
			{name: "text null", columns: []string{"id", "name"}, values: []driver.Value{int64(7), nil}},
			{name: "bad integer", columns: []string{"id", "name"}, values: []driver.Value{[]byte("seven"), "Ada"}},
			{name: "bad second integer", columns: []string{"name", "score"}, values: []driver.Value{"Ada", []byte("forty-two")}},
			{name: "second string null", columns: []string{"name", "role"}, values: []driver.Value{"Ada", nil}},
			{name: "wrong field count", columns: []string{"only-one"}, values: []driver.Value{"Ada"}},
		}
		for _, tc := range cases {
			t.Run(tc.name, func(t *testing.T) {
				state := &checkedArrayState{columns: tc.columns, rows: [][]driver.Value{tc.values}}
				db := newCheckedArrayDB(t, state)
				i, s, valid, err := db.QIntStrChecked("SELECT id, name")
				if tc.name == "bad second integer" || tc.name == "second string null" {
					if tc.name == "bad second integer" {
						s1, i1, valid1, err1 := db.QStrIntChecked("SELECT name, score")
						if err1 != nil || valid1 || s1 != "" || i1 != 0 {
							t.Fatalf("QStrIntChecked() = (%q, %d, %t, %v), want zero values and false validity", s1, i1, valid1, err1)
						}
					} else {
						a, b, valid1, err1 := db.QStrStrChecked("SELECT name, role")
						if err1 != nil || valid1 || a != "" || b != "" {
							t.Fatalf("QStrStrChecked() = (%q, %q, %t, %v), want empty strings and false validity", a, b, valid1, err1)
						}
					}
					return
				}
				if err != nil || valid || i != 0 || s != "" {
					t.Fatalf("QIntStrChecked() = (%d, %q, %t, %v), want zero values and false validity", i, s, valid, err)
				}
			})
		}
	})

	t.Run("no row is not found", func(t *testing.T) {
		state := &checkedArrayState{columns: []string{"id", "name"}}
		i, s, valid, err := newCheckedArrayDB(t, state).QIntStrChecked("SELECT id, name WHERE FALSE")
		if err != nil || valid || i != 0 || s != "" {
			t.Fatalf("QIntStrChecked(no row) = (%d, %q, %t, %v), want zero values, false, nil", i, s, valid, err)
		}
	})

	t.Run("later transport errors retain first row but invalidate it", func(t *testing.T) {
		wantErr := errors.New("row transport failed")
		state := &checkedArrayState{
			columns: []string{"id", "name"},
			rows:    [][]driver.Value{{int64(7), "Ada"}},
			nextErr: wantErr,
		}
		i, s, valid, err := newCheckedArrayDB(t, state).QIntStrChecked("SELECT id, name")
		if !errors.Is(err, wantErr) || valid || i != 7 || s != "Ada" {
			t.Fatalf("QIntStrChecked() = (%d, %q, %t, %v), want retained values, false, row error", i, s, valid, err)
		}
	})

	t.Run("query errors are returned", func(t *testing.T) {
		wantErr := errors.New("query rejected")
		state := &checkedArrayState{queryErr: wantErr}
		a, b, valid, err := newCheckedArrayDB(t, state).QStrStrChecked("SELECT first, second")
		if !errors.Is(err, wantErr) || valid || a != "" || b != "" {
			t.Fatalf("QStrStrChecked() = (%q, %q, %t, %v), want empty strings, false, query error", a, b, valid, err)
		}
	})

	t.Run("nil receivers return errors", func(t *testing.T) {
		var db *RDBMS
		if i, s, valid, err := db.QIntStrChecked("SELECT 1, 'one'"); err == nil || valid || i != 0 || s != "" {
			t.Fatalf("nil RDBMS QIntStrChecked() = (%d, %q, %t, %v), want zero values, false, error", i, s, valid, err)
		}
		var tx *Tx
		if s, i, valid, err := tx.QStrIntChecked("SELECT 'one', 1"); err == nil || valid || s != "" || i != 0 {
			t.Fatalf("nil Tx QStrIntChecked() = (%q, %d, %t, %v), want zero values, false, error", s, i, valid, err)
		}
	})

	t.Run("transaction checked pair uses active transaction", func(t *testing.T) {
		state := &checkedArrayState{columns: []string{"name", "role"}, rows: [][]driver.Value{{"Ada", "admin"}}}
		db := newCheckedArrayDB(t, state)
		tx, err := db.Adapter.Beginx()
		if err != nil {
			t.Fatal(err)
		}
		defer func() { _ = tx.Rollback() }()
		a, b, valid, err := (&Tx{Trans: tx}).QStrStrChecked("SELECT name, role")
		if err != nil || !valid || !reflect.DeepEqual([]string{a, b}, []string{"Ada", "admin"}) {
			t.Fatalf("Tx.QStrStrChecked() = (%q, %q, %t, %v), want (Ada, admin, true, nil)", a, b, valid, err)
		}
	})
}
