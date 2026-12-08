package main

import (
	"bytes"
	"fmt"
	"os"
	"path/filepath"
	"runtime"
	"unicode"
	"unicode/utf8"
)

type caseRange struct {
	first, last            int
	lowerDelta, upperDelta int
}

type titleRange struct {
	first, last, delta int
}

type digitRange struct {
	first, last int
}

type titleBreakRange struct {
	first, last int
}

func main() {
	ranges := make([]caseRange, 0, 800)
	titles := make([]titleRange, 0, 8)
	digits := make([]digitRange, 0, 80)
	titleBreaks := make([]titleBreakRange, 0, 400)
	for codepoint := 0; codepoint <= utf8.MaxRune; codepoint++ {
		if isTitleWordBreak(rune(codepoint)) {
			last := len(titleBreaks) - 1
			if last >= 0 && titleBreaks[last].last+1 == codepoint {
				titleBreaks[last].last = codepoint
			} else {
				titleBreaks = append(titleBreaks, titleBreakRange{first: codepoint, last: codepoint})
			}
		}

		if unicode.IsDigit(rune(codepoint)) {
			last := len(digits) - 1
			if last >= 0 && digits[last].last+1 == codepoint {
				digits[last].last = codepoint
			} else {
				digits = append(digits, digitRange{first: codepoint, last: codepoint})
			}
		}

		lower := int(unicode.ToLower(rune(codepoint)))
		upper := int(unicode.ToUpper(rune(codepoint)))
		title := int(unicode.ToTitle(rune(codepoint)))
		if title != upper {
			delta := title - codepoint
			last := len(titles) - 1
			if last >= 0 && titles[last].last+1 == codepoint && titles[last].delta == delta {
				titles[last].last = codepoint
			} else {
				titles = append(titles, titleRange{first: codepoint, last: codepoint, delta: delta})
			}
		}
		if lower == codepoint && upper == codepoint {
			continue
		}
		lowerDelta, upperDelta := lower-codepoint, upper-codepoint
		last := len(ranges) - 1
		if last >= 0 && ranges[last].last+1 == codepoint &&
			ranges[last].lowerDelta == lowerDelta && ranges[last].upperDelta == upperDelta {
			ranges[last].last = codepoint
			continue
		}
		ranges = append(ranges, caseRange{
			first: codepoint, last: codepoint,
			lowerDelta: lowerDelta, upperDelta: upperDelta,
		})
	}

	const outputPath = "S/S.goose"
	original, err := os.ReadFile(outputPath)
	if err != nil {
		fatal(err)
	}
	const startMarker = "// BEGIN GENERATED UNICODE CASE TABLE"
	const endMarker = "// END GENERATED UNICODE CASE TABLE"
	start := bytes.Index(original, []byte(startMarker))
	end := bytes.Index(original, []byte(endMarker))
	if start < 0 || end < start {
		fatal(fmt.Errorf("%s does not contain a valid generated Unicode case table region", outputPath))
	}
	start += len(startMarker)

	var table bytes.Buffer
	fmt.Fprintf(&table, "\n// Go %s Unicode simple-case data (Unicode %s).\nlet UNICODE_CASE_RANGES: i64[%d] = [\n",
		runtime.Version(), unicode.Version, len(ranges)*4)
	for _, item := range ranges {
		fmt.Fprintf(&table, "    %d, %d, %d, %d,\n", item.first, item.last, item.lowerDelta, item.upperDelta)
	}
	table.WriteString("];\n")
	fmt.Fprintf(&table, "\n// Go %s Unicode title word-break data (Unicode %s).\nlet UNICODE_TITLE_BREAK_RANGES: i64[%d] = [\n",
		runtime.Version(), unicode.Version, len(titleBreaks)*2)
	for _, item := range titleBreaks {
		fmt.Fprintf(&table, "    %d, %d,\n", item.first, item.last)
	}
	table.WriteString("];\n")
	fmt.Fprintf(&table, "\n// Go %s Unicode titlecase exceptions (Unicode %s).\nlet UNICODE_TITLE_RANGES: i64[%d] = [\n",
		runtime.Version(), unicode.Version, len(titles)*3)
	for _, item := range titles {
		fmt.Fprintf(&table, "    %d, %d, %d,\n", item.first, item.last, item.delta)
	}
	table.WriteString("];\n")
	fmt.Fprintf(&table, "\n// Go %s Unicode decimal-digit data (Unicode %s).\nlet UNICODE_DIGIT_RANGES: i64[%d] = [\n",
		runtime.Version(), unicode.Version, len(digits)*2)
	for _, item := range digits {
		fmt.Fprintf(&table, "    %d, %d,\n", item.first, item.last)
	}
	table.WriteString("];\n")

	updated := make([]byte, 0, len(original)+table.Len())
	updated = append(updated, original[:start]...)
	updated = append(updated, table.Bytes()...)
	updated = append(updated, original[end:]...)
	info, err := os.Stat(outputPath)
	if err != nil {
		fatal(err)
	}
	temporary, err := os.CreateTemp(filepath.Dir(outputPath), ".S.goose-*")
	if err != nil {
		fatal(err)
	}
	temporaryPath := temporary.Name()
	defer os.Remove(temporaryPath)
	if err = temporary.Chmod(info.Mode().Perm()); err != nil {
		fatal(err)
	}
	if _, err = temporary.Write(updated); err != nil {
		fatal(err)
	}
	if err = temporary.Close(); err != nil {
		fatal(err)
	}
	if err = os.Rename(temporaryPath, outputPath); err != nil {
		fatal(err)
	}
	fmt.Printf("Updated %s with %d Unicode case ranges, %d titlecase exceptions, and %d digit ranges using Go %s (Unicode %s)\n",
		outputPath, len(ranges), len(titles), len(digits), runtime.Version(), unicode.Version)
}

func isTitleWordBreak(codepoint rune) bool {
	if unicode.Is(unicode.Pc, codepoint) {
		return false
	}
	switch codepoint {
	case '\'', '.', ':', 0x00B7, 0x0387, 0x05F3, 0x05F4, 0x2019, 0x2027,
		0xFE13, 0xFE52, 0xFE55, 0xFF07, 0xFF0E, 0xFF1A:
		return false
	}
	if unicode.In(codepoint, unicode.Han, unicode.Hiragana, unicode.Katakana) {
		return true
	}
	return unicode.IsControl(codepoint) || unicode.IsPunct(codepoint) || unicode.IsSymbol(codepoint)
}

func fatal(err error) {
	fmt.Fprintln(os.Stderr, err)
	os.Exit(1)
}
