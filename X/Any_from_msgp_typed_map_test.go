package X

import (
	"reflect"
	"testing"

	"github.com/vmihailenco/msgpack/v5"
)

func cloneMessagePackMap[K comparable, V any](source map[K]V) map[K]V {
	if source == nil {
		return nil
	}
	result := make(map[K]V, len(source))
	for key, value := range source {
		result[key] = value
	}
	return result
}

func checkFromMsgpMap[K comparable, V any](t *testing.T, name string, wire []byte, initial map[K]V) {
	t.Helper()
	want := cloneMessagePackMap(initial)
	got := cloneMessagePackMap(initial)
	err := msgpack.Unmarshal(wire, &want)
	ok := FromMsgp(wire, &got)
	if ok != (err == nil) {
		t.Fatalf("FromMsgp(%s) ok=%t, msgpack.Unmarshal error=%v", name, ok, err)
	}
	if !reflect.DeepEqual(got, want) {
		t.Fatalf("FromMsgp(%s) = %#v, msgpack.Unmarshal = %#v", name, got, want)
	}
}

func TestFromMsgpTypedMapParity(t *testing.T) {
	values := []struct {
		name  string
		value any
	}{
		{name: "string-key-i64-value", value: map[string]int64{"k": 7}},
		{name: "bool-key-i64-value", value: map[bool]int64{true: 7}},
		{name: "f32-key-string-value", value: map[float32]string{1.5: "f32"}},
		{name: "f64-key-bool-value", value: map[float64]bool{-2.5: true}},
		{name: "i8-key-bool-value", value: map[int8]bool{-2: true}},
		{name: "i16-key-string-value", value: map[int16]string{3: "x"}},
		{name: "i32-key-f32-value", value: map[int32]float32{2: 0.1}},
		{name: "i64-key-u64-value", value: map[int64]uint64{10: ^uint64(0)}},
		{name: "u8-key-string-value", value: map[uint8]string{5: "five"}},
		{name: "u16-key-i32-value", value: map[uint16]int32{4: 7}},
		{name: "u32-key-string-value", value: map[uint32]string{^uint32(0): "max32"}},
		{name: "u64-key-i64-value", value: map[uint64]int64{^uint64(0): -7}},
	}
	for _, test := range values {
		t.Run(test.name, func(t *testing.T) {
			wire, err := msgpack.Marshal(test.value)
			if err != nil {
				t.Fatalf("msgpack.Marshal(%T): %v", test.value, err)
			}
			switch test.value.(type) {
			case map[string]int64:
				checkFromMsgpMap(t, test.name, wire, map[string]int64{"keep": 9})
			case map[bool]int64:
				checkFromMsgpMap(t, test.name, wire, map[bool]int64{false: 9})
			case map[float32]string:
				checkFromMsgpMap(t, test.name, wire, map[float32]string{2.5: "keep"})
			case map[float64]bool:
				checkFromMsgpMap(t, test.name, wire, map[float64]bool{2.5: false})
			case map[int8]bool:
				checkFromMsgpMap(t, test.name, wire, map[int8]bool{1: false})
			case map[int16]string:
				checkFromMsgpMap(t, test.name, wire, map[int16]string{1: "keep"})
			case map[int32]float32:
				checkFromMsgpMap(t, test.name, wire, map[int32]float32{1: 2})
			case map[int64]uint64:
				checkFromMsgpMap(t, test.name, wire, map[int64]uint64{1: 2})
			case map[uint8]string:
				checkFromMsgpMap(t, test.name, wire, map[uint8]string{1: "keep"})
			case map[uint16]int32:
				checkFromMsgpMap(t, test.name, wire, map[uint16]int32{1: 2})
			case map[uint32]string:
				checkFromMsgpMap(t, test.name, wire, map[uint32]string{1: "keep"})
			case map[uint64]int64:
				checkFromMsgpMap(t, test.name, wire, map[uint64]int64{1: 2})
			default:
				t.Fatalf("unexpected test map type %T", test.value)
			}
		})
	}
}

func TestFromMsgpTypedMapNilAndFailureParity(t *testing.T) {
	destination := map[string]int64{"keep": 9}
	if !FromMsgp([]byte{0xc0}, &destination) || destination != nil {
		t.Fatalf("FromMsgp(nil) = %#v, want nil", destination)
	}

	destination = map[string]int64{"keep": 9}
	malformed := []byte{0x82, 0xa1, 'a', 0x01, 0xa1, 'b', 0xd9}
	if FromMsgp(malformed, &destination) {
		t.Fatal("FromMsgp accepted a truncated second map value")
	}
	wantPartial := map[string]int64{"keep": 9, "a": 1}
	if !reflect.DeepEqual(destination, wantPartial) {
		t.Fatalf("failed FromMsgp map = %#v, want Go decoder's partial map %#v", destination, wantPartial)
	}

	withTrailing := []byte{0x81, 0xa1, 'k', 0xd3, 0, 0, 0, 0, 0, 0, 0, 7, 0x01}
	destination = map[string]int64{"keep": 9}
	if !FromMsgp(withTrailing, &destination) || destination["k"] != 7 || destination["keep"] != 9 {
		t.Fatalf("FromMsgp with trailing data = %#v, want decoded map", destination)
	}

	nilValue := map[string]int64{"keep": 9}
	if !FromMsgp([]byte{0x81, 0xa1, 'k', 0xc0}, &nilValue) || nilValue["k"] != 0 || nilValue["keep"] != 9 {
		t.Fatalf("FromMsgp(nil value) = %#v, want zero value at k and keep preserved", nilValue)
	}

	nilKey := map[int64]int64{9: 9}
	if !FromMsgp([]byte{0x81, 0xc0, 0x07}, &nilKey) || nilKey[0] != 7 || nilKey[9] != 9 {
		t.Fatalf("FromMsgp(nil key) = %#v, want zero key and keep preserved", nilKey)
	}

	floatDuplicate := map[float64]int64{2.5: 9}
	duplicateFloatKey := []byte{0x82, 0xcb, 0x3f, 0xf8, 0, 0, 0, 0, 0, 0, 0x01, 0xcb, 0x3f, 0xf8, 0, 0, 0, 0, 0, 0, 0x02}
	if !FromMsgp(duplicateFloatKey, &floatDuplicate) || floatDuplicate[1.5] != 2 || floatDuplicate[2.5] != 9 {
		t.Fatalf("FromMsgp(duplicate float key) = %#v, want last duplicate and keep preserved", floatDuplicate)
	}
}
