import std;
import A from "../A";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import S from "../S";

fn main() {
    assert(S::XXH3("") == 0x2d06800538d394c2);
    assert(S::XXH3("alpha") == 0xbe6903b5f625ab5a);

    let lengths: i64[31] = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 32, 33, 64, 65, 96, 97, 128, 129, 240, 241, 1024, 1025, 2048, 4097];
    let expected: u64[31] = [
        0xe12ef9d2eb86ceeb, 0x08130b77ddef5807, 0xebce9b7632ae733b,
        0x988b7b9033ac4622, 0x59b68387649283c1, 0xc7de39ae11689bef,
        0x23dad96362ed7fbe, 0x16f217ea16232297, 0x17d143e7f447850a,
        0x3b719c60f0a04081, 0x817b3c5eaa07436b, 0x46878d25c61dfc0f,
        0xa2323352b4f9bd24, 0x4b83b0c51c543525, 0xdfe323395ece706f,
        0xeb5aeb9a32450f6a,
        0x6d458e1fff494078, 0xbfd49bed2d1502eb, 0xeaaad53957a947fc,
        0xc82013245d8f2587, 0x8810a33c748c6017, 0xd384b43b482e2615,
        0xfa1c82bae72a1d59, 0xce22cae9106851df, 0x7d4fc663f5958d40,
        0xa5a910b2d7e065b0, 0xb6515f490cdd4ce5, 0x546f61a5b0b850c1,
        0xa58696e72de6df58, 0x97ca16b9cb0322d1, 0x05d06d86f32c2aba,
    ];
    for vector_index in lengths.len {
        let length = lengths[vector_index];
        var input: u8[>..] = [];
        for index in length { input.push(((index + 1) % 251) as! u8); }
        let actual = S::XXH3(input);
        if actual != expected[vector_index] {
            print(S::ZI(length));
            print(S::ZU(actual));
            print(S::ZU(expected[vector_index]));
            assert(false);
        }
    }
    print("Gotro Goose S XXH3 vectors: ok");
}
