import std;
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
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
    var gcm_message: u8[>..] = [];
    S::MsgpAppendString(gcm_message, "Goose AES-GCM interop 世界");
    let gcm_key = "0123456789abcdef0123456789abcdef";
    let gcm_value, gcm_value_ok = X::AnyFromMsgp(gcm_message);
    assert(gcm_value_ok);
    let gcm_encrypted, gcm_encrypt_ok = SCrypto::EncryptAESGCMAny(gcm_value, gcm_key);
    assert(gcm_encrypt_ok);
    print("GOTRO_AES_GCM_CIPHERTEXT=", gcm_encrypted);

    var message: u8[>..] = [];
    S::MsgpAppendString(message, "Goose AES MessagePack round trip 世界");
    let encrypted = SCrypto::EncryptAESMsgpack(message, "gotro-test-key");
    print("GOTRO_AES_CIPHERTEXT=", encrypted);

    let password_hash = SCrypto::EncryptPassword("myS3cret!");
    print("GOTRO_BCRYPT_HASH=", password_hash);
}
