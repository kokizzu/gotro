package C

import "testing"

func TestCharClassifiers(t *testing.T) {
	if !IsDigit('9') || IsDigit('x') {
		t.Fatalf("IsDigit mismatch")
	}
	if !IsDigit('0') || IsDigit('/') || IsDigit(':') {
		t.Fatalf("IsDigit boundary mismatch")
	}
	if !IsAlpha(byte('A')) || !IsAlpha('z') || IsAlpha('7') {
		t.Fatalf("IsAlpha mismatch")
	}
	if IsAlpha(rune(0x00E9)) || IsAlpha(rune(0x03A9)) {
		t.Fatalf("IsAlpha should accept ASCII letters only")
	}
	if !IsIdentStart('_') || IsIdentStart('-') {
		t.Fatalf("IsIdentStart mismatch")
	}
	if !IsIdent('9') || !IsIdent('_') || IsIdent('!') {
		t.Fatalf("IsIdent mismatch")
	}
	if !IsValidFilename(' ') || !IsValidFilename('-') || IsValidFilename('/') {
		t.Fatalf("IsValidFilename mismatch")
	}
	if !IsValidFilename(',') || !IsValidFilename('.') || IsValidFilename(rune(0x00E9)) {
		t.Fatalf("IsValidFilename boundary mismatch")
	}
}
