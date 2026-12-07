import std;
import A from "../A";
import L from "../L";

fn main() {
    let expected_line = src_line() + 1;
    let caller = L::CallSite();
    assert(caller.Line == expected_line && caller.FileName.len > 0);
    let explicit = L::CallSite("test.goose", 42);
    assert(L::CallSiteString(explicit) == "test.goose:42");
    assert(!L::IsError(false, "ignored"));
    print("Gotro Goose L call-site tests: ok");
}
