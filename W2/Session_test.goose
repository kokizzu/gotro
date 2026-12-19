import std;
import A from "../A";
import B from "../B";
import F from "../F";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import I from "../I";
import L from "../L";
import M from "../M";
import regex;
import S from "../S";
import X from "../X";
import W2 from "../W2";
import W2Http from "./http";

fn test_session_map() -> X::Any {
    var builder = X::AnyMapBegin();
    let id_key = X::AnyString("id");
    let id_value = X::AnyString("7");
    assert(X::AnyMapAppend(builder, id_key, id_value));
    return X::AnyMapFinish(builder);
}

fn test_empty_session_map() -> X::Any {
    var builder = X::AnyMapBegin();
    return X::AnyMapFinish(builder);
}

fn main() {
    let user_agent = "GooseSessionTest/1";
    let ip_address = "127.0.0.1:4567";
    let options = W2::SessionOptions { ExpireSeconds: 120, RenewSeconds: 30 };
    var missing = W2::SessionState { .. };
    var missing_values = test_empty_session_map();
    let missing_candidate = W2::SessionTokenCandidate(user_agent);
    let deleted_missing, missing_ok = W2::SessionLoad(
        missing, user_agent, ip_address, "", missing_values, missing_candidate, 1000, options,
    );
    assert(missing_ok && deleted_missing.len == 0);
    assert(missing.Key == missing_candidate && missing.Changed);
    assert(missing.UserAgent == user_agent && missing.IpAddress == ip_address);
    assert(missing.PersistTTLSeconds == options.ExpireSeconds);
    assert(X::AnyMapGetIntValue(missing.Values, "key_at") == 1000);

    var missing_response = W2::ResponseCommon { .. };
    assert(W2::SessionSave(missing, 117, missing_response));
    assert(missing_response.SessionToken == missing.Key);
    assert(missing_response.HasSessionMaxAge && missing_response.SessionMaxAgeSeconds == 117);
    var missing_response_buffer: u8[>..] = [];
    var missing_keep_alive = true;
    var missing_stream = http::Stream { .. };
    var missing_reply = http::Reply {
        buf:   missing_response_buffer, common: "", keep_alive: missing_keep_alive,
        minor: 1, head: false, stream: missing_stream, ..
    };
    W2::BeginResponse(missing_reply, missing_response, W2::CookieConfig {
        Name: "sid", Logout: "LOGOUT", Path: "/", ..
    });
    http::finish(missing_reply, http::NO_TYPE, "");
    assert(find(missing_response_buffer, "; Path=/; Max-Age=117\r\n") >= 0);
    assert(find(missing_response_buffer, "; Expires=") < 0);
    var expired_response = W2::ResponseCommon { .. };
    assert(W2::SessionSave(missing, 0, expired_response));
    var expired_response_buffer: u8[>..] = [];
    var expired_keep_alive = true;
    var expired_stream = http::Stream { .. };
    var expired_reply = http::Reply {
        buf:   expired_response_buffer, common: "", keep_alive: expired_keep_alive,
        minor: 1, head: false, stream: expired_stream, ..
    };
    W2::BeginResponse(expired_reply, expired_response, W2::CookieConfig {
        Name: "sid", Logout: "LOGOUT", Path: "/", ..
    });
    http::finish(expired_reply, http::NO_TYPE, "");
    assert(find(expired_response_buffer, "; Path=/; Max-Age=0\r\n") >= 0);
    assert(find(expired_response_buffer, "; Expires=") < 0);

    var prelogin = W2::SessionState { UserAgent: str(user_agent), .. };
    var prelogin_values = test_session_map();
    let prelogin_candidate = W2::SessionTokenCandidate(user_agent);
    assert(W2::SessionLogin(prelogin, prelogin_values, prelogin_candidate, 1000, options));
    assert(prelogin.Key == prelogin_candidate && prelogin.Changed);
    assert(X::AnyMapGetIntValue(prelogin.Values, "login_at") == 1000);
    assert(X::AnyMapGetIntValue(prelogin_values, "login_at") == 1000);

    var invalid_login_builder = X::AnyMapBegin();
    let invalid_login_key = X::AnyInt(1);
    let invalid_login_item = X::AnyString("unsupported key type");
    assert(X::AnyMapAppend(invalid_login_builder, invalid_login_key, invalid_login_item));
    var invalid_login_values = X::AnyMapFinish(invalid_login_builder);
    var invalid_login_state = W2::SessionState { UserAgent: str(user_agent), .. };
    let invalid_login_candidate = W2::SessionTokenCandidate(user_agent);
    assert(!W2::SessionLogin(invalid_login_state, invalid_login_values, invalid_login_candidate, 1001, options));
    assert(invalid_login_state.Key.len == 0 && !invalid_login_state.Changed);
    let invalid_login_count, invalid_login_map_ok = X::AnyMapLen(invalid_login_values);
    let _, invalid_login_field_found = X::AnyMapGetString(invalid_login_values, "login_at");
    assert(invalid_login_map_ok && invalid_login_count == 1 && !invalid_login_field_found);

    let existing_key = W2::SessionTokenCandidate(user_agent);
    let existing_values = test_session_map();
    var loaded = W2::SessionState { .. };
    let no_delete, loaded_ok = W2::SessionLoad(
        loaded, user_agent, ip_address, existing_key, existing_values, "", 1001, options,
    );
    assert(loaded_ok && no_delete.len == 0);
    assert(loaded.Key == existing_key && !loaded.Changed);
    assert(X::AnyMapGetStringValue(loaded.Values, "id") == "7");

    assert(!W2::SessionTouch(loaded, 1002, 30, options));
    assert(W2::SessionTouch(loaded, 1003, 29, options));
    assert(loaded.Changed && loaded.PersistTTLSeconds == options.ExpireSeconds);
    assert(X::AnyMapGetIntValue(loaded.Values, "renew_at") == 1003);

    let login_candidate = W2::SessionTokenCandidate(user_agent);
    let login_ok = W2::SessionLogin(loaded, existing_values, login_candidate, 1004, options);
    assert(login_ok && loaded.Key == existing_key && loaded.Changed);
    assert(X::AnyMapGetIntValue(loaded.Values, "login_at") == 1004);
    assert(X::AnyMapGetStringValue(loaded.Values, "id") == "7");

    let logout_candidate = W2::SessionTokenCandidate(user_agent);
    let deleted_on_logout, logout_ok = W2::SessionLogout(loaded, logout_candidate, 1005, options);
    assert(logout_ok && deleted_on_logout == existing_key);
    assert(loaded.Key == logout_candidate && loaded.Changed);
    let empty_count, empty_map_ok = X::AnyMapLen(loaded.Values);
    assert(empty_map_ok && empty_count == 1);
    assert(X::AnyMapGetIntValue(loaded.Values, "key_at") == 1005);

    var invalid_cookie = W2::SessionState { .. };
    let invalid_candidate = W2::SessionTokenCandidate(user_agent);
    let invalid_delete, invalid_ok = W2::SessionLoad(
        invalid_cookie, user_agent, ip_address, "other-user-cookie", existing_values, invalid_candidate, 1006, options,
    );
    assert(invalid_ok && invalid_delete.len == 0);
    assert(invalid_cookie.Key == invalid_candidate && invalid_cookie.Changed);

    var expired = W2::SessionState { .. };
    var expired_values = test_empty_session_map();
    let expired_candidate = W2::SessionTokenCandidate(user_agent);
    let expired_delete, expired_ok = W2::SessionLoad(
        expired, user_agent, ip_address, existing_key, expired_values, expired_candidate, 1007, options,
    );
    assert(expired_ok && expired_delete == existing_key);
    assert(expired.Key == expired_candidate && expired.Changed);

    var non_string_builder = X::AnyMapBegin();
    let numeric_key = X::AnyInt(1);
    let numeric_key_value = X::AnyString("unsupported");
    assert(X::AnyMapAppend(non_string_builder, numeric_key, numeric_key_value));
    var non_string_values = X::AnyMapFinish(non_string_builder);
    var non_string_state = W2::SessionState { .. };
    let non_string_key = W2::SessionTokenCandidate(user_agent);
    let replacement_key = W2::SessionTokenCandidate(user_agent);
    let non_string_delete, non_string_ok = W2::SessionLoad(
        non_string_state, user_agent, ip_address, non_string_key, non_string_values, replacement_key, 1008, options,
    );
    assert(non_string_ok && non_string_delete == non_string_key);
    assert(non_string_state.Key == replacement_key && non_string_state.Changed);

    var invalid_candidate_state = W2::SessionState { .. };
    let invalid_candidate, invalid_candidate_ok = W2::SessionLoad(
        invalid_candidate_state, user_agent, ip_address, "", existing_values, "wrong-prefix", 1009, options,
    );
    assert(!invalid_candidate_ok && invalid_candidate.len == 0);

    loaded.Changed = false;
    var unchanged_response = W2::ResponseCommon { .. };
    assert(!W2::SessionSave(loaded, 99, unchanged_response));
    print("Gotro Goose W2 session lifecycle tests: ok");
}
