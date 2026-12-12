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

const Items: i64 = 1024;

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
    let legacy_bytes_per_item = bytes_of(legacy).len / Items;
    let compact_bytes_per_item = bytes_of(compact).len / Items;
    print(str("Goose Any scalar prefix bytes/item: legacy=", legacy_bytes_per_item,
              " shared-slot=", compact_bytes_per_item));
    assert(compact_bytes_per_item < legacy_bytes_per_item);
}
