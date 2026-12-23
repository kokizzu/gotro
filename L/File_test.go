package L

import (
	"errors"
	"os"
	"path/filepath"
	"runtime"
	"strings"
	"testing"
	"time"
)

func TestFileHelpers(t *testing.T) {
	tmp := t.TempDir()
	path := filepath.Join(tmp, `nested`, `file.txt`)
	if FileExists(path + "\x00") {
		t.Fatal("FileExists reported an embedded-NUL path as existing")
	}

	if FileExists(path) {
		t.Fatalf("file should not exist yet")
	}
	if !FileEmpty(path) {
		t.Fatalf("missing file should be considered empty")
	}
	if !CreateDir(filepath.Dir(path)) {
		t.Fatalf("CreateDir failed")
	}
	if !CreateFile(path, "line1\nline2\n") {
		t.Fatalf("CreateFile failed")
	}
	if !FileExists(path) {
		t.Fatalf("file should exist")
	}
	if FileEmpty(path) {
		t.Fatalf("file should not be empty")
	}
	if got := ReadFile(path); got != "line1\nline2\n" {
		t.Fatalf("ReadFile mismatch: %q", got)
	}

	var lines []string
	ok := ReadFileLines(path, func(line string) (exitEarly bool) {
		lines = append(lines, line)
		return false
	})
	if !ok || len(lines) != 2 {
		t.Fatalf("ReadFileLines mismatch: ok=%v lines=%#v", ok, lines)
	}

	calls := 0
	ok = ReadFileLines(path, func(line string) (exitEarly bool) {
		calls++
		return true
	})
	if !ok || calls != 1 {
		t.Fatalf("ReadFileLines early-exit mismatch: ok=%v calls=%d", ok, calls)
	}
}

func TestReadFileLinesIncludesFinalPartialLine(t *testing.T) {
	path := filepath.Join(t.TempDir(), "lines.txt")
	if !CreateFile(path, "line1\nline2\nlast") {
		t.Fatal("CreateFile failed")
	}

	var lines []string
	if !ReadFileLines(path, func(line string) bool {
		lines = append(lines, line)
		return false
	}) {
		t.Fatal("ReadFileLines reported failure")
	}
	if len(lines) != 3 || lines[0] != "line1\n" || lines[1] != "line2\n" || lines[2] != "last" {
		t.Fatalf("ReadFileLines lines = %#v, want [\"line1\\n\", \"line2\\n\", \"last\"]", lines)
	}
}

func TestReadFileLinesLongChunks(t *testing.T) {
	path := filepath.Join(t.TempDir(), "long-lines.txt")
	content := strings.Repeat("a", 4095) + "\n" + strings.Repeat("b", 4096) + "\nlast"
	if !CreateFile(path, content) {
		t.Fatal("CreateFile failed")
	}

	want := []string{strings.Repeat("a", 4095) + "\n", strings.Repeat("b", 4096) + "\n", "last"}
	var got []string
	if !ReadFileLines(path, func(line string) bool {
		got = append(got, line)
		return false
	}) {
		t.Fatal("ReadFileLines reported failure")
	}
	if len(got) != len(want) {
		t.Fatalf("ReadFileLines returned %d lines, want %d", len(got), len(want))
	}
	for index := range want {
		if got[index] != want[index] {
			t.Fatalf("line %d mismatch: got length %d, want length %d", index, len(got[index]), len(want[index]))
		}
	}
}

func TestReadFileLinesReportsReadErrors(t *testing.T) {
	var calls int
	if ReadFileLines(t.TempDir(), func(string) bool {
		calls++
		return true
	}) {
		t.Fatal("ReadFileLines reported success for a directory read error")
	}
	if calls != 0 {
		t.Fatalf("ReadFileLines called callback %d times on a read error", calls)
	}
}

func TestFileEmptyInvalidPath(t *testing.T) {
	if !FileEmpty(t.TempDir() + "\x00") {
		t.Fatal("FileEmpty should treat a failed stat as empty")
	}
}

func TestCreateDirTreatsBackslashAsLiteralOnUnix(t *testing.T) {
	if runtime.GOOS == "windows" {
		t.Skip("backslash is a path separator on Windows")
	}

	root := t.TempDir()
	path := filepath.Join(root, "section", `one\two`, "three")
	if !CreateDir(path) {
		t.Fatalf("CreateDir(%q) failed", path)
	}
	if stat, err := os.Stat(path); err != nil || !stat.IsDir() {
		t.Fatalf("CreateDir(%q) did not create the literal path: stat=%v err=%v", path, stat, err)
	}
	if _, err := os.Stat(filepath.Join(root, "section", "one")); !errors.Is(err, os.ErrNotExist) {
		t.Fatalf("CreateDir created a directory for a backslash component: err=%v", err)
	}
}

func TestFileEmptyUnreadableFile(t *testing.T) {
	path := filepath.Join(t.TempDir(), "unreadable")
	if err := os.WriteFile(path, []byte("content"), 0600); err != nil {
		t.Fatal(err)
	}
	if err := os.Chmod(path, 0); err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _ = os.Chmod(path, 0600) })

	if !FileEmpty(path) {
		t.Fatal("FileEmpty should report true when it cannot read the first byte")
	}
}

func TestCallerAndCmdHelpers(t *testing.T) {
	ci := CallerInfo()
	if ci == nil || ci.FileName == `` || ci.Line <= 0 || ci.FuncName == `` || ci.PackageName == `` {
		t.Fatalf("CallerInfo mismatch: %#v", ci)
	}
	if !strings.Contains(ci.String(), `:`) {
		t.Fatalf("CallInfo.String should include line info")
	}

	chain := CallerChain(1, 2)
	if len(chain) == 0 {
		t.Fatalf("CallerChain should return at least one entry")
	}

	out := string(RunCmd("echo", "hello"))
	if !strings.Contains(out, "hello") {
		t.Fatalf("RunCmd output mismatch: %q", out)
	}
	if err := PipeRunCmd("echo", "world"); err != nil {
		t.Fatalf("PipeRunCmd failed: %v", err)
	}
}

func TestTrackAndGuardHelpers(t *testing.T) {
	prevMin := TIMETRACK_MIN_DURATION
	TIMETRACK_MIN_DURATION = 1_000_000_000
	defer func() {
		TIMETRACK_MIN_DURATION = prevMin
	}()

	if elapsed := TimeTrack(time.Now().Add(-5*time.Millisecond), "test"); elapsed <= 0 {
		t.Fatalf("TimeTrack should return positive elapsed, got %f", elapsed)
	}
	if elapsed := LogTrack(time.Now().Add(-5*time.Millisecond), "test"); elapsed <= 0 {
		t.Fatalf("LogTrack should return positive elapsed, got %f", elapsed)
	}

	DEBUG = false
	Trace()
	PanicIf(nil, "noop")
	PanicIf(errors.New("sql: no rows in result set"), "noop")
}
