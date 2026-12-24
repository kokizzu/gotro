package X

import "testing"

func equalInt64Slices(got, want []int64) bool {
	if len(got) != len(want) {
		return false
	}
	for i := range got {
		if got[i] != want[i] {
			return false
		}
	}
	return true
}

func equalStringInt64Maps(got, want map[string][]int64) bool {
	if len(got) != len(want) {
		return false
	}
	for key, wantValue := range want {
		gotValue, ok := got[key]
		if !ok || !equalInt64Slices(gotValue, wantValue) {
			return false
		}
	}
	return true
}

func TestFromMsgpTypedSliceMapParity(t *testing.T) {
	tests := []struct {
		name string
		wire []byte
		want map[string][]int64
	}{
		{
			name: "multiple-values-trailing-data",
			wire: []byte{0x82, 0xa1, 'a', 0x92, 0x01, 0x02, 0xa1, 'b', 0x91, 0x03, 0x01},
			want: map[string][]int64{"a": {1, 2}, "b": {3}},
		},
		{
			name: "nil-and-empty-values",
			wire: []byte{0x82, 0xa1, 'n', 0xc0, 0xa1, 'e', 0x90},
			want: map[string][]int64{"n": nil, "e": {}},
		},
		{
			name: "duplicate-key-keeps-last-value",
			wire: []byte{0x82, 0xa1, 'a', 0x91, 0x01, 0xa1, 'a', 0x91, 0x02},
			want: map[string][]int64{"a": {2}},
		},
		{
			name: "empty-map",
			wire: []byte{0x80},
			want: map[string][]int64{},
		},
	}

	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			got := map[string][]int64{"keep": {9}}
			if !FromMsgp(test.wire, &got) {
				t.Fatal("FromMsgp returned false")
			}
			want := make(map[string][]int64, len(test.want)+1)
			want["keep"] = []int64{9}
			for key, value := range test.want {
				want[key] = value
			}
			if !equalStringInt64Maps(got, want) {
				t.Fatalf("FromMsgp = %#v, want %#v", got, want)
			}
		})
	}

	integerKeyMap := map[int64][]int64{9: nil}
	integerWire := []byte{0x81, 0x02, 0x92, 0x01, 0x02}
	if !FromMsgp(integerWire, &integerKeyMap) {
		t.Fatal("FromMsgp(integer key) returned false")
	}
	if len(integerKeyMap) != 2 || !equalInt64Slices(integerKeyMap[2], []int64{1, 2}) {
		t.Fatalf("FromMsgp(integer key) = %#v, want key 9 preserved and key 2 = [1 2]", integerKeyMap)
	}
	if _, ok := integerKeyMap[9]; !ok {
		t.Fatalf("FromMsgp(integer key) = %#v, want key 9 preserved", integerKeyMap)
	}

	var nilMap map[string][]int64 = map[string][]int64{"keep": {9}}
	if !FromMsgp([]byte{0xc0}, &nilMap) || len(nilMap) != 0 {
		t.Fatalf("FromMsgp(nil map) = %#v, want empty map", nilMap)
	}
}
