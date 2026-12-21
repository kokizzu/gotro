package Pg

import (
	"fmt"
	"strconv"
	"strings"

	"github.com/kokizzu/gotro/A"
	"github.com/kokizzu/gotro/M"
)

type cachedQueryScalarKind uint8

const (
	cachedQueryInt cachedQueryScalarKind = iota + 1
	cachedQueryFloat
	cachedQueryBool
	cachedQueryString
)

type cachedQueryScalar struct {
	kind     cachedQueryScalarKind
	found    bool
	integer  int64
	floating float64
	boolean  bool
	text     string
}

// queryCacheKey matches the bucket/key namespace used by Goose's Pg helpers.
func queryCacheKey(bucket, ramKey string) string {
	return fmt.Sprintf("gotro:pg-cache:%d:%s:v:%d:%s", len(bucket), bucket, len(ramKey), ramKey)
}

func queryCacheTTLKey(bucket, ramKey, resultKind string) string {
	return queryCacheKey(bucket, ramKey) + ":ttl:" + resultKind
}

func queryCacheScalarKey(bucket, ramKey string, kind cachedQueryScalarKind, customTTL bool) string {
	if !customTTL {
		return queryCacheKey(bucket, ramKey)
	}
	return queryCacheTTLKey(bucket, ramKey, cachedQueryScalarKindName(kind))
}

func cachedQueryScalarKindName(kind cachedQueryScalarKind) string {
	switch kind {
	case cachedQueryInt:
		return "int"
	case cachedQueryFloat:
		return "float"
	case cachedQueryBool:
		return "bool"
	case cachedQueryString:
		return "string"
	default:
		return "invalid"
	}
}

func getCachedQueryScalar(bucket, key string, kind cachedQueryScalarKind, ttl int64, customTTL bool) (cachedQueryScalar, bool) {
	if ttl <= 0 {
		return cachedQueryScalar{}, false
	}
	cacheKey := queryCacheScalarKey(bucket, key, kind, customTTL)
	RamExpired_ByBucket_ByKey(bucket, cacheKey)
	found, foundOK := CACHE.Get(cacheKey + ":found").(bool)
	if !foundOK {
		return cachedQueryScalar{}, false
	}
	switch kind {
	case cachedQueryInt:
		integer, ok := CACHE.Get(cacheKey).(int64)
		return cachedQueryScalar{kind: kind, found: found, integer: integer}, ok
	case cachedQueryFloat:
		floating, ok := CACHE.Get(cacheKey).(float64)
		return cachedQueryScalar{kind: kind, found: found, floating: floating}, ok
	case cachedQueryBool:
		boolean, ok := CACHE.Get(cacheKey).(bool)
		return cachedQueryScalar{kind: kind, found: found, boolean: boolean}, ok
	case cachedQueryString:
		text, ok := CACHE.Get(cacheKey).(string)
		return cachedQueryScalar{kind: kind, found: found, text: text}, ok
	default:
		return cachedQueryScalar{}, false
	}
}

func setCachedQueryScalar(bucket, key, query string, value cachedQueryScalar, ttl int64, customTTL bool) {
	if ttl <= 0 {
		return
	}
	cacheKey := queryCacheScalarKey(bucket, key, value.kind, customTTL)
	switch value.kind {
	case cachedQueryInt:
		RamSetInt(bucket, cacheKey, query, value.integer, ttl)
	case cachedQueryFloat:
		RamSetFloat(bucket, cacheKey, query, value.floating, ttl)
	case cachedQueryBool:
		RamSetBool(bucket, cacheKey, query, value.boolean, ttl)
	case cachedQueryString:
		RamSetStr(bucket, cacheKey, query, value.text, ttl)
	default:
		return
	}
	RamSetBool(bucket, cacheKey+":found", query, value.found, ttl)
}

func queryCacheCollectionKey(bucket, ramKey, resultKind string, customTTL bool) string {
	if customTTL {
		return queryCacheTTLKey(bucket, ramKey, resultKind)
	}
	return queryCacheKey(bucket, ramKey) + ":" + resultKind
}

func getCachedQueryCollection[T any](bucket, ramKey, resultKind string, ttl int64, customTTL bool) (T, bool, bool) {
	var zero T
	if ttl <= 0 {
		return zero, false, false
	}
	key := queryCacheCollectionKey(bucket, ramKey, resultKind, customTTL)
	RamExpired_ByBucket_ByKey(bucket, key)
	RamExpired_ByBucket_ByKey(bucket, key+":found")
	found, foundOK := CACHE.Get(key + ":found").(bool)
	value, valueOK := CACHE.Get(key).(T)
	if !foundOK || !valueOK {
		return zero, false, false
	}
	return value, found, true
}

func setCachedQueryCollection[T any](bucket, ramKey, query, resultKind string, value T, found bool, ttl int64, customTTL bool) {
	if ttl <= 0 {
		return
	}
	key := queryCacheCollectionKey(bucket, ramKey, resultKind, customTTL)
	RamSet_ByBucket_ByRamKey_ByQuery(bucket, key, query, value, ttl)
	RamSetBool(bucket, key+":found", query, found, ttl)
}

func queryCachedCollectionChecked[T any](
	bucket, ramKey, query, resultKind string,
	ttl int64,
	customTTL bool,
	load func() (T, bool, error),
) (T, bool, error) {
	if value, found, hit := getCachedQueryCollection[T](bucket, ramKey, resultKind, ttl, customTTL); hit {
		return value, found, nil
	}
	value, found, err := load()
	if err == nil {
		setCachedQueryCollection(bucket, ramKey, query, resultKind, value, found, ttl, customTTL)
	}
	return value, found, err
}

func queryCachedDynamicProjectionChecked[T any](
	bucket, ramKey, query, resultKind string,
	ttl int64,
	customTTL bool,
	load func() (T, bool, error),
) (T, bool, error) {
	if value, valid, hit := getCachedQueryCollection[T](bucket, ramKey, resultKind, ttl, customTTL); hit {
		return value, valid, nil
	}
	value, valid, err := load()
	if err == nil && valid {
		setCachedQueryCollection(bucket, ramKey, query, resultKind, value, true, ttl, customTTL)
	}
	return value, valid, err
}

// DeleteCachedQuery removes one bucket/key's cached query results, including
// custom-TTL variants. The legacy RamDel_ByQuery remains an all-bucket delete.
func DeleteCachedQuery(bucket, ramKey string) {
	base := queryCacheKey(bucket, ramKey)
	for _, rawKey := range CACHE.Keys() {
		key, ok := rawKey.(string)
		if ok && (key == base || strings.HasPrefix(key, base+":")) {
			deleteQueryCacheEntry(key)
		}
	}
}

func deleteQueryCacheEntry(key string) {
	CACHE.Delete(key)
	CACHE_BORN.Delete(key)
	CACHE_TTL.Delete(key)
}

func deleteCachedQueriesByRamKey(ramKey string) {
	deleteQueryCacheEntry(ramKey) // Preserve deletion of legacy unscoped entries.
	for _, rawKey := range CACHE.Keys() {
		key, ok := rawKey.(string)
		if !ok {
			continue
		}
		if queryCacheKeyMatchesRamKey(key, ramKey) {
			deleteQueryCacheEntry(key)
		}
	}
}

func queryCacheKeyMatchesRamKey(key, ramKey string) bool {
	const prefix = "gotro:pg-cache:"
	if !strings.HasPrefix(key, prefix) {
		return false
	}
	rest := key[len(prefix):]
	bucketLengthEnd := strings.IndexByte(rest, ':')
	if bucketLengthEnd < 0 {
		return false
	}
	bucketLength, err := strconv.Atoi(rest[:bucketLengthEnd])
	if err != nil || bucketLength < 0 {
		return false
	}
	bucketStart := bucketLengthEnd + 1
	if bucketStart > len(rest) || bucketLength > len(rest)-bucketStart {
		return false
	}
	bucketEnd := bucketStart + bucketLength
	if !strings.HasPrefix(rest[bucketEnd:], ":v:") {
		return false
	}
	rest = rest[bucketEnd+len(":v:"):]
	ramKeyLengthEnd := strings.IndexByte(rest, ':')
	if ramKeyLengthEnd < 0 {
		return false
	}
	ramKeyLength, err := strconv.Atoi(rest[:ramKeyLengthEnd])
	if err != nil || ramKeyLength != len(ramKey) {
		return false
	}
	ramKeyStart := ramKeyLengthEnd + 1
	if ramKeyStart > len(rest) || ramKeyLength > len(rest)-ramKeyStart {
		return false
	}
	ramKeyEnd := ramKeyStart + ramKeyLength
	if rest[ramKeyStart:ramKeyEnd] != ramKey {
		return false
	}
	return ramKeyEnd == len(rest) || rest[ramKeyEnd] == ':'
}

func (db *RDBMS) queryCachedScalarChecked(
	bucket, ramKey, query string,
	kind cachedQueryScalarKind,
	ttl int64,
	customTTL bool,
	load func() (cachedQueryScalar, error),
) (cachedQueryScalar, error) {
	if cached, ok := getCachedQueryScalar(bucket, ramKey, kind, ttl, customTTL); ok {
		return cached, nil
	}
	value, err := load()
	if err == nil {
		setCachedQueryScalar(bucket, ramKey, query, value, ttl, customTTL)
	}
	return value, err
}

func (db *RDBMS) queryCachedScalarLegacy(
	bucket, ramKey, query string,
	kind cachedQueryScalarKind,
	ttl int64,
	customTTL bool,
	load func() cachedQueryScalar,
) cachedQueryScalar {
	if cached, ok := getCachedQueryScalar(bucket, ramKey, kind, ttl, customTTL); ok && cached.found {
		return cached
	}
	value := load()
	setCachedQueryScalar(bucket, ramKey, query, value, ttl, customTTL)
	return value
}

// CQIntChecked returns the first-row value, row-found status, and query error.
// Its cache entry is scoped by bucket and key like Goose's Pg::CQInt.
func (db *RDBMS) CQIntChecked(bucket, ramKey, query string) (int64, bool, error) {
	value, err := db.queryCachedScalarChecked(bucket, ramKey, query, cachedQueryInt, TTL, false, func() (cachedQueryScalar, error) {
		integer, found, err := db.QIntChecked(query)
		return cachedQueryScalar{kind: cachedQueryInt, found: found, integer: integer}, err
	})
	return value.integer, value.found, err
}

// CQFloatChecked returns the first-row value, row-found status, and query error.
func (db *RDBMS) CQFloatChecked(bucket, ramKey, query string) (float64, bool, error) {
	value, err := db.queryCachedScalarChecked(bucket, ramKey, query, cachedQueryFloat, TTL, false, func() (cachedQueryScalar, error) {
		floating, found, err := db.QFloatChecked(query)
		return cachedQueryScalar{kind: cachedQueryFloat, found: found, floating: floating}, err
	})
	return value.floating, value.found, err
}

// CQBoolChecked returns the first-row value, row-found status, and query error.
func (db *RDBMS) CQBoolChecked(bucket, ramKey, query string) (bool, bool, error) {
	value, err := db.queryCachedScalarChecked(bucket, ramKey, query, cachedQueryBool, TTL, false, func() (cachedQueryScalar, error) {
		boolean, found, err := db.QBoolChecked(query)
		return cachedQueryScalar{kind: cachedQueryBool, found: found, boolean: boolean}, err
	})
	return value.boolean, value.found, err
}

// CQStrChecked returns the first-row value, row-found status, and query error.
func (db *RDBMS) CQStrChecked(bucket, ramKey, query string) (string, bool, error) {
	value, err := db.queryCachedScalarChecked(bucket, ramKey, query, cachedQueryString, TTL, false, func() (cachedQueryScalar, error) {
		text, found, err := db.QStrChecked(query)
		return cachedQueryScalar{kind: cachedQueryString, found: found, text: text}, err
	})
	return value.text, value.found, err
}

// CTQIntChecked is CQIntChecked with an explicit TTL. Nonpositive TTL bypasses
// both reads and writes, matching Goose's CTQInt behavior.
func (db *RDBMS) CTQIntChecked(ttl int64, bucket, ramKey, query string) (int64, bool, error) {
	value, err := db.queryCachedScalarChecked(bucket, ramKey, query, cachedQueryInt, ttl, true, func() (cachedQueryScalar, error) {
		integer, found, err := db.QIntChecked(query)
		return cachedQueryScalar{kind: cachedQueryInt, found: found, integer: integer}, err
	})
	return value.integer, value.found, err
}

// CTQFloatChecked is CQFloatChecked with an explicit TTL.
func (db *RDBMS) CTQFloatChecked(ttl int64, bucket, ramKey, query string) (float64, bool, error) {
	value, err := db.queryCachedScalarChecked(bucket, ramKey, query, cachedQueryFloat, ttl, true, func() (cachedQueryScalar, error) {
		floating, found, err := db.QFloatChecked(query)
		return cachedQueryScalar{kind: cachedQueryFloat, found: found, floating: floating}, err
	})
	return value.floating, value.found, err
}

// CTQBoolChecked is CQBoolChecked with an explicit TTL.
func (db *RDBMS) CTQBoolChecked(ttl int64, bucket, ramKey, query string) (bool, bool, error) {
	value, err := db.queryCachedScalarChecked(bucket, ramKey, query, cachedQueryBool, ttl, true, func() (cachedQueryScalar, error) {
		boolean, found, err := db.QBoolChecked(query)
		return cachedQueryScalar{kind: cachedQueryBool, found: found, boolean: boolean}, err
	})
	return value.boolean, value.found, err
}

// CTQStrChecked is CQStrChecked with an explicit TTL.
func (db *RDBMS) CTQStrChecked(ttl int64, bucket, ramKey, query string) (string, bool, error) {
	value, err := db.queryCachedScalarChecked(bucket, ramKey, query, cachedQueryString, ttl, true, func() (cachedQueryScalar, error) {
		text, found, err := db.QStrChecked(query)
		return cachedQueryScalar{kind: cachedQueryString, found: found, text: text}, err
	})
	return value.text, value.found, err
}

// CQIntArrChecked caches the checked integer-array result and its validity.
func (db *RDBMS) CQIntArrChecked(bucket, ramKey, query string) ([]int64, bool, error) {
	return queryCachedCollectionChecked(bucket, ramKey, query, "int-array", TTL, false, func() ([]int64, bool, error) {
		return db.QIntArrChecked(query)
	})
}

// CQStrArrChecked caches the checked string-array result and its validity.
func (db *RDBMS) CQStrArrChecked(bucket, ramKey, query string) ([]string, bool, error) {
	return queryCachedCollectionChecked(bucket, ramKey, query, "string-array", TTL, false, func() ([]string, bool, error) {
		return db.QStrArrChecked(query)
	})
}

// CQStrStrMapChecked caches the checked string-to-string map and its validity.
func (db *RDBMS) CQStrStrMapChecked(bucket, ramKey, query string) (map[string]string, bool, error) {
	value, found, err := queryCachedCollectionChecked(bucket, ramKey, query, "string-string-map", TTL, false, func() (M.SS, bool, error) {
		return db.QStrStrMapChecked(query)
	})
	return map[string]string(value), found, err
}

// CQIntStrMapChecked caches the checked integer-to-string map and its validity.
func (db *RDBMS) CQIntStrMapChecked(bucket, ramKey, query string) (map[int64]string, bool, error) {
	value, found, err := queryCachedCollectionChecked(bucket, ramKey, query, "int-string-map", TTL, false, func() (M.IS, bool, error) {
		return db.QIntStrMapChecked(query)
	})
	return map[int64]string(value), found, err
}

// CTQIntArrChecked is CQIntArrChecked with an explicit TTL. A nonpositive TTL bypasses cache reads and writes.
func (db *RDBMS) CTQIntArrChecked(ttl int64, bucket, ramKey, query string) ([]int64, bool, error) {
	return queryCachedCollectionChecked(bucket, ramKey, query, "int-array", ttl, true, func() ([]int64, bool, error) {
		return db.QIntArrChecked(query)
	})
}

// CTQStrArrChecked is CQStrArrChecked with an explicit TTL.
func (db *RDBMS) CTQStrArrChecked(ttl int64, bucket, ramKey, query string) ([]string, bool, error) {
	return queryCachedCollectionChecked(bucket, ramKey, query, "string-array", ttl, true, func() ([]string, bool, error) {
		return db.QStrArrChecked(query)
	})
}

// CTQStrStrMapChecked is CQStrStrMapChecked with an explicit TTL.
func (db *RDBMS) CTQStrStrMapChecked(ttl int64, bucket, ramKey, query string) (map[string]string, bool, error) {
	value, found, err := queryCachedCollectionChecked(bucket, ramKey, query, "string-string-map", ttl, true, func() (M.SS, bool, error) {
		return db.QStrStrMapChecked(query)
	})
	return map[string]string(value), found, err
}

// CTQIntStrMapChecked is CQIntStrMapChecked with an explicit TTL.
func (db *RDBMS) CTQIntStrMapChecked(ttl int64, bucket, ramKey, query string) (map[int64]string, bool, error) {
	value, found, err := queryCachedCollectionChecked(bucket, ramKey, query, "int-string-map", ttl, true, func() (M.IS, bool, error) {
		return db.QIntStrMapChecked(query)
	})
	return map[int64]string(value), found, err
}

// CQMapArrayChecked caches every row as a dynamic map, returning validity and query errors.
func (db *RDBMS) CQMapArrayChecked(bucket, ramKey, query string) (A.MSX, bool, error) {
	return queryCachedDynamicProjectionChecked(bucket, ramKey, query, "dynamic-row-array", TTL, false, func() (A.MSX, bool, error) {
		return db.QMapArrayChecked(query)
	})
}

// CQFirstMapChecked caches the first row as a dynamic map.
func (db *RDBMS) CQFirstMapChecked(bucket, ramKey, query string) (M.SX, bool, error) {
	return queryCachedDynamicProjectionChecked(bucket, ramKey, query, "dynamic-first-map", TTL, false, func() (M.SX, bool, error) {
		return db.QFirstMapChecked(query)
	})
}

// CQStrMapMapChecked caches dynamic row maps indexed by a selected column.
func (db *RDBMS) CQStrMapMapChecked(bucket, ramKey, keyColumn, query string) (M.SX, bool, error) {
	return queryCachedDynamicProjectionChecked(bucket, ramKey, query, "dynamic-string-map-map", TTL, false, func() (M.SX, bool, error) {
		return db.QStrMapMapChecked(keyColumn, query)
	})
}

// CTQMapArrayChecked is CQMapArrayChecked with an explicit TTL.
func (db *RDBMS) CTQMapArrayChecked(ttl int64, bucket, ramKey, query string) (A.MSX, bool, error) {
	return queryCachedDynamicProjectionChecked(bucket, ramKey, query, "custom-dynamic-row-array", ttl, true, func() (A.MSX, bool, error) {
		return db.QMapArrayChecked(query)
	})
}

// CTQFirstMapChecked is CQFirstMapChecked with an explicit TTL.
func (db *RDBMS) CTQFirstMapChecked(ttl int64, bucket, ramKey, query string) (M.SX, bool, error) {
	return queryCachedDynamicProjectionChecked(bucket, ramKey, query, "custom-dynamic-first-map", ttl, true, func() (M.SX, bool, error) {
		return db.QFirstMapChecked(query)
	})
}

// CTQStrMapMapChecked is CQStrMapMapChecked with an explicit TTL.
func (db *RDBMS) CTQStrMapMapChecked(ttl int64, bucket, ramKey, keyColumn, query string) (M.SX, bool, error) {
	return queryCachedDynamicProjectionChecked(bucket, ramKey, query, "custom-dynamic-string-map-map", ttl, true, func() (M.SX, bool, error) {
		return db.QStrMapMapChecked(keyColumn, query)
	})
}
