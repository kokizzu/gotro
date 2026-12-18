package Pg

import (
	"database/sql/driver"
	"testing"

	"github.com/kokizzu/gotro/M"
)

type legacyStringReader interface {
	QStr(string, ...any) string
	QStrArr(string, ...any) []string
	QIntStr(string, ...any) (int64, string)
	QStrInt(string, ...any) (string, int64)
	QStrStr(string, ...any) (string, string)
	QIntStrMap(string, ...any) M.IS
	QStrIntMap(string, ...any) M.SI
	QStrStrMap(string, ...any) M.SS
	QStrCountMap(string, ...any) M.SI
	QStrBoolMap(string, ...any) M.SB
}

func TestPostgreSQLLegacyStringReadersUsePostgreSQLBooleanText(t *testing.T) {
	verify := func(t *testing.T, reader legacyStringReader, state *checkedArrayState) {
		t.Helper()

		state.columns = []string{"value"}
		state.rows = [][]driver.Value{{true}}
		if got := reader.QStr("SELECT value"); got != "t" {
			t.Fatalf("QStr(bool) = %q, want t", got)
		}

		state.rows = [][]driver.Value{{true}, {false}}
		if got := reader.QStrArr("SELECT value"); len(got) != 2 || got[0] != "t" || got[1] != "f" {
			t.Fatalf("QStrArr(booleans) = %q, want [t f]", got)
		}

		state.columns = []string{"integer", "text"}
		state.rows = [][]driver.Value{{int64(7), true}}
		if integer, text := reader.QIntStr("SELECT integer, text"); integer != 7 || text != "t" {
			t.Fatalf("QIntStr(boolean) = (%d, %q), want (7, t)", integer, text)
		}

		state.columns = []string{"text", "integer"}
		state.rows = [][]driver.Value{{true, int64(8)}}
		if text, integer := reader.QStrInt("SELECT text, integer"); text != "t" || integer != 8 {
			t.Fatalf("QStrInt(boolean) = (%q, %d), want (t, 8)", text, integer)
		}

		state.columns = []string{"first", "second"}
		state.rows = [][]driver.Value{{true, false}}
		if first, second := reader.QStrStr("SELECT first, second"); first != "t" || second != "f" {
			t.Fatalf("QStrStr(booleans) = (%q, %q), want (t, f)", first, second)
		}

		state.columns = []string{"integer", "text"}
		state.rows = [][]driver.Value{{int64(7), nil}}
		if integer, text := reader.QIntStr("SELECT integer, text"); integer != 0 || text != "" {
			t.Fatalf("QIntStr(NULL text) = (%d, %q), want Goose zero values", integer, text)
		}

		state.columns = []string{"text", "integer"}
		state.rows = [][]driver.Value{{"name", []byte("invalid")}}
		if text, integer := reader.QStrInt("SELECT text, integer"); text != "" || integer != 0 {
			t.Fatalf("QStrInt(invalid integer) = (%q, %d), want Goose zero values", text, integer)
		}

		state.columns = []string{"first", "second"}
		state.rows = [][]driver.Value{{"name", nil}}
		if first, second := reader.QStrStr("SELECT first, second"); first != "" || second != "" {
			t.Fatalf("QStrStr(NULL second) = (%q, %q), want Goose zero values", first, second)
		}

		state.columns = []string{"integer", "text"}
		state.rows = [][]driver.Value{{int64(7), true}}
		if got := reader.QIntStrMap("SELECT integer, text"); got[7] != "t" || len(got) != 1 {
			t.Fatalf("QIntStrMap(boolean) = %v, want map[7:t]", got)
		}

		state.columns = []string{"text", "integer"}
		state.rows = [][]driver.Value{{true, int64(8)}}
		if got := reader.QStrIntMap("SELECT text, integer"); got["t"] != 8 || len(got) != 1 {
			t.Fatalf("QStrIntMap(boolean) = %v, want map[t:8]", got)
		}

		state.columns = []string{"key", "value"}
		state.rows = [][]driver.Value{{true, false}}
		if got := reader.QStrStrMap("SELECT key, value"); got["t"] != "f" || len(got) != 1 {
			t.Fatalf("QStrStrMap(booleans) = %v, want map[t:f]", got)
		}

		state.columns = []string{"value"}
		state.rows = [][]driver.Value{{true}, {false}}
		if got := reader.QStrCountMap("SELECT value"); got["t"] != 1 || got["f"] != 1 || len(got) != 2 {
			t.Fatalf("QStrCountMap(booleans) = %v, want map[t:1 f:1]", got)
		}
		if got := reader.QStrBoolMap("SELECT value"); !got["t"] || !got["f"] || len(got) != 2 {
			t.Fatalf("QStrBoolMap(booleans) = %v, want set {t,f}", got)
		}
	}

	t.Run("RDBMS", func(t *testing.T) {
		state := &checkedArrayState{}
		db := newCheckedArrayDB(t, state)
		verify(t, db, state)
	})

	t.Run("transaction", func(t *testing.T) {
		state := &checkedArrayState{}
		db := newCheckedArrayDB(t, state)
		rawTx, err := db.Adapter.Beginx()
		if err != nil {
			t.Fatal(err)
		}
		defer func() { _ = rawTx.Rollback() }()
		verify(t, &Tx{Trans: rawTx}, state)
	})
}
