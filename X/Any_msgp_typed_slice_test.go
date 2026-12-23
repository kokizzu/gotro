package X

import (
	"reflect"
	"testing"

	"github.com/vmihailenco/msgpack/v5"
)

func checkFromMsgpTypedSlice[T any](t *testing.T, name string, wire []byte, initial []T) {
	t.Helper()
	var want []T
	if initial != nil {
		want = append([]T{}, initial...)
	}
	got := append([]T(nil), initial...)
	if initial != nil && len(initial) == 0 {
		got = []T{}
	}
	err := msgpack.Unmarshal(wire, &want)
	ok := FromMsgp(wire, &got)
	if ok != (err == nil) {
		t.Fatalf("FromMsgp(%s) ok=%t, msgpack.Unmarshal error=%v", name, ok, err)
	}
	if !reflect.DeepEqual(got, want) {
		t.Fatalf("FromMsgp(%s) = %#v, msgpack.Unmarshal = %#v", name, got, want)
	}
}

func TestFromMsgpTypedSliceParity(t *testing.T) {
	checkFromMsgpTypedSlice(t, "bool", []byte{0x92, 0xc3, 0xc2}, []bool{false, true, true})
	checkFromMsgpTypedSlice(t, "i8", []byte{0x92, 0xd0, 0xfe, 0x01}, []int8{9})
	checkFromMsgpTypedSlice(t, "i8-wrap", []byte{0x91, 0xd1, 0, 0x80}, []int8{9})
	checkFromMsgpTypedSlice(t, "i16", []byte{0x92, 0xd1, 0xff, 0x00, 0xd1, 0x00, 0x03}, []int16{9})
	checkFromMsgpTypedSlice(t, "i32", []byte{0x92, 0xd2, 0xff, 0xff, 0xfe, 0xff, 0xd2, 0, 0, 0, 4}, []int32{9})
	checkFromMsgpTypedSlice(t, "i64", []byte{0x93, 0x01, 0xd3, 0, 0, 0, 0, 0, 0, 0, 2, 0xff}, []int64{9, 8, 7})
	checkFromMsgpTypedSlice(t, "string", []byte{0x92, 0xa1, 'x', 0xa1, 'y'}, []string{"old"})
	checkFromMsgpTypedSlice(t, "u16", []byte{0x92, 0xcd, 0x01, 0x00, 0xcd, 0x00, 0x06}, []uint16{9})
	checkFromMsgpTypedSlice(t, "u32", []byte{0x92, 0xce, 0, 1, 0, 0, 0xce, 0, 0, 0, 7}, []uint32{9})
	checkFromMsgpTypedSlice(t, "u64", []byte{0x92, 0xcf, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xcf, 0, 0, 0, 0, 0, 0, 0, 8}, []uint64{9})
	checkFromMsgpTypedSlice(t, "f32", []byte{0x92, 0xca, 0x3d, 0xcc, 0xcc, 0xcd, 0xca, 0x41, 0x40, 0, 0}, []float32{9})
	checkFromMsgpTypedSlice(t, "f64", []byte{0x92, 0xcb, 0x3f, 0xf8, 0, 0, 0, 0, 0, 0, 0xcb, 0x40, 0x04, 0, 0, 0, 0, 0, 0}, []float64{9})
	checkFromMsgpTypedSlice(t, "u8-array", []byte{0x92, 0x01, 0xcc, 0xff}, []uint8{9})
	checkFromMsgpTypedSlice(t, "u8-negative-array", []byte{0x91, 0xff}, []uint8{9})
	checkFromMsgpTypedSlice(t, "u8-wide-array", []byte{0x91, 0xcf, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff}, []uint8{9})
	checkFromMsgpTypedSlice(t, "u8-binary", []byte{0xc4, 0x02, 0x01, 0xff}, []uint8{9})
	checkFromMsgpTypedSlice(t, "u8-string", []byte{0xa2, 'o', 'k'}, []uint8{9})
	checkFromMsgpTypedSlice(t, "fixed-array", []byte{0x91, 0x92, 0x01, 0x02}, [][2]int64{{9, 8}})
	checkFromMsgpTypedSlice(t, "empty", []byte{0x90}, []int64{9})
	checkFromMsgpTypedSlice[int64](t, "nil", []byte{0xc0}, []int64{9})
	checkFromMsgpTypedSlice(t, "wrong-root", []byte{0x01}, []int64{9, 8})
	checkFromMsgpTypedSlice(t, "malformed", []byte{0x92, 0x01, 0xd9}, []int64{9, 8})
	checkFromMsgpTypedSlice(t, "trailing", []byte{0x91, 0x02, 0x01}, []int64{9})
	checkFromMsgpTypedSlice(t, "nil-element", []byte{0x92, 0xc0, 0x02}, []int64{9})
}
