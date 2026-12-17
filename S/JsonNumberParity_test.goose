import std;
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import json;
import L from "../L";
import M from "../M";
import X from "../X";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import S from "../S";

fn main() {
    let text = L::ReadFile("S/testdata/json_number_parity.json");
    var tree = S::JsonTree { .. };
    assert(S::JsonParseTree(tree, text));
    let got, got_ok = S::JsonTreeNumberTokens(tree);
    assert(got_ok);
    let want = A::StringListFrom([
        "0",
        "-9223372036854775808",
        "9223372036854775807",
        "18446744073709551615",
        "18446744073709551616",
        "1.2300",
        "1e+03",
        "-0",
        "0.0000000000000000000001",
    ]);
    assert(A::StringListLen(got) == A::StringListLen(want));
    for index in A::StringListLen(want) {
        assert(A::StringListAt(got, index) == A::StringListAt(want, index));
    }
    let _, too_large_msgp_ok = S::JsonTreeToMsgp(tree);
    assert(!too_large_msgp_ok);

    var max_uint_tree = S::JsonTree { .. };
    assert(S::JsonParseTree(max_uint_tree, "{\"value\":18446744073709551615}"));
    let max_uint_msgp, max_uint_msgp_ok = S::JsonTreeToMsgp(max_uint_tree);
    let max_uint_msgp_tree, max_uint_msgp_tree_ok = S::MsgpDecodeTree(max_uint_msgp);
    let max_uint_root, max_uint_root_ok = S::MsgpTreeRoot(max_uint_msgp_tree);
    let max_uint_value, max_uint_value_ok = S::MsgpTreeMapValue(max_uint_msgp_tree, max_uint_root, "value");
    let max_uint, max_uint_ok = S::MsgpTreeAsUInt(max_uint_msgp_tree, max_uint_value);
    assert(max_uint_msgp_ok && max_uint_msgp_tree_ok && max_uint_root_ok);
    assert(max_uint_value_ok && max_uint_ok && max_uint == 18446744073709551615);
}
