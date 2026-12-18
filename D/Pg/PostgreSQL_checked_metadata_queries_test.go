package Pg

import (
	"database/sql/driver"
	"errors"
	"testing"
)

func TestPostgreSQLMetadataQueriesChecked(t *testing.T) {
	t.Run("QCount wraps the row query", func(t *testing.T) {
		state := &checkedArrayState{columns: []string{"count"}, rows: [][]driver.Value{{int64(12)}}}
		got, found, err := newCheckedArrayDB(t, state).QCountChecked("SELECT id FROM users")
		if err != nil || !found || got != 12 {
			t.Fatalf("QCountChecked() = (%d, %t, %v), want (12, true, nil)", got, found, err)
		}
		wantQuery := "\nSELECT COUNT(*)\nFROM (\n\tSELECT id FROM users\n) count_sq0"
		if state.query != wantQuery || len(state.args) != 0 {
			t.Fatalf("query/args = %q / %#v, want exact wrapper and no parameters", state.query, state.args)
		}
	})

	t.Run("QId binds unique ID and reports found", func(t *testing.T) {
		uniqueID := "user' OR 1=1 --"
		state := &checkedArrayState{columns: []string{"id"}, rows: [][]driver.Value{{int64(7)}}}
		got, found, err := newCheckedArrayDB(t, state).QIdChecked("users", uniqueID)
		if err != nil || !found || got != 7 {
			t.Fatalf("QIdChecked() = (%d, %t, %v), want (7, true, nil)", got, found, err)
		}
		if state.query != "SELECT id FROM users WHERE unique_id = $1" || len(state.args) != 1 || state.args[0].Value != uniqueID {
			t.Fatalf("query/args = %q / %#v, want a bound unique ID", state.query, state.args)
		}
	})

	t.Run("QExists binds ID and returns existence plus found", func(t *testing.T) {
		state := &checkedArrayState{columns: []string{"count"}, rows: [][]driver.Value{{int64(1)}}}
		got, found, err := newCheckedArrayDB(t, state).QExistsChecked("users", 7)
		if err != nil || !found || !got {
			t.Fatalf("QExistsChecked() = (%t, %t, %v), want (true, true, nil)", got, found, err)
		}
		if state.query != "SELECT COUNT(*) FROM users WHERE id = $1" || len(state.args) != 1 || state.args[0].Value != int64(7) {
			t.Fatalf("query/args = %q / %#v, want a bound ID", state.query, state.args)
		}
	})

	t.Run("QUniq binds ID and returns text", func(t *testing.T) {
		state := &checkedArrayState{columns: []string{"unique_id"}, rows: [][]driver.Value{{[]byte("user-key")}}}
		got, found, err := newCheckedArrayDB(t, state).QUniqChecked("users", 7)
		if err != nil || !found || got != "user-key" {
			t.Fatalf("QUniqChecked() = (%q, %t, %v), want (user-key, true, nil)", got, found, err)
		}
		if state.query != "SELECT unique_id FROM users WHERE id = $1" || len(state.args) != 1 || state.args[0].Value != int64(7) {
			t.Fatalf("query/args = %q / %#v, want a bound ID", state.query, state.args)
		}
	})

	t.Run("missing rows are distinct from false or zero values", func(t *testing.T) {
		db := newCheckedArrayDB(t, &checkedArrayState{columns: []string{"value"}})
		id, idFound, idErr := db.QIdChecked("users", "missing")
		exists, existsFound, existsErr := db.QExistsChecked("users", 7)
		uniqueID, uniqueFound, uniqueErr := db.QUniqChecked("users", 7)
		if idErr != nil || idFound || id != 0 || existsErr != nil || existsFound || exists || uniqueErr != nil || uniqueFound || uniqueID != "" {
			t.Fatalf("missing rows = (%d, %t, %v), (%t, %t, %v), (%q, %t, %v)", id, idFound, idErr, exists, existsFound, existsErr, uniqueID, uniqueFound, uniqueErr)
		}
	})

	t.Run("database errors are returned", func(t *testing.T) {
		wantErr := errors.New("query failed")
		state := &checkedArrayState{columns: []string{"value"}, queryErr: wantErr}
		got, found, err := newCheckedArrayDB(t, state).QIdChecked("users", "user-key")
		if !errors.Is(err, wantErr) || found || got != 0 {
			t.Fatalf("QIdChecked() = (%d, %t, %v), want (0, false, query error)", got, found, err)
		}
	})
}

func TestPostgreSQLTxMetadataQueriesChecked(t *testing.T) {
	tests := []struct {
		name  string
		json  driver.Value
		call  func(*Tx) (any, bool, error)
		want  any
		query string
		arg   driver.Value
		argN  int
	}{
		{
			name:  "QCount",
			json:  int64(12),
			call:  func(tx *Tx) (any, bool, error) { return tx.QCountChecked("SELECT id FROM users") },
			want:  int64(12),
			query: "\nSELECT COUNT(*)\nFROM (\n\tSELECT id FROM users\n) count_sq0",
		},
		{
			name:  "QId",
			json:  int64(7),
			call:  func(tx *Tx) (any, bool, error) { return tx.QIdChecked("users", "user-key") },
			want:  int64(7),
			query: "SELECT id FROM users WHERE unique_id = $1",
			arg:   "user-key",
			argN:  1,
		},
		{
			name:  "QExists",
			json:  int64(0),
			call:  func(tx *Tx) (any, bool, error) { return tx.QExistsChecked("users", 7) },
			want:  false,
			query: "SELECT COUNT(*) FROM users WHERE id = $1",
			arg:   int64(7),
			argN:  1,
		},
		{
			name:  "QUniq",
			json:  []byte("user-key"),
			call:  func(tx *Tx) (any, bool, error) { return tx.QUniqChecked("users", 7) },
			want:  "user-key",
			query: "SELECT unique_id FROM users WHERE id = $1",
			arg:   int64(7),
			argN:  1,
		},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			state := &checkedArrayState{columns: []string{"value"}, rows: [][]driver.Value{{test.json}}}
			db := newCheckedArrayDB(t, state)
			tx, err := db.Adapter.Beginx()
			if err != nil {
				t.Fatal(err)
			}
			defer func() { _ = tx.Rollback() }()
			got, found, err := test.call(&Tx{Trans: tx})
			if err != nil || !found || got != test.want {
				t.Fatalf("checked transaction query = (%#v, %t, %v), want (%#v, true, nil)", got, found, err, test.want)
			}
			if state.query != test.query || len(state.args) != test.argN ||
				(test.argN > 0 && state.args[0].Value != test.arg) {
				t.Fatalf("query/args = %q / %#v, want bound input", state.query, state.args)
			}
		})
	}
}

func TestPostgreSQLTxLegacyScalarHelpers(t *testing.T) {
	tests := []struct {
		name  string
		value driver.Value
		call  func(*Tx) any
		want  any
		query string
		args  []driver.Value
	}{
		{
			name:  "QBool forwards parameters",
			value: []byte("t"),
			call: func(tx *Tx) any {
				return tx.QBool("SELECT active FROM users WHERE id = $1", int64(7))
			},
			want:  true,
			query: "SELECT active FROM users WHERE id = $1",
			args:  []driver.Value{int64(7)},
		},
		{
			name:  "QCount wraps a row query",
			value: int64(12),
			call: func(tx *Tx) any {
				return tx.QCount("SELECT id FROM users")
			},
			want:  int64(12),
			query: "\nSELECT COUNT(*)\nFROM (\n\tSELECT id FROM users\n) count_sq0",
		},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			state := &checkedArrayState{columns: []string{"value"}, rows: [][]driver.Value{{test.value}}}
			db := newCheckedArrayDB(t, state)
			transaction, err := db.Adapter.Beginx()
			if err != nil {
				t.Fatal(err)
			}
			defer func() { _ = transaction.Rollback() }()
			got := test.call(&Tx{Trans: transaction})
			if got != test.want {
				t.Fatalf("legacy Tx helper = %#v, want %#v", got, test.want)
			}
			if state.query != test.query || len(state.args) != len(test.args) {
				t.Fatalf("query/args = %q / %#v, want %q / %#v", state.query, state.args, test.query, test.args)
			}
			for i, want := range test.args {
				if state.args[i].Value != want {
					t.Fatalf("argument %d = %#v, want %#v", i, state.args[i].Value, want)
				}
			}
		})
	}
}

func TestPostgreSQLMetadataLegacyWrappersUseBoundQueries(t *testing.T) {
	t.Run("RDBMS wrappers", func(t *testing.T) {
		tests := []struct {
			name  string
			value driver.Value
			call  func(*RDBMS) any
			want  any
			query string
			arg   driver.Value
			argN  int
		}{
			{name: "QCount", value: int64(12), call: func(db *RDBMS) any { return db.QCount("SELECT id FROM users") }, want: int64(12), query: "\nSELECT COUNT(*)\nFROM (\n\tSELECT id FROM users\n) count_sq0"},
			{name: "QId", value: int64(7), call: func(db *RDBMS) any { return db.QId("users", "user-key") }, want: int64(7), query: "SELECT id FROM users WHERE unique_id = $1", arg: "user-key", argN: 1},
			{name: "QExists", value: int64(1), call: func(db *RDBMS) any { return db.QExists("users", 7) }, want: true, query: "SELECT COUNT(*) FROM users WHERE id = $1", arg: int64(7), argN: 1},
			{name: "QUniq", value: []byte("user-key"), call: func(db *RDBMS) any { return db.QUniq("users", 7) }, want: "user-key", query: "SELECT unique_id FROM users WHERE id = $1", arg: int64(7), argN: 1},
		}
		for _, test := range tests {
			t.Run(test.name, func(t *testing.T) {
				state := &checkedArrayState{columns: []string{"value"}, rows: [][]driver.Value{{test.value}}}
				got := test.call(newCheckedArrayDB(t, state))
				if got != test.want {
					t.Fatalf("legacy wrapper = %#v, want %#v", got, test.want)
				}
				if state.query != test.query || len(state.args) != test.argN ||
					(test.argN > 0 && state.args[0].Value != test.arg) {
					t.Fatalf("query/args = %q / %#v, want bound input", state.query, state.args)
				}
			})
		}
	})

	t.Run("Tx wrappers", func(t *testing.T) {
		tests := []struct {
			name  string
			value driver.Value
			call  func(*Tx) any
			want  any
			query string
			arg   driver.Value
		}{
			{name: "QId", value: int64(7), call: func(tx *Tx) any { return tx.QId("users", "user-key") }, want: int64(7), query: "SELECT id FROM users WHERE unique_id = $1", arg: "user-key"},
			{name: "QExists", value: int64(1), call: func(tx *Tx) any { return tx.QExists("users", 7) }, want: true, query: "SELECT COUNT(*) FROM users WHERE id = $1", arg: int64(7)},
			{name: "QUniq", value: []byte("user-key"), call: func(tx *Tx) any { return tx.QUniq("users", 7) }, want: "user-key", query: "SELECT unique_id FROM users WHERE id = $1", arg: int64(7)},
		}
		for _, test := range tests {
			t.Run(test.name, func(t *testing.T) {
				state := &checkedArrayState{columns: []string{"value"}, rows: [][]driver.Value{{test.value}}}
				db := newCheckedArrayDB(t, state)
				transaction, err := db.Adapter.Beginx()
				if err != nil {
					t.Fatal(err)
				}
				defer func() { _ = transaction.Rollback() }()
				got := test.call(&Tx{Trans: transaction})
				if got != test.want {
					t.Fatalf("legacy wrapper = %#v, want %#v", got, test.want)
				}
				if state.query != test.query || len(state.args) != 1 || state.args[0].Value != test.arg {
					t.Fatalf("query/args = %q / %#v, want bound input", state.query, state.args)
				}
			})
		}
	})
}
