package W

import (
	"crypto/sha256"
	"encoding/hex"
	"os"
	"strconv"
	"strings"
	"testing"
)

func TestLegacyGlobalsSharedParityFixture(t *testing.T) {
	contents, err := os.ReadFile("legacy_globals_parity.tsv")
	if err != nil {
		t.Fatal(err)
	}

	for lineNumber, line := range strings.Split(string(contents), "\n") {
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.Split(line, "|")
		if len(fields) != 3 {
			t.Fatalf("fixture line %d has %d fields: %q", lineNumber+1, len(fields), line)
		}

		var got string
		switch fields[0] {
		case "error":
			code, err := strconv.Atoi(fields[1])
			if err != nil {
				t.Fatalf("fixture line %d has invalid error code: %v", lineNumber+1, err)
			}
			got = Errors[code]
		case "mime":
			got = MIME2EXT[fields[1]]
		case "youtube":
			got = YOUTUBE_MIME2EXT[fields[1]]
			count := 0
			for _, contentType := range YOUTUBE_MIME_LIST {
				if contentType == fields[1] {
					count++
				}
			}
			wantCount := 1
			if fields[2] == "" {
				wantCount = 0
			}
			if count != wantCount {
				t.Errorf("fixture line %d YouTube MIME list contains %q %d times, want %d", lineNumber+1, fields[1], count, wantCount)
			}
		case "constant":
			switch fields[1] {
			case "PUBLIC_SUBDIR":
				got = PUBLIC_SUBDIR
			case "VIEWS_SUBDIR":
				got = VIEWS_SUBDIR
			case "LOG_SUBDIR":
				got = LOG_SUBDIR
			case "NS2SEC":
				got = strconv.FormatInt(NS2SEC, 10)
			default:
				t.Fatalf("fixture line %d has unknown W constant %q", lineNumber+1, fields[1])
			}
		case "session_default":
			if fields[1] != "SESS_KEY" {
				t.Fatalf("fixture line %d has unknown W session default %q", lineNumber+1, fields[1])
			}
			got = SESS_KEY
		case "session_duration":
			inputs := strings.Split(fields[1], ",")
			if len(inputs) != 2 {
				t.Fatalf("fixture line %d has invalid duration inputs %q", lineNumber+1, fields[1])
			}
			expireNS, err := strconv.ParseInt(inputs[0], 10, 64)
			if err != nil {
				t.Fatalf("fixture line %d has invalid expiry duration: %v", lineNumber+1, err)
			}
			renewNS, err := strconv.ParseInt(inputs[1], 10, 64)
			if err != nil {
				t.Fatalf("fixture line %d has invalid renewal duration: %v", lineNumber+1, err)
			}
			got = strconv.FormatInt(expireNS/NS2SEC, 10) + "," + strconv.FormatInt(renewNS/NS2SEC, 10)
		case "permission":
			if fields[1] != "DEFAULT_FILEDIR_PERM" {
				t.Fatalf("fixture line %d has unknown W permission %q", lineNumber+1, fields[1])
			}
			got = strconv.FormatUint(uint64(DEFAULT_FILEDIR_PERM), 10)
		case "template":
			switch fields[1] {
			case "ERROR_DEFAULT_CONTENT":
				got = ERROR_DEFAULT_CONTENT
			case "LAYOUT_DEFAULT_CONTENT":
				got = LAYOUT_DEFAULT_CONTENT
			default:
				t.Fatalf("fixture line %d has unknown W template %q", lineNumber+1, fields[1])
			}
			digest := sha256.Sum256([]byte(got))
			got = hex.EncodeToString(digest[:])
		default:
			t.Fatalf("fixture line %d has unknown kind %q", lineNumber+1, fields[0])
		}
		if got != fields[2] {
			t.Errorf("fixture line %d %s[%q] = %q, want %q", lineNumber+1, fields[0], fields[1], got, fields[2])
		}
	}
	if len(YOUTUBE_MIME_LIST) != len(YOUTUBE_MIME2EXT) {
		t.Errorf("YouTube MIME list has %d entries for %d map entries", len(YOUTUBE_MIME_LIST), len(YOUTUBE_MIME2EXT))
	}
}
