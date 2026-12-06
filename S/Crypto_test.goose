import std;
import A from "../A";
import bignum from "SorinS/bigmongoose@v0.9.5";
import bignum.aes;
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

    print("Gotro Goose S AES MessagePack tests: ok");
}
