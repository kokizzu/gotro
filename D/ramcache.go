package D

import (
	"encoding/binary"
	"encoding/json"
	"reflect"
	"strconv"
	"strings"
	"sync"
	"time"

	"github.com/allegro/bigcache"
	"github.com/kpango/fastime"

	"github.com/kokizzu/gotro/L"
	"github.com/kokizzu/gotro/X"

	cmap "github.com/orcaman/concurrent-map"
)

const maxInt64 = int64(^uint64(0) >> 1)
const maxRamCacheKeyLength = (1 << 16) - 1

type ramCacheValue struct {
	value     any
	expiresAt int64
	marker    uint64
	isAny     bool
	isJSON    bool
}

type RamCache struct {
	evictionLogic *bigcache.BigCache
	store         cmap.ConcurrentMap
	defaultTTL    int64
	nextMarker    uint64
	debugEnabled  bool
	mu            sync.RWMutex
}

func NewRamCache(dur time.Duration, sizeMB int) *RamCache {
	cfg := bigcache.DefaultConfig(dur)
	// BigCache defaults to preallocating about 286 MiB across its 1024 shards,
	// even for a 1 MiB hard limit. Keep the starting queues to 16 entries of
	// 64 bytes per shard (1 MiB total); queues can still grow to their shard cap.
	cfg.MaxEntriesInWindow = cfg.Shards * 16
	cfg.MaxEntrySize = 64
	cfg.HardMaxCacheSize = sizeMB
	// Expiry is checked per value in Get. A long BigCache life window prevents
	// its fixed cache-wide TTL from prematurely evicting entries with custom TTLs.
	cfg.LifeWindow = time.Duration(maxInt64)
	res := &RamCache{
		store:      cmap.New(),
		defaultTTL: int64(dur.Seconds()),
	}
	cfg.OnRemove = func(key string, entry []byte) {
		if len(entry) != 8 {
			return
		}
		stored, ok := res.store.Get(key)
		if !ok {
			return
		}
		current, ok := stored.(ramCacheValue)
		if ok && current.marker == binary.LittleEndian.Uint64(entry) {
			res.store.Remove(key)
		}
	}
	expireLogic, err := bigcache.NewBigCache(cfg)
	L.PanicIf(err, `bigcache.NewBigCache failed`)
	res.evictionLogic = expireLogic
	return res
}

// SetDebug enables caller-scoped cache event logging. It logs event names and
// keys without logging cached values.
func (r *RamCache) SetDebug(enabled bool) {
	r.mu.Lock()
	r.debugEnabled = enabled
	r.mu.Unlock()
}

// DebugEnabled reports whether this cache currently logs debug events.
func (r *RamCache) DebugEnabled() bool {
	r.mu.RLock()
	enabled := r.debugEnabled
	r.mu.RUnlock()
	return enabled
}

func (r *RamCache) debugCacheEvent(event, key string) {
	if r.DebugEnabled() {
		L.Print("RamCache " + event + ": " + key)
	}
}

// Set stores value using the constructor's default TTL.
func (r *RamCache) Set(key string, value any) {
	r.SetValue(key, value)
}

// SetValue stores value using the constructor's default TTL.
func (r *RamCache) SetValue(key string, value any) bool {
	stored := r.setValueTTLTagged(key, value, r.defaultTTL, false, false)
	if stored {
		r.debugCacheEvent("set", key)
	}
	return stored
}

// SetValueTTL stores value for ttlSeconds. It returns false for nonpositive
// TTLs, timestamp overflow, keys longer than BigCache's uint16 key header, or
// when BigCache cannot store its eviction marker.
func (r *RamCache) SetValueTTL(key string, value any, ttlSeconds int64) bool {
	stored := r.setValueTTLTagged(key, value, ttlSeconds, false, false)
	if stored {
		r.debugCacheEvent("set-ttl", key)
	}
	return stored
}

func (r *RamCache) setValueTTLTagged(key string, value any, ttlSeconds int64, isAny, isJSON bool) bool {
	r.mu.Lock()
	defer r.mu.Unlock()
	return r.setValueTTLLocked(key, value, ttlSeconds, fastime.UnixNow(), isAny, isJSON)
}

// SetAny stores a dynamic Go value using the constructor's default TTL.
func (r *RamCache) SetAny(key string, value any) bool {
	stored := r.setValueTTLTagged(key, value, r.defaultTTL, true, false)
	if stored {
		r.debugCacheEvent("set", key)
	}
	return stored
}

// SetAnyTTL mirrors Goose RamCache.SetAnyTTL. Go values are stored directly.
func (r *RamCache) SetAnyTTL(key string, value any, ttlSeconds int64) bool {
	stored := r.setValueTTLTagged(key, value, ttlSeconds, true, false)
	if stored {
		r.debugCacheEvent("set-ttl", key)
	}
	return stored
}

func (r *RamCache) setValueTTLAt(key string, value any, ttlSeconds, now int64) bool {
	r.mu.Lock()
	defer r.mu.Unlock()
	return r.setValueTTLLocked(key, value, ttlSeconds, now, false, false)
}

func (r *RamCache) setValueTTLLocked(key string, value any, ttlSeconds, now int64, isAny, isJSON bool) bool {
	if ttlSeconds <= 0 || now > maxInt64-ttlSeconds || len(key) > maxRamCacheKeyLength {
		return false
	}
	marker := r.nextMarker + 1
	if marker == 0 {
		marker = 1
	}
	var markerBytes [8]byte
	binary.LittleEndian.PutUint64(markerBytes[:], marker)
	if r.evictionLogic == nil || r.evictionLogic.Set(key, markerBytes[:]) != nil {
		return false
	}
	r.nextMarker = marker
	r.store.Set(key, ramCacheValue{value: value, expiresAt: now + ttlSeconds, marker: marker, isAny: isAny, isJSON: isJSON})
	return true
}

// SetStr stores a string using the constructor's default TTL.
func (r *RamCache) SetStr(key, value string) bool { return r.SetValue(key, value) }

// SetInt stores an int64 using the constructor's default TTL.
func (r *RamCache) SetInt(key string, value int64) bool { return r.SetValue(key, value) }

// SetFloat stores a float64 using the constructor's default TTL.
func (r *RamCache) SetFloat(key string, value float64) bool { return r.SetValue(key, value) }

// SetBool stores a bool using the constructor's default TTL.
func (r *RamCache) SetBool(key string, value bool) bool { return r.SetValue(key, value) }

// SetJsonChecked stores valid JSON without changing an existing value on error.
func (r *RamCache) SetJsonChecked(key, value string) bool {
	if !json.Valid([]byte(value)) {
		return false
	}
	stored := r.setValueTTLTagged(key, json.RawMessage(value), r.defaultTTL, false, true)
	if stored {
		r.debugCacheEvent("set", key)
	}
	return stored
}

// SetJson stores valid JSON using the constructor's default TTL.
func (r *RamCache) SetJson(key, value string) { r.SetJsonChecked(key, value) }

func (r *RamCache) ClearAll() {
	r.mu.Lock()
	defer r.mu.Unlock()
	r.store.Clear()
	if r.evictionLogic != nil {
		L.IsError(r.evictionLogic.Reset(), `RamCache.ClearAll`)
	}
}

func (r *RamCache) Get(key string) any {
	return r.getAt(key, fastime.UnixNow())
}

func (r *RamCache) getAt(key string, now int64) any {
	entry, ok := r.getEntryAt(key, now)
	if !ok {
		return nil
	}
	return entry.value
}

func (r *RamCache) getEntryAt(key string, now int64) (ramCacheValue, bool) {
	r.mu.RLock()
	value, ok := r.store.Get(key)
	if !ok {
		r.mu.RUnlock()
		r.debugCacheEvent("miss", key)
		return ramCacheValue{}, false
	}
	entry, ok := value.(ramCacheValue)
	if !ok {
		r.mu.RUnlock()
		r.debugCacheEvent("miss", key)
		return ramCacheValue{}, false
	}
	if entry.expiresAt > now {
		r.mu.RUnlock()
		r.debugCacheEvent("get", key)
		return entry, true
	}
	r.mu.RUnlock()

	// Recheck after upgrading the lock so an expired read cannot delete a
	// concurrently renewed value.
	r.mu.Lock()
	value, ok = r.store.Get(key)
	if !ok {
		r.mu.Unlock()
		r.debugCacheEvent("miss", key)
		return ramCacheValue{}, false
	}
	entry, ok = value.(ramCacheValue)
	if !ok {
		r.mu.Unlock()
		r.debugCacheEvent("miss", key)
		return ramCacheValue{}, false
	}
	if entry.expiresAt > now {
		r.mu.Unlock()
		r.debugCacheEvent("get", key)
		return entry, true
	}
	r.store.Remove(key)
	if r.evictionLogic != nil {
		L.IsError(r.evictionLogic.Delete(key), `RamCache.Get expired entry`)
	}
	r.mu.Unlock()
	r.debugCacheEvent("expired", key)
	return ramCacheValue{}, false
}

// GetValue returns the stored value directly, or nil when the key is absent.
func (r *RamCache) GetValue(key string) any { return r.Get(key) }

// GetAny returns a value only when it was stored through SetAny/SetAnyTTL.
func (r *RamCache) GetAny(key string) (any, bool) {
	entry, ok := r.getEntryAt(key, fastime.UnixNow())
	if !ok || !entry.isAny {
		return nil, false
	}
	return entry.value, true
}

// GetStr converts a stored value using Gotro's X.ToS rules. JSON values return
// their original JSON text.
func (r *RamCache) GetStr(key string) string {
	entry, ok := r.getEntryAt(key, fastime.UnixNow())
	if !ok {
		return ""
	}
	if entry.isJSON {
		return string(entry.value.(json.RawMessage))
	}
	if binary, ok := entry.value.([]byte); ok {
		return string(binary)
	}
	if binary, ok := entry.value.(json.RawMessage); ok {
		return string(binary)
	}
	if entry.isAny && isStructuredCacheValue(entry.value) {
		encoded, err := json.Marshal(entry.value)
		if err != nil {
			return ""
		}
		return string(encoded)
	}
	return X.ToS(entry.value)
}

// GetInt converts the stored value using the Goose RamCache conversion rules.
func (r *RamCache) GetInt(key string) int64 {
	entry, ok := r.getEntryAt(key, fastime.UnixNow())
	if !ok {
		return 0
	}
	return cacheToInt(entry.value)
}

// GetFloat converts the stored value using the Goose RamCache conversion rules.
func (r *RamCache) GetFloat(key string) float64 {
	entry, ok := r.getEntryAt(key, fastime.UnixNow())
	if !ok {
		return 0
	}
	return cacheToFloat(entry.value)
}

// GetBool converts the stored value using the Goose RamCache conversion rules.
func (r *RamCache) GetBool(key string) bool {
	entry, ok := r.getEntryAt(key, fastime.UnixNow())
	if !ok {
		return false
	}
	return cacheToBool(entry.value)
}

// GetJson returns stored JSON text or serializes an explicit dynamic value.
func (r *RamCache) GetJson(key string) string {
	entry, ok := r.getEntryAt(key, fastime.UnixNow())
	if !ok {
		return ""
	}
	if entry.isJSON {
		return string(entry.value.(json.RawMessage))
	}
	if !entry.isAny {
		return ""
	}
	value := entry.value
	if binary, ok := value.(json.RawMessage); ok {
		value = []byte(binary)
	}
	encoded, err := json.Marshal(value)
	if err != nil {
		return ""
	}
	return string(encoded)
}

func trimCacheText(value any) (string, bool) {
	switch text := value.(type) {
	case string:
		return strings.TrimSpace(text), true
	case []byte:
		return strings.TrimSpace(string(text)), true
	case json.RawMessage:
		return strings.TrimSpace(string(text)), true
	default:
		return "", false
	}
}

func isStructuredCacheValue(value any) bool {
	if value == nil {
		return false
	}
	switch value.(type) {
	case []byte, json.RawMessage:
		return false
	}
	switch reflect.TypeOf(value).Kind() {
	case reflect.Array, reflect.Map, reflect.Slice, reflect.Struct:
		return true
	default:
		return false
	}
}

func cacheToInt(value any) int64 {
	if text, ok := trimCacheText(value); ok {
		if parsed, err := strconv.ParseInt(text, 10, 64); err == nil {
			return parsed
		}
		if parsed, err := strconv.ParseFloat(text, 64); err == nil {
			return int64(parsed)
		}
		return 0
	}
	scalar := reflect.ValueOf(value)
	if !scalar.IsValid() {
		return 0
	}
	switch scalar.Kind() {
	case reflect.Bool:
		if scalar.Bool() {
			return 1
		}
		return 0
	case reflect.Int, reflect.Int8, reflect.Int16, reflect.Int32, reflect.Int64:
		return scalar.Int()
	case reflect.Uint, reflect.Uint8, reflect.Uint16, reflect.Uint32, reflect.Uint64:
		return int64(scalar.Uint())
	case reflect.Float32, reflect.Float64:
		return int64(scalar.Float())
	default:
		return 0
	}
}

func cacheToFloat(value any) float64 {
	if text, ok := trimCacheText(value); ok {
		parsed, err := strconv.ParseFloat(text, 64)
		if err == nil {
			return parsed
		}
		return 0
	}
	scalar := reflect.ValueOf(value)
	if !scalar.IsValid() {
		return 0
	}
	switch scalar.Kind() {
	case reflect.Bool:
		if scalar.Bool() {
			return 1
		}
		return 0
	case reflect.Int, reflect.Int8, reflect.Int16, reflect.Int32, reflect.Int64:
		return float64(scalar.Int())
	case reflect.Uint, reflect.Uint8, reflect.Uint16, reflect.Uint32, reflect.Uint64:
		return float64(scalar.Uint())
	case reflect.Float32, reflect.Float64:
		return scalar.Float()
	default:
		return 0
	}
}

func cacheToBool(value any) bool {
	if text, ok := trimCacheText(value); ok {
		text = strings.ToLower(text)
		return text != "" && text != "0" && text != "f" && text != "false" && text != "no" && text != "n"
	}
	scalar := reflect.ValueOf(value)
	if !scalar.IsValid() {
		return false
	}
	switch scalar.Kind() {
	case reflect.Bool:
		return scalar.Bool()
	case reflect.Int, reflect.Int8, reflect.Int16, reflect.Int32, reflect.Int64:
		return scalar.Int() != 0
	case reflect.Uint, reflect.Uint8, reflect.Uint16, reflect.Uint32, reflect.Uint64:
		return scalar.Uint() != 0
	case reflect.Float32, reflect.Float64:
		return scalar.Float() != 0
	default:
		return false
	}
}

func (r *RamCache) Delete(key string) {
	deleted := false
	func() {
		r.mu.Lock()
		defer r.mu.Unlock()
		_, deleted = r.store.Get(key)
		r.store.Remove(key)
		if r.evictionLogic != nil {
			L.IsError(r.evictionLogic.Delete(key), `RamCache.Delete`)
		}
	}()
	if deleted {
		r.debugCacheEvent("delete", key)
	}
}

// DeleteWhere removes every stored entry whose key matches predicate. The
// predicate runs while the cache is locked and must not call back into cache
// methods. It returns zero when predicate is nil.
func (r *RamCache) DeleteWhere(predicate func(key string) bool) int64 {
	if predicate == nil {
		return 0
	}
	var deleted int64
	func() {
		r.mu.Lock()
		defer r.mu.Unlock()
		for key := range r.store.Items() {
			if !predicate(key) {
				continue
			}
			r.store.Remove(key)
			if r.evictionLogic != nil {
				L.IsError(r.evictionLogic.Delete(key), `RamCache.DeleteWhere`)
			}
			deleted++
		}
	}()
	if deleted > 0 {
		r.debugCacheEvent("delete-where", "")
	}
	return deleted
}

// DeletePrefix removes entries whose original key starts with prefix.
func (r *RamCache) DeletePrefix(prefix string) int64 {
	var deleted int64
	func() {
		r.mu.Lock()
		defer r.mu.Unlock()
		for key := range r.store.Items() {
			if !strings.HasPrefix(key, prefix) {
				continue
			}
			r.store.Remove(key)
			if r.evictionLogic != nil {
				L.IsError(r.evictionLogic.Delete(key), `RamCache.DeletePrefix`)
			}
			deleted++
		}
	}()
	if deleted > 0 {
		r.debugCacheEvent("delete-prefix", prefix)
	}
	return deleted
}
