package X

import (
	"testing"
)

func equalNestedInt64Slices(got, want [][]int64) bool {
	if len(got) != len(want) {
		return false
	}
	for i := range got {
		if len(got[i]) != len(want[i]) {
			return false
		}
		for j := range got[i] {
			if got[i][j] != want[i][j] {
				return false
			}
		}
	}
	return true
}

func TestFromMsgpNestedTypedSlicesParity(t *testing.T) {
	tests := []struct {
		name string
		wire []byte
		want [][]int64
	}{
		{
			name: "nested-rows-with-empty-row-and-trailing-value",
			wire: []byte{0x93, 0x93, 0x01, 0x02, 0x03, 0x90, 0x91, 0x04, 0x01},
			want: [][]int64{{1, 2, 3}, {}, {4}},
		},
		{
			name: "nil-row-is-empty-in-goose-view",
			wire: []byte{0x93, 0x91, 0x01, 0xc0, 0x91, 0x02},
			want: [][]int64{{1}, nil, {2}},
		},
		{
			name: "empty-and-nil-rows",
			wire: []byte{0x92, 0x90, 0xc0},
			want: [][]int64{{}, nil},
		},
		{
			name: "empty-root",
			wire: []byte{0x90},
			want: [][]int64{},
		},
	}

	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			got := [][]int64{{99}}
			if !FromMsgp(test.wire, &got) {
				t.Fatal("FromMsgp returned false")
			}
			if !equalNestedInt64Slices(got, test.want) {
				t.Fatalf("FromMsgp = %#v, want %#v", got, test.want)
			}
		})
	}
}
