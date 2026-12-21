package Pg

import (
	"database/sql/driver"
	"errors"
	"testing"
)

func TestPostgreSQLCachedDynamicProjectionCheckedParity(t *testing.T) {
	t.Run("CQMapArrayChecked caches rows and shares the legacy cache entry", func(t *testing.T) {
		db, state := newDynamicProjectionDB(t, `[{"id":1}]`)
		const bucket = "checked-dynamic-map-array-20261221"
		const key = "rows"
		const query = "SELECT rows"
		DeleteCachedQuery(bucket, key)
		t.Cleanup(func() { DeleteCachedQuery(bucket, key) })

		got, valid, err := db.CQMapArrayChecked(bucket, key, query)
		if err != nil || !valid {
			t.Fatalf("first CQMapArrayChecked = (%#v, %t, %v), want valid result", got, valid, err)
		}
		assertDynamicProjectionJSON(t, got, `[{"id":1}]`)
		state.queryErr = errors.New("cache hit unexpectedly queried PostgreSQL")
		state.rows = [][]driver.Value{{[]byte(`[{"id":2}]`)}}
		got, valid, err = db.CQMapArrayChecked(bucket, key, query)
		if err != nil || !valid {
			t.Fatalf("cached CQMapArrayChecked = (%#v, %t, %v), want valid cache hit", got, valid, err)
		}
		assertDynamicProjectionJSON(t, got, `[{"id":1}]`)
		legacy := db.CQMapArray(bucket, key, query)
		assertDynamicProjectionJSON(t, legacy, `[{"id":1}]`)
	})

	t.Run("CQFirstMapChecked caches first row", func(t *testing.T) {
		db, state := newDynamicProjectionDB(t, `{"id":1}`)
		const bucket = "checked-dynamic-first-map-20261221"
		const key = "row"
		DeleteCachedQuery(bucket, key)
		t.Cleanup(func() { DeleteCachedQuery(bucket, key) })

		got, valid, err := db.CQFirstMapChecked(bucket, key, "SELECT row")
		if err != nil || !valid {
			t.Fatalf("first CQFirstMapChecked = (%#v, %t, %v), want valid result", got, valid, err)
		}
		assertDynamicProjectionJSON(t, got, `{"id":1}`)
		state.queryErr = errors.New("cache hit unexpectedly queried PostgreSQL")
		state.rows = [][]driver.Value{{[]byte(`{"id":2}`)}}
		got, valid, err = db.CQFirstMapChecked(bucket, key, "SELECT row")
		if err != nil || !valid {
			t.Fatalf("cached CQFirstMapChecked = (%#v, %t, %v), want valid cache hit", got, valid, err)
		}
		assertDynamicProjectionJSON(t, got, `{"id":1}`)
	})

	t.Run("CQStrMapMapChecked caches indexed rows", func(t *testing.T) {
		db, state := newDynamicProjectionDB(t, `{"one":{"id":"one"}}`)
		const bucket = "checked-dynamic-indexed-map-20261221"
		const key = "rows"
		DeleteCachedQuery(bucket, key)
		t.Cleanup(func() { DeleteCachedQuery(bucket, key) })

		got, valid, err := db.CQStrMapMapChecked(bucket, key, "id", "SELECT rows")
		if err != nil || !valid {
			t.Fatalf("first CQStrMapMapChecked = (%#v, %t, %v), want valid result", got, valid, err)
		}
		assertDynamicProjectionJSON(t, got, `{"one":{"id":"one"}}`)
		state.queryErr = errors.New("cache hit unexpectedly queried PostgreSQL")
		state.rows = [][]driver.Value{{[]byte(`{"two":{"id":"two"}}`)}}
		got, valid, err = db.CQStrMapMapChecked(bucket, key, "id", "SELECT rows")
		if err != nil || !valid {
			t.Fatalf("cached CQStrMapMapChecked = (%#v, %t, %v), want valid cache hit", got, valid, err)
		}
		assertDynamicProjectionJSON(t, got, `{"one":{"id":"one"}}`)
	})

	t.Run("custom TTL wrappers cache each dynamic projection and bypass zero TTL", func(t *testing.T) {
		tests := []struct {
			name    string
			initial string
			changed string
			call    func(*RDBMS, string, string) (any, bool, error)
		}{
			{name: "map-array", initial: `[{"id":1}]`, changed: `[{"id":2}]`, call: func(db *RDBMS, bucket, key string) (any, bool, error) {
				return db.CTQMapArrayChecked(120, bucket, key, "SELECT rows")
			}},
			{name: "first-map", initial: `{"id":1}`, changed: `{"id":2}`, call: func(db *RDBMS, bucket, key string) (any, bool, error) {
				return db.CTQFirstMapChecked(120, bucket, key, "SELECT row")
			}},
			{name: "indexed-map", initial: `{"one":{"id":"one"}}`, changed: `{"two":{"id":"two"}}`, call: func(db *RDBMS, bucket, key string) (any, bool, error) {
				return db.CTQStrMapMapChecked(120, bucket, key, "id", "SELECT rows")
			}},
		}
		for _, test := range tests {
			t.Run(test.name, func(t *testing.T) {
				db, state := newDynamicProjectionDB(t, test.initial)
				bucket := "checked-dynamic-custom-ttl-" + test.name + "-20261221"
				const key = "rows"
				DeleteCachedQuery(bucket, key)
				t.Cleanup(func() { DeleteCachedQuery(bucket, key) })

				got, valid, err := test.call(db, bucket, key)
				if err != nil || !valid {
					t.Fatalf("first custom-TTL query = (%#v, %t, %v), want valid result", got, valid, err)
				}
				assertDynamicProjectionJSON(t, got, test.initial)
				state.queryErr = errors.New("custom-TTL cache hit unexpectedly queried PostgreSQL")
				state.rows = [][]driver.Value{{[]byte(test.changed)}}
				got, valid, err = test.call(db, bucket, key)
				if err != nil || !valid {
					t.Fatalf("cached custom-TTL query = (%#v, %t, %v), want valid cache hit", got, valid, err)
				}
				assertDynamicProjectionJSON(t, got, test.initial)
			})
		}

		db, state := newDynamicProjectionDB(t, `[{"id":1}]`)
		state.rows = [][]driver.Value{{[]byte(`[{"id":2}]`)}}
		got, valid, err := db.CTQMapArrayChecked(0, "checked-dynamic-zero-ttl-20261221", "rows", "SELECT rows")
		if err != nil || !valid {
			t.Fatalf("zero-TTL CTQMapArrayChecked = (%#v, %t, %v), want uncached valid result", got, valid, err)
		}
		assertDynamicProjectionJSON(t, got, `[{"id":2}]`)
	})

	t.Run("invalid dynamic projections and query errors are not cached", func(t *testing.T) {
		db, state := newDynamicProjectionDB(t, `not-json`)
		const bucket = "checked-dynamic-invalid-20261221"
		const key = "rows"
		DeleteCachedQuery(bucket, key)
		t.Cleanup(func() { DeleteCachedQuery(bucket, key) })

		got, valid, err := db.CQMapArrayChecked(bucket, key, "SELECT rows")
		if err != nil || valid || got != nil {
			t.Fatalf("invalid CQMapArrayChecked = (%#v, %t, %v), want (nil, false, nil)", got, valid, err)
		}
		state.rows = [][]driver.Value{{[]byte(`[{"id":3}]`)}}
		got, valid, err = db.CQMapArrayChecked(bucket, key, "SELECT rows")
		if err != nil || !valid {
			t.Fatalf("CQMapArrayChecked after invalid JSON = (%#v, %t, %v), want valid result", got, valid, err)
		}
		assertDynamicProjectionJSON(t, got, `[{"id":3}]`)

		const errorKey = "query-error"
		DeleteCachedQuery(bucket, errorKey)
		t.Cleanup(func() { DeleteCachedQuery(bucket, errorKey) })
		state.queryErr = errors.New("temporary query failure")
		if _, _, err := db.CQMapArrayChecked(bucket, errorKey, "SELECT rows"); err == nil {
			t.Fatal("CQMapArrayChecked query error returned nil")
		}
		state.queryErr = nil
		state.rows = [][]driver.Value{{[]byte(`[{"id":4}]`)}}
		got, valid, err = db.CQMapArrayChecked(bucket, errorKey, "SELECT rows")
		if err != nil || !valid {
			t.Fatalf("CQMapArrayChecked query-error retry = (%#v, %t, %v), want valid result", got, valid, err)
		}
		assertDynamicProjectionJSON(t, got, `[{"id":4}]`)
	})
}
