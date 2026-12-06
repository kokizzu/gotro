import std;
import A from "../A";
import base64;
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import S from "../S";

fn main() {
    assert(S::HashPassword("abc") == "ungWv48Bz+pBQUDeXa4iI7ADYaOWF3qctBD/YfIAFa0=");
    assert(S::HashPassword("") == "47DEQpj8HBSa+/TImW+5JCeuQeRkm5NMpJWZG3hSuFU=");
    print("Gotro Goose S password hash tests: ok");
}
