package X

import (
	"testing"

	"github.com/vmihailenco/msgpack/v5"
)

func TestFromMsgpTypedMapArrayValuesParity(t *testing.T) {
	tests := []struct {
		name  string
		value any
	}{
		{name: "fixed-int64-array", value: map[string][2]int64{"keep": {9, 8}}},
		{name: "fixed-bool-array", value: map[string][2]bool{"keep": {false, true}}},
		{name: "fixed-float32-array", value: map[string][2]float32{"keep": {3.5, 4.5}}},
		{name: "fixed-float64-array", value: map[string][2]float64{"keep": {3.5, 4.5}}},
		{name: "fixed-string-array", value: map[string][2]string{"keep": {"old", "value"}}},
		{name: "signed-key-fixed-array", value: map[int64][2]string{9: {"old", "value"}}},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			wire := msgpTypedMapArrayFixtureWire(t, test.name)
			switch initial := test.value.(type) {
			case map[string][2]int64:
				checkFromMsgpMap(t, test.name, wire, initial)
			case map[string][2]bool:
				checkFromMsgpMap(t, test.name, wire, initial)
			case map[string][2]float32:
				checkFromMsgpMap(t, test.name, wire, initial)
			case map[string][2]float64:
				checkFromMsgpMap(t, test.name, wire, initial)
			case map[string][2]string:
				checkFromMsgpMap(t, test.name, wire, initial)
			case map[int64][2]string:
				checkFromMsgpMap(t, test.name, wire, initial)
			default:
				t.Fatalf("unexpected test map type %T", test.value)
			}
		})
	}
}

func TestFromMsgpTypedMapFixedArrayShapeParity(t *testing.T) {
	for _, test := range []struct {
		name  string
		value []int64
	}{
		{name: "short-array", value: []int64{2}},
		{name: "long-array", value: []int64{2, 10, 99}},
	} {
		t.Run(test.name, func(t *testing.T) {
			wire, err := msgpack.Marshal(map[string][]int64{"values": test.value})
			if err != nil {
				t.Fatalf("msgpack.Marshal: %v", err)
			}
			checkFromMsgpMap(t, test.name, wire, map[string][2]int64{"keep": {9, 8}})
		})
	}

	nilWire, err := msgpack.Marshal(map[string][]int64{"values": nil})
	if err != nil {
		t.Fatalf("msgpack.Marshal nil slice: %v", err)
	}
	checkFromMsgpMap(t, "nil-value", nilWire, map[string][2]int64{"keep": {9, 8}})

	malformed := []byte{0x81, 0xa6, 'v', 'a', 'l', 'u', 'e', 's', 0x92, 0xd3, 0, 0, 0, 0, 0, 0, 0, 1, 0xd9}
	checkFromMsgpMap(t, "malformed-array", malformed, map[string][2]int64{"keep": {9, 8}})

	trailing := append(msgpTypedMapArrayFixtureWire(t, "fixed-int64-array"), 0x01)
	checkFromMsgpMap(t, "trailing-data", trailing, map[string][2]int64{"keep": {9, 8}})
}

func TestFromMsgpTypedMapNestedFixedArrayParity(t *testing.T) {
	wire, err := msgpack.Marshal(map[string][3][3]int64{"values": {{1, 2, 3}, {4, 5, 6}, {7, 8, 9}}})
	if err != nil {
		t.Fatalf("msgpack.Marshal nested fixed array map: %v", err)
	}
	checkFromMsgpMap(t, "nested-fixed-array", wire, map[string][3][3]int64{"keep": {{9, 8, 7}, {6, 5, 4}, {3, 2, 1}}})
}
