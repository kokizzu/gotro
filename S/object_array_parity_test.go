package S

import "testing"

func TestCheckedObjectArrayDecoders(t *testing.T) {
	jsonValues, jsonOK := JsonAsObjArr(`[{"name":"Ada","name":"Grace","nested":{"ok":true},"count":7},null]`)
	if !jsonOK || len(jsonValues) != 2 {
		t.Fatalf("JSON object array mismatch: %#v, %v", jsonValues, jsonOK)
	}
	if jsonValues[0]["name"] != "Grace" || jsonValues[0]["count"] != float64(7) {
		t.Fatalf("JSON duplicate/numeric value mismatch: %#v", jsonValues[0])
	}
	nested, nestedOK := jsonValues[0]["nested"].(map[string]any)
	if !nestedOK || nested["ok"] != true || jsonValues[1] != nil {
		t.Fatalf("JSON nested/null values mismatch: %#v", jsonValues)
	}
	if values, ok := JsonAsObjArr("null"); !ok || values != nil {
		t.Fatalf("JSON null root mismatch: %#v, %v", values, ok)
	}
	if values, ok := JsonAsObjArr("[]"); !ok || values == nil || len(values) != 0 {
		t.Fatalf("JSON empty array mismatch: %#v, %v", values, ok)
	}
	for _, source := range []string{"", "{}", "[{},1]", "[{]"} {
		if _, ok := JsonAsObjArr(source); ok {
			t.Errorf("JsonAsObjArr(%q) should fail", source)
		}
	}

	msgpInput := []byte{
		0x92,
		0x86,
		0xa1, 'a', 0xa3, 'o', 'n', 'e',
		0xc4, 0x01, 'b', 0xa3, 't', 'w', 'o',
		0xa0, 0xa3, 'o', 'l', 'd',
		0xc0, 0xa3, 'n', 'i', 'l',
		0xa1, 'd', 0xa3, 'o', 'l', 'd',
		0xc4, 0x01, 'd', 0xa3, 'n', 'e', 'w',
		0xc0, 0x01, // A trailing value is ignored, like msgpack.Unmarshal.
	}
	msgpValues, msgpOK := MsgpAsObjArr(msgpInput)
	if !msgpOK || len(msgpValues) != 2 {
		t.Fatalf("MessagePack object array mismatch: %#v, %v", msgpValues, msgpOK)
	}
	for key, want := range map[string]string{"a": "one", "b": "two", "": "nil", "d": "new"} {
		if got := msgpValues[0][key]; got != want {
			t.Errorf("MessagePack key %q mismatch: want=%q got=%#v", key, want, got)
		}
	}
	if msgpValues[1] != nil {
		t.Errorf("MessagePack null element mismatch: %#v", msgpValues[1])
	}
	if values, ok := MsgpAsObjArr([]byte{0xc0}); !ok || values != nil {
		t.Errorf("MessagePack nil root mismatch: %#v, %v", values, ok)
	}
	if values, ok := MsgpAsObjArr([]byte{0x90}); !ok || values == nil || len(values) != 0 {
		t.Errorf("MessagePack empty array mismatch: %#v, %v", values, ok)
	}
	for _, source := range [][]byte{
		{0x80},
		{0x91, 0x01},
		{0x91, 0x81, 0x01, 0xa3, 'o', 'n', 'e'},
		{0x92, 0x81},
	} {
		if _, ok := MsgpAsObjArr(source); ok {
			t.Errorf("MsgpAsObjArr(%x) should fail", source)
		}
	}
}
