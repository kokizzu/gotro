import std;
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import S from "../S";
import X from ".";

fn main() {
    let json_values, json_valid = X::AnyDynamicArrayFromJson("[-7,9,9007199254740993,18446744073709551616,1.25,\"123\"]");
    assert(json_valid && X::AnyKind(json_values) == X::AnyKindArray && X::AnyArrayLen(json_values) == 6);
    for index in 5 {
        let value, found = X::AnyArrayAt(json_values, index);
        let number, number_valid = X::AnyAsFloat(value);
        assert(found && number_valid && X::AnyKind(value) == X::AnyKindFloat);
        if index == 0 { assert(number == -7.0); }
        else if index == 1 { assert(number == 9.0); }
        else if index == 2 { assert(number == 9007199254740992.0); }
        else if index == 3 { assert(number == 18446744073709551616.0); }
        else { assert(number == 1.25); }
    }
    let json_text, json_text_found = X::AnyArrayAt(json_values, 5);
    let json_text_value, json_text_valid = X::AnyAsString(json_text);
    assert(json_text_found && json_text_valid && json_text_value == "123");

    let json_null, json_null_valid = X::AnyDynamicArrayFromJson("null");
    let json_empty, json_empty_valid = X::AnyDynamicArrayFromJson("[]");
    assert(json_null_valid && X::AnyIsNull(json_null));
    assert(json_empty_valid && X::AnyKind(json_empty) == X::AnyKindArray && X::AnyArrayLen(json_empty) == 0);
    let _, wrong_json_root = X::AnyDynamicArrayFromJson("{}");
    let _, malformed_json = X::AnyDynamicArrayFromJson("[");
    let _, overflowing_json = X::AnyDynamicArrayFromJson("[1e400]");
    assert(!wrong_json_root && !malformed_json && !overflowing_json);
    let generic_json, generic_json_valid = X::AnyFromJson("[9]");
    let generic_json_item, generic_json_item_found = X::AnyArrayAt(generic_json, 0);
    assert(generic_json_valid && generic_json_item_found && X::AnyKind(generic_json_item) == X::AnyKindUInt);

    var msgp_source: u8[>..] = "\x95\xFF\x09\xCB\x3F\xF8\x00\x00\x00\x00\x00\x00\xA1x\xC0\x00";
    let msgp_values, msgp_valid = X::AnyDynamicArrayFromMsgp(msgp_source);
    assert(msgp_valid && X::AnyKind(msgp_values) == X::AnyKindArray && X::AnyArrayLen(msgp_values) == 5);
    msgp_source[12] = 'z';
    let negative, negative_found = X::AnyArrayAt(msgp_values, 0);
    let negative_number, negative_valid = X::AnyAsInt(negative);
    let positive, positive_found = X::AnyArrayAt(msgp_values, 1);
    let positive_number, positive_valid = X::AnyAsInt(positive);
    let floating, floating_found = X::AnyArrayAt(msgp_values, 2);
    let float_number, float_valid = X::AnyAsFloat(floating);
    let string_value, string_found = X::AnyArrayAt(msgp_values, 3);
    let string_text, string_valid = X::AnyAsString(string_value);
    let nil_value, nil_found = X::AnyArrayAt(msgp_values, 4);
    assert(negative_found && negative_valid && negative_number == -1);
    assert(positive_found && positive_valid && positive_number == 9);
    assert(floating_found && float_valid && float_number == 1.5);
    assert(string_found && string_valid && string_text == "x");
    assert(nil_found && X::AnyIsNull(nil_value));
    let msgp_nil, msgp_nil_valid = X::AnyDynamicArrayFromMsgp("\xC0");
    let msgp_empty, msgp_empty_valid = X::AnyDynamicArrayFromMsgp("\x90");
    assert(msgp_nil_valid && X::AnyIsNull(msgp_nil));
    assert(msgp_empty_valid && X::AnyArrayLen(msgp_empty) == 0);
    let _, wrong_msgp_root = X::AnyDynamicArrayFromMsgp("\x80");
    let _, malformed_msgp = X::AnyDynamicArrayFromMsgp("\x92\x01");
    assert(!wrong_msgp_root && !malformed_msgp);
    let generic_msgp, generic_msgp_ok = X::AnyFromMsgp("\x90\x00");
    assert(generic_msgp_ok && X::AnyKind(generic_msgp) == X::AnyKindArray && X::AnyToMsgp(generic_msgp) == "\x90");
    var packed_values = X::AnyArray { .. };
    assert(X::AnyArrayFromJson(packed_values, "[9]") && X::AnyArrayLen(packed_values) == 1);
    let packed_number, packed_number_found = X::AnyArrayAt(packed_values, 0);
    assert(packed_number_found && X::AnyKind(packed_number) == X::AnyKindUInt);
    assert(!X::AnyArrayFromMsgp(packed_values, "\x90\x00") && X::AnyArrayLen(packed_values) == 1);

    let alias_json_array, alias_json_array_ok = X::JsonAsArr("[1]");
    let alias_json_array_len, alias_json_len_ok = X::AnyArrayLen(alias_json_array);
    assert(alias_json_array_ok && alias_json_len_ok && alias_json_array_len == 1);
    let alias_json_to_array = X::JsonToArr("[1]");
    let alias_json_to_len, alias_json_to_len_ok = X::AnyArrayLen(alias_json_to_array);
    assert(alias_json_to_len_ok && alias_json_to_len == 1);
    let alias_json_null, alias_json_null_ok = X::JsonAsArr("null");
    assert(alias_json_null_ok && X::AnyIsNull(alias_json_null));
    let _, alias_json_wrong_root = X::JsonAsArr("{}");
    assert(!alias_json_wrong_root);
    let alias_json_empty = X::JsonToArr("[");
    let alias_json_empty_len, alias_json_empty_ok = X::AnyArrayLen(alias_json_empty);
    assert(alias_json_empty_ok && alias_json_empty_len == 0);

    let alias_msgp_array, alias_msgp_array_ok = X::MsgpAsArr("\x91\x01");
    let alias_msgp_array_len, alias_msgp_len_ok = X::AnyArrayLen(alias_msgp_array);
    assert(alias_msgp_array_ok && alias_msgp_len_ok && alias_msgp_array_len == 1);
    let alias_msgp_to_array = X::MsgpToArr("\x91\x01");
    let alias_msgp_to_len, alias_msgp_to_len_ok = X::AnyArrayLen(alias_msgp_to_array);
    assert(alias_msgp_to_len_ok && alias_msgp_to_len == 1);
    let alias_msgp_null, alias_msgp_null_ok = X::MsgpAsArr("\xC0");
    assert(alias_msgp_null_ok && X::AnyIsNull(alias_msgp_null));
    let _, alias_msgp_wrong_root = X::MsgpAsArr("\x80");
    assert(!alias_msgp_wrong_root);
    let alias_msgp_empty = X::MsgpToArr("\x92\x01");
    let alias_msgp_empty_len, alias_msgp_empty_ok = X::AnyArrayLen(alias_msgp_empty);
    assert(alias_msgp_empty_ok && alias_msgp_empty_len == 0);
}
