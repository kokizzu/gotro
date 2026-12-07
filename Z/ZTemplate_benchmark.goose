import dictionary;
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import L from "../L";
import M from "../M";
import S from "../S";
import X from "../X";
import Z from "../Z";
import hash from "github.com/kaitk/goose-hash@v0.0.4";

const ZBenchmarkIterations: i64 = 100000;

fn measure<V>(
    label:    const u8[:],
    chain:    Z::TemplateChain&,
    values:   dictionary<const u8[:], V>&,
    expected: const u8[:],
) {
    let first = Z::Str(chain, values);
    assert(first == expected);
    let expected_len = expected.len;

    for sample in 5 {
        var checksum = 0;
        let start = time_ns();
        for _ in ZBenchmarkIterations {
            let rendered = Z::Str(chain, values);
            checksum += rendered.len;
        }
        let elapsed_ns = time_ns() - start;
        assert(checksum == expected_len * ZBenchmarkIterations);
        print(str(label, " sample ", sample + 1, " elapsed_ns ", elapsed_ns));
    }
}

fn main() {
    let keys = [
        "k0", "k1", "k2", "k3", "k4", "k5", "k6", "k7",
        "k8", "k9", "k10", "k11", "k12", "k13", "k14", "k15",
        "k16", "k17", "k18", "k19", "k20", "k21", "k22", "k23",
        "k24", "k25", "k26", "k27", "k28", "k29", "k30", "k31",
    ];
    let template = L::ReadFile("Z/z_template_benchmark_32.html");
    var expected: u8[>..] = [];
    var values = dictionary<const u8[:], const u8[:]> {};
    for index in keys.len {
        let key = keys[index];
        values.insert(key, "v");
        expected.append("v");
        expected.push('|');
    }
    expected.push('\n');

    let memory_chain = Z::FromString(template);
    measure("Goose JIT memory", memory_chain, values, expected);

    let path = "Z/z_template_benchmark_32.html";
    let no_refresh_chain, no_refresh_ok = Z::ParseFile(false, false, path);
    let auto_refresh_chain, auto_refresh_ok = Z::ParseFile(true, false, path);
    assert(no_refresh_ok && auto_refresh_ok);
    measure("Goose JIT file no-refresh", no_refresh_chain, values, expected);
    measure("Goose JIT file auto-refresh", auto_refresh_chain, values, expected);
}
