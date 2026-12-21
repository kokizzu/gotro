package D

import (
	"fmt"
	"hash/fnv"
	"io"
	"os"
	"reflect"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/allegro/bigcache"
	cmap "github.com/orcaman/concurrent-map"
)

func captureRamCacheStdout(t *testing.T, fn func()) string {
	t.Helper()
	original := os.Stdout
	reader, writer, err := os.Pipe()
	if err != nil {
		t.Fatal(err)
	}
	os.Stdout = writer
	defer func() {
		os.Stdout = original
		_ = writer.Close()
		_ = reader.Close()
	}()
	fn()
	if err := writer.Close(); err != nil {
		t.Fatal(err)
	}
	output, err := io.ReadAll(reader)
	if err != nil {
		t.Fatal(err)
	}
	if err := reader.Close(); err != nil {
		t.Fatal(err)
	}
	return string(output)
}

func TestRamCacheDebugEvents(t *testing.T) {
	cache := NewRamCache(time.Minute, 1)
	other := NewRamCache(time.Minute, 1)
	defer cache.evictionLogic.Close()
	defer other.evictionLogic.Close()

	if cache.DebugEnabled() || other.DebugEnabled() {
		t.Fatal("new RamCache instances must start with debug disabled")
	}

	output := captureRamCacheStdout(t, func() {
		cache.SetDebug(true)
		if !cache.DebugEnabled() || other.DebugEnabled() {
			t.Fatal("debug setting must be scoped to one cache")
		}
		cache.Set("default", "value")
		if !cache.SetAny("dynamic", map[string]int{"n": 1}) {
			t.Fatal("SetAny failed")
		}
		if !cache.SetJsonChecked("json", `{"n":1}`) {
			t.Fatal("SetJsonChecked failed")
		}
		if !cache.SetValueTTL("custom", "value", 30) {
			t.Fatal("SetValueTTL failed")
		}
		if got := cache.Get("default"); got != "value" {
			t.Fatalf("Get(default) = %#v, want value", got)
		}
		if got, ok := cache.GetAny("dynamic"); !ok || !reflect.DeepEqual(got, map[string]int{"n": 1}) {
			t.Fatalf("GetAny(dynamic) = %#v, %v; want dynamic value, true", got, ok)
		}
		if got := cache.GetJson("json"); got != `{"n":1}` {
			t.Fatalf("GetJson(json) = %q, want stored JSON", got)
		}
		_ = cache.Get("missing")
		if !cache.setValueTTLAt("expired", "old", 1, 100) {
			t.Fatal("set expired fixture failed")
		}
		if got := cache.getAt("expired", 101); got != nil {
			t.Fatalf("expired value = %#v, want nil", got)
		}
		cache.Delete("custom")
		cache.Delete("missing-delete")
		cache.Set("prefix:one", "value")
		if got := cache.DeletePrefix("prefix:"); got != 1 {
			t.Fatalf("DeletePrefix removed %d entries, want 1", got)
		}
		cache.Set("predicate:one", "value")
		if got := cache.DeleteWhere(func(key string) bool { return strings.HasPrefix(key, "predicate:") }); got != 1 {
			t.Fatalf("DeleteWhere removed %d entries, want 1", got)
		}
		other.Set("quiet", "value")
		_ = other.Get("quiet")
		cache.ClearAll()
		if !cache.DebugEnabled() {
			t.Fatal("ClearAll must preserve the debug setting")
		}
		cache.SetDebug(false)
		cache.Set("disabled", "value")
		_ = cache.Get("disabled")
	})

	for _, event := range []string{
		"RamCache set: default",
		"RamCache set: dynamic",
		"RamCache set: json",
		"RamCache set-ttl: custom",
		"RamCache get: default",
		"RamCache get: dynamic",
		"RamCache get: json",
		"RamCache miss: missing",
		"RamCache expired: expired",
		"RamCache delete: custom",
		"RamCache delete-prefix: prefix:",
		"RamCache delete-where:",
	} {
		if !strings.Contains(output, event) {
			t.Errorf("debug output missing %q:\n%s", event, output)
		}
	}
	if strings.Contains(output, "RamCache delete: missing-delete") || strings.Contains(output, "value") {
		t.Fatalf("debug output logged a missing delete or cached value:\n%s", output)
	}
	if strings.Contains(output, "RamCache set: quiet") || strings.Contains(output, "RamCache get: quiet") {
		t.Fatalf("disabled cache emitted debug events:\n%s", output)
	}
	if strings.Contains(output, "RamCache set: disabled") || strings.Contains(output, "RamCache get: disabled") {
		t.Fatalf("disabled debug setting emitted events:\n%s", output)
	}
}

func TestRamCacheDebugToggleConcurrent(t *testing.T) {
	cache := NewRamCache(time.Minute, 1)
	defer cache.evictionLogic.Close()

	var workers sync.WaitGroup
	workers.Add(2)
	go func() {
		defer workers.Done()
		for index := 0; index < 1000; index++ {
			cache.SetDebug(index%2 == 0)
		}
	}()
	go func() {
		defer workers.Done()
		for index := 0; index < 1000; index++ {
			_ = cache.DebugEnabled()
		}
	}()
	workers.Wait()
}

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
	if got, ok := cache.GetAny("long-ttl"); !ok || !reflect.DeepEqual(got, map[string]int{"n": 1}) {
		t.Fatalf("GetAny(long-ttl) = %#v, %v; want dynamic map, true", got, ok)
	}
	if got := cache.GetJson("long-ttl"); got != `{"n":1}` {
		t.Fatalf("GetJson(long-ttl) = %q, want dynamic JSON", got)
	}
	if _, ok := cache.GetAny("default-ttl"); ok {
		t.Fatal("GetAny accepted a value stored through Set")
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

func TestRamCacheExpiredEntryRemainsUntilRead(t *testing.T) {
	cache := NewRamCache(time.Minute, 1)
	defer cache.evictionLogic.Close()

	const insertedAt = 100
	if !cache.setValueTTLAt("expired", "old", 1, insertedAt) {
		t.Fatal("set expired value at fixed time failed")
	}
	if !cache.setValueTTLAt("unrelated", "new", 60, insertedAt+2) {
		t.Fatal("insert unrelated value after expiry failed")
	}
	if _, ok := cache.store.Get("expired"); !ok {
		t.Fatal("unrelated insert eagerly removed the expired value")
	}
	if got := cache.getAt("expired", insertedAt+2); got != nil {
		t.Fatalf("expired value read = %#v, want nil", got)
	}
	if _, ok := cache.store.Get("expired"); ok {
		t.Fatal("direct read did not remove the expired value")
	}
	if got := cache.getAt("unrelated", insertedAt+2); got != "new" {
		t.Fatalf("unrelated value after expired read = %#v, want new", got)
	}
}

func TestRamCacheKeyLengthBoundary(t *testing.T) {
	cache := &RamCache{store: cmap.New()}
	cfg := bigcache.DefaultConfig(time.Minute)
	cfg.Shards = 1
	cfg.MaxEntriesInWindow = 1
	cfg.HardMaxCacheSize = 1
	cfg.OnRemove = func(key string, _ []byte) { cache.store.Remove(key) }
	var err error
	cache.evictionLogic, err = bigcache.NewBigCache(cfg)
	if err != nil {
		t.Fatal(err)
	}
	defer cache.evictionLogic.Close()

	maxKey := strings.Repeat("k", maxRamCacheKeyLength)
	if !cache.SetValueTTL(maxKey, "within limit", 60) {
		t.Fatal("SetValueTTL rejected a key that fits BigCache's uint16 key length")
	}
	if got := cache.evictionLogic.Len(); got != 1 {
		t.Fatalf("BigCache.Len() after maximum-length key = %d, want 1", got)
	}

	tooLongKey := strings.Repeat("x", maxRamCacheKeyLength+1)
	if cache.SetValueTTL(tooLongKey, "over limit", 60) {
		t.Fatal("SetValueTTL accepted a key that overflows BigCache's uint16 key length")
	}
	if got := cache.evictionLogic.Len(); got != 1 {
		t.Fatalf("BigCache.Len() after rejected key = %d, want 1", got)
	}
	if got := cache.GetValue(maxKey); got != "within limit" {
		t.Fatalf("maximum-length key value = %#v, want preserved value", got)
	}
}

func TestRamCacheShardedCapacityEviction(t *testing.T) {
	cache := NewRamCache(time.Minute, 1)
	defer cache.evictionLogic.Close()
	if got := cache.evictionLogic.Capacity(); got > 1<<20 {
		t.Fatalf("initial cache capacity = %d bytes, exceeds 1 MiB limit", got)
	}

	keys := make([]string, 0, 35)
	var targetShard uint64
	for candidate := 10_000_000; len(keys) < 35; candidate++ {
		key := fmt.Sprintf("capacity-shard-%08d", candidate)
		hasher := fnv.New64a()
		_, _ = hasher.Write([]byte(key))
		shard := hasher.Sum64() & 1023
		if len(keys) == 0 {
			targetShard = shard
		}
		if shard != targetShard {
			continue
		}
		if !cache.SetValueTTL(key, int64(len(keys)), 60) {
			t.Fatalf("SetValueTTL(%q) failed", key)
		}
		keys = append(keys, key)
	}

	if got := cache.GetValue(keys[0]); got != nil {
		t.Fatalf("oldest key in a full shard = %#v, want eviction", got)
	}
	if got := cache.GetValue(keys[len(keys)-1]); got != int64(len(keys)-1) {
		t.Fatalf("newest key value = %#v, want %d", got, len(keys)-1)
	}
}

func TestRamCacheOverwriteEvictionGeneration(t *testing.T) {
	cache := NewRamCache(time.Minute, 1)
	defer cache.evictionLogic.Close()

	key := strings.Repeat("s", 100)
	if !cache.SetValueTTL(key, "old", 60) || !cache.SetValueTTL(key, "new", 60) {
		t.Fatal("overwriting a same-shard key failed")
	}
	hasher := fnv.New64a()
	_, _ = hasher.Write([]byte(key))
	targetShard := hasher.Sum64() & 1023

	// The 15th colliding insert evicts the old marker while the current one remains.
	inserted := 0
	for candidate := 10_000_000; inserted < 15; candidate++ {
		otherKey := fmt.Sprintf("capacity-shard-%08d", candidate)
		hasher.Reset()
		_, _ = hasher.Write([]byte(otherKey))
		if hasher.Sum64()&1023 != targetShard {
			continue
		}
		if !cache.SetValueTTL(otherKey, int64(inserted), 60) {
			t.Fatalf("SetValueTTL(%q) failed", otherKey)
		}
		inserted++
	}

	if got := cache.GetValue(key); got != "new" {
		t.Fatalf("latest overwritten value after evicting its stale marker = %#v, want new", got)
	}
}

func TestRamCacheDeleteMarkerConsumesShardCapacity(t *testing.T) {
	cache := NewRamCache(time.Minute, 1)
	defer cache.evictionLogic.Close()

	anchorKey := strings.Repeat("a", 100)
	hasher := fnv.New64a()
	_, _ = hasher.Write([]byte(anchorKey))
	targetShard := hasher.Sum64() & 1023

	deletedKey := ""
	for candidate := 10_000_000; deletedKey == ""; candidate++ {
		key := fmt.Sprintf("capacity-doomed-%08d", candidate) + strings.Repeat("d", 76)
		hasher.Reset()
		_, _ = hasher.Write([]byte(key))
		if hasher.Sum64()&1023 == targetShard {
			deletedKey = key
		}
	}
	if !cache.SetValueTTL(anchorKey, "anchor", 60) || !cache.SetValueTTL(deletedKey, "deleted", 60) {
		t.Fatal("same-shard setup write failed")
	}
	cache.Delete(deletedKey)

	inserted := 0
	for candidate := 10_000_000; inserted < 15; candidate++ {
		key := fmt.Sprintf("capacity-shard-%08d", candidate)
		hasher.Reset()
		_, _ = hasher.Write([]byte(key))
		if hasher.Sum64()&1023 != targetShard {
			continue
		}
		if !cache.SetValueTTL(key, int64(inserted), 60) {
			t.Fatalf("SetValueTTL(%q) failed", key)
		}
		inserted++
	}

	if got := cache.GetValue(anchorKey); got != nil {
		t.Fatalf("oldest live key after deleted marker consumed shard space = %#v, want eviction", got)
	}
}

func TestRamCacheShardRingWrapGap(t *testing.T) {
	cache := NewRamCache(time.Minute, 1)
	defer cache.evictionLogic.Close()

	keys := make([]string, 0, 20)
	var targetShard uint64
	hasher := fnv.New64a()
	for candidate := 10_000_000; len(keys) < 20; candidate++ {
		key := fmt.Sprintf("capacity-shard-%08d", candidate)
		hasher.Reset()
		_, _ = hasher.Write([]byte(key))
		shard := hasher.Sum64() & 1023
		if len(keys) == 0 {
			targetShard = shard
		}
		if shard != targetShard {
			continue
		}
		if !cache.SetValueTTL(key, int64(len(keys)), 60) {
			t.Fatalf("SetValueTTL(%q) failed", key)
		}
		keys = append(keys, key)
	}

	for index := 0; index < 2; index++ {
		if got := cache.GetValue(keys[index]); got != nil {
			t.Fatalf("key %d after ring wrap = %#v, want eviction", index, got)
		}
	}
	for index := 2; index < len(keys); index++ {
		if got := cache.GetValue(keys[index]); got != int64(index) {
			t.Fatalf("key %d after ring wrap = %#v, want %d", index, got, index)
		}
	}
}

func TestRamCacheShardRingWrapAfterGrowth(t *testing.T) {
	cache := NewRamCache(time.Minute, 2)
	defer cache.evictionLogic.Close()

	keys := make([]string, 0, 39)
	var targetShard uint64
	hasher := fnv.New64a()
	for candidate := 10_000_000; len(keys) < 39; candidate++ {
		key := fmt.Sprintf("capacity-shard-%08d", candidate)
		hasher.Reset()
		_, _ = hasher.Write([]byte(key))
		shard := hasher.Sum64() & 1023
		if len(keys) == 0 {
			targetShard = shard
		}
		if shard != targetShard {
			continue
		}
		if !cache.SetValueTTL(key, int64(len(keys)), 60) {
			t.Fatalf("SetValueTTL(%q) failed", key)
		}
		keys = append(keys, key)
	}

	for index := 0; index < 2; index++ {
		if got := cache.GetValue(keys[index]); got != nil {
			t.Fatalf("key %d after grown ring wrap = %#v, want eviction", index, got)
		}
	}
	for index := 2; index < len(keys); index++ {
		if got := cache.GetValue(keys[index]); got != int64(index) {
			t.Fatalf("key %d after grown ring wrap = %#v, want %d", index, got, index)
		}
	}
}

func TestRamCacheOversizedMarkerEvictsShard(t *testing.T) {
	cache := NewRamCache(time.Minute, 1)
	defer cache.evictionLogic.Close()

	anchorKey := "capacity-shard-anchor"
	if !cache.SetValueTTL(anchorKey, "anchor", 60) {
		t.Fatal("anchor write failed")
	}
	hasher := fnv.New64a()
	_, _ = hasher.Write([]byte(anchorKey))
	targetShard := hasher.Sum64() & 1023

	oversizedKey := ""
	for candidate := 10_000_000; oversizedKey == ""; candidate++ {
		prefix := fmt.Sprintf("capacity-oversize-%08d", candidate)
		key := prefix + strings.Repeat("x", 994-len(prefix))
		hasher.Reset()
		_, _ = hasher.Write([]byte(key))
		if hasher.Sum64()&1023 == targetShard {
			oversizedKey = key
		}
	}
	if len(oversizedKey) != 994 {
		t.Fatalf("oversized key length = %d, want 994", len(oversizedKey))
	}
	if cache.SetValueTTL(oversizedKey, "too large", 60) {
		t.Fatal("SetValueTTL accepted a marker larger than the shard queue")
	}
	if got := cache.GetValue(anchorKey); got != nil {
		t.Fatalf("same-shard anchor after oversized marker rejection = %#v, want eviction", got)
	}
}

func TestRamCacheTypedHelpers(t *testing.T) {
	cache := NewRamCache(time.Minute, 1)
	defer cache.evictionLogic.Close()

	if !cache.SetValue("generic", int64(42)) {
		t.Fatal("SetValue failed")
	}
	if got := cache.GetValue("generic"); got != int64(42) {
		t.Fatalf("GetValue(generic) = %#v, want 42", got)
	}
	cache.Set("set-string", "Grace")
	if !cache.SetValue("set-int", int64(43)) || !cache.SetValue("set-float", 4.5) || !cache.SetValue("set-bool", true) {
		t.Fatal("SetValue scalar failed")
	}
	if !cache.SetValueTTL("set-ttl-string", "TTL", 120) || !cache.SetValueTTL("set-ttl-int", int64(44), 120) || !cache.SetValueTTL("set-ttl-float", 5.5, 120) || !cache.SetValueTTL("set-ttl-bool", false, 120) {
		t.Fatal("SetValueTTL scalar failed")
	}
	if cache.SetValueTTL("set-ttl-invalid", int64(45), 0) {
		t.Fatal("SetValueTTL accepted nonpositive TTL")
	}
	if got := cache.GetStr("set-string"); got != "Grace" {
		t.Errorf("GetStr(set-string) = %q, want Grace", got)
	}
	if got := cache.GetInt("set-int"); got != 43 {
		t.Errorf("GetInt(set-int) = %d, want 43", got)
	}
	if got := cache.GetFloat("set-float"); got != 4.5 {
		t.Errorf("GetFloat(set-float) = %v, want 4.5", got)
	}
	if !cache.GetBool("set-bool") {
		t.Error("GetBool(set-bool) = false, want true")
	}
	if got := cache.GetStr("set-ttl-string"); got != "TTL" {
		t.Errorf("GetStr(set-ttl-string) = %q, want TTL", got)
	}
	if got := cache.GetInt("set-ttl-int"); got != 44 {
		t.Errorf("GetInt(set-ttl-int) = %d, want 44", got)
	}
	if got := cache.GetFloat("set-ttl-float"); got != 5.5 {
		t.Errorf("GetFloat(set-ttl-float) = %v, want 5.5", got)
	}
	if got := cache.GetValue("set-ttl-bool"); got != false {
		t.Errorf("GetValue(set-ttl-bool) = %#v, want false", got)
	}
	if got := cache.GetValue("set-ttl-invalid"); got != nil {
		t.Errorf("GetValue(set-ttl-invalid) = %#v, want nil", got)
	}
	if !cache.SetStr("string", "Ada") || !cache.SetInt("integer", 42) || !cache.SetFloat("float", 3.5) || !cache.SetBool("boolean", true) {
		t.Fatal("typed setter failed")
	}
	if got := cache.GetStr("string"); got != "Ada" {
		t.Errorf("GetStr(string) = %q, want Ada", got)
	}
	if got := cache.GetInt("integer"); got != 42 {
		t.Errorf("GetInt(integer) = %d, want 42", got)
	}
	if got := cache.GetFloat("float"); got != 3.5 {
		t.Errorf("GetFloat(float) = %v, want 3.5", got)
	}
	if !cache.GetBool("boolean") {
		t.Error("GetBool(boolean) = false, want true")
	}

	cache.SetStr("numeric-text", " 12.75 ")
	if got := cache.GetInt("numeric-text"); got != 12 {
		t.Errorf("GetInt(numeric-text) = %d, want 12", got)
	}
	if got := cache.GetFloat("numeric-text"); got != 12.75 {
		t.Errorf("GetFloat(numeric-text) = %v, want 12.75", got)
	}
	cache.SetStr("false-text", " N ")
	if cache.GetBool("false-text") {
		t.Error("GetBool(false-text) = true, want false")
	}
	cache.SetStr("truthy-text", "off")
	if !cache.GetBool("truthy-text") {
		t.Error("GetBool(truthy-text) = false, want true")
	}
	cache.SetStr("invalid-number", "not-a-number")
	if got := cache.GetInt("invalid-number"); got != 0 {
		t.Errorf("GetInt(invalid-number) = %d, want 0", got)
	}
	if got := cache.GetFloat("invalid-number"); got != 0 {
		t.Errorf("GetFloat(invalid-number) = %v, want 0", got)
	}

	const objectJSON = `{"ok":true,"score":7}`
	if !cache.SetJsonChecked("json", objectJSON) {
		t.Fatal("SetJsonChecked rejected valid JSON")
	}
	if got := cache.GetStr("json"); got != objectJSON {
		t.Errorf("GetStr(json) = %q, want raw JSON", got)
	}
	if got := cache.GetJson("json"); got != objectJSON {
		t.Errorf("GetJson(json) = %q, want raw JSON", got)
	}
	if !cache.GetBool("json") {
		t.Error("GetBool(json) = false, want true for non-false JSON text")
	}
	if cache.SetJsonChecked("json", `{"broken":}`) {
		t.Error("SetJsonChecked accepted malformed JSON")
	}
	if got := cache.GetJson("json"); got != objectJSON {
		t.Errorf("invalid JSON write changed the prior value: %q", got)
	}
	cache.SetJson("json-array", `[1,2]`)
	if got := cache.GetJson("json-array"); got != `[1,2]` {
		t.Errorf("GetJson(json-array) = %q, want raw array", got)
	}
	if got := cache.GetJson("integer"); got != "" {
		t.Errorf("GetJson(typed integer) = %q, want empty", got)
	}

	dynamic := map[string]any{"name": "Ada", "score": int64(7)}
	if !cache.SetAny("dynamic", dynamic) {
		t.Fatal("SetAny failed")
	}
	if got, ok := cache.GetAny("dynamic"); !ok || !reflect.DeepEqual(got, dynamic) {
		t.Errorf("GetAny(dynamic) = %#v, %v; want original map, true", got, ok)
	}
	if got := cache.GetJson("dynamic"); got != `{"name":"Ada","score":7}` {
		t.Errorf("GetJson(dynamic) = %q, want deterministic JSON", got)
	}
	if got := cache.GetStr("dynamic"); got != `{"name":"Ada","score":7}` {
		t.Errorf("GetStr(dynamic) = %q, want compact dynamic JSON", got)
	}
	if !cache.SetAny("dynamic-string", "hello") {
		t.Fatal("SetAny(dynamic-string) failed")
	}
	if got := cache.GetStr("dynamic-string"); got != "hello" {
		t.Errorf("GetStr(dynamic-string) = %q, want hello", got)
	}
	if got := cache.GetJson("dynamic-string"); got != `"hello"` {
		t.Errorf("GetJson(dynamic-string) = %q, want quoted JSON string", got)
	}
	if !cache.SetAny("dynamic-binary", []byte("hello")) {
		t.Fatal("SetAny(dynamic-binary) failed")
	}
	if got := cache.GetStr("dynamic-binary"); got != "hello" {
		t.Errorf("GetStr(dynamic-binary) = %q, want raw binary text", got)
	}
	if got := cache.GetJson("dynamic-binary"); got != `"aGVsbG8="` {
		t.Errorf("GetJson(dynamic-binary) = %q, want base64 JSON string", got)
	}
	if _, ok := cache.GetAny("string"); ok {
		t.Error("GetAny accepted a typed value")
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

func TestRamCacheDeleteWhere(t *testing.T) {
	cache := NewRamCache(time.Minute, 1)
	defer cache.evictionLogic.Close()

	cache.Set("group:one", int64(1))
	cache.Set("group:two", int64(2))
	cache.Set("other:one", int64(3))

	if got := cache.DeleteWhere(nil); got != 0 {
		t.Fatalf("DeleteWhere(nil) = %d, want 0", got)
	}
	deleted := cache.DeleteWhere(func(key string) bool {
		return key == "group:one" || key == "other:one"
	})
	if deleted != 2 {
		t.Fatalf("DeleteWhere(selected keys) = %d, want 2", deleted)
	}
	for _, key := range []string{"group:one", "other:one"} {
		if got := cache.Get(key); got != nil {
			t.Errorf("Get(%q) after predicate deletion = %#v, want nil", key, got)
		}
	}
	if got := cache.Get("group:two"); got != int64(2) {
		t.Errorf("Get(group:two) = %#v, want 2", got)
	}
	if got := cache.DeleteWhere(func(string) bool { return true }); got != 1 {
		t.Errorf("DeleteWhere(remaining entries) = %d, want 1", got)
	}
}
