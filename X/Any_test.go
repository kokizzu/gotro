package X

import (
	"bytes"
	"encoding/json"
	"math"
	"reflect"
	"strings"
	"testing"
	"time"

	"github.com/kokizzu/gotro/A"
	"github.com/kokizzu/gotro/M"
	"github.com/vmihailenco/msgpack/v5"
)

type testStringer struct{}

func (testStringer) String() string { return "stringer" }

func TestNumericConverters(t *testing.T) {
	i := int64(42)
	var wrapped any = `7`
	if ToU(uint64(12)) != 12 || ToU(&i) != 42 || ToU(&wrapped) != 7 || ToU(nil) != 0 {
		t.Fatalf("ToU mismatch")
	}
	if ToU(` 123 `) != 123 {
		t.Fatalf("ToU should trim surrounding whitespace from numeric text")
	}
	if got := ToU("\u00a0123\u00a0"); got != 123 {
		t.Fatalf("ToU should trim Unicode whitespace from numeric text, got %d", got)
	}

	b := uint8(255)
	if ToByte(`255`) != 255 || ToByte(&b) != 255 || ToByte(nil) != 0 {
		t.Fatalf("ToByte mismatch")
	}
	if ToByte(` 258 `) != 0 {
		t.Fatalf("ToByte should reject surrounding whitespace like strconv.ParseInt")
	}

	if ToI(`12.9`) != 12 || ToI(true) != 1 || ToI(nil) != 0 {
		t.Fatalf("ToI mismatch")
	}
	if ToI(` -12.9 `) != 0 {
		t.Fatalf("ToI should reject surrounding whitespace like strconv")
	}
	if ToF(`12.5`) != 12.5 || ToF(false) != 0 || ToF(nil) != 0 {
		t.Fatalf("ToF mismatch")
	}
	if got, want := ToS(map[int64]any{1: "value"}), `{1:"value"}`; got != want {
		t.Fatalf("ToS signed integer-key map mismatch: want=%q got=%q", want, got)
	}
	toStringTime := time.Date(2024, time.March, 1, 2, 3, 4, 123456789, time.UTC)
	if got, want := ToS(toStringTime), `2024-03-01 02:03:04.123456789 +0000 UTC`; got != want {
		t.Fatalf("ToS time.Time mismatch: want=%q got=%q", want, got)
	}
	if got, want := ToS(time.Time{}), `0001-01-01 00:00:00 +0000 UTC`; got != want {
		t.Fatalf("ToS zero time.Time mismatch: want=%q got=%q", want, got)
	}
	if !ToBool(toStringTime) || !ToBool(time.Time{}) {
		t.Fatal("ToBool(time.Time) should treat its nonempty String() form as true")
	}
	if ToBool("\u00a0false\u00a0") {
		t.Fatal("ToBool should trim Unicode whitespace around false strings")
	}
	if ToF(` .5 `) != 0 {
		t.Fatalf("ToF should reject surrounding whitespace like strconv.ParseFloat")
	}
	if got, want := ToJson(1.5e308), "1.5e+308"; got != want {
		t.Fatalf("ToJson large finite float mismatch: want=%q got=%q", want, got)
	}
}

func TestTextNumericConvertersUseGoParseFloatSyntax(t *testing.T) {
	if got := ToF("0x1.8p+1"); got != 3 {
		t.Fatalf("ToF hexadecimal float mismatch: got %v", got)
	}
	if got := ToI("0x1.8p+1"); got != 3 {
		t.Fatalf("ToI hexadecimal float mismatch: got %v", got)
	}
	if got := ToU("0x1.8p+1"); got != 3 {
		t.Fatalf("ToU hexadecimal float mismatch: got %v", got)
	}
	if got := ToByte("0x1.8p+1"); got != 3 {
		t.Fatalf("ToByte hexadecimal float mismatch: got %v", got)
	}
	if got := ToF("1_000.5"); got != 1000.5 {
		t.Fatalf("ToF decimal separator mismatch: got %v", got)
	}
	if got := ToF("0x1_f.8p+1"); got != 63 {
		t.Fatalf("ToF hexadecimal separator mismatch: got %v", got)
	}
	if got := ToF("Inf"); !math.IsInf(got, 1) {
		t.Fatalf("ToF positive infinity mismatch: got %v", got)
	}
	if got := ToF("-Infinity"); !math.IsInf(got, -1) {
		t.Fatalf("ToF negative infinity mismatch: got %v", got)
	}
	if got := ToF("+Infinity"); !math.IsInf(got, 1) {
		t.Fatalf("ToF positive Infinity mismatch: got %v", got)
	}
	if got := ToF("NaN"); !math.IsNaN(got) {
		t.Fatalf("ToF NaN mismatch: got %v", got)
	}
	if got := ToF("+NaN"); got != 0 {
		t.Fatalf("ToF invalid signed NaN mismatch: got %v", got)
	}
	if got := ToF("nan"); !math.IsNaN(got) {
		t.Fatalf("ToF lowercase NaN mismatch: got %v", got)
	}
	if got := ToF("infinity"); !math.IsInf(got, 1) {
		t.Fatalf("ToF lowercase Infinity mismatch: got %v", got)
	}
	if got := ToF("1e1000"); got != 0 {
		t.Fatalf("ToF range overflow must use the Go fallback value, got %v", got)
	}
}

func TestToJsonStringEscaping(t *testing.T) {
	cases := []struct {
		name  string
		value string
		want  string
	}{
		{name: "html-and-unicode-separators", value: "<tag>&\u2028\u2029", want: "\"\\u003ctag\\u003e\\u0026\\u2028\\u2029\""},
		{name: "control-characters", value: "quote\" slash\\ tab\t nul\x00", want: "\"quote\\\" slash\\\\ tab\\t nul\\u0000\""},
		{name: "invalid-utf8", value: string([]byte{0xff, 'x'}), want: "\"\\ufffdx\""},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			if got := ToJson(tc.value); got != tc.want {
				t.Fatalf("ToJson string mismatch: want=%q got=%q", tc.want, got)
			}
		})
	}
}

func TestToJsonScalarWidths(t *testing.T) {
	cases := []struct {
		name  string
		value any
		want  string
	}{
		{name: "int8", value: int8(-7), want: "-7"},
		{name: "int16", value: int16(256), want: "256"},
		{name: "int32", value: int32(-257), want: "-257"},
		{name: "int64", value: int64(-9223372036854775808), want: "-9223372036854775808"},
		{name: "uint8", value: uint8(255), want: "255"},
		{name: "uint16", value: uint16(256), want: "256"},
		{name: "uint32", value: uint32(65536), want: "65536"},
		{name: "uint64", value: ^uint64(0), want: "18446744073709551615"},
		{name: "float32", value: float32(0.1), want: "0.1"},
		{name: "float64", value: float64(12.75), want: "12.75"},
		{name: "bool", value: true, want: "true"},
		{name: "string", value: "quote\"", want: "\"quote\\\"\""},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			if got := ToJson(tc.value); got != tc.want {
				t.Fatalf("ToJson(%T) mismatch: want=%q got=%q", tc.value, tc.want, got)
			}
			if got := ToJsonPretty(tc.value); got != tc.want {
				t.Fatalf("ToJsonPretty(%T) mismatch: want=%q got=%q", tc.value, tc.want, got)
			}
		})
	}
}

func TestToJson5ScalarWidths(t *testing.T) {
	cases := []struct {
		name  string
		value any
		want  string
	}{
		{name: "int8", value: int8(-7), want: "-7"},
		{name: "int64", value: int64(-9223372036854775808), want: "-9223372036854775808"},
		{name: "uint8", value: uint8(255), want: "255"},
		{name: "uint64", value: ^uint64(0), want: "18446744073709551615"},
		{name: "float32", value: float32(0.1), want: "0.10000000149011612"},
		{name: "float64", value: float64(12.75), want: "12.75"},
		{name: "bool", value: true, want: "true"},
		{name: "string", value: "quote\"", want: "\"quote\\\"\""},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			if got := ToJson5(tc.value); got != tc.want {
				t.Fatalf("ToJson5(%T) mismatch: want=%q got=%q", tc.value, tc.want, got)
			}
		})
	}
}

func TestNarrowNumericConversions(t *testing.T) {
	i8Value := int8(-7)
	i16Value := int16(256)
	i32Value := int32(-257)
	u8Value := uint8(255)
	u16Value := uint16(256)
	u32Value := uint32(65536)
	f32Value := float32(0.1)

	if ToU(i8Value) != uint64(int64(i8Value)) || ToU(i16Value) != uint64(int64(i16Value)) ||
		ToU(i32Value) != uint64(int64(i32Value)) || ToU(u8Value) != 255 || ToU(u16Value) != 256 ||
		ToU(u32Value) != 65536 {
		t.Fatal("ToU narrow integer conversion mismatch")
	}
	if ToByte(i8Value) != 249 || ToByte(i16Value) != 0 || ToByte(i32Value) != 255 ||
		ToByte(u8Value) != 255 || ToByte(u16Value) != 0 || ToByte(u32Value) != 0 ||
		ToByte(f32Value) != 0 {
		t.Fatal("ToByte narrow numeric conversion mismatch")
	}
	if ToI(i8Value) != -7 || ToI(i16Value) != 256 || ToI(i32Value) != -257 ||
		ToI(u8Value) != 255 || ToI(u16Value) != 256 || ToI(u32Value) != 65536 ||
		ToI(f32Value) != 0 {
		t.Fatal("ToI narrow numeric conversion mismatch")
	}
	if ToF(i8Value) != -7 || ToF(i16Value) != 256 || ToF(i32Value) != -257 ||
		ToF(u8Value) != 255 || ToF(u16Value) != 256 || ToF(u32Value) != 65536 ||
		ToF(f32Value) != float64(f32Value) {
		t.Fatal("ToF narrow numeric conversion mismatch")
	}
	if ToS(f32Value) != "0.10000000149011612" {
		t.Fatalf("ToS(float32) mismatch: %q", ToS(f32Value))
	}
	if !ToBool(i8Value) || ToBool(uint32(0)) || ToBool(float32(0)) || !ToBool(f32Value) {
		t.Fatal("ToBool narrow numeric conversion mismatch")
	}
}

func TestNonFiniteJSONMapConverters(t *testing.T) {
	cases := []struct {
		name  string
		value any
	}{
		{name: "string key NaN", value: map[string]float64{"value": math.NaN()}},
		{name: "string key infinity", value: map[string]any{"value": math.Inf(1)}},
		{name: "integer key NaN", value: map[int64]float64{1: math.NaN()}},
		{name: "integer key infinity", value: map[int64]float64{1: math.Inf(1)}},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			if got := ToJson(tc.value); got != "" {
				t.Fatalf("ToJson(non-finite map) should return empty output, got %q", got)
			}
			if got := ToJsonPretty(tc.value); got != "" {
				t.Fatalf("ToJsonPretty(non-finite map) should return empty output, got %q", got)
			}
		})
	}
	if got := ToJson(map[string]float64{"value": 1.5e308}); got == "" {
		t.Fatal("ToJson should accept finite float64 values above 1e308")
	}
	if got := ToJsonPretty(map[string]float64{"value": 1.5e308}); got == "" {
		t.Fatal("ToJsonPretty should accept finite float64 values above 1e308")
	}
	if got := ToJson(map[int64]float64{1: 1.5e308}); got == "" {
		t.Fatal("ToJson should accept finite integer-keyed float64 values above 1e308")
	}
	if got := ToJsonPretty(map[int64]float64{1: 1.5e308}); got == "" {
		t.Fatal("ToJsonPretty should accept finite integer-keyed float64 values above 1e308")
	}
}

func TestGoMessagePackMatchesXAnyWireFixture(t *testing.T) {
	goWire := []byte{0x93, 0xD3, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xF9, 0xC4, 0x02, 0x00, 0xFF, 0x92, 0xC3, 0xA2, 'o', 'k'}
	gooseWire := []byte{0x93, 0xD3, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xF9, 0xC4, 0x02, 0x00, 0xFF, 0x92, 0xC3, 0xA2, 'o', 'k'}
	value := []any{int64(-7), []byte{0, 0xFF}, []any{true, "ok"}}
	got, err := msgpack.Marshal(value)
	if err != nil {
		t.Fatalf("msgpack.Marshal fixture: %v", err)
	}
	if !bytes.Equal(got, goWire) {
		t.Fatalf("Go MessagePack fixture changed: want=% X got=% X", goWire, got)
	}
	if !bytes.Equal(gooseWire, goWire) {
		t.Fatalf("Goose dynamic Any fixture differs from Go: Go=% X Goose=% X", goWire, gooseWire)
	}
	wantJSON, err := json.Marshal(value)
	if err != nil {
		t.Fatalf("json.Marshal fixture: %v", err)
	}
	for _, wire := range [][]byte{goWire, gooseWire} {
		var decoded []any
		if err := msgpack.Unmarshal(wire, &decoded); err != nil {
			t.Fatalf("msgpack.Unmarshal fixture % X: %v", wire, err)
		}
		gotJSON, err := json.Marshal(decoded)
		if err != nil {
			t.Fatalf("json.Marshal decoded fixture % X: %v", wire, err)
		}
		if !bytes.Equal(gotJSON, wantJSON) {
			t.Fatalf("Go MessagePack semantic round trip mismatch for % X: want=%s got=%s", wire, wantJSON, gotJSON)
		}
	}
}

func TestGoTarantoolCallArgumentArrayWireFixture(t *testing.T) {
	args := []any{int64(7), "ok"}
	want := []byte{0x92, 0xD3, 0, 0, 0, 0, 0, 0, 0, 7, 0xA2, 'o', 'k'}

	got := ToMsgp(args)
	if !bytes.Equal(got, want) {
		t.Fatalf("Go dynamic call argument array = % X, want % X", got, want)
	}
	standard, err := msgpack.Marshal(args)
	if err != nil {
		t.Fatalf("msgpack.Marshal call argument array: %v", err)
	}
	if !bytes.Equal(standard, want) {
		t.Fatalf("Go call argument array = % X, want % X", standard, want)
	}
}

func TestToMsgpDynamic64BitIntegerWire(t *testing.T) {
	value := []any{int64(-7), uint64(1)}
	want := []byte{
		0x92,
		0xD3, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xF9,
		0xCF, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x01,
	}
	if got := ToMsgp(value); !bytes.Equal(got, want) {
		t.Fatalf("Go dynamic int64/uint64 MessagePack mismatch: want=% X got=% X", want, got)
	}

	mapValue := map[int64]any{-2: int64(3)}
	wantMap := []byte{
		0x81,
		0xD3, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFE,
		0xD3, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x03,
	}
	if got := ToMsgp(mapValue); !bytes.Equal(got, wantMap) {
		t.Fatalf("Go dynamic int64 map MessagePack mismatch: want=% X got=% X", wantMap, got)
	}

	unsignedMapValue := map[uint64]any{1: int64(3)}
	wantUnsignedMap := []byte{
		0x81,
		0xCF, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x01,
		0xD3, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x03,
	}
	if got := ToMsgp(unsignedMapValue); !bytes.Equal(got, wantUnsignedMap) {
		t.Fatalf("Go dynamic uint64 map MessagePack mismatch: want=% X got=% X", wantUnsignedMap, got)
	}
}

func TestToMsgpScalarWidths(t *testing.T) {
	cases := []struct {
		name  string
		value any
		want  []byte
	}{
		{name: "string", value: "hello", want: []byte{0xA5, 'h', 'e', 'l', 'l', 'o'}},
		{name: "bool", value: true, want: []byte{0xC3}},
		{name: "int8", value: int8(-7), want: []byte{0xD0, 0xF9}},
		{name: "int16", value: int16(-256), want: []byte{0xD1, 0xFF, 0x00}},
		{name: "int32", value: int32(-257), want: []byte{0xD2, 0xFF, 0xFF, 0xFE, 0xFF}},
		{name: "int64", value: int64(-9223372036854775808), want: []byte{0xD3, 0x80, 0, 0, 0, 0, 0, 0, 0}},
		{name: "uint8", value: uint8(255), want: []byte{0xCC, 0xFF}},
		{name: "uint16", value: uint16(256), want: []byte{0xCD, 0x01, 0x00}},
		{name: "uint32", value: uint32(65536), want: []byte{0xCE, 0x00, 0x01, 0x00, 0x00}},
		{name: "uint64", value: ^uint64(0), want: []byte{0xCF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF}},
		{name: "float32", value: float32(0.1), want: []byte{0xCA, 0x3D, 0xCC, 0xCC, 0xCD}},
		{name: "float64", value: float64(12.5), want: []byte{0xCB, 0x40, 0x29, 0, 0, 0, 0, 0, 0}},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			if got := ToMsgp(tc.value); !bytes.Equal(got, tc.want) {
				t.Fatalf("ToMsgp(%T) = % X, want % X", tc.value, got, tc.want)
			}
		})
	}
}

func TestDynamicFloatMessagePackWidths(t *testing.T) {
	tests := []struct {
		name  string
		value any
		want  []byte
	}{
		{"float32", float32(1.25), []byte{0xCA, 0x3F, 0xA0, 0x00, 0x00}},
		{"float64", float64(1.25), []byte{0xCB, 0x3F, 0xF4, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00}},
		{"array", []any{float32(1.25), float64(1.25)}, []byte{0x92, 0xCA, 0x3F, 0xA0, 0x00, 0x00, 0xCB, 0x3F, 0xF4, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00}},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			if got := ToMsgp(test.value); !bytes.Equal(got, test.want) {
				t.Fatalf("Go dynamic float MessagePack mismatch: want=% X got=% X", test.want, got)
			}
		})
	}
}

func TestFromMsgpDynamicInterfaceIntegerWidths(t *testing.T) {
	tests := []struct {
		name      string
		wire      []byte
		want      any
		reencoded []byte
	}{
		{"positive fixint", []byte{0x01}, int8(1), []byte{0xD0, 0x01}},
		{"negative fixint", []byte{0xFF}, int8(-1), []byte{0xD0, 0xFF}},
		{"uint8", []byte{0xCC, 0x01}, uint8(1), []byte{0xCC, 0x01}},
		{"uint16", []byte{0xCD, 0x00, 0x01}, uint16(1), []byte{0xCD, 0x00, 0x01}},
		{"uint32", []byte{0xCE, 0x00, 0x00, 0x00, 0x01}, uint32(1), []byte{0xCE, 0x00, 0x00, 0x00, 0x01}},
		{"uint64", []byte{0xCF, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x01}, uint64(1), []byte{0xCF, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x01}},
		{"int8", []byte{0xD0, 0xFF}, int8(-1), []byte{0xD0, 0xFF}},
		{"int16", []byte{0xD1, 0xFF, 0xFF}, int16(-1), []byte{0xD1, 0xFF, 0xFF}},
		{"int32", []byte{0xD2, 0xFF, 0xFF, 0xFF, 0xFF}, int32(-1), []byte{0xD2, 0xFF, 0xFF, 0xFF, 0xFF}},
		{"int64", []byte{0xD3, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF}, int64(-1), []byte{0xD3, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF}},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			var got any
			if !FromMsgp(test.wire, &got) {
				t.Fatalf("FromMsgp rejected % X", test.wire)
			}
			if reflect.TypeOf(got) != reflect.TypeOf(test.want) || !reflect.DeepEqual(got, test.want) {
				t.Fatalf("decoded type/value mismatch: want %T(%v), got %T(%v)", test.want, test.want, got, got)
			}
			if gotWire := ToMsgp(got); !bytes.Equal(gotWire, test.reencoded) {
				t.Fatalf("re-encoded marker mismatch: want % X, got % X", test.reencoded, gotWire)
			}
		})
	}

	var trailing any
	if !FromMsgp([]byte{0xCC, 0x01, 0x02}, &trailing) || !reflect.DeepEqual(trailing, uint8(1)) {
		t.Fatalf("FromMsgp should decode one value and ignore trailing bytes: %#v", trailing)
	}
	if got, want := ToMsgp(trailing), []byte{0xCC, 0x01}; !bytes.Equal(got, want) {
		t.Fatalf("trailing scalar decode mismatch: want % X, got % X", want, got)
	}
	var trailingMalformed any
	if !FromMsgp([]byte{0x01, 0xD9}, &trailingMalformed) || !reflect.DeepEqual(trailingMalformed, int8(1)) {
		t.Fatalf("FromMsgp should ignore malformed bytes after its first value: %#v", trailingMalformed)
	}
	var malformedNested any
	if FromMsgp([]byte{0x91}, &malformedNested) {
		t.Fatal("FromMsgp accepted an incomplete nested value")
	}

	var nested any
	if !FromMsgp([]byte{0x91, 0x01, 0x02}, &nested) {
		t.Fatal("FromMsgp should decode a nested value before trailing bytes")
	}
	if got, want := nested, []any{int8(1)}; !reflect.DeepEqual(got, want) {
		t.Fatalf("nested decoded type mismatch: want=%#v, got=%#v", want, got)
	}
	if got, want := ToMsgp(nested), []byte{0x91, 0xD0, 0x01}; !bytes.Equal(got, want) {
		t.Fatalf("nested re-encoded marker mismatch: want % X, got % X", want, got)
	}
}

func TestFromMsgpTypedScalarDestinations(t *testing.T) {
	nilWire := []byte{0xC0}
	var nilInt int64 = 9
	if !FromMsgp(nilWire, &nilInt) || nilInt != 0 {
		t.Fatalf("FromMsgp(nil into int64) = %d, want zero", nilInt)
	}
	var nilBool = true
	if !FromMsgp(nilWire, &nilBool) || nilBool {
		t.Fatalf("FromMsgp(nil into bool) = %t, want false", nilBool)
	}
	var nilFloat float64 = 9
	if !FromMsgp(nilWire, &nilFloat) || nilFloat != 0 {
		t.Fatalf("FromMsgp(nil into float64) = %g, want zero", nilFloat)
	}
	var nilString = "old"
	if !FromMsgp(nilWire, &nilString) || nilString != "" {
		t.Fatalf("FromMsgp(nil into string) = %q, want empty", nilString)
	}
	var nilBytes = []byte{1}
	if !FromMsgp(nilWire, &nilBytes) || nilBytes != nil {
		t.Fatalf("FromMsgp(nil into []byte) = %v, want nil", nilBytes)
	}

	var boolValue bool
	if !FromMsgp(ToMsgp(true), &boolValue) || !boolValue {
		t.Fatal("FromMsgp(bool) mismatch")
	}
	var stringValue string
	if !FromMsgp(ToMsgp("hello"), &stringValue) || stringValue != "hello" {
		t.Fatalf("FromMsgp(string) = %q, want hello", stringValue)
	}
	var bytesValue []byte
	if !FromMsgp(ToMsgp([]byte{0, 0xFF}), &bytesValue) || !bytes.Equal(bytesValue, []byte{0, 0xFF}) {
		t.Fatalf("FromMsgp([]byte) = % X, want 00 FF", bytesValue)
	}
	var stringBytes []byte
	if !FromMsgp(ToMsgp("hello"), &stringBytes) || !bytes.Equal(stringBytes, []byte("hello")) {
		t.Fatalf("FromMsgp(string into []byte) = %q, want hello", stringBytes)
	}

	var int8Value int8
	if !FromMsgp(ToMsgp(int8(-7)), &int8Value) || int8Value != -7 {
		t.Fatalf("FromMsgp(int8) = %d, want -7", int8Value)
	}
	var int16Value int16
	if !FromMsgp(ToMsgp(int16(-256)), &int16Value) || int16Value != -256 {
		t.Fatalf("FromMsgp(int16) = %d, want -256", int16Value)
	}
	var int32Value int32
	if !FromMsgp(ToMsgp(int32(-257)), &int32Value) || int32Value != -257 {
		t.Fatalf("FromMsgp(int32) = %d, want -257", int32Value)
	}
	var int64Value int64
	if !FromMsgp(ToMsgp(int64(-9223372036854775808)), &int64Value) || int64Value != -9223372036854775808 {
		t.Fatalf("FromMsgp(int64) = %d, want minimum int64", int64Value)
	}
	var uint8Value uint8
	if !FromMsgp(ToMsgp(uint8(255)), &uint8Value) || uint8Value != 255 {
		t.Fatalf("FromMsgp(uint8) = %d, want 255", uint8Value)
	}
	var uint16Value uint16
	if !FromMsgp(ToMsgp(uint16(256)), &uint16Value) || uint16Value != 256 {
		t.Fatalf("FromMsgp(uint16) = %d, want 256", uint16Value)
	}
	var uint32Value uint32
	if !FromMsgp(ToMsgp(uint32(65536)), &uint32Value) || uint32Value != 65536 {
		t.Fatalf("FromMsgp(uint32) = %d, want 65536", uint32Value)
	}
	var uint64Value uint64
	if !FromMsgp(ToMsgp(^uint64(0)), &uint64Value) || uint64Value != ^uint64(0) {
		t.Fatalf("FromMsgp(uint64) = %d, want max uint64", uint64Value)
	}
	if !FromMsgp(ToMsgp(^uint64(0)), &int64Value) || int64Value != -1 {
		t.Fatalf("FromMsgp(uint64 into int64) = %d, want -1", int64Value)
	}
	if !FromMsgp(ToMsgp(int64(-1)), &uint64Value) || uint64Value != ^uint64(0) {
		t.Fatalf("FromMsgp(int64 into uint64) = %d, want max uint64", uint64Value)
	}
	var float32Value float32
	if !FromMsgp(ToMsgp(float32(0.1)), &float32Value) || float32Value != float32(0.1) {
		t.Fatalf("FromMsgp(float32) = %.9g, want %.9g", float32Value, float32(0.1))
	}
	var float64Value float64
	if !FromMsgp(ToMsgp(float64(12.5)), &float64Value) || float64Value != 12.5 {
		t.Fatalf("FromMsgp(float64) = %g, want 12.5", float64Value)
	}
	if !FromMsgp(ToMsgp(int64(-256)), &float64Value) || float64Value != -256 {
		t.Fatalf("FromMsgp(int64 into float64) = %g, want -256", float64Value)
	}
	if !FromMsgp(ToMsgp(float32(0.1)), &float64Value) || float64Value != float64(float32(0.1)) {
		t.Fatalf("FromMsgp(float32 into float64) = %.17g, want %.17g", float64Value, float64(float32(0.1)))
	}

	var overflow int8 = 12
	if !FromMsgp(ToMsgp(int16(128)), &overflow) || overflow != -128 {
		t.Fatalf("FromMsgp narrowing into int8 = %d, want -128", overflow)
	}
	var negative uint8 = 12
	if !FromMsgp(ToMsgp(int8(-1)), &negative) || negative != 255 {
		t.Fatalf("FromMsgp narrowing into uint8 = %d, want 255", negative)
	}
	if FromMsgp(ToMsgp(true), &int64Value) || int64Value != 0 {
		t.Fatalf("FromMsgp(bool into int64) = %d, want rejection and zero destination", int64Value)
	}
	var malformedInt int64 = 9
	if FromMsgp([]byte{0xD9, 0x03, 'x'}, &malformedInt) || malformedInt != 0 {
		t.Fatalf("FromMsgp(malformed string into int64) = %d, want rejection and zero destination", malformedInt)
	}
	var wrongBool = true
	if FromMsgp(ToMsgp(int64(1)), &wrongBool) || wrongBool {
		t.Fatalf("FromMsgp(int64 into bool) = %t, want rejection and false", wrongBool)
	}
	var wrongFloat float64 = 9
	if FromMsgp(ToMsgp("text"), &wrongFloat) || wrongFloat != 0 {
		t.Fatalf("FromMsgp(string into float64) = %g, want rejection and zero", wrongFloat)
	}
	var wrongBytes = []byte{1}
	if FromMsgp(ToMsgp(int64(1)), &wrongBytes) || !bytes.Equal(wrongBytes, []byte{1}) {
		t.Fatalf("FromMsgp(int64 into []byte) = %v, want rejection without changing destination", wrongBytes)
	}
	var wrongArray = []any{int64(1)}
	if FromMsgp(ToMsgp(int64(1)), &wrongArray) || !reflect.DeepEqual(wrongArray, []any{int64(1)}) {
		t.Fatalf("FromMsgp(int64 into []any) = %#v, want rejection without changing destination", wrongArray)
	}
}

func TestFromMsgpTypedContainerDestinations(t *testing.T) {
	var nilMapArray = []map[string]any{{"old": int64(1)}}
	if !FromMsgp([]byte{0xC0}, &nilMapArray) || nilMapArray != nil {
		t.Fatalf("FromMsgp(nil into []map[string]any) = %#v, want nil", nilMapArray)
	}
	var wrongMapArray = []map[string]any{{"old": int64(1)}}
	if FromMsgp(ToMsgp(int64(1)), &wrongMapArray) || !reflect.DeepEqual(wrongMapArray, []map[string]any{{"old": int64(1)}}) {
		t.Fatalf("FromMsgp(int64 into []map[string]any) = %#v, want rejection without changing destination", wrongMapArray)
	}
	arrayWire := ToMsgp([]any{int64(7), "two", true})
	var arrayValue []any
	if !FromMsgp(append(arrayWire, 0xC1), &arrayValue) || !reflect.DeepEqual(arrayValue, []any{int64(7), "two", true}) {
		t.Fatalf("FromMsgp([]any) = %#v", arrayValue)
	}
	mapArrayWire := ToMsgp([]map[string]any{{"id": int64(7)}, nil, {"label": "second"}})
	var mapArrayValue []map[string]any
	if !FromMsgp(mapArrayWire, &mapArrayValue) || !reflect.DeepEqual(mapArrayValue, []map[string]any{{"id": int64(7)}, nil, {"label": "second"}}) {
		t.Fatalf("FromMsgp([]map[string]any) = %#v", mapArrayValue)
	}
}

func TestFromMsgpMapArrayMapKeySemantics(t *testing.T) {
	initial := []map[string]any{{"old": int64(9)}}
	tests := []struct {
		name string
		wire []byte
		want []map[string]any
		ok   bool
	}{
		{
			name: "duplicate string key keeps the last value",
			wire: []byte{0x91, 0x82, 0xA1, 'k', 0x01, 0xA1, 'k', 0x02},
			want: []map[string]any{{"k": int8(2)}},
			ok:   true,
		},
		{
			name: "binary key converts to string",
			wire: []byte{0x91, 0x81, 0xC4, 0x01, 'k', 0x03},
			want: []map[string]any{{"k": int8(3)}},
			ok:   true,
		},
		{
			name: "nil key converts to empty string",
			wire: []byte{0x91, 0x81, 0xC0, 0x04},
			want: []map[string]any{{"": int8(4)}},
			ok:   true,
		},
		{
			name: "integer key is rejected without changing destination",
			wire: []byte{0x91, 0x81, 0x01, 0x05},
			want: initial,
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got := []map[string]any{{"old": int64(9)}}
			if ok := FromMsgp(tt.wire, &got); ok != tt.ok {
				t.Fatalf("FromMsgp ok = %t, want %t", ok, tt.ok)
			}
			if !reflect.DeepEqual(got, tt.want) {
				t.Fatalf("FromMsgp result = %#v, want %#v", got, tt.want)
			}
		})
	}
}

func TestStringBoolAndArrayConverters(t *testing.T) {
	if ToS(12) != `12` || ToS(true) != `true` || ToS([]byte("abc")) != `abc` || ToS(testStringer{}) != `stringer` {
		t.Fatalf("ToS mismatch")
	}
	if ToS(nil) != `` {
		t.Fatalf("ToS(nil) should be empty")
	}

	if ToBool(`false`) || !ToBool(` yes `) || ToBool(0) || !ToBool(2) {
		t.Fatalf("ToBool mismatch")
	}
	if ToBool([]byte("yes")) {
		t.Fatalf("ToBool should not coerce binary bytes to a boolean string")
	}

	src := []any{1, `2`}
	if got := ToArr(src); len(got) != 2 {
		t.Fatalf("ToArr mismatch: %#v", got)
	}
	if got := ToArr(`bad`); len(got) != 0 {
		t.Fatalf("ToArr invalid should return empty: %#v", got)
	}
	if got := ArrToStrArr(src); !reflect.DeepEqual(got, []string{`1`, `2`}) {
		t.Fatalf("ArrToStrArr mismatch: %#v", got)
	}
	if got := ArrToIntArr([]any{`3`, 4.8}); !reflect.DeepEqual(got, []int64{3, 4}) {
		t.Fatalf("ArrToIntArr mismatch: %#v", got)
	}

	shared := []any{int64(-7), `2`, true, nil}
	if got, want := ToJson(shared), `[-7,"2",true,null]`; got != want {
		t.Fatalf("ToJson dynamic array mismatch: want=%q got=%q", want, got)
	}
	if got, want := ToJsonPretty(shared), "[\n  -7,\n  \"2\",\n  true,\n  null\n]"; got != want {
		t.Fatalf("ToJsonPretty dynamic array mismatch: want=%q got=%q", want, got)
	}
	if got := ToArr(shared); !reflect.DeepEqual(got, shared) {
		t.Fatalf("ToArr shared fixture mismatch: %#v", got)
	}
	if got, want := ArrToIntArr(shared), []int64{-7, 2, 1, 0}; !reflect.DeepEqual(got, want) {
		t.Fatalf("ArrToIntArr shared fixture mismatch: want=%#v got=%#v", want, got)
	}
	if got, want := ToAF(shared), []float64{-7, 2, 1, 0}; !reflect.DeepEqual(got, want) {
		t.Fatalf("ToAF shared fixture mismatch: want=%#v got=%#v", want, got)
	}
	if got, want := ArrToStrArr(shared), []string{"-7", "2", "true", ""}; !reflect.DeepEqual(got, want) {
		t.Fatalf("ArrToStrArr shared fixture mismatch: want=%#v got=%#v", want, got)
	}
}

func TestToTimeRFC3339(t *testing.T) {
	cases := []struct {
		name  string
		value any
		want  time.Time
	}{
		{
			name:  "utc string",
			value: "2024-02-29T23:59:58Z",
			want:  time.Date(2024, time.February, 29, 23, 59, 58, 0, time.UTC),
		},
		{
			name:  "offset bytes with nanoseconds",
			value: []byte("2024-03-01T02:33:04.123456789+00:30"),
			want:  time.Date(2024, time.March, 1, 2, 3, 4, 123456789, time.UTC),
		},
		{
			name:  "single fractional digit",
			value: "1969-12-31T23:59:59.1Z",
			want:  time.Unix(-1, 100000000).UTC(),
		},
		{
			name:  "offset crosses into year zero",
			value: "0001-01-01T00:15:00+00:30",
			want:  time.Date(0, time.December, 31, 23, 45, 0, 0, time.UTC),
		},
		{
			name:  "offset crosses out of year 9999",
			value: "9999-12-31T23:59:59.999999999-00:30",
			want:  time.Date(10000, time.January, 1, 0, 29, 59, 999999999, time.UTC),
		},
		{
			name:  "year zero",
			value: "0000-01-01T00:00:00Z",
			want:  time.Date(0, time.January, 1, 0, 0, 0, 0, time.UTC),
		},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			if got := ToTime(tc.value); !got.Equal(tc.want) {
				t.Fatalf("ToTime(%T) mismatch: want=%v got=%v", tc.value, tc.want, got)
			}
		})
	}
	for _, value := range []string{
		"2024-02-30T00:00:00Z",
		"2024-03-01T00:00:00+24:00",
		"2024-03-01T00:00:00.1234567890Z",
	} {
		if got := ToTime(value); !got.IsZero() {
			t.Errorf("ToTime(%q) = %v, want zero time", value, got)
		}
	}
}

func TestTimeMsgpackAndMapConverters(t *testing.T) {
	expected := time.Date(2024, time.February, 29, 23, 59, 58, 123456000, time.UTC)
	if got := ToTime(`2024-02-29 23:59:58.123456`); !got.Equal(expected) {
		t.Fatalf("ToTime(string) mismatch: %v", got)
	}
	if got := ToTime([]byte(`2024-02-29`)); !got.Equal(time.Date(2024, time.February, 29, 0, 0, 0, 0, time.UTC)) {
		t.Fatalf("ToTime([]byte) mismatch: %v", got)
	}
	str := `2024-02-29 23:59:58`
	if got := ToTime(&str); !got.Equal(time.Date(2024, time.February, 29, 23, 59, 58, 0, time.UTC)) {
		t.Fatalf("ToTime(*string) mismatch: %v", got)
	}
	if got := ToTime(`bad`); !got.IsZero() {
		t.Fatalf("ToTime invalid should return zero time, got %v", got)
	}
	if got, want := ToTime(`2024-13-32 24:00:00.4`), time.Date(2025, time.February, 2, 0, 0, 0, 400000000, time.UTC); !got.Equal(want) {
		t.Fatalf("ToTime normalized fields mismatch: want=%v got=%v", want, got)
	}

	type payload struct {
		A int
	}
	raw := ToMsgp(payload{A: 7})
	var out payload
	if !FromMsgp(raw, &out) || out.A != 7 {
		t.Fatalf("FromMsgp valid payload mismatch: %#v", out)
	}
	if FromMsgp([]byte{0xff}, &out) {
		t.Fatalf("FromMsgp should fail on invalid msgpack")
	}

	if got := ToJson5(nil); got != `''` {
		t.Fatalf("ToJson5(nil) mismatch: %q", got)
	}
	if got := ToJson5(map[int64]bool{1: true}); got != `{1:true}` {
		t.Fatalf("ToJson5(map[int64]bool) mismatch: %q", got)
	}
	if got := ToJson(map[string]any{`a`: 1}); got != `{"a":1}` {
		t.Fatalf("ToJson mismatch: %q", got)
	}
	if got := ToJsonPretty(map[string]any{`a`: 1}); !strings.Contains(got, "\n") {
		t.Fatalf("ToJsonPretty should be multiline: %q", got)
	}
	mapArray := A.MSX{{`id`: int64(7)}, {`label`: `second`}}
	if got, want := ToJson(mapArray), `[{"id":7},{"label":"second"}]`; got != want {
		t.Fatalf("ToJson dynamic map array mismatch: want=%q got=%q", want, got)
	}
	mapArrayWithNil := A.MSX{nil, {`id`: int64(7)}}
	if got, want := ToJson(mapArrayWithNil), `[null,{"id":7}]`; got != want {
		t.Fatalf("ToJson dynamic map array with nil map mismatch: want=%q got=%q", want, got)
	}
	mapArrayWithNilMsgp := ToMsgp(mapArrayWithNil)
	if !bytes.Equal(mapArrayWithNilMsgp, []byte{0x92, 0xc0, 0x81, 0xa2, 'i', 'd', 0xd3, 0, 0, 0, 0, 0, 0, 0, 7}) {
		t.Fatalf("MessagePack dynamic map array with nil map mismatch: %x", mapArrayWithNilMsgp)
	}
	var decodedMapArrayWithNil A.MSX
	if !FromMsgp(mapArrayWithNilMsgp, &decodedMapArrayWithNil) || len(decodedMapArrayWithNil) != 2 || decodedMapArrayWithNil[0] != nil {
		t.Fatalf("MessagePack dynamic map array nil-map round trip mismatch: %#v", decodedMapArrayWithNil)
	}
	if got, want := ToJsonPretty(mapArray), "[\n  {\n    \"id\": 7\n  },\n  {\n    \"label\": \"second\"\n  }\n]"; got != want {
		t.Fatalf("ToJsonPretty dynamic map array mismatch: want=%q got=%q", want, got)
	}
	emptyMapArray := A.MSX{}
	if ToJson(emptyMapArray) != `[]` || ToJsonPretty(emptyMapArray) != `[]` {
		t.Fatalf("ToJson empty dynamic map array mismatch")
	}
	var nilMapArray A.MSX
	if ToJson(nilMapArray) != `null` || ToJsonPretty(nilMapArray) != `null` {
		t.Fatalf("Go ToJson nil dynamic map array should encode null")
	}
	nilMapArrayMsgp := ToMsgp(nilMapArray)
	if !bytes.Equal(nilMapArrayMsgp, []byte{0xc0}) {
		t.Fatalf("MessagePack nil dynamic map array mismatch: %x", nilMapArrayMsgp)
	}
	var decodedNilMapArray A.MSX
	if !FromMsgp(nilMapArrayMsgp, &decodedNilMapArray) || decodedNilMapArray != nil {
		t.Fatalf("MessagePack nil dynamic map array round trip mismatch: %#v", decodedNilMapArray)
	}
	emptyMapArrayMsgp := ToMsgp(emptyMapArray)
	if !bytes.Equal(emptyMapArrayMsgp, []byte{0x90}) {
		t.Fatalf("MessagePack empty dynamic map array mismatch: %x", emptyMapArrayMsgp)
	}
	var decodedEmptyMapArray A.MSX
	if !FromMsgp(emptyMapArrayMsgp, &decodedEmptyMapArray) || decodedEmptyMapArray == nil || len(decodedEmptyMapArray) != 0 {
		t.Fatalf("MessagePack empty dynamic map array round trip mismatch: %#v", decodedEmptyMapArray)
	}
	if got := ToYaml(map[string]any{`a`: 1}); !strings.Contains(got, "a: 1") {
		t.Fatalf("ToYaml mismatch: %q", got)
	}

	if got := ToAX(A.X{1, 2}); len(got) != 2 {
		t.Fatalf("ToAX mismatch: %#v", got)
	}
	if got := ToAF([]any{`1.5`, 2}); !reflect.DeepEqual(got, []float64{1.5, 2}) {
		t.Fatalf("ToAF mismatch: %#v", got)
	}
	if got := ToMSX(map[string]any{`a`: 1}); got[`a`] != 1 {
		t.Fatalf("ToMSX mismatch: %#v", got)
	}
	if got := ToMSS(map[string]string{`a`: `b`}); got[`a`] != `b` {
		t.Fatalf("ToMSS mismatch: %#v", got)
	}
}

func TestGooseTimestampMessagePackFixture(t *testing.T) {
	cases := []struct {
		name string
		wire []byte
		want time.Time
	}{
		{
			name: "timestamp64",
			wire: []byte{0xD7, 0xFF, 0x1D, 0x6F, 0x34, 0x54, 0x65, 0xE1, 0x37, 0x58},
			want: time.Unix(1709258584, 123456789).UTC(),
		},
		{
			name: "timestamp32",
			wire: []byte{0xD6, 0xFF, 0x65, 0xE1, 0x37, 0x58},
			want: time.Unix(1709258584, 0).UTC(),
		},
		{
			name: "timestamp96_negative_seconds",
			wire: []byte{0xC7, 0x0C, 0xFF, 0x3A, 0xDE, 0x68, 0xB1, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF},
			want: time.Unix(-1, 987654321).UTC(),
		},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			var got time.Time
			if err := msgpack.Unmarshal(tc.wire, &got); err != nil {
				t.Fatalf("msgpack.Unmarshal timestamp: %v", err)
			}
			if !got.Equal(tc.want) {
				t.Fatalf("timestamp mismatch: want=%s got=%s", tc.want.Format(time.RFC3339Nano), got.Format(time.RFC3339Nano))
			}
		})
	}
}

func TestTimeParsingHelpers(t *testing.T) {
	if got, err := parseByteYear([]byte(`2024`)); err != nil || got != 2024 {
		t.Fatalf("parseByteYear mismatch: got=%d err=%v", got, err)
	}
	if got, err := parseByte2Digits('4', '2'); err != nil || got != 42 {
		t.Fatalf("parseByte2Digits mismatch: got=%d err=%v", got, err)
	}
	if got, err := parseByteNanoSec([]byte(`123456`)); err != nil || got != 123456000 {
		t.Fatalf("parseByteNanoSec mismatch: got=%d err=%v", got, err)
	}
	if got, err := bToi('9'); err != nil || got != 9 {
		t.Fatalf("bToi mismatch: got=%d err=%v", got, err)
	}
	if _, err := bToi('x'); err == nil {
		t.Fatalf("bToi should fail on non-digit")
	}

	if _, err := parseDateTime([]byte(`2024-02-29 23:59:58`), time.UTC); err != nil {
		t.Fatalf("parseDateTime valid value should not fail: %v", err)
	}
	if _, err := parseDateTime([]byte(`2024/02/29`), time.UTC); err == nil {
		t.Fatalf("parseDateTime should fail on bad separators")
	}
	if _, err := parseDateTime([]byte(`2024-02`), time.UTC); err == nil {
		t.Fatalf("parseDateTime should fail on invalid length")
	}

	// Keep test compilation coverage for type aliases that are commonly passed into converters.
	_ = M.SX{}
}

type ptrStringer struct{}

func (*ptrStringer) String() string { return "ptr" }

type boolStr string

func (b boolStr) String() string { return string(b) }

func TestNumericConvertersMoreBranches(t *testing.T) {
	i := int(1)
	u := uint(2)
	i8 := int8(3)
	i16 := int16(4)
	i32 := int32(5)
	i64 := int64(6)
	u8 := uint8(7)
	u16 := uint16(8)
	u32 := uint32(9)
	u64 := uint64(10)
	f32 := float32(11.5)
	f64 := float64(12.5)
	dur := time.Duration(13)
	var anyWrap any = `14`
	var nilInt *int

	if ToU(&i) != 1 || ToU(&u) != 2 || ToU(&i8) != 3 || ToU(&i16) != 4 || ToU(&i32) != 5 ||
		ToU(&i64) != 6 || ToU(&u8) != 7 || ToU(&u16) != 8 || ToU(&u32) != 9 || ToU(&u64) != 10 ||
		ToU(&f32) != 11 || ToU(&f64) != 12 || ToU(dur) != 13 || ToU(&anyWrap) != 14 ||
		ToU([]byte(`15.9`)) != 15 || ToU(false) != 0 || ToU(nilInt) != 0 || ToU([]byte(`x`)) != 0 {
		t.Fatalf("ToU branch mismatch")
	}

	if ToByte(&i) != 1 || ToByte(&u) != 2 || ToByte(&i8) != 3 || ToByte(&i16) != 4 || ToByte(&i32) != 5 ||
		ToByte(&i64) != 6 || ToByte(&u8) != 7 || ToByte(&u16) != 8 || ToByte(&u32) != 9 || ToByte(&u64) != 10 ||
		ToByte(&f32) != 11 || ToByte(&f64) != 12 || ToByte(dur) != 13 || ToByte(&anyWrap) != 14 ||
		ToByte([]byte(`15.9`)) != 15 || ToByte(false) != 0 || ToByte(nilInt) != 0 || ToByte([]byte(`x`)) != 0 {
		t.Fatalf("ToByte branch mismatch")
	}

	if ToI(&i) != 1 || ToI(&u) != 2 || ToI(&i8) != 3 || ToI(&i16) != 4 || ToI(&i32) != 5 ||
		ToI(&i64) != 6 || ToI(&u8) != 7 || ToI(&u16) != 8 || ToI(&u32) != 9 || ToI(&u64) != 10 ||
		ToI(&f32) != 11 || ToI(&f64) != 12 || ToI(dur) != 13 || ToI(&anyWrap) != 14 ||
		ToI([]byte(`15.9`)) != 15 || ToI(false) != 0 || ToI(nilInt) != 0 || ToI([]byte(`x`)) != 0 {
		t.Fatalf("ToI branch mismatch")
	}

	if ToF(&i) != 1 || ToF(&u) != 2 || ToF(&i8) != 3 || ToF(&i16) != 4 || ToF(&i32) != 5 ||
		ToF(&i64) != 6 || ToF(&u8) != 7 || ToF(&u16) != 8 || ToF(&u32) != 9 || ToF(&u64) != 10 ||
		ToF(&f32) != 11.5 || ToF(&f64) != 12.5 || ToF(dur) != 13 || ToF(&anyWrap) != 14 ||
		ToF([]byte(`15.9`)) != 15.9 || ToF(false) != 0 || ToF(nilInt) != 0 || ToF([]byte(`x`)) != 0 {
		t.Fatalf("ToF branch mismatch")
	}
}

func TestStringTimeBoolConvertersMoreBranches(t *testing.T) {
	i := int(1)
	u := uint(2)
	i8 := int8(3)
	i16 := int16(4)
	i32 := int32(5)
	i64 := int64(6)
	u8 := uint8(7)
	u16 := uint16(8)
	u32 := uint32(9)
	u64 := uint64(10)
	f32 := float32(11.5)
	f64 := float64(12.5)
	var anyWrap any = int64(13)
	var nilPS *ptrStringer

	assertToS := func(name string, got string, want string) {
		t.Helper()
		if got != want {
			t.Fatalf("ToS %s mismatch: want=%q got=%q", name, want, got)
		}
	}
	assertToS("*int", ToS(&i), `1`)
	assertToS("*uint", ToS(&u), `2`)
	assertToS("*int8", ToS(&i8), `3`)
	assertToS("*int16", ToS(&i16), `4`)
	assertToS("*int32", ToS(&i32), `5`)
	assertToS("*int64", ToS(&i64), `6`)
	assertToS("*uint8", ToS(&u8), `7`)
	assertToS("*uint16", ToS(&u16), `8`)
	assertToS("*uint32", ToS(&u32), `9`)
	assertToS("*uint64", ToS(&u64), `10`)
	assertToS("*float32", ToS(&f32), `11.5`)
	assertToS("*float64", ToS(&f64), `12.5`)
	assertToS("*any", ToS(&anyWrap), `13`)
	assertToS("bool", ToS(false), `false`)
	// nil typed pointer that implements fmt.Stringer still hits Stringer branch.
	assertToS("nil stringer pointer", ToS(nilPS), `ptr`)
	assertToS("default json", ToS(map[string]any{`x`: 1}), `{"x":1}`)

	now := time.Now().UTC().Truncate(time.Second)
	if got := ToTime(now); !got.Equal(now) {
		t.Fatalf("ToTime(time.Time) mismatch: %v", got)
	}
	if got := ToTime(&now); !got.Equal(now) {
		t.Fatalf("ToTime(*time.Time) mismatch: %v", got)
	}
	rawBytes := []byte(`2024-02-29 00:00:00`)
	if got := ToTime(&rawBytes); !got.Equal(time.Date(2024, time.February, 29, 0, 0, 0, 0, time.UTC)) {
		t.Fatalf("ToTime(*[]byte) mismatch: %v", got)
	}
	var wrapTime any = `2024-02-29 00:00:00`
	if got := ToTime(&wrapTime); got.IsZero() {
		t.Fatalf("ToTime(*any) should parse time")
	}
	if got := ToTime(struct{}{}); !got.IsZero() {
		t.Fatalf("ToTime(default) should return zero time, got %v", got)
	}

	// Pointer values follow the same truthiness as scalar numeric values.
	pi := 0
	pi2 := 2
	if ToBool(&pi) || !ToBool(&pi2) {
		t.Fatalf("ToBool pointer-int branch mismatch")
	}
	if ToBool(boolStr(`false`)) || !ToBool(boolStr(`yes`)) {
		t.Fatalf("ToBool stringer branch mismatch")
	}
	if ToBool(`no`) || !ToBool(`ok`) {
		t.Fatalf("ToBool string branch mismatch")
	}
	if ToBool(struct{}{}) {
		t.Fatalf("ToBool default branch should be false")
	}
}

func TestJson5AndContainerConverters(t *testing.T) {
	if got := json5fromMIX(map[int64]any{1: `x`}); got != `{1:"x"}` {
		t.Fatalf("json5fromMIX mismatch: %q", got)
	}
	if got := json5fromMIAX(map[int64][]any{2: []any{1, `a`}}); got != `{2:[1,"a"]}` {
		t.Fatalf("json5fromMIAX mismatch: %q", got)
	}
	if got := json5fromMSAX(map[string][]any{`k`: []any{1}}); got != `{"k":[1]}` {
		t.Fatalf("json5fromMSAX mismatch: %q", got)
	}
	if got := json5fromMSI(map[string]int64{`abc`: 1}); got != `{'abc':1}` {
		t.Fatalf("json5fromMSI mismatch: %q", got)
	}

	var b bytes.Buffer
	b.WriteString(`raw`)
	if ToJson5(b) != `raw` {
		t.Fatalf("ToJson5(bytes.Buffer) mismatch")
	}
	if ToJson5(`x`) != `"x"` || ToJson5([]byte(`x`)) != `"x"` || ToJson5(int(1)) != `1` ||
		ToJson5(int64(2)) != `2` || ToJson5(int32(3)) != `3` || ToJson5(uint(4)) != `4` ||
		ToJson5(uint64(5)) != `5` || ToJson5(uint32(6)) != `6` || ToJson5(float32(7.5)) != `7.5` ||
		ToJson5(float64(8.5)) != `8.5` || ToJson5(true) != `true` {
		t.Fatalf("ToJson5 scalar branches mismatch")
	}
	if ToJson5(M.IB{1: true}) != `{1:true}` || ToJson5(M.IX{1: `x`}) != `{1:"x"}` ||
		ToJson5(M.IAX{1: []any{`x`}}) != `{1:["x"]}` || ToJson5(M.SAX{`k`: []any{1}}) != `{"k":[1]}` ||
		ToJson5(M.SX{`k`: 1}) != `{"k":1}` || ToJson5(map[string]any{`k`: 1}) != `{"k":1}` ||
		ToJson5(M.SI{`k`: 1}) != `{'k':1}` || ToJson5(A.X{1, `x`}) != `[1,"x"]` || ToJson5([]any{1, `x`}) != `[1,"x"]` {
		t.Fatalf("ToJson5 map/array branches mismatch")
	}
	if got := ToJson5(struct{ A int }{A: 1}); got != `{"A":1}` {
		t.Fatalf("ToJson5 default marshal mismatch: %q", got)
	}

	if got := ToAX([]any{1, 2}); !reflect.DeepEqual(got, A.X{1, 2}) {
		t.Fatalf("ToAX([]any) mismatch: %#v", got)
	}
	if got := ToAX(`bad`); len(got) != 0 {
		t.Fatalf("ToAX invalid should be empty: %#v", got)
	}
	if got := ToAF([]float64{1, 2}); !reflect.DeepEqual(got, []float64{1, 2}) {
		t.Fatalf("ToAF([]float64) mismatch: %#v", got)
	}
	if got := ToAF(`bad`); len(got) != 0 {
		t.Fatalf("ToAF invalid should be empty: %#v", got)
	}
	if got := ToMSX(M.SX{`a`: 1}); got[`a`] != 1 {
		t.Fatalf("ToMSX(M.SX) mismatch: %#v", got)
	}
	if got := ToMSX(`bad`); len(got) != 0 {
		t.Fatalf("ToMSX invalid should be empty: %#v", got)
	}
	if got := ToMSS(M.SS{`a`: `b`}); got[`a`] != `b` {
		t.Fatalf("ToMSS(M.SS) mismatch: %#v", got)
	}
	if got := ToMSS(`bad`); len(got) != 0 {
		t.Fatalf("ToMSS invalid should be empty: %#v", got)
	}
}

func TestToBoolPointerAndNilBranches(t *testing.T) {
	i, iz := 1, 0
	u, uz := uint(1), uint(0)
	i8, i8z := int8(1), int8(0)
	i16, i16z := int16(1), int16(0)
	i32, i32z := int32(1), int32(0)
	i64, i64z := int64(1), int64(0)
	u8, u8z := uint8(1), uint8(0)
	u16, u16z := uint16(1), uint16(0)
	u32, u32z := uint32(1), uint32(0)
	u64, u64z := uint64(1), uint64(0)
	f32, f32z := float32(1), float32(0)
	f64, f64z := float64(1), float64(0)

	if !ToBool(&i) || ToBool(&iz) || !ToBool(&u) || ToBool(&uz) || !ToBool(&i8) || ToBool(&i8z) ||
		!ToBool(&i16) || ToBool(&i16z) || !ToBool(&i32) || ToBool(&i32z) || !ToBool(&i64) || ToBool(&i64z) ||
		!ToBool(&u8) || ToBool(&u8z) || !ToBool(&u16) || ToBool(&u16z) || !ToBool(&u32) || ToBool(&u32z) ||
		!ToBool(&u64) || ToBool(&u64z) || !ToBool(&f32) || ToBool(&f32z) || !ToBool(&f64) || ToBool(&f64z) {
		t.Fatalf("ToBool pointer numeric branches mismatch")
	}

	nilPointers := []any{
		(*int)(nil), (*uint)(nil), (*int8)(nil), (*int16)(nil), (*int32)(nil), (*int64)(nil),
		(*uint8)(nil), (*uint16)(nil), (*uint32)(nil), (*uint64)(nil), (*float32)(nil), (*float64)(nil),
	}
	for _, value := range nilPointers {
		if ToBool(value) {
			t.Fatalf("ToBool(%T(nil)) should be false", value)
		}
	}
}

func TestToTimeAndContainerNilBranches(t *testing.T) {
	var nilBytes *[]byte
	var nilStr *string
	var nilAny *any
	if got := ToTime(nilBytes); !got.IsZero() {
		t.Fatalf("ToTime(nil *[]byte) should be zero: %v", got)
	}
	if got := ToTime(nilStr); !got.IsZero() {
		t.Fatalf("ToTime(nil *string) should be zero: %v", got)
	}
	if got := ToTime(nilAny); !got.IsZero() {
		t.Fatalf("ToTime(nil *any) should be zero: %v", got)
	}

	if got := ToAX(nil); len(got) != 0 {
		t.Fatalf("ToAX(nil) should be empty: %#v", got)
	}
	if got := ToAF(nil); len(got) != 0 {
		t.Fatalf("ToAF(nil) should be empty: %#v", got)
	}
	if got := ToMSX(nil); len(got) != 0 {
		t.Fatalf("ToMSX(nil) should be empty: %#v", got)
	}
	if got := ToMSS(nil); len(got) != 0 {
		t.Fatalf("ToMSS(nil) should be empty: %#v", got)
	}
}

func TestConvertersAdditionalScalarAndDefaultBranches(t *testing.T) {
	var nilAny *any

	for _, tc := range []struct {
		name string
		in   any
		want uint64
	}{
		{name: "int", in: int(1), want: 1},
		{name: "uint", in: uint(2), want: 2},
		{name: "int8", in: int8(3), want: 3},
		{name: "int16", in: int16(4), want: 4},
		{name: "int32", in: int32(5), want: 5},
		{name: "int64", in: int64(6), want: 6},
		{name: "uint8", in: uint8(7), want: 7},
		{name: "uint16", in: uint16(8), want: 8},
		{name: "uint32", in: uint32(9), want: 9},
		{name: "float32", in: float32(10.9), want: 10},
		{name: "float64", in: float64(11.9), want: 11},
		{name: "bool true", in: true, want: 1},
		{name: "string int", in: `12`, want: 12},
		{name: "string float", in: `13.9`, want: 13},
		{name: "nil *any", in: nilAny, want: 0},
		{name: "default", in: struct{}{}, want: 0},
	} {
		if got := ToU(tc.in); got != tc.want {
			t.Fatalf("ToU %s mismatch: want=%d got=%d", tc.name, tc.want, got)
		}
	}

	for _, tc := range []struct {
		name string
		in   any
		want byte
	}{
		{name: "int", in: int(1), want: 1},
		{name: "uint", in: uint(2), want: 2},
		{name: "int8", in: int8(3), want: 3},
		{name: "int16", in: int16(4), want: 4},
		{name: "int32", in: int32(5), want: 5},
		{name: "int64", in: int64(6), want: 6},
		{name: "uint16", in: uint16(8), want: 8},
		{name: "uint32", in: uint32(9), want: 9},
		{name: "uint64", in: uint64(10), want: 10},
		{name: "float32", in: float32(11.9), want: 11},
		{name: "float64", in: float64(12.9), want: 12},
		{name: "bool true", in: true, want: 1},
		{name: "string int", in: `13`, want: 13},
		{name: "string float", in: `14.7`, want: 14},
		{name: "nil *any", in: nilAny, want: 0},
		{name: "default", in: struct{}{}, want: 0},
	} {
		if got := ToByte(tc.in); got != tc.want {
			t.Fatalf("ToByte %s mismatch: want=%d got=%d", tc.name, tc.want, got)
		}
	}

	for _, tc := range []struct {
		name string
		in   any
		want int64
	}{
		{name: "int64 fast path", in: int64(99), want: 99},
		{name: "int", in: int(1), want: 1},
		{name: "uint", in: uint(2), want: 2},
		{name: "int8", in: int8(3), want: 3},
		{name: "int16", in: int16(4), want: 4},
		{name: "int32", in: int32(5), want: 5},
		{name: "uint8", in: uint8(6), want: 6},
		{name: "uint16", in: uint16(7), want: 7},
		{name: "uint32", in: uint32(8), want: 8},
		{name: "uint64", in: uint64(9), want: 9},
		{name: "float32", in: float32(10.9), want: 10},
		{name: "float64", in: float64(11.9), want: 11},
		{name: "string int", in: `12`, want: 12},
		{name: "bool false", in: false, want: 0},
		{name: "nil *any", in: nilAny, want: 0},
		{name: "default", in: struct{}{}, want: 0},
	} {
		if got := ToI(tc.in); got != tc.want {
			t.Fatalf("ToI %s mismatch: want=%d got=%d", tc.name, tc.want, got)
		}
	}

	for _, tc := range []struct {
		name string
		in   any
		want float64
	}{
		{name: "float64 fast path", in: float64(99.5), want: 99.5},
		{name: "int", in: int(1), want: 1},
		{name: "uint", in: uint(2), want: 2},
		{name: "int8", in: int8(3), want: 3},
		{name: "int16", in: int16(4), want: 4},
		{name: "int32", in: int32(5), want: 5},
		{name: "int64", in: int64(6), want: 6},
		{name: "uint8", in: uint8(7), want: 7},
		{name: "uint16", in: uint16(8), want: 8},
		{name: "uint32", in: uint32(9), want: 9},
		{name: "uint64", in: uint64(10), want: 10},
		{name: "string", in: `12.5`, want: 12.5},
		{name: "bool true", in: true, want: 1},
		{name: "nil *any", in: nilAny, want: 0},
		{name: "default", in: struct{}{}, want: 0},
	} {
		if got := ToF(tc.in); got != tc.want {
			t.Fatalf("ToF %s mismatch: want=%v got=%v", tc.name, tc.want, got)
		}
	}
}

func TestToUPreservesLargeUnsignedText(t *testing.T) {
	const maxUint = `18446744073709551615`
	if got := ToU(maxUint); got != ^uint64(0) {
		t.Fatalf("ToU must preserve max uint64 string exactly, got %d", got)
	}
	if got := ToU([]byte(maxUint)); got != ^uint64(0) {
		t.Fatalf("ToU must preserve max uint64 bytes exactly, got %d", got)
	}
	if got := ToU(`9007199254740993`); got != uint64(9007199254740993) {
		t.Fatalf("ToU must not round values above JS safe integer range, got %d", got)
	}
	if got := ToU(`-1`); got != 0 {
		t.Fatalf("ToU must not wrap negative text into max uint64, got %d", got)
	}
	if got := ToU(`12.9`); got != 12 {
		t.Fatalf("ToU should keep decimal-string compatibility, got %d", got)
	}
}

func TestToSPreservesLargeUnsignedValues(t *testing.T) {
	const want = `9223372036854775885`
	large := uint64(1<<63) + 77
	if got := ToS(large); got != want {
		t.Fatalf("ToS must not format large uint64 as a negative int64, got %q", got)
	}
	if got := ToS(&large); got != want {
		t.Fatalf("ToS must not format *uint64 as a negative int64, got %q", got)
	}
}

func TestToSBoolToArrAndJson5AdditionalBranches(t *testing.T) {
	var nilAny *any

	if ToS(`plain`) != `plain` || ToS(uint(2)) != `2` || ToS(uint64(3)) != `3` || ToS(float64(4.5)) != `4.5` {
		t.Fatalf("ToS scalar branches mismatch")
	}
	if ToS(nilAny) != `` {
		t.Fatalf("ToS(nil *any) should be empty")
	}

	if !ToBool(true) || ToBool(false) || !ToBool(int8(1)) || ToBool(int16(0)) || !ToBool(uint8(1)) ||
		ToBool(uint16(0)) || !ToBool(float32(1)) || ToBool(float64(0)) {
		t.Fatalf("ToBool scalar branches mismatch")
	}
	for _, v := range []string{``, `0`, `f`, `false`, `no`, `n`, ` N `} {
		if ToBool(v) {
			t.Fatalf("ToBool false-string mismatch for %q", v)
		}
	}
	for _, v := range []boolStr{``, `0`, `f`, `false`, `no`, `n`, ` yes `} {
		got := ToBool(v)
		want := strings.TrimSpace(strings.ToLower(v.String()))
		expect := !(want == `` || want == `0` || want == `f` || want == `false` || want == `no` || want == `n`)
		if got != expect {
			t.Fatalf("ToBool stringer mismatch for %q: want=%v got=%v", v, expect, got)
		}
	}

	if got := ToArr(nil); len(got) != 0 {
		t.Fatalf("ToArr(nil) should be empty: %#v", got)
	}

	assertMapLike := func(name, got string, contains ...string) {
		t.Helper()
		if !strings.HasPrefix(got, "{") || !strings.HasSuffix(got, "}") {
			t.Fatalf("%s malformed map json5: %q", name, got)
		}
		if len(contains) > 1 && !strings.Contains(got, ",") {
			t.Fatalf("%s should contain comma for multi-entry map: %q", name, got)
		}
		for _, must := range contains {
			if !strings.Contains(got, must) {
				t.Fatalf("%s missing %q in %q", name, must, got)
			}
		}
	}

	assertMapLike("json5fromMIB", json5fromMIB(map[int64]bool{1: true, 2: false}), `1:true`, `2:false`)
	assertMapLike("json5fromMIX", json5fromMIX(map[int64]any{1: `x`, 2: 3}), `1:"x"`, `2:3`)
	assertMapLike("json5fromMIAX", json5fromMIAX(map[int64][]any{1: {`a`}, 2: {1}}), `1:["a"]`, `2:[1]`)
	assertMapLike("json5fromMSAX", json5fromMSAX(map[string][]any{`a`: {1}, `b`: {`x`}}), `"a":[1]`, `"b":["x"]`)
	assertMapLike("json5fromMSI", json5fromMSI(map[string]int64{`1`: 1, `abc`: 2, `a-b`: 3, ``: 4}), `'1':1`, `'abc':2`, `'a-b':3`, `'':4`)

	assertMapLike("ToJson5 map[int64]any", ToJson5(map[int64]any{1: `x`, 2: true}), `1:"x"`, `2:true`)
	assertMapLike("ToJson5 map[int64][]any", ToJson5(map[int64][]any{1: {`x`}, 2: {1}}), `1:["x"]`, `2:[1]`)
	assertMapLike("ToJson5 map[string][]any", ToJson5(map[string][]any{`a`: {1}, `b`: {`x`}}), `"a":[1]`, `"b":["x"]`)
	assertMapLike("ToJson5 map[string]int64", ToJson5(map[string]int64{`1`: 1, `abc`: 2}), `'1':1`, `'abc':2`)
}
