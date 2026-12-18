package Pg

import (
	"context"
	"database/sql"
	"database/sql/driver"
	"encoding/json"
	"io"
	"os"
	"strconv"
	"strings"
	"testing"

	"github.com/jmoiron/sqlx"
	"github.com/kokizzu/gotro/D"
)

type jsonRowConnector struct{}

func (jsonRowConnector) Connect(context.Context) (driver.Conn, error) {
	return jsonRowConn{}, nil
}

func (jsonRowConnector) Driver() driver.Driver { return jsonRowDriver{} }

type jsonRowDriver struct{}

func (jsonRowDriver) Open(string) (driver.Conn, error) {
	return jsonRowConn{}, nil
}

type jsonRowConn struct{}

func (jsonRowConn) Prepare(string) (driver.Stmt, error) {
	return nil, driver.ErrSkip
}
func (jsonRowConn) Close() error              { return nil }
func (jsonRowConn) Begin() (driver.Tx, error) { return jsonRowTx{}, nil }

func (jsonRowConn) QueryContext(_ context.Context, query string, args []driver.NamedValue) (driver.Rows, error) {
	columns := []string{
		"id", "unique_id", "created_at", "updated_at", "deleted_at", "restored_at",
		"modified_at", "created_by", "updated_by", "deleted_by", "restored_by", "is_deleted", "data",
	}
	if strings.Contains(query, "WHERE id = $1") && len(args) == 1 && args[0].Value == int64(42) {
		return &jsonRowRows{columns: columns, values: []driver.Value{
			int64(42), "record-key", nil, nil, nil, nil, nil, int64(11), nil, int64(7), nil, true,
			[]byte(`{"name":"Ada"}`),
		}}, nil
	}
	if strings.Contains(query, "WHERE id = $1") && len(args) == 1 && args[0].Value == int64(404) {
		return &jsonRowRows{columns: columns}, nil
	}
	return nil, driver.ErrSkip
}

type jsonRowTx struct{}

func (jsonRowTx) Commit() error   { return nil }
func (jsonRowTx) Rollback() error { return nil }

type jsonRowRows struct {
	columns []string
	values  []driver.Value
	done    bool
}

func (r *jsonRowRows) Columns() []string { return r.columns }
func (*jsonRowRows) Close() error        { return nil }

func (r *jsonRowRows) Next(dest []driver.Value) error {
	if r.done || r.values == nil {
		return io.EOF
	}
	r.done = true
	copy(dest, r.values)
	return nil
}

func TestJsonRowSharedParityFixture(t *testing.T) {
	content, err := os.ReadFile("json_row_parity.tsv")
	if err != nil {
		t.Fatal(err)
	}
	db := sqlx.NewDb(sql.OpenDB(jsonRowConnector{}), "json-row-parity")
	t.Cleanup(func() { _ = db.Close() })
	postgres := &RDBMS{Adapter: db}

	cases := 0
	for lineNumber, line := range strings.Split(string(content), "\n") {
		line = strings.TrimSpace(line)
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.Split(line, "|")
		if len(fields) != 8 {
			t.Fatalf("fixture line %d has %d fields, want 8", lineNumber+1, len(fields))
		}
		id, err := strconv.ParseInt(fields[2], 10, 64)
		if err != nil {
			t.Fatalf("fixture line %d id: %v", lineNumber+1, err)
		}

		ajax := postgres.JsonRow(fields[1], id, func(record D.Record) string {
			if id == 42 && record.GetStr("name") != "Ada" {
				t.Fatalf("fixture %s loaded name %q, want Ada", fields[0], record.GetStr("name"))
			}
			if id == 404 && record.GetStr("name") != "" {
				t.Fatalf("missing fixture returned name %q", record.GetStr("name"))
			}
			if fields[4] == "true" {
				base, ok := record.(*Base)
				if !ok {
					t.Fatalf("fixture %s callback received %T, want *Base", fields[0], record)
				}
				base.XData.Set("callback_added", true)
			}
			return fields[3]
		})
		actual, err := json.Marshal(ajax.SX)
		if err != nil {
			t.Fatalf("fixture %s JSON: %v", fields[0], err)
		}
		if string(actual) != fields[7] {
			t.Errorf("fixture %s response = %s, want %s", fields[0], actual, fields[7])
		}
		cases++
	}
	if cases != 3 {
		t.Fatalf("checked %d JsonRow fixture cases, want 3", cases)
	}
}
