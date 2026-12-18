package S

import (
	"fmt"
	"testing"
)

func TestDynamicArrayDecoderGoContract(t *testing.T) {
	jsonValues, jsonOK := JsonAsArr(`[-7,9,9007199254740993,18446744073709551616,1.25,"123"]`)
	if !jsonOK || len(jsonValues) != 6 {
		t.Fatalf("valid JSON array mismatch: %#v, %v", jsonValues, jsonOK)
	}
	for index, want := range []float64{-7, 9, 9007199254740992, 18446744073709551616, 1.25} {
		got, ok := jsonValues[index].(float64)
		if !ok || got != want {
			t.Errorf("JSON dynamic number at %d mismatch: want float64(%v), got %#v", index, want, jsonValues[index])
		}
	}
	if jsonValues[5] != "123" {
		t.Errorf("numeric-looking JSON string changed type: %#v", jsonValues[5])
	}
	if got, ok := JsonAsArr("null"); !ok || got != nil {
		t.Errorf("JSON null array mismatch: %#v, %v", got, ok)
	}
	if got, ok := JsonAsArr("[]"); !ok || got == nil || len(got) != 0 {
		t.Errorf("empty JSON array mismatch: %#v, %v", got, ok)
	}
	for _, source := range []string{"", "{}", "1", "[", `[1e400]`} {
		if _, ok := JsonAsArr(source); ok {
			t.Errorf("JsonAsArr(%q) should fail", source)
		}
	}

	msgpValues := []byte{0x95, 0xFF, 0x09, 0xCB, 0x3F, 0xF8, 0, 0, 0, 0, 0, 0, 0xA1, 'x', 0xC0, 0x00}
	decoded, msgpOK := MsgpAsArr(msgpValues)
	if !msgpOK || len(decoded) != 5 {
		t.Fatalf("MessagePack first array mismatch: %#v, %v", decoded, msgpOK)
	}
	if fmt.Sprint(decoded[0]) != "-1" || fmt.Sprint(decoded[1]) != "9" || fmt.Sprint(decoded[2]) != "1.5" || decoded[3] != "x" || decoded[4] != nil {
		t.Errorf("MessagePack dynamic array values mismatch: %#v", decoded)
	}
	if got, ok := MsgpAsArr([]byte{0xC0}); !ok || got != nil {
		t.Errorf("MessagePack nil array mismatch: %#v, %v", got, ok)
	}
	if got, ok := MsgpAsArr([]byte{0x90}); !ok || got == nil || len(got) != 0 {
		t.Errorf("empty MessagePack array mismatch: %#v, %v", got, ok)
	}
	for _, source := range [][]byte{{0x80}, {0x91}, {0x92, 0x01}} {
		if _, ok := MsgpAsArr(source); ok {
			t.Errorf("MsgpAsArr(%x) should fail", source)
		}
	}
}
