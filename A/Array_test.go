package A

import (
	"encoding/json"
	"math"
	"reflect"
	"testing"
	"time"

	"github.com/vmihailenco/msgpack/v5"
)

func TestToMsgp(t *testing.T) {
	m := []any{123, `abc`}
	if len(ToMsgp(m)) == 0 {
		t.Fatalf("ToMsgp should return bytes")
	}
}

func TestToJsonAndToMsgpPreserveNilAndEmptyDynamicArrayRoots(t *testing.T) {
	var nilValues []any
	if got := ToJson(nilValues); got != `null` {
		t.Fatalf("ToJson(nil []any) = %q, want null", got)
	}
	if got := string(ToMsgp(nilValues)); got != "\xC0" {
		t.Fatalf("ToMsgp(nil []any) = % X, want C0", []byte(got))
	}

	emptyValues := []any{}
	if got := ToJson(emptyValues); got != `[]` {
		t.Fatalf("ToJson(empty []any) = %q, want []", got)
	}
	if got := string(ToMsgp(emptyValues)); got != "\x90" {
		t.Fatalf("ToMsgp(empty []any) = % X, want 90", []byte(got))
	}
}

func TestToJsonAcceptsFiniteFloatAbove1e308(t *testing.T) {
	cases := []struct {
		value float64
		want  string
	}{
		{math.MaxFloat64, `1.7976931348623157e+308`},
		{math.Float64frombits(0x0010000000000000), `2.2250738585072014e-308`},
		{math.SmallestNonzeroFloat64, `5e-324`},
		{1.5e308, `1.5e+308`},
		{1e20, `100000000000000000000`},
		{1e21, `1e+21`},
		{1e6, `1000000`},
		{1e-6, `0.000001`},
		{1e-7, `1e-07`},
		{math.Nextafter(1, 2), `1.0000000000000002`},
		{1.0, `1`},
	}
	for _, tc := range cases {
		if got := JsonFloat(tc.value); got != tc.want {
			t.Errorf("JsonFloat(%g) = %q, want %q", tc.value, got, tc.want)
		}
	}
	if got, want := ToJson([]any{1.5e308}), `[1.5e+308]`; got != want {
		t.Fatalf("ToJson large finite float mismatch: want=%q got=%q", want, got)
	}
}

func TestJsonFloatRejectsNonFiniteValues(t *testing.T) {
	for name, value := range map[string]float64{
		"positive infinity": math.Inf(1),
		"negative infinity": math.Inf(-1),
		"NaN":               math.NaN(),
	} {
		t.Run(name, func(t *testing.T) {
			if got := JsonFloat(value); got != "" {
				t.Fatalf("JsonFloat(%v) = %q, want empty result", value, got)
			}
			if got := ToJson([]any{value}); got != "" {
				t.Fatalf("ToJson non-finite result = %q, want empty result", got)
			}
		})
	}
}

func TestJsonStringAndArrayEscaping(t *testing.T) {
	cases := []struct {
		name  string
		value string
		want  string
	}{
		{name: "html-and-unicode-separators", value: "<tag>&\u2028\u2029", want: `["\u003ctag\u003e\u0026\u2028\u2029"]`},
		{name: "control-characters", value: "quote\" slash\\ tab\t nul\x00", want: `["quote\" slash\\ tab\t nul\u0000"]`},
		{name: "invalid-utf8", value: string([]byte{0xff, 'x'}), want: `["\ufffdx"]`},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			if got := ToJson([]any{tc.value}); got != tc.want {
				t.Fatalf("ToJson string array mismatch: want=%q got=%q", tc.want, got)
			}
			if got, want := JsonString(tc.value), tc.want[1:len(tc.want)-1]; got != want {
				t.Fatalf("JsonString mismatch: want=%q got=%q", want, got)
			}
		})
	}
}

func TestToJsonDynamicArrayNestedValues(t *testing.T) {
	values := []any{
		nil,
		true,
		int64(-7),
		uint64(1),
		uint64(math.MaxUint64),
		1.5,
		float32(0.1),
		json.Number("0.100000000000000005"),
		"A<&\u2028",
		[]byte{0, 255},
		[]any{int64(1), "nested"},
		map[string]any{"z": int64(2), "a": nil},
		map[int]any{2: "two", -1: "minus"},
	}
	want := `[null,true,-7,1,18446744073709551615,1.5,0.1,0.100000000000000005,"A\u003c\u0026\u2028","AP8=",[1,"nested"],{"a":null,"z":2},{"-1":"minus","2":"two"}]`
	if got := ToJson(values); got != want {
		t.Fatalf("dynamic array JSON mismatch:\nwant %s\n got %s", want, got)
	}

	when := time.Date(2024, time.March, 1, 2, 3, 4, 123456789, time.UTC)
	if got, want := ToJson([]any{when}), `["2024-03-01T02:03:04.123456789Z"]`; got != want {
		t.Fatalf("dynamic array timestamp mismatch: want %s, got %s", want, got)
	}
}

func TestToMsgpDynamicArrayWireParity(t *testing.T) {
	values := []any{
		nil,
		true,
		int64(-7),
		uint64(1),
		uint64(math.MaxUint64),
		1.5,
		float32(0.1),
		"A",
		[]byte{0, 255},
		[]any{int64(1), "nested"},
	}
	want := []byte{
		0x9A,
		0xC0,
		0xC3,
		0xD3, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xF9,
		0xCF, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x01,
		0xCF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF,
		0xCB, 0x3F, 0xF8, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
		0xCA, 0x3D, 0xCC, 0xCC, 0xCD,
		0xA1, 'A',
		0xC4, 0x02, 0x00, 0xFF,
		0x92, 0xD3, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x01, 0xA6, 'n', 'e', 's', 't', 'e', 'd',
	}
	if got := ToMsgp(values); string(got) != string(want) {
		t.Fatalf("dynamic array MessagePack mismatch:\nwant % X\n got % X", want, got)
	}
}

func TestDynamicArraySerializationSupportsDeepNesting(t *testing.T) {
	const depth = 10000
	var nested any = int64(1)
	for range depth {
		nested = []any{nested}
	}
	values := []any{nested}

	wantJSON, err := json.Marshal(values)
	if err != nil {
		t.Fatalf("marshal deeply nested JSON oracle: %v", err)
	}
	if got := ToJson(values); got != string(wantJSON) {
		t.Fatalf("deeply nested JSON mismatch: want %q, got %q", wantJSON, got)
	}

	wantMsgpack, err := msgpack.Marshal(values)
	if err != nil {
		t.Fatalf("marshal deeply nested MessagePack oracle: %v", err)
	}
	if got := ToMsgp(values); string(got) != string(wantMsgpack) {
		t.Fatalf("deeply nested MessagePack mismatch: want % X, got % X", wantMsgpack, got)
	}

	var nestedMap any = map[string]any{"x": int64(1)}
	for range depth - 1 {
		nestedMap = []any{nestedMap}
	}
	mapValues := []any{nestedMap}
	wantMapJSON, err := json.Marshal(mapValues)
	if err != nil {
		t.Fatalf("marshal deeply nested map JSON oracle: %v", err)
	}
	if got := ToJson(mapValues); got != string(wantMapJSON) {
		t.Fatalf("deeply nested map JSON mismatch: want %q, got %q", wantMapJSON, got)
	}
	wantMapMsgpack, err := msgpack.Marshal(mapValues)
	if err != nil {
		t.Fatalf("marshal deeply nested map MessagePack oracle: %v", err)
	}
	if got := ToMsgp(mapValues); string(got) != string(wantMapMsgpack) {
		t.Fatalf("deeply nested map MessagePack mismatch: want % X, got % X", wantMapMsgpack, got)
	}
}

func TestJoinAndContainsHelpers(t *testing.T) {
	if got := StrJoin([]string{`a`, `b`, `c`}, `-`); got != `a-b-c` {
		t.Fatalf("StrJoin mismatch: %q", got)
	}
	if got := IntJoin([]int64{1, 2, 3}, `|`); got != `1|2|3` {
		t.Fatalf("IntJoin mismatch: %q", got)
	}
	if got := UIntJoin([]uint64{4, 5}, `,`); got != `4,5` {
		t.Fatalf("UIntJoin mismatch: %q", got)
	}
	if !StrContains([]string{`foo`, `bar`}, `bar`) {
		t.Fatalf("StrContains should find existing value")
	}
	if IntContains([]int64{1, 2, 3}, 9) {
		t.Fatalf("IntContains should not find missing value")
	}
}

func TestAppendAndConvertHelpers(t *testing.T) {
	ints := StrToInt([]string{`1`, ``, `x`, `2`})
	if !reflect.DeepEqual(ints, []int64{1, 0, 2}) {
		t.Fatalf("StrToInt mismatch: %#v", ints)
	}

	gotStr := StrAppendIfNotExists([]string{`x`, `y`}, `y`)
	if !reflect.DeepEqual(gotStr, []string{`x`, `y`}) {
		t.Fatalf("StrAppendIfNotExists should keep original: %#v", gotStr)
	}
	gotStr = StrsAppendIfNotExists(gotStr, []string{`y`, `z`})
	if !reflect.DeepEqual(gotStr, []string{`x`, `y`, `z`}) {
		t.Fatalf("StrsAppendIfNotExists mismatch: %#v", gotStr)
	}

	gotInt := IntAppendIfNotExists([]int64{1}, 1)
	if !reflect.DeepEqual(gotInt, []int64{1}) {
		t.Fatalf("IntAppendIfNotExists should keep original: %#v", gotInt)
	}
	gotInt = IntsAppendIfNotExists(gotInt, []int64{1, 2, 3})
	if !reflect.DeepEqual(gotInt, []int64{1, 2, 3}) {
		t.Fatalf("IntsAppendIfNotExists mismatch: %#v", gotInt)
	}
}

func TestStrToIntOverflowUsesParseIntSaturation(t *testing.T) {
	got := StrToInt([]string{
		"9223372036854775808",
		"-9223372036854775809",
		"9223372036854775807",
		"-9223372036854775808",
		"x",
		"",
		"+17",
		"-17",
	})
	want := []int64{1<<63 - 1, -1 << 63, 1<<63 - 1, -1 << 63, 0, 17, -17}
	if !reflect.DeepEqual(got, want) {
		t.Fatalf("StrToInt overflow mismatch: want=%v got=%v", want, got)
	}
}

func TestParseEmailAndFloatExist(t *testing.T) {
	emails := ParseEmail(` a@x.com, b@y.com , , c@z.com `, `Foo,Bar.<Q>(W)`)
	want := []string{
		`Foo_Bar__Q__W_<a@x.com>`,
		`Foo_Bar__Q__W_<b@y.com>`,
		`Foo_Bar__Q__W_<c@z.com>`,
	}
	if !reflect.DeepEqual(emails, want) {
		t.Fatalf("ParseEmail mismatch:\nwant=%#v\ngot=%#v", want, emails)
	}

	unicodeEmails := ParseEmail("\u00a0a@x.com\u3000,\u2003b@y.com\u00a0", "Móni,É.(Q)")
	wantUnicodeEmails := []string{
		"Móni_É__Q_<a@x.com>",
		"Móni_É__Q_<b@y.com>",
	}
	if !reflect.DeepEqual(unicodeEmails, wantUnicodeEmails) {
		t.Fatalf("ParseEmail Unicode whitespace/name mismatch:\nwant=%#v\ngot=%#v", wantUnicodeEmails, unicodeEmails)
	}
	if got := ParseEmail("\u00a0,\u3000", "Name"); len(got) != 0 {
		t.Fatalf("ParseEmail should skip addresses containing only Unicode whitespace: %#v", got)
	}

	if !FloatExist([]float64{1.2, 3.4}, 3.4) {
		t.Fatalf("FloatExist should find value")
	}
	if FloatExist([]float64{1.2, 3.4}, 9.9) {
		t.Fatalf("FloatExist should not find value")
	}
}
