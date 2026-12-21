package S

import (
	"sync/atomic"
	"time"

	"github.com/kokizzu/rand"
	"golang.org/x/exp/constraints"

	"github.com/kokizzu/gotro/L"
)

type int64orUint64 interface {
	~int64 | ~uint64
}

const i2c_cb63 = `-0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ_abcdefghijklmnopqrstuvwxyz`

const MaxStrLenCB63 = 11

var c2i_cb63 map[rune]int64
var ModCB63 []uint64
var atom int64

func init() {
	c2i_cb63 = map[rune]int64{}
	for i, ch := range i2c_cb63 {
		c2i_cb63[ch] = int64(i)
	}
	ModCB63 = []uint64{0}
	mod := uint64(1)
	for i := 1; i < MaxStrLenCB63; i++ {
		mod *= 64
		ModCB63 = append(ModCB63, mod)
	}
	ModCB63 = append(ModCB63, 9223372036854775808)
	atom = time.Now().UnixNano()
}

// EncodeCB63 convert integer to custom base-63 encoding that lexicographically correct, positive integer only
//
//	0       -
//	1..10   0..9
//	11..36  A..Z
//	37      _
//	38..63  a..z
//	S.EncodeCB63(11,1) // `A`
//	S.EncodeCB63(1,3) // `--0`
func EncodeCB63[T int64orUint64, L constraints.Integer](id T, minLen L) string {
	if minLen < 1 {
		minLen = 1
	}
	str := make([]byte, 0, 12)
	for id > 0 {
		mod := rune(id % 64)
		str = append(str, i2c_cb63[mod])
		id /= 64
	}
	for L(len(str)) < minLen {
		str = append(str, i2c_cb63[0])
	}
	l := len(str)
	for i, j := 0, l-1; i < l/2; i, j = i+1, j-1 {
		str[i], str[j] = str[j], str[i]
	}
	return string(str)
}

// EncodeCB63Int64 is the signed-int64 convenience form of EncodeCB63.
// Negative values encode as zero, matching EncodeCB63's existing behavior.
func EncodeCB63Int64(id int64, minLen int64) string {
	return EncodeCB63(id, minLen)
}

// DecodeCB63 convert custom base-63 encoding to int64
//
//	S.DecodeCB63(`--0`) // 1, true
//	S.DecodeCB64(`(*&#$`) // 0, false
func DecodeCB63[T int64orUint64](str string) (T, bool) {
	res := T(0)
	for _, ch := range str {
		res *= 64
		val, ok := c2i_cb63[ch]
		if L.CheckIf(!ok, `Invalid character for CB63: `+string(ch)) {
			return 0, false
		}
		res += T(val)
	}
	return res, true
}

// DecodeCB63Int64 is the signed-int64 convenience form of DecodeCB63. Values
// above MaxInt64 preserve Go's two's-complement conversion behavior.
func DecodeCB63Int64(str string) (int64, bool) {
	return DecodeCB63[int64](str)
}

// RandomCB63 random CB63 n-times, the result is n*MaxStrLenCB63 bytes
func RandomCB63[T constraints.Integer](len T) string {
	if len == 1 {
		return EncodeCB63(rand.Uint64(), MaxStrLenCB63)
	}
	res := ``
	for z := T(0); z < len-1; z++ {
		res += EncodeCB63(rand.Uint64(), MaxStrLenCB63)
	}
	now := atomic.AddInt64(&atom, 1)
	res += EncodeCB63(now, MaxStrLenCB63)
	return res
}

// CB63Generator stores the monotonic suffix state used by RandomCB63 when it
// emits multiple chunks. Callers must serialize access to one generator.
type CB63Generator struct {
	counter int64
}

// InitCB63Generator seeds a generator from the nanosecond clock. An optional
// initial counter gives deterministic behavior for tests or caller-managed
// sequences; negative explicit seeds are clamped to zero.
func InitCB63Generator(generator *CB63Generator, initialCounter ...int64) {
	if generator == nil {
		return
	}
	if len(initialCounter) > 1 {
		panic("InitCB63Generator accepts at most one initial counter")
	}
	if len(initialCounter) == 1 {
		generator.counter = initialCounter[0]
		if generator.counter < 0 {
			generator.counter = 0
		}
		return
	}
	generator.counter = time.Now().UnixNano()
}

// RandomCB63WithGenerator matches RandomCB63's chunk count and uniqueness
// suffix behavior while keeping the suffix counter with the caller. A nil
// generator falls back to the process-global RandomCB63 implementation.
func RandomCB63WithGenerator(generator *CB63Generator, count int64) string {
	if generator == nil {
		return RandomCB63(count)
	}
	if count == 1 {
		return RandomCB63(1)
	}
	chunks := count
	if chunks < 1 {
		chunks = 1
	}
	result := make([]byte, 0)
	for index := int64(0); index < chunks-1; index++ {
		result = append(result, EncodeCB63(rand.Uint64(), MaxStrLenCB63)...)
	}
	generator.counter++
	result = append(result, EncodeCB63(generator.counter, MaxStrLenCB63)...)
	return string(result)
}
