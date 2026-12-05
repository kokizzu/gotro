import std;
import B from "../B";

fn main() {
    assert(B::ToS(true) == "true");
    assert(B::ToS(false) == "false");
    print("Gotro Goose B tests: ok");
}
