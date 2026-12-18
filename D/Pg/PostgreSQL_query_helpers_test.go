package Pg

import (
	"context"
	"database/sql"
	"database/sql/driver"
	"errors"
	"io"
	"reflect"
	"strings"
	"testing"

	"github.com/jmoiron/sqlx"
)

type queryCapture struct {
	query                    string
	queries                  []string
	queryArgs                [][]driver.NamedValue
	args                     []driver.NamedValue
	countResult              driver.Value
	countResultSet           bool
	countNoRow               bool
	existenceQueryError      error
	sequenceNextID           driver.Value
	sequenceNextIDSet        bool
	sequenceQueryError       error
	sequenceExecError        error
	scalarQuery              string
	scalarResult             driver.Value
	scalarResultSet          bool
	scalarQueryError         error
	sessionIncResult         driver.Value
	sessionIncResultSet      bool
	sessionIncError          error
	sessionAnyKey            string
	sessionAnyResult         driver.Value
	sessionAnyResultSet      bool
	sessionAnyError          error
	sessionDataKey           string
	sessionDataResult        driver.Value
	sessionDataSet           bool
	sessionDataError         error
	sessionWriteKey          string
	sessionWriteResult       driver.Value
	sessionWriteSet          bool
	sessionWriteError        error
	sessionDeleteRows        int64
	sessionDeleteSet         bool
	sessionDeleteError       error
	sessionInitErrorContains string
	sessionInitError         error
	queryCalls               int
	execCalls                int
	commitCalls              int
	rollbackCalls            int
	commitError              error
}

type queryConnector struct {
	capture *queryCapture
}

func (c queryConnector) Connect(context.Context) (driver.Conn, error) {
	return &queryConn{capture: c.capture}, nil
}

func (queryConnector) Driver() driver.Driver { return queryDriver{} }

type queryDriver struct{}

func (queryDriver) Open(string) (driver.Conn, error) {
	return nil, errors.New("queryConnector is required")
}

type queryConn struct {
	capture *queryCapture
}

func (*queryConn) Prepare(string) (driver.Stmt, error) {
	return nil, errors.New("prepared statements are not supported")
}
func (*queryConn) Close() error                { return nil }
func (c *queryConn) Begin() (driver.Tx, error) { return queryTx{capture: c.capture}, nil }

func (c *queryConn) QueryContext(_ context.Context, query string, args []driver.NamedValue) (driver.Rows, error) {
	c.capture.query = query
	c.capture.queries = append(c.capture.queries, query)
	c.capture.args = append([]driver.NamedValue(nil), args...)
	c.capture.queryArgs = append(c.capture.queryArgs, append([]driver.NamedValue(nil), args...))
	c.capture.queryCalls++
	if c.capture.sessionInitError != nil && strings.Contains(query, c.capture.sessionInitErrorContains) {
		return nil, c.capture.sessionInitError
	}
	if strings.Contains(query, "SELECT COALESCE(MAX(id)+1,1) FROM") {
		if c.capture.sequenceQueryError != nil {
			return nil, c.capture.sequenceQueryError
		}
		if !c.capture.sequenceNextIDSet {
			return &queryRows{columns: []string{"next_id"}, done: true}, nil
		}
		return &queryRows{columns: []string{"next_id"}, values: []driver.Value{c.capture.sequenceNextID}}, nil
	}
	if strings.Contains(query, "gotro_") {
		projection := []byte(`[]`)
		if strings.HasPrefix(query, "SELECT COALESCE(jsonb_object_agg") ||
			strings.HasPrefix(query, "SELECT COALESCE((SELECT to_jsonb(gotro_row) FROM (") {
			projection = []byte(`{}`)
		}
		return &queryRows{columns: []string{"value"}, values: []driver.Value{projection}}, nil
	}
	if strings.Contains(query, "information_schema.") && c.capture.existenceQueryError != nil {
		return nil, c.capture.existenceQueryError
	}
	if query == c.capture.scalarQuery && c.capture.scalarQuery != "" {
		if c.capture.scalarQueryError != nil {
			return nil, c.capture.scalarQueryError
		}
		if !c.capture.scalarResultSet {
			return &queryRows{columns: []string{"value"}, done: true}, nil
		}
		return &queryRows{columns: []string{"value"}, values: []driver.Value{c.capture.scalarResult}}, nil
	}
	if strings.Contains(query, "SELECT COALESCE((data->'value')::text,'') FROM") {
		if c.capture.sessionAnyError != nil {
			return nil, c.capture.sessionAnyError
		}
		if len(args) != 1 || args[0].Value != c.capture.sessionAnyKey {
			return nil, errors.New("unexpected PostgreSQL session any key")
		}
		if !c.capture.sessionAnyResultSet {
			return &queryRows{columns: []string{"value"}, done: true}, nil
		}
		return &queryRows{columns: []string{"value"}, values: []driver.Value{c.capture.sessionAnyResult}}, nil
	}
	if strings.Contains(query, "SELECT COALESCE(data::text,'') FROM") {
		if c.capture.sessionDataError != nil {
			return nil, c.capture.sessionDataError
		}
		if len(args) != 1 || args[0].Value != c.capture.sessionDataKey {
			return nil, errors.New("unexpected PostgreSQL session data key")
		}
		if !c.capture.sessionDataSet {
			return &queryRows{columns: []string{"data"}, done: true}, nil
		}
		return &queryRows{columns: []string{"data"}, values: []driver.Value{c.capture.sessionDataResult}}, nil
	}
	if strings.Contains(query, `INSERT INTO "session_records" (unique_id, data, created_by)`) && strings.Contains(query, "ON CONFLICT (unique_id)") {
		if c.capture.sessionWriteError != nil {
			return nil, c.capture.sessionWriteError
		}
		if len(args) < 2 || args[0].Value != c.capture.sessionWriteKey {
			return nil, errors.New("unexpected PostgreSQL session write key")
		}
		if !c.capture.sessionWriteSet {
			return &queryRows{columns: []string{"id"}, done: true}, nil
		}
		return &queryRows{columns: []string{"id"}, values: []driver.Value{c.capture.sessionWriteResult}}, nil
	}
	if strings.Contains(query, "INSERT INTO") && strings.Contains(query, "session_records") && strings.Contains(query, "jsonb_merge") {
		if c.capture.sessionIncError != nil {
			return nil, c.capture.sessionIncError
		}
		if c.capture.sessionIncResultSet {
			return &queryRows{columns: []string{"value"}, values: []driver.Value{c.capture.sessionIncResult}}, nil
		}
		return &queryRows{columns: []string{"value"}, done: true}, nil
	}
	if strings.Contains(query, "SELECT COUNT(*)") || strings.Contains(query, "SELECT COALESCE((SELECT id FROM") {
		if c.capture.countNoRow {
			return &queryRows{columns: []string{"count"}, done: true}, nil
		}
		count := driver.Value(int64(7))
		if c.capture.countResultSet {
			count = c.capture.countResult
		}
		return &queryRows{columns: []string{"count"}, values: []driver.Value{count}}, nil
	}
	if strings.HasPrefix(query, "INSERT INTO row_records(") {
		return &queryRows{columns: []string{"id"}, values: []driver.Value{int64(7)}}, nil
	}
	return &queryRows{}, nil
}

func (c *queryConn) ExecContext(_ context.Context, query string, args []driver.NamedValue) (driver.Result, error) {
	c.capture.query = query
	c.capture.queries = append(c.capture.queries, query)
	c.capture.args = append([]driver.NamedValue(nil), args...)
	c.capture.queryArgs = append(c.capture.queryArgs, append([]driver.NamedValue(nil), args...))
	c.capture.execCalls++
	if c.capture.sessionInitError != nil && strings.Contains(query, c.capture.sessionInitErrorContains) {
		return nil, c.capture.sessionInitError
	}
	if strings.Contains(query, "ALTER SEQUENCE") && c.capture.sequenceExecError != nil {
		return nil, c.capture.sequenceExecError
	}
	if strings.Contains(query, `UPDATE "session_records" SET deleted_by`) {
		if c.capture.sessionDeleteError != nil {
			return nil, c.capture.sessionDeleteError
		}
		if c.capture.sessionDeleteSet {
			return driver.RowsAffected(c.capture.sessionDeleteRows), nil
		}
	}
	return driver.RowsAffected(1), nil
}

type queryTx struct{ capture *queryCapture }

func (tx queryTx) Commit() error {
	if tx.capture != nil {
		tx.capture.commitCalls++
		return tx.capture.commitError
	}
	return nil
}
func (tx queryTx) Rollback() error {
	if tx.capture != nil {
		tx.capture.rollbackCalls++
	}
	return nil
}

type queryRows struct {
	done    bool
	columns []string
	values  []driver.Value
}

func (r *queryRows) Columns() []string {
	if r.columns != nil {
		return r.columns
	}
	return []string{"id", "value"}
}
func (*queryRows) Close() error { return nil }

func (r *queryRows) Next(values []driver.Value) error {
	if r.done {
		return io.EOF
	}
	r.done = true
	if r.values != nil {
		copy(values, r.values)
		return nil
	}
	values[0] = int64(7)
	values[1] = "answer"
	return nil
}

func TestQueryHelpersForwardParameters(t *testing.T) {
	capture := &queryCapture{}
	db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "query-helper-test")
	t.Cleanup(func() { _ = db.Close() })

	query := "SELECT id, value WHERE value = $1 AND id = $2"
	params := []any{"needle' OR 1=1 --", int64(9)}
	assertForwarded := func(t *testing.T, wrapped bool) {
		t.Helper()
		if wrapped && !strings.Contains(capture.query, query) {
			t.Fatalf("wrapped query %q does not contain original query %q", capture.query, query)
		}
		if !wrapped && capture.query != query {
			t.Fatalf("query = %q, want %q", capture.query, query)
		}
		got := make([]any, len(capture.args))
		for i, arg := range capture.args {
			got[i] = arg.Value
		}
		if !reflect.DeepEqual(got, params) {
			t.Fatalf("parameters = %#v, want %#v", got, params)
		}
	}

	tests := []struct {
		name    string
		wrapped bool
		call    func()
	}{
		{name: "QArray", wrapped: true, call: func() { (&RDBMS{Adapter: db}).QArray(query, params...) }},
		{name: "QFirstMap", wrapped: true, call: func() { (&RDBMS{Adapter: db}).QFirstMap(query, params...) }},
		{name: "QFirstArray", wrapped: true, call: func() { (&RDBMS{Adapter: db}).QFirstArray(query, params...) }},
		{name: "QMapArray", wrapped: true, call: func() { (&RDBMS{Adapter: db}).QMapArray(query, params...) }},
		{name: "QTsv", call: func() { (&RDBMS{Adapter: db}).QTsv("id\tvalue\n", query, params...) }},
		{name: "QStrIdxArrMap", wrapped: true, call: func() { (&RDBMS{Adapter: db}).QStrIdxArrMap(0, query, params...) }},
		{name: "QStrShiftArrMap", wrapped: true, call: func() { (&RDBMS{Adapter: db}).QStrShiftArrMap(query, params...) }},
		{name: "QStrMapMap", wrapped: true, call: func() { (&RDBMS{Adapter: db}).QStrMapMap("id", query, params...) }},
		{name: "QStrArrMap alias", wrapped: true, call: func() { (&RDBMS{Adapter: db}).QStrArrMap(query, params...) }},
		{name: "Tx.QFirstMap", wrapped: true, call: func() {
			tx, err := db.Beginx()
			if err != nil {
				t.Fatalf("begin transaction: %v", err)
			}
			defer func() { _ = tx.Rollback() }()
			(&Tx{Trans: tx}).QFirstMap(query, params...)
		}},
		{name: "Tx.QStrArrMap", wrapped: true, call: func() {
			tx, err := db.Beginx()
			if err != nil {
				t.Fatalf("begin transaction: %v", err)
			}
			defer func() { _ = tx.Rollback() }()
			(&Tx{Trans: tx}).QStrArrMap(query, params...)
		}},
	}

	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			capture.query = ""
			capture.args = nil
			test.call()
			assertForwarded(t, test.wrapped)
		})
	}
}
