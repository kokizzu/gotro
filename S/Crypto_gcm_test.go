package S

import (
	"bytes"
	"os"
	"strings"
	"testing"

	"github.com/jxskiss/base62"
	"github.com/vmihailenco/msgpack/v5"
)

func TestAESGCMInteropFixture(t *testing.T) {
	data, err := os.ReadFile("testdata/aes_gcm_interop.tsv")
	if err != nil {
		t.Fatal(err)
	}
	lines := strings.Split(strings.TrimSpace(string(data)), "\n")
	if len(lines) != 2 {
		t.Fatalf("AES-GCM fixture rows = %d, want header and one vector", len(lines))
	}
	fields := strings.Split(lines[1], "|")
	if len(fields) != 3 {
		t.Fatalf("AES-GCM fixture fields = %d, want 3", len(fields))
	}
	key := []byte(fields[0])
	nonce := []byte("0123456789ab")
	plaintext, err := msgpack.Marshal(fields[2])
	if err != nil {
		t.Fatal(err)
	}
	gcm, err := newAESGCM(key)
	if err != nil {
		t.Fatal(err)
	}
	sealed := gcm.Seal(append([]byte(nil), nonce...), nonce, plaintext, []byte(aesGCMVersionPrefix))
	gotEnvelope := aesGCMVersionPrefix + base62.EncodeToString(sealed)
	if gotEnvelope != fields[1] {
		t.Fatalf("AES-GCM fixture envelope = %s, want %s", gotEnvelope, fields[1])
	}
	var decoded string
	if err := DecryptAESGCM(fields[1], key, &decoded); err != nil {
		t.Fatalf("DecryptAESGCM fixture: %v", err)
	}
	if decoded != fields[2] {
		t.Fatalf("AES-GCM fixture plaintext = %q, want %q", decoded, fields[2])
	}
}

func TestAESGCMRoundTripUsesVersionedEnvelope(t *testing.T) {
	type payload struct {
		Name  string
		Count int64
	}

	key := bytes.Repeat([]byte{0x42}, 32)
	want := payload{Name: "round trip 世界", Count: 1<<60 + 17}
	encoded, err := EncryptAESGCM(want, key)
	if err != nil {
		t.Fatalf("EncryptAESGCM failed: %v", err)
	}
	if !strings.HasPrefix(encoded, "gcm1:") {
		t.Fatalf("envelope = %q, want gcm1 version prefix", encoded)
	}

	var got payload
	if err := DecryptAESGCM(encoded, key, &got); err != nil {
		t.Fatalf("DecryptAESGCM failed: %v", err)
	}
	if got != want {
		t.Fatalf("decrypted payload = %#v, want %#v", got, want)
	}

	again, err := EncryptAESGCM(want, key)
	if err != nil {
		t.Fatalf("second EncryptAESGCM failed: %v", err)
	}
	if again == encoded {
		t.Fatal("two encryptions reused the same nonce and envelope")
	}
}

func TestAESGCMRejectsTamperingWithoutChangingOutput(t *testing.T) {
	key := bytes.Repeat([]byte{0x24}, 32)
	encoded, err := EncryptAESGCM("authenticated payload", key)
	if err != nil {
		t.Fatalf("EncryptAESGCM failed: %v", err)
	}

	tampered := []byte(encoded)
	if tampered[len("gcm1:")] == '0' {
		tampered[len("gcm1:")] = '1'
	} else {
		tampered[len("gcm1:")] = '0'
	}
	out := "must remain unchanged"
	if err := DecryptAESGCM(string(tampered), key, &out); err == nil {
		t.Fatal("DecryptAESGCM accepted a modified envelope")
	}
	if out != "must remain unchanged" {
		t.Fatalf("failed decryption modified output to %q", out)
	}

	wrongKey := bytes.Repeat([]byte{0x25}, 32)
	if err := DecryptAESGCM(encoded, wrongKey, &out); err == nil {
		t.Fatal("DecryptAESGCM accepted the wrong key")
	}
}

func TestAESGCMRejectsInvalidKeysAndEnvelope(t *testing.T) {
	for _, key := range [][]byte{nil, make([]byte, 31), make([]byte, 33)} {
		if _, err := EncryptAESGCM("payload", key); err == nil {
			t.Fatalf("EncryptAESGCM accepted a %d-byte key", len(key))
		}
		if err := DecryptAESGCM("gcm1:AA", key, new(string)); err == nil {
			t.Fatalf("DecryptAESGCM accepted a %d-byte key", len(key))
		}
	}

	if err := DecryptAESGCM("legacy-envelope", bytes.Repeat([]byte{1}, 32), new(string)); err == nil {
		t.Fatal("DecryptAESGCM accepted an envelope without a recognized version")
	}
}
