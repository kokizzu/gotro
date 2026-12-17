package D

import (
	"strings"
	"sync"
	"time"

	"github.com/allegro/bigcache"
	"github.com/kpango/fastime"

	"github.com/kokizzu/gotro/L"

	cmap "github.com/orcaman/concurrent-map"
)

const maxInt64 = int64(^uint64(0) >> 1)

type ramCacheValue struct {
	value     any
	expiresAt int64
}

type RamCache struct {
	evictionLogic *bigcache.BigCache
	store         cmap.ConcurrentMap
	defaultTTL    int64
	mu            sync.RWMutex
}

func NewRamCache(dur time.Duration, sizeMB int) *RamCache {
	cfg := bigcache.DefaultConfig(dur)
	cfg.HardMaxCacheSize = sizeMB
	// Expiry is checked per value in Get. A long BigCache life window prevents
	// its fixed cache-wide TTL from prematurely evicting entries with custom TTLs.
	cfg.LifeWindow = time.Duration(maxInt64)
	res := &RamCache{
		store:      cmap.New(),
		defaultTTL: int64(dur.Seconds()),
	}
	cfg.OnRemove = func(key string, entry []byte) {
		res.store.Remove(key)
	}
	expireLogic, err := bigcache.NewBigCache(cfg)
	L.PanicIf(err, `bigcache.NewBigCache failed`)
	res.evictionLogic = expireLogic
	return res
}

// Set stores value using the constructor's default TTL.
func (r *RamCache) Set(key string, value any) {
	r.SetValueTTL(key, value, r.defaultTTL)
}

// SetValueTTL stores value for ttlSeconds. It returns false for nonpositive
// TTLs, timestamp overflow, or when BigCache cannot store its eviction marker.
func (r *RamCache) SetValueTTL(key string, value any, ttlSeconds int64) bool {
	r.mu.Lock()
	defer r.mu.Unlock()
	return r.setValueTTLLocked(key, value, ttlSeconds, fastime.UnixNow())
}

// SetAnyTTL mirrors Goose RamCache.SetAnyTTL. Go values are stored directly.
func (r *RamCache) SetAnyTTL(key string, value any, ttlSeconds int64) bool {
	return r.SetValueTTL(key, value, ttlSeconds)
}

func (r *RamCache) setValueTTLAt(key string, value any, ttlSeconds, now int64) bool {
	r.mu.Lock()
	defer r.mu.Unlock()
	return r.setValueTTLLocked(key, value, ttlSeconds, now)
}

func (r *RamCache) setValueTTLLocked(key string, value any, ttlSeconds, now int64) bool {
	if ttlSeconds <= 0 || now > maxInt64-ttlSeconds {
		return false
	}
	if r.evictionLogic == nil || r.evictionLogic.Set(key, []byte{1}) != nil {
		return false
	}
	r.store.Set(key, ramCacheValue{value: value, expiresAt: now + ttlSeconds})
	return true
}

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
	r.mu.RLock()
	value, ok := r.store.Get(key)
	if !ok {
		r.mu.RUnlock()
		return nil
	}
	entry, ok := value.(ramCacheValue)
	if !ok {
		r.mu.RUnlock()
		return nil
	}
	if entry.expiresAt > now {
		r.mu.RUnlock()
		return entry.value
	}
	r.mu.RUnlock()

	// Recheck after upgrading the lock so an expired read cannot delete a
	// concurrently renewed value.
	r.mu.Lock()
	defer r.mu.Unlock()
	value, ok = r.store.Get(key)
	if !ok {
		return nil
	}
	entry, ok = value.(ramCacheValue)
	if !ok {
		return nil
	}
	if entry.expiresAt > now {
		return entry.value
	}
	r.store.Remove(key)
	if r.evictionLogic != nil {
		L.IsError(r.evictionLogic.Delete(key), `RamCache.Get expired entry`)
	}
	return nil
}

func (r *RamCache) Delete(key string) {
	r.mu.Lock()
	defer r.mu.Unlock()
	r.store.Remove(key)
	if r.evictionLogic != nil {
		L.IsError(r.evictionLogic.Delete(key), `RamCache.Delete`)
	}
}

// DeletePrefix removes entries whose original key starts with prefix.
func (r *RamCache) DeletePrefix(prefix string) int64 {
	r.mu.Lock()
	defer r.mu.Unlock()
	var deleted int64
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
	return deleted
}
