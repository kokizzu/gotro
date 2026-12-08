import std;
import json;
import os;
import Dummy from "../Dummy";
import RamCache from ".";

fn main() {
    var cache = RamCache::Cache { .. };
    assert(RamCache::Init(cache, 60, 1));
    assert(RamCache::store_with_ttl(cache, "boundary", Dummy::Int(59), 60, 59));
    let boundary_hit = RamCache::get_value_at(cache, "boundary", 61);
    assert(boundary_hit.kind == Dummy::ValueKindInt && boundary_hit.integer == 59);
    assert(RamCache::get_value_at(cache, "boundary", 119).kind == Dummy::ValueKindMissing);
    assert(RamCache::store_with_ttl(cache, "custom-boundary", Dummy::Int(88), 120, 59));
    let custom_boundary_hit = RamCache::get_value_at(cache, "custom-boundary", 61);
    assert(custom_boundary_hit.kind == Dummy::ValueKindInt && custom_boundary_hit.integer == 88);
    assert(RamCache::get_value_at(cache, "custom-boundary", 179).kind == Dummy::ValueKindMissing);
    assert(RamCache::SetValueTTL(cache, "custom-ttl", Dummy::Int(31), 120));
    let custom_ttl = RamCache::GetValue(cache, "custom-ttl");
    assert(custom_ttl.kind == Dummy::ValueKindInt && custom_ttl.integer == 31);

    RamCache::SetStr(cache, "name", "Ada");
    assert(RamCache::GetStr(cache, "name") == "Ada");

    RamCache::SetInt(cache, "counter", 40);
    assert(RamCache::GetInt(cache, "counter") == 40);

    RamCache::Set(cache, "flag", Dummy::Bool(true));
    let flag = RamCache::Get(cache, "flag");
    assert(flag.kind == Dummy::ValueKindBool && flag.boolean);

    assert(RamCache::SetJsonChecked(cache, "doc", "{\"ok\":true}"));
    assert(RamCache::GetJson(cache, "doc") == "{\"ok\":true}");
    assert(!RamCache::SetJsonChecked(cache, "bad", "{\"ok\":}"));
    assert(RamCache::GetValue(cache, "bad").kind == Dummy::ValueKindMissing);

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
    RamCache::ClearAll(cache);
    assert(RamCache::GetValue(cache, "second").kind == Dummy::ValueKindMissing);

    assert(RamCache::Init(cache, 1, 1));
    assert(cache.max_bytes == 1048576);
    assert(RamCache::SetStr(cache, "expires", "soon"));
    sleep(1.1);
    assert(RamCache::GetValue(cache, "expires").kind == Dummy::ValueKindMissing);

    assert(RamCache::GetValue(cache, "counter").kind == Dummy::ValueKindMissing);
    print("Gotro Goose D ram cache tests: ok");
}
