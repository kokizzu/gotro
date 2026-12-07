import std;
import A from "../../A";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import http.socket;
import M from "../../M";
import os;
import S from "../../S";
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

    var session = Rd::RedisSession { .. };
    let connect_error = Rd::RedisConnect(session, "127.0.0.1", port, "test-pass", 2, "ns:", 1000);
    assert(connect_error.code == 0 && session.connected);

    assert(Rd::RedisSetStr(session, "value", "A\r\nB\x00C").code == 0);
    let value, get_error = Rd::RedisGetStr(session, "value");
    assert(get_error.code == 0 && value == "A\r\nB\x00C");

    assert(Rd::RedisSetStr(session, "quoted", "\"inside\"").code == 0);
    let quoted, quoted_error = Rd::RedisGetStr(session, "quoted");
    assert(quoted_error.code == 0 && quoted == "inside");
    assert(Rd::RedisSetStr(session, "quote_only", "\"\"\"").code == 0);
    let quote_only, quote_only_error = Rd::RedisGetStr(session, "quote_only");
    assert(quote_only_error.code == 0 && quote_only.len == 0);

    let incremented, increment_error = Rd::RedisInc(session, "count");
    assert(increment_error.code == 0 && incremented == 42);
    let decremented, decrement_error = Rd::RedisDec(session, "count");
    assert(decrement_error.code == 0 && decremented == -2);
    let expiry, expiry_error = Rd::RedisExpiry(session, "missing");
    assert(expiry_error.code == 0 && expiry == -2);

    assert(Rd::RedisLpush(session, "items", "one").code == 0);
    assert(Rd::RedisRpush(session, "items", "two").code == 0);
    let list, list_error = Rd::RedisLrange(session, "items", 0, -1);
    assert(list_error.code == 0 && A::StringListLen(list) == 2);
    assert(A::StringListAt(list, 0) == "one" && A::StringListAt(list, 1) == "two");
    let _, list_server_error = Rd::RedisLrange(session, "error", 0, -1);
    assert(list_server_error.call == "Redis server" && session.last_error == "ERR test list error");

    let missing, missing_error = Rd::RedisGetStr(session, "missing");
    assert(missing_error.code == 0 && missing.len == 0);
    assert(Rd::RedisFadeInt(session, "temporary", -7, 30).code == 0);
    assert(Rd::RedisSetInt(session, "integer", 123).code == 0);

    var map = dictionary<const u8[:], const u8[:]> {};
    map.insert("a", "one");
    assert(Rd::RedisSetMSS(session, "map", map).code == 0);
    var backing: u8[>..] = [];
    let decoded_map, map_error = Rd::RedisGetMSS(session, "map", backing);
    assert(map_error.code == 0);
    let map_value = decoded_map.get("a");
    assert(map_value && map_value == "one");

    var numeric_map = dictionary<const u8[:], i64> {};
    numeric_map.insert("count", 42);
    assert(Rd::RedisSetMap(session, "numeric_map", numeric_map).code == 0);
    let numeric_json, numeric_error = Rd::RedisGetStr(session, "numeric_map");
    assert(numeric_error.code == 0 && numeric_json == "{\"count\":42}");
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
    let flag_json, flag_error = Rd::RedisGetStr(session, "flag_map");
    assert(flag_error.code == 0 && flag_json == "{\"active\":true}");
    var bool_backing: u8[>..] = [];
    let decoded_bool_map, bool_map_error = Rd::RedisGetMSB(session, "flag_map", bool_backing);
    let decoded_active, decoded_active_ok = M::TryGet(decoded_bool_map, "active");
    assert(bool_map_error.code == 0 && decoded_active_ok && decoded_active);

    assert(Rd::RedisSetStr(session, "invalid_map", "{\"count\":true}").code == 0);
    var invalid_backing: u8[>..] = [];
    let _, invalid_map_error = Rd::RedisGetMSI(session, "invalid_map", invalid_backing);
    assert(invalid_map_error.code != 0);

    assert(Rd::RedisSetMSX(session, "dynamic_map", "{\"name\":\"Ada\",\"active\":true,\"nested\":{\"items\":[\"x\",9,null]}}").code == 0);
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

    assert(Rd::RedisFadeMSX(session, "dynamic_map", "{\"name\":\"Ada\",\"active\":true,\"nested\":{\"items\":[\"x\",9,null]}}", 30).code == 0);
    let dynamic_expiry, dynamic_expiry_error = Rd::RedisExpiry(session, "dynamic_map");
    assert(dynamic_expiry_error.code == 0 && dynamic_expiry == 30);

    let invalid_dynamic_set_error = Rd::RedisSetMSX(session, "dynamic_not_object", "[1,2]");
    assert(invalid_dynamic_set_error.code != 0);
    assert(Rd::RedisSetStr(session, "dynamic_not_object", "[1,2]").code == 0);
    var non_object_tree = S::JsonTree { .. };
    var non_object_backing: u8[>..] = [];
    let _, non_object_error = Rd::RedisGetMSXTree(session, "dynamic_not_object", non_object_tree, non_object_backing);
    assert(non_object_error.code != 0);

    assert(Rd::RedisSetStr(session, "dynamic_invalid", "{\"broken\":").code == 0);
    var invalid_tree = S::JsonTree { .. };
    var invalid_json_backing: u8[>..] = [];
    let _, invalid_json_error = Rd::RedisGetMSXTree(session, "dynamic_invalid", invalid_tree, invalid_json_backing);
    assert(invalid_json_error.code != 0);

    var empty_tree = S::JsonTree { .. };
    var empty_backing: u8[>..] = [];
    let empty_root, empty_error = Rd::RedisGetMSXTree(session, "missing_dynamic_map", empty_tree, empty_backing);
    assert(empty_error.code == 0 && S::JsonTreeKind(empty_root) == S::JSON_KIND_OBJECT);
    assert(S::JsonTreeCount(empty_root) == 0);

    assert(Rd::RedisDel(session, "value").code == 0);

    let _, dropped_error = Rd::RedisGetStr(session, "drop");
    assert(dropped_error.code != 0);
    assert(Rd::RedisSetStr(session, "recovered", "ok").code == 0);

    Rd::RedisClose(session);
    let _, closed_error = Rd::RedisGetStr(session, "closed");
    assert(closed_error.code != 0);
    print("Gotro Goose Redis session integration test: ok");
}
