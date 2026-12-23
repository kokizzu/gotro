package X

import "testing"

const (
	goAnyArraySetBenchmarkItems = 100_000
)

func BenchmarkGoAnyArrayScalarSet(b *testing.B) {
	itemCount := goAnyArraySetBenchmarkItems
	if b.N > itemCount {
		itemCount = b.N
	}
	values := make([]any, itemCount)
	for index := range values {
		values[index] = int64(index)
	}
	b.ReportAllocs()
	b.ResetTimer()
	for operation := 0; operation < b.N; operation++ {
		values[operation] = int64(operation + 1_000)
	}
	b.StopTimer()
	for index := 0; index < b.N; index++ {
		if got, ok := values[index].(int64); !ok || got != int64(index+1_000) {
			b.Fatalf("Go []any scalar at %d = %#v, want %d", index, values[index], index+1_000)
		}
	}
}
