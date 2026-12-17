package S

import (
	"strings"
	"testing"
)

func TestHashPassword(t *testing.T) {
	if got := HashPassword(`abc`); got != `ungWv48Bz+pBQUDeXa4iI7ADYaOWF3qctBD/YfIAFa0=` {
		t.Fatalf("HashPassword mismatch: %q", got)
	}
	if got := HashPassword(``); got != `47DEQpj8HBSa+/TImW+5JCeuQeRkm5NMpJWZG3hSuFU=` {
		t.Fatalf("HashPassword(empty) mismatch: %q", got)
	}
}

func TestEncryptAndCheckPassword(t *testing.T) {
	raw := `myS3cret!`
	hash := EncryptPassword(raw)
	if hash == `` || hash == raw {
		t.Fatalf("EncryptPassword should return bcrypt hash")
	}
	if err := CheckPassword(hash, raw); err != nil {
		t.Fatalf("CheckPassword valid input should pass: %v", err)
	}
	if err := CheckPassword(hash, raw+`x`); err == nil {
		t.Fatalf("CheckPassword invalid input should fail")
	}
}

func TestCheckPasswordStatus(t *testing.T) {
	validHash := `$2a$05$CCCCCCCCCCCCCCCCCCCCC.E5YPO9kmyuRGyh0XouQYb4YMJKvyOeW`
	longDigest := `AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA`
	tests := []struct {
		name       string
		hash       string
		password   string
		wantStatus PasswordCheckStatus
	}{
		{name: `valid`, hash: validHash, password: `U*U`, wantStatus: PasswordCheckValid},
		{name: `mismatch`, hash: validHash, password: `wrong`, wantStatus: PasswordCheckMismatch},
		{name: `overlong password`, hash: validHash, password: strings.Repeat(`x`, 73), wantStatus: PasswordCheckMismatch},
		{name: `too short`, hash: `invalid bcrypt hash`, password: `U*U`, wantStatus: PasswordCheckInvalidHash},
		{name: `invalid prefix`, hash: `%2a$10$ssssssssssssssssssssss` + longDigest, password: `U*U`, wantStatus: PasswordCheckInvalidHash},
		{name: `newer version`, hash: `$3a$10$ssssssssssssssssssssss` + longDigest, password: `U*U`, wantStatus: PasswordCheckInvalidHash},
		{name: `invalid cost`, hash: `$2a$32$ssssssssssssssssssssss` + longDigest, password: `U*U`, wantStatus: PasswordCheckInvalidHash},
		{name: `invalid salt encoding`, hash: `$2a$05$!!!!!!!!!!!!!!!!!!!!!!` + longDigest, password: `U*U`, wantStatus: PasswordCheckInvalidHash},
		{name: `unknown minor version is retained`, hash: `$2x$05$CCCCCCCCCCCCCCCCCCCCC.E5YPO9kmyuRGyh0XouQYb4YMJKvyOeW`, password: `U*U`, wantStatus: PasswordCheckValid},
		{name: `missing minor version`, hash: `$2$05$CCCCCCCCCCCCCCCCCCCCC.E5YPO9kmyuRGyh0XouQYb4YMJKvyOeW`, password: `U*U`, wantStatus: PasswordCheckValid},
		{name: `signed cost`, hash: `$2a$+5$CCCCCCCCCCCCCCCCCCCCC.E5YPO9kmyuRGyh0XouQYb4YMJKvyOeW`, password: `U*U`, wantStatus: PasswordCheckValid},
		{name: `cost delimiter is ignored`, hash: `$2a$05!CCCCCCCCCCCCCCCCCCCCC.E5YPO9kmyuRGyh0XouQYb4YMJKvyOeW`, password: `U*U`, wantStatus: PasswordCheckValid},
		{name: `trailing bytes are ignored`, hash: validHash + `extra`, password: `U*U`, wantStatus: PasswordCheckValid},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			if got := CheckPasswordStatus(test.hash, test.password); got != test.wantStatus {
				t.Fatalf("CheckPasswordStatus() = %v, want %v", got, test.wantStatus)
			}
		})
	}
}
