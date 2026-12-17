package Pg

import (
	"database/sql"
	"errors"
	"strings"
	"testing"

	"github.com/jmoiron/sqlx"
)

func newPostgreExistsFixture(t *testing.T, capture *queryCapture) *RDBMS {
	t.Helper()
	db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-exists-checked")
	t.Cleanup(func() { _ = db.Close() })
	return &RDBMS{Adapter: db}
}

func TestPostgreSQLExistenceChecked(t *testing.T) {
	t.Run("ViewExists binds the name and reports found", func(t *testing.T) {
		name := `missing' OR TRUE --`
		capture := &queryCapture{countResult: int64(1), countResultSet: true}
		db := newPostgreExistsFixture(t, capture)
		exists, found, err := db.ViewExistsChecked(name)
		if err != nil || !found || !exists {
			t.Fatalf("ViewExistsChecked() = (%t, %t, %v), want (true, true, nil)", exists, found, err)
		}
		if len(capture.queryArgs) != 1 || len(capture.queryArgs[0]) != 1 || capture.queryArgs[0][0].Value != name {
			t.Fatalf("ViewExistsChecked() args = %#v, want bound name %q", capture.queryArgs, name)
		}
		if strings.Contains(capture.query, name) || !strings.Contains(capture.query, "table_name = $1") {
			t.Fatalf("ViewExistsChecked() query is not parameterized: %q", capture.query)
		}
	})

	t.Run("TableExists reports a missing relation", func(t *testing.T) {
		capture := &queryCapture{countResult: int64(0), countResultSet: true}
		db := newPostgreExistsFixture(t, capture)
		exists, found, err := db.TableExistsChecked("missing_table")
		if err != nil || !found || exists {
			t.Fatalf("TableExistsChecked() = (%t, %t, %v), want (false, true, nil)", exists, found, err)
		}
		if len(capture.args) != 1 || capture.args[0].Value != "missing_table" || !strings.Contains(capture.query, "information_schema.tables") {
			t.Fatalf("TableExistsChecked() query/args = (%q, %#v), want a bound name against information_schema.tables", capture.query, capture.args)
		}
	})

	t.Run("no row reports found false", func(t *testing.T) {
		capture := &queryCapture{countNoRow: true}
		db := newPostgreExistsFixture(t, capture)
		exists, found, err := db.ViewExistsChecked("view_name")
		if err != nil || found || exists {
			t.Fatalf("ViewExistsChecked() = (%t, %t, %v), want (false, false, nil)", exists, found, err)
		}
	})

	t.Run("query error is returned", func(t *testing.T) {
		wantErr := errors.New("relation lookup failed")
		capture := &queryCapture{existenceQueryError: wantErr}
		db := newPostgreExistsFixture(t, capture)
		exists, found, err := db.TableExistsChecked("items")
		if !errors.Is(err, wantErr) || found || exists {
			t.Fatalf("TableExistsChecked() = (%t, %t, %v), want (false, false, %v)", exists, found, err, wantErr)
		}
	})

	t.Run("legacy wrappers preserve bool results", func(t *testing.T) {
		capture := &queryCapture{countResult: int64(0), countResultSet: true}
		db := newPostgreExistsFixture(t, capture)
		if db.ViewExists("missing_view") || db.TableExists("missing_table") {
			t.Fatal("legacy existence wrapper reported a missing relation as existing")
		}
		if capture.queryCalls != 2 {
			t.Fatalf("legacy existence wrappers made %d queries, want 2", capture.queryCalls)
		}
	})

	t.Run("nil adapter reports an error", func(t *testing.T) {
		var db *RDBMS
		if _, _, err := db.ViewExistsChecked("view_name"); err == nil {
			t.Fatal("ViewExistsChecked(nil) returned nil error")
		}
		if _, _, err := (&RDBMS{}).TableExistsChecked("table_name"); err == nil {
			t.Fatal("TableExistsChecked with a nil adapter returned nil error")
		}
	})
}
