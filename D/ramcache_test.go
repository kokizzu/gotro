package D

import (
	"testing"
	"time"
)

func TestRamCacheDeletePrefix(t *testing.T) {
	cache := NewRamCache(time.Minute, 1)
	defer cache.evictionLogic.Close()

	cache.Set("group:one", int64(1))
	cache.Set("group:two", int64(2))
	cache.Set("other:one", int64(3))
	cache.Set("group", "keep")

	// Model a value from an earlier time bucket that remains in the map.
	const oldBucketKey = "group:stale|0"
	if err := cache.evictionLogic.Set(oldBucketKey, []byte{1}); err != nil {
		t.Fatalf("seed old bucket eviction entry: %v", err)
	}
	cache.store.Set(oldBucketKey, "stale")

	if got := cache.DeletePrefix("group:"); got != 3 {
		t.Fatalf("DeletePrefix(group:) = %d, want 3", got)
	}
	for _, key := range []string{"group:one", "group:two", "group:stale"} {
		if got := cache.Get(key); got != nil {
			t.Errorf("Get(%q) after prefix deletion = %#v, want nil", key, got)
		}
	}
	if _, exists := cache.store.Get(oldBucketKey); exists {
		t.Error("old-bucket entry remains in the backing map after prefix deletion")
	}
	if got := cache.Get("other:one"); got != int64(3) {
		t.Errorf("Get(other:one) = %#v, want 3", got)
	}

	// The internal bucket suffix must not turn into part of the logical key.
	if got := cache.DeletePrefix("group|"); got != 0 {
		t.Errorf("DeletePrefix(group|) = %d, want 0", got)
	}
	if got := cache.Get("group"); got != "keep" {
		t.Errorf("Get(group) after suffix-like prefix = %#v, want keep", got)
	}

	if got := cache.DeletePrefix(""); got != 2 {
		t.Errorf("DeletePrefix(empty) = %d, want remaining 2 keys", got)
	}
	if got := cache.Get("group"); got != nil {
		t.Errorf("Get(group) after empty-prefix deletion = %#v, want nil", got)
	}

	shortTTL := NewRamCache(time.Second, 1)
	defer shortTTL.evictionLogic.Close()
	shortTTL.Set("group:short", "value")
	if got := shortTTL.DeletePrefix("group:"); got != 1 {
		t.Errorf("DeletePrefix without a time-bucket suffix = %d, want 1", got)
	}
	if got := shortTTL.Get("group:short"); got != nil {
		t.Errorf("Get(group:short) after deletion = %#v, want nil", got)
	}
}
