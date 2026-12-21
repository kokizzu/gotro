package D

import (
	"reflect"
	"sync"
	"testing"

	"github.com/kokizzu/gotro/M"
	"github.com/kokizzu/gotro/T"
)

func TestDummySessionProduct(t *testing.T) {
	if got := NewDummy().Product(); got != DUMMY {
		t.Fatalf("Product() = %q, want %q", got, DUMMY)
	}
}

func TestDummySessionSetIntPersists(t *testing.T) {
	sess := NewDummy()
	sess.SetInt("count", 42)

	if got := sess.GetInt("count"); got != 42 {
		t.Fatalf("GetInt after SetInt = %d, want 42", got)
	}
	if got := sess.GetVal("missing"); got != nil {
		t.Fatalf("GetVal for missing key = %#v, want nil", got)
	}
}

func TestDummySessionTypedHelpers(t *testing.T) {
	sess := NewDummy()

	sess.SetVal("set-val-string", "direct")
	sess.SetVal("set-val-int", int64(23))
	sess.SetVal("set-val-float", 1.5)
	sess.SetVal("set-val-bool", true)
	if sess.GetStr("set-val-string") != "direct" || sess.GetInt("set-val-int") != 23 ||
		sess.GetFloat("set-val-float") != 1.5 || !sess.GetBool("set-val-bool") {
		t.Fatal("SetVal scalar values did not round-trip through typed getters")
	}
	sess.FadeVal("fade-val-string", "temporary", 60)
	sess.FadeVal("fade-val-int", int64(17), 60)
	sess.FadeVal("fade-val-float", 2.5, 60)
	sess.FadeVal("fade-val-bool", true, 60)
	if sess.GetStr("fade-val-string") != "temporary" || sess.GetInt("fade-val-int") != 17 ||
		sess.GetFloat("fade-val-float") != 2.5 || !sess.GetBool("fade-val-bool") {
		t.Fatal("FadeVal scalar values did not round-trip through typed getters")
	}

	sess.SetFloat("ratio", 1.25)
	if got := sess.GetFloat("ratio"); got != 1.25 {
		t.Fatalf("GetFloat after SetFloat = %v, want 1.25", got)
	}
	sess.SetBool("active", true)
	if got := sess.GetBool("active"); !got {
		t.Fatal("GetBool after SetBool = false, want true")
	}
	sess.SetVal("integer", int64(7))
	if got := sess.GetFloat("integer"); got != 7 {
		t.Fatalf("GetFloat from integer = %v, want 7", got)
	}
	sess.SetVal("false-text", "false")
	if got := sess.GetBool("false-text"); got {
		t.Fatal("GetBool from false text = true, want false")
	}
	sess.SetStr("whitespace-int", " 12 ")
	if got := sess.GetInt("whitespace-int"); got != 0 {
		t.Fatalf("GetInt from whitespace-padded text = %d, want 0 like X.ToI", got)
	}
	sess.SetStr("whitespace-float", " 1.25 ")
	if got := sess.GetFloat("whitespace-float"); got != 0 {
		t.Fatalf("GetFloat from whitespace-padded text = %v, want 0 like X.ToF", got)
	}
	sess.SetStr("numeric-float-text", "1.25")
	if got := sess.GetInt("numeric-float-text"); got != 1 {
		t.Fatalf("GetInt from float text = %d, want truncation to 1", got)
	}
	sess.FadeFloat("temporary-ratio", 2.5, 60)
	if got := sess.GetFloat("temporary-ratio"); got != 2.5 || sess.Expiry("temporary-ratio") <= 0 {
		t.Fatalf("faded float = %v with expiry %d, want 2.5 and positive TTL", got, sess.Expiry("temporary-ratio"))
	}
	sess.FadeBool("temporary-flag", false, 60)
	if got := sess.GetBool("temporary-flag"); got || sess.Expiry("temporary-flag") <= 0 {
		t.Fatalf("faded bool = %v with expiry %d, want false and positive TTL", got, sess.Expiry("temporary-flag"))
	}

	payload := &struct{ Value string }{Value: "persistent"}
	sess.SetVal("arbitrary", payload)
	if got := sess.GetVal("arbitrary"); got != payload {
		t.Fatalf("GetVal after SetVal = %#v, want original payload %#v", got, payload)
	}
}

func TestDummySessionAnyHelpers(t *testing.T) {
	sess := NewDummy()
	dynamic := map[string]any{"name": "Ada", "score": int64(7)}
	if !sess.SetAny("dynamic", dynamic) {
		t.Fatal("SetAny failed")
	}
	if got, ok := sess.GetAny("dynamic"); !ok || !reflect.DeepEqual(got, dynamic) {
		t.Fatalf("GetAny(dynamic) = %#v, %v; want original map, true", got, ok)
	}
	if got := sess.GetVal("dynamic"); !reflect.DeepEqual(got, dynamic) {
		t.Fatalf("GetVal(dynamic) = %#v, want original map", got)
	}
	if _, ok := sess.GetAny("missing"); ok {
		t.Fatal("GetAny accepted a missing key")
	}
	sess.SetStr("typed", "value")
	if _, ok := sess.GetAny("typed"); ok {
		t.Fatal("GetAny accepted a typed string value")
	}

	if !sess.SetAny("nil", nil) {
		t.Fatal("SetAny(nil) failed")
	}
	if got, ok := sess.GetAny("nil"); !ok || got != nil {
		t.Fatalf("GetAny(nil) = %#v, %v; want nil, true", got, ok)
	}

	if !sess.FadeAny("temporary", int64(11), 60) {
		t.Fatal("FadeAny failed")
	}
	if got, ok := sess.GetAny("temporary"); !ok || got != int64(11) || sess.Expiry("temporary") <= 0 {
		t.Fatalf("GetAny(temporary) = %#v, %v with expiry %d", got, ok, sess.Expiry("temporary"))
	}
	if !sess.FadeAny("instant", "expired", 0) {
		t.Fatal("FadeAny with a zero TTL failed")
	}
	if _, ok := sess.GetAny("instant"); ok {
		t.Fatal("GetAny accepted a zero-TTL value")
	}
	sess.Pool.Set("expired-any", DummyRecord{Value: dummyAnyValue{value: "expired"}, ExpiredAt: T.Epoch() - 1})
	if _, ok := sess.GetAny("expired-any"); ok {
		t.Fatal("GetAny accepted an expired value")
	}

	if !sess.SetAny("increment", int64(5)) || sess.Inc("increment") != 6 {
		t.Fatal("Inc did not convert an explicitly dynamic integer")
	}
	if _, ok := sess.GetAny("increment"); ok {
		t.Fatal("Inc left the result marked as an explicit dynamic value")
	}
}

func TestDummySessionJSONHelpers(t *testing.T) {
	sess := NewDummy()
	const objectJSON = `{"name":"Ada","score":7}`
	if !sess.SetJsonChecked("document", objectJSON) {
		t.Fatal("SetJsonChecked rejected valid JSON")
	}
	if got := sess.GetJson("document"); got != objectJSON {
		t.Fatalf("GetJson(document) = %q, want original JSON", got)
	}
	if got := sess.GetStr("document"); got != objectJSON {
		t.Fatalf("GetStr(document) = %q, want original JSON", got)
	}
	if _, ok := sess.GetAny("document"); ok {
		t.Fatal("GetAny accepted a typed JSON value")
	}
	if sess.SetJsonChecked("document", `{"broken":}`) {
		t.Fatal("SetJsonChecked accepted malformed JSON")
	}
	if got := sess.GetJson("document"); got != objectJSON {
		t.Fatalf("invalid JSON changed the existing value: %q", got)
	}
	if sess.SetJsonChecked("invalid", `{"broken":}`) || sess.GetJson("invalid") != "" {
		t.Fatal("SetJsonChecked stored malformed JSON")
	}
	sess.SetJson("array", `[1,2]`)
	if got := sess.GetJson("array"); got != `[1,2]` {
		t.Fatalf("GetJson(array) = %q, want original array JSON", got)
	}
	if got := sess.GetJson("missing"); got != "" {
		t.Fatalf("GetJson(missing) = %q, want empty", got)
	}
	sess.SetStr("typed-string", "hello")
	if got := sess.GetJson("typed-string"); got != "" {
		t.Fatalf("GetJson(typed string) = %q, want empty", got)
	}

	if !sess.SetAny("dynamic", map[string]any{"name": "Ada", "score": int64(7)}) {
		t.Fatal("SetAny(dynamic) failed")
	}
	if got := sess.GetJson("dynamic"); got != objectJSON {
		t.Fatalf("GetJson(dynamic) = %q, want compact JSON", got)
	}
	if !sess.SetAny("dynamic-string", "hello") || sess.GetJson("dynamic-string") != `"hello"` {
		t.Fatalf("GetJson(dynamic-string) = %q, want quoted JSON string", sess.GetJson("dynamic-string"))
	}

	if !sess.FadeJson("temporary-json", objectJSON, 60) {
		t.Fatal("FadeJson rejected valid JSON")
	}
	if got := sess.GetJson("temporary-json"); got != objectJSON || sess.Expiry("temporary-json") <= 0 {
		t.Fatalf("GetJson(temporary-json) = %q with expiry %d", got, sess.Expiry("temporary-json"))
	}
	if sess.FadeJson("temporary-json", `{"broken":}`, 60) || sess.GetJson("temporary-json") != objectJSON {
		t.Fatal("invalid FadeJson replaced the existing value")
	}
	if !sess.FadeJson("instant-json", `null`, 0) || sess.GetJson("instant-json") != "" {
		t.Fatal("zero-TTL FadeJson did not expire immediately")
	}
	if !sess.SetJsonChecked("integer-json", `5`) || sess.Inc("integer-json") != 6 {
		t.Fatal("Inc did not convert a JSON integer value")
	}
}

func TestDummySessionMSXHelpers(t *testing.T) {
	sess := NewDummy()
	value := M.SX{
		"name": "Ada",
		"nested": map[string]any{
			"active": true,
		},
	}
	sess.SetMSX("profile", value)
	if got := sess.GetMSX("profile"); !reflect.DeepEqual(got, value) {
		t.Fatalf("GetMSX(profile) = %#v, want %#v", got, value)
	}
	sess.FadeMSX("temporary-profile", value, 60)
	if got := sess.GetMSX("temporary-profile"); !reflect.DeepEqual(got, value) || sess.Expiry("temporary-profile") <= 0 {
		t.Fatalf("GetMSX(temporary-profile) = %#v with expiry %d", got, sess.Expiry("temporary-profile"))
	}
	if !sess.SetAny("dynamic-msx", value) {
		t.Fatal("SetAny(M.SX) failed")
	}
	if got := sess.GetMSX("dynamic-msx"); !reflect.DeepEqual(got, value) {
		t.Fatalf("GetMSX(SetAny(M.SX)) = %#v, want %#v", got, value)
	}

	sess.SetStr("not-msx", "text")
	if got := sess.GetMSX("not-msx"); len(got) != 0 {
		t.Fatalf("GetMSX(non-map) = %#v, want empty", got)
	}
	if got := sess.GetMSX("missing"); len(got) != 0 {
		t.Fatalf("GetMSX(missing) = %#v, want empty", got)
	}

	sess.SetMSX("nil-msx", nil)
	if got := sess.GetMSX("nil-msx"); got != nil {
		t.Fatalf("GetMSX(nil) = %#v, want nil", got)
	}
}

func TestDummySessionExpiry(t *testing.T) {
	sess := NewDummy()
	sess.FadeInt("temporary", 9, 10)
	if got := sess.GetInt("temporary"); got != 9 {
		t.Fatalf("GetInt for unexpired value = %d, want 9", got)
	}
	if got := sess.Expiry("temporary"); got <= 0 {
		t.Fatalf("Expiry for unexpired value = %d, want positive seconds", got)
	}

	sess.Pool.Set("expired", DummyRecord{Value: int64(10), ExpiredAt: T.Epoch() - 10})
	if got := sess.GetVal("expired"); got != nil {
		t.Fatalf("GetVal for expired value = %#v, want nil", got)
	}
	if got := sess.Expiry("expired"); got > -10 {
		t.Fatalf("Expiry for expired value = %d, want at most -10 seconds", got)
	}
	if got := sess.Pool.Get("expired"); got == nil {
		t.Fatal("expired value was removed from the pool; Go retains it until overwritten or deleted")
	}
}

func TestDummySessionDeleteAndClearAll(t *testing.T) {
	sess := NewDummy()
	sess.SetStr("delete-alias", "first")
	sess.Delete("delete-alias")
	if got := sess.GetVal("delete-alias"); got != nil {
		t.Fatalf("GetVal after Delete = %#v, want nil", got)
	}

	sess.SetStr("del", "second")
	sess.Del("del")
	if got := sess.GetVal("del"); got != nil {
		t.Fatalf("GetVal after Del = %#v, want nil", got)
	}

	sess.SetStr("live", "value")
	sess.FadeInt("expired", 7, -10)
	if got := sess.Expiry("expired"); got >= 0 {
		t.Fatalf("Expiry for expired record = %d, want negative before ClearAll", got)
	}
	sess.ClearAll()
	if got := sess.Pool.Len(); got != 0 {
		t.Fatalf("Pool.Len after ClearAll = %d, want 0", got)
	}
	for _, key := range []string{"live", "expired"} {
		if got := sess.GetVal(key); got != nil {
			t.Errorf("GetVal(%q) after ClearAll = %#v, want nil", key, got)
		}
	}
}

func TestDummySessionIncConcurrent(t *testing.T) {
	const goroutines = 32
	const incrementsPerGoroutine = 1000
	total := goroutines * incrementsPerGoroutine
	sess := NewDummy()
	values := make(chan int64, total)

	var workers sync.WaitGroup
	workers.Add(goroutines)
	for range goroutines {
		go func() {
			defer workers.Done()
			for range incrementsPerGoroutine {
				values <- sess.Inc("count")
			}
		}()
	}
	workers.Wait()
	close(values)

	seen := make([]bool, total+1)
	for value := range values {
		if value < 1 || value > int64(total) {
			t.Fatalf("Inc returned %d, want value in [1, %d]", value, total)
		}
		if seen[value] {
			t.Fatalf("Inc returned duplicate value %d", value)
		}
		seen[value] = true
	}
	for value := 1; value <= total; value++ {
		if !seen[value] {
			t.Fatalf("Inc did not return value %d", value)
		}
	}
	if got := sess.GetInt("count"); got != int64(total) {
		t.Fatalf("final count = %d, want %d", got, total)
	}
}
