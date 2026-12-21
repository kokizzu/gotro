import std;
import os;
import A from "../../A";
import B from "../../B";
import F from "../../F";
import I from "../../I";
import L from "../../L";
import S from "../../S";
import Dummy from "../Dummy";
import X from "../../X";
import hash from "github.com/kaitk/goose-hash@v0.0.4";

namespace RamCache;

// BigCache stores an eight-byte generation marker with an 18-byte header; its byte queue
// adds a four-byte length header for each record.
const CacheEntryOverhead:         i64 = 30;
const CacheMaxKeyLength:          i64 = 65535;
const CacheShardCount:            i64 = 1024;
const CacheShardMask:             u64 = 1023;
const CacheQueueLeftMargin:       i64 = 1;
const CacheQueueMinimumEmptyBlob: i64 = 36; // BigCache queue's 32-byte blob plus its four-byte length.
const CacheQueueInitialShardSize: i64 = 1024; // 16 initial entries per shard, each configured as 64 bytes.
const CacheHashOffset:            u64 = 14695981039346656037;
const CacheHashPrime:             u64 = 1099511628211;

// Cache is a caller-owned, single-threaded counterpart to D.RamCache. Its
// key/marker budget uses per-shard FIFO eviction in Init and a global byte cap
// in InitBytes; values use D/Dummy's tagged types, including owned X::Any data.
root struct Cache {
    key_bytes:        u8[>..]   = [],
    key_offsets:      i64[>..]  = [],
    key_lengths:      i64[>..]  = [],
    value_bytes:      u8[>..]   = [],
    value_offsets:    i64[>..]  = [],
    value_lengths:    i64[>..]  = [],
    kinds:            u8[>..]   = [],
    key_hashes:       u64[>..]  = [],
    index_hashes:     u64[>..]  = [],
    index_slots:      i64[>..]  = [],
    index_tombstones: i64       = 0,
    free_indices:     i64[>..]  = [],
    free_count:       i64       = 0,
    integers:         i64[>..]  = [],
    floats:           f64[>..]  = [],
    booleans:         bool[>..] = [],
    expires_at:       i64[>..]  = [],
    write_order:      i64[>..]  = [],
    entry_costs:      i64[>..]  = [],
    order_indices:    i64[>..]  = [],
    order_values:     i64[>..]  = [],
    order_costs:      i64[>..]  = [],
    order_positions:  i64[>..]  = [],
    order_shards:     i64[>..]  = [],
    order_head:       i64       = 0,
    order_active:     i64       = 0,
    live_entries:     i64       = 0,
    ttl_seconds:      i64       = 0,
    max_bytes:        i64       = 0,
    shard_max_bytes:  i64       = 0,
    shard_used_bytes: i64[>..]  = [],
    // BigCache queue cursors and capacities, one independent ring per hash shard.
    shard_queue_heads:      i64[>..] = [],
    shard_queue_tails:      i64[>..] = [],
    shard_queue_rights:     i64[>..] = [],
    shard_queue_capacities: i64[>..] = [],
    used_bytes:             i64      = 0,
    next_write:             i64      = 1,
    live_key_bytes:         i64      = 0,
    live_value_bytes:       i64      = 0,
    debug_enabled:          bool     = false,
}

// SetDebug enables cache event logging for this caller-owned cache. Logs
// include event names and keys, never cached values.
fn SetDebug(cache: Cache&, enabled: bool) {
    cache.debug_enabled = enabled;
}

fn DebugEnabled(cache: const Cache&) -> bool {
    return cache.debug_enabled;
}

fn debug_cache_event(cache: Cache&, event: const u8[:], key: const u8[:]) {
    if cache.debug_enabled { L::Print(str("RamCache ", event, ": ", key)); }
}

fn now_seconds() -> i64 {
    return time_ns() / 1000000000;
}

fn ClearAll(cache: Cache&) {
    cache.key_bytes = [];
    cache.key_offsets = [];
    cache.key_lengths = [];
    cache.value_bytes = [];
    cache.value_offsets = [];
    cache.value_lengths = [];
    cache.kinds = [];
    cache.key_hashes = [];
    cache.index_hashes = [];
    cache.index_slots = [];
    cache.index_tombstones = 0;
    cache.free_indices = [];
    cache.free_count = 0;
    cache.integers = [];
    cache.floats = [];
    cache.booleans = [];
    cache.expires_at = [];
    cache.write_order = [];
    cache.entry_costs = [];
    cache.order_indices = [];
    cache.order_values = [];
    cache.order_costs = [];
    cache.order_positions = [];
    cache.order_shards = [];
    cache.order_head = 0;
    cache.order_active = 0;
    cache.live_entries = 0;
    cache.used_bytes = 0;
    cache.shard_max_bytes = 0;
    cache.shard_used_bytes = [];
    cache.shard_queue_heads = [];
    cache.shard_queue_tails = [];
    cache.shard_queue_rights = [];
    cache.shard_queue_capacities = [];
    cache.next_write = 1;
    cache.live_key_bytes = 0;
    cache.live_value_bytes = 0;
}

// Init mirrors NewRamCache's fixed life-window and memory-size configuration.
// size_mb == 0 disables the key-index limit. Goose callers own the Cache root.
fn InitBytes(cache: Cache&, ttl_seconds: i64, max_bytes: i64) -> bool {
    if ttl_seconds <= 0 || max_bytes < 0 { return false; }
    ClearAll(cache);
    cache.ttl_seconds = ttl_seconds;
    cache.max_bytes = max_bytes;
    return true;
}

fn Init(cache: Cache&, ttl_seconds: i64, size_mb: i64) -> bool {
    if size_mb < 0 || size_mb > 8796093022207 { return false; }
    let max_bytes = size_mb * 1048576;
    if !InitBytes(cache, ttl_seconds, max_bytes) { return false; }
    if size_mb > 0 {
        cache.shard_max_bytes = max_bytes / CacheShardCount;
        for _ in CacheShardCount {
            cache.shard_used_bytes.push(0);
            cache.shard_queue_heads.push(CacheQueueLeftMargin);
            cache.shard_queue_tails.push(CacheQueueLeftMargin);
            cache.shard_queue_rights.push(CacheQueueLeftMargin);
            cache.shard_queue_capacities.push(CacheQueueInitialShardSize);
        }
    }
    return true;
}

fn key_hash(key: const u8[:]) -> u64 {
    var hash = CacheHashOffset;
    for byte in key {
        hash ^= byte;
        hash *= CacheHashPrime;
    }
    return hash;
}

fn key_equals(cache: Cache&, index: i64, key: const u8[:]) -> bool {
    if cache.kinds[index] == Dummy::ValueKindMissing || cache.key_lengths[index] != key.len { return false; }
    let start = cache.key_offsets[index];
    for offset in key.len {
        if cache.key_bytes[start + offset] != key[offset] { return false; }
    }
    return true;
}

fn insert_index_raw(
    hashes:      u64[>..]&,
    slots:       i64[>..]&,
    hash:        u64,
    entry_index: i64,
) -> bool {
    var position = (hash & ((slots.len - 1) as! u64)) as! i64;
    var first_tombstone = -1;
    for _ in slots.len {
        let slot = slots[position];
        if slot == -1 && first_tombstone < 0 { first_tombstone = position; }
        if slot == 0 {
            let target = if first_tombstone >= 0 { first_tombstone } else { position };
            let consumed_tombstone = slots[target] == -1;
            hashes[target] = hash;
            slots[target] = entry_index + 1;
            return consumed_tombstone;
        }
        position = (position + 1) & (slots.len - 1);
    }
    if first_tombstone >= 0 {
        hashes[first_tombstone] = hash;
        slots[first_tombstone] = entry_index + 1;
        return true;
    }
    return false;
}

fn rehash_index(cache: Cache&, capacity: i64) {
    var hashes: u64[>..] = [];
    var slots:  i64[>..] = [];
    for _ in capacity { hashes.push(0); slots.push(0); }
    for index in cache.kinds.len {
        if cache.kinds[index] == Dummy::ValueKindMissing { continue; }
        insert_index_raw(hashes, slots, cache.key_hashes[index], index);
    }
    cache.index_hashes = copy(hashes);
    cache.index_slots = copy(slots);
    cache.index_tombstones = 0;
}

fn index_insert(cache: Cache&, hash: u64, entry_index: i64) {
    if cache.index_slots.len == 0 { rehash_index(cache, 16); }
    if (cache.live_entries + cache.index_tombstones + 1) * 4 >= cache.index_slots.len * 3 {
        rehash_index(cache, cache.index_slots.len * 2);
    }
    let consumed_tombstone = insert_index_raw(cache.index_hashes, cache.index_slots, hash, entry_index);
    if consumed_tombstone { cache.index_tombstones -= 1; }
}

fn index_remove(cache: Cache&, entry_index: i64) {
    if cache.index_slots.len == 0 { return; }
    let hash = cache.key_hashes[entry_index];
    var position = (hash & ((cache.index_slots.len - 1) as! u64)) as! i64;
    for _ in cache.index_slots.len {
        let slot = cache.index_slots[position];
        if slot == 0 { return; }
        if slot == entry_index + 1 && cache.index_hashes[position] == hash {
            cache.index_slots[position] = -1;
            cache.index_tombstones += 1;
            return;
        }
        position = (position + 1) & (cache.index_slots.len - 1);
    }
}

fn find(cache: Cache&, key: const u8[:]) -> i64 {
    if cache.index_slots.len == 0 { return -1; }
    let hash = key_hash(key);
    var position = (hash & ((cache.index_slots.len - 1) as! u64)) as! i64;
    for _ in cache.index_slots.len {
        let slot = cache.index_slots[position];
        if slot == 0 { return -1; }
        if slot > 0 {
            let index = slot - 1;
            if cache.index_hashes[position] == hash && key_equals(cache, index, key) { return index; }
        }
        position = (position + 1) & (cache.index_slots.len - 1);
    }
    return -1;
}

fn compact(cache: Cache&) {
    var keys:       u8[>..] = [];
    var values:     u8[>..] = [];
    var key_live:   i64     = 0;
    var value_live: i64     = 0;
    for index in cache.kinds.len {
        if cache.kinds[index] == Dummy::ValueKindMissing { continue; }
        let key_start = cache.key_offsets[index];
        let key_len = cache.key_lengths[index];
        cache.key_offsets[index] = keys.len;
        keys.append(cache.key_bytes[key_start..key_start + key_len]);
        key_live += key_len;
        let value_start = cache.value_offsets[index];
        let value_len = cache.value_lengths[index];
        cache.value_offsets[index] = values.len;
        values.append(cache.value_bytes[value_start..value_start + value_len]);
        value_live += value_len;
    }
    cache.key_bytes = copy(keys);
    cache.value_bytes = copy(values);
    cache.live_key_bytes = key_live;
    cache.live_value_bytes = value_live;
}

fn maybe_compact(cache: Cache&) {
    if cache.key_bytes.len > cache.live_key_bytes * 2 + 4096
        || cache.value_bytes.len > cache.live_value_bytes * 2 + 4096 {
        compact(cache);
    }
}

fn clear_slot(cache: Cache&, index: i64) {
    if cache.kinds[index] == Dummy::ValueKindMissing { return; }
    index_remove(cache, index);
    cache.used_bytes -= cache.entry_costs[index];
    cache.live_key_bytes -= cache.key_lengths[index];
    cache.live_value_bytes -= cache.value_lengths[index];
    cache.key_lengths[index] = 0;
    cache.value_lengths[index] = 0;
    cache.kinds[index] = Dummy::ValueKindMissing;
    cache.integers[index] = 0;
    cache.floats[index] = 0.0;
    cache.booleans[index] = false;
    cache.expires_at[index] = 0;
    cache.write_order[index] = 0;
    cache.entry_costs[index] = 0;
    cache.live_entries -= 1;
    if cache.free_count == cache.free_indices.len { cache.free_indices.push(index); }
    else { cache.free_indices[cache.free_count] = index; }
    cache.free_count += 1;
    maybe_compact(cache);
}

fn compact_order_queue(cache: Cache&) {
    var indices:   i64[>..] = [];
    var orders:    i64[>..] = [];
    var costs:     i64[>..] = [];
    var positions: i64[>..] = [];
    var shards:    i64[>..] = [];
    for position in cache.order_head..cache.order_indices.len {
        let index = cache.order_indices[position];
        let order = cache.order_values[position];
        if cache.shard_max_bytes > 0 {
            if cache.order_costs[position] <= 0 { continue; }
        } else if cache.kinds[index] == Dummy::ValueKindMissing || cache.write_order[index] != order {
            continue;
        }
        indices.push(index);
        orders.push(order);
        costs.push(cache.order_costs[position]);
        positions.push(cache.order_positions[position]);
        shards.push(cache.order_shards[position]);
    }
    cache.order_indices = copy(indices);
    cache.order_values = copy(orders);
    cache.order_costs = copy(costs);
    cache.order_positions = copy(positions);
    cache.order_shards = copy(shards);
    cache.order_head = 0;
}

fn maybe_compact_order_queue(cache: Cache&) {
    let active = if cache.shard_max_bytes > 0 { cache.order_active } else { cache.live_entries };
    if cache.order_head > 1024 || cache.order_indices.len > active * 2 + 4096 {
        compact_order_queue(cache);
    }
}

fn oldest_entry(cache: Cache&) -> i64 {
    while cache.order_head < cache.order_indices.len {
        let index = cache.order_indices[cache.order_head];
        let order = cache.order_values[cache.order_head];
        if cache.kinds[index] != Dummy::ValueKindMissing && cache.write_order[index] == order { return index; }
        cache.order_head += 1;
    }
    maybe_compact_order_queue(cache);
    return -1;
}

fn oldest_order_in_shard(cache: Cache&, shard: i64) -> i64 {
    let head = cache.shard_queue_heads[shard];
    for position in cache.order_head..cache.order_indices.len {
        if cache.order_costs[position] > 0
            && cache.order_shards[position] == shard
            && cache.order_positions[position] == head { return position; }
    }
    maybe_compact_order_queue(cache);
    for position in 0..cache.order_indices.len {
        if cache.order_costs[position] > 0
            && cache.order_shards[position] == shard
            && cache.order_positions[position] == head { return position; }
    }
    return -1;
}

fn shard_queue_can_append(cache: Cache&, shard: i64, cost: i64) -> bool {
    let head = cache.shard_queue_heads[shard];
    let tail = cache.shard_queue_tails[shard];
    let capacity = cache.shard_queue_capacities[shard];
    if tail >= head { return capacity - tail >= cost; }
    return head - tail - CacheQueueMinimumEmptyBlob >= cost;
}

fn grow_shard_queue(cache: Cache&, shard: i64, minimum: i64) {
    var capacity = cache.shard_queue_capacities[shard];
    if capacity < minimum { capacity += minimum; }
    capacity *= 2;
    if capacity > cache.shard_max_bytes { capacity = cache.shard_max_bytes; }
    cache.shard_queue_capacities[shard] = capacity;

    let head = cache.shard_queue_heads[shard];
    let tail = cache.shard_queue_tails[shard];
    if tail < head {
        // BigCache inserts a zero-filled queue record across this gap when it grows a wrapped ring.
        let right = cache.shard_queue_rights[shard];
        let empty_blob_cost = head - tail;
        cache.order_indices.push(-1);
        cache.order_values.push(0);
        cache.order_costs.push(empty_blob_cost);
        cache.order_positions.push(tail);
        cache.order_shards.push(shard);
        cache.shard_used_bytes[shard] += empty_blob_cost;
        cache.order_active += 1;
        cache.shard_queue_heads[shard] = CacheQueueLeftMargin;
        cache.shard_queue_tails[shard] = right;
    }
}

fn evict_oldest_shard_order(cache: Cache&, shard: i64) -> bool {
    let position = oldest_order_in_shard(cache, shard);
    if position < 0 { return false; }
    let index = cache.order_indices[position];
    let order = cache.order_values[position];
    let record_cost = cache.order_costs[position];

    var head = cache.shard_queue_heads[shard] + record_cost;
    var tail = cache.shard_queue_tails[shard];
    let right = cache.shard_queue_rights[shard];
    if head == right {
        head = CacheQueueLeftMargin;
        if tail == right { tail = CacheQueueLeftMargin; }
        cache.shard_queue_rights[shard] = tail;
    }
    cache.shard_queue_heads[shard] = head;
    cache.shard_queue_tails[shard] = tail;

    cache.order_costs[position] = 0;
    cache.order_active -= 1;
    cache.shard_used_bytes[shard] -= record_cost;
    while cache.order_head < cache.order_costs.len && cache.order_costs[cache.order_head] <= 0 {
        cache.order_head += 1;
    }
    if index >= 0 && cache.kinds[index] != Dummy::ValueKindMissing && cache.write_order[index] == order {
        clear_slot(cache, index);
    }
    return true;
}

fn make_room(cache: Cache&, cost: i64, hash: u64) -> bool {
    if cache.shard_max_bytes > 0 {
        let shard = (hash & CacheShardMask) as! i64;
        while true {
            if shard_queue_can_append(cache, shard, cost) { return true; }
            let head = cache.shard_queue_heads[shard];
            let tail = cache.shard_queue_tails[shard];
            if tail >= head && head - CacheQueueLeftMargin - CacheQueueMinimumEmptyBlob >= cost {
                cache.shard_queue_tails[shard] = CacheQueueLeftMargin;
                return true;
            }

            let capacity = cache.shard_queue_capacities[shard];
            if capacity + cost < cache.shard_max_bytes {
                grow_shard_queue(cache, shard, cost);
                continue;
            }
            if !evict_oldest_shard_order(cache, shard) { return false; }
        }
    }
    if cache.max_bytes == 0 { return true; }
    if cost > cache.max_bytes { return false; }
    while cache.used_bytes > cache.max_bytes - cost {
        let oldest = oldest_entry(cache);
        if oldest < 0 { return false; }
        clear_slot(cache, oldest);
    }
    return true;
}

fn next_order(cache: Cache&) -> i64 {
    let order = cache.next_write;
    cache.next_write += 1;
    return order;
}

fn store_with_ttl(
    cache: Cache&, key: const u8[:], value: const Dummy::Value, ttl_seconds: i64, now: i64,
) -> bool {
    if ttl_seconds <= 0 || value.kind == Dummy::ValueKindMissing { return false; }
    if value.kind == Dummy::ValueKindAny {
        let _, valid = X::AnyFromMsgp(value.text);
        if !valid { return false; }
    }
    if now > 9223372036854775807 - ttl_seconds || key.len > CacheMaxKeyLength { return false; }
    let hash = key_hash(key);
    let cost = key.len + CacheEntryOverhead;
    var index = find(cache, key);
    if cache.shard_max_bytes > 0 {
        if !make_room(cache, cost, hash) { return false; }
        index = find(cache, key);
    } else if index < 0 {
        if !make_room(cache, cost, hash) { return false; }
    }
    let is_new = index < 0;
    if is_new {
        if cache.free_count > 0 {
            cache.free_count -= 1;
            index = cache.free_indices[cache.free_count];
            cache.key_offsets[index] = cache.key_bytes.len;
            cache.key_lengths[index] = key.len;
            cache.value_offsets[index] = cache.value_bytes.len;
            cache.value_lengths[index] = 0;
        } else {
            index = cache.kinds.len;
            cache.key_offsets.push(cache.key_bytes.len);
            cache.key_lengths.push(key.len);
            cache.value_offsets.push(cache.value_bytes.len);
            cache.value_lengths.push(0);
            cache.kinds.push(Dummy::ValueKindMissing);
            cache.key_hashes.push(0);
            cache.integers.push(0);
            cache.floats.push(0.0);
            cache.booleans.push(false);
            cache.expires_at.push(0);
            cache.write_order.push(0);
            cache.entry_costs.push(0);
        }
        cache.key_bytes.append(key);
        cache.live_key_bytes += key.len;
        cache.key_hashes[index] = hash;
        cache.entry_costs[index] = cost;
        cache.used_bytes += cost;
    } else {
        cache.live_value_bytes -= cache.value_lengths[index];
    }
    cache.value_offsets[index] = cache.value_bytes.len;
    cache.value_lengths[index] = value.text.len;
    cache.value_bytes.append(value.text);
    cache.live_value_bytes += value.text.len;
    cache.integers[index] = value.integer;
    cache.floats[index] = value.float;
    cache.booleans[index] = value.boolean;
    cache.expires_at[index] = now + ttl_seconds;
    if is_new {
        index_insert(cache, hash, index);
        cache.live_entries += 1;
    }
    cache.kinds[index] = value.kind;
    cache.write_order[index] = next_order(cache);
    cache.order_indices.push(index);
    cache.order_values.push(cache.write_order[index]);
    if cache.shard_max_bytes > 0 {
        let shard = (hash & CacheShardMask) as! i64;
        let position = cache.shard_queue_tails[shard];
        cache.order_costs.push(cost);
        cache.order_positions.push(position);
        cache.order_shards.push(shard);
        cache.shard_queue_tails[shard] += cost;
        if cache.shard_queue_tails[shard] > cache.shard_queue_heads[shard] {
            cache.shard_queue_rights[shard] = cache.shard_queue_tails[shard];
        }
        cache.shard_used_bytes[shard] += cost;
        cache.order_active += 1;
    } else {
        cache.order_costs.push(0);
        cache.order_positions.push(0);
        cache.order_shards.push(-1);
    }
    maybe_compact_order_queue(cache);
    maybe_compact(cache);
    return true;
}

fn SetValue(cache: Cache&, key: const u8[:], value: Dummy::Value) -> bool {
    let stored = store_with_ttl(cache, key, copy(value), cache.ttl_seconds, now_seconds());
    if stored { debug_cache_event(cache, "set", key); }
    return stored;
}

fn SetValue(cache: Cache&, key: const u8[:], value: const u8[:]) -> bool {
    return SetValue(cache, key, Dummy::String(value));
}

fn SetValue(cache: Cache&, key: const u8[:], value: i64) -> bool {
    return SetValue(cache, key, Dummy::Int(value));
}

fn SetValue(cache: Cache&, key: const u8[:], value: f64) -> bool {
    return SetValue(cache, key, Dummy::Float(value));
}

fn SetValue(cache: Cache&, key: const u8[:], value: bool) -> bool {
    return SetValue(cache, key, Dummy::Bool(value));
}

// SetValueTTL stores a supported typed value until its entry-specific expiry.
fn SetValueTTL(cache: Cache&, key: const u8[:], value: Dummy::Value, ttl_seconds: i64) -> bool {
    let stored = store_with_ttl(cache, key, copy(value), ttl_seconds, now_seconds());
    if stored { debug_cache_event(cache, "set-ttl", key); }
    return stored;
}

fn SetValueTTL(cache: Cache&, key: const u8[:], value: const u8[:], ttl_seconds: i64) -> bool {
    return SetValueTTL(cache, key, Dummy::String(value), ttl_seconds);
}

fn SetValueTTL(cache: Cache&, key: const u8[:], value: i64, ttl_seconds: i64) -> bool {
    return SetValueTTL(cache, key, Dummy::Int(value), ttl_seconds);
}

fn SetValueTTL(cache: Cache&, key: const u8[:], value: f64, ttl_seconds: i64) -> bool {
    return SetValueTTL(cache, key, Dummy::Float(value), ttl_seconds);
}

fn SetValueTTL(cache: Cache&, key: const u8[:], value: bool, ttl_seconds: i64) -> bool {
    return SetValueTTL(cache, key, Dummy::Bool(value), ttl_seconds);
}

fn SetAny(cache: Cache&, key: const u8[:], value: X::Any&) -> bool {
    if !X::AnyIsValid(value) { return false; }
    return SetValue(cache, key, Dummy::AnyValue(value));
}

fn SetAnyTTL(cache: Cache&, key: const u8[:], value: X::Any&, ttl_seconds: i64) -> bool {
    if !X::AnyIsValid(value) { return false; }
    return SetValueTTL(cache, key, Dummy::AnyValue(value), ttl_seconds);
}

fn Set(cache: Cache&, key: const u8[:], value: Dummy::Value) -> bool {
    return SetValue(cache, key, copy(value));
}

fn Set(cache: Cache&, key: const u8[:], value: const u8[:]) -> bool {
    return SetValue(cache, key, value);
}

fn Set(cache: Cache&, key: const u8[:], value: i64) -> bool {
    return SetValue(cache, key, value);
}

fn Set(cache: Cache&, key: const u8[:], value: f64) -> bool {
    return SetValue(cache, key, value);
}

fn Set(cache: Cache&, key: const u8[:], value: bool) -> bool {
    return SetValue(cache, key, value);
}

fn SetStr(cache: Cache&, key: const u8[:], value: const u8[:]) -> bool {
    return SetValue(cache, key, Dummy::String(value));
}

fn SetInt(cache: Cache&, key: const u8[:], value: i64) -> bool {
    return SetValue(cache, key, Dummy::Int(value));
}

fn SetFloat(cache: Cache&, key: const u8[:], value: f64) -> bool {
    return SetValue(cache, key, Dummy::Float(value));
}

fn SetBool(cache: Cache&, key: const u8[:], value: bool) -> bool {
    return SetValue(cache, key, Dummy::Bool(value));
}

fn SetJsonChecked(cache: Cache&, key: const u8[:], value: const u8[:]) -> bool {
    let parsed, valid = Dummy::Json(value);
    if !valid { return false; }
    return SetValue(cache, key, copy(parsed));
}

fn SetJson(cache: Cache&, key: const u8[:], value: const u8[:]) {
    SetJsonChecked(cache, key, value);
}

fn get_value_at(cache: Cache&, key: const u8[:], now: i64) -> Dummy::Value {
    let index = find(cache, key);
    if index < 0 {
        debug_cache_event(cache, "miss", key);
        return Dummy::Value { .. };
    }
    if cache.expires_at[index] <= now {
        clear_slot(cache, index);
        debug_cache_event(cache, "expired", key);
        return Dummy::Value { .. };
    }
    debug_cache_event(cache, "get", key);
    var text: u8[>..] = [];
    let start = cache.value_offsets[index];
    let length = cache.value_lengths[index];
    text.append(cache.value_bytes[start..start + length]);
    return Dummy::Value {
        kind:    cache.kinds[index], integer: cache.integers[index], float: cache.floats[index],
        boolean: cache.booleans[index], text: text,
    };
}

fn GetValue(cache: Cache&, key: const u8[:]) -> Dummy::Value {
    return get_value_at(cache, key, now_seconds());
}

fn Get(cache: Cache&, key: const u8[:]) -> Dummy::Value {
    return GetValue(cache, key);
}

fn GetAny(cache: Cache&, key: const u8[:]) -> X::Any, bool {
    let value = GetValue(cache, key);
    if value.kind != Dummy::ValueKindAny { return X::AnyNull(), false; }
    return X::AnyFromMsgp(value.text);
}

fn GetStr(cache: Cache&, key: const u8[:]) -> u8[>..] {
    let value = GetValue(cache, key);
    if value.kind == Dummy::ValueKindString || value.kind == Dummy::ValueKindJson { return str(value.text); }
    if value.kind == Dummy::ValueKindInt { return str(value.integer); }
    if value.kind == Dummy::ValueKindFloat { return str(value.float); }
    if value.kind == Dummy::ValueKindBool { return str(value.boolean); }
    if value.kind == Dummy::ValueKindAny {
        let dynamic, valid = X::AnyFromMsgp(value.text);
        if valid { return X::ToS(dynamic); }
    }
    return [];
}

fn GetInt(cache: Cache&, key: const u8[:]) -> i64 {
    let value = GetValue(cache, key);
    if value.kind == Dummy::ValueKindInt { return value.integer; }
    if value.kind == Dummy::ValueKindFloat { return value.float as! i64; }
    if value.kind == Dummy::ValueKindBool { if value.boolean { return 1; } return 0; }
    if value.kind == Dummy::ValueKindString || value.kind == Dummy::ValueKindJson {
        let integer, valid = parse_int(trim(value.text), 10);
        if valid { return integer; }
        let decimal, decimal_valid = parse_flt(trim(value.text));
        if decimal_valid { return decimal as! i64; }
    }
    if value.kind == Dummy::ValueKindAny {
        let dynamic, valid = X::AnyFromMsgp(value.text);
        if valid { return X::ToI(dynamic); }
    }
    return 0;
}

fn GetFloat(cache: Cache&, key: const u8[:]) -> f64 {
    let value = GetValue(cache, key);
    if value.kind == Dummy::ValueKindFloat { return value.float; }
    if value.kind == Dummy::ValueKindInt { return value.integer; }
    if value.kind == Dummy::ValueKindBool { if value.boolean { return 1.0; } return 0.0; }
    if value.kind == Dummy::ValueKindString || value.kind == Dummy::ValueKindJson {
        let decimal, valid = parse_flt(trim(value.text));
        if valid { return decimal; }
    }
    if value.kind == Dummy::ValueKindAny {
        let dynamic, valid = X::AnyFromMsgp(value.text);
        if valid { return X::ToF(dynamic); }
    }
    return 0.0;
}

fn GetBool(cache: Cache&, key: const u8[:]) -> bool {
    let value = GetValue(cache, key);
    if value.kind == Dummy::ValueKindBool { return value.boolean; }
    if value.kind == Dummy::ValueKindInt { return value.integer != 0; }
    if value.kind == Dummy::ValueKindFloat { return value.float != 0.0; }
    if value.kind == Dummy::ValueKindString || value.kind == Dummy::ValueKindJson {
        let text = trim(value.text);
        if text.len == 0 || text == "0" { return false; }
        var normalized: u8[>..] = [];
        for byte in text {
            if byte >= 'A' && byte <= 'Z' { normalized.push(byte + ('a' - 'A')); }
            else { normalized.push(byte); }
        }
        return !(normalized == "false" || normalized == "f" || normalized == "no" || normalized == "n");
    }
    if value.kind == Dummy::ValueKindAny {
        let dynamic, valid = X::AnyFromMsgp(value.text);
        if valid { return X::ToBool(dynamic); }
    }
    return false;
}

fn GetJson(cache: Cache&, key: const u8[:]) -> u8[>..] {
    let value = GetValue(cache, key);
    if value.kind == Dummy::ValueKindJson { return str(value.text); }
    if value.kind == Dummy::ValueKindAny {
        let dynamic, valid = X::AnyFromMsgp(value.text);
        if valid {
            let text, json_ok = X::AnyToJson(dynamic);
            if json_ok { return text; }
        }
    }
    return [];
}

fn Delete(cache: Cache&, key: const u8[:]) {
    let index = find(cache, key);
    if index >= 0 {
        clear_slot(cache, index);
        debug_cache_event(cache, "delete", key);
    }
}

// DeletePrefix removes every active entry whose stored key begins with prefix.
// This is intended for infrequent grouped invalidation, not the lookup path.
fn DeletePrefix(cache: Cache&, prefix: const u8[:]) -> i64 {
    var deleted = 0;
    for index in cache.kinds.len {
        if cache.kinds[index] == Dummy::ValueKindMissing { continue; }
        let start = cache.key_offsets[index];
        let length = cache.key_lengths[index];
        if length < prefix.len { continue; }
        if cache.key_bytes[start..start + prefix.len] == prefix {
            clear_slot(cache, index);
            deleted += 1;
        }
    }
    if deleted > 0 { debug_cache_event(cache, "delete-prefix", prefix); }
    return deleted;
}

// DeleteWhere removes every active entry whose borrowed key matches the
// callback. The callback must not mutate the cache. It is intended for
// infrequent grouped invalidation, not lookups.
fn DeleteWhere<ShouldDelete: fn(const u8[:]) -> bool>(cache: Cache&) -> i64 {
    var deleted = 0;
    for index in cache.kinds.len {
        if cache.kinds[index] == Dummy::ValueKindMissing { continue; }
        let start = cache.key_offsets[index];
        let end = start + cache.key_lengths[index];
        if ShouldDelete(cache.key_bytes[start..end]) {
            clear_slot(cache, index);
            deleted += 1;
        }
    }
    if deleted > 0 { debug_cache_event(cache, "delete-where", ""); }
    return deleted;
}
