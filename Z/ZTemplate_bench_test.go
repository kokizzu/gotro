package Z

import (
	"os"
	"path/filepath"
	"runtime"
	"strconv"
	"strings"
	"testing"

	"github.com/kokizzu/gotro/M"
)

var zTemplateBenchmarkSink int

func zTemplate32Fixture(b *testing.B) (string, string, M.SX, string) {
	b.Helper()
	_, sourceFile, _, ok := runtime.Caller(0)
	if !ok {
		b.Fatal("could not locate benchmark source")
	}
	templatePath := filepath.Join(filepath.Dir(sourceFile), "z_template_benchmark_32.html")
	templateBytes, err := os.ReadFile(templatePath)
	if err != nil {
		b.Fatal(err)
	}
	var expected strings.Builder
	values := M.SX{}
	for index := range 32 {
		key := "k" + strconv.Itoa(index)
		values[key] = "v"
		expected.WriteString("v")
		expected.WriteByte('|')
	}
	expected.WriteByte('\n')
	return string(templateBytes), templatePath, values, expected.String()
}

func runGoZTemplateBenchmark(b *testing.B, chain *TemplateChain, values M.SX, expected string) {
	b.Helper()
	if got := chain.Str(values); got != expected {
		b.Fatalf("render mismatch: got %q, want %q", got, expected)
	}
	b.ReportAllocs()
	b.SetBytes(int64(len(expected)))
	b.ResetTimer()
	checksum := 0
	for range b.N {
		checksum += len(chain.Str(values))
	}
	zTemplateBenchmarkSink = checksum
}

func BenchmarkGoZTemplate32Memory(b *testing.B) {
	template, _, values, expected := zTemplate32Fixture(b)
	chain := FromString(template, false)
	runGoZTemplateBenchmark(b, chain, values, expected)
}

func BenchmarkGoZTemplate32FileNoRefresh(b *testing.B) {
	template, path, values, expected := zTemplate32Fixture(b)
	if got, err := os.ReadFile(path); err != nil || string(got) != template {
		b.Fatalf("fixture changed during setup: err=%v", err)
	}
	chain, err := ParseFile(false, false, path)
	if err != nil {
		b.Fatal(err)
	}
	runGoZTemplateBenchmark(b, chain, values, expected)
}

func BenchmarkGoZTemplate32FileAutoRefresh(b *testing.B) {
	_, path, values, expected := zTemplate32Fixture(b)
	chain, err := ParseFile(true, false, path)
	if err != nil {
		b.Fatal(err)
	}
	runGoZTemplateBenchmark(b, chain, values, expected)
}
