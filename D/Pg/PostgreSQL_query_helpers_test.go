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
	query          string
	queries        []string
	args           []driver.NamedValue
	countResult    driver.Value
	countResultSet bool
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
func (*queryConn) Close() error              { return nil }
func (*queryConn) Begin() (driver.Tx, error) { return queryTx{}, nil }

func (c *queryConn) QueryContext(_ context.Context, query string, args []driver.NamedValue) (driver.Rows, error) {
	c.capture.query = query
	c.capture.queries = append(c.capture.queries, query)
	c.capture.args = append([]driver.NamedValue(nil), args...)
	if strings.Contains(query, "SELECT COUNT(*)") || strings.Contains(query, "SELECT COALESCE((SELECT id FROM") {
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
	return driver.RowsAffected(1), nil
}

type queryTx struct{}

func (queryTx) Commit() error   { return nil }
func (queryTx) Rollback() error { return nil }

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
	assertForwarded := func(t *testing.T) {
		t.Helper()
		if capture.query != query {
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
		name string
		call func()
	}{
		{name: "QArray", call: func() { (&RDBMS{Adapter: db}).QArray(query, params...) }},
		{name: "QFirstMap", call: func() { (&RDBMS{Adapter: db}).QFirstMap(query, params...) }},
		{name: "QFirstArray", call: func() { (&RDBMS{Adapter: db}).QFirstArray(query, params...) }},
		{name: "QMapArray", call: func() { (&RDBMS{Adapter: db}).QMapArray(query, params...) }},
		{name: "QTsv", call: func() { (&RDBMS{Adapter: db}).QTsv("id\tvalue\n", query, params...) }},
		{name: "QStrIdxArrMap", call: func() { (&RDBMS{Adapter: db}).QStrIdxArrMap(0, query, params...) }},
		{name: "QStrShiftArrMap", call: func() { (&RDBMS{Adapter: db}).QStrShiftArrMap(query, params...) }},
		{name: "QStrMapMap", call: func() { (&RDBMS{Adapter: db}).QStrMapMap("id", query, params...) }},
		{name: "Tx.QFirstMap", call: func() {
			tx, err := db.Beginx()
			if err != nil {
				t.Fatalf("begin transaction: %v", err)
			}
			defer func() { _ = tx.Rollback() }()
			(&Tx{Trans: tx}).QFirstMap(query, params...)
		}},
	}

	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			capture.query = ""
			capture.args = nil
			test.call()
			assertForwarded(t)
		})
	}
}
