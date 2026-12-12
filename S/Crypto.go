package S

import (
	"crypto/aes"
	"crypto/cipher"
	"crypto/rand"
	"fmt"
	"io"
	"strings"

	"github.com/vmihailenco/msgpack/v5"

	"github.com/jxskiss/base62"

	"github.com/kokizzu/gotro/L"
)

// symmetric cryptography for string using golang

const aesGCMVersionPrefix = "gcm1:"

func createKey(key string) cipher.Block {
	if key == `` {
		key = `1234567890abcdef`
	}
	kLen := len(key)
	if kLen < 16 {
		for len(key) < 16 {
			key += key
		}
		key = key[:16]
	} else if kLen < 24 {
		for len(key) < 24 {
			key += key
		}
		key = key[:24]
	} else if kLen < 32 {
		for len(key) < 32 {
			key += key
		}
		key = key[:32]
	} else if kLen > 32 {
		key = key[:32]
	}
	block, err := aes.NewCipher([]byte(key))
	L.PanicIf(err, `aes.NewCipher`)
	return block
}

// EncryptAES encrypts a MessagePack value using the legacy AES-CTR envelope.
// The envelope is not authenticated and must not be used for new data.
//
// Deprecated: Use EncryptAESGCM with a securely generated 32-byte key.
func EncryptAES(in any, key string) (encryptedStr string) {
	block := createKey(key)
	plaintext, err := msgpack.Marshal(in)
	L.PanicIf(err, `msgpack.Marshal`)
	ciphertext := make([]byte, aes.BlockSize+len(plaintext))
	iv := ciphertext[:aes.BlockSize]
	_, err = io.ReadFull(rand.Reader, iv)
	L.PanicIf(err, `io.ReadFull rand.Reader`)

	stream := cipher.NewCTR(block, iv)
	stream.XORKeyStream(ciphertext[aes.BlockSize:], plaintext)

	// convert to base64
	return base62.EncodeToString(ciphertext)
}

// DecryptAES reads the legacy AES-CTR envelope. It remains for backwards
// compatibility and does not authenticate ciphertext.
//
// Deprecated: Use DecryptAESGCM for versioned authenticated envelopes.
func DecryptAES(encryptedStr, key string, out any) bool {
	block := createKey(key)
	ciphertext, err := base62.DecodeString(encryptedStr)
	if L.IsError(err, `base64.DecodeString`) {
		return false
	}
	if len(ciphertext) < aes.BlockSize {
		return false
	}

	iv := ciphertext[:aes.BlockSize]
	ciphertext = ciphertext[aes.BlockSize:]

	stream := cipher.NewCTR(block, iv)
	stream.XORKeyStream(ciphertext, ciphertext)

	err = msgpack.Unmarshal(ciphertext, out)
	return !L.IsError(err, `msgpack.Unmarshal`)
}

func newAESGCM(key []byte) (cipher.AEAD, error) {
	if len(key) != 32 {
		return nil, fmt.Errorf("AES-GCM requires a 32-byte key, got %d bytes", len(key))
	}
	block, err := aes.NewCipher(key)
	if err != nil {
		return nil, fmt.Errorf("aes.NewCipher: %w", err)
	}
	gcm, err := cipher.NewGCM(block)
	if err != nil {
		return nil, fmt.Errorf("cipher.NewGCM: %w", err)
	}
	return gcm, nil
}

// EncryptAESGCM serializes value as MessagePack and encrypts it with
// AES-256-GCM. The returned gcm1 envelope authenticates its version prefix.
// key must be a securely generated 32-byte secret, not a human password.
func EncryptAESGCM(value any, key []byte) (string, error) {
	gcm, err := newAESGCM(key)
	if err != nil {
		return "", err
	}
	plaintext, err := msgpack.Marshal(value)
	if err != nil {
		return "", fmt.Errorf("msgpack.Marshal: %w", err)
	}
	nonce := make([]byte, gcm.NonceSize())
	if _, err := io.ReadFull(rand.Reader, nonce); err != nil {
		return "", fmt.Errorf("crypto/rand: %w", err)
	}
	payload := gcm.Seal(nonce, nonce, plaintext, []byte(aesGCMVersionPrefix))
	return aesGCMVersionPrefix + base62.EncodeToString(payload), nil
}

// DecryptAESGCM authenticates and decodes a gcm1 MessagePack envelope into out.
// key must be the same securely generated 32-byte secret used for encryption.
func DecryptAESGCM(encrypted string, key []byte, out any) error {
	gcm, err := newAESGCM(key)
	if err != nil {
		return err
	}
	if !strings.HasPrefix(encrypted, aesGCMVersionPrefix) {
		return fmt.Errorf("unsupported AES-GCM envelope version")
	}
	payload, err := base62.DecodeString(encrypted[len(aesGCMVersionPrefix):])
	if err != nil {
		return fmt.Errorf("base62.DecodeString: %w", err)
	}
	minSize := gcm.NonceSize() + gcm.Overhead()
	if len(payload) < minSize {
		return fmt.Errorf("AES-GCM envelope is truncated")
	}
	nonce, ciphertext := payload[:gcm.NonceSize()], payload[gcm.NonceSize():]
	plaintext, err := gcm.Open(nil, nonce, ciphertext, []byte(aesGCMVersionPrefix))
	if err != nil {
		return fmt.Errorf("AES-GCM authentication failed")
	}
	if err := msgpack.Unmarshal(plaintext, out); err != nil {
		return fmt.Errorf("msgpack.Unmarshal: %w", err)
	}
	return nil
}
