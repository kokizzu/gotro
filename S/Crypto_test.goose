import std;
import A from "../A";
import bignum from "SorinS/bigmongoose@v0.9.5";
import bignum.aes;
import bignum.bcrypt;
import entropy from "SorinS/entropygoose@v0.9.5";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import S from "../S";
import SCrypto from "./Crypto";

fn main() {
    var message: u8[>..] = [];
    S::MsgpAppendString(message, "Goose AES MessagePack round trip 世界");

    let go_ciphertext = "AmBhpK0eOgxN9znnXcblgsgq3z2P36GBxXOQnPOjb55dqEhgdHD8gIlHcoBGWQhEQ4ADKggBEIAAA";
    let go_plaintext, go_ok = SCrypto::DecryptAESMsgpack(go_ciphertext, "gotro-test-key");
    assert(go_ok && go_plaintext == message);

    let encrypted = SCrypto::EncryptAESMsgpack(message, "gotro-test-key");
    assert(encrypted.len > 0);
    let decrypted, ok = SCrypto::DecryptAESMsgpack(encrypted, "gotro-test-key");
    assert(ok && decrypted == message);

    var nested: u8[>..] = [];
    S::MsgpAppendMapHeader(nested, 2);
    S::MsgpAppendString(nested, "count");
    S::MsgpAppendUInt(nested, 18446744073709551615);
    S::MsgpAppendString(nested, "ok");
    S::MsgpAppendBool(nested, true);
    let nested_encrypted = SCrypto::EncryptAESMsgpack(nested, "");
    let nested_decrypted, nested_ok = SCrypto::DecryptAESMsgpack(nested_encrypted, "");
    assert(nested_ok && nested_decrypted == nested);

    let _, empty_ok = SCrypto::DecryptAESMsgpack("", "gotro-test-key");
    assert(!empty_ok);
    let _, invalid_ok = SCrypto::DecryptAESMsgpack("not base62!", "gotro-test-key");
    assert(!invalid_ok);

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
