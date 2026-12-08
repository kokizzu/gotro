import std;
import A from "../A";
import L from "../L";

fn main() {
    let expected_line = src_line() + 1;
    let caller = L::CallSite();
    assert(caller.Line == expected_line && caller.FileName.len > 0);
    let explicit = L::CallSite("test.goose", 42);
    assert(L::CallSiteString(explicit) == "test.goose:42");
    let explicit_message = L::FormatCallSiteMessage("boom", "test.goose", 42);
    assert(explicit_message == "test.goose:42: boom");
    let message_line = src_line() + 1;
    let inferred_message = L::FormatCallSiteMessage("boom");
    assert(ends_with(inferred_message, str(":", message_line, ": boom")));
    assert(!L::IsError(false, "ignored"));
    print("Gotro Goose L call-site tests: ok");
}
