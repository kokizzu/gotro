package X

import (
	"runtime"
	"strconv"
	"strings"
	"testing"
	"unsafe"

	"github.com/kokizzu/gotro/A"
)

const (
	goAnyArrayBenchmarkItems           = 250_000
	goAnyArrayBenchmarkReadChecksum    = int64(23_437_878_473)
	goAnyArrayBenchmarkExpectedWireSum = uint64(15_176_392_082)
	goAnyArrayBenchmarkEncodedLength   = 1_722_228
)

func goAnyArrayBenchmarkValue(index int) any {
	switch index % 4 {
	case 0:
		return int64(index)
	case 1:
		return float64(index) + 0.5
	case 2:
		return index%8 == 2
	default:
		return "v:" + strconv.Itoa(index)
	}
}

func buildGoAnyArrayBenchmarkValues() []any {
	values := make([]any, 0, goAnyArrayBenchmarkItems)
	for index := 0; index < goAnyArrayBenchmarkItems; index++ {
		values = append(values, goAnyArrayBenchmarkValue(index))
	}
	return values
}

func verifyGoAnyArrayBenchmarkValues(values []any) (int64, bool) {
	if len(values) != goAnyArrayBenchmarkItems {
		return 0, false
	}
	var checksum int64
	for index, value := range values {
		switch index % 4 {
		case 0:
			got, ok := value.(int64)
			if !ok || got != int64(index) {
				return 0, false
			}
			checksum += got
		case 1:
			got, ok := value.(float64)
			if !ok || got != float64(index)+0.5 {
				return 0, false
			}
			checksum += int64(got)
		case 2:
			got, ok := value.(bool)
			want := index%8 == 2
			if !ok || got != want {
				return 0, false
			}
			if got {
				checksum++
			}
		default:
			got, ok := value.(string)
			if !ok || !strings.HasPrefix(got, "v:") {
				return 0, false
			}
			parsed, err := strconv.Atoi(got[2:])
			if err != nil || parsed != index {
				return 0, false
			}
			checksum += int64(parsed + len(got))
		}
	}
	return checksum, true
}

func goAnyArrayBenchmarkWireChecksum(encoded []byte) uint64 {
	var checksum uint64
	for index, value := range encoded {
		checksum += uint64(value) * uint64(index%251+1)
	}
	return checksum
}

func goAnyArrayBenchmarkStorage(values []any) (slotBytes, stringBytes int) {
	if len(values) == 0 {
		return 0, 0
	}
	slotBytes = len(values) * int(unsafe.Sizeof(values[0]))
	for _, value := range values {
		if text, ok := value.(string); ok {
			stringBytes += len(text)
		}
	}
	return slotBytes, stringBytes
}

func TestAnyArrayBenchmarkWorkload(t *testing.T) {
	values := buildGoAnyArrayBenchmarkValues()
	checksum, ok := verifyGoAnyArrayBenchmarkValues(values)
	if !ok || checksum != goAnyArrayBenchmarkReadChecksum {
		t.Fatal("Go []any benchmark workload failed its typed-value check")
	}
	encoded := A.ToMsgp(values)
	wireChecksum := goAnyArrayBenchmarkWireChecksum(encoded)
	if len(encoded) != goAnyArrayBenchmarkEncodedLength || wireChecksum != goAnyArrayBenchmarkExpectedWireSum {
		t.Fatalf("Go []any benchmark encoding mismatch: len=%d checksum=%d", len(encoded), wireChecksum)
	}
	slots, payload := goAnyArrayBenchmarkStorage(values)
	t.Logf("GO any.array reference items=%d read_checksum=%d wire_checksum=%d encoded_len=%d slot_bytes=%d string_bytes=%d", len(values), checksum, wireChecksum, len(encoded), slots, payload)
}

func BenchmarkGoAnyArrayBuildRead(b *testing.B) {
	b.ReportAllocs()
	var checksum int64
	var slots, payload int
	for range b.N {
		values := buildGoAnyArrayBenchmarkValues()
		var ok bool
		checksum, ok = verifyGoAnyArrayBenchmarkValues(values)
		if !ok {
			b.Fatal("Go []any benchmark workload failed its typed-value check")
		}
		b.StopTimer()
		slots, payload = goAnyArrayBenchmarkStorage(values)
		runtime.KeepAlive(values)
		b.StartTimer()
	}
	b.StopTimer()
	b.ReportMetric(float64(checksum), "read-sum/op")
	b.ReportMetric(float64(slots), "slot-B/op")
	b.ReportMetric(float64(payload), "string-B/op")
}

func BenchmarkGoAnyArrayBuildEncode(b *testing.B) {
	b.ReportAllocs()
	var wireChecksum uint64
	var wireBytes int
	var slots, payload int
	for range b.N {
		values := buildGoAnyArrayBenchmarkValues()
		encoded := A.ToMsgp(values)
		if len(encoded) == 0 {
			b.Fatal("Go []any benchmark workload produced an empty MessagePack array")
		}
		wireChecksum = goAnyArrayBenchmarkWireChecksum(encoded)
		wireBytes = len(encoded)
		b.StopTimer()
		slots, payload = goAnyArrayBenchmarkStorage(values)
		runtime.KeepAlive(values)
		runtime.KeepAlive(encoded)
		b.StartTimer()
	}
	b.StopTimer()
	b.ReportMetric(float64(wireChecksum), "wire-sum/op")
	b.ReportMetric(float64(wireBytes), "wire-B/op")
	b.ReportMetric(float64(slots), "slot-B/op")
	b.ReportMetric(float64(payload), "string-B/op")
}
