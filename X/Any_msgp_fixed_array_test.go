package X

import (
	"reflect"
	"testing"

	"github.com/vmihailenco/msgpack/v5"
)

func checkFromMsgpFixedArray[T any](t *testing.T, name string, wire []byte, initial [2]T) {
	t.Helper()
	want := initial
	got := initial
	err := msgpack.Unmarshal(wire, &want)
	ok := FromMsgp(wire, &got)
	if ok != (err == nil) {
		t.Fatalf("FromMsgp(%s) ok=%t, msgpack.Unmarshal error=%v", name, ok, err)
	}
	if !reflect.DeepEqual(got, want) {
		t.Fatalf("FromMsgp(%s) = %#v, msgpack.Unmarshal = %#v", name, got, want)
	}
}

func TestFromMsgpFixedArrayParity(t *testing.T) {
	checkFromMsgpFixedArray(t, "i64", []byte{0x92, 0x01, 0x02}, [2]int64{9, 8})
	checkFromMsgpFixedArray(t, "string", []byte{0x92, 0xa1, 'x', 0xa1, 'y'}, [2]string{"old", "value"})
	checkFromMsgpFixedArray(t, "bool", []byte{0x92, 0xc3, 0xc2}, [2]bool{false, true})
	checkFromMsgpFixedArray(t, "nested", []byte{0x92, 0x92, 0x01, 0x02, 0x92, 0x03, 0x04}, [2][2]int64{{9, 8}, {7, 6}})
	checkFromMsgpFixedArray(t, "short", []byte{0x91, 0x02}, [2]int64{9, 8})
	checkFromMsgpFixedArray(t, "long", []byte{0x93, 0x02, 0x0a, 0x63}, [2]int64{9, 8})
	checkFromMsgpFixedArray(t, "nil", []byte{0xc0}, [2]int64{9, 8})
	checkFromMsgpFixedArray(t, "wrong-root", []byte{0x01}, [2]int64{9, 8})
	checkFromMsgpFixedArray(t, "malformed", []byte{0x92, 0x01, 0xd9}, [2]int64{9, 8})
	checkFromMsgpFixedArray(t, "trailing", []byte{0x92, 0x02, 0x03, 0x01}, [2]int64{9, 8})
}
