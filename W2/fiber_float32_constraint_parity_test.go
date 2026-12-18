package W2

import (
	"bufio"
	"os"
	"strconv"
	"strings"
	"testing"
)

func TestFiberFloat32ConstraintSyntaxParityFixture(t *testing.T) {
	file, err := os.Open("testdata/fiber_float32_constraint_parity.tsv")
	if err != nil {
		t.Fatal(err)
	}
	defer file.Close()

	scanner := bufio.NewScanner(file)
	for lineNumber := 1; scanner.Scan(); lineNumber++ {
		line := scanner.Text()
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.Split(line, "|")
		if len(fields) != 3 {
			t.Fatalf("fixture line %d has %d fields, want 3", lineNumber, len(fields))
		}
		want := fields[2] == "true"
		_, err := strconv.ParseFloat(fields[1], 32)
		if got := err == nil; got != want {
			t.Errorf("strconv.ParseFloat(%q, 32) valid = %v, want %v", fields[1], got, want)
		}
	}
	if err := scanner.Err(); err != nil {
		t.Fatal(err)
	}
}
