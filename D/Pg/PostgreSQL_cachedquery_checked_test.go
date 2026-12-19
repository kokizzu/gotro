package Pg

import (
	"database/sql"
	"errors"
	"testing"

	"github.com/jmoiron/sqlx"
)

func TestPostgreSQLCachedScalarCheckedParity(t *testing.T) {
	capture := &queryCapture{
		scalarQuery:     "SELECT cached scalar",
		scalarResult:    int64(42),
		scalarResultSet: true,
	}
	sqlDB := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "cached-query-parity")
	t.Cleanup(func() { _ = sqlDB.Close() })
	db := &RDBMS{Adapter: sqlDB}

	const bucket = "parity-cache-test-20261219"
	const otherBucket = bucket + "-other"
	const unrelatedBucket = "embedded:v:13:legacy-shared"
	const key = "shared-scalar"
	for _, cacheKey := range []string{key, "legacy-shared", "missing-scalar", "retry-scalar", "float-scalar", "bool-scalar", "string-scalar", "eviction-scope"} {
		DeleteCachedQuery(bucket, cacheKey)
		DeleteCachedQuery(otherBucket, cacheKey)
	}
	DeleteCachedQuery(unrelatedBucket, "unrelated-ram-key")
	t.Cleanup(func() {
		for _, cacheKey := range []string{key, "legacy-shared", "missing-scalar", "retry-scalar", "float-scalar", "bool-scalar", "string-scalar", "eviction-scope"} {
			DeleteCachedQuery(bucket, cacheKey)
			DeleteCachedQuery(otherBucket, cacheKey)
		}
		DeleteCachedQuery(unrelatedBucket, "unrelated-ram-key")
	})

	value, found, err := db.CQIntChecked(bucket, key, capture.scalarQuery)
	if err != nil || !found || value != 42 {
		t.Fatalf("first CQIntChecked = (%d, %t, %v), want (42, true, nil)", value, found, err)
	}
	if capture.queryCalls != 1 {
		t.Fatalf("first query calls = %d, want 1", capture.queryCalls)
	}

	capture.scalarResult = int64(99)
	value, found, err = db.CQIntChecked(bucket, key, capture.scalarQuery)
	if err != nil || !found || value != 42 || capture.queryCalls != 1 {
		t.Fatalf("same-bucket cache hit = (%d, %t, %v), calls %d; want (42, true, nil), calls 1", value, found, err, capture.queryCalls)
	}

	value, found, err = db.CQIntChecked(otherBucket, key, capture.scalarQuery)
	if err != nil || !found || value != 99 || capture.queryCalls != 2 {
		t.Fatalf("different-bucket query = (%d, %t, %v), calls %d; want (99, true, nil), calls 2", value, found, err, capture.queryCalls)
	}

	capture.scalarQuery = "SELECT legacy cached scalar"
	capture.scalarResult = int64(5)
	legacy := db.CQInt(bucket, "legacy-shared", capture.scalarQuery)
	if legacy != 5 {
		t.Fatalf("first legacy CQInt = %d, want 5", legacy)
	}
	capture.scalarResult = int64(6)
	legacy = db.CQInt(bucket, "legacy-shared", capture.scalarQuery)
	if legacy != 5 || capture.queryCalls != 3 {
		t.Fatalf("legacy same-bucket hit = %d, calls %d; want 5, calls 3", legacy, capture.queryCalls)
	}
	legacy = db.CQInt(otherBucket, "legacy-shared", capture.scalarQuery)
	if legacy != 6 || capture.queryCalls != 4 {
		t.Fatalf("legacy different-bucket result = %d, calls %d; want 6, calls 4", legacy, capture.queryCalls)
	}
	DeleteCachedQuery(bucket, "legacy-shared")
	if CACHE.Get(queryCacheKey(bucket, "legacy-shared")) != nil {
		t.Fatal("DeleteCachedQuery left the selected bucket entry")
	}
	if CACHE.Get(queryCacheKey(bucket+"-other", "legacy-shared")) == nil {
		t.Fatal("DeleteCachedQuery removed another bucket's entry")
	}
	RamDel_ByQuery("legacy-shared", capture.scalarQuery)
	if CACHE.Get(queryCacheKey(bucket+"-other", "legacy-shared")) != nil {
		t.Fatal("RamDel_ByQuery left a bucket-scoped legacy entry")
	}
	capture.scalarQuery = "SELECT unrelated bucket entry"
	capture.scalarResult = int64(123)
	legacy = db.CQInt(unrelatedBucket, "unrelated-ram-key", capture.scalarQuery)
	if legacy != 123 {
		t.Fatalf("unrelated bucket setup = %d, want 123", legacy)
	}
	RamDel_ByQuery("legacy-shared", capture.scalarQuery)
	if CACHE.Get(queryCacheKey(unrelatedBucket, "unrelated-ram-key")) == nil {
		t.Fatal("RamDel_ByQuery matched text inside another bucket instead of its key")
	}

	capture.scalarQuery = "SELECT missing scalar"
	capture.scalarResultSet = false
	value, found, err = db.CQIntChecked(bucket, "missing-scalar", capture.scalarQuery)
	if err != nil || found || value != 0 {
		t.Fatalf("missing CQIntChecked = (%d, %t, %v), want (0, false, nil)", value, found, err)
	}
	capture.scalarResult = int64(77)
	capture.scalarResultSet = true
	value, found, err = db.CQIntChecked(bucket, "missing-scalar", capture.scalarQuery)
	if err != nil || found || value != 0 {
		t.Fatalf("cached missing CQIntChecked = (%d, %t, %v), want (0, false, nil)", value, found, err)
	}

	capture.scalarQuery = "SELECT retry scalar"
	capture.scalarQueryError = errors.New("temporary query failure")
	_, _, err = db.CQIntChecked(bucket, "retry-scalar", capture.scalarQuery)
	if err == nil {
		t.Fatal("CQIntChecked error case returned nil error")
	}
	capture.scalarQueryError = nil
	capture.scalarResult = int64(88)
	value, found, err = db.CQIntChecked(bucket, "retry-scalar", capture.scalarQuery)
	if err != nil || !found || value != 88 {
		t.Fatalf("CQIntChecked retry = (%d, %t, %v), want (88, true, nil)", value, found, err)
	}

	capture.scalarQuery = "SELECT cached float"
	capture.scalarResult = float64(2.5)
	floating, found, err := db.CQFloatChecked(bucket, "float-scalar", capture.scalarQuery)
	if err != nil || !found || floating != 2.5 {
		t.Fatalf("CQFloatChecked = (%g, %t, %v), want (2.5, true, nil)", floating, found, err)
	}
	capture.scalarQuery = "SELECT cached bool"
	capture.scalarResult = true
	boolean, found, err := db.CQBoolChecked(bucket, "bool-scalar", capture.scalarQuery)
	if err != nil || !found || !boolean {
		t.Fatalf("CQBoolChecked = (%t, %t, %v), want (true, true, nil)", boolean, found, err)
	}
	capture.scalarQuery = "SELECT cached string"
	capture.scalarResult = "hello"
	text, found, err := db.CQStrChecked(bucket, "string-scalar", capture.scalarQuery)
	if err != nil || !found || text != "hello" {
		t.Fatalf("CQStrChecked = (%q, %t, %v), want (hello, true, nil)", text, found, err)
	}

	capture.scalarQuery = "SELECT bucket eviction"
	capture.scalarResult = int64(10)
	value, found, err = db.CQIntChecked(bucket, "eviction-scope", capture.scalarQuery)
	if err != nil || !found || value != 10 {
		t.Fatalf("first bucket-scoped entry = (%d, %t, %v), want (10, true, nil)", value, found, err)
	}
	capture.scalarResult = int64(20)
	value, found, err = db.CQIntChecked(otherBucket, "eviction-scope", capture.scalarQuery)
	if err != nil || !found || value != 20 {
		t.Fatalf("second bucket-scoped entry = (%d, %t, %v), want (20, true, nil)", value, found, err)
	}
	RamGlobalEvict_ByBucket(bucket)
	capture.scalarResult = int64(30)
	value, found, err = db.CQIntChecked(bucket, "eviction-scope", capture.scalarQuery)
	if err != nil || !found || value != 30 {
		t.Fatalf("bucket invalidation result = (%d, %t, %v), want (30, true, nil)", value, found, err)
	}
	value, found, err = db.CQIntChecked(otherBucket, "eviction-scope", capture.scalarQuery)
	if err != nil || !found || value != 20 {
		t.Fatalf("other bucket after invalidation = (%d, %t, %v), want (20, true, nil)", value, found, err)
	}
}

func TestPostgreSQLCustomTTLScalarCheckedParity(t *testing.T) {
	capture := &queryCapture{
		scalarQuery:     "SELECT custom scalar",
		scalarResult:    int64(12),
		scalarResultSet: true,
	}
	sqlDB := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "custom-cached-query-parity")
	t.Cleanup(func() { _ = sqlDB.Close() })
	db := &RDBMS{Adapter: sqlDB}

	const bucket = "custom-parity-cache-test-20261219"
	const key = "custom-scalar"
	cacheKeys := []string{key, "custom-float", "custom-bool", "custom-string"}
	for _, cacheKey := range cacheKeys {
		DeleteCachedQuery(bucket, cacheKey)
	}
	t.Cleanup(func() {
		for _, cacheKey := range cacheKeys {
			DeleteCachedQuery(bucket, cacheKey)
		}
	})

	value, found, err := db.CTQIntChecked(120, bucket, key, capture.scalarQuery)
	if err != nil || !found || value != 12 {
		t.Fatalf("first CTQIntChecked = (%d, %t, %v), want (12, true, nil)", value, found, err)
	}
	capture.scalarResult = int64(24)
	value, found, err = db.CTQIntChecked(120, bucket, key, capture.scalarQuery)
	if err != nil || !found || value != 12 || capture.queryCalls != 1 {
		t.Fatalf("custom TTL hit = (%d, %t, %v), calls %d; want (12, true, nil), calls 1", value, found, err, capture.queryCalls)
	}

	value, found, err = db.CTQIntChecked(0, bucket, key, capture.scalarQuery)
	if err != nil || !found || value != 24 {
		t.Fatalf("zero-TTL CTQIntChecked = (%d, %t, %v), want uncached (24, true, nil)", value, found, err)
	}
	capture.scalarResult = int64(48)
	value, found, err = db.CTQIntChecked(0, bucket, key, capture.scalarQuery)
	if err != nil || !found || value != 48 {
		t.Fatalf("second zero-TTL CTQIntChecked = (%d, %t, %v), want uncached (48, true, nil)", value, found, err)
	}
	legacy := db.CTQInt(0, bucket, "legacy-zero-ttl", capture.scalarQuery)
	if legacy != 48 {
		t.Fatalf("legacy zero-TTL CTQInt = %d, want 48", legacy)
	}
	capture.scalarResult = int64(96)
	legacy = db.CTQInt(0, bucket, "legacy-zero-ttl", capture.scalarQuery)
	if legacy != 96 {
		t.Fatalf("second legacy zero-TTL CTQInt = %d, want 96", legacy)
	}

	capture.scalarQuery = "SELECT custom float"
	capture.scalarResult = float64(1.5)
	floating, found, err := db.CTQFloatChecked(120, bucket, "custom-float", capture.scalarQuery)
	if err != nil || !found || floating != 1.5 {
		t.Fatalf("CTQFloatChecked = (%g, %t, %v), want (1.5, true, nil)", floating, found, err)
	}
	capture.scalarResult = float64(2.5)
	floating, found, err = db.CTQFloatChecked(120, bucket, "custom-float", capture.scalarQuery)
	if err != nil || !found || floating != 1.5 {
		t.Fatalf("CTQFloatChecked hit = (%g, %t, %v), want (1.5, true, nil)", floating, found, err)
	}

	capture.scalarQuery = "SELECT custom bool"
	capture.scalarResult = true
	boolean, found, err := db.CTQBoolChecked(120, bucket, "custom-bool", capture.scalarQuery)
	if err != nil || !found || !boolean {
		t.Fatalf("CTQBoolChecked = (%t, %t, %v), want (true, true, nil)", boolean, found, err)
	}
	capture.scalarResult = false
	boolean, found, err = db.CTQBoolChecked(120, bucket, "custom-bool", capture.scalarQuery)
	if err != nil || !found || !boolean {
		t.Fatalf("CTQBoolChecked hit = (%t, %t, %v), want (true, true, nil)", boolean, found, err)
	}

	capture.scalarQuery = "SELECT custom string"
	capture.scalarResult = "cached"
	text, found, err := db.CTQStrChecked(120, bucket, "custom-string", capture.scalarQuery)
	if err != nil || !found || text != "cached" {
		t.Fatalf("CTQStrChecked = (%q, %t, %v), want (cached, true, nil)", text, found, err)
	}
	capture.scalarResult = "updated"
	text, found, err = db.CTQStrChecked(120, bucket, "custom-string", capture.scalarQuery)
	if err != nil || !found || text != "cached" {
		t.Fatalf("CTQStrChecked hit = (%q, %t, %v), want (cached, true, nil)", text, found, err)
	}
}

func TestPostgreSQLCachedCollectionCacheKeysParity(t *testing.T) {
	capture := &queryCapture{
		scalarQuery:     "SELECT integer collection",
		scalarResult:    int64(7),
		scalarResultSet: true,
	}
	sqlDB := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "cached-collection-parity")
	t.Cleanup(func() { _ = sqlDB.Close() })
	db := &RDBMS{Adapter: sqlDB}

	const bucket = "collection-parity-cache-test-20261219"
	const otherBucket = bucket + "-other"
	const key = "shared-collection"
	DeleteCachedQuery(bucket, key)
	DeleteCachedQuery(otherBucket, key)
	t.Cleanup(func() {
		DeleteCachedQuery(bucket, key)
		DeleteCachedQuery(otherBucket, key)
	})

	integers := db.CQIntArr(bucket, key, capture.scalarQuery)
	if len(integers) != 1 || integers[0] != 7 {
		t.Fatalf("CQIntArr = %v, want [7]", integers)
	}

	capture.scalarQuery = "SELECT string collection"
	capture.scalarResult = "alpha"
	strings := db.CQStrArr(bucket, key, capture.scalarQuery)
	if len(strings) != 1 || strings[0] != "alpha" {
		t.Fatalf("CQStrArr = %v, want [alpha]", strings)
	}

	capture.scalarQuery = "SELECT changed integer collection"
	capture.scalarResult = int64(70)
	integers = db.CQIntArr(bucket, key, "SELECT integer collection")
	if len(integers) != 1 || integers[0] != 7 || capture.queryCalls != 2 {
		t.Fatalf("CQIntArr typed cache hit = %v, calls %d; want [7], calls 2", integers, capture.queryCalls)
	}

	integers = db.CQIntArr(otherBucket, key, capture.scalarQuery)
	if len(integers) != 1 || integers[0] != 70 || capture.queryCalls != 3 {
		t.Fatalf("CQIntArr other-bucket result = %v, calls %d; want [70], calls 3", integers, capture.queryCalls)
	}
	DeleteCachedQuery(bucket, key)
	integers = db.CQIntArr(otherBucket, key, capture.scalarQuery)
	if len(integers) != 1 || integers[0] != 70 || capture.queryCalls != 3 {
		t.Fatalf("selected-bucket deletion disturbed other bucket: %v, calls %d", integers, capture.queryCalls)
	}

	capture.scalarQuery = "SELECT custom integer collection"
	capture.scalarResult = int64(9)
	integers = db.CTQIntArr(120, bucket, key, capture.scalarQuery)
	if len(integers) != 1 || integers[0] != 9 {
		t.Fatalf("first CTQIntArr = %v, want [9]", integers)
	}
	capture.scalarResult = int64(10)
	integers = db.CTQIntArr(120, bucket, key, capture.scalarQuery)
	if len(integers) != 1 || integers[0] != 9 || capture.queryCalls != 4 {
		t.Fatalf("custom-TTL collection hit = %v, calls %d; want [9], calls 4", integers, capture.queryCalls)
	}
	integers = db.CTQIntArr(0, bucket, key, capture.scalarQuery)
	if len(integers) != 1 || integers[0] != 10 {
		t.Fatalf("zero-TTL CTQIntArr = %v, want uncached [10]", integers)
	}
	capture.scalarResult = int64(11)
	integers = db.CTQIntArr(0, bucket, key, capture.scalarQuery)
	if len(integers) != 1 || integers[0] != 11 {
		t.Fatalf("second zero-TTL CTQIntArr = %v, want uncached [11]", integers)
	}
}
