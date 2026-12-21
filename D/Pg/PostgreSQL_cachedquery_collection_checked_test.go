package Pg

import (
	"database/sql/driver"
	"errors"
	"reflect"
	"testing"
)

func TestPostgreSQLCachedTypedCollectionsCheckedParity(t *testing.T) {
	t.Run("integer arrays cache value and validity", func(t *testing.T) {
		state := &checkedArrayState{columns: []string{"value"}, rows: [][]driver.Value{{int64(1)}, {int64(2)}}}
		db := newCheckedArrayDB(t, state)
		const bucket = "typed-checked-int-array-20261221"
		const key = "rows"
		DeleteCachedQuery(bucket, key)
		t.Cleanup(func() { DeleteCachedQuery(bucket, key) })

		got, valid, err := db.CQIntArrChecked(bucket, key, "SELECT values")
		if err != nil || !valid || !reflect.DeepEqual(got, []int64{1, 2}) {
			t.Fatalf("first CQIntArrChecked = (%v, %t, %v), want ([1 2], true, nil)", got, valid, err)
		}
		state.rows = [][]driver.Value{{int64(99)}}
		got, valid, err = db.CQIntArrChecked(bucket, key, "SELECT values")
		if err != nil || !valid || !reflect.DeepEqual(got, []int64{1, 2}) {
			t.Fatalf("cached CQIntArrChecked = (%v, %t, %v), want ([1 2], true, nil)", got, valid, err)
		}
	})

	t.Run("string arrays cache", func(t *testing.T) {
		state := &checkedArrayState{columns: []string{"value"}, rows: [][]driver.Value{{"alpha"}, {"beta"}}}
		db := newCheckedArrayDB(t, state)
		const bucket = "typed-checked-string-array-20261221"
		const key = "rows"
		DeleteCachedQuery(bucket, key)
		t.Cleanup(func() { DeleteCachedQuery(bucket, key) })

		got, valid, err := db.CQStrArrChecked(bucket, key, "SELECT values")
		if err != nil || !valid || !reflect.DeepEqual(got, []string{"alpha", "beta"}) {
			t.Fatalf("first CQStrArrChecked = (%q, %t, %v), want ([alpha beta], true, nil)", got, valid, err)
		}
		state.rows = [][]driver.Value{{"changed"}}
		got, valid, err = db.CQStrArrChecked(bucket, key, "SELECT values")
		if err != nil || !valid || !reflect.DeepEqual(got, []string{"alpha", "beta"}) {
			t.Fatalf("cached CQStrArrChecked = (%q, %t, %v), want ([alpha beta], true, nil)", got, valid, err)
		}
	})

	t.Run("string maps cache", func(t *testing.T) {
		state := &checkedArrayState{columns: []string{"key", "value"}, rows: [][]driver.Value{{"alpha", "one"}, {"beta", "two"}}}
		db := newCheckedArrayDB(t, state)
		const bucket = "typed-checked-string-map-20261221"
		const key = "rows"
		DeleteCachedQuery(bucket, key)
		t.Cleanup(func() { DeleteCachedQuery(bucket, key) })

		got, valid, err := db.CQStrStrMapChecked(bucket, key, "SELECT key, value")
		want := map[string]string{"alpha": "one", "beta": "two"}
		if err != nil || !valid || !reflect.DeepEqual(got, want) {
			t.Fatalf("first CQStrStrMapChecked = (%v, %t, %v), want (%v, true, nil)", got, valid, err, want)
		}
		state.rows = [][]driver.Value{{"changed", "value"}}
		got, valid, err = db.CQStrStrMapChecked(bucket, key, "SELECT key, value")
		if err != nil || !valid || !reflect.DeepEqual(got, want) {
			t.Fatalf("cached CQStrStrMapChecked = (%v, %t, %v), want (%v, true, nil)", got, valid, err, want)
		}
	})

	t.Run("integer maps cache", func(t *testing.T) {
		state := &checkedArrayState{columns: []string{"key", "value"}, rows: [][]driver.Value{{int64(5), "five"}, {int64(8), "eight"}}}
		db := newCheckedArrayDB(t, state)
		const bucket = "typed-checked-int-map-20261221"
		const key = "rows"
		DeleteCachedQuery(bucket, key)
		t.Cleanup(func() { DeleteCachedQuery(bucket, key) })

		got, valid, err := db.CQIntStrMapChecked(bucket, key, "SELECT key, value")
		want := map[int64]string{5: "five", 8: "eight"}
		if err != nil || !valid || !reflect.DeepEqual(got, want) {
			t.Fatalf("first CQIntStrMapChecked = (%v, %t, %v), want (%v, true, nil)", got, valid, err, want)
		}
		state.rows = [][]driver.Value{{int64(9), "nine"}}
		got, valid, err = db.CQIntStrMapChecked(bucket, key, "SELECT key, value")
		if err != nil || !valid || !reflect.DeepEqual(got, want) {
			t.Fatalf("cached CQIntStrMapChecked = (%v, %t, %v), want (%v, true, nil)", got, valid, err, want)
		}
	})

	t.Run("invalid collection validity is cached", func(t *testing.T) {
		state := &checkedArrayState{columns: []string{"value"}, rows: [][]driver.Value{{nil}}}
		db := newCheckedArrayDB(t, state)
		const bucket = "typed-checked-invalid-array-20261221"
		const key = "rows"
		DeleteCachedQuery(bucket, key)
		t.Cleanup(func() { DeleteCachedQuery(bucket, key) })

		got, valid, err := db.CQIntArrChecked(bucket, key, "SELECT values")
		if err != nil || valid || !reflect.DeepEqual(got, []int64{0}) {
			t.Fatalf("first invalid CQIntArrChecked = (%v, %t, %v), want ([0], false, nil)", got, valid, err)
		}
		state.rows = [][]driver.Value{{int64(9)}}
		got, valid, err = db.CQIntArrChecked(bucket, key, "SELECT values")
		if err != nil || valid || !reflect.DeepEqual(got, []int64{0}) {
			t.Fatalf("cached invalid CQIntArrChecked = (%v, %t, %v), want ([0], false, nil)", got, valid, err)
		}
	})

	t.Run("custom ttl caches all collections and nonpositive ttl bypasses cache", func(t *testing.T) {
		state := &checkedArrayState{columns: []string{"value"}, rows: [][]driver.Value{{int64(7)}}}
		db := newCheckedArrayDB(t, state)
		const bucket = "typed-checked-custom-ttl-20261221"
		for _, key := range []string{"ints", "strings", "string-map", "int-map"} {
			DeleteCachedQuery(bucket, key)
		}
		t.Cleanup(func() {
			for _, key := range []string{"ints", "strings", "string-map", "int-map"} {
				DeleteCachedQuery(bucket, key)
			}
		})

		got, valid, err := db.CTQIntArrChecked(120, bucket, "ints", "SELECT values")
		if err != nil || !valid || !reflect.DeepEqual(got, []int64{7}) {
			t.Fatalf("first CTQIntArrChecked = (%v, %t, %v), want ([7], true, nil)", got, valid, err)
		}
		state.rows = [][]driver.Value{{int64(8)}}
		got, valid, err = db.CTQIntArrChecked(120, bucket, "ints", "SELECT values")
		if err != nil || !valid || !reflect.DeepEqual(got, []int64{7}) {
			t.Fatalf("cached CTQIntArrChecked = (%v, %t, %v), want ([7], true, nil)", got, valid, err)
		}
		got, valid, err = db.CTQIntArrChecked(0, bucket, "ints", "SELECT values")
		if err != nil || !valid || !reflect.DeepEqual(got, []int64{8}) {
			t.Fatalf("zero-TTL CTQIntArrChecked = (%v, %t, %v), want uncached ([8], true, nil)", got, valid, err)
		}

		state.columns = []string{"value"}
		state.rows = [][]driver.Value{{"alpha"}}
		stringArray, stringArrayValid, stringArrayErr := db.CTQStrArrChecked(120, bucket, "strings", "SELECT values")
		if stringArrayErr != nil || !stringArrayValid || !reflect.DeepEqual(stringArray, []string{"alpha"}) {
			t.Fatalf("CTQStrArrChecked = (%q, %t, %v), want ([alpha], true, nil)", stringArray, stringArrayValid, stringArrayErr)
		}
		state.rows = [][]driver.Value{{"changed"}}
		stringArray, stringArrayValid, stringArrayErr = db.CTQStrArrChecked(120, bucket, "strings", "SELECT values")
		if stringArrayErr != nil || !stringArrayValid || !reflect.DeepEqual(stringArray, []string{"alpha"}) {
			t.Fatalf("cached CTQStrArrChecked = (%q, %t, %v), want ([alpha], true, nil)", stringArray, stringArrayValid, stringArrayErr)
		}

		state.columns = []string{"key", "value"}
		state.rows = [][]driver.Value{{"alpha", "one"}}
		stringMap, stringMapValid, stringMapErr := db.CTQStrStrMapChecked(120, bucket, "string-map", "SELECT key, value")
		if stringMapErr != nil || !stringMapValid || !reflect.DeepEqual(stringMap, map[string]string{"alpha": "one"}) {
			t.Fatalf("CTQStrStrMapChecked = (%v, %t, %v), want map[alpha:one], true, nil", stringMap, stringMapValid, stringMapErr)
		}
		state.rows = [][]driver.Value{{"changed", "value"}}
		stringMap, stringMapValid, stringMapErr = db.CTQStrStrMapChecked(120, bucket, "string-map", "SELECT key, value")
		if stringMapErr != nil || !stringMapValid || !reflect.DeepEqual(stringMap, map[string]string{"alpha": "one"}) {
			t.Fatalf("cached CTQStrStrMapChecked = (%v, %t, %v), want map[alpha:one], true, nil", stringMap, stringMapValid, stringMapErr)
		}

		state.rows = [][]driver.Value{{int64(5), "five"}}
		intMap, intMapValid, intMapErr := db.CTQIntStrMapChecked(120, bucket, "int-map", "SELECT key, value")
		if intMapErr != nil || !intMapValid || !reflect.DeepEqual(intMap, map[int64]string{5: "five"}) {
			t.Fatalf("CTQIntStrMapChecked = (%v, %t, %v), want map[5:five], true, nil", intMap, intMapValid, intMapErr)
		}
		state.rows = [][]driver.Value{{int64(8), "eight"}}
		intMap, intMapValid, intMapErr = db.CTQIntStrMapChecked(120, bucket, "int-map", "SELECT key, value")
		if intMapErr != nil || !intMapValid || !reflect.DeepEqual(intMap, map[int64]string{5: "five"}) {
			t.Fatalf("cached CTQIntStrMapChecked = (%v, %t, %v), want map[5:five], true, nil", intMap, intMapValid, intMapErr)
		}
	})

	t.Run("query errors are not cached", func(t *testing.T) {
		state := &checkedArrayState{columns: []string{"value"}, queryErr: errors.New("temporary query failure")}
		db := newCheckedArrayDB(t, state)
		const bucket = "typed-checked-query-error-20261221"
		const key = "rows"
		DeleteCachedQuery(bucket, key)
		t.Cleanup(func() { DeleteCachedQuery(bucket, key) })

		if _, _, err := db.CQIntArrChecked(bucket, key, "SELECT values"); err == nil {
			t.Fatal("CQIntArrChecked error case returned nil")
		}
		state.queryErr = nil
		state.rows = [][]driver.Value{{int64(17)}}
		got, valid, err := db.CQIntArrChecked(bucket, key, "SELECT values")
		if err != nil || !valid || !reflect.DeepEqual(got, []int64{17}) {
			t.Fatalf("CQIntArrChecked retry = (%v, %t, %v), want ([17], true, nil)", got, valid, err)
		}
	})
}
