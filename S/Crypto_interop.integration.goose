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

    var gcm_nested_msg: u8[>..] = [];
    S::MsgpAppendMapHeader(gcm_nested_msg, 3);
    S::MsgpAppendString(gcm_nested_msg, "count");
    S::MsgpAppendUInt(gcm_nested_msg, 18446744073709551615);
    S::MsgpAppendString(gcm_nested_msg, "ok");
    S::MsgpAppendBool(gcm_nested_msg, true);
    S::MsgpAppendString(gcm_nested_msg, "items");
    S::MsgpAppendArrayHeader(gcm_nested_msg, 2);
    S::MsgpAppendString(gcm_nested_msg, "one");
    S::MsgpAppendNil(gcm_nested_msg);
    let gcm_nested, gcm_nested_ok = X::AnyFromMsgp(gcm_nested_msg);
    assert(gcm_nested_ok);
    let gcm_nested_encrypted, gcm_nested_encrypt_ok = SCrypto::EncryptAESGCMAny(gcm_nested, gcm_key);
    assert(gcm_nested_encrypt_ok);
    print("GOTRO_AES_GCM_NESTED_CIPHERTEXT=", gcm_nested_encrypted);

    var message: u8[>..] = [];
    S::MsgpAppendString(message, "Goose AES MessagePack round trip 世界");
    let encrypted = SCrypto::EncryptAESMsgpack(message, "gotro-test-key");
    print("GOTRO_AES_CIPHERTEXT=", encrypted);

    let password_hash = SCrypto::EncryptPassword("myS3cret!");
    print("GOTRO_BCRYPT_HASH=", password_hash);
}
