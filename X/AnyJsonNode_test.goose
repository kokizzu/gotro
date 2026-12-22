import std;
import A from "../A";
import B from "../B";
import binary;
import F from "../F";
import I from "../I";
import M from "../M";
import json;
import math;
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import S from "../S";
import X from "../X";

fn check_roundtrip(source: const u8[:]) {
    var nodes:   json::Node[>..] = [];
    var decoded: u8[>..]         = [];
    let node, error = json::parse(source, nodes, decoded);
    assert(error.len == 0 && node);
    let value, valid = X::AnyFromJsonNode(node);
    assert(valid);
    let expected, expected_valid = X::AnyFromJson(source);
    assert(expected_valid);
    let encoded, encoded_ok = X::AnyToJson(value);
    let expected_encoded, expected_encoded_ok = X::AnyToJson(expected);
    assert(encoded_ok && expected_encoded_ok && encoded == expected_encoded);
}

fn main() {
    check_roundtrip("null");
    check_roundtrip("true");
    check_roundtrip("false");
    check_roundtrip("-9223372036854775808");
    check_roundtrip("9223372036854775807");
    check_roundtrip("-17.125e2");
    check_roundtrip("\"escaped \\\"quote\\\" and \\u03bb\"");
    check_roundtrip("[]");
    check_roundtrip("{}");
    check_roundtrip("{\"name\":\"Ada\",\"items\":[null,true,-7,2.5,{\"nested\":[\"x\",\"y\"]}]}");
    check_roundtrip("{\"same\":1,\"same\":2}");

    var subtree_nodes:   json::Node[>..] = [];
    var subtree_decoded: u8[>..]         = [];
    let subtree_root, subtree_error = json::parse("{\"first\":{\"value\":\"one\"},\"second\":{\"value\":\"two\"}}", subtree_nodes, subtree_decoded);
    assert(subtree_error.len == 0 && subtree_root);
    let first_subtree_node = subtree_root.first;
    assert(first_subtree_node);
    let sibling_node = first_subtree_node.next;
    assert(sibling_node);
    let first_subtree, first_subtree_valid = X::AnyFromJsonNode(first_subtree_node);
    let first_subtree_count, first_subtree_is_map = X::AnyMapLen(first_subtree);
    let _, sibling_found = X::AnyMapGetString(first_subtree, "second");
    assert(first_subtree_valid && first_subtree_is_map && first_subtree_count == 1 && !sibling_found);

    var empty_nodes:   json::Node[>..] = [];
    var empty_decoded: u8[>..]         = [];
    let _, parse_error = json::parse("not JSON", empty_nodes, empty_decoded);
    assert(parse_error.len > 0);
    let invalid, invalid_ok = X::AnyFromJsonNode(null);
    assert(!invalid_ok && X::AnyKind(invalid) == X::AnyKindInvalid);

    var wide_nodes:   json::Node[>..] = [];
    var wide_decoded: u8[>..]         = [];
    let wide_node, wide_error = json::parse("18446744073709551615", wide_nodes, wide_decoded);
    assert(wide_error.len == 0 && wide_node);
    let wide_value, wide_valid = X::AnyFromJsonNode(wide_node);
    assert(wide_valid && X::AnyKind(wide_value) == X::AnyKindFloat);
    let wide_float, wide_float_ok = X::AnyAsFloat(wide_value);
    assert(wide_float_ok && wide_float == 18446744073709551615.0);

    var negative_zero_nodes:   json::Node[>..] = [];
    var negative_zero_decoded: u8[>..]         = [];
    let negative_zero_node, negative_zero_error = json::parse("-0", negative_zero_nodes, negative_zero_decoded);
    assert(negative_zero_error.len == 0 && negative_zero_node);
    let negative_zero, negative_zero_valid = X::AnyFromJsonNode(negative_zero_node);
    let negative_zero_uint, negative_zero_uint_ok = X::AnyAsUInt(negative_zero);
    assert(negative_zero_valid && negative_zero_uint_ok && negative_zero_uint == 0);

    var nested_limit: u8[>..] = [];
    for _ in 64 { nested_limit.push('['); }
    nested_limit.push('0');
    for _ in 64 { nested_limit.push(']'); }
    var nested_limit_nodes:   json::Node[>..] = [];
    var nested_limit_decoded: u8[>..]         = [];
    let nested_limit_node, nested_limit_error = json::parse(nested_limit, nested_limit_nodes, nested_limit_decoded);
    assert(nested_limit_error.len == 0 && nested_limit_node);
    let _, nested_limit_valid = X::AnyFromJsonNode(nested_limit_node);
    assert(nested_limit_valid);

    var too_deep: u8[>..] = [];
    for _ in 65 { too_deep.push('['); }
    too_deep.push('0');
    for _ in 65 { too_deep.push(']'); }
    var too_deep_nodes:   json::Node[>..] = [];
    var too_deep_decoded: u8[>..]         = [];
    let too_deep_node, too_deep_error = json::parse(too_deep, too_deep_nodes, too_deep_decoded);
    assert(too_deep_error.len == 0 && too_deep_node);
    let _, too_deep_valid = X::AnyFromJsonNode(too_deep_node);
    assert(!too_deep_valid);

    print("Goose JSON node to X::Any conversion tests: ok");
}
