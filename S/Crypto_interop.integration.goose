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
    let encrypted = SCrypto::EncryptAESMsgpack(message, "gotro-test-key");
    print("GOTRO_AES_CIPHERTEXT=", encrypted);
}
