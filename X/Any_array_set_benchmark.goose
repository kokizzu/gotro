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

const AnyArraySetBenchmarkItems:      i64 = 100000;
const AnyArraySetBenchmarkLegacyOps:  i64 = 16;
const AnyArraySetBenchmarkCurrentOps: i64 = 65536;
const AnyArraySetBenchmarkSamples:    i64 = 5;

fn benchmark_any_array_set_build(values: X::AnyArray&) -> bool {
    for index in AnyArraySetBenchmarkItems {
        let value = X::AnyInt(index);
        if !X::AnyArrayPush(values, value) { return false; }
    }
    return true;
}

// This preserves the pre-fast-path implementation as a local comparison.
fn benchmark_any_array_set_rebuild(values: X::AnyArray&, index: i64, value: X::Any&) -> bool {
    if index < 0 || index >= values.items.len { return false; }
    var updated = X::AnyArray { .. };
    for current in values.items.len {
        if current == index {
            if !X::AnyArrayPush(updated, value) { return false; }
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

fn benchmark_any_array_set_verify(values: X::AnyArray&, operations: i64) -> bool {
    for index in operations {
        let item, valid = X::AnyArrayAt(values, index);
        if !valid || item.kind != X::AnyTag.Int || X::ToI(item) != index + 1000 { return false; }
    }
    return true;
}

fn benchmark_any_array_set_sample(sample: i64, legacy: bool, operations: i64) {
    var values = X::AnyArray { .. };
    assert(benchmark_any_array_set_build(values));
    let start = time_ns();
    for operation in operations {
        let value = X::AnyInt(operation + 1000);
        if legacy {
            assert(benchmark_any_array_set_rebuild(values, operation, value));
        } else {
            assert(X::AnyArraySet(values, operation, value));
        }
    }
    let elapsed = time_ns() - start;
    assert(benchmark_any_array_set_verify(values, operations));
    print(str(
        "BENCH any.array.set ", if legacy { "legacy_rebuild" } else { "current_scalar" }, " sample=", sample,
        " items=", AnyArraySetBenchmarkItems,
        " ops=", operations,
        " elapsed_ns=", elapsed,
        " ns_per_op=", elapsed / operations,
    ));
}

fn main() {
    for sample in AnyArraySetBenchmarkSamples {
        benchmark_any_array_set_sample(sample + 1, true, AnyArraySetBenchmarkLegacyOps);
        benchmark_any_array_set_sample(sample + 1, false, AnyArraySetBenchmarkCurrentOps);
    }
}
