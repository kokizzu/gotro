package Pg

import (
	"database/sql/driver"
	"errors"
	"testing"
	"time"
)

var postgresBaseCheckedColumns = []string{
	"id", "unique_id", "created_at", "updated_at", "deleted_at", "restored_at", "modified_at",
	"created_by", "updated_by", "deleted_by", "restored_by", "is_deleted", "data",
}

func postgresBaseCheckedRow(data driver.Value) []driver.Value {
	created := time.Date(2024, time.January, 2, 3, 4, 5, 123456000, time.UTC)
	deleted := time.Date(2024, time.January, 3, 0, 0, 0, 0, time.UTC)
	return []driver.Value{
		int64(42), "record-key", created, nil, deleted, nil, created,
		int64(11), nil, int64(7), nil, true, data,
	}
}

func TestPostgreSQLBaseChecked(t *testing.T) {
	t.Run("RDBMS ID lookup binds the ID and scans explicit Base columns", func(t *testing.T) {
		state := &checkedArrayState{
			columns: postgresBaseCheckedColumns,
			rows:    [][]driver.Value{postgresBaseCheckedRow([]byte(`{"name":"Ada","count":7}`))},
		}
		db := newCheckedArrayDB(t, state)
		base, found, valid, err := db.QBaseChecked("records", 42)
		if err != nil || !found || !valid {
			t.Fatalf("QBaseChecked() = (found %t, valid %t, err %v), want (true, true, nil)", found, valid, err)
		}
		if base.Id != 42 || base.Table != "records" || base.Connection != db ||
			!base.UniqueId.Valid || base.UniqueId.String != "record-key" ||
			!base.CreatedAt.Valid || !base.DeletedAt.Valid || base.UpdatedAt.Valid ||
			!base.CreatedBy.Valid || base.UpdatedBy.Valid || !base.IsDeleted ||
			base.GetStr("name") != "Ada" || base.GetInt("count") != 7 {
			t.Fatalf("QBaseChecked() returned incomplete Base: %#v", base)
		}
		wantQuery := "SELECT id, unique_id, created_at, updated_at, deleted_at, restored_at, modified_at, created_by, updated_by, deleted_by, restored_by, COALESCE(is_deleted, false) AS is_deleted, COALESCE(data::text, '') AS data FROM records WHERE id = $1"
		if state.query != wantQuery || len(state.args) != 1 || state.args[0].Value != int64(42) {
			t.Fatalf("query/args = %q / %#v, want explicit columns and bound ID", state.query, state.args)
		}
	})

	t.Run("Tx unique lookup binds the key and preserves the first row", func(t *testing.T) {
		uniqueID := "key' OR 1=1 --"
		state := &checkedArrayState{
			columns: postgresBaseCheckedColumns,
			rows: [][]driver.Value{
				postgresBaseCheckedRow([]byte(`null`)),
				postgresBaseCheckedRow([]byte(`{"name":"ignored"}`)),
			},
		}
		db := newCheckedArrayDB(t, state)
		transaction, err := db.Adapter.Beginx()
		if err != nil {
			t.Fatal(err)
		}
		defer func() { _ = transaction.Rollback() }()
		base, found, valid, err := (&Tx{Trans: transaction}).QBaseUniqChecked("records", uniqueID)
		if err != nil || !found || !valid || base.Id != 42 || base.XData != nil {
			t.Fatalf("QBaseUniqChecked() = (Base %#v, found %t, valid %t, err %v), want first row with null map", base, found, valid, err)
		}
		if state.query != "SELECT id, unique_id, created_at, updated_at, deleted_at, restored_at, modified_at, created_by, updated_by, deleted_by, restored_by, COALESCE(is_deleted, false) AS is_deleted, COALESCE(data::text, '') AS data FROM records WHERE unique_id = $1" ||
			len(state.args) != 1 || state.args[0].Value != uniqueID {
			t.Fatalf("query/args = %q / %#v, want a bound unique ID", state.query, state.args)
		}
	})

	t.Run("RDBMS unique lookup sets its connection and binds the key", func(t *testing.T) {
		uniqueID := "record-key"
		state := &checkedArrayState{
			columns: postgresBaseCheckedColumns,
			rows:    [][]driver.Value{postgresBaseCheckedRow([]byte(`{"name":"Ada"}`))},
		}
		db := newCheckedArrayDB(t, state)
		base, found, valid, err := db.QBaseUniqChecked("records", uniqueID)
		if err != nil || !found || !valid || base.Connection != db || base.GetStr("name") != "Ada" {
			t.Fatalf("QBaseUniqChecked() = (Base %#v, found %t, valid %t, err %v)", base, found, valid, err)
		}
		if len(state.args) != 1 || state.args[0].Value != uniqueID {
			t.Fatalf("query/args = %q / %#v, want a bound unique ID", state.query, state.args)
		}
	})

	t.Run("legacy RDBMS unique lookup delegates and binds the key", func(t *testing.T) {
		uniqueID := "legacy' OR 1=1 --"
		state := &checkedArrayState{
			columns: postgresBaseCheckedColumns,
			rows:    [][]driver.Value{postgresBaseCheckedRow([]byte(`{"name":"Ada"}`))},
		}
		db := newCheckedArrayDB(t, state)
		base := db.QBaseUniq("records", uniqueID)
		if base.Id != 42 || base.Table != "records" || base.Connection != db || base.GetStr("name") != "Ada" {
			t.Fatalf("QBaseUniq() = %#v, want loaded Base and connection", base)
		}
		if state.query != "SELECT id, unique_id, created_at, updated_at, deleted_at, restored_at, modified_at, created_by, updated_by, deleted_by, restored_by, COALESCE(is_deleted, false) AS is_deleted, COALESCE(data::text, '') AS data FROM records WHERE unique_id = $1" ||
			len(state.args) != 1 || state.args[0].Value != uniqueID {
			t.Fatalf("query/args = %q / %#v, want a bound legacy unique ID", state.query, state.args)
		}
	})

	t.Run("scan and close errors are returned while preserving the row", func(t *testing.T) {
		badRow := postgresBaseCheckedRow([]byte(`{}`))
		badRow[0] = "not-an-integer"
		base, found, valid, err := newCheckedArrayDB(t, &checkedArrayState{
			columns: postgresBaseCheckedColumns,
			rows:    [][]driver.Value{badRow},
		}).QBaseChecked("records", 42)
		if err == nil || !found || valid || base.Table != "records" {
			t.Fatalf("scan failure = (Base %#v, found %t, valid %t, err %v), want found invalid row and scan error", base, found, valid, err)
		}

		closeErr := errors.New("rows close failed")
		base, found, valid, err = newCheckedArrayDB(t, &checkedArrayState{
			columns:  postgresBaseCheckedColumns,
			rows:     [][]driver.Value{postgresBaseCheckedRow([]byte(`{}`))},
			closeErr: closeErr,
		}).QBaseChecked("records", 42)
		if !errors.Is(err, closeErr) || !found || valid || base.Id != 42 {
			t.Fatalf("close failure = (Base %#v, found %t, valid %t, err %v), want partial Base and close error", base, found, valid, err)
		}
	})

	t.Run("missing rows and nonpositive lookups are valid and distinguishable", func(t *testing.T) {
		db := newCheckedArrayDB(t, &checkedArrayState{columns: postgresBaseCheckedColumns})
		base, found, valid, err := db.QBaseChecked("records", 42)
		if err != nil || found || !valid || base.Table != "records" || base.Connection != db {
			t.Fatalf("missing QBaseChecked() = (Base %#v, found %t, valid %t, err %v)", base, found, valid, err)
		}
		state := &checkedArrayState{columns: postgresBaseCheckedColumns}
		db = newCheckedArrayDB(t, state)
		base, found, valid, err = db.QBaseChecked("records", 0)
		if err != nil || found || !valid || base.Table != "records" || state.query != "" {
			t.Fatalf("nonpositive QBaseChecked() = (Base %#v, found %t, valid %t, err %v), query %q", base, found, valid, err, state.query)
		}
		base, found, valid, err = db.QBaseUniqChecked("records", "")
		if err != nil || found || !valid || base.Table != "records" || state.query != "" {
			t.Fatalf("empty-key QBaseUniqChecked() = (Base %#v, found %t, valid %t, err %v), query %q", base, found, valid, err, state.query)
		}
	})

	t.Run("invalid JSON and unexpected column shapes invalidate only the row", func(t *testing.T) {
		for _, test := range []struct {
			name    string
			columns []string
			row     []driver.Value
		}{
			{name: "malformed JSON", columns: postgresBaseCheckedColumns, row: postgresBaseCheckedRow([]byte(`{`))},
			{name: "non-object JSON", columns: postgresBaseCheckedColumns, row: postgresBaseCheckedRow([]byte(`[1,2]`))},
			{name: "wrong column count", columns: postgresBaseCheckedColumns[:12], row: postgresBaseCheckedRow([]byte(`{}`))[:12]},
		} {
			t.Run(test.name, func(t *testing.T) {
				base, found, valid, err := newCheckedArrayDB(t, &checkedArrayState{
					columns: test.columns,
					rows:    [][]driver.Value{test.row},
				}).QBaseChecked("records", 42)
				if err != nil || !found || valid {
					t.Fatalf("QBaseChecked() = (found %t, valid %t, err %v), want row found but invalid", found, valid, err)
				}
				if test.name == "malformed JSON" || test.name == "non-object JSON" {
					if base.XData == nil || len(base.XData) != 0 {
						t.Fatalf("invalid JSON fallback = %#v, want empty map", base.XData)
					}
				}
			})
		}
	})

	t.Run("query and later row errors preserve found Base and invalidate it", func(t *testing.T) {
		wantErr := errors.New("row transport failed")
		state := &checkedArrayState{
			columns: postgresBaseCheckedColumns,
			rows:    [][]driver.Value{postgresBaseCheckedRow([]byte(`{"name":"Ada"}`))},
			nextErr: wantErr,
		}
		base, found, valid, err := newCheckedArrayDB(t, state).QBaseChecked("records", 42)
		if !errors.Is(err, wantErr) || !found || valid || base.Id != 42 || base.GetStr("name") != "Ada" {
			t.Fatalf("QBaseChecked() = (Base %#v, found %t, valid %t, err %v), want partial Base with row error", base, found, valid, err)
		}

		queryErr := errors.New("query rejected")
		base, found, valid, err = newCheckedArrayDB(t, &checkedArrayState{queryErr: queryErr}).QBaseChecked("records", 42)
		if !errors.Is(err, queryErr) || found || valid || base.Table != "records" {
			t.Fatalf("query failure = (Base %#v, found %t, valid %t, err %v)", base, found, valid, err)
		}
	})

	t.Run("nil adapters and transactions return errors", func(t *testing.T) {
		if base, found, valid, err := (*RDBMS)(nil).QBaseChecked("records", 42); err == nil || found || valid || base.Table != "records" {
			t.Fatalf("nil RDBMS result = (Base %#v, found %t, valid %t, err %v)", base, found, valid, err)
		}
		if base, found, valid, err := (*Tx)(nil).QBaseUniqChecked("records", "key"); err == nil || found || valid || base.Table != "records" {
			t.Fatalf("nil Tx result = (Base %#v, found %t, valid %t, err %v)", base, found, valid, err)
		}
	})
}
