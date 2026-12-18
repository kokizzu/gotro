package Pg

import (
	"database/sql/driver"
	"errors"
	"testing"
)

func TestPostgreSQLTSVHelpers(t *testing.T) {
	query := "SELECT enabled, label, amount FROM samples WHERE id = $1"
	rows := [][]driver.Value{
		{true, nil, int64(42)},
		{false, []byte("second"), int64(7)},
	}
	want := "header\nt\t\t42\t\nf\tsecond\t7\t\n"

	t.Run("RDBMS checked reader", func(t *testing.T) {
		state := &checkedArrayState{columns: []string{"enabled", "label", "amount"}, rows: rows}
		db := newCheckedArrayDB(t, state)
		got, err := db.QTsvChecked("header\n", query, int64(9))
		if err != nil || got.String() != want {
			t.Fatalf("QTsvChecked() = (%q, %v), want (%q, nil)", got.String(), err, want)
		}
		if state.query != query || len(state.args) != 1 || state.args[0].Value != int64(9) {
			t.Fatalf("query/args = %q / %#v, want original query with bound ID", state.query, state.args)
		}
	})

	t.Run("Tx checked and legacy readers", func(t *testing.T) {
		state := &checkedArrayState{columns: []string{"enabled", "label", "amount"}, rows: rows}
		db := newCheckedArrayDB(t, state)
		transaction, err := db.Adapter.Beginx()
		if err != nil {
			t.Fatal(err)
		}
		defer func() { _ = transaction.Rollback() }()
		tx := &Tx{Trans: transaction}
		checked, err := tx.QTsvChecked("header\n", query, int64(9))
		if err != nil || checked.String() != want {
			t.Fatalf("Tx.QTsvChecked() = (%q, %v), want (%q, nil)", checked.String(), err, want)
		}
		legacy := tx.QTsv("header\n", query, int64(9))
		if legacy.String() != want {
			t.Fatalf("Tx.QTsv() = %q, want %q", legacy.String(), want)
		}
		if state.query != query || len(state.args) != 1 || state.args[0].Value != int64(9) {
			t.Fatalf("query/args = %q / %#v, want original query with bound ID", state.query, state.args)
		}
	})

	t.Run("legacy RDBMS wrapper matches PostgreSQL boolean and NULL text", func(t *testing.T) {
		state := &checkedArrayState{columns: []string{"enabled", "label", "amount"}, rows: rows}
		db := newCheckedArrayDB(t, state)
		got := db.QTsv("header\n", query, int64(9))
		if got.String() != want {
			t.Fatalf("QTsv() = %q, want %q", got.String(), want)
		}
	})

	t.Run("query error preserves header", func(t *testing.T) {
		wantErr := errors.New("query failed")
		state := &checkedArrayState{queryErr: wantErr}
		got, err := newCheckedArrayDB(t, state).QTsvChecked("header\n", "SELECT value")
		if !errors.Is(err, wantErr) || got.String() != "header\n" {
			t.Fatalf("QTsvChecked(query error) = (%q, %v), want header and query error", got.String(), err)
		}
	})

	t.Run("empty result preserves header", func(t *testing.T) {
		state := &checkedArrayState{columns: []string{"value"}}
		got, err := newCheckedArrayDB(t, state).QTsvChecked("header\n", "SELECT value WHERE FALSE")
		if err != nil || got.String() != "header\n" {
			t.Fatalf("QTsvChecked(empty result) = (%q, %v), want header and no error", got.String(), err)
		}
	})

	t.Run("iteration error preserves completed rows", func(t *testing.T) {
		wantErr := errors.New("row stream failed")
		state := &checkedArrayState{
			columns: []string{"value"},
			rows:    [][]driver.Value{{[]byte("first")}},
			nextErr: wantErr,
		}
		got, err := newCheckedArrayDB(t, state).QTsvChecked("header\n", "SELECT value")
		if !errors.Is(err, wantErr) || got.String() != "header\nfirst\t\n" {
			t.Fatalf("QTsvChecked(iteration error) = (%q, %v), want partial output and row error", got.String(), err)
		}
	})

	t.Run("close error is returned", func(t *testing.T) {
		wantErr := errors.New("close failed")
		state := &checkedArrayState{columns: []string{"value"}, closeErr: wantErr}
		got, err := newCheckedArrayDB(t, state).QTsvChecked("header\n", "SELECT value WHERE FALSE")
		if !errors.Is(err, wantErr) || got.String() != "header\n" {
			t.Fatalf("QTsvChecked(close error) = (%q, %v), want header and close error", got.String(), err)
		}
	})
}
