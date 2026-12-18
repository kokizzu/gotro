package Pg

import (
	"context"
	"database/sql"
	"database/sql/driver"
	"errors"
	"io"
	"reflect"
	"testing"

	"github.com/jmoiron/sqlx"
)

type checkedArrayState struct {
	query     string
	args      []driver.NamedValue
	columns   []string
	rows      [][]driver.Value
	queryErr  error
	nextErr   error
	closeErr  error
	nextCalls int
}

type checkedArrayConnector struct{ state *checkedArrayState }

func (c checkedArrayConnector) Connect(context.Context) (driver.Conn, error) {
	return checkedArrayConn{state: c.state}, nil
}
func (checkedArrayConnector) Driver() driver.Driver { return checkedArrayDriver{} }

type checkedArrayDriver struct{}

func (checkedArrayDriver) Open(string) (driver.Conn, error) {
	return nil, errors.New("checkedArrayConnector is required")
}

type checkedArrayConn struct{ state *checkedArrayState }

func (checkedArrayConn) Prepare(string) (driver.Stmt, error) { return nil, driver.ErrSkip }
func (checkedArrayConn) Close() error                        { return nil }
func (checkedArrayConn) Begin() (driver.Tx, error)           { return checkedArrayTx{}, nil }
func (c checkedArrayConn) QueryContext(_ context.Context, query string, args []driver.NamedValue) (driver.Rows, error) {
	c.state.query = query
	c.state.args = append([]driver.NamedValue(nil), args...)
	if c.state.queryErr != nil {
		return nil, c.state.queryErr
	}
	c.state.nextCalls = 0
	return &checkedArrayRows{state: c.state}, nil
}

type checkedArrayTx struct{}

func (checkedArrayTx) Commit() error   { return nil }
func (checkedArrayTx) Rollback() error { return nil }

type checkedArrayRows struct {
	state      *checkedArrayState
	row        int
	rowErrSent bool
}

func (r *checkedArrayRows) Columns() []string { return r.state.columns }
func (r *checkedArrayRows) Close() error      { return r.state.closeErr }
func (r *checkedArrayRows) Next(dest []driver.Value) error {
	r.state.nextCalls++
	if r.row < len(r.state.rows) {
		copy(dest, r.state.rows[r.row])
		r.row++
		return nil
	}
	if r.state.nextErr != nil && !r.rowErrSent {
		r.rowErrSent = true
		return r.state.nextErr
	}
	return io.EOF
}

func newCheckedArrayDB(t *testing.T, state *checkedArrayState) *RDBMS {
	t.Helper()
	db := sqlx.NewDb(sql.OpenDB(checkedArrayConnector{state: state}), "checked-array-test")
	db.SetMaxOpenConns(1)
	t.Cleanup(func() { _ = db.Close() })
	return &RDBMS{Adapter: db}
}

func TestPostgreSQLCheckedArrayReaders(t *testing.T) {
	t.Run("integer array reads first column and forwards parameters", func(t *testing.T) {
		state := &checkedArrayState{
			columns: []string{"value", "ignored"},
			rows:    [][]driver.Value{{int64(1), "x"}, {[]byte("-2"), "y"}},
		}
		db := newCheckedArrayDB(t, state)
		got, valid, err := db.QIntArrChecked("SELECT value, ignored WHERE id=$1", int64(9))
		if err != nil || !valid || !reflect.DeepEqual(got, []int64{1, -2}) {
			t.Fatalf("QIntArrChecked() = (%v, %t, %v), want ([1 -2], true, nil)", got, valid, err)
		}
		if state.query != "SELECT value, ignored WHERE id=$1" || len(state.args) != 1 || state.args[0].Value != int64(9) {
			t.Fatalf("query/args = %q / %#v, want bound integer parameter", state.query, state.args)
		}
	})

	t.Run("integer invalid and NULL cells preserve positions", func(t *testing.T) {
		state := &checkedArrayState{
			columns: []string{"value"},
			rows:    [][]driver.Value{{nil}, {[]byte("not-an-integer")}, {int64(4)}},
		}
		got, valid, err := newCheckedArrayDB(t, state).QIntArrChecked("SELECT value")
		if err != nil || valid || !reflect.DeepEqual(got, []int64{0, 0, 4}) {
			t.Fatalf("QIntArrChecked() = (%v, %t, %v), want ([0 0 4], false, nil)", got, valid, err)
		}
	})

	t.Run("empty integer and string results are valid", func(t *testing.T) {
		state := &checkedArrayState{columns: []string{"value"}}
		db := newCheckedArrayDB(t, state)
		ints, intsValid, intsErr := db.QIntArrChecked("SELECT value WHERE FALSE")
		if intsErr != nil || !intsValid || len(ints) != 0 {
			t.Fatalf("QIntArrChecked(empty) = (%v, %t, %v), want empty, true, nil", ints, intsValid, intsErr)
		}
		strings, stringsValid, stringsErr := db.QStrArrChecked("SELECT value WHERE FALSE")
		if stringsErr != nil || !stringsValid || len(strings) != 0 {
			t.Fatalf("QStrArrChecked(empty) = (%q, %t, %v), want empty, true, nil", strings, stringsValid, stringsErr)
		}
	})

	t.Run("string array owns values and marks NULL invalid", func(t *testing.T) {
		state := &checkedArrayState{
			columns: []string{"value", "ignored"},
			rows:    [][]driver.Value{{[]byte("alpha"), "x"}, {nil, "y"}, {"omega", "z"}},
		}
		got, valid, err := newCheckedArrayDB(t, state).QStrArrChecked("SELECT value, ignored")
		if err != nil || valid || !reflect.DeepEqual(got, []string{"alpha", "", "omega"}) {
			t.Fatalf("QStrArrChecked() = (%q, %t, %v), want ([alpha '' omega], false, nil)", got, valid, err)
		}
	})

	t.Run("string array preserves PostgreSQL boolean text", func(t *testing.T) {
		state := &checkedArrayState{columns: []string{"value"}, rows: [][]driver.Value{{true}, {false}}}
		got, valid, err := newCheckedArrayDB(t, state).QStrArrChecked("SELECT value")
		if err != nil || !valid || !reflect.DeepEqual(got, []string{"t", "f"}) {
			t.Fatalf("QStrArrChecked(booleans) = (%q, %t, %v), want ([t f], true, nil)", got, valid, err)
		}
	})

	t.Run("JSON integer array reads only first row and matches scalar conversion", func(t *testing.T) {
		state := &checkedArrayState{
			columns: []string{"value", "ignored"},
			rows: [][]driver.Value{
				{[]byte(`[1,-2,3.9,"4",true,false,null]`), "x"},
				{[]byte(`not-json`), "y"},
			},
		}
		got, valid, err := newCheckedArrayDB(t, state).QJsonIntArrChecked("SELECT value, ignored")
		want := []int64{1, -2, 3, 4, 1, 0, 0}
		if err != nil || !valid || !reflect.DeepEqual(got, want) {
			t.Fatalf("QJsonIntArrChecked() = (%v, %t, %v), want (%v, true, nil)", got, valid, err, want)
		}
	})

	t.Run("JSON integer array preserves integer precision", func(t *testing.T) {
		state := &checkedArrayState{
			columns: []string{"value"},
			rows:    [][]driver.Value{{[]byte(`[9007199254740993,9223372036854775807]`)}},
		}
		got, valid, err := newCheckedArrayDB(t, state).QJsonIntArrChecked("SELECT value")
		want := []int64{9007199254740993, 9223372036854775807}
		if err != nil || !valid || !reflect.DeepEqual(got, want) {
			t.Fatalf("QJsonIntArrChecked() = (%v, %t, %v), want (%v, true, nil)", got, valid, err, want)
		}
	})

	t.Run("JSON integer array distinguishes missing NULL malformed and non-array", func(t *testing.T) {
		cases := []struct {
			name  string
			rows  [][]driver.Value
			valid bool
		}{
			{name: "missing"},
			{name: "NULL", rows: [][]driver.Value{{nil}}},
			{name: "malformed", rows: [][]driver.Value{{[]byte(`[1,]`)}}},
			{name: "object", rows: [][]driver.Value{{[]byte(`{"value":1}`)}}},
			{name: "empty array", rows: [][]driver.Value{{[]byte(`[]`)}}, valid: true},
		}
		for _, tc := range cases {
			t.Run(tc.name, func(t *testing.T) {
				state := &checkedArrayState{columns: []string{"value"}, rows: tc.rows}
				got, valid, err := newCheckedArrayDB(t, state).QJsonIntArrChecked("SELECT value")
				if err != nil || valid != tc.valid || len(got) != 0 {
					t.Fatalf("QJsonIntArrChecked() = (%v, %t, %v), want empty, %t, nil", got, valid, err, tc.valid)
				}
			})
		}
	})

	t.Run("driver errors return partial values and invalidate results", func(t *testing.T) {
		wantErr := errors.New("row transport failed")
		state := &checkedArrayState{
			columns: []string{"value"},
			rows:    [][]driver.Value{{int64(8)}},
			nextErr: wantErr,
		}
		got, valid, err := newCheckedArrayDB(t, state).QIntArrChecked("SELECT value")
		if !errors.Is(err, wantErr) || valid || !reflect.DeepEqual(got, []int64{8}) {
			t.Fatalf("QIntArrChecked() = (%v, %t, %v), want ([8], false, row error)", got, valid, err)
		}
	})

	t.Run("JSON array driver errors retain parsed values", func(t *testing.T) {
		wantErr := errors.New("row transport failed")
		state := &checkedArrayState{
			columns: []string{"value"},
			rows:    [][]driver.Value{{[]byte(`[3,4]`)}},
			nextErr: wantErr,
		}
		got, valid, err := newCheckedArrayDB(t, state).QJsonIntArrChecked("SELECT value")
		if !errors.Is(err, wantErr) || valid || !reflect.DeepEqual(got, []int64{3, 4}) {
			t.Fatalf("QJsonIntArrChecked() = (%v, %t, %v), want ([3 4], false, row error)", got, valid, err)
		}
	})

	t.Run("close errors invalidate otherwise complete results", func(t *testing.T) {
		wantErr := errors.New("rows close failed")
		state := &checkedArrayState{
			columns:  []string{"value"},
			rows:     [][]driver.Value{{int64(8)}},
			closeErr: wantErr,
		}
		got, valid, err := newCheckedArrayDB(t, state).QIntArrChecked("SELECT value")
		if !errors.Is(err, wantErr) || valid || !reflect.DeepEqual(got, []int64{8}) {
			t.Fatalf("QIntArrChecked() = (%v, %t, %v), want ([8], false, close error)", got, valid, err)
		}
	})

	t.Run("query errors are returned", func(t *testing.T) {
		wantErr := errors.New("query rejected")
		state := &checkedArrayState{queryErr: wantErr}
		got, valid, err := newCheckedArrayDB(t, state).QStrArrChecked("SELECT value")
		if !errors.Is(err, wantErr) || valid || len(got) != 0 {
			t.Fatalf("QStrArrChecked() = (%q, %t, %v), want empty, false, query error", got, valid, err)
		}
	})

	t.Run("transaction checked arrays use the active transaction", func(t *testing.T) {
		state := &checkedArrayState{columns: []string{"value"}, rows: [][]driver.Value{{int64(5)}, {int64(6)}}}
		db := newCheckedArrayDB(t, state)
		tx, err := db.Adapter.Beginx()
		if err != nil {
			t.Fatal(err)
		}
		defer func() { _ = tx.Rollback() }()
		got, valid, err := (&Tx{Trans: tx}).QIntArrChecked("SELECT value")
		if err != nil || !valid || !reflect.DeepEqual(got, []int64{5, 6}) {
			t.Fatalf("Tx.QIntArrChecked() = (%v, %t, %v), want ([5 6], true, nil)", got, valid, err)
		}
	})

	t.Run("nil receivers return errors", func(t *testing.T) {
		var db *RDBMS
		if got, valid, err := db.QIntArrChecked("SELECT 1"); err == nil || valid || len(got) != 0 {
			t.Fatalf("nil RDBMS QIntArrChecked() = (%v, %t, %v), want empty, false, error", got, valid, err)
		}
		var tx *Tx
		if got, valid, err := tx.QStrArrChecked("SELECT 'x'"); err == nil || valid || len(got) != 0 {
			t.Fatalf("nil Tx QStrArrChecked() = (%q, %t, %v), want empty, false, error", got, valid, err)
		}
	})
}
