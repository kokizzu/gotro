import std;
import json;
import os;
import A from "../../A";
import B from "../../B";
import F from "../../F";
import I from "../../I";
import S from "../../S";
import Dummy from ".";
import X from "../../X";
import hash from "github.com/kaitk/goose-hash@v0.0.4";

fn main() {
    var session = Dummy::Session { .. };
    assert(Dummy::Product(session) == "Du");

    Dummy::SetStr(session, "permanent", "hello");
    assert(Dummy::GetStr(session, "permanent") == "hello");
    assert(Dummy::Expiry(session, "permanent") == 0);

    Dummy::SetInt(session, "counter", 9);
    assert(Dummy::Inc(session, "counter") == 10);
    assert(Dummy::GetInt(session, "counter") == 10);

    Dummy::SetVal(session, "permanent-value", Dummy::String("hello"));
    assert(Dummy::GetString(session, "permanent-value") == "hello");
    Dummy::SetFloat(session, "ratio", 1.25);
    assert(Dummy::GetFloat(session, "ratio") == 1.25);
    Dummy::SetBool(session, "active", true);
    assert(Dummy::GetBool(session, "active"));
    Dummy::SetVal(session, "integer", Dummy::Int(7));
    assert(Dummy::GetFloat(session, "integer") == 7.0);
    Dummy::SetVal(session, "false-text", Dummy::String("false"));
    assert(!Dummy::GetBool(session, "false-text"));
    Dummy::SetStr(session, "whitespace-int", " 12 ");
    assert(Dummy::GetInt(session, "whitespace-int") == 0);
    Dummy::SetStr(session, "whitespace-float", " 1.25 ");
    assert(Dummy::GetFloat(session, "whitespace-float") == 0.0);
    Dummy::SetStr(session, "numeric-float-text", "1.25");
    assert(Dummy::GetInt(session, "numeric-float-text") == 1);
    Dummy::FadeFloat(session, "temporary-ratio", 2.5, 60);
    assert(Dummy::GetFloat(session, "temporary-ratio") == 2.5 && Dummy::Expiry(session, "temporary-ratio") > 0);
    Dummy::FadeBool(session, "temporary-flag", false, 60);
    assert(!Dummy::GetBool(session, "temporary-flag") && Dummy::Expiry(session, "temporary-flag") > 0);

    Dummy::FadeStr(session, "temporary", "alive", 60);
    assert(Dummy::GetString(session, "temporary") == "alive");
    let expiry = Dummy::Expiry(session, "temporary");
    assert(expiry >= 1 && expiry <= 60);

    Dummy::FadeInt(session, "expired", 7, -10);
    assert(Dummy::GetValue(session, "expired").kind == Dummy::ValueKindMissing);
    assert(Dummy::Expiry(session, "expired") <= -10);

    Dummy::FadeVal(session, "typed", Dummy::Float(1.25), 60);
    let typed = Dummy::GetVal(session, "typed");
    assert(typed.kind == Dummy::ValueKindFloat && typed.float == 1.25);
    Dummy::Delete(session, "typed");
    assert(Dummy::GetValue(session, "typed").kind == Dummy::ValueKindMissing);

    let dynamic, dynamic_ok = X::AnyFromJson("{\"name\":\"Ada\",\"score\":7}");
    assert(dynamic_ok && Dummy::SetAny(session, "dynamic", dynamic));
    let stored_dynamic, stored_dynamic_ok = Dummy::GetAny(session, "dynamic");
    let stored_dynamic_json, stored_dynamic_json_ok = X::AnyToJson(stored_dynamic);
    assert(stored_dynamic_ok && stored_dynamic_json_ok);
    assert(stored_dynamic_json == "{\"name\":\"Ada\",\"score\":7}");
    assert(Dummy::GetJson(session, "dynamic") == "{\"name\":\"Ada\",\"score\":7}");
    let dynamic_integer = X::AnyInt(17);
    assert(Dummy::SetAny(session, "dynamic-integer", dynamic_integer));
    assert(Dummy::GetInt(session, "dynamic-integer") == 17);
    assert(Dummy::GetStr(session, "dynamic-integer") == "17");
    assert(Dummy::GetJson(session, "dynamic-integer") == "17");
    assert(Dummy::FadeAny(session, "temporary-any", dynamic, 60));
    let faded_dynamic, faded_dynamic_ok = Dummy::GetAny(session, "temporary-any");
    assert(faded_dynamic_ok && Dummy::Expiry(session, "temporary-any") >= 1);
    assert(X::AnyToJson(faded_dynamic) == "{\"name\":\"Ada\",\"score\":7}");
    assert(Dummy::FadeAny(session, "instant-any", dynamic, 0));
    let _, expired_dynamic_ok = Dummy::GetAny(session, "instant-any");
    assert(!expired_dynamic_ok);
    let invalid_dynamic = X::Any { .. };
    assert(!Dummy::SetAny(session, "invalid-any", invalid_dynamic));
    assert(Dummy::GetValue(session, "invalid-any").kind == Dummy::ValueKindMissing);
    let invalid_dynamic_value = Dummy::AnyValue(invalid_dynamic);
    Dummy::SetValue(session, "invalid-tagged-any", copy(invalid_dynamic_value));
    Dummy::FadeValue(session, "invalid-faded-any", copy(invalid_dynamic_value), 60);
    assert(Dummy::GetValue(session, "invalid-tagged-any").kind == Dummy::ValueKindMissing);
    assert(Dummy::GetValue(session, "invalid-faded-any").kind == Dummy::ValueKindMissing);
    let _, missing_dynamic_ok = Dummy::GetAny(session, "missing-any");
    assert(!missing_dynamic_ok);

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
    assert(session.kinds.len == 0 && session.key_bytes.len == 0 && session.value_bytes.len == 0);
    assert(Dummy::GetValue(session, "permanent").kind == Dummy::ValueKindMissing);
    assert(Dummy::GetValue(session, "temporary").kind == Dummy::ValueKindMissing);
    assert(Dummy::GetValue(session, "expired").kind == Dummy::ValueKindMissing);
    assert(Dummy::GetValue(session, "dynamic").kind == Dummy::ValueKindMissing);
    print("Gotro Goose D dummy session tests: ok");
}
