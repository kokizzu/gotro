import std;
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import S from "../S";
import X from "../X";
import base64;
import dictionary;
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import json;

const AnyArrayPayloadEditBenchmarkItems:   i64   = 20000;
const AnyArrayPayloadEditBenchmarkSamples: i64   = 5;
const AnyArrayPayloadEditBenchmarkIndex:   i64   = AnyArrayPayloadEditBenchmarkItems / 2;
const AnyArrayPayloadEditBenchmarkText:    u8[:] = "0123456789abcdef0123456789abcdef";

fn benchmark_any_array_payload_edit_value(index: i64, messagepack: X::Any&) -> X::Any {
    if index % 4 == 0 { return X::AnyString(AnyArrayPayloadEditBenchmarkText); }
    if index % 4 == 1 { return X::AnyBinary(AnyArrayPayloadEditBenchmarkText); }
    if index % 4 == 2 { return copy(messagepack); }
    return X::AnyInt(index);
}

fn benchmark_any_array_payload_edit_build(values: X::AnyArray&, messagepack: X::Any&) -> bool {
    for index in AnyArrayPayloadEditBenchmarkItems {
        let item = benchmark_any_array_payload_edit_value(index, messagepack);
        if !X::AnyArrayPush(values, item) { return false; }
    }
    return true;
}

// These preserve the pre-span-copy rebuild paths as a benchmark baseline.
fn benchmark_any_array_payload_edit_legacy_set(
    values:      X::AnyArray&,
    index:       i64,
    replacement: X::Any&,
) -> bool {
    if index < 0 || index >= values.items.len { return false; }
    var updated = X::AnyArray { .. };
    for current in values.items.len {
        if current == index {
            if !X::AnyArrayPush(updated, replacement) { return false; }
        } else {
            let item, valid = X::AnyArrayAt(values, current);
            if !valid || !X::AnyArrayPush(updated, item) { return false; }
        }
    }
    values.items = copy(updated.items);
    values.payloads = copy(updated.payloads);
    values.is_null = updated.is_null;
    return true;
}

fn benchmark_any_array_payload_edit_legacy_insert(
    values:      X::AnyArray&,
    index:       i64,
    replacement: X::Any&,
) -> bool {
    if index < 0 || index > values.items.len { return false; }
    var updated = X::AnyArray { .. };
    for current in values.items.len {
        if current == index && !X::AnyArrayPush(updated, replacement) { return false; }
        let item, valid = X::AnyArrayAt(values, current);
        if !valid || !X::AnyArrayPush(updated, item) { return false; }
    }
    if index == values.items.len && !X::AnyArrayPush(updated, replacement) { return false; }
    values.items = copy(updated.items);
    values.payloads = copy(updated.payloads);
    values.is_null = updated.is_null;
    return true;
}

fn benchmark_any_array_payload_edit_legacy_remove(
    values: X::AnyArray&,
    index:  i64,
) -> X::Any, bool {
    if index < 0 || index >= values.items.len { return X::AnyInvalid(), false; }
    let removed, removed_valid = X::AnyArrayAt(values, index);
    if !removed_valid { return X::AnyInvalid(), false; }
    var updated = X::AnyArray { .. };
    for current in values.items.len {
        if current == index { continue; }
        let item, valid = X::AnyArrayAt(values, current);
        if !valid || !X::AnyArrayPush(updated, item) { return X::AnyInvalid(), false; }
    }
    values.items = copy(updated.items);
    values.payloads = copy(updated.payloads);
    values.is_null = updated.is_null;
    return removed, true;
}

fn benchmark_any_array_payload_edit_verify(
    values:      X::AnyArray&,
    operation:   i64,
    index:       i64,
    replacement: X::Any&,
    messagepack: X::Any&,
) -> bool {
    let expected_length = if operation == 1 {
        AnyArrayPayloadEditBenchmarkItems + 1
    } else if operation == 2 {
        AnyArrayPayloadEditBenchmarkItems - 1
    } else {
        AnyArrayPayloadEditBenchmarkItems
    };
    if values.items.len != expected_length { return false; }
    for current in expected_length {
        var expected_index = current;
        var expected = benchmark_any_array_payload_edit_value(current, messagepack);
        if operation == 0 && current == index {
            expected = copy(replacement);
        } else if operation == 1 {
            if current == index {
                expected = copy(replacement);
            } else {
                if current > index { expected_index = current - 1; }
                expected = benchmark_any_array_payload_edit_value(expected_index, messagepack);
            }
        } else if operation == 2 {
            if current >= index { expected_index = current + 1; }
            expected = benchmark_any_array_payload_edit_value(expected_index, messagepack);
        }
        let actual, valid = X::AnyArrayAt(values, current);
        if !valid || X::AnyMessagePack(actual) != X::AnyMessagePack(expected) { return false; }
    }
    return true;
}

fn benchmark_any_array_payload_edit_sample(
    operation:   i64,
    legacy:      bool,
    sample:      i64,
    messagepack: X::Any&,
) {
    var values = X::AnyArray { .. };
    assert(benchmark_any_array_payload_edit_build(values, messagepack));
    let replacement = if operation == 1 {
        X::AnyBinary("inserted replacement payload")
    } else {
        X::AnyString("replacement payload is longer")
    };
    var removed = X::AnyInvalid();
    var edit_valid = false;
    let start = time_ns();
    if operation == 0 {
        edit_valid = if legacy {
            benchmark_any_array_payload_edit_legacy_set(values, AnyArrayPayloadEditBenchmarkIndex, replacement)
        } else {
            X::AnyArraySet(values, AnyArrayPayloadEditBenchmarkIndex, replacement)
        };
    } else if operation == 1 {
        edit_valid = if legacy {
            benchmark_any_array_payload_edit_legacy_insert(values, AnyArrayPayloadEditBenchmarkIndex, replacement)
        } else {
            X::AnyArrayInsert(values, AnyArrayPayloadEditBenchmarkIndex, replacement)
        };
    } else {
        if legacy {
            let removed_value, removed_valid = benchmark_any_array_payload_edit_legacy_remove(values, AnyArrayPayloadEditBenchmarkIndex);
            removed = copy(removed_value);
            edit_valid = removed_valid;
        } else {
            let removed_value, removed_valid = X::AnyArrayRemove(values, AnyArrayPayloadEditBenchmarkIndex);
            removed = copy(removed_value);
            edit_valid = removed_valid;
        }
    }
    let elapsed = time_ns() - start;
    assert(edit_valid);
    assert(benchmark_any_array_payload_edit_verify(
        values,
        operation,
        AnyArrayPayloadEditBenchmarkIndex,
        replacement,
        messagepack,
    ));
    if operation == 2 {
        let expected_removed = benchmark_any_array_payload_edit_value(AnyArrayPayloadEditBenchmarkIndex, messagepack);
        assert(X::AnyMessagePack(removed) == X::AnyMessagePack(expected_removed));
    }
    let operation_name = if operation == 0 { "set" } else if operation == 1 { "insert" } else { "remove" };
    print(str(
        "BENCH any.array.payload_edit operation=", operation_name,
        " mode=", if legacy { "legacy_rebuild" } else { "current" },
        " sample=", sample,
        " items=", AnyArrayPayloadEditBenchmarkItems,
        " payload_bytes=", values.payloads.len,
        " elapsed_ns=", elapsed,
        " ns_per_op=", elapsed,
    ));
}

fn main() {
    let encoded_messagepack = X::ToMsgp(AnyArrayPayloadEditBenchmarkText);
    let messagepack_value, messagepack_valid = X::AnyFromMsgp(encoded_messagepack);
    assert(messagepack_valid);
    for sample in AnyArrayPayloadEditBenchmarkSamples {
        for operation in 3 {
            benchmark_any_array_payload_edit_sample(operation, true, sample + 1, messagepack_value);
            benchmark_any_array_payload_edit_sample(operation, false, sample + 1, messagepack_value);
        }
    }
}
