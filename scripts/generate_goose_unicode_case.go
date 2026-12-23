package main

import (
	"bytes"
	"fmt"
	"os"
	"path/filepath"
	"runtime"
	"strings"
	"unicode"
	"unicode/utf8"

	"golang.org/x/text/cases"
	"golang.org/x/text/language"
)

type caseRange struct {
	first, last            int
	lowerDelta, upperDelta int
}

type simpleFoldMapping struct {
	codepoint, canonical int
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

type fullCaseMapping struct {
	codepoint int
	text      string
}

func main() {
	ranges := make([]caseRange, 0, 800)
	simpleFolds := make([]simpleFoldMapping, 0, 3000)
	titles := make([]titleRange, 0, 8)
	digits := make([]digitRange, 0, 80)
	letters := make([]titleBreakRange, 0, 700)
	titleBreaks := make([]titleBreakRange, 0, 400)
	casedRanges := make([]titleBreakRange, 0, 200)
	caseIgnorableRanges := make([]titleBreakRange, 0, 400)
	fullTitleMappings := make([]fullCaseMapping, 0, 100)
	fullLowerMappings := make([]fullCaseMapping, 0, 100)
	titleCaser := cases.Title(language.English)
	lowerCaser := cases.Lower(language.English)
	for codepoint := 0; codepoint <= utf8.MaxRune; codepoint++ {
		character := rune(codepoint)
		if canonical := simpleFoldCanonical(character); canonical != character {
			simpleFolds = append(simpleFolds, simpleFoldMapping{codepoint: codepoint, canonical: int(canonical)})
		}
		if isCaseIgnorable(character) {
			last := len(caseIgnorableRanges) - 1
			if last >= 0 && caseIgnorableRanges[last].last+1 == codepoint {
				caseIgnorableRanges[last].last = codepoint
			} else {
				caseIgnorableRanges = append(caseIgnorableRanges, titleBreakRange{first: codepoint, last: codepoint})
			}
		}
		isCased := unicode.IsLower(character) || unicode.IsUpper(character) || unicode.IsTitle(character) ||
			unicode.Is(unicode.Other_Lowercase, character) || unicode.Is(unicode.Other_Uppercase, character)
		if isCased {
			last := len(casedRanges) - 1
			if last >= 0 && casedRanges[last].last+1 == codepoint {
				casedRanges[last].last = codepoint
			} else {
				casedRanges = append(casedRanges, titleBreakRange{first: codepoint, last: codepoint})
			}
			original := string(character)
			if mapped := titleCaser.String(original); mapped != string(unicode.ToTitle(character)) {
				fullTitleMappings = append(fullTitleMappings, fullCaseMapping{codepoint: codepoint, text: mapped})
			}
			if mapped := lowerCaser.String(original); mapped != string(unicode.ToLower(character)) {
				fullLowerMappings = append(fullLowerMappings, fullCaseMapping{codepoint: codepoint, text: mapped})
			}
		}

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

		if unicode.IsLetter(character) {
			last := len(letters) - 1
			if last >= 0 && letters[last].last+1 == codepoint {
				letters[last].last = codepoint
			} else {
				letters = append(letters, titleBreakRange{first: codepoint, last: codepoint})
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
	fmt.Fprintf(&table, "\n// Go %s Unicode simple-fold canonical mappings (Unicode %s).\nlet UNICODE_SIMPLE_FOLD: i64[%d] = [\n",
		runtime.Version(), unicode.Version, len(simpleFolds)*2)
	for _, item := range simpleFolds {
		fmt.Fprintf(&table, "    %d, %d,\n", item.codepoint, item.canonical)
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
	fmt.Fprintf(&table, "\n// Go %s Unicode cased-property data (Unicode %s).\nlet UNICODE_CASED_RANGES: i64[%d] = [\n",
		runtime.Version(), unicode.Version, len(casedRanges)*2)
	for _, item := range casedRanges {
		fmt.Fprintf(&table, "    %d, %d,\n", item.first, item.last)
	}
	table.WriteString("];\n")
	fmt.Fprintf(&table, "\n// Go %s x/text case-ignorable data (Unicode %s).\nlet UNICODE_CASE_IGNORABLE_RANGES: i64[%d] = [\n",
		runtime.Version(), unicode.Version, len(caseIgnorableRanges)*2)
	for _, item := range caseIgnorableRanges {
		fmt.Fprintf(&table, "    %d, %d,\n", item.first, item.last)
	}
	table.WriteString("];\n")
	writeFullCaseMappings(&table, "UNICODE_TITLE_FULL", fullTitleMappings)
	writeFullCaseMappings(&table, "UNICODE_LOWER_FULL", fullLowerMappings)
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

	var letterTable bytes.Buffer
	fmt.Fprintf(&letterTable, "\n// Go %s Unicode Letter category data (Unicode %s).\nlet FIBER_UNICODE_LETTER_RANGES: i64[%d] = [\n",
		runtime.Version(), unicode.Version, len(letters)*2)
	for _, item := range letters {
		fmt.Fprintf(&letterTable, "    %d, %d,\n", item.first, item.last)
	}
	letterTable.WriteString("];\n")
	if err := replaceGeneratedRegion(
		"W2/W2.goose",
		"// BEGIN GENERATED FIBER UNICODE LETTER TABLE",
		"// END GENERATED FIBER UNICODE LETTER TABLE",
		letterTable.Bytes(),
	); err != nil {
		fatal(err)
	}
	fmt.Printf("Updated %s with %d Unicode case ranges, %d simple-fold mappings, %d titlecase exceptions, %d cased ranges, %d case-ignorable ranges, %d full title mappings, %d full lowercase mappings, and %d digit ranges using Go %s (Unicode %s)\n",
		outputPath, len(ranges), len(simpleFolds), len(titles), len(casedRanges), len(caseIgnorableRanges), len(fullTitleMappings), len(fullLowerMappings), len(digits), runtime.Version(), unicode.Version)
	fmt.Printf("Updated W2/W2.goose with %d Unicode Letter ranges using Go %s (Unicode %s)\n", len(letters), runtime.Version(), unicode.Version)
}

func simpleFoldCanonical(character rune) rune {
	canonical := character
	for folded := unicode.SimpleFold(character); folded != character; folded = unicode.SimpleFold(folded) {
		if folded < canonical {
			canonical = folded
		}
	}
	return canonical
}

func replaceGeneratedRegion(path, startMarker, endMarker string, generated []byte) error {
	original, err := os.ReadFile(path)
	if err != nil {
		return err
	}
	start := bytes.Index(original, []byte(startMarker))
	end := bytes.Index(original, []byte(endMarker))
	if start < 0 || end < start {
		return fmt.Errorf("%s does not contain a valid generated region", path)
	}
	start += len(startMarker)
	updated := make([]byte, 0, len(original)+len(generated))
	updated = append(updated, original[:start]...)
	updated = append(updated, generated...)
	updated = append(updated, original[end:]...)
	info, err := os.Stat(path)
	if err != nil {
		return err
	}
	temporary, err := os.CreateTemp(filepath.Dir(path), ".unicode-generated-*")
	if err != nil {
		return err
	}
	temporaryPath := temporary.Name()
	defer os.Remove(temporaryPath)
	if err = temporary.Chmod(info.Mode().Perm()); err != nil {
		temporary.Close()
		return err
	}
	if _, err = temporary.Write(updated); err != nil {
		temporary.Close()
		return err
	}
	if err = temporary.Close(); err != nil {
		return err
	}
	return os.Rename(temporaryPath, path)
}

func writeFullCaseMappings(output *bytes.Buffer, name string, mappings []fullCaseMapping) {
	codepoints := make([]int, 0, len(mappings))
	offsets := make([]int, 0, len(mappings)+1)
	text := make([]byte, 0, len(mappings)*3)
	offsets = append(offsets, 0)
	for _, mapping := range mappings {
		codepoints = append(codepoints, mapping.codepoint)
		text = append(text, mapping.text...)
		offsets = append(offsets, len(text))
	}

	fmt.Fprintf(output, "\n// Full Unicode %s mappings from golang.org/x/text/cases.\nlet %s_CODEPOINTS: i64[%d] = [\n", strings.ToLower(strings.TrimPrefix(name, "UNICODE_")), name, len(codepoints))
	writeInts(output, codepoints)
	output.WriteString("];\n")
	fmt.Fprintf(output, "let %s_OFFSETS: i64[%d] = [\n", name, len(offsets))
	writeInts(output, offsets)
	output.WriteString("];\n")
	fmt.Fprintf(output, "let %s_BYTES: u8[%d] = [\n", name, len(text))
	writeInts(output, byteInts(text))
	output.WriteString("];\n")
}

func writeInts(output *bytes.Buffer, values []int) {
	for _, value := range values {
		fmt.Fprintf(output, "    %d,\n", value)
	}
}

func byteInts(values []byte) []int {
	result := make([]int, len(values))
	for index, value := range values {
		result[index] = int(value)
	}
	return result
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

func isCaseIgnorable(codepoint rune) bool {
	if unicode.In(codepoint, unicode.Mn, unicode.Me, unicode.Cf, unicode.Lm, unicode.Sk) {
		return true
	}
	switch codepoint {
	case '\'', '.', ':', 0x00B7, 0x0387, 0x055F, 0x05F4, 0x2018, 0x2019, 0x2024, 0x2027,
		0xFE13, 0xFE52, 0xFE55, 0xFF07, 0xFF0E, 0xFF1A:
		return true
	}
	return false
}

func fatal(err error) {
	fmt.Fprintln(os.Stderr, err)
	os.Exit(1)
}
