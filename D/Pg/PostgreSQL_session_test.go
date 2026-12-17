package Pg

import (
	"database/sql"
	"encoding/json"
	"errors"
	"os"
	"reflect"
	"strconv"
	"strings"
	"testing"

	"github.com/jmoiron/sqlx"
	"github.com/kokizzu/gotro/M"
)

func TestPostgreSessionIncReadsReturningValue(t *testing.T) {
	capture := &queryCapture{sessionIncResult: int64(8), sessionIncResultSet: true}
	db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-session-inc")
	t.Cleanup(func() { _ = db.Close() })

	session := PostgreSession{Pool: &RDBMS{Adapter: db}, Table: "session_records"}
	if got := session.Inc("session-counter"); got != 8 {
		t.Fatalf("Inc() = %d, want returned increment value 8", got)
	}
	if capture.queryCalls != 1 || capture.execCalls != 0 {
		t.Fatalf("Inc() used %d query calls and %d exec calls, want 1 query and no exec", capture.queryCalls, capture.execCalls)
	}
	if capture.commitCalls != 1 || capture.rollbackCalls != 0 {
		t.Fatalf("Inc() committed %d times and rolled back %d times, want 1 commit and no rollback", capture.commitCalls, capture.rollbackCalls)
	}
	if !strings.Contains(capture.query, "RETURNING") || !strings.Contains(capture.query, "::BIGINT") || !strings.Contains(capture.query, "jsonb_merge") {
		t.Fatalf("Inc() did not query its RETURNING value: %q", capture.query)
	}
}

func TestPostgreSessionIncCheckedReturnsQueryError(t *testing.T) {
	wantErr := errors.New("counter query failed")
	capture := &queryCapture{sessionIncError: wantErr}
	db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-session-inc-error")
	t.Cleanup(func() { _ = db.Close() })

	session := PostgreSession{Pool: &RDBMS{Adapter: db}, Table: "session_records"}
	if got, err := session.IncChecked("session-counter"); !errors.Is(err, wantErr) || got != 0 {
		t.Fatalf("IncChecked() = (%d, %v), want (0, %v)", got, err, wantErr)
	}
	if capture.commitCalls != 0 || capture.rollbackCalls != 1 {
		t.Fatalf("failed IncChecked() committed %d times and rolled back %d times, want no commit and 1 rollback", capture.commitCalls, capture.rollbackCalls)
	}
}

func TestPostgreSessionExpiryConversionFixture(t *testing.T) {
	contents, err := os.ReadFile("session_expiry_parity.tsv")
	if err != nil {
		t.Fatal(err)
	}
	cases := 0
	for lineNumber, line := range strings.Split(string(contents), "\n") {
		line = strings.TrimSpace(line)
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.Split(line, "|")
		if len(fields) != 3 {
			t.Fatalf("fixture line %d has %d fields, want 3", lineNumber+1, len(fields))
		}
		var value any
		if err := json.Unmarshal([]byte(fields[1]), &value); err != nil {
			t.Fatalf("fixture line %d value JSON: %v", lineNumber+1, err)
		}
		want, err := strconv.ParseInt(fields[2], 10, 64)
		if err != nil {
			t.Fatalf("fixture line %d expected integer: %v", lineNumber+1, err)
		}
		got := (M.SX{SESSION_EXPIRY_KEY: value}).GetInt(SESSION_EXPIRY_KEY)
		if got != want {
			t.Errorf("fixture %q conversion = %d, want %d", fields[0], got, want)
		}
		cases++
	}
	if cases != 7 {
		t.Fatalf("session expiry fixture has %d cases, want 7", cases)
	}
}

func TestPostgreSessionGetStrConversionFixture(t *testing.T) {
	contents, err := os.ReadFile("session_getstr_parity.tsv")
	if err != nil {
		t.Fatal(err)
	}
	cases := 0
	for lineNumber, line := range strings.Split(string(contents), "\n") {
		line = strings.TrimSpace(line)
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.Split(line, "|")
		if len(fields) != 3 {
			t.Fatalf("fixture line %d has %d fields, want 3", lineNumber+1, len(fields))
		}
		var value any
		if err := json.Unmarshal([]byte(fields[1]), &value); err != nil {
			t.Fatalf("fixture line %d value JSON: %v", lineNumber+1, err)
		}
		want := fields[2]
		if want == "@empty@" {
			want = ""
		}
		got := (M.SX{SESSION_VALUE_KEY: value}).GetStr(SESSION_VALUE_KEY)
		if got != want {
			t.Errorf("fixture %q conversion = %q, want %q", fields[0], got, want)
		}
		cases++
	}
	if cases != 12 {
		t.Fatalf("session GetStr fixture has %d cases, want 12", cases)
	}
}

func TestPostgreSessionGetAnyCheckedJSONValues(t *testing.T) {
	cases := []struct {
		name string
		raw  string
		want any
	}{
		{name: "string", raw: `"session"`, want: "session"},
		{name: "integer", raw: `42`, want: int64(42)},
		{name: "unsigned integer", raw: `18446744073709551615`, want: uint64(18446744073709551615)},
		{name: "float", raw: `1.5`, want: float64(1.5)},
		{name: "boolean", raw: `true`, want: true},
		{name: "null", raw: `null`, want: nil},
		{name: "array", raw: `[false,1.5]`, want: []any{false, float64(1.5)}},
		{name: "object", raw: `{"nested":{"ok":true}}`, want: map[string]any{"nested": map[string]any{"ok": true}}},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			capture := &queryCapture{sessionAnyKey: "session-key", sessionAnyResult: tc.raw, sessionAnyResultSet: true}
			db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-session-any-"+tc.name)
			t.Cleanup(func() { _ = db.Close() })
			session := PostgreSession{Pool: &RDBMS{Adapter: db}, Table: "session_records"}

			got, found, err := session.GetAnyChecked("session-key")
			if err != nil || !found {
				t.Fatalf("GetAnyChecked() = (%#v, %t, %v), want a found JSON value", got, found, err)
			}
			if !reflect.DeepEqual(got, tc.want) {
				t.Fatalf("GetAnyChecked() = %#v, want %#v", got, tc.want)
			}
			if !strings.Contains(capture.query, `FROM "session_records" WHERE unique_id = $1 AND NOT is_deleted`) {
				t.Fatalf("GetAnyChecked() query does not filter by quoted table and active row: %q", capture.query)
			}
		})
	}
}

func TestPostgreSessionGetAnyCheckedMissingAndErrors(t *testing.T) {
	t.Run("missing row", func(t *testing.T) {
		capture := &queryCapture{sessionAnyKey: "missing-key"}
		db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-session-any-missing")
		t.Cleanup(func() { _ = db.Close() })
		session := PostgreSession{Pool: &RDBMS{Adapter: db}, Table: "session_records"}

		got, found, err := session.GetAnyChecked("missing-key")
		if err != nil || found || got != nil {
			t.Fatalf("GetAnyChecked() = (%#v, %t, %v), want (nil, false, nil)", got, found, err)
		}
	})

	t.Run("database error", func(t *testing.T) {
		wantErr := errors.New("session read failed")
		capture := &queryCapture{sessionAnyKey: "error-key", sessionAnyError: wantErr}
		db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-session-any-error")
		t.Cleanup(func() { _ = db.Close() })
		session := PostgreSession{Pool: &RDBMS{Adapter: db}, Table: "session_records"}

		got, found, err := session.GetAnyChecked("error-key")
		if !errors.Is(err, wantErr) || found || got != nil {
			t.Fatalf("GetAnyChecked() = (%#v, %t, %v), want (nil, false, %v)", got, found, err, wantErr)
		}
	})

	t.Run("missing value", func(t *testing.T) {
		capture := &queryCapture{sessionAnyKey: "empty-value", sessionAnyResult: "", sessionAnyResultSet: true}
		db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-session-any-empty-value")
		t.Cleanup(func() { _ = db.Close() })
		session := PostgreSession{Pool: &RDBMS{Adapter: db}, Table: "session_records"}

		got, found, err := session.GetAnyChecked("empty-value")
		if err != nil || found || got != nil {
			t.Fatalf("GetAnyChecked() = (%#v, %t, %v), want (nil, false, nil)", got, found, err)
		}
	})

	t.Run("out of range integer", func(t *testing.T) {
		capture := &queryCapture{sessionAnyKey: "wide-integer", sessionAnyResult: `18446744073709551616`, sessionAnyResultSet: true}
		db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-session-any-wide-integer")
		t.Cleanup(func() { _ = db.Close() })
		session := PostgreSession{Pool: &RDBMS{Adapter: db}, Table: "session_records"}

		got, found, err := session.GetAnyChecked("wide-integer")
		if err != nil || found || got != nil {
			t.Fatalf("GetAnyChecked() = (%#v, %t, %v), want (nil, false, nil)", got, found, err)
		}
	})
}
