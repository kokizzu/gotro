package W2

import (
	"bufio"
	"os"
	"strings"
	"testing"
	"time"
)

func TestFiberDateTimeConstraintParityFixture(t *testing.T) {
	file, err := os.Open("testdata/fiber_datetime_constraint_parity.tsv")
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
		if len(fields) != 4 {
			t.Fatalf("fixture line %d has %d fields, want 4", lineNumber, len(fields))
		}
		want := fields[3] == "true"
		_, err := time.Parse(fields[1], fields[2])
		if got := err == nil; got != want {
			t.Errorf("time.Parse(%q, %q) valid = %v, want %v", fields[1], fields[2], got, want)
		}
	}
	if err := scanner.Err(); err != nil {
		t.Fatal(err)
	}
}
