package S

import (
	"encoding/json"
	"fmt"
	"math"
	"reflect"
	"strings"
	"testing"

	"github.com/kokizzu/json5b/encoding/json5b"
	"github.com/vmihailenco/msgpack/v5"
	"github.com/zeebo/assert"

	"github.com/kokizzu/gotro/L"
)

// Testing positive case function EqualsIgnoreCase //
func TestPositiveEqualsIgnoreCaseFunc(t *testing.T) {
	firstInput := "Bola"
	secondInput := "bola"

	result := EqualsIgnoreCase(firstInput, secondInput)

	if !result {
		t.Errorf(`%s %s should equal`, firstInput, secondInput)
	}
}

// Testing negative case function EqualsIgnoreCase //
func TestNegativeEqualsIgnoreCaseFunc(t *testing.T) {
	firstInput := "Bola"
	secondInput := "balon"

	result := EqualsIgnoreCase(firstInput, secondInput)

	if result {
		t.Errorf(`%s %s should not equal`, firstInput, secondInput)
	}
}

func TestEqualsIgnoreCaseUnicodeParity(t *testing.T) {
	cases := []struct {
		name  string
		left  string
		right string
		want  bool
	}{
		{name: "final sigma is not lowered to sigma", left: "Σ", right: "ς", want: false},
		{name: "word-final sigma remains distinct under simple lowercase", left: "ΟΣ", right: "ος", want: false},
		{name: "kelvin sign lowers to k", left: "K", right: "k", want: true},
		{name: "long s stays distinct", left: "ſ", right: "s", want: false},
		{name: "supplementary cased rune", left: "𐐀", right: "𐐨", want: true},
		{name: "dotted capital i simple lowercase", left: "İ", right: "i", want: true},
		{name: "lowercase does not expand sharp s", left: "ß", right: "ss", want: false},
		{name: "invalid UTF-8 maps to replacement rune", left: string([]byte{0xff}), right: "�", want: true},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			if got := EqualsIgnoreCase(tc.left, tc.right); got != tc.want {
				t.Fatalf("EqualsIgnoreCase(%q, %q) = %t, want %t", tc.left, tc.right, got, tc.want)
			}
		})
	}
}

func TestEqualsSimpleFoldUnicodeParity(t *testing.T) {
	cases := []struct {
		name  string
		left  string
		right string
		want  bool
	}{
		{name: "final sigma folds with capital sigma", left: "Σ", right: "ς", want: true},
		{name: "Kelvin sign folds with ASCII k", left: "K", right: "k", want: true},
		{name: "long s folds with ASCII s", left: "ſ", right: "s", want: true},
		{name: "micro sign folds with Greek mu", left: "µ", right: "Μ", want: true},
		{name: "supplementary cased rune", left: "𐐀", right: "𐐨", want: true},
		{name: "simple folding does not expand sharp s", left: "ß", right: "ss", want: false},
		{name: "invalid UTF-8 maps to replacement rune", left: string([]byte{0xff}), right: "�", want: true},
		{name: "empty strings", left: "", right: "", want: true},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			if want := strings.EqualFold(tc.left, tc.right); want != tc.want {
				t.Fatalf("strings.EqualFold(%q, %q) = %t, want %t", tc.left, tc.right, want, tc.want)
			}
			if got := EqualsSimpleFold(tc.left, tc.right); got != tc.want {
				t.Fatalf("EqualsSimpleFold(%q, %q) = %t, want %t", tc.left, tc.right, got, tc.want)
			}
		})
	}
}

func TestMidFunction(t *testing.T) {
	text := "ABCDE"
	L.Print(`1` + Mid(text, -1, 1))
	L.Print(`2` + Mid(text, 0, -1))
	L.Print(`3` + Mid(text, 3, 1))
	L.Print(`4` + Mid(text, 4, 5))
	L.Print(`5` + Mid(text, 6, 1))
	L.Print(`6` + Mid(text, 2, 3))
}

func TestMsgpToMap(t *testing.T) {
	map0 := map[string]any{"a": 1, "b": 2}
	msgpStr, _ := msgpack.Marshal(map0)
	map1 := MsgpToMap(msgpStr)
	assert.Equal(t, fmt.Sprint(map0), fmt.Sprint(map1))
}

func TestStringMapDecodersAcceptNullRoots(t *testing.T) {
	if got := JsonToStrStrMap(" \n null\t"); got != nil {
		t.Fatalf("JSON null map should decode as nil: %#v", got)
	}
	if got := MsgpToStrStrMap([]byte{0xC0}); got != nil {
		t.Fatalf("MessagePack nil map should decode as nil: %#v", got)
	}
}

func TestJSONDuplicateMapKeysKeepLastValue(t *testing.T) {
	got, ok := JsonAsMap(`{"count":1,"count":2}`)
	if !ok {
		t.Fatal("JSON object with duplicate map keys should decode")
	}
	if count, ok := got["count"].(float64); !ok || count != 2 {
		t.Fatalf("JSON duplicate map key should keep its last value: %#v", got["count"])
	}
}

func TestMessagePackStringDecodersAcceptNilAndBinary(t *testing.T) {
	array := []byte{0x94, 0xC0, 0xC4, 0x01, 'a', 0xC5, 0, 1, 'b', 0xC6, 0, 0, 0, 1, 'c'}
	if got, ok := MsgpAsStrArr(array); !ok || !reflect.DeepEqual(got, []string{"", "a", "b", "c"}) {
		t.Fatalf("MessagePack nil/binary string array mismatch: %#v, %v", got, ok)
	}
	stringMap := []byte{0x81, 0xC4, 0x01, 'k', 0xC0}
	if got := MsgpToStrStrMap(stringMap); !reflect.DeepEqual(got, map[string]string{"k": ""}) {
		t.Fatalf("MessagePack binary-key/nil-value string map mismatch: %#v", got)
	}
}

func TestMessagePackNilTypedValuesUseZeroValues(t *testing.T) {
	if got, ok := MsgpAsIntArr([]byte{0x92, 0xC0, 0x01}); !ok || !reflect.DeepEqual(got, []int64{0, 1}) {
		t.Fatalf("MessagePack nil integer-array element mismatch: %#v, %v", got, ok)
	}
	if got, ok := MsgpAsFloatArr([]byte{0x92, 0xC0, 0xCA, 0x3F, 0xC0, 0, 0}); !ok || !reflect.DeepEqual(got, []float64{0, 1.5}) {
		t.Fatalf("MessagePack nil float-array element mismatch: %#v, %v", got, ok)
	}
	const nilMap = "\x81\xA3nil\xC0"
	var ints map[string]int64
	if err := msgpack.Unmarshal([]byte(nilMap), &ints); err != nil || ints["nil"] != 0 {
		t.Fatalf("MessagePack nil integer-map value mismatch: %#v, %v", ints, err)
	}
	var floats map[string]float64
	if err := msgpack.Unmarshal([]byte(nilMap), &floats); err != nil || floats["nil"] != 0 {
		t.Fatalf("MessagePack nil float-map value mismatch: %#v, %v", floats, err)
	}
	var uints map[string]uint64
	if err := msgpack.Unmarshal([]byte(nilMap), &uints); err != nil || uints["nil"] != 0 {
		t.Fatalf("MessagePack nil unsigned-map value mismatch: %#v, %v", uints, err)
	}
	var bools map[string]bool
	if err := msgpack.Unmarshal([]byte(nilMap), &bools); err != nil || bools["nil"] {
		t.Fatalf("MessagePack nil bool-map value mismatch: %#v, %v", bools, err)
	}
	var nilRoot map[string]int64
	if err := msgpack.Unmarshal([]byte{0xC0}, &nilRoot); err != nil || nilRoot != nil {
		t.Fatalf("MessagePack nil map root mismatch: %#v, %v", nilRoot, err)
	}
}

func TestMessagePackIntegerCoercionWrapsAt64Bits(t *testing.T) {
	largeUnsigned := []byte{0x91, 0xCF, 0x80, 0, 0, 0, 0, 0, 0, 0}
	if got, ok := MsgpAsIntArr(largeUnsigned); !ok || !reflect.DeepEqual(got, []int64{-1 << 63}) {
		t.Fatalf("MessagePack uint64-to-int64 wrap mismatch: %#v, %v", got, ok)
	}
	if got, ok := MsgpAsFloatArr(largeUnsigned); !ok || !reflect.DeepEqual(got, []float64{float64(-1 << 63)}) {
		t.Fatalf("MessagePack uint64-to-float64 coercion mismatch: %#v, %v", got, ok)
	}
	var uints map[string]uint64
	negativeFixedInt := []byte{0x81, 0xA1, 'x', 0xFF}
	if err := msgpack.Unmarshal(negativeFixedInt, &uints); err != nil || uints["x"] != ^uint64(0) {
		t.Fatalf("MessagePack negative-to-uint64 wrap mismatch: %#v, %v", uints, err)
	}
}

func TestMessagePackStringMapKeyCoercionAndDuplicateKeys(t *testing.T) {
	encoded := []byte{
		0x84,
		0xC4, 0x01, 'k', 0x01, // binary keys decode to Go strings
		0xC0, 0x02, // nil keys decode to the empty string
		0xA1, 'x', 0x01,
		0xA1, 'x', 0x02, // the final duplicate wins
	}
	got, ok := MsgpAsMap(encoded)
	if !ok || len(got) != 3 || fmt.Sprint(got["k"]) != "1" || fmt.Sprint(got[""]) != "2" || fmt.Sprint(got["x"]) != "2" {
		t.Fatalf("MessagePack Go string-key coercion mismatch: %#v, %v", got, ok)
	}

	var objects []map[string]any
	if err := msgpack.Unmarshal([]byte{0x91, 0x81, 0xC4, 0x01, 'k', 0x01}, &objects); err != nil || len(objects) != 1 || fmt.Sprint(objects[0]["k"]) != "1" {
		t.Fatalf("MessagePack binary map key in object array mismatch: %#v, %v", objects, err)
	}
	if got, ok := MsgpAsMap([]byte{0x81, 0xA1, 'a', 0x01, 0x00}); !ok || fmt.Sprint(got["a"]) != "1" {
		t.Fatalf("MessagePack map unmarshal should consume the first value: %#v, %v", got, ok)
	}
	if got, ok := MsgpAsArr([]byte{0x91, 0x01, 0xC0}); !ok || len(got) != 1 || fmt.Sprint(got[0]) != "1" {
		t.Fatalf("MessagePack array unmarshal should consume the first value: %#v, %v", got, ok)
	}
	objects = nil
	if err := msgpack.Unmarshal([]byte{0x91, 0x81, 0xA1, 'k', 0x01, 0xC0}, &objects); err != nil || len(objects) != 1 || fmt.Sprint(objects[0]["k"]) != "1" {
		t.Fatalf("MessagePack object-array unmarshal should consume the first value: %#v, %v", objects, err)
	}
}

func TestJSONStringDecodersAcceptNullValues(t *testing.T) {
	if got := JsonToStrStrMap(`{"nil":null,"text":"value"}`); !reflect.DeepEqual(got, map[string]string{"nil": "", "text": "value"}) {
		t.Fatalf("JSON null string-map value mismatch: %#v", got)
	}
	if got, ok := JsonAsStrArr(`[null,"value"]`); !ok || !reflect.DeepEqual(got, []string{"", "value"}) {
		t.Fatalf("JSON null string-array element mismatch: %#v, %v", got, ok)
	}
	if got, ok := JsonAsIntArr(`[null,7]`); !ok || !reflect.DeepEqual(got, []int64{0, 7}) {
		t.Fatalf("JSON null integer-array element mismatch: %#v, %v", got, ok)
	}
	if got, ok := JsonAsFloatArr(`[null,1.5]`); !ok || !reflect.DeepEqual(got, []float64{0, 1.5}) {
		t.Fatalf("JSON null float-array element mismatch: %#v, %v", got, ok)
	}
}

func TestJSONUnicodeStringDecodingCompatibility(t *testing.T) {
	got, ok := JsonAsStrArr(`["\ud800","\udc00","\ud83d\ude00"]`)
	if !ok || !reflect.DeepEqual(got, []string{"\uFFFD", "\uFFFD", "😀"}) {
		t.Fatalf("unpaired JSON surrogate decoding mismatch: %#v, %v", got, ok)
	}
	gotMap, ok := JsonAsMap(`{"\ud800":"\udc00","emoji":"\ud83d\ude00"}`)
	wantMap := map[string]any{"\uFFFD": "\uFFFD", "emoji": "😀"}
	if !ok || !reflect.DeepEqual(gotMap, wantMap) {
		t.Fatalf("JSON object Unicode decoding mismatch: %#v, %v", gotMap, ok)
	}
	if got := JsonToStrStrMap(`{"\ud800":"\udc00","emoji":"\ud83d\ude00"}`); !reflect.DeepEqual(got, map[string]string{"\uFFFD": "\uFFFD", "emoji": "😀"}) {
		t.Fatalf("typed JSON object Unicode decoding mismatch: %#v", got)
	}
	if got := JsonToStrArr(`["\ud800","\udc00","\ud83d\ude00"]`); !reflect.DeepEqual(got, []string{"\uFFFD", "\uFFFD", "😀"}) {
		t.Fatalf("JSON5 Unicode decoding mismatch: %#v", got)
	}

	invalidUTF8 := string([]byte{'[', '"', 0xff, '"', ']'})
	got, ok = JsonAsStrArr(invalidUTF8)
	if !ok || !reflect.DeepEqual(got, []string{"\uFFFD"}) {
		t.Fatalf("invalid UTF-8 JSON string decoding mismatch: %#v, %v", got, ok)
	}
	invalidUTF8Object := string([]byte{'{', '"', 0xff, '"', ':', '"', 0xfe, '"', '}'})
	gotMap, ok = JsonAsMap(invalidUTF8Object)
	if !ok || !reflect.DeepEqual(gotMap, map[string]any{"\uFFFD": "\uFFFD"}) {
		t.Fatalf("invalid UTF-8 JSON object decoding mismatch: %#v, %v", gotMap, ok)
	}
	if got := JsonToStrStrMap(invalidUTF8Object); !reflect.DeepEqual(got, map[string]string{"\uFFFD": "\uFFFD"}) {
		t.Fatalf("typed invalid UTF-8 JSON object decoding mismatch: %#v", got)
	}
	invalidUTF8JSON5 := string([]byte{'[', '\'', 0xff, '\'', ']'})
	if got := JsonToStrArr(invalidUTF8JSON5); !reflect.DeepEqual(got, []string{"\uFFFD"}) {
		t.Fatalf("invalid UTF-8 JSON5 string decoding mismatch: %#v", got)
	}
}

func TestJSONNumericArrayBoundaries(t *testing.T) {
	gotInts, ok := JsonAsIntArr(`[-9223372036854775808,9223372036854775807]`)
	if !ok || !reflect.DeepEqual(gotInts, []int64{math.MinInt64, math.MaxInt64}) {
		t.Fatalf("JSON int64 boundary mismatch: %#v, %v", gotInts, ok)
	}
	for _, input := range []string{
		`[9223372036854775808]`,
		`[-9223372036854775809]`,
		`[1.0]`,
		`[1e0]`,
		`[01]`,
	} {
		if got, ok := JsonAsIntArr(input); ok {
			t.Errorf("JsonAsIntArr(%q) unexpectedly succeeded with %#v", input, got)
		}
	}

	gotFloats, ok := JsonAsFloatArr(`[-0,1e+03,1e-324,1.7976931348623157e308]`)
	if !ok || len(gotFloats) != 4 || !math.Signbit(gotFloats[0]) || gotFloats[1] != 1000 ||
		gotFloats[2] != 0 || gotFloats[3] != math.MaxFloat64 {
		t.Fatalf("JSON float boundary mismatch: %#v, %v", gotFloats, ok)
	}
	gotFloats, ok = JsonAsFloatArr(`[-1e-324,-4.9406564584124654e-324,2.2250738585072014e-308,9007199254740993,9007199254740995,1.00000000000000011102230246251565404236316680908203125]`)
	if !ok || len(gotFloats) != 6 || !math.Signbit(gotFloats[0]) || gotFloats[0] != 0 ||
		gotFloats[1] != -math.SmallestNonzeroFloat64 || gotFloats[2] != 2.2250738585072014e-308 ||
		gotFloats[3] != 9007199254740992 || gotFloats[4] != 9007199254740996 || gotFloats[5] != 1 {
		t.Fatalf("JSON float rounding/underflow mismatch: %#v, %v", gotFloats, ok)
	}
	for _, input := range []string{`[1e309]`, `[-1e309]`} {
		if got, ok := JsonAsFloatArr(input); ok {
			t.Errorf("JsonAsFloatArr(%q) unexpectedly succeeded with %#v", input, got)
		}
	}
	var floatMap map[string]float64
	if err := json.Unmarshal([]byte(`{"tooBig":1e309}`), &floatMap); err == nil {
		t.Fatal("encoding/json accepted a float64 map value that overflows")
	}
}

func TestJSON5TypedArrayCompatibility(t *testing.T) {
	gotStrings := JsonToStrArr(`[/* before */"double \"quote\"",'single \'quote',"slash \/ unicode \u263A",]`)
	wantStrings := []string{`double "quote"`, `single 'quote`, `slash / unicode ☺`}
	if !reflect.DeepEqual(gotStrings, wantStrings) {
		t.Fatalf("JSON5 string-array escapes/comments/trailing-comma mismatch: %#v", gotStrings)
	}

	gotInts := JsonToIntArr(`["01","+2","-3","0x10","-0X2","\u0037"]`)
	wantInts := []int64{1, 2, -3, 16, -2, 7}
	if !reflect.DeepEqual(gotInts, wantInts) {
		t.Fatalf("JSON5 quoted integer coercion mismatch: %#v", gotInts)
	}

	gotInts = JsonToIntArr(`[/* leading */ +1, // between values
		0x10, -0x2,]`)
	if want := []int64{1, 16, -2}; !reflect.DeepEqual(gotInts, want) {
		t.Fatalf("JSON5 comments/trailing-comma integer decoding mismatch: %#v", gotInts)
	}
	gotInts = JsonToIntArr(`[-9223372036854775808,9223372036854775807,-0x8000000000000000,0x7fffffffffffffff]`)
	if want := []int64{math.MinInt64, math.MaxInt64, math.MinInt64, math.MaxInt64}; !reflect.DeepEqual(gotInts, want) {
		t.Fatalf("JSON5 signed/hex int64 boundary mismatch: %#v", gotInts)
	}
	gotInts = JsonToIntArr(`["-9223372036854775808","9223372036854775807","-0x8000000000000000","0x7fffffffffffffff"]`)
	if want := []int64{math.MinInt64, math.MaxInt64, math.MinInt64, math.MaxInt64}; !reflect.DeepEqual(gotInts, want) {
		t.Fatalf("JSON5 quoted signed/hex int64 boundary mismatch: %#v", gotInts)
	}
	var overflowingInts []int64
	if err := json5b.Unmarshal([]byte(`["9223372036854775808",7]`), &overflowingInts); err == nil || !reflect.DeepEqual(overflowingInts, []int64{0, 7}) {
		t.Fatalf("json5b.Unmarshal quoted integer overflow result = %#v, %v", overflowingInts, err)
	}

	for _, input := range []string{`[1,01]`, `[1,,2]`, `[1, /* unterminated]`, `['bad\x']`} {
		var malformed []int64
		if err := json5b.Unmarshal([]byte(input), &malformed); err == nil || len(malformed) != 0 {
			t.Errorf("json5b.Unmarshal(%q) malformed-input result = %#v, %v", input, malformed, err)
		}
	}
	var malformedStrings []string
	if err := json5b.Unmarshal([]byte(`['bad\x']`), &malformedStrings); err == nil || len(malformedStrings) != 0 {
		t.Errorf("json5b.Unmarshal malformed string result = %#v, %v", malformedStrings, err)
	}
}

func TestJSONDecodePartialResults(t *testing.T) {
	gotStrings, ok := JsonAsStrArr(`["first",1,"last"]`)
	if ok || !reflect.DeepEqual(gotStrings, []string{"first", "", "last"}) {
		t.Fatalf("JSON string-array partial result mismatch: %#v, %v", gotStrings, ok)
	}
	gotStrings, ok = JsonAsStrArr(`["first","last"`)
	if ok || !reflect.DeepEqual(gotStrings, []string{}) {
		t.Fatalf("malformed JSON string-array partial result mismatch: %#v, %v", gotStrings, ok)
	}
	gotMap := JsonToStrStrMap(`{"good":"yes","bad":1,"last":"done"}`)
	wantMap := map[string]string{"good": "yes", "bad": "", "last": "done"}
	if !reflect.DeepEqual(gotMap, wantMap) {
		t.Fatalf("JSON string-map partial result mismatch: %#v", gotMap)
	}
	gotMap = JsonToStrStrMap(`{"good":"yes","last":"done",`)
	if !reflect.DeepEqual(gotMap, map[string]string{}) {
		t.Fatalf("malformed JSON string-map partial result mismatch: %#v", gotMap)
	}
	gotInts, ok := JsonAsIntArr(`[1,"bad",3]`)
	if ok || !reflect.DeepEqual(gotInts, []int64{1, 0, 3}) {
		t.Fatalf("JSON integer-array partial result mismatch: %#v, %v", gotInts, ok)
	}
	for _, input := range []string{`[1,9223372036854775808,3]`, `[1,1.5,3]`, `[1,1e0,3]`} {
		if got, ok := JsonAsIntArr(input); ok || !reflect.DeepEqual(got, []int64{1, 0, 3}) {
			t.Errorf("JsonAsIntArr(%q) partial mismatch: %#v, %v", input, got, ok)
		}
	}
	gotFloats, ok := JsonAsFloatArr(`[1,true,3]`)
	if ok || !reflect.DeepEqual(gotFloats, []float64{1, 0, 3}) {
		t.Fatalf("JSON float-array partial result mismatch: %#v, %v", gotFloats, ok)
	}
	gotFloats, ok = JsonAsFloatArr(`[1,1e309,3]`)
	if ok || !reflect.DeepEqual(gotFloats, []float64{1, 0, 3}) {
		t.Fatalf("JSON float-array overflow partial mismatch: %#v, %v", gotFloats, ok)
	}
}

func TestEncodingJSONNullTypedMapValuesUseZeroValues(t *testing.T) {
	var ints map[string]int64
	if err := json.Unmarshal([]byte(`{"nil":null,"count":7}`), &ints); err != nil || ints["nil"] != 0 || ints["count"] != 7 {
		t.Fatalf("encoding/json integer null map value mismatch: %#v, %v", ints, err)
	}
	var floats map[string]float64
	if err := json.Unmarshal([]byte(`{"nil":null,"fraction":1.5}`), &floats); err != nil || floats["nil"] != 0 || floats["fraction"] != 1.5 {
		t.Fatalf("encoding/json float null map value mismatch: %#v, %v", floats, err)
	}
	var bools map[string]bool
	if err := json.Unmarshal([]byte(`{"nil":null,"enabled":true}`), &bools); err != nil || bools["nil"] || !bools["enabled"] {
		t.Fatalf("encoding/json bool null map value mismatch: %#v, %v", bools, err)
	}
	var uints map[string]uint64
	if err := json.Unmarshal([]byte(`{"nil":null,"count":7}`), &uints); err != nil || uints["nil"] != 0 || uints["count"] != 7 {
		t.Fatalf("encoding/json uint null map value mismatch: %#v, %v", uints, err)
	}
	var nilRoot map[string]int64
	if err := json.Unmarshal([]byte(`null`), &nilRoot); err != nil || nilRoot != nil {
		t.Fatalf("encoding/json null map root mismatch: %#v, %v", nilRoot, err)
	}
}

func TestMsgpToStrStrMap(t *testing.T) {
	map0 := map[string]string{"a": "1", "b": "2"}
	msgpStr, _ := msgpack.Marshal(map0)
	map1 := MsgpToStrStrMap(msgpStr)
	assert.Equal(t, fmt.Sprint(map0), fmt.Sprint(map1))
}

func TestMsgpToArr(t *testing.T) {
	arr0 := []any{1, "test"}
	msgpStr, _ := msgpack.Marshal(arr0)
	arr1 := MsgpToArr(msgpStr)
	assert.Equal(t, fmt.Sprint(arr0), fmt.Sprint(arr1))
}

func TestMsgpToObjArr(t *testing.T) {
	arr0 := []map[string]any{{"a": 1, "b": 2}, {"c": 3, "b": 4}}
	msgpStr, _ := msgpack.Marshal(arr0)
	arr1 := MsgpToObjArr(msgpStr)
	assert.Equal(t, fmt.Sprint(arr0), fmt.Sprint(arr1))
}

func TestMsgpToStrArr(t *testing.T) {
	arr0 := []string{"a", "b"}
	msgpStr, _ := msgpack.Marshal(arr0)
	arr1 := MsgpToStrArr(msgpStr)
	assert.Equal(t, fmt.Sprint(arr0), fmt.Sprint(arr1))
}

func TestMsgpToIntArr(t *testing.T) {
	arr0 := []int{1, 2}
	msgpStr, _ := msgpack.Marshal(arr0)
	arr1 := MsgpToIntArr(msgpStr)
	assert.Equal(t, fmt.Sprint(arr0), fmt.Sprint(arr1))
}

func TestMsgpAsMap(t *testing.T) {
	map0 := map[string]any{"a": 1, "b": 2}
	msgpStr, _ := msgpack.Marshal(map0)
	map1, ok := MsgpAsMap(msgpStr)
	assert.True(t, ok)
	assert.Equal(t, fmt.Sprint(map0), fmt.Sprint(map1))
}

func TestMsgpAsArr(t *testing.T) {
	arr0 := []any{1, "test"}
	msgpStr, _ := msgpack.Marshal(arr0)
	arr1, ok := MsgpAsArr(msgpStr)
	assert.True(t, ok)
	assert.Equal(t, fmt.Sprint(arr0), fmt.Sprint(arr1))
}

func TestMsgpAsStrArr(t *testing.T) {
	arr0 := []string{"a", "b"}
	msgpStr, _ := msgpack.Marshal(arr0)
	arr1, ok := MsgpAsStrArr(msgpStr)
	assert.True(t, ok)
	assert.Equal(t, fmt.Sprint(arr0), fmt.Sprint(arr1))
	if got, ok := MsgpAsStrArr([]byte{0xC0}); !ok || len(got) != 0 {
		t.Fatalf("MsgpAsStrArr nil mismatch: %#v, %v", got, ok)
	}
}

func TestMsgpAsIntArr(t *testing.T) {
	arr0 := []int{1, 2}
	msgpStr, _ := msgpack.Marshal(arr0)
	arr1, ok := MsgpAsIntArr(msgpStr)
	assert.True(t, ok)
	assert.Equal(t, fmt.Sprint(arr0), fmt.Sprint(arr1))
	if got, ok := MsgpAsIntArr([]byte{0xC0}); !ok || len(got) != 0 {
		t.Fatalf("MsgpAsIntArr nil mismatch: %#v, %v", got, ok)
	}
}

func TestMsgpAsFloatArr(t *testing.T) {
	arr0 := []float64{1, 2.3}
	msgpStr, _ := msgpack.Marshal(arr0)
	arr1, ok := MsgpAsFloatArr(msgpStr)
	assert.True(t, ok)
	assert.Equal(t, fmt.Sprint(arr0), fmt.Sprint(arr1))
	if got, ok := MsgpAsFloatArr([]byte{0xC0}); !ok || len(got) != 0 {
		t.Fatalf("MsgpAsFloatArr nil mismatch: %#v, %v", got, ok)
	}
}

func TestDelLeft(t *testing.T) {
	assert.Equal(t, DelLeft(`test123`, 3), `t123`)
	assert.Equal(t, DelLeft(`test123`, 10), ``)
	assert.Equal(t, DelLeft(`test123`, 0), `test123`)
	assert.Equal(t, DelLeft(`test123`, -1), `test123`)
}

func TestDelRight(t *testing.T) {
	assert.Equal(t, DelRight(`test123`, 3), `test`)
	assert.Equal(t, DelRight(`test123`, 10), ``)
	assert.Equal(t, DelRight(`test123`, 0), `test123`)
	assert.Equal(t, DelRight(`test123`, -1), `test123`)
}

func TestBasicStringHelpers(t *testing.T) {
	if !StartsWith("gotro", "go") || StartsWith("gotro", "xx") {
		t.Fatalf("StartsWith mismatch")
	}
	if !EndsWith("gotro", "tro") || EndsWith("gotro", "xx") {
		t.Fatalf("EndsWith mismatch")
	}
	if !Contains("gotro", "otr") || Contains("gotro", "xyz") {
		t.Fatalf("Contains mismatch")
	}
	if !Equals("abc", "abc") || Equals("abc", "ABC") {
		t.Fatalf("Equals mismatch")
	}
	if Count("banana", "an") != 2 {
		t.Fatalf("Count mismatch")
	}
	if got := Count(string([]byte{0x80, 0xBF}), ""); got != 3 {
		t.Fatalf("Count invalid UTF-8 mismatch: got %d, want 3", got)
	}
	if TrimChars("..abc..", ".") != "abc" {
		t.Fatalf("TrimChars mismatch")
	}
	if IndexOf("abcabc", "bc") != 1 || LastIndexOf("abcabc", "bc") != 4 {
		t.Fatalf("IndexOf/LastIndexOf mismatch")
	}
	if got := Replace("abc", "", "-"); got != "-a-b-c-" {
		t.Fatalf("Replace empty-pattern mismatch: %q", got)
	}
	if got := Replace("世界", "", "-"); got != "-世-界-" {
		t.Fatalf("Replace empty-pattern UTF-8 mismatch: %q", got)
	}
	if ToUpper("abC") != "ABC" || ToLower("AbC") != "abc" {
		t.Fatalf("ToUpper/ToLower mismatch")
	}
	if CharAt("Halo 世界", 5) != "世" || CharAt("abc", 9) != "" {
		t.Fatalf("CharAt mismatch")
	}
	if RemoveCharAt("Halo 世界", 5) != "Halo 界" || RemoveCharAt("abc", 9) != "abc" {
		t.Fatalf("RemoveCharAt mismatch")
	}
	invalidUTF8 := string([]byte{'a', 0x80, 'b', 0xBF})
	if got := CharAt(invalidUTF8, 1); got != "�" {
		t.Fatalf("CharAt invalid UTF-8 mismatch: %q", got)
	}
	if got := RemoveCharAt(invalidUTF8, 1); got != "ab�" {
		t.Fatalf("RemoveCharAt invalid UTF-8 mismatch: %q", got)
	}
	if got := RemoveCharAt(invalidUTF8, 8); got != "a�b�" {
		t.Fatalf("RemoveCharAt invalid UTF-8 normalization mismatch: %q", got)
	}
	if ToTitle("hello world") != "Hello World" {
		t.Fatalf("ToTitle mismatch")
	}
	if got := Mid("abcdef", 7, 1); got != "abcdef" {
		t.Fatalf("Mid start-past-end mismatch: %q", got)
	}
	if got := Mid("abcdef", 6, 1); got != "" {
		t.Fatalf("Mid start-at-end mismatch: %q", got)
	}
	if ToTitle("hello-world") != "Hello-World" {
		t.Fatalf("ToTitle word-break mismatch: %q", ToTitle("hello-world"))
	}
	if ToTitle("123ABC") != "123Abc" {
		t.Fatalf("ToTitle leading-number mismatch: %q", ToTitle("123ABC"))
	}
	if ToTitle("hello—world") != "Hello—World" {
		t.Fatalf("ToTitle Unicode word-break mismatch: %q", ToTitle("hello—world"))
	}
	if ToTitle("HELLO.WORLD") != "Hello.world" {
		t.Fatalf("ToTitle mid-letter mismatch: %q", ToTitle("HELLO.WORLD"))
	}
	if ToTitle("O'BRIEN") != "O'brien" {
		t.Fatalf("ToTitle apostrophe mismatch: %q", ToTitle("O'BRIEN"))
	}
	if ToTitle("ÜBER CODE") != "Über Code" {
		t.Fatalf("ToTitle Unicode case mismatch")
	}
	if ToTitle("ÜBER\u00A0CODE") != "Über\u00A0Code" {
		t.Fatalf("ToTitle Unicode whitespace mismatch")
	}
	if If(true, "x") != "x" || If(false, "x") != "" {
		t.Fatalf("If mismatch")
	}
	if IfElse(true, "x", "y") != "x" || IfElse(false, "x", "y") != "y" {
		t.Fatalf("IfElse mismatch")
	}
	if IfEmpty("", "y") != "y" || IfEmpty("x", "y") != "x" {
		t.Fatalf("IfEmpty mismatch")
	}
	if Coalesce("", "", "z") != "z" || Coalesce("", "") != "" {
		t.Fatalf("Coalesce mismatch")
	}
}

func TestRepeatNegativeCount(t *testing.T) {
	if got := Repeat("ab", -2); got != "" {
		t.Fatalf("Repeat with negative count = %q, want empty string", got)
	}
	if got := Repeat("", 1_000_000); got != "" {
		t.Fatalf("Repeat with an empty input = %q, want empty string", got)
	}
}

func TestRandomPasswordCharacters(t *testing.T) {
	const chars = "abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ123456789"
	for _, length := range []int64{0, 1, 64} {
		got := RandomPassword(length)
		if int64(len(got)) != length {
			t.Fatalf("RandomPassword(%d) length = %d", length, len(got))
		}
		for _, character := range got {
			if !strings.ContainsRune(chars, character) {
				t.Fatalf("RandomPassword(%d) contains unsupported character %q", length, character)
			}
		}
	}
}

func TestNumericAndJsonHelpers(t *testing.T) {
	if ToU("123") != 123 || ToI("123") != 123 || ToInt("123") != 123 {
		t.Fatalf("ToU/ToI/ToInt mismatch")
	}
	if ToI("+000123") != 123 {
		t.Fatalf("ToI plus/leading-zero parsing mismatch: %d", ToI("+000123"))
	}
	if ToU("000123") != 123 || ToU("+000123") != 0 {
		t.Fatalf("ToU leading-zero or plus-sign parsing mismatch: %d %d", ToU("000123"), ToU("+000123"))
	}
	if got, ok := AsI("+000123"); !ok || got != 123 {
		t.Fatalf("AsI plus/leading-zero parsing mismatch: %d %v", got, ok)
	}
	if got, ok := AsU("+000123"); !ok || got != 123 {
		t.Fatalf("AsU plus/leading-zero parsing mismatch: %d %v", got, ok)
	}
	if got, ok := AsUint64("000123"); !ok || got != 123 {
		t.Fatalf("AsUint64 leading-zero parsing mismatch: %d %v", got, ok)
	}
	if got, ok := AsUint64("+000123"); ok || got != 0 {
		t.Fatalf("AsUint64 should reject a leading plus sign: %d %v", got, ok)
	}
	if got, ok := AsU("-0"); !ok || got != 0 {
		t.Fatalf("AsU negative-zero parsing mismatch: %d %v", got, ok)
	}
	if _, ok := AsUint64("-0"); ok {
		t.Fatalf("AsUint64 should reject a negative sign even for zero")
	}
	for _, input := range []string{"", "+", "-", " 1", "1 ", "1_0", "0x10", "١"} {
		if _, ok := AsI(input); ok {
			t.Errorf("AsI(%q) should reject malformed base-10 input", input)
		}
		if _, ok := AsU(input); ok {
			t.Errorf("AsU(%q) should reject malformed base-10 input", input)
		}
		if _, ok := AsUint64(input); ok {
			t.Errorf("AsUint64(%q) should reject malformed base-10 input", input)
		}
	}
	if v, ok := AsU("123"); !ok || v != 123 {
		t.Fatalf("AsU valid mismatch: %v %v", v, ok)
	}
	if _, ok := AsU("x"); ok {
		t.Fatalf("AsU invalid should fail")
	}
	if got, ok := AsUint64("18446744073709551615"); !ok || got != ^uint64(0) {
		t.Fatalf("AsUint64 full range mismatch: %d %v", got, ok)
	}
	if got, ok := AsUint64("18446744073709551616"); ok || got != ^uint64(0) {
		t.Fatalf("AsUint64 overflow mismatch: %d %v", got, ok)
	}
	if got, ok := AsUint64("-1"); ok || got != 0 {
		t.Fatalf("AsUint64 negative mismatch: %d %v", got, ok)
	}
	if v, ok := AsI("123"); !ok || v != 123 {
		t.Fatalf("AsI valid mismatch: %v %v", v, ok)
	}
	if _, ok := AsI("x"); ok {
		t.Fatalf("AsI invalid should fail")
	}
	if got, ok := AsI("-9223372036854775808"); !ok || got != -1<<63 {
		t.Fatalf("AsI minimum boundary mismatch: %d %v", got, ok)
	}
	if got, ok := AsI("9223372036854775807"); !ok || got != 1<<63-1 {
		t.Fatalf("AsI maximum boundary mismatch: %d %v", got, ok)
	}
	if got := ToU("18446744073709551615"); got != ^uint64(0) {
		t.Fatalf("ToU maximum boundary mismatch: %d", got)
	}
	if ToF("12.5") != 12.5 {
		t.Fatalf("ToF mismatch")
	}
	if v, ok := AsF("12.5"); !ok || v != 12.5 {
		t.Fatalf("AsF valid mismatch: %v %v", v, ok)
	}
	if _, ok := AsF("x"); ok {
		t.Fatalf("AsF invalid should fail")
	}
	if got, ok := AsF("0x1.8p+1"); !ok || got != 3 {
		t.Fatalf("AsF hexadecimal float mismatch: %g %v", got, ok)
	}
	if got, ok := AsF("1_000.5"); !ok || got != 1000.5 {
		t.Fatalf("AsF digit separator mismatch: %g %v", got, ok)
	}
	if got, ok := AsF(".5"); !ok || got != 0.5 {
		t.Fatalf("AsF leading decimal point mismatch: %g %v", got, ok)
	}
	if got, ok := AsF("0x1_f.8p+1"); !ok || got != 63 {
		t.Fatalf("AsF hexadecimal separators mismatch: %g %v", got, ok)
	}
	if got, ok := AsF("0x1.0000000000001p0"); !ok || got != 1.0000000000000002 {
		t.Fatalf("AsF hexadecimal precision mismatch: %g %v", got, ok)
	}
	if got, ok := AsF("10.5e+1_0"); !ok || got != 105000000000 {
		t.Fatalf("AsF decimal exponent separator mismatch: %g %v", got, ok)
	}
	if got, ok := AsF("0x1.8p+1_0"); !ok || got != 1536 {
		t.Fatalf("AsF hexadecimal exponent separator mismatch: %g %v", got, ok)
	}
	if got, ok := AsF("-0"); !ok || !math.Signbit(got) {
		t.Fatalf("AsF negative zero mismatch: %g %v", got, ok)
	}
	if got := ToF("-0"); !math.Signbit(got) {
		t.Fatalf("ToF negative zero mismatch: %g", got)
	}
	if got, ok := AsF("0x1p-1074"); !ok || got <= 0 {
		t.Fatalf("AsF hexadecimal subnormal mismatch: %g %v", got, ok)
	}
	if got, ok := AsF("0x1p-1075"); !ok || got != 0 {
		t.Fatalf("AsF hexadecimal underflow mismatch: %g %v", got, ok)
	}
	if got, ok := AsF("0x1p1024"); ok || got < 1e308 {
		t.Fatalf("AsF hexadecimal overflow mismatch: %g %v", got, ok)
	}
	for _, value := range []string{"1__0", "1_.0", "0x1p_1"} {
		if _, ok := AsF(value); ok {
			t.Errorf("AsF invalid separator %q should fail", value)
		}
	}
	if got := ToI("9223372036854775808"); got != 9223372036854775807 {
		t.Fatalf("ToI overflow mismatch: %d", got)
	}
	if got, ok := AsI("9223372036854775808"); ok || got != 9223372036854775807 {
		t.Fatalf("AsI overflow result mismatch: %d %v", got, ok)
	}
	if got := ToI("-9223372036854775809"); got != -9223372036854775808 {
		t.Fatalf("ToI negative overflow mismatch: %d", got)
	}
	if got, ok := AsI("-9223372036854775809"); ok || got != -9223372036854775808 {
		t.Fatalf("AsI negative overflow result mismatch: %d %v", got, ok)
	}
	if got := ToU("18446744073709551616"); got != 18446744073709551615 {
		t.Fatalf("ToU overflow mismatch: %d", got)
	}
	if got, ok := AsU("9223372036854775808"); ok || got != 9223372036854775807 {
		t.Fatalf("AsU overflow result mismatch: %d %v", got, ok)
	}
	if got, ok := AsU("-9223372036854775809"); ok || got != 9223372036854775808 {
		t.Fatalf("AsU negative overflow result mismatch: %d %v", got, ok)
	}
	if got := ToF("1e1000"); !(got > 1e308) {
		t.Fatalf("ToF overflow mismatch: %g", got)
	}
	if got, ok := AsF("1e1000"); ok || !(got > 1e308) {
		t.Fatalf("AsF overflow result mismatch: %g %v", got, ok)
	}
	if got, ok := AsF("Inf"); !ok || !(got > 1e308) {
		t.Fatalf("AsF infinity mismatch: %g %v", got, ok)
	}
	if got, ok := AsF("+iNfInItY"); !ok || !math.IsInf(got, 1) {
		t.Fatalf("AsF positive infinity spelling mismatch: %g %v", got, ok)
	}
	if got, ok := AsF("-INFINITY"); !ok || !math.IsInf(got, -1) {
		t.Fatalf("AsF negative infinity spelling mismatch: %g %v", got, ok)
	}
	if _, ok := AsF(" 1.5"); ok {
		t.Fatalf("AsF should reject leading whitespace")
	}
	if _, ok := AsF("1.5\u00a0"); ok {
		t.Fatalf("AsF should reject trailing Unicode whitespace")
	}
	if got, ok := AsF("1e-1000"); !ok || got != 0 {
		t.Fatalf("AsF decimal underflow mismatch: %g %v", got, ok)
	}
	if got, ok := AsF("5e-324"); !ok || got <= 0 {
		t.Fatalf("AsF smallest decimal subnormal mismatch: %g %v", got, ok)
	}
	if got, ok := AsF("NaN"); !ok || got == got {
		t.Fatalf("AsF NaN mismatch: %g %v", got, ok)
	}
	for _, input := range []string{"nan", "NAN", "nAn"} {
		if got, ok := AsF(input); !ok || got == got {
			t.Errorf("AsF(%q) should accept case-insensitive NaN, got %g %v", input, got, ok)
		}
	}
	if got, ok := AsF("-NaN"); ok || got != 0 {
		t.Errorf("AsF(-NaN) should reject signed NaN, got %g %v", got, ok)
	}
	if got, ok := AsF("-iNfInItY"); !ok || !(got < -1e308) {
		t.Fatalf("AsF case-insensitive negative infinity mismatch: %g %v", got, ok)
	}
	if got, ok := AsF("1e-1000"); !ok || got != 0 {
		t.Fatalf("AsF underflow mismatch: %g %v", got, ok)
	}
	if _, ok := AsF("+NaN"); ok {
		t.Fatalf("AsF signed NaN should be invalid")
	}

	if got := JsonToMap(`{"a":1}`); fmt.Sprint(got) != "map[a:1]" {
		t.Fatalf("JsonToMap mismatch: %#v", got)
	}
	if got := JsonToStrStrMap(`{"a":"1"}`); got["a"] != "1" {
		t.Fatalf("JsonToStrStrMap mismatch: %#v", got)
	}
	if got := JsonToArr(`[1,"x"]`); fmt.Sprint(got) != "[1 x]" {
		t.Fatalf("JsonToArr mismatch: %#v", got)
	}
	if got := JsonToObjArr(`[{"a":1}]`); fmt.Sprint(got) != "[map[a:1]]" {
		t.Fatalf("JsonToObjArr mismatch: %#v", got)
	}
	if got := JsonToStrArr(`["a","b"]`); !reflect.DeepEqual(got, []string{"a", "b"}) {
		t.Fatalf("JsonToStrArr mismatch: %#v", got)
	}
	if got := JsonToIntArr(`[1,2]`); !reflect.DeepEqual(got, []int64{1, 2}) {
		t.Fatalf("JsonToIntArr mismatch: %#v", got)
	}

	if _, ok := JsonAsMap(`{"a":1}`); !ok {
		t.Fatalf("JsonAsMap should be ok")
	}
	if _, ok := JsonAsMap(`{`); ok {
		t.Fatalf("JsonAsMap invalid should fail")
	}
	if _, ok := JsonAsArr(`[1]`); !ok {
		t.Fatalf("JsonAsArr should be ok")
	}
	if _, ok := JsonAsArr(`[`); ok {
		t.Fatalf("JsonAsArr invalid should fail")
	}
	if _, ok := JsonAsStrArr(`["a"]`); !ok {
		t.Fatalf("JsonAsStrArr should be ok")
	}
	if _, ok := JsonAsStrArr(`[1]`); ok {
		t.Fatalf("JsonAsStrArr invalid should fail")
	}
	if _, ok := JsonAsIntArr(`[1]`); !ok {
		t.Fatalf("JsonAsIntArr should be ok")
	}
	if _, ok := JsonAsIntArr(`["a"]`); ok {
		t.Fatalf("JsonAsIntArr invalid should fail")
	}
	if _, ok := JsonAsFloatArr(`[1.2]`); !ok {
		t.Fatalf("JsonAsFloatArr should be ok")
	}
	if _, ok := JsonAsFloatArr(`["a"]`); ok {
		t.Fatalf("JsonAsFloatArr invalid should fail")
	}
	if got, ok := JsonAsIntArr(" null \n"); !ok || got != nil {
		t.Fatalf("JsonAsIntArr null mismatch: %#v, %v", got, ok)
	}
	if got, ok := JsonAsFloatArr("null"); !ok || got != nil {
		t.Fatalf("JsonAsFloatArr null mismatch: %#v, %v", got, ok)
	}
	if got, ok := JsonAsStrArr("null"); !ok || got != nil {
		t.Fatalf("JsonAsStrArr null mismatch: %#v, %v", got, ok)
	}
}

func TestSplitPadValidateAndBoundaries(t *testing.T) {
	if got := Split("a,b,c", ","); !reflect.DeepEqual(got, []string{"a", "b", "c"}) {
		t.Fatalf("Split mismatch: %#v", got)
	}
	if got := SplitFunc("a|b,c", func(r rune) bool { return r == '|' || r == ',' }); !reflect.DeepEqual(got, []string{"a", "b", "c"}) {
		t.Fatalf("SplitFunc mismatch: %#v", got)
	}
	if PadLeft("x", "0", 3) != "00x" || PadRight("x", "0", 3) != "x00" {
		t.Fatalf("PadLeft/PadRight mismatch")
	}

	if ValidateMailContact("Foo,Bar.<X>(Y)@") != "Foo_Bar__X__Y__" {
		t.Fatalf("ValidateMailContact mismatch")
	}
	if got := MergeMailContactEmails("Foo,Bar", "a@x.com, b@y.com , "); !reflect.DeepEqual(got, []string{"Foo_Bar<a@x.com>", "Foo_Bar<b@y.com>"}) {
		t.Fatalf("MergeMailContactEmails mismatch: %#v", got)
	}
	if got := MergeMailContactEmails("Unicode", "\u00a0one@example.com\u00a0,\u2003two@example.com\u3000"); !reflect.DeepEqual(got, []string{"Unicode<one@example.com>", "Unicode<two@example.com>"}) {
		t.Fatalf("MergeMailContactEmails Unicode whitespace mismatch: %#v", got)
	}

	if ValidateIdent("ab-c_1!") != "abc_1" {
		t.Fatalf("ValidateIdent mismatch")
	}
	if got := ValidateIdent("a𝟠_9"); got != "a_9" {
		t.Fatalf("ValidateIdent Unicode mismatch: %q", got)
	}
	if ValidateEmail("a.b+1@example.com") == "" || ValidateEmail("bad@@example.com") != "" || ValidateEmail("a@exa^mple.com") != "" {
		t.Fatalf("ValidateEmail mismatch")
	}
	if ValidateEmail("@") != "@" || ValidateEmail("a@b@c") != "" || ValidateEmail("a@b/c") != "" {
		t.Fatalf("ValidateEmail boundary mismatch")
	}
	if ValidatePhone("+62 (812)-a3") != "+62 812-3" {
		t.Fatalf("ValidatePhone mismatch")
	}
	if ValidatePhone("+62 (١٢٣)-a3") != "+62 ١٢٣-3" {
		t.Fatalf("ValidatePhone Unicode digit mismatch")
	}
	if got := ValidatePhone("+１２３²٩"); got != "+１２３٩" {
		t.Fatalf("ValidatePhone Unicode digit-category mismatch: %q", got)
	}
	if ValidateFilename("ab/c:d, e.txt") != "abcd, e.txt" {
		t.Fatalf("ValidateFilename mismatch")
	}
	if got := ValidateFilename("safeı/name"); got != "safeıname" {
		t.Fatalf("ValidateFilename rune-byte compatibility mismatch: %q", got)
	}
	if got := SplitN("abcdef", 2); !reflect.DeepEqual(got, []string{"ab", "cd", "ef"}) {
		t.Fatalf("SplitN mismatch: %#v", got)
	}
	if got := SplitN("ab", 10); !reflect.DeepEqual(got, []string{"ab"}) {
		t.Fatalf("SplitN short mismatch: %#v", got)
	}
	if got := SplitN("", 3); !reflect.DeepEqual(got, []string{""}) {
		t.Fatalf("SplitN empty input mismatch: %#v", got)
	}
	if got := SplitN("", 0); !reflect.DeepEqual(got, []string{}) {
		t.Fatalf("SplitN empty input with zero chunk mismatch: %#v", got)
	}
	if got := SplitN("abcd", -2); !reflect.DeepEqual(got, []string{"ab", "cd"}) {
		t.Fatalf("SplitN negative chunk mismatch: %#v", got)
	}

	if LeftOf("a/b/c", "/") != "a" || LeftOf("abc", "/") != "abc" {
		t.Fatalf("LeftOf mismatch")
	}
	if RightOf("a/b/c", "/") != "b/c" || RightOf("abc", "/") != "abc" {
		t.Fatalf("RightOf mismatch")
	}
	if LeftN("abcdef", 3) != "abc..." || LeftN("ab", 3) != "ab" {
		t.Fatalf("LeftN mismatch")
	}
	for _, count := range []int{-3, -1, 0} {
		if got := LeftN("abcdef", count); got != "..." {
			t.Errorf("LeftN negative/zero count %d = %q, want %q", count, got, "...")
		}
	}
	if Left("abcdef", 3) != "abc" || Left("abcdef", -1) != "" {
		t.Fatalf("Left mismatch")
	}
	if Right("abcdef", 3) != "def" || Right("abcdef", -1) != "" {
		t.Fatalf("Right mismatch")
	}
	if LeftOfLast("a/b/c", "/") != "a/b" || RightOfLast("a/b/c", "/") != "c" {
		t.Fatalf("LeftOfLast/RightOfLast mismatch")
	}
	if RemoveLastN("abcdef", 2) != "abcd" || RemoveLastN("ab", 2) != "" {
		t.Fatalf("RemoveLastN mismatch")
	}
	if ConcatIfNotEmpty("a", ",") != "a," || ConcatIfNotEmpty("", ",") != "" {
		t.Fatalf("ConcatIfNotEmpty mismatch")
	}
	if LowerFirst("AbC") != "abC" || UpperFirst("abC") != "AbC" || LowerFirst("") != "" || UpperFirst("") != "" {
		t.Fatalf("LowerFirst/UpperFirst mismatch")
	}
}

func TestRemoveLastNNonPositiveCountKeepsInput(t *testing.T) {
	for _, count := range []int{-2, -1, 0} {
		if got := RemoveLastN("abcdef", count); got != "abcdef" {
			t.Errorf("RemoveLastN with count %d = %q, want original input", count, got)
		}
	}
}

func TestCaseConversions(t *testing.T) {
	if got := ToTitle("ßETA"); got != "Sseta" {
		t.Fatalf("ToTitle sharp-s expansion mismatch: %q", got)
	}
	if got := ToTitle("ﬃOO"); got != "Ffioo" {
		t.Fatalf("ToTitle ligature expansion mismatch: %q", got)
	}
	if got := ToTitle("Aİ"); got != "Ai\u0307" {
		t.Fatalf("ToTitle full lowercase mapping mismatch: %q", got)
	}
	if got := ToTitle("ΟΣ"); got != "Ος" {
		t.Fatalf("ToTitle final sigma context mismatch: %q", got)
	}
	if got := ToTitle("ΟΣΑ"); got != "Οσα" {
		t.Fatalf("ToTitle medial sigma context mismatch: %q", got)
	}
	if got := ToTitle("ΟΣ'Α"); got != "Οσ'α" {
		t.Fatalf("ToTitle case-ignorable apostrophe context mismatch: %q", got)
	}
	if got := ToTitle("ΟΣͅ"); got != "Οςͅ" {
		t.Fatalf("ToTitle cased case-ignorable mark after sigma mismatch: %q", got)
	}
	if got := ToTitle("ͅΣ"); got != "Ις" {
		t.Fatalf("ToTitle cased case-ignorable mark before sigma mismatch: %q", got)
	}
	longIgnorableInput := "ΟΣ" + strings.Repeat("ͅ", 31) + "Α"
	longIgnorableWant := "Ος" + strings.Repeat("ͅ", 31) + "α"
	if got := ToTitle(longIgnorableInput); got != longIgnorableWant {
		t.Fatalf("ToTitle bounded final-sigma lookahead mismatch: %q", got)
	}
	boundedInput := "ΟΣ" + strings.Repeat("ͅ", 30) + "Α"
	boundedWant := "Οσ" + strings.Repeat("ͅ", 30) + "α"
	if got := ToTitle(boundedInput); got != boundedWant {
		t.Fatalf("ToTitle final-sigma lookahead boundary mismatch: %q", got)
	}
	if PascalCase("hello_world-test.1foo") != "HelloWorldTest1Foo" {
		t.Fatalf("PascalCase mismatch: %q", PascalCase("hello_world-test.1foo"))
	}
	if CamelCase("Hello_world-test.1foo") != "helloWorldTest1Foo" {
		t.Fatalf("CamelCase mismatch: %q", CamelCase("Hello_world-test.1foo"))
	}
	if SnakeCase("HelloWorldJSON2Data") != "hello_world_json_2_data" {
		t.Fatalf("SnakeCase mismatch: %q", SnakeCase("HelloWorldJSON2Data"))
	}
	if !FirstIsLower("abc") || FirstIsLower("Abc") || FirstIsLower("") {
		t.Fatalf("FirstIsLower mismatch")
	}
	if got := PascalCase("\u00a0hello_world\u00a0"); got != "HelloWorld" {
		t.Fatalf("PascalCase Unicode space trim mismatch: %q", got)
	}
	if got := CamelCase("\u00a0hello_world\u00a0"); got != "helloWorld" {
		t.Fatalf("CamelCase Unicode space trim mismatch: %q", got)
	}
	if got := SnakeCase("\u00a0HelloWorld\u00a0"); got != "hello_world" {
		t.Fatalf("SnakeCase Unicode space trim mismatch: %q", got)
	}
}
