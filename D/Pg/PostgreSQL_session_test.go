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
	"github.com/kokizzu/gotro/T"
)

func TestPostgreSessionIncReadsReturningValue(t *testing.T) {
	key := `session'counter`
	capture := &queryCapture{sessionIncResult: int64(8), sessionIncResultSet: true}
	db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-session-inc")
	t.Cleanup(func() { _ = db.Close() })

	session := PostgreSession{Pool: &RDBMS{Adapter: db}, Table: "session_records"}
	if got := session.Inc(key); got != 8 {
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
	if len(capture.args) != 3 || capture.args[0].Value != key || capture.args[1].Value != SESSION_VALUE_KEY || capture.args[2].Value != SESSION_DBACTOR_ID {
		t.Fatalf("Inc() parameters = %#v, want key, value field, and actor ID", capture.args)
	}
	if strings.Contains(capture.query, key) || !strings.Contains(capture.query, "$1") {
		t.Fatalf("Inc() did not bind the session key: %q", capture.query)
	}
}

func TestPostgreSessionIncCheckedWithStatus(t *testing.T) {
	t.Run("returned value", func(t *testing.T) {
		capture := &queryCapture{sessionIncResult: int64(8), sessionIncResultSet: true}
		db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-session-inc-status")
		t.Cleanup(func() { _ = db.Close() })
		session := PostgreSession{Pool: &RDBMS{Adapter: db}, Table: "session_records"}

		value, found, err := session.IncCheckedWithStatus("session-counter")
		if err != nil || !found || value != 8 {
			t.Fatalf("IncCheckedWithStatus() = (%d, %t, %v), want (8, true, nil)", value, found, err)
		}
	})

	t.Run("no returned row", func(t *testing.T) {
		capture := &queryCapture{}
		db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-session-inc-no-row")
		t.Cleanup(func() { _ = db.Close() })
		session := PostgreSession{Pool: &RDBMS{Adapter: db}, Table: "session_records"}

		value, found, err := session.IncCheckedWithStatus("session-counter")
		if err != nil || found || value != 0 {
			t.Fatalf("IncCheckedWithStatus() = (%d, %t, %v), want (0, false, nil)", value, found, err)
		}
		if capture.commitCalls != 0 || capture.rollbackCalls != 1 {
			t.Fatalf("empty IncCheckedWithStatus() committed %d times and rolled back %d times, want no commit and 1 rollback", capture.commitCalls, capture.rollbackCalls)
		}
	})

	t.Run("query error", func(t *testing.T) {
		wantErr := errors.New("counter query failed")
		capture := &queryCapture{sessionIncError: wantErr}
		db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-session-inc-status-error")
		t.Cleanup(func() { _ = db.Close() })
		session := PostgreSession{Pool: &RDBMS{Adapter: db}, Table: "session_records"}

		value, found, err := session.IncCheckedWithStatus("session-counter")
		if !errors.Is(err, wantErr) || found || value != 0 {
			t.Fatalf("IncCheckedWithStatus() = (%d, %t, %v), want (0, false, %v)", value, found, err, wantErr)
		}
		if capture.commitCalls != 0 || capture.rollbackCalls != 1 {
			t.Fatalf("failed IncCheckedWithStatus() committed %d times and rolled back %d times, want no commit and 1 rollback", capture.commitCalls, capture.rollbackCalls)
		}
	})

	t.Run("commit error preserves returned value", func(t *testing.T) {
		wantErr := errors.New("counter commit failed")
		capture := &queryCapture{sessionIncResult: int64(8), sessionIncResultSet: true, commitError: wantErr}
		db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-session-inc-commit-error")
		t.Cleanup(func() { _ = db.Close() })
		session := PostgreSession{Pool: &RDBMS{Adapter: db}, Table: "session_records"}

		value, found, err := session.IncCheckedWithStatus("session-counter")
		if !errors.Is(err, wantErr) || found || value != 8 {
			t.Fatalf("IncCheckedWithStatus() = (%d, %t, %v), want (8, false, %v)", value, found, err, wantErr)
		}
		if capture.commitCalls != 1 || capture.rollbackCalls != 0 {
			t.Fatalf("commit failure committed %d times and rolled back %d times, want 1 commit attempt and no rollback", capture.commitCalls, capture.rollbackCalls)
		}
	})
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

func TestPostgreSessionNewSessionChecked(t *testing.T) {
	t.Run("initializes session and audit indexes", func(t *testing.T) {
		capture := &queryCapture{countResult: int64(0), countResultSet: true}
		db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-session-init")
		t.Cleanup(func() { _ = db.Close() })

		session, err := NewSessionChecked(&RDBMS{Adapter: db}, "session_records", "")
		if err != nil || session == nil || session.Table != "session_records" {
			t.Fatalf("NewSessionChecked() = (%#v, %v), want initialized session_records", session, err)
		}
		if capture.commitCalls != 3 || capture.rollbackCalls != 0 {
			t.Fatalf("NewSessionChecked() committed %d times and rolled back %d times, want 3 commits and no rollback", capture.commitCalls, capture.rollbackCalls)
		}
		joined := strings.Join(capture.queries, "\n")
		for _, expected := range []string{
			"CREATE OR REPLACE FUNCTION timestamp_changer()",
			"CREATE OR REPLACE FUNCTION jsonb_merge(JSONB, JSONB)",
			"CREATE TABLE IF NOT EXISTS session_records",
			"session_records__unique__pattern ON session_records",
			"session_records_data_idx ON session_records USING GIN(data)",
			"CREATE TABLE IF NOT EXISTS _log_session_records",
			"_log_session_records__record_id__idx",
		} {
			if !strings.Contains(joined, expected) {
				t.Errorf("NewSessionChecked() statements omit %q", expected)
			}
		}
		if strings.Contains(joined, "__unique__patern__index") || strings.Contains(joined, "CREATE INDEX IF NOT EXISTS ON session_records USING GIN(data)") {
			t.Fatal("NewSessionChecked() emitted an outdated or invalid PostgreSQL index definition")
		}
		var gotIndexNames []string
		for i, query := range capture.queries {
			if strings.Contains(query, "SELECT COUNT(*) FROM pg_indexes WHERE indexname = $1") {
				if len(capture.queryArgs[i]) != 1 {
					t.Errorf("index lookup %q did not bind its index name: %#v", query, capture.queryArgs[i])
					continue
				}
				indexName, ok := capture.queryArgs[i][0].Value.(string)
				if !ok {
					t.Errorf("index lookup %q bound a non-string index name: %#v", query, capture.queryArgs[i])
					continue
				}
				gotIndexNames = append(gotIndexNames, indexName)
			}
		}
		wantIndexNames := []string{
			"session_records__is_deleted__index",
			"session_records__modified_at__index",
			"session_records__unique__pattern",
			"session_records_data_idx",
			"_log_session_records__record_id__idx",
			"_log_session_records__date__idx",
			"_log_session_records__user_id__idx",
		}
		if !reflect.DeepEqual(gotIndexNames, wantIndexNames) {
			t.Errorf("bound PostgreSQL index lookups = %#v, want %#v", gotIndexNames, wantIndexNames)
		}
		triggerBound := false
		for i, query := range capture.queries {
			if strings.Contains(query, "SELECT COUNT(*) FROM pg_trigger WHERE tgname = $1") {
				triggerBound = len(capture.queryArgs[i]) == 1 && capture.queryArgs[i][0].Value == "session_records__timestamp_changer"
			}
		}
		if !triggerBound {
			t.Error("timestamp trigger catalog lookup did not bind its name")
		}
	})

	for _, tc := range []struct {
		name           string
		query          string
		wantCommits    int
		wantRollbacks  int
		zeroIndexCount bool
	}{
		{name: "trigger function error", query: "CREATE OR REPLACE FUNCTION timestamp_changer()", wantRollbacks: 1},
		{name: "SQL helper function error", query: "CREATE OR REPLACE FUNCTION jsonb_merge", wantCommits: 1, wantRollbacks: 1},
		{name: "session table error", query: "CREATE TABLE IF NOT EXISTS session_records", wantCommits: 2, wantRollbacks: 1},
		{name: "index lookup error", query: "SELECT COUNT(*) FROM pg_indexes", wantCommits: 2, wantRollbacks: 1},
		{name: "index creation error", query: "CREATE INDEX IF NOT EXISTS session_records__is_deleted__index", wantCommits: 2, wantRollbacks: 1, zeroIndexCount: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			wantErr := errors.New("session initialization failed")
			capture := &queryCapture{sessionInitErrorContains: tc.query, sessionInitError: wantErr}
			if tc.zeroIndexCount {
				capture.countResult = int64(0)
				capture.countResultSet = true
			}
			db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-session-init-error")
			t.Cleanup(func() { _ = db.Close() })

			session, err := NewSessionChecked(&RDBMS{Adapter: db}, "session_records", "")
			if !errors.Is(err, wantErr) || session != nil {
				t.Fatalf("NewSessionChecked() = (%#v, %v), want nil session and %v", session, err, wantErr)
			}
			if capture.commitCalls != tc.wantCommits || capture.rollbackCalls != tc.wantRollbacks {
				t.Fatalf("NewSessionChecked() committed %d times and rolled back %d times, want %d commits and %d rollbacks", capture.commitCalls, capture.rollbackCalls, tc.wantCommits, tc.wantRollbacks)
			}
		})
	}

	t.Run("commit error", func(t *testing.T) {
		wantErr := errors.New("session initialization commit failed")
		capture := &queryCapture{commitError: wantErr}
		db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-session-init-commit-error")
		t.Cleanup(func() { _ = db.Close() })

		session, err := NewSessionChecked(&RDBMS{Adapter: db}, "session_records", "")
		if !errors.Is(err, wantErr) || session != nil {
			t.Fatalf("NewSessionChecked() = (%#v, %v), want nil session and %v", session, err, wantErr)
		}
		if capture.commitCalls != 1 || capture.rollbackCalls != 0 {
			t.Fatalf("commit failure used %d commits and %d rollbacks, want 1 commit attempt and no rollback", capture.commitCalls, capture.rollbackCalls)
		}
	})

	t.Run("nil connection", func(t *testing.T) {
		session, err := NewSessionChecked(nil, "session_records", "")
		if err == nil || session != nil {
			t.Fatalf("NewSessionChecked(nil) = (%#v, %v), want nil session and error", session, err)
		}
	})

	t.Run("nil adapter", func(t *testing.T) {
		session, err := NewSessionChecked(&RDBMS{}, "session_records", "")
		if err == nil || session != nil {
			t.Fatalf("NewSessionChecked() with nil adapter = (%#v, %v), want nil session and error", session, err)
		}
	})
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

func TestPostgreSessionCheckedReadConversions(t *testing.T) {
	t.Run("GetStr", func(t *testing.T) {
		capture := &queryCapture{sessionDataKey: "string-key", sessionDataResult: `{"value":0.1}`, sessionDataSet: true}
		db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-session-string-checked")
		t.Cleanup(func() { _ = db.Close() })
		session := PostgreSession{Pool: &RDBMS{Adapter: db}, Table: "session_records"}

		got, found, err := session.GetStrChecked("string-key")
		if err != nil || !found || got != "0.1" {
			t.Fatalf("GetStrChecked() = (%q, %t, %v), want (0.1, true, nil)", got, found, err)
		}
	})

	t.Run("GetInt", func(t *testing.T) {
		capture := &queryCapture{sessionDataKey: "integer-key", sessionDataResult: `{"value":1900000000.5}`, sessionDataSet: true}
		db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-session-integer-checked")
		t.Cleanup(func() { _ = db.Close() })
		session := PostgreSession{Pool: &RDBMS{Adapter: db}, Table: "session_records"}

		got, found, err := session.GetIntChecked("integer-key")
		if err != nil || !found || got != 1900000000 {
			t.Fatalf("GetIntChecked() = (%d, %t, %v), want (1900000000, true, nil)", got, found, err)
		}
	})

	t.Run("GetMSX", func(t *testing.T) {
		capture := &queryCapture{sessionDataKey: "map-key", sessionDataResult: `{"value":{"role":"admin"}}`, sessionDataSet: true}
		db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-session-msx-checked")
		t.Cleanup(func() { _ = db.Close() })
		session := PostgreSession{Pool: &RDBMS{Adapter: db}, Table: "session_records"}

		got, found, err := session.GetMSXChecked("map-key")
		if err != nil || !found || !reflect.DeepEqual(got, M.SX{"role": "admin"}) {
			t.Fatalf("GetMSXChecked() = (%#v, %t, %v), want (M.SX{role:admin}, true, nil)", got, found, err)
		}
	})

	t.Run("GetMSX rejects non-object values", func(t *testing.T) {
		capture := &queryCapture{sessionDataKey: "array-key", sessionDataResult: `{"value":[1,2]}`, sessionDataSet: true}
		db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-session-msx-checked-array")
		t.Cleanup(func() { _ = db.Close() })
		session := PostgreSession{Pool: &RDBMS{Adapter: db}, Table: "session_records"}

		got, found, err := session.GetMSXChecked("array-key")
		if err != nil || found || len(got) != 0 {
			t.Fatalf("GetMSXChecked() = (%#v, %t, %v), want (empty, false, nil)", got, found, err)
		}
	})

	t.Run("Expiry", func(t *testing.T) {
		capture := &queryCapture{sessionDataKey: "expiry-key", sessionDataResult: `{"expired_at":1900000000}`, sessionDataSet: true}
		db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-session-expiry-checked")
		t.Cleanup(func() { _ = db.Close() })
		session := PostgreSession{Pool: &RDBMS{Adapter: db}, Table: "session_records"}

		got, found, err := session.ExpiryChecked("expiry-key")
		if err != nil || !found || got != 1900000000-T.Epoch() {
			t.Fatalf("ExpiryChecked() = (%d, %t, %v), want (%d, true, nil)", got, found, err, 1900000000-T.Epoch())
		}
	})
}

func TestPostgreSessionCheckedReadMissingAndErrors(t *testing.T) {
	t.Run("missing row", func(t *testing.T) {
		capture := &queryCapture{sessionDataKey: "missing-key"}
		db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-session-checked-missing")
		t.Cleanup(func() { _ = db.Close() })
		session := PostgreSession{Pool: &RDBMS{Adapter: db}, Table: "session_records"}

		got, found, err := session.GetIntChecked("missing-key")
		if err != nil || found || got != 0 {
			t.Fatalf("GetIntChecked() = (%d, %t, %v), want (0, false, nil)", got, found, err)
		}
	})

	t.Run("missing field in existing row", func(t *testing.T) {
		capture := &queryCapture{sessionDataKey: "empty-map-key", sessionDataResult: `{}`, sessionDataSet: true}
		db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-session-checked-empty-map")
		t.Cleanup(func() { _ = db.Close() })
		session := PostgreSession{Pool: &RDBMS{Adapter: db}, Table: "session_records"}

		got, found, err := session.GetStrChecked("empty-map-key")
		if err != nil || !found || got != "" {
			t.Fatalf("GetStrChecked() = (%q, %t, %v), want (empty, true, nil)", got, found, err)
		}
	})

	t.Run("database error", func(t *testing.T) {
		wantErr := errors.New("session checked read failed")
		capture := &queryCapture{sessionDataKey: "error-key", sessionDataError: wantErr}
		db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-session-checked-error")
		t.Cleanup(func() { _ = db.Close() })
		session := PostgreSession{Pool: &RDBMS{Adapter: db}, Table: "session_records"}

		got, found, err := session.GetMSXChecked("error-key")
		if !errors.Is(err, wantErr) || found || len(got) != 0 {
			t.Fatalf("GetMSXChecked() = (%#v, %t, %v), want (empty, false, %v)", got, found, err, wantErr)
		}
	})

	t.Run("invalid stored JSON", func(t *testing.T) {
		capture := &queryCapture{sessionDataKey: "invalid-json-key", sessionDataResult: `{invalid`, sessionDataSet: true}
		db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-session-checked-invalid-json")
		t.Cleanup(func() { _ = db.Close() })
		session := PostgreSession{Pool: &RDBMS{Adapter: db}, Table: "session_records"}

		got, found, err := session.GetIntChecked("invalid-json-key")
		if err == nil || !found || got != 0 {
			t.Fatalf("GetIntChecked() = (%d, %t, %v), want (0, true, JSON error)", got, found, err)
		}
	})
}

func TestPostgreSessionCheckedWrites(t *testing.T) {
	t.Run("SetVal preserves arbitrary keys and merges the value", func(t *testing.T) {
		key := `session'key`
		capture := &queryCapture{sessionWriteKey: key, sessionWriteResult: int64(17), sessionWriteSet: true}
		db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-session-set-checked")
		t.Cleanup(func() { _ = db.Close() })
		session := PostgreSession{Pool: &RDBMS{Adapter: db}, Table: "session_records"}

		id, found, err := session.SetValChecked(key, M.SX{"name": "Ada"})
		if err != nil || !found || id != 17 {
			t.Fatalf("SetValChecked() = (%d, %t, %v), want (17, true, nil)", id, found, err)
		}
		if len(capture.args) != 4 || capture.args[0].Value != key || capture.args[1].Value != SESSION_VALUE_KEY || capture.args[2].Value != `{"name":"Ada"}` || capture.args[3].Value != SESSION_DBACTOR_ID {
			t.Fatalf("SetValChecked() parameters = %#v, want key, field, JSON value, and actor ID", capture.args)
		}
		if strings.Contains(capture.query, key) || !strings.Contains(capture.query, "ON CONFLICT (unique_id)") || !strings.Contains(capture.query, "COALESCE(data, '{}'::jsonb) ||") {
			t.Fatalf("SetValChecked() query is not parameterized/upserted: %q", capture.query)
		}
	})

	t.Run("FadeVal includes expiry", func(t *testing.T) {
		capture := &queryCapture{sessionWriteKey: "fade-key", sessionWriteResult: int64(18), sessionWriteSet: true}
		db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-session-fade-checked")
		t.Cleanup(func() { _ = db.Close() })
		session := PostgreSession{Pool: &RDBMS{Adapter: db}, Table: "session_records"}

		before := T.Epoch()
		id, found, err := session.FadeValChecked("fade-key", "temporary", 60)
		after := T.Epoch()
		if err != nil || !found || id != 18 {
			t.Fatalf("FadeValChecked() = (%d, %t, %v), want (18, true, nil)", id, found, err)
		}
		if len(capture.args) != 6 || capture.args[0].Value != "fade-key" || capture.args[1].Value != SESSION_VALUE_KEY || capture.args[2].Value != `"temporary"` || capture.args[3].Value != SESSION_DBACTOR_ID || capture.args[4].Value != SESSION_EXPIRY_KEY {
			t.Fatalf("FadeValChecked() parameters = %#v, want key, value field, JSON value, actor ID, expiry field, expiry", capture.args)
		}
		expiry, ok := capture.args[5].Value.(int64)
		if !ok || expiry < before+60 || expiry > after+60 {
			t.Fatalf("FadeValChecked() expiry parameter = %#v, want current epoch + 60 seconds", capture.args[5].Value)
		}
		if !strings.Contains(capture.query, "$5::text, $6::bigint") {
			t.Fatalf("FadeValChecked() query omits expiry: %q", capture.query)
		}
	})

	t.Run("Del returns affected state", func(t *testing.T) {
		capture := &queryCapture{sessionDeleteRows: 1, sessionDeleteSet: true}
		db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-session-del-checked")
		t.Cleanup(func() { _ = db.Close() })
		session := PostgreSession{Pool: &RDBMS{Adapter: db}, Table: "session_records"}

		deleted, err := session.DelChecked("delete-key")
		if err != nil || !deleted {
			t.Fatalf("DelChecked() = (%t, %v), want (true, nil)", deleted, err)
		}
		if len(capture.args) != 2 || capture.args[0].Value != int64(1) || capture.args[1].Value != "delete-key" {
			t.Fatalf("DelChecked() parameters = %#v, want actor ID and key", capture.args)
		}
	})

	t.Run("legacy SetVal wrapper persists through checked upsert", func(t *testing.T) {
		capture := &queryCapture{sessionWriteKey: "legacy-set-key", sessionWriteResult: int64(19), sessionWriteSet: true}
		db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-session-legacy-set")
		t.Cleanup(func() { _ = db.Close() })
		session := PostgreSession{Pool: &RDBMS{Adapter: db}, Table: "session_records"}

		session.SetVal("legacy-set-key", "legacy-value")
		if capture.queryCalls != 1 || !strings.Contains(capture.query, "ON CONFLICT (unique_id)") {
			t.Fatalf("SetVal() made %d query calls with query %q, want one checked upsert", capture.queryCalls, capture.query)
		}
	})

	t.Run("legacy FadeVal wrapper persists expiry through checked upsert", func(t *testing.T) {
		capture := &queryCapture{sessionWriteKey: "legacy-fade-key", sessionWriteResult: int64(20), sessionWriteSet: true}
		db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-session-legacy-fade")
		t.Cleanup(func() { _ = db.Close() })
		session := PostgreSession{Pool: &RDBMS{Adapter: db}, Table: "session_records"}

		session.FadeVal("legacy-fade-key", "legacy-value", 60)
		if capture.queryCalls != 1 || len(capture.args) != 6 || !strings.Contains(capture.query, "$5::text, $6::bigint") || capture.args[4].Value != SESSION_EXPIRY_KEY {
			t.Fatalf("FadeVal() made %d query calls with query %q and args %#v, want one expiring upsert", capture.queryCalls, capture.query, capture.args)
		}
	})

	t.Run("legacy Del wrapper soft-deletes through checked update", func(t *testing.T) {
		capture := &queryCapture{sessionDeleteRows: 1, sessionDeleteSet: true}
		db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-session-legacy-del")
		t.Cleanup(func() { _ = db.Close() })
		session := PostgreSession{Pool: &RDBMS{Adapter: db}, Table: "session_records"}

		session.Del("legacy-delete-key")
		if capture.execCalls != 1 || !strings.Contains(capture.query, "AND NOT is_deleted") {
			t.Fatalf("Del() made %d exec calls with query %q, want one active-row soft delete", capture.execCalls, capture.query)
		}
	})
}

func TestPostgreSessionCheckedWritesMissingAndErrors(t *testing.T) {
	t.Run("SetVal no returned row", func(t *testing.T) {
		capture := &queryCapture{sessionWriteKey: "missing-write-key"}
		db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-session-set-missing")
		t.Cleanup(func() { _ = db.Close() })
		session := PostgreSession{Pool: &RDBMS{Adapter: db}, Table: "session_records"}

		id, found, err := session.SetValChecked("missing-write-key", "value")
		if err != nil || found || id != 0 {
			t.Fatalf("SetValChecked() = (%d, %t, %v), want (0, false, nil)", id, found, err)
		}
	})

	t.Run("SetVal database error", func(t *testing.T) {
		wantErr := errors.New("session write failed")
		capture := &queryCapture{sessionWriteKey: "error-write-key", sessionWriteError: wantErr}
		db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-session-set-error")
		t.Cleanup(func() { _ = db.Close() })
		session := PostgreSession{Pool: &RDBMS{Adapter: db}, Table: "session_records"}

		id, found, err := session.SetValChecked("error-write-key", "value")
		if !errors.Is(err, wantErr) || found || id != 0 {
			t.Fatalf("SetValChecked() = (%d, %t, %v), want (0, false, %v)", id, found, err, wantErr)
		}
	})

	t.Run("SetVal invalid JSON value", func(t *testing.T) {
		session := PostgreSession{}
		id, found, err := session.SetValChecked("invalid-value", json.RawMessage(`{broken`))
		if err == nil || found || id != 0 {
			t.Fatalf("SetValChecked() = (%d, %t, %v), want (0, false, JSON error)", id, found, err)
		}
	})

	t.Run("Del with no affected row", func(t *testing.T) {
		capture := &queryCapture{sessionDeleteRows: 0, sessionDeleteSet: true}
		db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-session-del-missing")
		t.Cleanup(func() { _ = db.Close() })
		session := PostgreSession{Pool: &RDBMS{Adapter: db}, Table: "session_records"}

		deleted, err := session.DelChecked("missing-delete-key")
		if err != nil || deleted {
			t.Fatalf("DelChecked() = (%t, %v), want (false, nil)", deleted, err)
		}
	})

	t.Run("Del database error", func(t *testing.T) {
		wantErr := errors.New("session delete failed")
		capture := &queryCapture{sessionDeleteError: wantErr}
		db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-session-del-error")
		t.Cleanup(func() { _ = db.Close() })
		session := PostgreSession{Pool: &RDBMS{Adapter: db}, Table: "session_records"}

		deleted, err := session.DelChecked("error-delete-key")
		if !errors.Is(err, wantErr) || deleted {
			t.Fatalf("DelChecked() = (%t, %v), want (false, %v)", deleted, err, wantErr)
		}
	})
}
