import std;
import A from "../../A";
import B from "../../B";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import http.socket;
import F from "../../F";
import I from "../../I";
import M from "../../M";
import os;
import S from "../../S";
import X from "../../X";
import Rd from "../Rd";

fn main() {
    var port_text: u8[>..] = [];
    assert(env("GOTRO_REDIS_TEST_PORT", port_text));
    var port: i64 = 0;
    for byte in port_text {
        assert(byte >= '0' && byte <= '9');
        port = port * 10 + (byte - '0');
    }
    assert(port > 0 && port < 65536);

    var combined_address: u8[>..] = [];
    combined_address.append("127.0.0.1:");
    combined_address.append(port_text);
    var session = Rd::RedisSession { .. };
    let connect_error = Rd::TryRedisSession(session, combined_address, "test-pass", 2, "ns:");
    assert(connect_error.code == 0 && session.connected);

    Rd::SetStr(session, "value", "A\r\nB\x00C");
    let value = Rd::GetStr(session, "value");
    assert(value == "A\r\nB\x00C");

    Rd::SetStr(session, "quoted", "\"inside\"");
    let quoted = Rd::GetStr(session, "quoted");
    assert(quoted == "inside");
    Rd::SetStr(session, "quote_only", "\"\"\"");
    let quote_only = Rd::GetStr(session, "quote_only");
    assert(quote_only.len == 0);

    let incremented = Rd::Inc(session, "count");
    assert(incremented == 42);
    let decremented = Rd::Dec(session, "count");
    assert(decremented == -2);
    let expiry = Rd::Expiry(session, "missing");
    assert(expiry == -2);

    Rd::Lpush(session, "items", "one");
    Rd::Rpush(session, "items", "two");
    let list = Rd::Lrange(session, "items", 0, -1);
    assert(A::StringListLen(list) == 2);
    assert(A::StringListAt(list, 0) == "one" && A::StringListAt(list, 1) == "two");
    Rd::SetStr(session, "wrong_type_list", "scalar");
    assert(Rd::LpushChecked(session, "wrong_type_list", "item").code != 0);
    let _, wrong_type_range_error = Rd::LrangeChecked(session, "wrong_type_list", 0, -1);
    assert(wrong_type_range_error.code != 0);
    assert(Rd::FadeStrChecked(session, "invalid_ttl", "value", 0).code != 0);
    let _, list_server_error = Rd::LrangeChecked(session, "error", 0, -1);
    assert(list_server_error.call == "Redis server" && session.last_error == "ERR test list error");

    let missing = Rd::GetStr(session, "missing");
    assert(missing.len == 0);
    Rd::FadeInt(session, "temporary", -7, 30);
    Rd::SetInt(session, "integer", 123);
    let integer = Rd::GetInt(session, "integer");
    assert(integer == 123);
    Rd::SetStr(session, "invalid_integer", "not-an-int");
    let invalid_integer = Rd::GetInt(session, "invalid_integer");
    assert(invalid_integer == 0);
    let missing_integer = Rd::GetInt(session, "missing_integer");
    assert(missing_integer == 0);

    var map = dictionary<const u8[:], const u8[:]> {};
    map.insert("a", "one");
    Rd::SetMSS(session, "map", map);
    var backing: u8[>..] = [];
    let decoded_map, map_error = Rd::RedisGetMSS(session, "map", backing);
    assert(map_error.code == 0);
    let map_value = decoded_map.get("a");
    assert(map_value && map_value == "one");

    var numeric_map = dictionary<const u8[:], i64> {};
    numeric_map.insert("count", 42);
    assert(Rd::RedisSetMap(session, "numeric_map", numeric_map).code == 0);
    let numeric_json = Rd::GetStr(session, "numeric_map");
    assert(numeric_json == "{\"count\":42}");
    var numeric_backing: u8[>..] = [];
    let decoded_numeric_map, numeric_map_error = Rd::RedisGetMSI(session, "numeric_map", numeric_backing);
    let decoded_count = decoded_numeric_map.get("count");
    assert(numeric_map_error.code == 0 && decoded_count);
    if decoded_count { assert(decoded_count == 42); }

    var float_map = dictionary<const u8[:], f64> {};
    float_map.insert("ratio", 1.25);
    assert(Rd::RedisSetMap(session, "float_map", float_map).code == 0);
    var float_backing: u8[>..] = [];
    let decoded_float_map, float_map_error = Rd::RedisGetMSF(session, "float_map", float_backing);
    let decoded_ratio = decoded_float_map.get("ratio");
    assert(float_map_error.code == 0 && decoded_ratio);
    if decoded_ratio { assert(decoded_ratio == 1.25); }

    var flag_map = dictionary<const u8[:], bool> {};
    flag_map.insert("active", true);
    assert(Rd::RedisFadeMap(session, "flag_map", flag_map, 30).code == 0);
    let flag_json = Rd::GetStr(session, "flag_map");
    assert(flag_json == "{\"active\":true}");
    var bool_backing: u8[>..] = [];
    let decoded_bool_map, bool_map_error = Rd::RedisGetMSB(session, "flag_map", bool_backing);
    let decoded_active, decoded_active_ok = M::TryGet(decoded_bool_map, "active");
    assert(bool_map_error.code == 0 && decoded_active_ok && decoded_active);

    Rd::SetStr(session, "invalid_map", "{\"count\":true}");
    var invalid_backing: u8[>..] = [];
    let _, invalid_map_error = Rd::RedisGetMSI(session, "invalid_map", invalid_backing);
    assert(invalid_map_error.code != 0);

    Rd::SetMSX(session, "dynamic_map", "{\"name\":\"Ada\",\"active\":true,\"nested\":{\"items\":[\"x\",9,null]}}");
    var dynamic_tree = S::JsonTree { .. };
    var dynamic_backing: u8[>..] = [];
    let dynamic_root, dynamic_error = Rd::RedisGetMSXTree(session, "dynamic_map", dynamic_tree, dynamic_backing);
    assert(dynamic_error.code == 0 && S::JsonTreeKind(dynamic_root) == S::JSON_KIND_OBJECT);
    let dynamic_name, dynamic_name_ok = S::JsonTreeAsString(S::JsonTreeMember(dynamic_root, "name"));
    let dynamic_active, dynamic_active_ok = S::JsonTreeAsBool(S::JsonTreeMember(dynamic_root, "active"));
    let dynamic_nested = S::JsonTreeMember(dynamic_root, "nested");
    let dynamic_items = S::JsonTreeMember(dynamic_nested, "items");
    let dynamic_second, dynamic_second_ok = S::JsonTreeAsInt(S::JsonTreeElement(dynamic_items, 1));
    assert(dynamic_name_ok && dynamic_name == "Ada");
    assert(dynamic_active_ok && dynamic_active);
    assert(S::JsonTreeKind(S::JsonTreeElement(dynamic_items, 2)) == S::JSON_KIND_NULL);
    assert(dynamic_second_ok && dynamic_second == 9);

    let dynamic_json = "{\"active\":true,\"count\":7,\"name\":\"Ada\",\"nested\":{\"count\":2,\"items\":[\"x\",9,null],\"score\":1.25}}";
    let dynamic_any, dynamic_any_ok = X::AnyMapFromJson(dynamic_json);
    assert(dynamic_any_ok);
    Rd::SetMSX(session, "dynamic_map", dynamic_any);
    let dynamic_any_read = Rd::GetMSX(session, "dynamic_map");
    let dynamic_any_json, dynamic_any_json_ok = X::AnyMapToJson(dynamic_any_read);
    assert(dynamic_any_json_ok && dynamic_any_json.len > 0);
    let any_active, any_active_ok = X::AnyMapGetString(dynamic_any_read, "active");
    let any_active_value, any_active_value_ok = X::AnyAsBool(any_active);
    let any_count, any_count_ok = X::AnyMapGetString(dynamic_any_read, "count");
    let any_count_value, any_count_value_ok = X::AnyAsFloat(any_count);
    let any_name, any_name_ok = X::AnyMapGetString(dynamic_any_read, "name");
    let any_name_value, any_name_value_ok = X::AnyAsString(any_name);
    assert(any_active_ok && any_active_value_ok && any_active_value);
    assert(any_count_ok && X::AnyKind(any_count) == X::AnyKindFloat);
    assert(any_count_value_ok && any_count_value == 7.0);
    assert(any_name_ok && any_name_value_ok && any_name_value == "Ada");
    let any_nested, any_nested_ok = X::AnyMapGetString(dynamic_any_read, "nested");
    let any_items, any_items_ok = X::AnyMapGetString(any_nested, "items");
    let any_third, any_third_ok = X::AnyArrayAt(any_items, 2);
    let any_second, any_second_ok = X::AnyArrayAt(any_items, 1);
    let any_second_value, any_second_value_ok = X::AnyAsFloat(any_second);
    let any_nested_count, any_nested_count_ok = X::AnyMapGetString(any_nested, "count");
    let any_nested_count_value, any_nested_count_value_ok = X::AnyAsFloat(any_nested_count);
    let any_score, any_score_ok = X::AnyMapGetString(any_nested, "score");
    let any_score_value, any_score_value_ok = X::AnyAsFloat(any_score);
    assert(any_nested_ok && any_items_ok && any_third_ok && X::AnyIsNull(any_third));
    assert(any_second_ok && X::AnyKind(any_second) == X::AnyKindFloat);
    assert(any_second_value_ok && any_second_value == 9.0);
    assert(any_nested_count_ok && X::AnyKind(any_nested_count) == X::AnyKindFloat);
    assert(any_nested_count_value_ok && any_nested_count_value == 2.0);
    assert(any_score_ok && any_score_value_ok && any_score_value == 1.25);
    var dynamic_any_float_backing: u8[>..] = [];
    let dynamic_any_float_map, dynamic_any_float_ok =
        M::GetMSF(dynamic_any_read, "nested", dynamic_any_float_backing);
    let dynamic_any_count = dynamic_any_float_map.get("count");
    assert(dynamic_any_float_ok && dynamic_any_count);
    if dynamic_any_count { assert(dynamic_any_count == 2.0); }

    Rd::FadeMSX(session, "dynamic_map", "{\"name\":\"Ada\",\"active\":true,\"nested\":{\"items\":[\"x\",9,null]}}", 30);
    let dynamic_expiry = Rd::Expiry(session, "dynamic_map");
    assert(dynamic_expiry == 30);
    Rd::FadeMSX(session, "dynamic_map", dynamic_any, 30);
    let dynamic_any_expiry = Rd::Expiry(session, "dynamic_map");
    assert(dynamic_any_expiry == 30);

    var invalid_any_array_builder = X::AnyArrayBegin();
    let invalid_any_array = X::AnyArrayFinish(invalid_any_array_builder);
    assert(Rd::SetMSXChecked(session, "dynamic_map", invalid_any_array).code != 0);
    assert(Rd::FadeMSXChecked(session, "dynamic_map", invalid_any_array, 30).code != 0);
    var invalid_any_key_builder = X::AnyMapBegin();
    let invalid_any_key_value = X::AnyBool(true);
    assert(X::AnyMapAppendInt(invalid_any_key_builder, 1, invalid_any_key_value));
    let invalid_any_key_map = X::AnyMapFinish(invalid_any_key_builder);
    assert(Rd::SetMSXChecked(session, "dynamic_map", invalid_any_key_map).code != 0);

    let invalid_dynamic_set_error = Rd::SetMSXChecked(session, "dynamic_not_object", "[1,2]");
    assert(invalid_dynamic_set_error.code != 0);
    Rd::SetStr(session, "dynamic_not_object", "[1,2]");
    var non_object_tree = S::JsonTree { .. };
    var non_object_backing: u8[>..] = [];
    let _, non_object_error = Rd::RedisGetMSXTree(session, "dynamic_not_object", non_object_tree, non_object_backing);
    assert(non_object_error.code != 0);
    let _, non_object_any_error = Rd::GetMSXChecked(session, "dynamic_not_object");
    assert(non_object_any_error.code != 0);

    Rd::SetStr(session, "dynamic_invalid", "{\"broken\":");
    var invalid_tree = S::JsonTree { .. };
    var invalid_json_backing: u8[>..] = [];
    let _, invalid_json_error = Rd::RedisGetMSXTree(session, "dynamic_invalid", invalid_tree, invalid_json_backing);
    assert(invalid_json_error.code != 0);
    let _, invalid_json_any_error = Rd::RedisGetAnyMap(session, "dynamic_invalid");
    assert(invalid_json_any_error.code != 0);

    var empty_tree = S::JsonTree { .. };
    var empty_backing: u8[>..] = [];
    let empty_root, empty_error = Rd::RedisGetMSXTree(session, "missing_dynamic_map", empty_tree, empty_backing);
    assert(empty_error.code == 0 && S::JsonTreeKind(empty_root) == S::JSON_KIND_OBJECT);
    assert(S::JsonTreeCount(empty_root) == 0);
    let empty_any, empty_any_error = Rd::RedisGetAnyMap(session, "missing_dynamic_map");
    let empty_any_count, empty_any_valid = X::AnyMapLen(empty_any);
    assert(empty_any_error.code == 0 && empty_any_valid && empty_any_count == 0);

    Rd::Del(session, "value");

    let _, dropped_error = Rd::GetStrChecked(session, "drop");
    assert(dropped_error.code != 0);
    assert(Rd::SetStrChecked(session, "recovered", "ok").code == 0);

    Rd::Close(session);
    let _, closed_error = Rd::GetStrChecked(session, "closed");
    assert(closed_error.code != 0);
    print("Gotro Goose Redis session integration test: ok");
}
