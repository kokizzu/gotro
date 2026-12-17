package Pg

import (
	"database/sql"
	"math"
	"strings"
	"testing"

	"github.com/jmoiron/sqlx"
	"github.com/kokizzu/gotro/T"
)

func newPostgreSessionWriteFixture(t *testing.T, key string) (PostgreSession, *queryCapture) {
	t.Helper()
	capture := &queryCapture{sessionWriteKey: key, sessionWriteResult: int64(23), sessionWriteSet: true}
	db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "postgres-session-typed-write")
	t.Cleanup(func() { _ = db.Close() })
	return PostgreSession{Pool: &RDBMS{Adapter: db}, Table: "session_records"}, capture
}

func TestPostgreSessionTypedWriteParity(t *testing.T) {
	for _, tc := range []struct {
		name  string
		json  string
		write func(PostgreSession, string) (int64, bool, error)
	}{
		{name: "string", json: `"text"`, write: func(s PostgreSession, key string) (int64, bool, error) { return s.SetStrChecked(key, "text") }},
		{name: "integer", json: `42`, write: func(s PostgreSession, key string) (int64, bool, error) { return s.SetIntChecked(key, 42) }},
		{name: "float", json: `1.25`, write: func(s PostgreSession, key string) (int64, bool, error) { return s.SetFloatChecked(key, 1.25) }},
		{name: "boolean", json: `true`, write: func(s PostgreSession, key string) (int64, bool, error) { return s.SetBoolChecked(key, true) }},
	} {
		t.Run("Set"+tc.name, func(t *testing.T) {
			key := "set-" + tc.name
			session, capture := newPostgreSessionWriteFixture(t, key)
			id, found, err := tc.write(session, key)
			if err != nil || !found || id != 23 {
				t.Fatalf("typed checked setter = (%d, %t, %v), want (23, true, nil)", id, found, err)
			}
			if len(capture.args) != 4 || capture.args[0].Value != key || capture.args[2].Value != tc.json || capture.args[3].Value != SESSION_DBACTOR_ID {
				t.Fatalf("typed checked setter args = %#v, want key, JSON %s, actor ID", capture.args, tc.json)
			}
			if strings.Contains(capture.query, key) || !strings.Contains(capture.query, "ON CONFLICT (unique_id)") {
				t.Fatalf("typed checked setter query is not a parameterized upsert: %q", capture.query)
			}
		})
	}

	for _, tc := range []struct {
		name  string
		json  string
		write func(PostgreSession, string, int64) (int64, bool, error)
	}{
		{name: "string", json: `"text"`, write: func(s PostgreSession, key string, sec int64) (int64, bool, error) {
			return s.FadeStrChecked(key, "text", sec)
		}},
		{name: "integer", json: `42`, write: func(s PostgreSession, key string, sec int64) (int64, bool, error) {
			return s.FadeIntChecked(key, 42, sec)
		}},
		{name: "float", json: `2.5`, write: func(s PostgreSession, key string, sec int64) (int64, bool, error) {
			return s.FadeFloatChecked(key, 2.5, sec)
		}},
		{name: "boolean", json: `false`, write: func(s PostgreSession, key string, sec int64) (int64, bool, error) {
			return s.FadeBoolChecked(key, false, sec)
		}},
	} {
		t.Run("Fade"+tc.name, func(t *testing.T) {
			key := "fade-" + tc.name
			session, capture := newPostgreSessionWriteFixture(t, key)
			before := T.Epoch()
			id, found, err := tc.write(session, key, 60)
			after := T.Epoch()
			if err != nil || !found || id != 23 {
				t.Fatalf("typed checked expiring setter = (%d, %t, %v), want (23, true, nil)", id, found, err)
			}
			if len(capture.args) != 6 || capture.args[0].Value != key || capture.args[2].Value != tc.json || capture.args[3].Value != SESSION_DBACTOR_ID || capture.args[4].Value != SESSION_EXPIRY_KEY {
				t.Fatalf("typed checked expiring setter args = %#v, want key, JSON %s, actor ID, expiry field, expiry", capture.args, tc.json)
			}
			expiresAt, ok := capture.args[5].Value.(int64)
			if !ok || expiresAt < before+60 || expiresAt > after+60 {
				t.Fatalf("typed checked expiring setter expiry = %#v, want current epoch + 60 seconds", capture.args[5].Value)
			}
		})
	}

	t.Run("non-finite floats are rejected before querying", func(t *testing.T) {
		session := PostgreSession{}
		if _, found, err := session.SetFloatChecked("non-finite", math.Inf(1)); err == nil || found {
			t.Fatalf("SetFloatChecked(+Inf) = (found=%t, err=%v), want encoding error", found, err)
		}
		if _, found, err := session.FadeFloatChecked("non-finite", math.NaN(), 60); err == nil || found {
			t.Fatalf("FadeFloatChecked(NaN) = (found=%t, err=%v), want encoding error", found, err)
		}
	})

	t.Run("legacy float and boolean wrappers", func(t *testing.T) {
		for _, tc := range []struct {
			name string
			run  func(PostgreSession, string)
		}{
			{name: "SetFloat", run: func(s PostgreSession, key string) { s.SetFloat(key, 1.25) }},
			{name: "SetBool", run: func(s PostgreSession, key string) { s.SetBool(key, true) }},
			{name: "FadeFloat", run: func(s PostgreSession, key string) { s.FadeFloat(key, 2.5, 60) }},
			{name: "FadeBool", run: func(s PostgreSession, key string) { s.FadeBool(key, false, 60) }},
		} {
			t.Run(tc.name, func(t *testing.T) {
				session, capture := newPostgreSessionWriteFixture(t, tc.name)
				tc.run(session, tc.name)
				if capture.queryCalls != 1 || !strings.Contains(capture.query, "ON CONFLICT (unique_id)") {
					t.Fatalf("%s made %d query calls with query %q, want one checked upsert", tc.name, capture.queryCalls, capture.query)
				}
			})
		}
	})
}
