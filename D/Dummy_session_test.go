package D

import (
	"sync"
	"testing"

	"github.com/kokizzu/gotro/T"
)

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
