import std;
import bignum from "SorinS/bigmongoose@v0.9.5";
import bignum.aes;
import bignum.gcm;
import bignum.bcrypt;
import entropy from "SorinS/entropygoose@v0.9.5";
import S from "..";
import X from "../../X";

namespace SCrypto;

const aes_gcm_version_prefix = "gcm1:";

const aes_base62_alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789";

fn aes_normalized_key(key: const u8[:]) -> u8[>..] {
    let source = if key.len == 0 { "1234567890abcdef" } else { key };
    let length = if source.len < 16 { 16 } else if source.len < 24 { 24 } else { 32 };
    var normalized: u8[>..] = [];
    for index in length { normalized.push(source[index % source.len]); }
    return normalized;
}

fn aes_base62_read6(source: const u8[:], position: i64) -> u8 {
    var index = position / 8;
    var remainder = position % 8;
    if remainder == 0 { index--; remainder = 8; }
    var value = (source[index] as! u64) >> (8 - remainder);
    if remainder < 6 && index > 0 {
        value |= (source[index - 1] as! u64) << remainder;
    }
    return (value & 0x3f) as! u8;
}

fn aes_base62_encode(source: const u8[:]) -> u8[>..] {
    var result: u8[>..] = [];
    var position = source.len * 8;
    while position > 0 {
        var value = aes_base62_read6(source, position);
        var width = 6;
        if (value & 0x1e) == 0x1e {
            if position > 6 || value > 31 { width = 5; }
            value &= 0x1f;
        }
        result.push(aes_base62_alphabet[value as! i64]);
        position -= width;
    }
    return result;
}

fn aes_base62_value(character: u8) -> u8, bool {
    if character >= 'A' && character <= 'Z' { return character - 'A', true; }
    if character >= 'a' && character <= 'z' { return 26 + character - 'a', true; }
    if character >= '0' && character <= '9' { return 52 + character - '0', true; }
    return 0, false;
}

fn aes_base62_bit_length(value: u8) -> i64 {
    var current = value;
    var length = 0;
    while current > 0 { length++; current >>= 1; }
    return length;
}

fn aes_base62_decode(encoded: const u8[:]) -> u8[>..], bool {
    var result: u8[>..] = [];
    var buffer: u64     = 0;
    var buffered_bits = 0;
    for index in encoded.len {
        let value, valid = aes_base62_value(encoded[index]);
        if !valid { return [], false; }
        var width = 0;
        if index + 1 == encoded.len { width = aes_base62_bit_length(value); }
        else if (value & 0x1e) == 0x1e { width = 5; }
        else { width = 6; }
        buffer |= (value as! u64) << buffered_bits;
        buffered_bits += width;
        while buffered_bits >= 8 {
            result.push((buffer & 0xff) as! u8);
            buffer >>= 8;
            buffered_bits -= 8;
        }
    }
    if buffered_bits > 0 { result.push((buffer & 0xff) as! u8); }
    var left = 0;
    var right = result.len - 1;
    while left < right {
        let byte = result[left];
        result[left] = result[right];
        result[right] = byte;
        left++;
        right--;
    }
    return result, true;
}

// EncryptAESMsgpack emits Gotro's Go-compatible AES-CTR, MessagePack, and
// base62 envelope. The input must contain exactly one valid MessagePack value.
// This legacy CTR format does not authenticate its ciphertext.
fn EncryptAESMsgpack(message: const u8[:], key: const u8[:]) -> u8[>..] {
    assert(message.len > 0);
    let end, valid = S::MsgpValueEnd(message, 0);
    assert(valid && end == message.len);

    var iv: u8[16] = [0; 16];
    if !random_bytes(iv) { abort("operating system did not provide secure random bytes"); }
    let normalized_key = aes_normalized_key(key);
    let cipher = bignum::aes_init(normalized_key);
    var ciphertext: u8[>..] = [];
    ciphertext.append(iv);
    ciphertext.append(message);
    bignum::aes_ctr(cipher, iv, ciphertext[16..]);
    return aes_base62_encode(ciphertext);
}

// EncryptAESAny serializes an owned X::Any value and emits the legacy Go-compatible
// AES-CTR envelope. This unauthenticated format is retained for compatibility only.
fn EncryptAESAny(value: X::Any&, key: const u8[:]) -> u8[>..], bool {
    if !X::AnyIsValid(value) { return [], false; }
    let message = X::AnyMessagePack(value);
    if message.len == 0 { return [], false; }
    return EncryptAESMsgpack(message, key), true;
}

// EncryptAES is the Go-named dynamic-value adapter for the legacy AES-CTR
// envelope. Goose callers pass an explicit owned X::Any value.
fn EncryptAES(value: X::Any&, key: const u8[:]) -> u8[>..], bool {
    return EncryptAESAny(value, key);
}

// DecryptAESMsgpack reverses EncryptAESMsgpack and rejects malformed base62,
// short envelopes, and plaintext that is not exactly one MessagePack value.
fn DecryptAESMsgpack(encoded: const u8[:], key: const u8[:]) -> u8[>..], bool {
    let ciphertext, valid = aes_base62_decode(encoded);
    if !valid || ciphertext.len < 16 { return [], false; }
    var iv: u8[16] = [0; 16];
    for index in 16 { iv[index] = ciphertext[index]; }
    let normalized_key = aes_normalized_key(key);
    let cipher = bignum::aes_init(normalized_key);
    bignum::aes_ctr(cipher, iv, ciphertext[16..]);
    let message = ciphertext[16..];
    if message.len == 0 { return [], false; }
    let end, message_valid = S::MsgpValueEnd(message, 0);
    if !message_valid || end != message.len { return [], false; }
    return message, true;
}

// DecryptAESAny decrypts one legacy AES-CTR MessagePack envelope into Gotro's
// tagged dynamic value. Nested arrays, maps, and extensions remain owned
// MessagePack payloads inside X::Any; callers can inspect them with X helpers.
fn DecryptAESAny(encoded: const u8[:], key: const u8[:]) -> X::Any, bool {
    let message, decrypted = DecryptAESMsgpack(encoded, key);
    if !decrypted { return X::AnyInvalid(), false; }
    return X::AnyFromMsgp(message);
}

// DecryptAES is the Go-named adapter that returns a decrypted dynamic value.
fn DecryptAES(encoded: const u8[:], key: const u8[:]) -> X::Any, bool {
    return DecryptAESAny(encoded, key);
}

// EncryptAESGCMMsgpack emits Go's versioned AES-256-GCM MessagePack envelope.
// The key must be exactly 32 bytes; the version prefix is authenticated as AAD.
fn EncryptAESGCMMsgpack(message: const u8[:], key: const u8[:]) -> u8[>..], bool {
    if key.len != 32 || message.len == 0 || message.len > bignum::GCM_MAX { return [], false; }
    let end, valid = S::MsgpValueEnd(message, 0);
    if !valid || end != message.len { return [], false; }

    var nonce: u8[12] = [0; 12];
    if !entropy::try_random_bytes(nonce) { return [], false; }
    let sealed = bignum::aes_gcm_seal(key, nonce, aes_gcm_version_prefix, message);
    var payload: u8[>..] = [];
    payload.append(nonce);
    payload.append(sealed);
    var encoded: u8[>..] = aes_gcm_version_prefix;
    encoded.append(aes_base62_encode(payload));
    return encoded, true;
}

// EncryptAESGCMAny serializes an owned X::Any value and encrypts it with the
// authenticated Go-compatible AES-256-GCM envelope.
fn EncryptAESGCMAny(value: X::Any&, key: const u8[:]) -> u8[>..], bool {
    if !X::AnyIsValid(value) { return [], false; }
    return EncryptAESGCMMsgpack(X::AnyMessagePack(value), key);
}

// EncryptAESGCM is the Go-named authenticated adapter for an explicit X::Any.
fn EncryptAESGCM(value: X::Any&, key: const u8[:]) -> u8[>..], bool {
    return EncryptAESGCMAny(value, key);
}

// DecryptAESGCMMsgpack authenticates and decodes one Go-compatible gcm1
// envelope. It rejects wrong keys, malformed base62, bad tags, and invalid
// or trailing MessagePack bytes without exposing unauthenticated plaintext.
fn DecryptAESGCMMsgpack(encoded: const u8[:], key: const u8[:]) -> u8[>..], bool {
    if key.len != 32 || encoded.len <= aes_gcm_version_prefix.len ||
       encoded[..aes_gcm_version_prefix.len] != aes_gcm_version_prefix {
        return [], false;
    }
    let payload, valid = aes_base62_decode(encoded[aes_gcm_version_prefix.len..]);
    if !valid || payload.len < 12 + 16 { return [], false; }

    var nonce: u8[12] = [0; 12];
    for index in 12 { nonce[index] = payload[index]; }
    let message, authenticated = bignum::aes_gcm_open(key, nonce, aes_gcm_version_prefix, payload[12..]);
    if !authenticated || message.len == 0 { return [], false; }
    let end, message_valid = S::MsgpValueEnd(message, 0);
    if !message_valid || end != message.len { return [], false; }
    return message, true;
}

// DecryptAESGCMAny returns one authenticated envelope as an owned X::Any.
fn DecryptAESGCMAny(encoded: const u8[:], key: const u8[:]) -> X::Any, bool {
    let message, decrypted = DecryptAESGCMMsgpack(encoded, key);
    if !decrypted { return X::AnyInvalid(), false; }
    return X::AnyFromMsgp(message);
}

// DecryptAESGCM is the Go-named adapter that returns an authenticated X::Any.
fn DecryptAESGCM(encoded: const u8[:], key: const u8[:]) -> X::Any, bool {
    return DecryptAESGCMAny(encoded, key);
}

// EncryptPassword creates a Go x/crypto-compatible bcrypt hash at Go's
// DefaultCost. As with Go's EncryptPassword helper, an overlong password
// aborts instead of returning a partial hash.
fn EncryptPassword(password: const u8[:]) -> u8[>..] {
    var salt: u8[16] = [0; 16];
    if !random_bytes(salt) { abort("operating system did not provide secure random bytes"); }
    let hash, ok = bignum::bcrypt_hash_with(password, bignum::BCRYPT_DEFAULT_COST, salt);
    if !ok { abort("failed to encrypt password"); }
    return hash;
}

// PasswordCheckStatus distinguishes successful, mismatched, and invalid
// bcrypt password checks.
enum PasswordCheckStatus {
    Valid,
    Mismatch,
    InvalidHash,
}

fn password_hash_for_verification(hash: const u8[:]) -> u8[>..], bool {
    var normalized: u8[>..] = [];
    if hash.len < 59 || hash[0] != '$' || hash[1] > '2' { return normalized, false; }

    // Match the prefix and cost checks made by Go's bcrypt parser. Hashes
    // without a minor version use "$2$"; the common format uses "$2a$".
    let cost_start = if hash[2] == '$' { 3 } else { 4 };
    let tens = hash[cost_start];
    let ones = hash[cost_start + 1];
    var cost = 0;
    if tens == '+' {
        let one_digit_cost = (ones as! i64) - 48;
        if one_digit_cost < 4 || one_digit_cost > 9 { return normalized, false; }
        cost = one_digit_cost;
    } else {
        if tens < '0' || tens > '9' || ones < '0' || ones > '9' { return normalized, false; }
        cost = ((tens as! i64) - 48) * 10 + ((ones as! i64) - 48);
    }
    if cost < 4 || cost > 31 { return normalized, false; }

    // Go decodes the 22-byte bcrypt salt before it checks the digest. The
    // digest itself is compared as text and is not base64-decoded.
    let salt_start = cost_start + 3;
    for index in 22 {
        let value = hash[salt_start + index];
        let valid = value == '.' || value == '/' ||
            (value >= 'A' && value <= 'Z') ||
            (value >= 'a' && value <= 'z') ||
            (value >= '0' && value <= '9');
        if !valid { return normalized, false; }
    }

    // Go's parser accepts a few non-canonical spellings (such as a signed
    // one-digit cost) and ignores bytes after the 31-character digest. Build
    // the equivalent canonical hash before calling the stricter Goose bcrypt
    // verifier so those Go-compatible hashes still verify.
    normalized.push('$');
    normalized.push('2');
    normalized.push('a');
    normalized.push('$');
    if cost < 10 {
        normalized.push('0');
        normalized.push((48 + cost) as! u8);
    } else {
        normalized.push((48 + cost / 10) as! u8);
        normalized.push((48 + cost % 10) as! u8);
    }
    normalized.push('$');
    let available = hash.len - salt_start;
    let copied = if available > 53 { 53 } else { available };
    for index in copied { normalized.push(hash[salt_start + index]); }
    return normalized, true;
}

// CheckPasswordStatus classifies the result as Valid, Mismatch, or InvalidHash.
fn CheckPasswordStatus(hash: const u8[:], rawPassword: const u8[:]) -> PasswordCheckStatus {
    let compatible_hash, parseable = password_hash_for_verification(hash);
    if !parseable { return PasswordCheckStatus.InvalidHash; }
    if bignum::bcrypt_verify(compatible_hash, rawPassword) { return PasswordCheckStatus.Valid; }
    return PasswordCheckStatus.Mismatch;
}

// CheckPassword keeps the boolean helper: false means mismatch or invalid hash.
fn CheckPassword(hash: const u8[:], rawPassword: const u8[:]) -> bool {
    return CheckPasswordStatus(hash, rawPassword) == PasswordCheckStatus.Valid;
}
