import std;
import json;
import os;
import Dummy from ".";

fn main() {
    var session = Dummy::Session { .. };
    assert(Dummy::Product(session) == "Du");

    Dummy::SetStr(session, "permanent", "hello");
    assert(Dummy::GetStr(session, "permanent") == "hello");
    assert(Dummy::Expiry(session, "permanent") == 0);

    Dummy::SetInt(session, "counter", 9);
    assert(Dummy::Inc(session, "counter") == 10);
    assert(Dummy::GetInt(session, "counter") == 10);

    Dummy::FadeStr(session, "temporary", "alive", 60);
    assert(Dummy::GetString(session, "temporary") == "alive");
    let expiry = Dummy::Expiry(session, "temporary");
    assert(expiry >= 1 && expiry <= 60);

    Dummy::FadeInt(session, "expired", 7, 0);
    assert(Dummy::GetValue(session, "expired").kind == Dummy::ValueKindMissing);
    assert(Dummy::Expiry(session, "expired") == 0);

    Dummy::FadeVal(session, "typed", Dummy::Float(1.25), 60);
    let typed = Dummy::GetVal(session, "typed");
    assert(typed.kind == Dummy::ValueKindFloat && typed.float == 1.25);
    Dummy::Delete(session, "typed");
    assert(Dummy::GetValue(session, "typed").kind == Dummy::ValueKindMissing);

    Dummy::SetJson(session, "document", "{\"name\":\"Ada\",\"active\":true}");
    assert(Dummy::GetJson(session, "document") == "{\"name\":\"Ada\",\"active\":true}");
    assert(!Dummy::SetJsonChecked(session, "invalid", "{\"broken\":}"));
    assert(Dummy::GetValue(session, "invalid").kind == Dummy::ValueKindMissing);

    for _ in 1000 { Dummy::SetString(session, "rewritten", "payload"); }
    assert(Dummy::GetString(session, "rewritten") == "payload");
    assert(session.value_bytes.len <= session.live_value_bytes * 2 + 4096);
    Dummy::Del(session, "rewritten");
    assert(Dummy::GetValue(session, "rewritten").kind == Dummy::ValueKindMissing);

    Dummy::ClearAll(session);
    assert(Dummy::GetValue(session, "permanent").kind == Dummy::ValueKindMissing);
    assert(Dummy::GetValue(session, "temporary").kind == Dummy::ValueKindMissing);
    print("Gotro Goose D dummy session tests: ok");
}
