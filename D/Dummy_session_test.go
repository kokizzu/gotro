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
