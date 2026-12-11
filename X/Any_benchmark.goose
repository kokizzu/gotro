import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import S from "../S";
import X from "../X";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import json;

const AnyBenchmarkScalarIterations: i64 = 100000;
const AnyBenchmarkMapIterations:    i64 = 4096;
const AnyBenchmarkSamples:          i64 = 5;

fn any_scalar_create_read() -> i64 {
    var checksum: i64 = 0;
    for index in AnyBenchmarkScalarIterations {
        let value = X::AnyInt((index % 251) - 125);
        checksum += X::ToI(value) + (index % 37);
    }
    return checksum;
}

fn enum_scalar_create_read() -> i64 {
    var checksum: i64 = 0;
    for index in AnyBenchmarkScalarIterations {
        let value = X::AnyEnumInt((index % 251) - 125);
        checksum += X::ToI(value) + (index % 37);
    }
    return checksum;
}

fn any_scalar_encode() -> i64 {
    var checksum: i64 = 0;
    for index in AnyBenchmarkScalarIterations {
        let value = X::AnyInt((index % 251) - 125);
        let encoded = X::AnyMessagePack(value);
        checksum += X::ToI(value) + encoded.len + (encoded[0] as! i64) + (index % 37);
    }
    return checksum;
}

fn enum_scalar_encode() -> i64 {
    var checksum: i64 = 0;
    for index in AnyBenchmarkScalarIterations {
        let value = X::AnyEnumInt((index % 251) - 125);
        let encoded = X::AnyEnumToMsgp(value);
        checksum += X::ToI(value) + encoded.len + (encoded[0] as! i64) + (index % 37);
    }
    return checksum;
}

fn make_any_map(index: i64) -> X::Any {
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

fn make_enum_map(index: i64) -> X::AnyEnum {
    var builder = X::AnyEnumMapBegin();
    let value = X::AnyEnumInt((index % 251) - 125);
    let flag = X::AnyEnumBool(index % 2 == 0);
    let text = X::AnyEnumString("payload");
    assert(X::AnyEnumMapAppendString(builder, "value", value));
    assert(X::AnyEnumMapAppendString(builder, "flag", flag));
    assert(X::AnyEnumMapAppendInt(builder, 7, text));
    return X::AnyEnumMapFinish(builder);
}

fn any_map_build_read_encode() -> i64 {
    var checksum: i64 = 0;
    for index in AnyBenchmarkMapIterations {
        let map = make_any_map(index);
        let value, found = X::AnyMapGetString(map, "value");
        if !found { return -1; }
        let encoded = X::AnyMapToMsgp(map);
        checksum += X::ToI(value) + encoded.len + (encoded[encoded.len - 1] as! i64) + (index % 37);
    }
    return checksum;
}

fn enum_map_build_read_encode() -> i64 {
    var checksum: i64 = 0;
    for index in AnyBenchmarkMapIterations {
        let map = make_enum_map(index);
        let value, found = X::AnyEnumMapGetString(map, "value");
        if !found { return -1; }
        let encoded = X::AnyEnumMapToMsgp(map);
        checksum += X::ToI(value) + encoded.len + (encoded[encoded.len - 1] as! i64) + (index % 37);
    }
    return checksum;
}

fn emit(label: const u8[:], sample: i64, elapsed: i64, checksum: i64) {
    print(str("BENCH ", label, " sample=", sample, " elapsed_ns=", elapsed, " checksum=", checksum));
}

fn run_scalar_create_read(sample: i64) {
    if sample % 2 == 0 {
        let start = time_ns();
        let checksum = enum_scalar_create_read();
        emit("enum.scalar_create_read", sample, time_ns() - start, checksum);
        let any_start = time_ns();
        let any_checksum = any_scalar_create_read();
        emit("any.scalar_create_read", sample, time_ns() - any_start, any_checksum);
        assert(checksum == any_checksum);
    } else {
        let start = time_ns();
        let checksum = any_scalar_create_read();
        emit("any.scalar_create_read", sample, time_ns() - start, checksum);
        let enum_start = time_ns();
        let enum_checksum = enum_scalar_create_read();
        emit("enum.scalar_create_read", sample, time_ns() - enum_start, enum_checksum);
        assert(checksum == enum_checksum);
    }
}

fn run_scalar_encode(sample: i64) {
    if sample % 2 == 0 {
        let start = time_ns();
        let checksum = enum_scalar_encode();
        emit("enum.scalar_encode", sample, time_ns() - start, checksum);
        let any_start = time_ns();
        let any_checksum = any_scalar_encode();
        emit("any.scalar_encode", sample, time_ns() - any_start, any_checksum);
        assert(checksum == any_checksum);
    } else {
        let start = time_ns();
        let checksum = any_scalar_encode();
        emit("any.scalar_encode", sample, time_ns() - start, checksum);
        let enum_start = time_ns();
        let enum_checksum = enum_scalar_encode();
        emit("enum.scalar_encode", sample, time_ns() - enum_start, enum_checksum);
        assert(checksum == enum_checksum);
    }
}

fn run_map_build_read_encode(sample: i64) {
    if sample % 2 == 0 {
        let start = time_ns();
        let checksum = enum_map_build_read_encode();
        emit("enum.map_build_read_encode", sample, time_ns() - start, checksum);
        let any_start = time_ns();
        let any_checksum = any_map_build_read_encode();
        emit("any.map_build_read_encode", sample, time_ns() - any_start, any_checksum);
        assert(checksum == any_checksum);
    } else {
        let start = time_ns();
        let checksum = any_map_build_read_encode();
        emit("any.map_build_read_encode", sample, time_ns() - start, checksum);
        let enum_start = time_ns();
        let enum_checksum = enum_map_build_read_encode();
        emit("enum.map_build_read_encode", sample, time_ns() - enum_start, enum_checksum);
        assert(checksum == enum_checksum);
    }
}

fn main() {
    let any_scalar = X::AnyInt(-17);
    let enum_scalar = X::AnyEnumInt(-17);
    assert(X::AnyMessagePack(any_scalar) == X::AnyEnumToMsgp(enum_scalar));
    for index in 251 {
        let any_map = make_any_map(index);
        let enum_map = make_enum_map(index);
        assert(X::AnyMapToMsgp(any_map) == X::AnyEnumMapToMsgp(enum_map));
    }
    assert(any_scalar_create_read() == enum_scalar_create_read());
    assert(any_scalar_encode() == enum_scalar_encode());
    assert(any_map_build_read_encode() == enum_map_build_read_encode());

    for sample in AnyBenchmarkSamples {
        run_scalar_create_read(sample + 1);
        run_scalar_encode(sample + 1);
        run_map_build_read_encode(sample + 1);
    }
}
