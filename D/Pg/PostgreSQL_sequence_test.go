package Pg

import (
	"database/sql"
	"errors"
	"testing"

	"github.com/jmoiron/sqlx"
)

func newPostgreSequenceFixture(t *testing.T, capture *queryCapture) *RDBMS {
	t.Helper()
	db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-sequence-checked")
	t.Cleanup(func() { _ = db.Close() })
	return &RDBMS{Adapter: db}
}

func TestFixSerialSequenceChecked(t *testing.T) {
	t.Run("resets sequence in one transaction", func(t *testing.T) {
		capture := &queryCapture{sequenceNextID: int64(25), sequenceNextIDSet: true}
		db := newPostgreSequenceFixture(t, capture)
		if err := db.FixSerialSequenceChecked("items"); err != nil {
			t.Fatalf("FixSerialSequenceChecked() error = %v, want nil", err)
		}
		if capture.commitCalls != 1 || capture.rollbackCalls != 0 {
			t.Fatalf("FixSerialSequenceChecked() committed %d times and rolled back %d times, want one commit", capture.commitCalls, capture.rollbackCalls)
		}
		if len(capture.queries) != 2 || capture.queries[0] != "SELECT COALESCE(MAX(id)+1,1) FROM items" || capture.queries[1] != "ALTER SEQUENCE items_id_seq RESTART WITH 25" {
			t.Fatalf("FixSerialSequenceChecked() statements = %#v, want sequence query and restart at 25", capture.queries)
		}
	})

	t.Run("query error rolls back", func(t *testing.T) {
		wantErr := errors.New("sequence query failed")
		capture := &queryCapture{sequenceQueryError: wantErr}
		db := newPostgreSequenceFixture(t, capture)
		err := db.FixSerialSequenceChecked("items")
		if !errors.Is(err, wantErr) {
			t.Fatalf("FixSerialSequenceChecked() error = %v, want %v", err, wantErr)
		}
		if capture.commitCalls != 0 || capture.rollbackCalls != 1 {
			t.Fatalf("query error committed %d times and rolled back %d times, want no commit and one rollback", capture.commitCalls, capture.rollbackCalls)
		}
	})

	t.Run("DDL error rolls back", func(t *testing.T) {
		wantErr := errors.New("sequence DDL failed")
		capture := &queryCapture{sequenceNextID: int64(25), sequenceNextIDSet: true, sequenceExecError: wantErr}
		db := newPostgreSequenceFixture(t, capture)
		err := db.FixSerialSequenceChecked("items")
		if !errors.Is(err, wantErr) {
			t.Fatalf("FixSerialSequenceChecked() error = %v, want %v", err, wantErr)
		}
		if capture.commitCalls != 0 || capture.rollbackCalls != 1 {
			t.Fatalf("DDL error committed %d times and rolled back %d times, want no commit and one rollback", capture.commitCalls, capture.rollbackCalls)
		}
	})

	t.Run("commit error is returned", func(t *testing.T) {
		wantErr := errors.New("sequence commit failed")
		capture := &queryCapture{sequenceNextID: int64(25), sequenceNextIDSet: true, commitError: wantErr}
		db := newPostgreSequenceFixture(t, capture)
		err := db.FixSerialSequenceChecked("items")
		if !errors.Is(err, wantErr) {
			t.Fatalf("FixSerialSequenceChecked() error = %v, want %v", err, wantErr)
		}
		if capture.commitCalls != 1 || capture.rollbackCalls != 0 {
			t.Fatalf("commit error committed %d times and rolled back %d times, want one commit attempt and no rollback", capture.commitCalls, capture.rollbackCalls)
		}
	})

	t.Run("nil connection", func(t *testing.T) {
		var db *RDBMS
		if err := db.FixSerialSequenceChecked("items"); err == nil {
			t.Fatal("FixSerialSequenceChecked(nil) returned nil error")
		}
	})

	t.Run("legacy wrapper", func(t *testing.T) {
		capture := &queryCapture{sequenceNextID: int64(25), sequenceNextIDSet: true}
		db := newPostgreSequenceFixture(t, capture)
		db.FixSerialSequence("items")
		if capture.commitCalls != 1 || capture.rollbackCalls != 0 {
			t.Fatalf("FixSerialSequence() committed %d times and rolled back %d times, want one commit", capture.commitCalls, capture.rollbackCalls)
		}
	})
}
