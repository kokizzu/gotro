package X

import (
	"bufio"
	"bytes"
	"encoding/hex"
	"os"
	"strings"
	"testing"

	"github.com/vmihailenco/msgpack/v5"
)

func msgpTypedMapArrayFixtureValue(name string) any {
	switch name {
	case "bool-slice":
		return map[string][]bool{"values": {true, false}}
	case "int8-slice":
		return map[string][]int8{"values": {-7, 2}}
	case "int16-slice":
		return map[string][]int16{"values": {-256, 3}}
	case "int32-slice":
		return map[string][]int32{"values": {-257, 4}}
	case "int64-slice":
		return map[string][]int64{"values": {-9223372036854775808, 10}}
	case "uint16-slice":
		return map[string][]uint16{"values": {256, 6}}
	case "uint32-slice":
		return map[string][]uint32{"values": {65536, 7}}
	case "uint64-slice":
		return map[string][]uint64{"values": {^uint64(0), 8}}
	case "float32-slice":
		return map[string][]float32{"values": {0.1, 12}}
	case "float64-slice":
		return map[string][]float64{"values": {1e-8, 12.5}}
	case "string-slice":
		return map[string][]string{"values": {"alpha", "beta"}}
	case "nested-int64-slice":
		return map[string][][]int64{"values": {{1, 2}, {3}}}
	case "empty-int64-slice":
		return map[string][]int64{"values": {}}
	case "fixed-int64-array":
		return map[string][2]int64{"values": {2, 10}}
	case "fixed-bool-array":
		return map[string][2]bool{"values": {true, false}}
	case "fixed-float32-array":
		return map[string][2]float32{"values": {0.1, 12}}
	case "fixed-float64-array":
		return map[string][2]float64{"values": {1e-8, 12.5}}
	case "fixed-string-array":
		return map[string][2]string{"values": {"alpha", "beta"}}
	case "signed-key-fixed-array":
		return map[int64][2]string{2: {"one", "two"}}
	case "byte-slice-dynamic-any":
		return map[string]any{"values": []byte{0, 255}}
	case "nil-slice-dynamic-any":
		return map[string]any{"values": []int64(nil)}
	default:
		panic("unknown typed MessagePack array fixture case: " + name)
	}
}

func msgpTypedMapArrayFixtureWire(t testing.TB, name string) []byte {
	t.Helper()
	file, err := os.Open("testdata/typed_map_array_msgp.tsv")
	if err != nil {
		t.Fatalf("open shared typed MessagePack array fixture: %v", err)
	}
	defer file.Close()
	scanner := bufio.NewScanner(file)
	for scanner.Scan() {
		fields := strings.SplitN(scanner.Text(), "\t", 2)
		if len(fields) != 2 || fields[0] != name {
			continue
		}
		wire, err := hex.DecodeString(fields[1])
		if err != nil {
			t.Fatalf("decode typed MessagePack array fixture case %q: %v", name, err)
		}
		return wire
	}
	if err := scanner.Err(); err != nil {
		t.Fatalf("read typed MessagePack array fixture: %v", err)
	}
	t.Fatalf("typed MessagePack array fixture case %q not found", name)
	return nil
}

func TestToMsgpTypedMapArrayValuesParity(t *testing.T) {
	file, err := os.Open("testdata/typed_map_array_msgp.tsv")
	if err != nil {
		t.Fatalf("open shared typed MessagePack array fixture: %v", err)
	}
	defer file.Close()

	scanner := bufio.NewScanner(file)
	caseCount := 0
	for lineNumber := 1; scanner.Scan(); lineNumber++ {
		line := scanner.Text()
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.SplitN(line, "\t", 2)
		if len(fields) != 2 {
			t.Fatalf("typed MessagePack array fixture line %d has %d fields, want 2", lineNumber, len(fields))
		}
		want, err := hex.DecodeString(fields[1])
		if err != nil {
			t.Fatalf("decode typed MessagePack array fixture case %q: %v", fields[0], err)
		}
		t.Run(fields[0], func(t *testing.T) {
			value := msgpTypedMapArrayFixtureValue(fields[0])
			standard, err := msgpack.Marshal(value)
			if err != nil {
				t.Fatalf("msgpack.Marshal(%T): %v", value, err)
			}
			if !bytes.Equal(standard, want) {
				t.Fatalf("msgpack.Marshal(%T) = % X, want % X", value, standard, want)
			}
			if got := ToMsgp(value); !bytes.Equal(got, want) {
				t.Errorf("ToMsgp(%T) = % X, want % X", value, got, want)
			}
		})
		caseCount++
	}
	if err := scanner.Err(); err != nil {
		t.Fatalf("read typed MessagePack array fixture: %v", err)
	}
	if caseCount != 21 {
		t.Fatalf("shared typed MessagePack array fixture has %d cases, want 21", caseCount)
	}
}
