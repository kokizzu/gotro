package Pg

import (
	"database/sql"
	"errors"
	"strings"
	"testing"

	"github.com/jmoiron/sqlx"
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
