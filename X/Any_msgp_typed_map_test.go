package X

import (
	"bytes"
	"testing"

	"github.com/vmihailenco/msgpack/v5"
)

func TestToMsgpTypedMapParity(t *testing.T) {
	tests := []struct {
		name  string
		value any
		want  []byte
	}{
		{name: "string-key-i64-value", value: map[string]int64{"k": 7}, want: []byte{0x81, 0xa1, 'k', 0xd3, 0, 0, 0, 0, 0, 0, 0, 7}},
		{name: "bool-key-i64-value", value: map[bool]int64{true: 7}, want: []byte{0x81, 0xc3, 0xd3, 0, 0, 0, 0, 0, 0, 0, 7}},
		{name: "f32-key-string-value", value: map[float32]string{1.5: "f32"}, want: []byte{0x81, 0xca, 0x3f, 0xc0, 0, 0, 0xa3, 'f', '3', '2'}},
		{name: "f64-key-bool-value", value: map[float64]bool{-2.5: true}, want: []byte{0x81, 0xcb, 0xc0, 0x04, 0, 0, 0, 0, 0, 0, 0xc3}},
		{name: "i8-key-bool-value", value: map[int8]bool{-2: true}, want: []byte{0x81, 0xd0, 0xfe, 0xc3}},
		{name: "i16-key-string-value", value: map[int16]string{3: "x"}, want: []byte{0x81, 0xd1, 0, 3, 0xa1, 'x'}},
		{name: "i32-key-f32-value", value: map[int32]float32{2: 0.1}, want: []byte{0x81, 0xd2, 0, 0, 0, 2, 0xca, 0x3d, 0xcc, 0xcc, 0xcd}},
		{name: "i64-key-u64-value", value: map[int64]uint64{10: ^uint64(0)}, want: []byte{0x81, 0xd3, 0, 0, 0, 0, 0, 0, 0, 10, 0xcf, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff}},
		{name: "u8-key-string-value", value: map[uint8]string{5: "five"}, want: []byte{0x81, 0xcc, 5, 0xa4, 'f', 'i', 'v', 'e'}},
		{name: "u16-key-i32-value", value: map[uint16]int32{4: 7}, want: []byte{0x81, 0xcd, 0, 4, 0xd2, 0, 0, 0, 7}},
		{name: "u32-key-string-value", value: map[uint32]string{^uint32(0): "max32"}, want: []byte{0x81, 0xce, 0xff, 0xff, 0xff, 0xff, 0xa5, 'm', 'a', 'x', '3', '2'}},
		{name: "u64-key-i64-value", value: map[uint64]int64{^uint64(0): -7}, want: []byte{0x81, 0xcf, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xd3, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xf9}},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			standard, err := msgpack.Marshal(test.value)
			if err != nil {
				t.Fatalf("msgpack.Marshal(%T): %v", test.value, err)
			}
			if !bytes.Equal(standard, test.want) {
				t.Fatalf("msgpack.Marshal(%T) = % X, want % X", test.value, standard, test.want)
			}
			if got := ToMsgp(test.value); !bytes.Equal(got, test.want) {
				t.Fatalf("ToMsgp(%T) = % X, want % X", test.value, got, test.want)
			}
		})
	}
}
