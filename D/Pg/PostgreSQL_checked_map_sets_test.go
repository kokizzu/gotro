package Pg

import (
	"database/sql/driver"
	"errors"
	"testing"
)

func TestPostgreSQLCheckedCountAndSetMaps(t *testing.T) {
	t.Run("integer count map preserves zero keys and forwards params", func(t *testing.T) {
		state := &checkedArrayState{
			columns: []string{"value"},
			rows:    [][]driver.Value{{int64(1)}, {int64(1)}, {nil}, {[]byte("bad")}, {int64(2)}},
		}
		got, valid, err := newCheckedArrayDB(t, state).QIntCountMapChecked("SELECT value WHERE group_id=$1", int64(4))
		if err != nil || valid || got[1] != 2 || got[0] != 2 || got[2] != 1 || len(got) != 3 {
			t.Fatalf("QIntCountMapChecked() = (%v, %t, %v), want {1:2, 0:2, 2:1}, false, nil", got, valid, err)
		}
		if state.query != "SELECT value WHERE group_id=$1" || len(state.args) != 1 || state.args[0].Value != int64(4) {
			t.Fatalf("query/args = %q / %#v, want bound integer parameter", state.query, state.args)
		}
	})

	t.Run("string count map uses empty key for NULL", func(t *testing.T) {
		state := &checkedArrayState{
			columns: []string{"value"},
			rows:    [][]driver.Value{{"alpha"}, {[]byte("alpha")}, {nil}, {"beta"}},
		}
		got, valid, err := newCheckedArrayDB(t, state).QStrCountMapChecked("SELECT value WHERE group_name=$1", "finance")
		if err != nil || valid || got["alpha"] != 2 || got[""] != 1 || got["beta"] != 1 || len(got) != 3 {
			t.Fatalf("QStrCountMapChecked() = (%v, %t, %v), want alpha:2, empty:1, beta:1 and false validity", got, valid, err)
		}
		if state.query != "SELECT value WHERE group_name=$1" || len(state.args) != 1 || state.args[0].Value != "finance" {
			t.Fatalf("query/args = %q / %#v, want bound string parameter", state.query, state.args)
		}
	})

	t.Run("integer set reuses previous key on invalid values", func(t *testing.T) {
		state := &checkedArrayState{
			columns: []string{"value"},
			rows:    [][]driver.Value{{int64(7)}, {int64(8)}, {nil}, {[]byte("bad")}, {int64(9)}},
		}
		got, valid, err := newCheckedArrayDB(t, state).QIntBoolMapChecked("SELECT value")
		if err != nil || valid || len(got) != 3 || !got[7] || !got[8] || !got[9] {
			t.Fatalf("QIntBoolMapChecked() = (%v, %t, %v), want {7,8,9}, false, nil", got, valid, err)
		}
	})

	t.Run("string set reuses previous key after NULL", func(t *testing.T) {
		state := &checkedArrayState{
			columns: []string{"value"},
			rows:    [][]driver.Value{{"alpha"}, {[]byte("beta")}, {nil}, {"gamma"}},
		}
		got, valid, err := newCheckedArrayDB(t, state).QStrBoolMapChecked("SELECT value")
		if err != nil || valid || len(got) != 3 || !got["alpha"] || !got["beta"] || !got["gamma"] {
			t.Fatalf("QStrBoolMapChecked() = (%v, %t, %v), want {alpha,beta,gamma}, false, nil", got, valid, err)
		}
	})

	t.Run("string count and set maps preserve PostgreSQL boolean text", func(t *testing.T) {
		state := &checkedArrayState{columns: []string{"value"}, rows: [][]driver.Value{{true}, {false}}}
		db := newCheckedArrayDB(t, state)
		counts, countsValid, countsErr := db.QStrCountMapChecked("SELECT value")
		set, setValid, setErr := db.QStrBoolMapChecked("SELECT value")
		if countsErr != nil || !countsValid || counts["t"] != 1 || counts["f"] != 1 || len(counts) != 2 ||
			setErr != nil || !setValid || !set["t"] || !set["f"] || len(set) != 2 {
			t.Fatalf("boolean string maps = (%v, %t, %v), (%v, %t, %v), want keys t/f", counts, countsValid, countsErr, set, setValid, setErr)
		}
	})

	t.Run("wrong column count uses zero-value keys and invalidates maps", func(t *testing.T) {
		state := &checkedArrayState{
			columns: []string{"value", "ignored"},
			rows:    [][]driver.Value{{int64(1), "x"}, {int64(2), "y"}},
		}
		db := newCheckedArrayDB(t, state)
		intCounts, intCountsValid, intCountsErr := db.QIntCountMapChecked("SELECT value, ignored")
		strCounts, strCountsValid, strCountsErr := db.QStrCountMapChecked("SELECT value, ignored")
		intSet, intSetValid, intSetErr := db.QIntBoolMapChecked("SELECT value, ignored")
		strSet, strSetValid, strSetErr := db.QStrBoolMapChecked("SELECT value, ignored")
		if intCountsErr != nil || intCountsValid || intCounts[0] != 2 || len(intCounts) != 1 ||
			strCountsErr != nil || strCountsValid || strCounts[""] != 2 || len(strCounts) != 1 ||
			intSetErr != nil || intSetValid || len(intSet) != 1 || !intSet[0] ||
			strSetErr != nil || strSetValid || len(strSet) != 1 || !strSet[""] {
			t.Fatalf("wrong-width maps = (%v, %t, %v), (%v, %t, %v), (%v, %t, %v), (%v, %t, %v)", intCounts, intCountsValid, intCountsErr, strCounts, strCountsValid, strCountsErr, intSet, intSetValid, intSetErr, strSet, strSetValid, strSetErr)
		}
	})

	t.Run("empty result is valid and query errors are returned", func(t *testing.T) {
		empty := newCheckedArrayDB(t, &checkedArrayState{columns: []string{"value"}})
		intCounts, intCountsValid, intCountsErr := empty.QIntCountMapChecked("SELECT value WHERE FALSE")
		strSet, strSetValid, strSetErr := empty.QStrBoolMapChecked("SELECT value WHERE FALSE")
		if intCountsErr != nil || !intCountsValid || len(intCounts) != 0 || strSetErr != nil || !strSetValid || len(strSet) != 0 {
			t.Fatalf("empty maps = (%v, %t, %v) / (%v, %t, %v), want empty valid maps", intCounts, intCountsValid, intCountsErr, strSet, strSetValid, strSetErr)
		}

		wantErr := errors.New("query rejected")
		got, valid, err := newCheckedArrayDB(t, &checkedArrayState{queryErr: wantErr}).QStrCountMapChecked("SELECT value")
		if !errors.Is(err, wantErr) || valid || len(got) != 0 {
			t.Fatalf("QStrCountMapChecked() = (%v, %t, %v), want empty, false, query error", got, valid, err)
		}
	})

	t.Run("row errors preserve partial counts and invalidate map", func(t *testing.T) {
		wantErr := errors.New("row transport failed")
		state := &checkedArrayState{columns: []string{"value"}, rows: [][]driver.Value{{int64(3)}, {int64(4)}}, nextErr: wantErr}
		got, valid, err := newCheckedArrayDB(t, state).QIntCountMapChecked("SELECT value")
		if !errors.Is(err, wantErr) || valid || got[3] != 1 || got[4] != 1 || len(got) != 2 {
			t.Fatalf("QIntCountMapChecked() = (%v, %t, %v), want partial counts, false, row error", got, valid, err)
		}
	})

	t.Run("transaction checked set reader uses active transaction", func(t *testing.T) {
		state := &checkedArrayState{columns: []string{"value"}, rows: [][]driver.Value{{int64(11)}, {int64(12)}}}
		db := newCheckedArrayDB(t, state)
		tx, err := db.Adapter.Beginx()
		if err != nil {
			t.Fatal(err)
		}
		defer func() { _ = tx.Rollback() }()
		got, valid, err := (&Tx{Trans: tx}).QIntBoolMapChecked("SELECT value")
		if err != nil || !valid || len(got) != 2 || !got[11] || !got[12] {
			t.Fatalf("Tx.QIntBoolMapChecked() = (%v, %t, %v), want {11,12}, true, nil", got, valid, err)
		}
	})

	t.Run("nil receivers return errors", func(t *testing.T) {
		var db *RDBMS
		if got, valid, err := db.QIntCountMapChecked("SELECT 1"); err == nil || valid || len(got) != 0 {
			t.Fatalf("nil RDBMS QIntCountMapChecked() = (%v, %t, %v), want empty, false, error", got, valid, err)
		}
		var tx *Tx
		if got, valid, err := tx.QStrBoolMapChecked("SELECT 'one'"); err == nil || valid || len(got) != 0 {
			t.Fatalf("nil Tx QStrBoolMapChecked() = (%v, %t, %v), want empty, false, error", got, valid, err)
		}
	})
}
