import std;
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import bignum from "SorinS/bigmongoose@v0.9.5";
import bignum.aes;
import bignum.bcrypt;
import entropy from "SorinS/entropygoose@v0.9.5";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import S from "../S";
import X from "../X";
import SCrypto from "./Crypto";

fn main() {
    var message: u8[>..] = [];
    S::MsgpAppendString(message, "Goose AES MessagePack round trip 世界");

    let go_ciphertext = "AmBhpK0eOgxN9znnXcblgsgq3z2P36GBxXOQnPOjb55dqEhgdHD8gIlHcoBGWQhEQ4ADKggBEIAAA";
    let go_plaintext, go_ok = SCrypto::DecryptAESMsgpack(go_ciphertext, "gotro-test-key");
    assert(go_ok && go_plaintext == message);
    let go_any, go_any_ok = SCrypto::DecryptAESAny(go_ciphertext, "gotro-test-key");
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

    let generated_hash = SCrypto::EncryptPassword("myS3cret!");
    assert(generated_hash.len == 60 && generated_hash[0..4] == "$2a$");
    assert(bignum::bcrypt_cost(generated_hash) == 10);
    assert(SCrypto::CheckPassword(generated_hash, "myS3cret!"));
    assert(!SCrypto::CheckPassword(generated_hash, "incorrect"));
    print("GOTRO_BCRYPT_HASH=", generated_hash);

    var long_password: u8[>..] = [];
    for _ in 73 { long_password.push('x'); }
    assert(!SCrypto::CheckPassword(go_hash, long_password));

    print("Gotro Goose S crypto tests: ok");
}
