import std;

namespace NativeCompression;

extern fn gotro_ch_zstd_compress(input: const u8[:], output: u8[>..]&) -> i32;
extern fn gotro_ch_zstd_decompress(input: const u8[:], expected_length: u64, output: u8[>..]&) -> i32;

const CityHashK0:                   u64 = 0xC3A5C85C97CB3127;
const CityHashK1:                   u64 = 0xB492B66FBE98F273;
const CityHashK2:                   u64 = 0x9AE16A3B2F90404F;
const ClickHouseNativeMaxFrameSize: u64 = 16777216;

struct CityHash128Value {
    low:  u64,
    high: u64,
}

fn cityhash_read32(input: const u8[:], offset: i64) -> u32 {
    var value: u32 = 0;
    for byte_index in 4 { value |= (input[offset + byte_index] as! u32) << (byte_index * 8); }
    return value;
}

fn cityhash_read64(input: const u8[:], offset: i64) -> u64 {
    var value: u64 = 0;
    for byte_index in 8 { value |= (input[offset + byte_index] as! u64) << (byte_index * 8); }
    return value;
}

fn cityhash_rotate(value: u64, shift: i64) -> u64 {
    if shift == 0 { return value; }
    return (value >> shift) | (value << (64 - shift));
}

fn cityhash_shift_mix(value: u64) -> u64 { return value ^ (value >> 47); }

fn cityhash_hash128_to64(low: u64, high: u64) -> u64 {
    const multiplier: u64 = 0x9DDFEA08EB382D69;
    var a = (low ^ high) * multiplier;
    a ^= a >> 47;
    var b = (high ^ a) * multiplier;
    b ^= b >> 47;
    return b * multiplier;
}

fn cityhash_ch16(low: u64, high: u64) -> u64 {
    return cityhash_hash128_to64(low, high);
}

fn cityhash_ch0_to_16(input: const u8[:], length: i64) -> u64 {
    if length > 8 {
        let a = cityhash_read64(input, 0);
        let b = cityhash_read64(input, length - 8);
        return cityhash_ch16(a, cityhash_rotate(b + (length as! u64), length)) ^ b;
    }
    if length >= 4 {
        let a = cityhash_read32(input, 0) as! u64;
        let b = cityhash_read32(input, length - 4) as! u64;
        return cityhash_ch16((length as! u64) + (a << 3), b);
    }
    if length > 0 {
        let a = input[0] as! u32;
        let b = input[length / 2] as! u32;
        let c = input[length - 1] as! u32;
        let y = a + (b << 8);
        let z = (length as! u32) + (c << 2);
        return cityhash_shift_mix(y * CityHashK2 ^ z * CityHashK0) * CityHashK2;
    }
    return CityHashK2;
}

fn cityhash_weak_32_seeds(w: u64, x: u64, y: u64, z: u64, seed_a: u64, seed_b: u64) -> CityHash128Value {
    var a = seed_a + w;
    var b = cityhash_rotate(seed_b + a + z, 21);
    let c = a;
    a += x + y;
    b += cityhash_rotate(a, 44);
    return CityHash128Value { low: a + z, high: b + c };
}

fn cityhash_weak_32(input: const u8[:], offset: i64, seed_a: u64, seed_b: u64) -> CityHash128Value {
    return cityhash_weak_32_seeds(
        cityhash_read64(input, offset), cityhash_read64(input, offset + 8),
        cityhash_read64(input, offset + 16), cityhash_read64(input, offset + 24), seed_a, seed_b,
    );
}

fn cityhash_murmur128(input: const u8[:], seed_low: u64, seed_high: u64) -> CityHash128Value {
    let length = input.len;
    var a = seed_low;
    var b = seed_high;
    var c: u64 = 0;
    var d: u64 = 0;
    if length <= 16 {
        a = cityhash_shift_mix(a * CityHashK1) * CityHashK1;
        c = b * CityHashK1 + cityhash_ch0_to_16(input, length);
        if length >= 8 { d = cityhash_shift_mix(a + cityhash_read64(input, 0)); }
        else { d = cityhash_shift_mix(a + c); }
    } else {
        c = cityhash_ch16(cityhash_read64(input, length - 8) + CityHashK1, a);
        d = cityhash_ch16(b + (length as! u64), c + cityhash_read64(input, length - 16));
        a += d;
        var offset: i64 = 0;
        var remaining = length - 16;
        while true {
            a ^= cityhash_shift_mix(cityhash_read64(input, offset) * CityHashK1) * CityHashK1;
            a *= CityHashK1;
            b ^= a;
            c ^= cityhash_shift_mix(cityhash_read64(input, offset + 8) * CityHashK1) * CityHashK1;
            c *= CityHashK1;
            d ^= c;
            offset += 16;
            remaining -= 16;
            if remaining <= 0 { break; }
        }
    }
    a = cityhash_ch16(a, c);
    b = cityhash_ch16(d, b);
    return CityHash128Value { low: a ^ b, high: cityhash_ch16(b, a) };
}

fn cityhash128_seed(input: const u8[:], seed_low: u64, seed_high: u64) -> CityHash128Value {
    if input.len < 128 { return cityhash_murmur128(input, seed_low, seed_high); }

    var v = CityHash128Value { .. };
    var w = CityHash128Value { .. };
    var x = seed_low;
    var y = seed_high;
    var z = (input.len as! u64) * CityHashK1;
    v.low = cityhash_rotate(y ^ CityHashK1, 49) * CityHashK1 + cityhash_read64(input, 0);
    v.high = cityhash_rotate(v.low, 42) * CityHashK1 + cityhash_read64(input, 8);
    w.low = cityhash_rotate(y + z, 35) * CityHashK1 + x;
    w.high = cityhash_rotate(x + cityhash_read64(input, 88), 53) * CityHashK1;

    var offset: i64 = 0;
    while input.len - offset >= 128 {
        x = cityhash_rotate(x + y + v.low + cityhash_read64(input, offset + 16), 37) * CityHashK1;
        y = cityhash_rotate(y + v.high + cityhash_read64(input, offset + 48), 42) * CityHashK1;
        x ^= w.high;
        y ^= v.low;
        z = cityhash_rotate(z ^ w.low, 33);
        v = cityhash_weak_32(input, offset, v.high * CityHashK1, x + w.low);
        w = cityhash_weak_32(input, offset + 32, z + w.high, y);
        let first_z = z;
        z = x;
        x = first_z;

        let second = offset + 64;
        x = cityhash_rotate(x + y + v.low + cityhash_read64(input, second + 16), 37) * CityHashK1;
        y = cityhash_rotate(y + v.high + cityhash_read64(input, second + 48), 42) * CityHashK1;
        x ^= w.high;
        y ^= v.low;
        z = cityhash_rotate(z ^ w.low, 33);
        v = cityhash_weak_32(input, second, v.high * CityHashK1, x + w.low);
        w = cityhash_weak_32(input, second + 32, z + w.high, y);
        let second_z = z;
        z = x;
        x = second_z;
        offset += 128;
    }

    y += cityhash_rotate(w.low, 37) * CityHashK0 + z;
    x += cityhash_rotate(v.low + z, 49) * CityHashK0;
    var tail_offset: i64 = 0;
    while tail_offset < input.len - offset {
        tail_offset += 32;
        y = cityhash_rotate(y - x, 42) * CityHashK0 + v.high;
        w.low += cityhash_read64(input, input.len - tail_offset + 16);
        x = cityhash_rotate(x, 49) * CityHashK0 + w.low;
        w.low += v.low;
        v = cityhash_weak_32(input, input.len - tail_offset, v.low, v.high);
    }

    x = cityhash_ch16(x, v.low);
    y = cityhash_ch16(y, w.low);
    return CityHash128Value {
        low:  cityhash_ch16(x + v.high, w.high) + y,
        high: cityhash_ch16(x + w.high, y + v.high),
    };
}

fn cityhash128(input: const u8[:]) -> CityHash128Value {
    if input.len >= 16 {
        return cityhash128_seed(
            input[16..], cityhash_read64(input, 0) ^ 0xC949D7C7509E6557, cityhash_read64(input, 8),
        );
    }
    if input.len >= 8 {
        let length = input.len as! u64;
        return cityhash128_seed(
            [], cityhash_read64(input, 0) ^ length * CityHashK0,
            cityhash_read64(input, input.len - 8) ^ CityHashK1,
        );
    }
    return cityhash128_seed(input, CityHashK0, CityHashK1);
}

fn append_little_endian_u32(output: u8[>..]&, value: u32) {
    for byte_index in 4 { output.push(((value >> (byte_index * 8)) & 0xFF) as! u8); }
}

fn append_little_endian_u64(output: u8[>..]&, value: u64) {
    for byte_index in 8 { output.push(((value >> (byte_index * 8)) & 0xFF) as! u8); }
}

// ClickHouseNativeCompressNoneFrame preserves the native compressed-frame
// envelope while leaving the payload uncompressed. It is used for the empty
// ClientData block sent by query-only clients.
fn ClickHouseNativeCompressNoneFrame(payload: const u8[:]) -> u8[>..] {
    if payload.len as! u64 > ClickHouseNativeMaxFrameSize - 9 { return []; }
    var body: u8[>..] = [0x02];
    append_little_endian_u32(body, (payload.len + 9) as! u32);
    append_little_endian_u32(body, payload.len as! u32);
    body.append(payload);
    let hash = cityhash128(body);
    var frame: u8[>..] = [];
    append_little_endian_u64(frame, hash.low);
    append_little_endian_u64(frame, hash.high);
    frame.append(body);
    return frame;
}

fn lz4_hash(input: const u8[:], offset: i64) -> i64 {
    var sequence: u32 = 0;
    for byte_index in 4 { sequence |= (input[offset + byte_index] as! u32) << (byte_index * 8); }
    let mixed = (sequence as! u64) * 2654435761;
    return ((mixed >> 16) & 0xFFFF) as! i64;
}

fn lz4_append_length(output: u8[>..]&, length: i64) {
    var remaining = length;
    while remaining >= 255 {
        output.push(255);
        remaining -= 255;
    }
    output.push(remaining as! u8);
}

// lz4_compress_block emits an LZ4 block with the standard five trailing
// literal bytes and twelve-byte final-match margin required by LZ4 decoders.
fn lz4_compress_block(input: const u8[:]) -> u8[>..] {
    var output: u8[>..] = [];
    if input.len <= 12 {
        output.push((input.len << 4) as! u8);
        output.append(input);
        return output;
    }
    var hash_table: i64[>..] = [];
    for _ in 65536 { hash_table.push(-1); }

    var anchor = 0;
    var cursor = 0;
    let search_limit = input.len - 12;
    while cursor <= search_limit {
        let hash = lz4_hash(input, cursor);
        let candidate = hash_table[hash];
        hash_table[hash] = cursor;
        if candidate >= 0 && cursor - candidate <= 65535
            && input[candidate..candidate + 4] == input[cursor..cursor + 4] {
            var match_length = 4;
            let match_limit = input.len - 5;
            while cursor + match_length < match_limit
                && input[candidate + match_length] == input[cursor + match_length] {
                match_length += 1;
            }

            let literal_length = cursor - anchor;
            let token_offset = output.len;
            output.push(0);
            var literal_nibble = literal_length;
            if literal_nibble > 15 { literal_nibble = 15; }
            var token = (literal_nibble << 4) as! u8;
            if literal_length >= 15 { lz4_append_length(output, literal_length - 15); }
            output.append(input[anchor..cursor]);

            let distance = cursor - candidate;
            output.push((distance & 0xFF) as! u8);
            output.push(((distance >> 8) & 0xFF) as! u8);
            let encoded_match_length = match_length - 4;
            var match_nibble = encoded_match_length;
            if match_nibble > 15 { match_nibble = 15; }
            token |= match_nibble as! u8;
            if encoded_match_length >= 15 { lz4_append_length(output, encoded_match_length - 15); }
            output[token_offset] = token;

            let next = cursor + match_length;
            for update in (cursor + 1)..next {
                if update + 4 <= input.len { hash_table[lz4_hash(input, update)] = update; }
            }
            cursor = next;
            anchor = cursor;
        } else {
            cursor += 1;
        }
    }

    let literal_length = input.len - anchor;
    var literal_nibble = literal_length;
    if literal_nibble > 15 { literal_nibble = 15; }
    output.push((literal_nibble << 4) as! u8);
    if literal_length >= 15 { lz4_append_length(output, literal_length - 15); }
    output.append(input[anchor..]);
    return output;
}

// ClickHouseNativeCompressLz4Frame emits a checksummed native LZ4 frame.
fn ClickHouseNativeCompressLz4Frame(payload: const u8[:]) -> u8[>..] {
    if payload.len as! u64 > ClickHouseNativeMaxFrameSize { return []; }
    let compressed = lz4_compress_block(payload);
    if compressed.len as! u64 > ClickHouseNativeMaxFrameSize - 9 { return []; }
    var body: u8[>..] = [0x82];
    append_little_endian_u32(body, (compressed.len + 9) as! u32);
    append_little_endian_u32(body, payload.len as! u32);
    body.append(compressed);
    let hash = cityhash128(body);
    var frame: u8[>..] = [];
    append_little_endian_u64(frame, hash.low);
    append_little_endian_u64(frame, hash.high);
    frame.append(body);
    return frame;
}

// ClickHouseNativeCompressZstdFrame emits a checksummed native ZSTD frame.
// The ZSTD library is loaded only when this codec is used.
fn ClickHouseNativeCompressZstdFrame(payload: const u8[:]) -> u8[>..] {
    if payload.len as! u64 > ClickHouseNativeMaxFrameSize { return []; }
    var compressed: u8[>..] = [];
    if gotro_ch_zstd_compress(payload, compressed) != 1
        || compressed.len as! u64 > ClickHouseNativeMaxFrameSize - 9 { return []; }
    var body: u8[>..] = [0x90];
    append_little_endian_u32(body, (compressed.len + 9) as! u32);
    append_little_endian_u32(body, payload.len as! u32);
    body.append(compressed);
    let hash = cityhash128(body);
    var frame: u8[>..] = [];
    append_little_endian_u64(frame, hash.low);
    append_little_endian_u64(frame, hash.high);
    frame.append(body);
    return frame;
}

fn lz4_decompress_block(input: const u8[:], expected_length: u64) -> u8[>..], bool {
    if expected_length > ClickHouseNativeMaxFrameSize { return [], false; }
    var output:   u8[>..] = [];
    var input_at: i64     = 0;
    let expected = expected_length as! i64;
    while input_at < input.len {
        let token = input[input_at];
        input_at++;
        var literal_length = (token >> 4) as! i64;
        if literal_length == 15 {
            while true {
                if input_at >= input.len { return [], false; }
                let extra = input[input_at] as! i64;
                input_at++;
                literal_length += extra;
                if extra != 255 { break; }
                if literal_length > expected { return [], false; }
            }
        }
        if literal_length > input.len - input_at || literal_length > expected - output.len { return [], false; }
        output.append(input[input_at..input_at + literal_length]);
        input_at += literal_length;
        if input_at == input.len { return output, output.len == expected; }
        if input_at + 2 > input.len { return [], false; }
        var distance: u64 = input[input_at];
        distance |= (input[input_at + 1] as! u64) << 8;
        input_at += 2;
        if distance == 0 || distance > output.len as! u64 { return [], false; }

        var match_length = (token & 0x0F) as! i64;
        if match_length == 15 {
            while true {
                if input_at >= input.len { return [], false; }
                let extra = input[input_at] as! i64;
                input_at++;
                match_length += extra;
                if extra != 255 { break; }
                if match_length > expected { return [], false; }
            }
        }
        match_length += 4;
        if match_length > expected - output.len { return [], false; }
        for _ in match_length { output.push(output[output.len - (distance as! i64)]); }
    }
    return output, output.len == expected;
}

fn zstd_decompress_block(input: const u8[:], expected_length: u64) -> u8[>..], bool {
    if expected_length > ClickHouseNativeMaxFrameSize { return [], false; }
    var output: u8[>..] = [];
    if gotro_ch_zstd_decompress(input, expected_length, output) != 1 { return [], false; }
    return output, output.len as! u64 == expected_length;
}

// ClickHouse compressed frames carry CityHash128 of the 9-byte codec header
// plus payload, then the codec byte, compressed size, original size, and data.
fn ClickHouseNativeDecompressFrame(frame: const u8[:]) -> u8[>..], bool {
    if frame.len < 25 { return [], false; }
    let compressed_size = cityhash_read32(frame, 17) as! u64;
    let original_size = cityhash_read32(frame, 21) as! u64;
    if compressed_size < 9 || compressed_size > ClickHouseNativeMaxFrameSize
        || original_size > ClickHouseNativeMaxFrameSize
        || frame.len as! u64 != 16 + compressed_size { return [], false; }
    let hash = cityhash128(frame[16..]);
    if hash.low != cityhash_read64(frame, 0) || hash.high != cityhash_read64(frame, 8) { return [], false; }
    let payload = frame[25..];
    if frame[16] == 0x02 {
        if payload.len as! u64 != original_size { return [], false; }
        var output: u8[>..] = [];
        output.append(payload);
        return output, true;
    }
    if frame[16] == 0x82 { return lz4_decompress_block(payload, original_size); }
    if frame[16] == 0x90 { return zstd_decompress_block(payload, original_size); }
    return [], false;
}
