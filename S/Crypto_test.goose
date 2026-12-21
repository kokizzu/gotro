import std;
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import L from "../L";
import bignum from "SorinS/bigmongoose@v0.9.5";
import bignum.aes;
import bignum.gcm;
import bignum.bcrypt;
import entropy from "SorinS/entropygoose@v0.9.5";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import S from "../S";
import X from "../X";
import SCrypto from "./Crypto";

fn main() {
    let gcm_fixture = L::ReadFile("S/testdata/aes_gcm_interop.tsv");
    assert(gcm_fixture.len > 0);
    let gcm_lines = S::Split(gcm_fixture, "\n");
    var gcm_vectors = 0;
    for line_index in gcm_lines.len {
        let line = gcm_lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 3);
        var expected_message: u8[>..] = [];
        S::MsgpAppendString(expected_message, fields[2]);
        let decrypted, decrypted_ok = SCrypto::DecryptAESGCMMsgpack(fields[1], fields[0]);
        assert(decrypted_ok && decrypted == expected_message);
        let any_value, any_ok = SCrypto::DecryptAESGCM(fields[1], fields[0]);
        let any_text, any_text_ok = X::AnyAsString(any_value);
        assert(any_ok && any_text_ok && any_text == fields[2]);
        gcm_vectors++;
    }
    assert(gcm_vectors == 1);

    let scalar_any = X::AnyString("AES-GCM dynamic scalar 世界");
    let scalar_any_encrypted, scalar_any_encrypt_ok = SCrypto::EncryptAESGCMAny(scalar_any, "0123456789abcdef0123456789abcdef");
    let scalar_any_decrypted, scalar_any_decrypt_ok = SCrypto::DecryptAESGCMAny(scalar_any_encrypted, "0123456789abcdef0123456789abcdef");
    assert(scalar_any_encrypt_ok && scalar_any_decrypt_ok);
    assert(X::AnyMessagePack(scalar_any_decrypted) == X::AnyMessagePack(scalar_any));
    let invalid_any = X::AnyInvalid();
    let invalid_any_encrypted, invalid_any_encrypt_ok = SCrypto::EncryptAESGCMAny(invalid_any, "0123456789abcdef0123456789abcdef");
    assert(!invalid_any_encrypt_ok && invalid_any_encrypted.len == 0);

    var gcm_message: u8[>..] = [];
    S::MsgpAppendString(gcm_message, "Goose AES-GCM interop 世界");
    let gcm_key = "0123456789abcdef0123456789abcdef";
    let gcm_encrypted, gcm_encrypt_ok = SCrypto::EncryptAESGCMMsgpack(gcm_message, gcm_key);
    assert(gcm_encrypt_ok && gcm_encrypted[0..5] == "gcm1:");
    let gcm_decrypted, gcm_decrypt_ok = SCrypto::DecryptAESGCMMsgpack(gcm_encrypted, gcm_key);
    assert(gcm_decrypt_ok && gcm_decrypted == gcm_message);
    let gcm_encrypted_again, gcm_encrypt_again_ok = SCrypto::EncryptAESGCMMsgpack(gcm_message, gcm_key);
    assert(gcm_encrypt_again_ok && gcm_encrypted_again != gcm_encrypted);

    let _, empty_key_encrypt_ok = SCrypto::EncryptAESGCMMsgpack(gcm_message, "");
    let _, short_key_encrypt_ok = SCrypto::EncryptAESGCMMsgpack(gcm_message, "short");
    let _, long_key_encrypt_ok = SCrypto::EncryptAESGCMMsgpack(gcm_message, "0123456789abcdef0123456789abcdefx");
    let _, empty_key_decrypt_ok = SCrypto::DecryptAESGCMMsgpack(gcm_encrypted, "");
    let _, short_key_decrypt_ok = SCrypto::DecryptAESGCMMsgpack(gcm_encrypted, "short");
    let _, long_key_decrypt_ok = SCrypto::DecryptAESGCMMsgpack(gcm_encrypted, "0123456789abcdef0123456789abcdefx");
    let _, bad_version_ok = SCrypto::DecryptAESGCMMsgpack("legacy-envelope", gcm_key);
    let _, truncated_ok = SCrypto::DecryptAESGCMMsgpack("gcm1:A", gcm_key);
    let _, malformed_base62_ok = SCrypto::DecryptAESGCMMsgpack("gcm1:invalid!", gcm_key);
    let _, invalid_message_ok = SCrypto::EncryptAESGCMMsgpack([], gcm_key);
    assert(!empty_key_encrypt_ok && !short_key_encrypt_ok && !long_key_encrypt_ok);
    assert(!empty_key_decrypt_ok && !short_key_decrypt_ok && !long_key_decrypt_ok);
    assert(!bad_version_ok && !truncated_ok && !malformed_base62_ok && !invalid_message_ok);
    var tampered = gcm_encrypted;
    tampered[5] = if tampered[5] == 'A' { 'B' } else { 'A' };
    let _, tampered_ok = SCrypto::DecryptAESGCMMsgpack(tampered, gcm_key);
    assert(!tampered_ok);
    var wrong_key: u8[>..] = [];
    wrong_key.append(gcm_key);
    wrong_key[0] ^= 1;
    let _, wrong_key_ok = SCrypto::DecryptAESGCMMsgpack(gcm_encrypted, wrong_key);
    assert(!wrong_key_ok);

    var message: u8[>..] = [];
    S::MsgpAppendString(message, "Goose AES MessagePack round trip 世界");

    let any_message = X::AnyString("Goose AES Any round trip 世界");
    let any_encrypted, any_encrypt_ok = SCrypto::EncryptAESAny(any_message, "gotro-test-key");
    assert(any_encrypt_ok && any_encrypted.len > 0);
    let any_decrypted, any_decrypt_ok = SCrypto::DecryptAESAny(any_encrypted, "gotro-test-key");
    let any_decrypted_text, any_text_ok = X::AnyAsString(any_decrypted);
    assert(any_decrypt_ok && any_text_ok && any_decrypted_text == "Goose AES Any round trip 世界");
    let go_named_aes, go_named_aes_ok = SCrypto::EncryptAES(any_message, "gotro-test-key");
    let go_named_aes_value, go_named_aes_decrypt_ok = SCrypto::DecryptAES(go_named_aes, "gotro-test-key");
    assert(go_named_aes_ok && go_named_aes_decrypt_ok);
    assert(X::AnyMessagePack(go_named_aes_value) == X::AnyMessagePack(any_message));
    let go_named_gcm, go_named_gcm_ok = SCrypto::EncryptAESGCM(any_message, "0123456789abcdef0123456789abcdef");
    let go_named_gcm_value, go_named_gcm_decrypt_ok = SCrypto::DecryptAESGCM(go_named_gcm, "0123456789abcdef0123456789abcdef");
    assert(go_named_gcm_ok && go_named_gcm_decrypt_ok);
    assert(X::AnyMessagePack(go_named_gcm_value) == X::AnyMessagePack(any_message));

    let invalid_aes_any = X::AnyInvalid();
    let invalid_aes_ciphertext, invalid_aes_encrypt_ok = SCrypto::EncryptAESAny(invalid_aes_any, "gotro-test-key");
    assert(!invalid_aes_encrypt_ok && invalid_aes_ciphertext.len == 0);

    let go_ciphertext = "AmBhpK0eOgxN9znnXcblgsgq3z2P36GBxXOQnPOjb55dqEhgdHD8gIlHcoBGWQhEQ4ADKggBEIAAA";
    let go_plaintext, go_ok = SCrypto::DecryptAESMsgpack(go_ciphertext, "gotro-test-key");
    assert(go_ok && go_plaintext == message);
    let go_any, go_any_ok = SCrypto::DecryptAES(go_ciphertext, "gotro-test-key");
    let go_any_text, go_any_text_ok = X::AnyAsString(go_any);
    assert(go_any_ok && go_any_text_ok && go_any_text == "Goose AES MessagePack round trip 世界");

    let encrypted = SCrypto::EncryptAESMsgpack(message, "gotro-test-key");
    assert(encrypted.len > 0);
    let decrypted, ok = SCrypto::DecryptAESMsgpack(encrypted, "gotro-test-key");
    assert(ok && decrypted == message);

    var nested: u8[>..] = [];
    S::MsgpAppendMapHeader(nested, 3);
    S::MsgpAppendString(nested, "count");
    S::MsgpAppendUInt(nested, 18446744073709551615);
    S::MsgpAppendString(nested, "ok");
    S::MsgpAppendBool(nested, true);
    S::MsgpAppendString(nested, "items");
    S::MsgpAppendArrayHeader(nested, 2);
    S::MsgpAppendString(nested, "one");
    S::MsgpAppendNil(nested);
    let nested_encrypted = SCrypto::EncryptAESMsgpack(nested, "");
    let nested_decrypted, nested_ok = SCrypto::DecryptAESMsgpack(nested_encrypted, "");
    assert(nested_ok && nested_decrypted == nested);
    let nested_any, nested_any_ok = SCrypto::DecryptAESAny(nested_encrypted, "");
    let nested_len, nested_map_ok = X::AnyMapLen(nested_any);
    assert(nested_any_ok && nested_map_ok && nested_len == 3);
    let nested_gcm_value, nested_gcm_value_ok = X::AnyFromMsgp(nested);
    assert(nested_gcm_value_ok);
    let nested_aes_encrypted, nested_aes_encrypt_ok = SCrypto::EncryptAESAny(nested_gcm_value, "gotro-test-key");
    let nested_aes_decrypted, nested_aes_decrypt_ok = SCrypto::DecryptAESAny(nested_aes_encrypted, "gotro-test-key");
    assert(nested_aes_encrypt_ok && nested_aes_decrypt_ok);
    assert(X::AnyMessagePack(nested_aes_decrypted) == X::AnyMessagePack(nested_gcm_value));
    let nested_gcm_encrypted, nested_gcm_encrypt_ok = SCrypto::EncryptAESGCMAny(nested_gcm_value, gcm_key);
    let nested_gcm_decrypted, nested_gcm_decrypt_ok = SCrypto::DecryptAESGCMAny(nested_gcm_encrypted, gcm_key);
    assert(nested_gcm_encrypt_ok && nested_gcm_decrypt_ok);
    assert(X::AnyMessagePack(nested_gcm_decrypted) == X::AnyMessagePack(nested_gcm_value));
    assert(X::AnyMapGetUIntValue(nested_any, "count") == 18446744073709551615);
    assert(X::AnyMapGetBoolValue(nested_any, "ok"));
    let nested_items, nested_items_ok = X::AnyMapGetString(nested_any, "items");
    let nested_items_len, nested_items_valid = X::AnyArrayLen(nested_items);
    let nested_first_item, nested_first_ok = X::AnyArrayAt(nested_items, 0);
    let nested_first_text, nested_first_text_ok = X::AnyAsString(nested_first_item);
    let nested_second_item, nested_second_ok = X::AnyArrayAt(nested_items, 1);
    assert(nested_items_ok && nested_items_valid && nested_items_len == 2);
    assert(nested_first_ok && nested_first_text_ok && nested_first_text == "one");
    assert(nested_second_ok && X::AnyIsNull(nested_second_item));

    let _, empty_ok = SCrypto::DecryptAESMsgpack("", "gotro-test-key");
    assert(!empty_ok);
    let _, empty_any_ok = SCrypto::DecryptAESAny("", "gotro-test-key");
    assert(!empty_any_ok);
    let _, invalid_ok = SCrypto::DecryptAESMsgpack("not base62!", "gotro-test-key");
    assert(!invalid_ok);
    let _, invalid_any_ok = SCrypto::DecryptAESAny("not base62!", "gotro-test-key");
    assert(!invalid_any_ok);

    let go_hash = "$2a$05$CCCCCCCCCCCCCCCCCCCCC.E5YPO9kmyuRGyh0XouQYb4YMJKvyOeW";
    assert(SCrypto::CheckPassword(go_hash, "U*U"));
    assert(!SCrypto::CheckPassword(go_hash, "wrong"));
    assert(!SCrypto::CheckPassword("invalid bcrypt hash", "U*U"));
    assert(SCrypto::CheckPasswordStatus(go_hash, "U*U") == SCrypto::PasswordCheckStatus.Valid);
    assert(SCrypto::CheckPasswordStatus(go_hash, "wrong") == SCrypto::PasswordCheckStatus.Mismatch);
    assert(SCrypto::CheckPasswordStatus("invalid bcrypt hash", "U*U") == SCrypto::PasswordCheckStatus.InvalidHash);
    assert(SCrypto::CheckPasswordStatus("$2a$05$!!!!!!!!!!!!!!!!!!!!!!AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA", "U*U") == SCrypto::PasswordCheckStatus.InvalidHash);
    assert(SCrypto::CheckPasswordStatus("%2a$10$ssssssssssssssssssssssAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA", "U*U") == SCrypto::PasswordCheckStatus.InvalidHash);
    assert(SCrypto::CheckPasswordStatus("$3a$10$ssssssssssssssssssssssAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA", "U*U") == SCrypto::PasswordCheckStatus.InvalidHash);
    assert(SCrypto::CheckPasswordStatus("$2a$32$ssssssssssssssssssssssAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA", "U*U") == SCrypto::PasswordCheckStatus.InvalidHash);
    assert(SCrypto::CheckPasswordStatus("$2x$05$CCCCCCCCCCCCCCCCCCCCC.E5YPO9kmyuRGyh0XouQYb4YMJKvyOeW", "U*U") == SCrypto::PasswordCheckStatus.Valid);
    assert(SCrypto::CheckPasswordStatus("$2$05$CCCCCCCCCCCCCCCCCCCCC.E5YPO9kmyuRGyh0XouQYb4YMJKvyOeW", "U*U") == SCrypto::PasswordCheckStatus.Valid);
    assert(SCrypto::CheckPasswordStatus("$2a$+5$CCCCCCCCCCCCCCCCCCCCC.E5YPO9kmyuRGyh0XouQYb4YMJKvyOeW", "U*U") == SCrypto::PasswordCheckStatus.Valid);
    assert(SCrypto::CheckPasswordStatus("$2a$05!CCCCCCCCCCCCCCCCCCCCC.E5YPO9kmyuRGyh0XouQYb4YMJKvyOeW", "U*U") == SCrypto::PasswordCheckStatus.Valid);
    assert(SCrypto::CheckPasswordStatus("$2a$05$CCCCCCCCCCCCCCCCCCCCC.E5YPO9kmyuRGyh0XouQYb4YMJKvyOeWextra", "U*U") == SCrypto::PasswordCheckStatus.Valid);

    let generated_hash = SCrypto::EncryptPassword("myS3cret!");
    assert(generated_hash.len == 60 && generated_hash[0..4] == "$2a$");
    assert(bignum::bcrypt_cost(generated_hash) == 10);
    assert(SCrypto::CheckPassword(generated_hash, "myS3cret!"));
    assert(!SCrypto::CheckPassword(generated_hash, "incorrect"));
    print("GOTRO_BCRYPT_HASH=", generated_hash);

    var long_password: u8[>..] = [];
    for _ in 73 { long_password.push('x'); }
    assert(!SCrypto::CheckPassword(go_hash, long_password));
    assert(SCrypto::CheckPasswordStatus(go_hash, long_password) == SCrypto::PasswordCheckStatus.Mismatch);

    print("Gotro Goose S crypto tests: ok");
}
