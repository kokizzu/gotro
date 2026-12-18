package S

import (
	"fmt"
	"testing"
)

func TestDynamicMapDecoderGoContract(t *testing.T) {
	jsonMap, jsonOK := JsonAsMap(`{"signed":-7,"whole":9,"wide":9007199254740993,"beyond_u64":18446744073709551616,"fraction":1.25,"text":"123"}`)
	if !jsonOK {
		t.Fatal("valid JSON map should decode")
	}
	for key, want := range map[string]float64{
		"signed":     -7,
		"whole":      9,
		"wide":       9007199254740992,
		"beyond_u64": 18446744073709551616,
		"fraction":   1.25,
	} {
		got, ok := jsonMap[key].(float64)
		if !ok || got != want {
			t.Errorf("JSON dynamic number %q mismatch: want float64(%v), got %#v", key, want, jsonMap[key])
		}
	}
	if jsonMap["text"] != "123" {
		t.Errorf("numeric-looking JSON string changed type: %#v", jsonMap["text"])
	}
	if got, ok := JsonAsMap("null"); !ok || got != nil {
		t.Errorf("JSON null map mismatch: %#v, %v", got, ok)
	}
	if got, ok := JsonAsMap("{}"); !ok || got == nil || len(got) != 0 {
		t.Errorf("empty JSON map mismatch: %#v, %v", got, ok)
	}
	for _, source := range []string{"", "[]", "1", "{", `{"n":1e400}`} {
		if _, ok := JsonAsMap(source); ok {
			t.Errorf("JsonAsMap(%q) should fail", source)
		}
	}

	msgpMap := []byte{
		0x84,
		0xC4, 0x01, 'k', 0x01, // binary key
		0xC0, 0x02, // nil key becomes the empty string
		0xA1, 'x', 0x01,
		0xA1, 'x', 0x02, // last duplicate wins
		0x00, // trailing value is ignored
	}
	decoded, msgpOK := MsgpAsMap(msgpMap)
	if !msgpOK || len(decoded) != 3 || fmt.Sprint(decoded["k"]) != "1" || fmt.Sprint(decoded[""]) != "2" || fmt.Sprint(decoded["x"]) != "2" {
		t.Errorf("MessagePack map decoding mismatch: %#v, %v", decoded, msgpOK)
	}
	if got, ok := MsgpAsMap([]byte{0xC0}); !ok || got != nil {
		t.Errorf("MessagePack nil map mismatch: %#v, %v", got, ok)
	}
	if got, ok := MsgpAsMap([]byte{0x80}); !ok || got == nil || len(got) != 0 {
		t.Errorf("empty MessagePack map mismatch: %#v, %v", got, ok)
	}
	for _, source := range [][]byte{{0x91, 0x01}, {0x81, 0x01, 0x00}, {0x81}} {
		if _, ok := MsgpAsMap(source); ok {
			t.Errorf("MsgpAsMap(%x) should fail", source)
		}
	}
}
