package Pg

import (
	"database/sql/driver"
	"errors"
	"reflect"
	"testing"
)

func TestPostgreSQLFirstTextRowChecked(t *testing.T) {
	t.Run("RDBMS returns first row as PostgreSQL text and binds parameters", func(t *testing.T) {
		state := &checkedArrayState{
			columns: []string{"id", "name", "active"},
			rows: [][]driver.Value{
				{int64(7), []byte("seven"), true},
				{int64(8), []byte("ignored"), false},
			},
		}
		got, found, valid, err := newCheckedArrayDB(t, state).QFirstStrArrChecked(
			"SELECT id, name, active FROM records WHERE group_id = $1", int64(3),
		)
		if err != nil || !found || !valid || !reflect.DeepEqual(got, []string{"7", "seven", "t"}) {
			t.Fatalf("QFirstStrArrChecked() = (%q, found %t, valid %t, err %v), want ([7 seven t], true, true, nil)", got, found, valid, err)
		}
		if state.query != "SELECT id, name, active FROM records WHERE group_id = $1" || len(state.args) != 1 || state.args[0].Value != int64(3) {
			t.Fatalf("query/args = %q / %#v, want bound parameter", state.query, state.args)
		}
	})

	t.Run("Tx preserves NULL positions and marks row invalid", func(t *testing.T) {
		state := &checkedArrayState{
			columns: []string{"first", "second", "third"},
			rows:    [][]driver.Value{{[]byte("one"), nil, false}},
		}
		db := newCheckedArrayDB(t, state)
		transaction, err := db.Adapter.Beginx()
		if err != nil {
			t.Fatal(err)
		}
		defer func() { _ = transaction.Rollback() }()
		got, found, valid, err := (&Tx{Trans: transaction}).QFirstStrArrChecked(
			"SELECT first, second, third FROM records WHERE id = $1", int64(42),
		)
		if err != nil || !found || valid || !reflect.DeepEqual(got, []string{"one", "", "f"}) {
			t.Fatalf("Tx.QFirstStrArrChecked() = (%q, found %t, valid %t, err %v), want ([one '' f], true, false, nil)", got, found, valid, err)
		}
	})

	t.Run("no row differs from an empty or NULL row", func(t *testing.T) {
		emptyDB := newCheckedArrayDB(t, &checkedArrayState{columns: []string{"value"}})
		got, found, valid, err := emptyDB.QFirstStrArrChecked("SELECT value WHERE FALSE")
		if err != nil || found || !valid || len(got) != 0 {
			t.Fatalf("missing row = (%q, found %t, valid %t, err %v), want (empty, false, true, nil)", got, found, valid, err)
		}

		nullDB := newCheckedArrayDB(t, &checkedArrayState{columns: []string{"value"}, rows: [][]driver.Value{{nil}}})
		got, found, valid, err = nullDB.QFirstStrArrChecked("SELECT NULL::text")
		if err != nil || !found || valid || !reflect.DeepEqual(got, []string{""}) {
			t.Fatalf("NULL row = (%q, found %t, valid %t, err %v), want one empty value with invalid row status", got, found, valid, err)
		}
	})

	t.Run("zero-column rows and query or iteration errors are reported", func(t *testing.T) {
		got, found, valid, err := newCheckedArrayDB(t, &checkedArrayState{
			rows: [][]driver.Value{{}},
		}).QFirstStrArrChecked("SELECT")
		if err != nil || !found || valid || len(got) != 0 {
			t.Fatalf("zero-column row = (%q, found %t, valid %t, err %v), want found invalid row", got, found, valid, err)
		}

		queryErr := errors.New("query rejected")
		got, found, valid, err = newCheckedArrayDB(t, &checkedArrayState{queryErr: queryErr}).QFirstStrArrChecked("SELECT value")
		if !errors.Is(err, queryErr) || found || valid || len(got) != 0 {
			t.Fatalf("query error = (%q, found %t, valid %t, err %v)", got, found, valid, err)
		}

		rowErr := errors.New("row transport failed")
		got, found, valid, err = newCheckedArrayDB(t, &checkedArrayState{
			columns: []string{"value"},
			rows:    [][]driver.Value{{[]byte("first")}},
			nextErr: rowErr,
		}).QFirstStrArrChecked("SELECT value")
		if !errors.Is(err, rowErr) || !found || valid || !reflect.DeepEqual(got, []string{"first"}) {
			t.Fatalf("iteration error = (%q, found %t, valid %t, err %v), want partial first row with error", got, found, valid, err)
		}
	})

	t.Run("nil RDBMS and transaction return errors", func(t *testing.T) {
		if got, found, valid, err := (*RDBMS)(nil).QFirstStrArrChecked("SELECT value"); err == nil || found || valid || len(got) != 0 {
			t.Fatalf("nil RDBMS = (%q, found %t, valid %t, err %v)", got, found, valid, err)
		}
		if got, found, valid, err := (*Tx)(nil).QFirstStrArrChecked("SELECT value"); err == nil || found || valid || len(got) != 0 {
			t.Fatalf("nil Tx = (%q, found %t, valid %t, err %v)", got, found, valid, err)
		}
	})
}
