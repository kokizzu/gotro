package Pg

import (
	"fmt"
	"time"

	"github.com/OneOfOne/cmap"
	"github.com/kokizzu/gotro/W"

	"github.com/kokizzu/gotro/A"
	"github.com/kokizzu/gotro/L"
	"github.com/kokizzu/gotro/M"
	"github.com/kokizzu/gotro/T"
)

// Query caches are scoped by bucket and ram_key; SQL text is not part of the key.
// A bucket groups cached results for invalidation, and ram_key identifies one query within it.

var CACHE_INV *cmap.CMap  // table invalidate date
var CACHE_TTL *cmap.CMap  // cache invalidate time
var CACHE_BORN *cmap.CMap // cache born time
var CACHE *cmap.CMap      // cache real storage

const TTL = 3

func init() {
	CACHE_INV = cmap.New()
	CACHE_BORN = cmap.New()
	CACHE_TTL = cmap.New()
	CACHE = cmap.New()
}

func RamDel_ByQuery(ram_key, query string) {
	deleteCachedQueriesByRamKey(ram_key)
}

func RamGlobalEvict_ByAjax_ByBucket(ajax W.Ajax, bucket string) {
	if !ajax.HasError() {
		CACHE_INV.Set(bucket, T.UnixNano())
		if DEBUG {
			L.Print(`RamGlobalEvict_ByAjax_ByBucket: ` + bucket)
		}
	}
}

func RamGlobalEvict_ByBucket(bucket string) {
	CACHE_INV.Set(bucket, T.UnixNano())
	if DEBUG {
		L.Print(`RamGlobalEvict_ByBucket: ` + bucket)
	}
}

func RamExpired_ByBucket_ByKey(bucket, ram_key string) bool {
	global := CACHE_INV.Get(bucket)
	if global != nil {
		born := CACHE_BORN.Get(ram_key)
		if born != nil {
			// when new data exists, invalidate all cache
			if born.(int64) <= global.(int64) {
				CACHE.Delete(ram_key)
				if DEBUG {
					L.Print(`RamExpired_ByBucket_ByKey: ` + bucket + ` ` + ram_key)
				}
				return true
			}
		}
	}
	local := CACHE_TTL.Get(ram_key)
	if local != nil {
		now := T.UnixNano()
		if local.(int64) <= now {
			CACHE.Delete(ram_key)
			if DEBUG {
				L.Print(`RamExpired_ByBucket_ByKey: ` + bucket + ` ` + ram_key)
			}
			return true
		}
	}
	return false
}

func RamSet_ByBucket_ByRamKey_ByQuery(bucket, ram_key, query string, val any, sec int64) {
	if DEBUG {
		L.Print(`RamSet_ByBucket_ByRamKey_ByQuery: ` + bucket + ` ` + ram_key + fmt.Sprintf("\n%# v", val))
	}
	CACHE_BORN.Set(ram_key, T.UnixNano())
	CACHE.Set(ram_key, val)
	dur := time.Second * time.Duration(sec)
	CACHE_TTL.Set(ram_key, T.UnixNanoAfter(dur))
	go (func() {
		time.Sleep(dur)
		RamExpired_ByBucket_ByKey(bucket, ram_key)
	})()
}

// returns false when cache expired
func RamGet_ByRamKey_ByQuery(ram_key, query string) any {
	res := CACHE.Get(ram_key)
	if res == nil {
		if DEBUG {
			L.Print(`RamGet_ByRamKey_ByQuery: (miss) ` + ram_key)
		}
	}
	return res
}

// M.SX
// only set when not yet being set, preventing double write and double delete
func RamSetMSX(bucket, ram_key, query string, val M.SX, sec int64) M.SX {
	RamSet_ByBucket_ByRamKey_ByQuery(bucket, ram_key, query, val, sec)
	return val
}

func RamGetMSX(ram_key, query string) (M.SX, bool) {
	val := RamGet_ByRamKey_ByQuery(ram_key, query)
	if val == nil {
		return M.SX{}, false
	}
	v, ok := val.(M.SX)
	return v, ok
}

// A.MSX
// only set when not yet being set, preventing double write and double delete
func RamSetAMSX(bucket, key, query string, val A.MSX, sec int64) A.MSX {
	RamSet_ByBucket_ByRamKey_ByQuery(bucket, key, query, val, sec)
	return val
}

func RamGetAMSX(ram_key, query string) (A.MSX, bool) {
	val := RamGet_ByRamKey_ByQuery(ram_key, query)
	if val == nil {
		return A.MSX{}, false
	}
	v, ok := val.(A.MSX)
	return v, ok
}

// []STRING
// only set when not yet being set, preventing double write and double delete
func RamSetAS(bucket, key, query string, val []string, sec int64) []string {
	RamSet_ByBucket_ByRamKey_ByQuery(bucket, key, query, val, sec)
	return val
}

func RamGetAS(ram_key, query string) ([]string, bool) {
	val := RamGet_ByRamKey_ByQuery(ram_key, query)
	if val == nil {
		return []string{}, false
	}
	v, ok := val.([]string)
	return v, ok
}

// []STRING
// only set when not yet being set, preventing double write and double delete
func RamSetAI(bucket, key, query string, val []int64, sec int64) []int64 {
	RamSet_ByBucket_ByRamKey_ByQuery(bucket, key, query, val, sec)
	return val
}

func RamGetAI(ram_key, query string) ([]int64, bool) {
	val := RamGet_ByRamKey_ByQuery(ram_key, query)
	if val == nil {
		return []int64{}, false
	}
	v, ok := val.([]int64)
	return v, ok
}

// MAP[INT64]STRING
// only set when not yet being set, preventing double write and double delete
func RamSetMIS(bucket, key, query string, val M.IS, sec int64) M.IS {
	RamSet_ByBucket_ByRamKey_ByQuery(bucket, key, query, val, sec)
	return val
}

func RamGetMIS(ram_key, query string) (M.IS, bool) {
	val := RamGet_ByRamKey_ByQuery(ram_key, query)
	if val == nil {
		return M.IS{}, false
	}
	v, ok := val.(M.IS)
	return v, ok
}

// MAP[STRING]STRING
// only set when not yet being set, preventing double write and double delete
func RamSetMSS(bucket, key, query string, val M.SS, sec int64) M.SS {
	RamSet_ByBucket_ByRamKey_ByQuery(bucket, key, query, val, sec)
	return val
}

func RamGetMSS(ram_key, query string) (M.SS, bool) {
	val := RamGet_ByRamKey_ByQuery(ram_key, query)
	if val == nil {
		return M.SS{}, false
	}
	v, ok := val.(M.SS)
	return v, ok
}

// FLOAT64
// only set when not yet being set, preventing double write and double delete
func RamSetFloat(bucket, key, query string, val float64, sec int64) float64 {
	RamSet_ByBucket_ByRamKey_ByQuery(bucket, key, query, val, sec)
	return val
}

func RamGetFloat(ram_key, query string) (float64, bool) {
	val := RamGet_ByRamKey_ByQuery(ram_key, query)
	if val == nil {
		return 0, false
	}
	v, ok := val.(float64)
	return v, ok
}

// BOOL
// only set when not yet being set, preventing double write and double delete
func RamSetBool(bucket, key, query string, val bool, sec int64) bool {
	RamSet_ByBucket_ByRamKey_ByQuery(bucket, key, query, val, sec)
	return val
}

func RamGetBool(ram_key, query string) (bool, bool) {
	val := RamGet_ByRamKey_ByQuery(ram_key, query)
	if val == nil {
		return false, false
	}
	v, ok := val.(bool)
	return v, ok
}

// INT64
// only set when not yet being set, preventing double write and double delete
func RamSetInt(bucket, key, query string, val int64, sec int64) int64 {
	RamSet_ByBucket_ByRamKey_ByQuery(bucket, key, query, val, sec)
	return val
}

func RamGetInt(ram_key, query string) (int64, bool) {
	val := RamGet_ByRamKey_ByQuery(ram_key, query)
	if val == nil {
		return 0, false
	}
	v, ok := val.(int64)
	return v, ok
}

// STRING
// only set when not yet being set, preventing double write and double delete
func RamSetStr(bucket, key, query string, val string, sec int64) string {
	RamSet_ByBucket_ByRamKey_ByQuery(bucket, key, query, val, sec)
	return val
}

func RamGetStr(ram_key, query string) (string, bool) {
	val := RamGet_ByRamKey_ByQuery(ram_key, query)
	if val == nil {
		return ``, false
	}
	v, ok := val.(string)
	return v, ok
}

// query and cache AMSX for TTL seconds
func (db *RDBMS) CQMapArray(bucket, ram_key, query string) A.MSX {
	cacheKey := queryCacheKey(bucket, ram_key) + ":dynamic-row-array"
	RamExpired_ByBucket_ByKey(bucket, cacheKey)
	if val, ok := RamGetAMSX(cacheKey, query); ok {
		return val
	}
	val := db.QMapArray(query)
	return RamSetAMSX(bucket, cacheKey, query, val, TTL)
}

// query and cache M.SX for TTL seconds
func (db *RDBMS) CQFirstMap(bucket, ram_key, query string) M.SX {
	cacheKey := queryCacheKey(bucket, ram_key) + ":dynamic-first-map"
	RamExpired_ByBucket_ByKey(bucket, cacheKey)
	if val, ok := RamGetMSX(cacheKey, query); ok {
		return val
	}
	val := db.QFirstMap(query)
	return RamSetMSX(bucket, cacheKey, query, val, TTL)
}

// query and cache []string for TTL seconds
func (db *RDBMS) CQStrArr(bucket, ram_key, query string) []string {
	cacheKey := queryCacheKey(bucket, ram_key) + ":string-array"
	RamExpired_ByBucket_ByKey(bucket, cacheKey)
	if val, ok := RamGetAS(cacheKey, query); ok {
		return val
	}
	val := db.QStrArr(query)
	return RamSetAS(bucket, cacheKey, query, val, TTL)
}

// query and cache bool for TTL seconds
func (db *RDBMS) CQBool(bucket, ram_key, query string) bool {
	value := db.queryCachedScalarLegacy(bucket, ram_key, query, cachedQueryBool, TTL, false, func() cachedQueryScalar {
		return cachedQueryScalar{kind: cachedQueryBool, found: true, boolean: db.QBool(query)}
	})
	return value.boolean
}

// query and cache int64 for TTL seconds
func (db *RDBMS) CQInt(bucket, ram_key, query string) int64 {
	value := db.queryCachedScalarLegacy(bucket, ram_key, query, cachedQueryInt, TTL, false, func() cachedQueryScalar {
		return cachedQueryScalar{kind: cachedQueryInt, found: true, integer: db.QInt(query)}
	})
	return value.integer
}

// Query and cache float64 for TTL seconds
func (db *RDBMS) CQFloat(bucket, ram_key, query string) float64 {
	value := db.queryCachedScalarLegacy(bucket, ram_key, query, cachedQueryFloat, TTL, false, func() cachedQueryScalar {
		return cachedQueryScalar{kind: cachedQueryFloat, found: true, floating: db.QFloat(query)}
	})
	return value.floating
}

// query and cache string for TTL seconds
func (db *RDBMS) CQStr(bucket, ram_key, query string) string {
	value := db.queryCachedScalarLegacy(bucket, ram_key, query, cachedQueryString, TTL, false, func() cachedQueryScalar {
		return cachedQueryScalar{kind: cachedQueryString, found: true, text: db.QStr(query)}
	})
	return value.text
}

// query and cache M.SX for TTL seconds
func (db *RDBMS) CQStrMapMap(bucket, ram_key, index, query string) M.SX {
	cacheKey := queryCacheKey(bucket, ram_key) + ":dynamic-string-map-map"
	RamExpired_ByBucket_ByKey(bucket, cacheKey)
	if val, ok := RamGetMSX(cacheKey, query); ok {
		return val
	}
	val := db.QStrMapMap(index, query)
	return RamSetMSX(bucket, cacheKey, query, val, TTL)
}

// query and cache []int64 for TTL seconds
func (db *RDBMS) CQIntArr(bucket, ram_key, query string) []int64 {
	cacheKey := queryCacheKey(bucket, ram_key) + ":int-array"
	RamExpired_ByBucket_ByKey(bucket, cacheKey)
	if val, ok := RamGetAI(cacheKey, query); ok {
		return val
	}
	val := db.QIntArr(query)
	return RamSetAI(bucket, cacheKey, query, val, TTL)
}

// query and cache map[int64]string for TTL seconds
func (db *RDBMS) CQIntStrMap(bucket, ram_key, query string) map[int64]string {
	cacheKey := queryCacheKey(bucket, ram_key) + ":int-string-map"
	RamExpired_ByBucket_ByKey(bucket, cacheKey)
	if val, ok := RamGetMIS(cacheKey, query); ok {
		return val
	}
	val := db.QIntStrMap(query)
	return RamSetMIS(bucket, cacheKey, query, val, TTL)
}

// query and cache map[string]string for TTL seconds
func (db *RDBMS) CQStrStrMap(bucket, ram_key, query string) map[string]string {
	cacheKey := queryCacheKey(bucket, ram_key) + ":string-string-map"
	RamExpired_ByBucket_ByKey(bucket, cacheKey)
	if val, ok := RamGetMSS(cacheKey, query); ok {
		return val
	}
	val := db.QStrStrMap(query)
	return RamSetMSS(bucket, cacheKey, query, val, TTL)
}

// with ttl

// query and cache AMSX for TTL seconds
func (db *RDBMS) CTQMapArray(ttl int64, bucket, ram_key, query string) A.MSX {
	cacheKey := queryCacheTTLKey(bucket, ram_key, "custom-dynamic-row-array")
	if ttl > 0 {
		RamExpired_ByBucket_ByKey(bucket, cacheKey)
		if val, ok := RamGetAMSX(cacheKey, query); ok {
			return val
		}
	}
	val := db.QMapArray(query)
	if ttl <= 0 {
		return val
	}
	return RamSetAMSX(bucket, cacheKey, query, val, ttl)
}

// query and cache M.SX for TTL seconds
func (db *RDBMS) CTQFirstMap(ttl int64, bucket, ram_key, query string) M.SX {
	cacheKey := queryCacheTTLKey(bucket, ram_key, "custom-dynamic-first-map")
	if ttl > 0 {
		RamExpired_ByBucket_ByKey(bucket, cacheKey)
		if val, ok := RamGetMSX(cacheKey, query); ok {
			return val
		}
	}
	val := db.QFirstMap(query)
	if ttl <= 0 {
		return val
	}
	return RamSetMSX(bucket, cacheKey, query, val, ttl)
}

// query and cache []string for TTL seconds
func (db *RDBMS) CTQStrArr(ttl int64, bucket, ram_key, query string) []string {
	cacheKey := queryCacheTTLKey(bucket, ram_key, "string-array")
	if ttl > 0 {
		RamExpired_ByBucket_ByKey(bucket, cacheKey)
		if val, ok := RamGetAS(cacheKey, query); ok {
			return val
		}
	}
	val := db.QStrArr(query)
	if ttl <= 0 {
		return val
	}
	return RamSetAS(bucket, cacheKey, query, val, ttl)
}

// query and cache bool for TTL seconds
func (db *RDBMS) CTQBool(ttl int64, bucket, ram_key, query string) bool {
	value := db.queryCachedScalarLegacy(bucket, ram_key, query, cachedQueryBool, ttl, true, func() cachedQueryScalar {
		return cachedQueryScalar{kind: cachedQueryBool, found: true, boolean: db.QBool(query)}
	})
	return value.boolean
}

// query and cache int64 for TTL seconds
func (db *RDBMS) CTQInt(ttl int64, bucket, ram_key, query string) int64 {
	value := db.queryCachedScalarLegacy(bucket, ram_key, query, cachedQueryInt, ttl, true, func() cachedQueryScalar {
		return cachedQueryScalar{kind: cachedQueryInt, found: true, integer: db.QInt(query)}
	})
	return value.integer
}

// Query and cache float64 for TTL seconds
func (db *RDBMS) CTQFloat(ttl int64, bucket, ram_key, query string) float64 {
	value := db.queryCachedScalarLegacy(bucket, ram_key, query, cachedQueryFloat, ttl, true, func() cachedQueryScalar {
		return cachedQueryScalar{kind: cachedQueryFloat, found: true, floating: db.QFloat(query)}
	})
	return value.floating
}

// query and cache string for TTL seconds
func (db *RDBMS) CTQStr(ttl int64, bucket, ram_key, query string) string {
	value := db.queryCachedScalarLegacy(bucket, ram_key, query, cachedQueryString, ttl, true, func() cachedQueryScalar {
		return cachedQueryScalar{kind: cachedQueryString, found: true, text: db.QStr(query)}
	})
	return value.text
}

// query and cache M.SX for TTL seconds
func (db *RDBMS) CTQStrMapMap(ttl int64, bucket, ram_key, index, query string) M.SX {
	cacheKey := queryCacheTTLKey(bucket, ram_key, "custom-dynamic-string-map-map")
	if ttl > 0 {
		RamExpired_ByBucket_ByKey(bucket, cacheKey)
		if val, ok := RamGetMSX(cacheKey, query); ok {
			return val
		}
	}
	val := db.QStrMapMap(index, query)
	if ttl <= 0 {
		return val
	}
	return RamSetMSX(bucket, cacheKey, query, val, ttl)
}

// query and cache []int64 for TTL seconds
func (db *RDBMS) CTQIntArr(ttl int64, bucket, ram_key, query string) []int64 {
	cacheKey := queryCacheTTLKey(bucket, ram_key, "int-array")
	if ttl > 0 {
		RamExpired_ByBucket_ByKey(bucket, cacheKey)
		if val, ok := RamGetAI(cacheKey, query); ok {
			return val
		}
	}
	val := db.QIntArr(query)
	if ttl <= 0 {
		return val
	}
	return RamSetAI(bucket, cacheKey, query, val, ttl)
}

// query and cache map[int64]string for TTL seconds
func (db *RDBMS) CTQIntStrMap(ttl int64, bucket, ram_key, query string) map[int64]string {
	cacheKey := queryCacheTTLKey(bucket, ram_key, "int-string-map")
	if ttl > 0 {
		RamExpired_ByBucket_ByKey(bucket, cacheKey)
		if val, ok := RamGetMIS(cacheKey, query); ok {
			return val
		}
	}
	val := db.QIntStrMap(query)
	if ttl <= 0 {
		return val
	}
	return RamSetMIS(bucket, cacheKey, query, val, ttl)
}

// query and cache map[string]string for TTL seconds
func (db *RDBMS) CTQStrStrMap(ttl int64, bucket, ram_key, query string) map[string]string {
	cacheKey := queryCacheTTLKey(bucket, ram_key, "string-string-map")
	if ttl > 0 {
		RamExpired_ByBucket_ByKey(bucket, cacheKey)
		if val, ok := RamGetMSS(cacheKey, query); ok {
			return val
		}
	}
	val := db.QStrStrMap(query)
	if ttl <= 0 {
		return val
	}
	return RamSetMSS(bucket, cacheKey, query, val, ttl)
}
