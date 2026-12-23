// Command generate_goose_idna_nfc emits pinned NFC and Go-confirmed IDNA lookup tables.
package main

import (
	"context"
	"errors"
	"fmt"
	"net"
	"net/http"
	"os"
	"path/filepath"
	"sort"
	"strings"
	"unicode"
	"unicode/utf8"

	"golang.org/x/text/unicode/norm"
)

const (
	targetPath  = "W2/http/client/idnaunicode/IDNAUnicode.goose"
	startMarker = "// BEGIN GENERATED IDNA UNICODE TABLES"
	endMarker   = "// END GENERATED IDNA UNICODE TABLES"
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

type codepointRange struct {
	start int
	end   int
}

type compatibilityMapping struct {
	codepoint int
	data      []int
}

type lookupOracle struct {
	transport       *http.Transport
	lastDialAddress string
}

var errStopLookupOracleDial = errors.New("stop after observing local IDNA transport lookup")

func main() {
	if unicode.Version != norm.Version {
		fatal(fmt.Errorf("Unicode table version mismatch: unicode=%s norm=%s", unicode.Version, norm.Version))
	}
	classRanges, unassignedRanges, decompositions, decompositionData, compositions, compatibilityMappings := collectTables()
	compatibilityIndex, compatibilityData := flattenCompatibilityMappings(compatibilityMappings)
	var generated strings.Builder
	fmt.Fprintf(&generated, "// Generated from Unicode %s via Go unicode and golang.org/x/text/unicode/norm; compatibility mappings are confirmed with net/http Lookup.\n", norm.Version)
	writeArray(&generated, "IDNA_UNASSIGNED_RANGES", flattenRanges(unassignedRanges))
	writeArray(&generated, "IDNA_NFC_CCC_RANGES", flattenClasses(classRanges))
	writeArray(&generated, "IDNA_NFC_DECOMP_INDEX", decompositions)
	writeArray(&generated, "IDNA_NFC_DECOMP_DATA", decompositionData)
	writeArray(&generated, "IDNA_NFC_COMPOSITIONS", flattenCompositions(compositions))
	writeArray(&generated, "IDNA_LOOKUP_NFKC_INDEX", compatibilityIndex)
	writeArray(&generated, "IDNA_LOOKUP_NFKC_DATA", compatibilityData)
	if err := replaceGeneratedRegion(targetPath, generated.String()); err != nil {
		fatal(err)
	}
	fmt.Printf("Generated Goose IDNA tables from Unicode %s: %d unassigned ranges, %d CCC ranges, %d NFC decompositions, %d compositions, %d Go-confirmed NFKC lookup mappings.\n",
		norm.Version, len(unassignedRanges), len(classRanges), len(decompositions)/3, len(compositions), len(compatibilityMappings))
}

func collectTables() ([]classRange, []codepointRange, []int, []int, []composition, []compatibilityMapping) {
	var classRanges []classRange
	var unassignedRanges []codepointRange
	var decompositions []int
	var decompositionData []int
	var compositions []composition
	var compatibilityMappings []compatibilityMapping
	oracle := newLookupOracle()
	defer oracle.transport.CloseIdleConnections()
	activeRange := classRange{}
	hasActiveRange := false
	activeUnassignedRange := codepointRange{}
	hasActiveUnassignedRange := false

	for codepoint := rune(0); codepoint <= utf8.MaxRune; codepoint++ {
		if codepoint >= 0xD800 && codepoint <= 0xDFFF {
			continue
		}
		if unicode.Is(unicode.Categories["Cn"], codepoint) {
			if hasActiveUnassignedRange && activeUnassignedRange.end+1 == int(codepoint) {
				activeUnassignedRange.end = int(codepoint)
			} else {
				if hasActiveUnassignedRange {
					unassignedRanges = append(unassignedRanges, activeUnassignedRange)
				}
				activeUnassignedRange = codepointRange{start: int(codepoint), end: int(codepoint)}
				hasActiveUnassignedRange = true
			}
		} else if hasActiveUnassignedRange {
			unassignedRanges = append(unassignedRanges, activeUnassignedRange)
			hasActiveUnassignedRange = false
		}
		var encoded [utf8.UTFMax]byte
		size := utf8.EncodeRune(encoded[:], codepoint)
		properties := norm.NFC.Properties(encoded[:size])
		nfkcProperties := norm.NFKC.Properties(encoded[:size])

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
		if len(decomposition) > 0 {
			runes := []rune(string(decomposition))
			if len(runes) > 0 {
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
		}

		if len(nfkcProperties.Decomposition()) > 0 {
			original := string(encoded[:size])
			mapped := norm.NFKC.String(original)
			if mapped != original && oracle.matches(codepoint, mapped) {
				mapping := make([]int, 0, utf8.RuneCountInString(mapped))
				for _, r := range mapped {
					mapping = append(mapping, int(r))
				}
				compatibilityMappings = append(compatibilityMappings, compatibilityMapping{codepoint: int(codepoint), data: mapping})
			}
		}
	}
	if hasActiveRange {
		classRanges = append(classRanges, activeRange)
	}
	if hasActiveUnassignedRange {
		unassignedRanges = append(unassignedRanges, activeUnassignedRange)
	}
	sort.Slice(compositions, func(i, j int) bool {
		if compositions[i].starter != compositions[j].starter {
			return compositions[i].starter < compositions[j].starter
		}
		return compositions[i].mark < compositions[j].mark
	})
	return classRanges, unassignedRanges, decompositions, decompositionData, compositions, compatibilityMappings
}

func newLookupOracle() *lookupOracle {
	oracle := &lookupOracle{}
	oracle.transport = &http.Transport{
		DisableKeepAlives: true,
		DialContext: func(_ context.Context, _, address string) (net.Conn, error) {
			oracle.lastDialAddress = address
			return nil, errStopLookupOracleDial
		},
	}
	return oracle
}

func (oracle *lookupOracle) matches(codepoint rune, mapped string) bool {
	originalHost := "x" + string(codepoint) + ".example"
	mappedHost := "x" + strings.ToLower(mapped) + ".example"
	originalAddress := oracle.dialAddress(originalHost)
	mappedAddress := oracle.dialAddress(mappedHost)
	return originalAddress != "" && originalAddress == mappedAddress
}

func (oracle *lookupOracle) dialAddress(host string) string {
	oracle.lastDialAddress = ""
	request, err := http.NewRequest(http.MethodGet, "http://"+host+"/", nil)
	if err != nil {
		return ""
	}
	response, _ := oracle.transport.RoundTrip(request)
	if response != nil {
		_ = response.Body.Close()
	}
	return oracle.lastDialAddress
}

func flattenClasses(ranges []classRange) []int {
	values := make([]int, 0, len(ranges)*3)
	for _, item := range ranges {
		values = append(values, item.start, item.end, item.class)
	}
	return values
}

func flattenRanges(ranges []codepointRange) []int {
	values := make([]int, 0, len(ranges)*2)
	for _, item := range ranges {
		values = append(values, item.start, item.end)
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

func flattenCompatibilityMappings(items []compatibilityMapping) ([]int, []int) {
	index := make([]int, 0, len(items)*3)
	var data []int
	for _, item := range items {
		index = append(index, item.codepoint, len(data), len(item.data))
		data = append(data, item.data...)
	}
	return index, data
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
