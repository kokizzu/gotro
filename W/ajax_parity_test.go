package W

import (
	"errors"
	"os"
	"strings"
	"testing"
)

func TestAjaxSharedParityFixture(t *testing.T) {
	contents, err := os.ReadFile("ajax_parity.tsv")
	if err != nil {
		t.Fatal(err)
	}

	var ajax Ajax
	for lineNumber, line := range strings.Split(string(contents), "\n") {
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.Split(line, "|")
		if len(fields) != 9 {
			t.Fatalf("fixture line %d has %d fields: %q", lineNumber+1, len(fields), line)
		}

		argument := fields[1]
		flag := fields[2] == "true"
		gotReturn := "-"
		switch fields[0] {
		case "new":
			ajax = NewAjax()
		case "info":
			ajax.Info(argument)
		case "error":
			gotReturn = ajax.Error(argument)
		case "error_if":
			var cause error
			if flag {
				cause = errors.New("fixture")
			}
			if ajax.ErrorIf(cause, argument) {
				gotReturn = "true"
			} else {
				gotReturn = "false"
			}
		case "overwrite_info":
			ajax.OverwriteInfo(argument)
		case "clear_errors":
			ajax.ClearErrors()
		case "test_error":
			var cause error
			if flag {
				cause = errors.New("fixture")
			}
			if ajax.TestError(cause, argument) {
				gotReturn = "true"
			} else {
				gotReturn = "false"
			}
		default:
			t.Fatalf("fixture line %d has unknown op %q", lineNumber+1, fields[0])
		}

		if gotReturn != fields[3] {
			t.Fatalf("fixture line %d return = %q, want %q", lineNumber+1, gotReturn, fields[3])
		}
		wantInfo := strings.ReplaceAll(fields[4], "@BR@", "\n<br/>")
		gotInfo, infoPresent := ajax.SX["info"]
		if fields[4] == "@missing@" {
			if infoPresent {
				t.Fatalf("fixture line %d unexpectedly has info %v", lineNumber+1, gotInfo)
			}
		} else if gotInfo != wantInfo {
			t.Fatalf("fixture line %d info = %v, want %q", lineNumber+1, gotInfo, wantInfo)
		}

		gotErrorsValue, errorsPresent := ajax.SX["errors"]
		if fields[5] == "@missing@" {
			if errorsPresent {
				t.Fatalf("fixture line %d unexpectedly has errors %v", lineNumber+1, gotErrorsValue)
			}
		} else {
			gotErrors, ok := gotErrorsValue.([]string)
			if !errorsPresent || !ok {
				t.Fatalf("fixture line %d errors has unexpected type/value: %T %v", lineNumber+1, gotErrorsValue, gotErrorsValue)
			}
			wantErrors := []string{}
			if fields[5] != "@empty@" {
				wantErrors = strings.Split(fields[5], ";")
			}
			if strings.Join(gotErrors, ";") != strings.Join(wantErrors, ";") {
				t.Fatalf("fixture line %d errors = %#v, want %#v", lineNumber+1, gotErrors, wantErrors)
			}
		}
		if got := ajax.LastError(); got != fields[6] {
			t.Fatalf("fixture line %d LastError = %q, want %q", lineNumber+1, got, fields[6])
		}
		gotHasError := "false"
		if ajax.HasError() {
			gotHasError = "true"
		}
		if gotHasError != fields[7] {
			got := gotHasError == "true"
			t.Fatalf("fixture line %d HasError = %t, want %s", lineNumber+1, got, fields[7])
		}
		gotSuccess, successPresent := ajax.SX["is_success"]
		if fields[8] == "@missing@" {
			if successPresent {
				t.Fatalf("fixture line %d unexpectedly has is_success %v", lineNumber+1, gotSuccess)
			}
		} else if !successPresent || gotSuccess != false {
			t.Fatalf("fixture line %d is_success = %v, want false", lineNumber+1, gotSuccess)
		}
	}

	withExtraField := NewAjax()
	withExtraField.SX["application_field"] = "preserved"
	withExtraField.Info("note")
	withExtraField.Error("failure")
	if got := withExtraField.SX["application_field"]; got != "preserved" {
		t.Fatalf("application_field = %v, want preserved", got)
	}
}
