namespace W2Mail;

let MD5_SHIFT: u32[64] = [
    7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22,
    5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20,
    4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23,
    6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21,
];

let MD5_CONSTANT: u32[64] = [
    0xD76AA478, 0xE8C7B756, 0x242070DB, 0xC1BDCEEE, 0xF57C0FAF, 0x4787C62A, 0xA8304613, 0xFD469501,
    0x698098D8, 0x8B44F7AF, 0xFFFF5BB1, 0x895CD7BE, 0x6B901122, 0xFD987193, 0xA679438E, 0x49B40821,
    0xF61E2562, 0xC040B340, 0x265E5A51, 0xE9B6C7AA, 0xD62F105D, 0x02441453, 0xD8A1E681, 0xE7D3FBC8,
    0x21E1CDE6, 0xC33707D6, 0xF4D50D87, 0x455A14ED, 0xA9E3E905, 0xFCEFA3F8, 0x676F02D9, 0x8D2A4C8A,
    0xFFFA3942, 0x8771F681, 0x6D9D6122, 0xFDE5380C, 0xA4BEEA44, 0x4BDECFA9, 0xF6BB4B60, 0xBEBFBC70,
    0x289B7EC6, 0xEAA127FA, 0xD4EF3085, 0x04881D05, 0xD9D4D039, 0xE6DB99E5, 0x1FA27CF8, 0xC4AC5665,
    0xF4292244, 0x432AFF97, 0xAB9423A7, 0xFC93A039, 0x655B59C3, 0x8F0CCC92, 0xFFEFF47D, 0x85845DD1,
    0x6FA87E4F, 0xFE2CE6E0, 0xA3014314, 0x4E0811A1, 0xF7537E82, 0xBD3AF235, 0x2AD7D2BB, 0xEB86D391,
];

fn mail_md5_rotate(value: u32, amount: u32) -> u32 {
    return value << amount | value >> (32 - amount);
}

fn mail_md5(data: const u8[:]) -> u8[16] {
    var padded: u8[>..] = [];
    padded.append(data);
    padded.push(0x80);
    while padded.len % 64 != 56 { padded.push(0); }
    let bit_length = (data.len as! u64) * 8;
    for index in 8 { padded.push((bit_length >> (index * 8)) as! u8); }

    var state: u32[4] = [0x67452301, 0xEFCDAB89, 0x98BADCFE, 0x10325476];
    var block_offset = 0;
    while block_offset < padded.len {
        var words: u32[16] = [0; 16];
        for index in 16 {
            let offset = block_offset + index * 4;
            words[index] = padded[offset] | ((padded[offset + 1] as! u32) << 8) |
                           ((padded[offset + 2] as! u32) << 16) | ((padded[offset + 3] as! u32) << 24);
        }
        var a = state[0];
        var b = state[1];
        var c = state[2];
        var d = state[3];
        for round in 64 {
            var f: u32 = 0;
            var word_index = 0;
            if round < 16 {
                f = (b & c) | ((~b) & d);
                word_index = round;
            } else if round < 32 {
                f = (d & b) | ((~d) & c);
                word_index = (5 * round + 1) % 16;
            } else if round < 48 {
                f = b ^ c ^ d;
                word_index = (3 * round + 5) % 16;
            } else {
                f = c ^ (b | (~d));
                word_index = (7 * round) % 16;
            }
            let next = b + mail_md5_rotate(a + f + MD5_CONSTANT[round] + words[word_index], MD5_SHIFT[round]);
            a = d;
            d = c;
            c = b;
            b = next;
        }
        state[0] += a;
        state[1] += b;
        state[2] += c;
        state[3] += d;
        block_offset += 64;
    }

    var digest: u8[16] = [0; 16];
    for index in 4 {
        digest[index * 4] = state[index] as! u8;
        digest[index * 4 + 1] = (state[index] >> 8) as! u8;
        digest[index * 4 + 2] = (state[index] >> 16) as! u8;
        digest[index * 4 + 3] = (state[index] >> 24) as! u8;
    }
    return digest;
}

fn mail_md5_hex(data: const u8[:]) -> u8[>..] {
    let digest = mail_md5(data);
    let digits = "0123456789abcdef";
    var output: u8[>..] = [];
    for byte in digest {
        output.push(digits[(byte >> 4) as! i64]);
        output.push(digits[(byte & 15) as! i64]);
    }
    return output;
}

fn mail_hmac_md5(key: const u8[:], data: const u8[:]) -> u8[16] {
    var normalized_key: u8[64] = [0; 64];
    if key.len > 64 {
        let digest = mail_md5(key);
        for index in 16 { normalized_key[index] = digest[index]; }
    } else {
        for index in key.len { normalized_key[index] = key[index]; }
    }

    var inner: u8[>..] = [];
    var outer: u8[>..] = [];
    for index in 64 {
        inner.push(normalized_key[index] ^ 0x36);
        outer.push(normalized_key[index] ^ 0x5C);
    }
    inner.append(data);
    let inner_digest = mail_md5(inner);
    outer.append(inner_digest);
    return mail_md5(outer);
}

fn mail_hmac_md5_hex(key: const u8[:], data: const u8[:]) -> u8[>..] {
    let digest = mail_hmac_md5(key, data);
    let digits = "0123456789abcdef";
    var output: u8[>..] = [];
    for byte in digest {
        output.push(digits[(byte >> 4) as! i64]);
        output.push(digits[(byte & 15) as! i64]);
    }
    return output;
}

fn mail_cram_md5_response(username: const u8[:], password: const u8[:], challenge: const u8[:]) -> u8[>..] {
    var response: u8[>..] = str(username, " ");
    response.append(mail_hmac_md5_hex(password, challenge));
    return response;
}
