import std;
import A from "../../A";
import binary;
import base64;
import B from "../../B";
import dictionary;
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import http.socket;
import I from "../../I";
import json;
import M from "../../M";
import os;
import Rd from "../Rd";
import S from "../../S";
import F from "../../F";
import X from "../../X";

fn redis_cluster_test_port(name: const u8[:]) -> i64 {
    var text: u8[>..] = [];
    assert(env(name, text));
    var port: i64 = 0;
    for byte in text {
        assert(byte >= '0' && byte <= '9');
        port = port * 10 + (byte - '0');
    }
    assert(port > 0 && port < 65536);
    return port;
}

fn main() {
    let seed_port = redis_cluster_test_port("GOTRO_REDIS_CLUSTER_SEED_PORT");

    var unsupported_database = Rd::RedisSession { .. };
    let unsupported_database_error = Rd::RedisClusterConnect(
        unsupported_database, "127.0.0.1", seed_port, "", 1, "", 1000,
    );
    assert(unsupported_database_error.call == "Redis Cluster database");
    assert(unsupported_database_error.code != 0 && !unsupported_database.connected);

    var session = Rd::RedisSession { .. };
    let connect_error = Rd::RedisClusterConnect(session, "127.0.0.1", seed_port, "", 0, "", 1000);
    assert(connect_error.code == 0 && session.connected);
    assert(session.topology_loaded && session.slot_ranges.len > 0);

    let discovered_target, discovered_target_error = Rd::RedisGetStr(session, "topology-target");
    assert(discovered_target_error.code == 0 && discovered_target == "target-from-topology");
    let discovered_target_cached, discovered_target_cached_error = Rd::RedisGetStr(session, "topology-target");
    assert(discovered_target_cached_error.code == 0 && discovered_target_cached == "target-from-topology");
    let discovered_array, discovered_array_error = Rd::RedisGetStr(session, "topology-array");
    assert(discovered_array_error.code == 0 && discovered_array == "array-from-topology");

    let moved_value, moved_error = Rd::RedisGetStr(session, "moved");
    assert(moved_error.code == 0 && moved_value == "moved-ok");
    let moved_cached, moved_cached_error = Rd::RedisGetStr(session, "moved");
    assert(moved_cached_error.code == 0 && moved_cached == "moved-ok");
    let moved_again, moved_again_error = Rd::RedisGetStr(session, "after-moved");
    assert(moved_again_error.code == 0 && moved_again == "moved-node");

    let ask_value, ask_error = Rd::RedisGetStr(session, "ask");
    assert(ask_error.code == 0 && ask_value == "ask-ok");
    let after_ask, after_ask_error = Rd::RedisGetStr(session, "after-ask");
    assert(after_ask_error.code == 0 && after_ask == "moved-node");

    let moved_list, moved_list_error = Rd::RedisLrange(session, "array-moved", 0, -1);
    assert(moved_list_error.code == 0 && A::StringListLen(moved_list) == 2);
    assert(A::StringListAt(moved_list, 0) == "one" && A::StringListAt(moved_list, 1) == "two");
    let moved_after_other_slot, moved_after_other_slot_error = Rd::RedisGetStr(session, "moved");
    assert(moved_after_other_slot_error.code == 0 && moved_after_other_slot == "moved-ok");
    let array_node_value, array_node_error = Rd::RedisGetStr(session, "after-array-moved");
    assert(array_node_error.code == 0 && array_node_value == "array-node");

    let asked_list, asked_list_error = Rd::RedisLrange(session, "array-ask", 0, -1);
    assert(asked_list_error.code == 0 && A::StringListLen(asked_list) == 2);
    assert(A::StringListAt(asked_list, 0) == "ask-one" && A::StringListAt(asked_list, 1) == "ask-two");
    let restored_array_node, restored_array_error = Rd::RedisGetStr(session, "after-array-ask");
    assert(restored_array_error.code == 0 && restored_array_node == "array-node");

    let _, loop_error = Rd::RedisGetStr(session, "redirect-loop");
    assert(loop_error.call == "Redis server" && starts_with(session.last_error, "MOVED "));

    Rd::RedisClose(session);

    var slots_session = Rd::RedisSession { .. };
    let slots_connect_error = Rd::RedisClusterConnect(
        slots_session, "127.0.0.1", seed_port, "", 0, "", 1000,
    );
    assert(slots_connect_error.code == 0 && slots_session.topology_loaded);
    let slots_target, slots_target_error = Rd::RedisGetStr(slots_session, "topology-target");
    assert(slots_target_error.code == 0 && slots_target == "target-from-topology");
    let slots_array, slots_array_error = Rd::RedisGetStr(slots_session, "topology-array");
    assert(slots_array_error.code == 0 && slots_array == "array-from-topology");
    Rd::RedisClose(slots_session);
    print("Gotro Goose Redis Cluster redirect integration test: ok");
}
