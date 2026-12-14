import std;
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import S from "../S";
import X from "../X";

const AnyBenchmarkScalarIterations:  i64 = 25000000;
const AnyBenchmarkMapIterations:     i64 = 500000;
const AnyBenchmarkSamples:           i64 = 5;
const AnyBenchmarkMSXItems:          i64 = 128;
const AnyBenchmarkMSXKeys:           i64 = 8;
const AnyBenchmarkMSXEditIterations: i64 = 20;

fn scalar_create_read() -> i64 {
    var checksum: i64 = 0;
    for index in AnyBenchmarkScalarIterations {
        let value = X::AnyInt((index % 251) - 125);
        checksum += X::ToI(value) + (index % 37);
    }
    return checksum;
}

fn scalar_create_encode() -> i64 {
    var checksum: i64 = 0;
    for index in AnyBenchmarkScalarIterations {
        let value = X::AnyInt((index % 251) - 125);
        let encoded = X::AnyMessagePack(value);
        checksum += X::ToI(value) + encoded.len + encoded[0] + (index % 37);
    }
    return checksum;
}

fn make_map(index: i64) -> X::Any {
    var builder = X::AnyMapBegin();
    let value = X::AnyInt((index % 251) - 125);
    let flag = X::AnyBool(index % 2 == 0);
    let text = X::AnyString("payload");
    let number_key = X::AnyInt(7);
    assert(X::AnyMapAppendString(builder, "value", value));
    assert(X::AnyMapAppendString(builder, "flag", flag));
    assert(X::AnyMapAppend(builder, number_key, text));
    return X::AnyMapFinish(builder);
}

fn map_build_read_encode() -> i64 {
    var checksum: i64 = 0;
    for index in AnyBenchmarkMapIterations {
        let map = make_map(index);
        let value, found = X::AnyMapGetString(map, "value");
        if !found { return -1; }
        let encoded = X::AnyMapToMsgp(map);
        checksum += X::ToI(value) + encoded.len + encoded[encoded.len - 1] + (index % 37);
    }
    return checksum;
}

fn make_msx_benchmark_map(row: i64) -> X::Any {
    var builder = X::AnyMapBegin();
    for key in AnyBenchmarkMSXKeys {
        let key_text = str("k", key);
        let value = X::AnyInt(row * AnyBenchmarkMSXKeys + key);
        assert(X::AnyMapAppendString(builder, key_text, value));
    }
    return X::AnyMapFinish(builder);
}

fn msx_edit_encode(values: A::MSX&, replacement: X::Any&) -> i64 {
    var checksum = 0;
    for iteration in AnyBenchmarkMSXEditIterations {
        let index = (iteration * 37) % AnyBenchmarkMSXItems;
        if !X::MSXSet(values, index, replacement) { return -1; }
        let encoded, valid = X::MSXToMsgpChecked(values);
        if !valid || encoded.len == 0 { return -1; }
        checksum += encoded.len + encoded[0] + encoded[encoded.len - 1];
    }
    return checksum;
}

fn emit(label: const u8[:], sample: i64, elapsed: i64, checksum: i64) {
    print(str("BENCH ", label, " sample=", sample, " elapsed_ns=", elapsed, " checksum=", checksum));
}

fn run_sample(sample: i64) {
    let start = time_ns();
    let scalar_read_checksum = scalar_create_read();
    emit("any.scalar_create_read", sample, time_ns() - start, scalar_read_checksum);

    let encode_start = time_ns();
    let scalar_encode_checksum = scalar_create_encode();
    emit("any.scalar_create_encode", sample, time_ns() - encode_start, scalar_encode_checksum);

    let map_start = time_ns();
    let map_checksum = map_build_read_encode();
    emit("any.map_build_read_encode", sample, time_ns() - map_start, map_checksum);

    var msx_values = A::MSX { .. };
    for row in AnyBenchmarkMSXItems {
        let map = make_msx_benchmark_map(row);
        assert(X::MSXPush(msx_values, map));
    }
    let replacement = make_msx_benchmark_map(-1);
    let msx_start = time_ns();
    let msx_checksum = msx_edit_encode(msx_values, replacement);
    emit("any.msx_edit_encode_128x8", sample, time_ns() - msx_start, msx_checksum);
}

fn main() {
    let scalar = X::AnyInt(-17);
    let scalar_wire = X::AnyMessagePack(scalar);
    let scalar_roundtrip, scalar_ok = X::AnyFromMsgp(scalar_wire);
    assert(scalar_ok && X::AnyMessagePack(scalar_roundtrip) == scalar_wire);

    let noncanonical, noncanonical_ok = X::AnyFromMsgp("\xCC\x01");
    let one = X::AnyUInt(1);
    let canonical = X::AnyMessagePack(one);
    assert(noncanonical_ok && X::AnyMessagePack(noncanonical) == canonical);

    for index in 251 {
        let map = make_map(index);
        let encoded = X::AnyMapToMsgp(map);
        let decoded, decoded_ok = X::AnyMapFromMsgp(encoded);
        assert(decoded_ok && X::AnyMapToMsgp(decoded) == encoded);
    }
    assert(scalar_create_read() == 449992251);
    assert(scalar_create_encode() == 3958664204);
    assert(map_build_read_encode() == 70684121);

    for sample in AnyBenchmarkSamples {
        run_sample(sample + 1);
    }
}
