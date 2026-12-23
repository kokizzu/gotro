import std;
import A from "../A";
import B from "../B";
import F from "../F";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import I from "../I";
import S from "../S";
import X from "../X";

const AnyArrayBenchmarkItems:         i64 = 250000;
const AnyArrayBenchmarkSamples:       i64 = 5;
const AnyArrayBenchmarkReadChecksum:  i64 = 23437878473;
const AnyArrayBenchmarkWireChecksum:  u64 = 15176392082;
const AnyArrayBenchmarkEncodedLength: i64 = 1722228;

fn benchmark_any_array_value(index: i64) -> X::Any {
    if index % 4 == 0 { return X::AnyInt(index); }
    if index % 4 == 1 { return X::AnyFloat(index + 0.5); }
    if index % 4 == 2 { return X::AnyBool(index % 8 == 2); }
    return X::AnyString(str("v:", index));
}

fn benchmark_any_array_build(values: X::AnyArray&) -> bool {
    for index in AnyArrayBenchmarkItems {
        let value = benchmark_any_array_value(index);
        if !X::AnyArrayPush(values, value) { return false; }
    }
    return true;
}

fn benchmark_any_array_read_checksum(values: X::AnyArray&) -> i64, bool {
    if X::AnyArrayLen(values) != AnyArrayBenchmarkItems { return 0, false; }
    var checksum: i64 = 0;
    for index in AnyArrayBenchmarkItems {
        let value, valid = X::AnyArrayAt(values, index);
        if !valid { return 0, false; }
        if index % 4 == 0 {
            if value.kind != X::AnyTag.Int || X::ToI(value) != index { return 0, false; }
            checksum += index;
        } else if index % 4 == 1 {
            if value.kind != X::AnyTag.Float || X::ToF(value) != index + 0.5 { return 0, false; }
            checksum += index;
        } else if index % 4 == 2 {
            let expected = index % 8 == 2;
            if value.kind != X::AnyTag.Bool || X::ToBool(value) != expected { return 0, false; }
            if expected { checksum += 1; }
        } else {
            let text = X::ToS(value);
            if text.len < 3 || text[0..2] != "v:" { return 0, false; }
            let parsed, parsed_ok = S::AsI(text[2..]);
            if !parsed_ok || parsed != index { return 0, false; }
            checksum += parsed + text.len;
        }
    }
    return checksum, true;
}

fn benchmark_any_array_wire_checksum(encoded: const u8[:]) -> u64 {
    var checksum: u64 = 0;
    for index in encoded.len {
        let weight = (index % 251 + 1) as! u64;
        checksum += encoded[index] * weight;
    }
    return checksum;
}

fn emit_any_array(label: const u8[:], sample: i64, elapsed_ns: i64, values: X::AnyArray&, checksum: i64, wire_checksum: u64, encoded_len: i64) {
    print(str(
        "BENCH any.array.", label,
        " sample=", sample,
        " elapsed_ns=", elapsed_ns,
        " read_checksum=", checksum,
        " wire_checksum=", wire_checksum,
        " encoded_len=", encoded_len,
        " item_bytes=", bytes_of(values.items).len,
        " payload_bytes=", bytes_of(values.payloads).len,
    ));
}

fn run_any_array_sample(sample: i64) {
    var read_values = X::AnyArray { .. };
    let read_start = time_ns();
    assert(benchmark_any_array_build(read_values));
    let read_checksum, read_ok = benchmark_any_array_read_checksum(read_values);
    let read_elapsed = time_ns() - read_start;
    assert(read_ok && read_checksum == AnyArrayBenchmarkReadChecksum);
    emit_any_array("build_read", sample, read_elapsed, read_values, read_checksum, 0, 0);

    var encoded_values = X::AnyArray { .. };
    let encode_start = time_ns();
    assert(benchmark_any_array_build(encoded_values));
    let encoded, encoded_ok = X::AnyArrayToMsgpChecked(encoded_values);
    assert(encoded_ok && encoded.len > 0);
    let wire_checksum = benchmark_any_array_wire_checksum(encoded);
    let encoded_elapsed = time_ns() - encode_start;
    emit_any_array("build_encode", sample, encoded_elapsed, encoded_values, 0, wire_checksum, encoded.len);
}

fn main() {
    var validation = X::AnyArray { .. };
    assert(benchmark_any_array_build(validation));
    let checksum, valid = benchmark_any_array_read_checksum(validation);
    assert(valid && checksum == AnyArrayBenchmarkReadChecksum);
    let reference_wire, reference_wire_valid = X::AnyArrayToMsgpChecked(validation);
    assert(reference_wire_valid && reference_wire.len == AnyArrayBenchmarkEncodedLength);
    assert(benchmark_any_array_wire_checksum(reference_wire) == AnyArrayBenchmarkWireChecksum);
    print(str(
        "REFERENCE any.array items=", AnyArrayBenchmarkItems,
        " read_checksum=", checksum,
        " wire_checksum=", benchmark_any_array_wire_checksum(reference_wire),
        " encoded_len=", reference_wire.len,
        " item_bytes=", bytes_of(validation.items).len,
        " payload_bytes=", bytes_of(validation.payloads).len,
    ));
    for sample in AnyArrayBenchmarkSamples { run_any_array_sample(sample + 1); }
}
