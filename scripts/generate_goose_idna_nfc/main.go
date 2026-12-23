// Command generate_goose_idna_nfc emits Goose's pinned Unicode NFC tables.
package main

import (
	"fmt"
	"os"
	"path/filepath"
	"sort"
	"strings"
	"unicode/utf8"

	"golang.org/x/text/unicode/norm"
)

const (
	targetPath  = "W2/http/client/idnaunicode/IDNAUnicode.goose"
	startMarker = "// BEGIN GENERATED IDNA NFC TABLES"
	endMarker   = "// END GENERATED IDNA NFC TABLES"
)

type classRange struct {
	start int
	end   int
	class int
}

type composition struct {
	starter int
	mark    int
	result  int
}

func main() {
	classRanges, decompositions, decompositionData, compositions := collectTables()
	var generated strings.Builder
	fmt.Fprintf(&generated, "// Generated from Unicode %s via golang.org/x/text/unicode/norm.\n", norm.Version)
	writeArray(&generated, "IDNA_NFC_CCC_RANGES", flattenClasses(classRanges))
	writeArray(&generated, "IDNA_NFC_DECOMP_INDEX", decompositions)
	writeArray(&generated, "IDNA_NFC_DECOMP_DATA", decompositionData)
	writeArray(&generated, "IDNA_NFC_COMPOSITIONS", flattenCompositions(compositions))
	if err := replaceGeneratedRegion(targetPath, generated.String()); err != nil {
		fatal(err)
	}
	fmt.Printf("Generated Goose IDNA NFC tables from Unicode %s: %d CCC ranges, %d decompositions, %d compositions.\n",
		norm.Version, len(classRanges), len(decompositions)/3, len(compositions))
}

func collectTables() ([]classRange, []int, []int, []composition) {
	var classRanges []classRange
	var decompositions []int
	var decompositionData []int
	var compositions []composition
	activeRange := classRange{}
	hasActiveRange := false

	for codepoint := rune(0); codepoint <= utf8.MaxRune; codepoint++ {
		if codepoint >= 0xD800 && codepoint <= 0xDFFF {
			continue
		}
		var encoded [utf8.UTFMax]byte
		size := utf8.EncodeRune(encoded[:], codepoint)
		properties := norm.NFC.Properties(encoded[:size])

		class := int(properties.CCC())
		if class == 0 {
			if hasActiveRange {
				classRanges = append(classRanges, activeRange)
				hasActiveRange = false
			}
		} else if hasActiveRange && activeRange.end+1 == int(codepoint) && activeRange.class == class {
			activeRange.end = int(codepoint)
		} else {
			if hasActiveRange {
				classRanges = append(classRanges, activeRange)
			}
			activeRange = classRange{start: int(codepoint), end: int(codepoint), class: class}
			hasActiveRange = true
		}

		decomposition := properties.Decomposition()
		if len(decomposition) == 0 {
			continue
		}
		runes := []rune(string(decomposition))
		if len(runes) == 0 {
			continue
		}
		decompositions = append(decompositions, int(codepoint), len(decompositionData), len(runes))
		for _, r := range runes {
			decompositionData = append(decompositionData, int(r))
		}
		if len(runes) == 2 && norm.NFC.String(string(runes)) == string(codepoint) {
			compositions = append(compositions, composition{
				starter: int(runes[0]),
				mark:    int(runes[1]),
				result:  int(codepoint),
			})
		}
	}
	if hasActiveRange {
		classRanges = append(classRanges, activeRange)
	}
	sort.Slice(compositions, func(i, j int) bool {
		if compositions[i].starter != compositions[j].starter {
			return compositions[i].starter < compositions[j].starter
		}
		return compositions[i].mark < compositions[j].mark
	})
	return classRanges, decompositions, decompositionData, compositions
}

func flattenClasses(ranges []classRange) []int {
	values := make([]int, 0, len(ranges)*3)
	for _, item := range ranges {
		values = append(values, item.start, item.end, item.class)
	}
	return values
}

func flattenCompositions(items []composition) []int {
	values := make([]int, 0, len(items)*3)
	for _, item := range items {
		values = append(values, item.starter, item.mark, item.result)
	}
	return values
}

func writeArray(output *strings.Builder, name string, values []int) {
	fmt.Fprintf(output, "\nlet %s: i64[%d] = [\n", name, len(values))
	for index, value := range values {
		if index%12 == 0 {
			output.WriteString("    ")
		}
		fmt.Fprintf(output, "%d,", value)
		if index%12 == 11 || index == len(values)-1 {
			output.WriteByte('\n')
		} else {
			output.WriteByte(' ')
		}
	}
	output.WriteString("];\n")
}

func replaceGeneratedRegion(path, replacement string) error {
	content, err := os.ReadFile(path)
	if err != nil {
		return err
	}
	text := string(content)
	if strings.Count(text, startMarker) != 1 || strings.Count(text, endMarker) != 1 {
		return fmt.Errorf("expected one generated NFC region in %s", path)
	}
	start := strings.Index(text, startMarker) + len(startMarker)
	end := strings.Index(text, endMarker)
	if end < start {
		return fmt.Errorf("generated NFC markers are out of order in %s", path)
	}
	updated := text[:start] + "\n" + replacement + text[end:]
	info, err := os.Stat(path)
	if err != nil {
		return err
	}
	directory := filepath.Dir(path)
	temporary, err := os.CreateTemp(directory, ".idna-nfc-*.goose")
	if err != nil {
		return err
	}
	temporaryPath := temporary.Name()
	defer os.Remove(temporaryPath)
	if _, err := temporary.WriteString(updated); err != nil {
		_ = temporary.Close()
		return err
	}
	if err := temporary.Chmod(info.Mode().Perm()); err != nil {
		_ = temporary.Close()
		return err
	}
	if err := temporary.Close(); err != nil {
		return err
	}
	return os.Rename(temporaryPath, path)
}

func fatal(err error) {
	fmt.Fprintln(os.Stderr, err)
	os.Exit(1)
}
