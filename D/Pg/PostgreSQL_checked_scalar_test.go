package Pg

import (
	"database/sql"
	"database/sql/driver"
	"errors"
	"math"
	"testing"

	"github.com/jmoiron/sqlx"
)

func newPostgreScalarFixture(t *testing.T, capture *queryCapture) *RDBMS {
	t.Helper()
	db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-scalar-checked")
	t.Cleanup(func() { _ = db.Close() })
	return &RDBMS{Adapter: db}
}

func TestPostgreSQLScalarChecked(t *testing.T) {
	t.Run("QIntChecked parses signed int64 and binds parameters", func(t *testing.T) {
		query := "SELECT int_value WHERE key = $1"
		capture := &queryCapture{scalarQuery: query, scalarResult: []byte("9223372036854775807"), scalarResultSet: true}
		db := newPostgreScalarFixture(t, capture)
		value, found, err := db.QIntChecked(query, "key-value")
		if err != nil || !found || value != math.MaxInt64 {
			t.Fatalf("QIntChecked() = (%d, %t, %v), want (MaxInt64, true, nil)", value, found, err)
		}
		if len(capture.args) != 1 || capture.args[0].Value != "key-value" {
			t.Fatalf("QIntChecked() args = %#v, want bound key", capture.args)
		}
	})

	t.Run("QIntChecked invalid text is not found", func(t *testing.T) {
		query := "SELECT int_value"
		capture := &queryCapture{scalarQuery: query, scalarResult: []byte("1.5"), scalarResultSet: true}
		db := newPostgreScalarFixture(t, capture)
		value, found, err := db.QIntChecked(query)
		if err != nil || found || value != 0 {
			t.Fatalf("QIntChecked() = (%d, %t, %v), want (0, false, nil) for non-integer text", value, found, err)
		}
	})

	t.Run("QFloatChecked handles infinity and invalid text", func(t *testing.T) {
		query := "SELECT float_value"
		capture := &queryCapture{scalarQuery: query, scalarResult: []byte("Infinity"), scalarResultSet: true}
		db := newPostgreScalarFixture(t, capture)
		value, found, err := db.QFloatChecked(query)
		if err != nil || !found || !math.IsInf(value, 1) {
			t.Fatalf("QFloatChecked(Infinity) = (%v, %t, %v), want (+Inf, true, nil)", value, found, err)
		}

		capture.scalarResult = []byte("not-a-number")
		value, found, err = db.QFloatChecked(query)
		if err != nil || !found || value != 0 {
			t.Fatalf("QFloatChecked(invalid) = (%v, %t, %v), want (0, true, nil) like Goose Float64", value, found, err)
		}
	})

	t.Run("QBoolChecked handles PostgreSQL text booleans", func(t *testing.T) {
		query := "SELECT bool_value"
		capture := &queryCapture{scalarQuery: query, scalarResult: []byte("t"), scalarResultSet: true}
		db := newPostgreScalarFixture(t, capture)
		value, found, err := db.QBoolChecked(query)
		if err != nil || !found || !value {
			t.Fatalf("QBoolChecked(t) = (%t, %t, %v), want (true, true, nil)", value, found, err)
		}
		capture.scalarResult = []byte("f")
		value, found, err = db.QBoolChecked(query)
		if err != nil || !found || value {
			t.Fatalf("QBoolChecked(f) = (%t, %t, %v), want (false, true, nil)", value, found, err)
		}

		capture.scalarResult = true
		value, found, err = db.QBoolChecked(query)
		if err != nil || !found || !value {
			t.Fatalf("QBoolChecked(driver bool true) = (%t, %t, %v), want (true, true, nil)", value, found, err)
		}
		capture.scalarResult = false
		value, found, err = db.QBoolChecked(query)
		if err != nil || !found || value {
			t.Fatalf("QBoolChecked(driver bool false) = (%t, %t, %v), want (false, true, nil)", value, found, err)
		}
	})

	t.Run("QStrChecked copies non-NULL text and reports NULL missing", func(t *testing.T) {
		query := "SELECT text_value"
		capture := &queryCapture{scalarQuery: query, scalarResult: []byte("kept text"), scalarResultSet: true}
		db := newPostgreScalarFixture(t, capture)
		value, found, err := db.QStrChecked(query)
		if err != nil || !found || value != "kept text" {
			t.Fatalf("QStrChecked() = (%q, %t, %v), want (kept text, true, nil)", value, found, err)
		}
		capture.scalarResult = true
		value, found, err = db.QStrChecked(query)
		if err != nil || !found || value != "t" {
			t.Fatalf("QStrChecked(driver bool) = (%q, %t, %v), want (t, true, nil)", value, found, err)
		}
		capture.scalarResult = nil
		value, found, err = db.QStrChecked(query)
		if err != nil || found || value != "" {
			t.Fatalf("QStrChecked(NULL) = (%q, %t, %v), want empty, false, nil", value, found, err)
		}
	})

	t.Run("no row and query errors", func(t *testing.T) {
		query := "SELECT value"
		capture := &queryCapture{scalarQuery: query}
		db := newPostgreScalarFixture(t, capture)
		if value, found, err := db.QStrChecked(query); err != nil || found || value != "" {
			t.Fatalf("QStrChecked(no row) = (%q, %t, %v), want empty, false, nil", value, found, err)
		}

		wantErr := errors.New("scalar query failed")
		capture.scalarQueryError = wantErr
		if value, found, err := db.QIntChecked(query); !errors.Is(err, wantErr) || found || value != 0 {
			t.Fatalf("QIntChecked(query error) = (%d, %t, %v), want zero, false, %v", value, found, err, wantErr)
		}
	})

	t.Run("NULL integer is not found", func(t *testing.T) {
		query := "SELECT nullable_int"
		capture := &queryCapture{scalarQuery: query, scalarResult: driver.Value(nil), scalarResultSet: true}
		db := newPostgreScalarFixture(t, capture)
		value, found, err := db.QIntChecked(query)
		if err != nil || found || value != 0 {
			t.Fatalf("QIntChecked(NULL) = (%d, %t, %v), want (0, false, nil)", value, found, err)
		}
	})

	t.Run("nil adapter", func(t *testing.T) {
		var db *RDBMS
		if _, _, err := db.QIntChecked("SELECT 1"); err == nil {
			t.Fatal("QIntChecked(nil) returned nil error")
		}
	})
}

func TestPostgreSQLTxScalarChecked(t *testing.T) {
	query := "SELECT value WHERE key = $1"
	state := &checkedArrayState{
		columns: []string{"value", "ignored"},
		rows:    [][]driver.Value{{[]byte("42"), "first"}, {[]byte("43"), "second"}},
	}
	db := newCheckedArrayDB(t, state)
	rawTx, err := db.Adapter.Beginx()
	if err != nil {
		t.Fatal(err)
	}
	defer func() { _ = rawTx.Rollback() }()
	tx := &Tx{Trans: rawTx}

	value, found, err := tx.QIntChecked(query, int64(9))
	if err != nil || !found || value != 42 {
		t.Fatalf("Tx.QIntChecked() = (%d, %t, %v), want (42, true, nil)", value, found, err)
	}
	if state.query != query || len(state.args) != 1 || state.args[0].Value != int64(9) {
		t.Fatalf("Tx.QIntChecked() query/args = %q / %#v, want bound parameter", state.query, state.args)
	}

	state.columns = []string{"value"}
	state.rows = [][]driver.Value{{true}}
	if value, found, err := tx.QStrChecked("SELECT value"); err != nil || !found || value != "t" {
		t.Fatalf("Tx.QStrChecked(bool) = (%q, %t, %v), want (t, true, nil)", value, found, err)
	}

	state.rows = [][]driver.Value{{[]byte("+Infinity")}}
	if value, found, err := tx.QFloatChecked("SELECT value"); err != nil || !found || !math.IsInf(value, 1) {
		t.Fatalf("Tx.QFloatChecked(+Infinity) = (%v, %t, %v), want (+Inf, true, nil)", value, found, err)
	}

	state.rows = [][]driver.Value{{false}}
	if value, found, err := tx.QBoolChecked("SELECT value"); err != nil || !found || value {
		t.Fatalf("Tx.QBoolChecked(false) = (%t, %t, %v), want (false, true, nil)", value, found, err)
	}

	state.rows = [][]driver.Value{{nil}}
	if value, found, err := tx.QStrChecked("SELECT value"); err != nil || found || value != "" {
		t.Fatalf("Tx.QStrChecked(NULL) = (%q, %t, %v), want empty, false, nil", value, found, err)
	}

	transportErr := errors.New("transaction scalar row read failed")
	state.rows = [][]driver.Value{{[]byte("44")}}
	state.nextErr = transportErr
	if value, found, err := tx.QIntChecked("SELECT value"); !errors.Is(err, transportErr) || !found || value != 44 {
		t.Fatalf("Tx.QIntChecked(later row error) = (%d, %t, %v), want (44, true, row error)", value, found, err)
	}
	state.rows = [][]driver.Value{{[]byte("1.25")}}
	if value, found, err := tx.QFloatChecked("SELECT value"); !errors.Is(err, transportErr) || !found || value != 1.25 {
		t.Fatalf("Tx.QFloatChecked(later row error) = (%v, %t, %v), want (1.25, true, row error)", value, found, err)
	}
	state.rows = [][]driver.Value{{true}}
	if value, found, err := tx.QBoolChecked("SELECT value"); !errors.Is(err, transportErr) || !found || !value {
		t.Fatalf("Tx.QBoolChecked(later row error) = (%t, %t, %v), want (true, true, row error)", value, found, err)
	}
	state.rows = [][]driver.Value{{[]byte("kept")}}
	if value, found, err := tx.QStrChecked("SELECT value"); !errors.Is(err, transportErr) || !found || value != "kept" {
		t.Fatalf("Tx.QStrChecked(later row error) = (%q, %t, %v), want (kept, true, row error)", value, found, err)
	}
	state.nextErr = nil

	wantErr := errors.New("transaction scalar query failed")
	state.queryErr = wantErr
	if value, found, err := tx.QIntChecked("SELECT value"); !errors.Is(err, wantErr) || found || value != 0 {
		t.Fatalf("Tx.QIntChecked(query error) = (%d, %t, %v), want zero, false, query error", value, found, err)
	}

	var nilTx *Tx
	if value, found, err := nilTx.QStrChecked("SELECT value"); err == nil || found || value != "" {
		t.Fatalf("nil Tx.QStrChecked() = (%q, %t, %v), want empty, false, error", value, found, err)
	}
}

func TestPostgreSQLScalarCheckedPreservesFirstRowOnReadError(t *testing.T) {
	wantErr := errors.New("scalar row read failed")
	state := &checkedArrayState{
		columns: []string{"value"},
		rows:    [][]driver.Value{{[]byte("42")}},
		nextErr: wantErr,
	}
	db := newCheckedArrayDB(t, state)
	value, found, err := db.QIntChecked("SELECT value")
	if !errors.Is(err, wantErr) || !found || value != 42 {
		t.Fatalf("QIntChecked(later row error) = (%d, %t, %v), want (42, true, row error)", value, found, err)
	}
}
