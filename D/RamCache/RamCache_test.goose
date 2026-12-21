import std;
import json;
import os;
import A from "../../A";
import B from "../../B";
import F from "../../F";
import I from "../../I";
import L from "../../L";
import S from "../../S";
import Dummy from "../Dummy";
import RamCache from ".";
import X from "../../X";
import hash from "github.com/kaitk/goose-hash@v0.0.4";

fn main() {
    var cache = RamCache::Cache { .. };
    assert(!RamCache::DebugEnabled(cache));
    RamCache::SetDebug(cache, true);
    assert(RamCache::DebugEnabled(cache));
    assert(RamCache::Init(cache, 60, 1));
    assert(RamCache::DebugEnabled(cache));
    assert(RamCache::SetInt(cache, "debug-set", 7));
    assert(RamCache::GetInt(cache, "debug-set") == 7);
    assert(RamCache::GetValue(cache, "debug-miss").kind == Dummy::ValueKindMissing);
    assert(RamCache::SetValueTTL(cache, "debug-expired", Dummy::Int(8), 1));
    assert(RamCache::get_value_at(cache, "debug-expired", RamCache::now_seconds() + 2).kind == Dummy::ValueKindMissing);
    assert(RamCache::DeletePrefix(cache, "debug-") == 1);
    RamCache::ClearAll(cache);
    assert(RamCache::DebugEnabled(cache));
    RamCache::SetDebug(cache, false);
    assert(!RamCache::DebugEnabled(cache));
    assert(RamCache::Init(cache, 60, 1));
    assert(RamCache::store_with_ttl(cache, "boundary", Dummy::Int(59), 60, 59));
    let boundary_hit = RamCache::get_value_at(cache, "boundary", 61);
    assert(boundary_hit.kind == Dummy::ValueKindInt && boundary_hit.integer == 59);
    assert(RamCache::get_value_at(cache, "boundary", 119).kind == Dummy::ValueKindMissing);
    assert(RamCache::store_with_ttl(cache, "custom-boundary", Dummy::Int(88), 120, 59));
    let custom_boundary_hit = RamCache::get_value_at(cache, "custom-boundary", 61);
    assert(custom_boundary_hit.kind == Dummy::ValueKindInt && custom_boundary_hit.integer == 88);
    assert(RamCache::get_value_at(cache, "custom-boundary", 179).kind == Dummy::ValueKindMissing);
    assert(RamCache::store_with_ttl(cache, "short-boundary", Dummy::Int(24), 30, 59));
    let short_boundary_hit = RamCache::get_value_at(cache, "short-boundary", 88);
    assert(short_boundary_hit.kind == Dummy::ValueKindInt && short_boundary_hit.integer == 24);
    assert(RamCache::get_value_at(cache, "short-boundary", 89).kind == Dummy::ValueKindMissing);
    assert(RamCache::SetValueTTL(cache, "custom-ttl", Dummy::Int(31), 120));
    let custom_ttl = RamCache::GetValue(cache, "custom-ttl");
    assert(custom_ttl.kind == Dummy::ValueKindInt && custom_ttl.integer == 31);
    let dynamic, dynamic_ok = X::AnyFromJson("{\"name\":\"Ada\",\"score\":7}");
    assert(dynamic_ok && RamCache::SetAny(cache, "dynamic", dynamic));
    let cached_dynamic, cached_dynamic_ok = RamCache::GetAny(cache, "dynamic");
    let cached_dynamic_json, cached_dynamic_json_ok = X::AnyToJson(cached_dynamic);
    assert(cached_dynamic_ok && cached_dynamic_json_ok);
    assert(cached_dynamic_json == "{\"name\":\"Ada\",\"score\":7}");
    assert(RamCache::GetJson(cache, "dynamic") == "{\"name\":\"Ada\",\"score\":7}");
    assert(RamCache::GetStr(cache, "dynamic") == "{\"name\":\"Ada\",\"score\":7}");
    let dynamic_number = X::AnyInt(42);
    assert(RamCache::SetAny(cache, "dynamic-number", dynamic_number));
    assert(RamCache::GetInt(cache, "dynamic-number") == 42);
    assert(RamCache::GetStr(cache, "dynamic-number") == "42");
    assert(RamCache::GetJson(cache, "dynamic-number") == "42");
    let dynamic_string = X::AnyString("hello");
    assert(RamCache::SetAny(cache, "dynamic-string", dynamic_string));
    assert(RamCache::GetStr(cache, "dynamic-string") == "hello");
    assert(RamCache::GetJson(cache, "dynamic-string") == "\"hello\"");
    let dynamic_binary = X::AnyBinary("hello");
    assert(RamCache::SetAny(cache, "dynamic-binary", dynamic_binary));
    assert(RamCache::GetStr(cache, "dynamic-binary") == "hello");
    assert(RamCache::GetJson(cache, "dynamic-binary") == "\"aGVsbG8=\"");
    assert(RamCache::SetAnyTTL(cache, "dynamic-expired", dynamic, 1));
    let dynamic_expiry = RamCache::get_value_at(cache, "dynamic-expired", RamCache::now_seconds() + 1);
    assert(dynamic_expiry.kind == Dummy::ValueKindMissing);

    assert(RamCache::InitBytes(cache, 60, 0));
    assert(RamCache::store_with_ttl(cache, "expired", Dummy::Int(1), 1, 100));
    assert(RamCache::store_with_ttl(cache, "unrelated", Dummy::Int(2), 60, 102));
    assert(cache.live_entries == 2);
    let expired_after_insert = RamCache::get_value_at(cache, "expired", 102);
    assert(expired_after_insert.kind == Dummy::ValueKindMissing);
    assert(cache.live_entries == 1);
    let unrelated_after_read = RamCache::get_value_at(cache, "unrelated", 102);
    assert(unrelated_after_read.kind == Dummy::ValueKindInt && unrelated_after_read.integer == 2);

    let invalid_dynamic = X::Any { .. };
    assert(!RamCache::SetAny(cache, "invalid-dynamic", invalid_dynamic));
    assert(RamCache::GetValue(cache, "invalid-dynamic").kind == Dummy::ValueKindMissing);
    let invalid_dynamic_value = Dummy::AnyValue(invalid_dynamic);
    assert(!RamCache::Set(cache, "invalid-tagged-any", copy(invalid_dynamic_value)));
    assert(!RamCache::SetValueTTL(cache, "invalid-ttl-any", copy(invalid_dynamic_value), 60));

    RamCache::SetStr(cache, "name", "Ada");
    assert(RamCache::GetStr(cache, "name") == "Ada");

    RamCache::SetInt(cache, "counter", 40);
    assert(RamCache::GetInt(cache, "counter") == 40);

    RamCache::SetStr(cache, "numeric-text", " 12.75 ");
    assert(RamCache::GetInt(cache, "numeric-text") == 12);
    assert(RamCache::GetFloat(cache, "numeric-text") == 12.75);
    RamCache::SetStr(cache, "false-text", " N ");
    assert(!RamCache::GetBool(cache, "false-text"));
    RamCache::SetStr(cache, "truthy-text", "off");
    assert(RamCache::GetBool(cache, "truthy-text"));

    RamCache::Set(cache, "flag", Dummy::Bool(true));
    let flag = RamCache::Get(cache, "flag");
    assert(flag.kind == Dummy::ValueKindBool && flag.boolean);

    assert(RamCache::Set(cache, "set-string", "Grace"));
    assert(RamCache::SetValue(cache, "set-int", 43));
    assert(RamCache::SetValue(cache, "set-float", 4.5));
    assert(RamCache::SetValue(cache, "set-bool", true));
    assert(RamCache::SetValueTTL(cache, "set-ttl-string", "TTL", 120));
    assert(RamCache::SetValueTTL(cache, "set-ttl-int", 44, 120));
    assert(RamCache::SetValueTTL(cache, "set-ttl-float", 5.5, 120));
    assert(RamCache::SetValueTTL(cache, "set-ttl-bool", false, 120));
    assert(!RamCache::SetValueTTL(cache, "set-ttl-invalid", 45, 0));
    assert(RamCache::GetStr(cache, "set-string") == "Grace");
    assert(RamCache::GetInt(cache, "set-int") == 43);
    assert(RamCache::GetFloat(cache, "set-float") == 4.5);
    assert(RamCache::GetBool(cache, "set-bool"));
    assert(RamCache::GetStr(cache, "set-ttl-string") == "TTL");
    assert(RamCache::GetInt(cache, "set-ttl-int") == 44);
    assert(RamCache::GetFloat(cache, "set-ttl-float") == 5.5);
    assert(!RamCache::GetBool(cache, "set-ttl-bool"));
    assert(RamCache::GetValue(cache, "set-ttl-invalid").kind == Dummy::ValueKindMissing);

    assert(RamCache::SetJsonChecked(cache, "doc", "{\"ok\":true}"));
    assert(RamCache::GetStr(cache, "doc") == "{\"ok\":true}");
    assert(RamCache::GetJson(cache, "doc") == "{\"ok\":true}");
    assert(RamCache::GetBool(cache, "doc"));
    assert(!RamCache::SetJsonChecked(cache, "bad", "{\"ok\":}"));
    assert(RamCache::GetValue(cache, "bad").kind == Dummy::ValueKindMissing);
    RamCache::SetJson(cache, "doc-array", "[1,2]");
    assert(RamCache::GetJson(cache, "doc-array") == "[1,2]");
    let typed_any, typed_any_ok = RamCache::GetAny(cache, "name");
    assert(!typed_any_ok && typed_any.kind == X::AnyTag.Null);

    assert(RamCache::InitBytes(cache, 60, 0));
    for index in 0..128 {
        let key = str("key-", index);
        assert(RamCache::SetInt(cache, key, index));
    }
    for index in 0..128 {
        let key = str("key-", index);
        assert(RamCache::GetInt(cache, key) == index);
    }
    for index in 0..128 {
        if index % 2 == 0 { RamCache::Delete(cache, str("key-", index)); }
    }
    for index in 128..256 {
        let key = str("key-", index);
        assert(RamCache::SetInt(cache, key, index));
    }
    for index in 0..128 {
        let key = str("key-", index);
        if index % 2 == 0 { assert(RamCache::GetValue(cache, key).kind == Dummy::ValueKindMissing); }
        else { assert(RamCache::GetInt(cache, key) == index); }
    }
    for index in 128..256 {
        assert(RamCache::GetInt(cache, str("key-", index)) == index);
    }

    RamCache::Delete(cache, "name");
    assert(RamCache::GetValue(cache, "name").kind == Dummy::ValueKindMissing);

    assert(RamCache::InitBytes(cache, 60, 80));
    assert(RamCache::SetStr(cache, "first", "one"));
    assert(RamCache::SetStr(cache, "second", "two"));
    assert(RamCache::SetStr(cache, "third", "three"));
    assert(RamCache::GetValue(cache, "first").kind == Dummy::ValueKindMissing);
    assert(RamCache::GetStr(cache, "second") == "two");
    assert(RamCache::GetStr(cache, "third") == "three");
    for _ in 5000 { assert(RamCache::SetStr(cache, "rewrite", "bounded")); }
    assert(RamCache::GetStr(cache, "rewrite") == "bounded");
    assert(RamCache::InitBytes(cache, 60, 1024));
    assert(RamCache::SetInt(cache, "group:one", 1));
    assert(RamCache::SetInt(cache, "group:two", 2));
    assert(RamCache::SetInt(cache, "other:one", 3));
    assert(RamCache::GetInt(cache, "group:one") == 1);
    assert(RamCache::GetInt(cache, "group:two") == 2);
    assert(RamCache::GetInt(cache, "other:one") == 3);
    let removed_group_entries = RamCache::DeletePrefix(cache, "group:");
    assert(removed_group_entries == 2);
    assert(RamCache::GetValue(cache, "group:one").kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(cache, "group:two").kind == Dummy::ValueKindMissing);
    assert(RamCache::GetInt(cache, "other:one") == 3);
    assert(cache.order_indices.len <= cache.live_entries * 2 + 4096);
    assert(RamCache::DeletePrefix(cache, "") == 1);
    assert(RamCache::GetValue(cache, "other:one").kind == Dummy::ValueKindMissing);

    assert(RamCache::SetInt(cache, "group:one", 1));
    assert(RamCache::SetInt(cache, "group:two", 2));
    assert(RamCache::SetInt(cache, "other:one", 3));
    let deleted_where = RamCache::DeleteWhere(cache) { key => key == "group:one" || key == "other:one" };
    assert(deleted_where == 2);
    assert(RamCache::GetValue(cache, "group:one").kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(cache, "other:one").kind == Dummy::ValueKindMissing);
    assert(RamCache::GetInt(cache, "group:two") == 2);
    let deleted_remaining = RamCache::DeleteWhere(cache) { _ => true };
    assert(deleted_remaining == 1);
    assert(RamCache::GetValue(cache, "group:two").kind == Dummy::ValueKindMissing);
    RamCache::ClearAll(cache);
    assert(RamCache::GetValue(cache, "second").kind == Dummy::ValueKindMissing);

    assert(RamCache::Init(cache, 1, 1));
    assert(cache.max_bytes == 1048576);
    assert(RamCache::SetStr(cache, "expires", "soon"));
    sleep(1.1);
    assert(RamCache::GetValue(cache, "expires").kind == Dummy::ValueKindMissing);

    assert(RamCache::GetValue(cache, "counter").kind == Dummy::ValueKindMissing);

    assert(RamCache::Init(cache, 60, 1));
    var first_same_shard_key: u8[>..] = [];
    var last_same_shard_key:  u8[>..] = [];
    var target_shard:         i64     = -1;
    var matched_keys:         i64     = 0;
    for candidate in 10000000..10100000 {
        if matched_keys >= 35 { continue; }
        let key = str("capacity-shard-", candidate);
        let shard = (RamCache::key_hash(key) & 1023) as! i64;
        if target_shard < 0 { target_shard = shard; }
        if shard != target_shard { continue; }
        if matched_keys == 0 { first_same_shard_key = copy(key); }
        last_same_shard_key = copy(key);
        assert(RamCache::SetInt(cache, key, matched_keys));
        matched_keys += 1;
    }
    assert(matched_keys == 35);
    assert(RamCache::GetValue(cache, first_same_shard_key).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetInt(cache, last_same_shard_key) == 34);

    assert(RamCache::Init(cache, 60, 1));
    var overwritten_key: u8[>..] = [];
    for _ in 100 { overwritten_key.push('s'); }
    assert(RamCache::SetStr(cache, overwritten_key, "old"));
    assert(RamCache::SetStr(cache, overwritten_key, "new"));
    let overwrite_shard = (RamCache::key_hash(overwritten_key) & 1023) as! i64;
    var inserted_same_shard_keys: i64 = 0;
    for candidate in 10000000..10100000 {
        if inserted_same_shard_keys >= 15 { continue; }
        let key = str("capacity-shard-", candidate);
        let shard = (RamCache::key_hash(key) & 1023) as! i64;
        if shard != overwrite_shard { continue; }
        assert(RamCache::SetInt(cache, key, inserted_same_shard_keys));
        inserted_same_shard_keys += 1;
    }
    assert(inserted_same_shard_keys == 15);
    assert(RamCache::GetStr(cache, overwritten_key) == "new");

    assert(RamCache::Init(cache, 60, 1));
    var anchor_key: u8[>..] = [];
    for _ in 100 { anchor_key.push('a'); }
    let delete_shard = (RamCache::key_hash(anchor_key) & 1023) as! i64;
    var deleted_key: u8[>..] = [];
    for candidate in 10000000..10100000 {
        if deleted_key.len > 0 { continue; }
        let key = str("capacity-doomed-", candidate);
        var candidate_deleted_key = copy(key);
        for _ in 76 { candidate_deleted_key.push('d'); }
        let shard = (RamCache::key_hash(candidate_deleted_key) & 1023) as! i64;
        if shard == delete_shard { deleted_key = copy(candidate_deleted_key); }
    }
    assert(deleted_key.len == 100);
    assert(RamCache::SetStr(cache, anchor_key, "anchor"));
    assert(RamCache::SetStr(cache, deleted_key, "deleted"));
    RamCache::Delete(cache, deleted_key);
    var inserted_after_delete: i64 = 0;
    for candidate in 10000000..10100000 {
        if inserted_after_delete >= 15 { continue; }
        let key = str("capacity-shard-", candidate);
        let shard = (RamCache::key_hash(key) & 1023) as! i64;
        if shard != delete_shard { continue; }
        assert(RamCache::SetInt(cache, key, inserted_after_delete));
        inserted_after_delete += 1;
    }
    assert(inserted_after_delete == 15);
    assert(RamCache::GetValue(cache, anchor_key).kind == Dummy::ValueKindMissing);

    assert(RamCache::Init(cache, 60, 1));
    var wrapped_keys:      u8[>..] = [];
    var wrap_shard:        i64     = -1;
    var wrapped_key_count: i64     = 0;
    for candidate in 10000000..10200000 {
        if wrapped_key_count >= 20 { continue; }
        let key = str("capacity-shard-", candidate);
        let shard = (RamCache::key_hash(key) & 1023) as! i64;
        if wrap_shard < 0 { wrap_shard = shard; }
        if shard != wrap_shard { continue; }
        assert(RamCache::SetInt(cache, key, wrapped_key_count));
        wrapped_keys.append(key);
        wrapped_key_count += 1;
    }
    assert(wrapped_key_count == 20);
    assert(RamCache::GetValue(cache, wrapped_keys[0..23]).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(cache, wrapped_keys[23..46]).kind == Dummy::ValueKindMissing);
    for index in 2..20 {
        let value = RamCache::GetValue(cache, wrapped_keys[index * 23..(index + 1) * 23]);
        assert(value.kind == Dummy::ValueKindInt && value.integer == index);
    }

    assert(RamCache::Init(cache, 60, 2));
    var grown_keys:      u8[>..] = [];
    var grown_shard:     i64     = -1;
    var grown_key_count: i64     = 0;
    for candidate in 10000000..10200000 {
        if grown_key_count >= 39 { continue; }
        let key = str("capacity-shard-", candidate);
        let shard = (RamCache::key_hash(key) & 1023) as! i64;
        if grown_shard < 0 { grown_shard = shard; }
        if shard != grown_shard { continue; }
        assert(RamCache::SetInt(cache, key, grown_key_count));
        grown_keys.append(key);
        grown_key_count += 1;
    }
    assert(grown_key_count == 39);
    assert(RamCache::GetValue(cache, grown_keys[0..23]).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(cache, grown_keys[23..46]).kind == Dummy::ValueKindMissing);
    for index in 2..39 {
        let value = RamCache::GetValue(cache, grown_keys[index * 23..(index + 1) * 23]);
        assert(value.kind == Dummy::ValueKindInt && value.integer == index);
    }

    assert(RamCache::Init(cache, 60, 1));
    let anchor_key = "capacity-shard-anchor";
    assert(RamCache::SetStr(cache, anchor_key, "anchor"));
    let target_shard = (RamCache::key_hash(anchor_key) & 1023) as! i64;
    var oversized_key: u8[>..] = [];
    for candidate in 10000000..11000000 {
        if oversized_key.len > 0 { continue; }
        let prefix = str("capacity-oversize-", candidate);
        var candidate_key = copy(prefix);
        for _ in (994 - candidate_key.len) { candidate_key.push('x'); }
        if (RamCache::key_hash(candidate_key) & 1023) as! i64 == target_shard {
            oversized_key = copy(candidate_key);
        }
    }
    assert(oversized_key.len == 994);
    assert(!RamCache::SetStr(cache, oversized_key, "too large"));
    assert(RamCache::GetValue(cache, anchor_key).kind == Dummy::ValueKindMissing);

    assert(RamCache::InitBytes(cache, 60, 200000));
    var max_key: u8[>..] = [];
    for _ in 65535 { max_key.push('k'); }
    assert(RamCache::store_with_ttl(cache, max_key, Dummy::Int(1), 60, 100));
    assert(cache.live_entries == 1);
    RamCache::ClearAll(cache);

    assert(RamCache::InitBytes(cache, 60, 200000));
    assert(RamCache::store_with_ttl(cache, "expired-before-invalid-write", Dummy::Int(7), 1, 100));
    var overlong_key: u8[>..] = [];
    for _ in 65536 { overlong_key.push('x'); }
    assert(!RamCache::store_with_ttl(cache, overlong_key, Dummy::Int(8), 60, 102));
    assert(cache.live_entries == 1);
    let preserved_before_expiry = RamCache::get_value_at(cache, "expired-before-invalid-write", 100);
    assert(preserved_before_expiry.kind == Dummy::ValueKindInt && preserved_before_expiry.integer == 7);

    print("Gotro Goose D ram cache tests: ok");
}
