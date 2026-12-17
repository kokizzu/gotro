package D

import (
	"reflect"
	"testing"
	"time"
)

func TestRamCachePerEntryTTL(t *testing.T) {
	cache := NewRamCache(time.Minute, 1)
	defer cache.evictionLogic.Close()

	cache.Set("default-ttl", "default")
	if !cache.SetValueTTL("short-ttl", "short", 30) {
		t.Fatal("SetValueTTL with shorter TTL failed")
	}
	if !cache.SetAnyTTL("long-ttl", map[string]int{"n": 1}, 120) {
		t.Fatal("SetAnyTTL with longer TTL failed")
	}
	if got := cache.Get("default-ttl"); got != "default" {
		t.Fatalf("default-TTL value = %#v, want default", got)
	}
	if got := cache.Get("short-ttl"); got != "short" {
		t.Fatalf("short-TTL value = %#v, want short", got)
	}
	if got := cache.Get("long-ttl"); !reflect.DeepEqual(got, map[string]int{"n": 1}) {
		t.Fatalf("long-TTL value = %#v, want dynamic map", got)
	}
	cache.ClearAll()

	const now = 100
	if !cache.setValueTTLAt("default-ttl", "default", cache.defaultTTL, now) {
		t.Fatal("set default TTL at fixed time failed")
	}
	if !cache.setValueTTLAt("short-ttl", "short", 30, now) {
		t.Fatal("set short TTL at fixed time failed")
	}
	if !cache.setValueTTLAt("long-ttl", map[string]int{"n": 1}, 120, now) {
		t.Fatal("set long TTL at fixed time failed")
	}
	if got := cache.getAt("short-ttl", now+29); got != "short" {
		t.Errorf("short-TTL value before expiry = %#v, want short", got)
	}
	if got := cache.getAt("short-ttl", now+30); got != nil {
		t.Errorf("short-TTL value at expiry = %#v, want nil", got)
	}
	if got := cache.getAt("default-ttl", now+59); got != "default" {
		t.Errorf("default-TTL value before expiry = %#v, want default", got)
	}
	if got := cache.getAt("default-ttl", now+60); got != nil {
		t.Errorf("default-TTL value at expiry = %#v, want nil", got)
	}
	if got := cache.getAt("long-ttl", now+61); !reflect.DeepEqual(got, map[string]int{"n": 1}) {
		t.Errorf("long-TTL value after the constructor TTL = %#v, want dynamic map", got)
	}
	if got := cache.getAt("long-ttl", now+120); got != nil {
		t.Errorf("long-TTL value at expiry = %#v, want nil", got)
	}
	if cache.SetValueTTL("invalid-ttl", "value", 0) {
		t.Error("SetValueTTL accepted zero TTL")
	}
	if cache.SetAnyTTL("negative-ttl", "value", -1) {
		t.Error("SetAnyTTL accepted negative TTL")
	}
	if cache.setValueTTLAt("overflow-ttl", "value", 2, maxInt64-1) {
		t.Error("SetValueTTL accepted an overflowing expiry timestamp")
	}
	if got := cache.Get("invalid-ttl"); got != nil {
		t.Errorf("zero-TTL value = %#v, want nil", got)
	}
}

func TestRamCacheDeletePrefix(t *testing.T) {
	cache := NewRamCache(time.Minute, 1)
	defer cache.evictionLogic.Close()

	cache.Set("group:one", int64(1))
	cache.Set("group:two", int64(2))
	cache.Set("other:one", int64(3))
	cache.Set("group", "keep")
	cache.Set("group:stale", "stale")
	cache.Set("group|literal", "literal")

	if got := cache.DeletePrefix("group:"); got != 3 {
		t.Fatalf("DeletePrefix(group:) = %d, want 3", got)
	}
	for _, key := range []string{"group:one", "group:two", "group:stale"} {
		if got := cache.Get(key); got != nil {
			t.Errorf("Get(%q) after prefix deletion = %#v, want nil", key, got)
		}
	}
	if got := cache.Get("other:one"); got != int64(3) {
		t.Errorf("Get(other:one) = %#v, want 3", got)
	}

	// Pipe characters are ordinary key content now that Go uses per-entry TTLs.
	if got := cache.DeletePrefix("group|"); got != 1 {
		t.Errorf("DeletePrefix(group|) = %d, want 1", got)
	}
	if got := cache.Get("group|literal"); got != nil {
		t.Errorf("Get(group|literal) after prefix deletion = %#v, want nil", got)
	}
	if got := cache.Get("group"); got != "keep" {
		t.Errorf("Get(group) after prefix deletions = %#v, want keep", got)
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
		t.Errorf("DeletePrefix with the constructor's short TTL = %d, want 1", got)
	}
	if got := shortTTL.Get("group:short"); got != nil {
		t.Errorf("Get(group:short) after deletion = %#v, want nil", got)
	}
}
