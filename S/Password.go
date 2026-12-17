package S

import (
	"crypto/sha256"
	"encoding/base64"
	"errors"

	"golang.org/x/crypto/bcrypt"

	"github.com/kokizzu/gotro/L"
)

// HashPassword hash password with sha256 (without salt)
func HashPassword(pass string) string {
	res1 := []byte(pass)
	res2 := sha256.Sum256(res1)
	res3 := res2[:]
	return base64.StdEncoding.EncodeToString(res3)
}

// EncryptPassword hash password (with salt)
func EncryptPassword(s string) string {
	saltedBytes := []byte(s)
	hashedBytes, err := bcrypt.GenerateFromPassword(saltedBytes, bcrypt.DefaultCost)
	L.PanicIf(err, `failed to encrypt password`)

	return string(hashedBytes[:])
}

// CheckPassword check encrypted password
func CheckPassword(hash string, rawPassword string) error {
	incoming := []byte(rawPassword)
	existing := []byte(hash)
	return bcrypt.CompareHashAndPassword(existing, incoming)
}

// PasswordCheckStatus summarizes the result of checking a bcrypt password.
type PasswordCheckStatus uint8

const (
	// PasswordCheckValid means the password matches the hash.
	PasswordCheckValid PasswordCheckStatus = iota
	// PasswordCheckMismatch means the hash is valid but the password does not match.
	PasswordCheckMismatch
	// PasswordCheckInvalidHash means the hash could not be parsed or verified.
	PasswordCheckInvalidHash
)

// CheckPasswordStatus distinguishes an incorrect password from an invalid
// bcrypt hash. Use CheckPassword when the underlying bcrypt error is needed.
func CheckPasswordStatus(hash string, rawPassword string) PasswordCheckStatus {
	err := CheckPassword(hash, rawPassword)
	switch {
	case err == nil:
		return PasswordCheckValid
	case errors.Is(err, bcrypt.ErrMismatchedHashAndPassword):
		return PasswordCheckMismatch
	default:
		return PasswordCheckInvalidHash
	}
}
