package S

import "testing"

func TestXXH3(t *testing.T) {
	v1 := XXH3(`alpha`)
	v2 := XXH3(`alpha`)
	v3 := XXH3(`beta`)
	if v1 == 0 {
		t.Fatalf("XXH3 should not be zero for non-empty input")
	}
	if v1 != v2 {
		t.Fatalf("XXH3 should be deterministic")
	}
	if v1 == v3 {
		t.Fatalf("XXH3 should differ for different input")
	}
}

func TestXXH3CompatibilityVectors(t *testing.T) {
	if got := XXH3(""); got != 0x2d06800538d394c2 {
		t.Fatalf("empty XXH3: %016x", got)
	}
	if got := XXH3("alpha"); got != 0xbe6903b5f625ab5a {
		t.Fatalf("alpha XXH3: %016x", got)
	}
	vectors := []struct {
		length int
		want   uint64
	}{
		{1, 0xe12ef9d2eb86ceeb}, {2, 0x08130b77ddef5807},
		{3, 0xebce9b7632ae733b}, {4, 0x988b7b9033ac4622},
		{5, 0x59b68387649283c1}, {6, 0xc7de39ae11689bef},
		{7, 0x23dad96362ed7fbe}, {8, 0x16f217ea16232297},
		{9, 0x17d143e7f447850a}, {10, 0x3b719c60f0a04081},
		{11, 0x817b3c5eaa07436b}, {12, 0x46878d25c61dfc0f},
		{13, 0xa2323352b4f9bd24}, {14, 0x4b83b0c51c543525},
		{15, 0xdfe323395ece706f}, {16, 0xeb5aeb9a32450f6a},
		{17, 0x6d458e1fff494078}, {32, 0xbfd49bed2d1502eb},
		{33, 0xeaaad53957a947fc}, {64, 0xc82013245d8f2587},
		{65, 0x8810a33c748c6017}, {96, 0xd384b43b482e2615},
		{97, 0xfa1c82bae72a1d59}, {128, 0xce22cae9106851df},
		{129, 0x7d4fc663f5958d40}, {240, 0xa5a910b2d7e065b0},
		{241, 0xb6515f490cdd4ce5}, {1024, 0x546f61a5b0b850c1},
		{1025, 0xa58696e72de6df58}, {2048, 0x97ca16b9cb0322d1},
		{4097, 0x05d06d86f32c2aba},
	}
	for _, vector := range vectors {
		input := make([]byte, vector.length)
		for i := range input {
			input[i] = byte((i + 1) % 251)
		}
		if got := XXH3(string(input)); got != vector.want {
			t.Errorf("XXH3 length %d: %016x, want %016x", vector.length, got, vector.want)
		}
	}
}
