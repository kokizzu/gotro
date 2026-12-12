import std;
import A from "../A";
import B from "../B";
import binary;
import F from "../F";
import I from "../I";
import json;
import math;
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import S from "../S";
import X from "../X";

const Items: i64 = 1000000;

enum LegacyAnyTag {
    Invalid,
    Null,
    Bool,
    Int,
    UInt,
    Float,
    String,
    Binary,
    MessagePack,
}

struct LegacyAnyScalar {
    kind:        LegacyAnyTag = LegacyAnyTag.Invalid,
    bool_value:  bool         = false,
    int_value:   i64          = 0,
    uint_value:  u64          = 0,
    float_value: f64          = 0.0,
}

struct CompactAnyScalar {
    kind:         X::AnyTag = X::AnyTag.Invalid,
    scalar_value: u64       = 0,
    float_value:  f64       = 0.0,
}

fn main() {
    var legacy:  LegacyAnyScalar[>..]  = [];
    var compact: CompactAnyScalar[>..] = [];
    for index in Items {
        legacy.push(LegacyAnyScalar { kind: LegacyAnyTag.Int, int_value: index, .. });
        compact.push(CompactAnyScalar { kind: X::AnyTag.Int, scalar_value: index as! u64, .. });
    }
    let legacy_bytes = bytes_of(legacy).len;
    let compact_bytes = bytes_of(compact).len;
    let legacy_bytes_per_item = legacy_bytes / Items;
    let compact_bytes_per_item = compact_bytes / Items;
    let saved_bytes = legacy_bytes - compact_bytes;
    print(str("Goose Any scalar-prefix arrays (items=", Items, "): legacy=", legacy_bytes,
              " bytes, shared-slot=", compact_bytes, " bytes, saved=", saved_bytes, " bytes"));
    assert(compact_bytes_per_item < legacy_bytes_per_item);
    assert(legacy_bytes_per_item == 26 && compact_bytes_per_item == 17);
    assert(saved_bytes == Items * 9);
}
