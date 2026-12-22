import std;
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import S from "../S";
import X from ".";

fn main() {
    let json_map, json_valid = X::AnyStringMapFromJson("{\"signed\":-7,\"whole\":9,\"wide\":9007199254740993,\"beyond_u64\":18446744073709551616,\"fraction\":1.25,\"text\":\"123\"}");
    assert(json_valid && X::AnyKind(json_map) == X::AnyKindMap);
    for key in ["signed", "whole", "wide", "beyond_u64", "fraction"] {
        let value, found = X::AnyMapGetString(json_map, key);
        let number, number_valid = X::AnyAsFloat(value);
        assert(found && number_valid && X::AnyKind(value) == X::AnyKindFloat);
        if key == "signed" { assert(number == -7.0); }
        else if key == "whole" { assert(number == 9.0); }
        else if key == "wide" { assert(number == 9007199254740992.0); }
        else if key == "beyond_u64" { assert(number == 18446744073709551616.0); }
        else { assert(number == 1.25); }
    }
    let text_value, text_found = X::AnyMapGetString(json_map, "text");
    let text, text_valid = X::AnyAsString(text_value);
    assert(text_found && text_valid && text == "123");

    let json_null, json_null_valid = X::AnyStringMapFromJson("null");
    assert(json_null_valid && X::AnyIsNull(json_null));
    let empty_json_map, empty_json_valid = X::AnyStringMapFromJson("{}");
    let empty_json_len, empty_json_len_valid = X::AnyMapLen(empty_json_map);
    assert(empty_json_valid && empty_json_len_valid && empty_json_len == 0);
    let _, wrong_json_root = X::AnyStringMapFromJson("[]");
    let _, malformed_json = X::AnyStringMapFromJson("{");
    let _, overflowing_json = X::AnyStringMapFromJson("{\"n\":1e400}");
    assert(!wrong_json_root && !malformed_json && !overflowing_json);

    let msgp_source = "\x84\xC4\x01k\x01\xC0\x02\xA1x\x01\xA1x\x02\x00";
    var msgp_source_mutable: u8[>..] = msgp_source;
    let msgp_map, msgp_valid = X::AnyStringMapFromMsgp(msgp_source_mutable);
    msgp_source_mutable[3] = 'z';
    assert(msgp_valid && X::AnyKind(msgp_map) == X::AnyKindMap);
    let binary_value, binary_found = X::AnyMapGetString(msgp_map, "k");
    let binary_number, binary_number_valid = X::AnyAsInt(binary_value);
    let nil_key_value, nil_key_found = X::AnyMapGetString(msgp_map, "");
    let nil_key_number, nil_key_number_valid = X::AnyAsInt(nil_key_value);
    let duplicate_value, duplicate_found = X::AnyMapGetString(msgp_map, "x");
    let duplicate_number, duplicate_number_valid = X::AnyAsInt(duplicate_value);
    assert(binary_found && binary_number_valid && binary_number == 1);
    assert(nil_key_found && nil_key_number_valid && nil_key_number == 2);
    assert(duplicate_found && duplicate_number_valid && duplicate_number == 2);

    let folded_map, folded_map_valid = X::AnyMapFromJson("{\"id\":3,\"ID\":4}");
    let folded_value, folded_found = X::x_any_map_get_string_case_insensitive_except(folded_map, "id", []);
    let folded_number, folded_number_valid = X::AnyAsInt(folded_value);
    assert(folded_map_valid && folded_found && folded_number_valid && folded_number == 4);
    let excluded_map, excluded_map_valid = X::AnyMapFromJson("{\"ID\":5,\"id\":6}");
    let excluded_value, excluded_found = X::x_any_map_get_string_case_insensitive_except(excluded_map, "ID", ["id"]);
    let excluded_number, excluded_number_valid = X::AnyAsInt(excluded_value);
    assert(excluded_map_valid && excluded_found && excluded_number_valid && excluded_number == 5);
    let unicode_folded_map, unicode_folded_map_valid = X::AnyMapFromJson("{\"Σ\":7}");
    let unicode_folded_value, unicode_folded_found = X::x_any_map_get_string_case_insensitive_except(unicode_folded_map, "ς", []);
    let unicode_folded_number, unicode_folded_number_valid = X::AnyAsInt(unicode_folded_value);
    assert(unicode_folded_map_valid && unicode_folded_found && unicode_folded_number_valid && unicode_folded_number == 7);

    let nil_map, nil_map_valid = X::AnyStringMapFromMsgp("\xC0");
    assert(nil_map_valid && X::AnyIsNull(nil_map));
    let empty_msgp_map, empty_msgp_valid = X::AnyStringMapFromMsgp("\x80");
    let empty_msgp_len, empty_msgp_len_valid = X::AnyMapLen(empty_msgp_map);
    assert(empty_msgp_valid && empty_msgp_len_valid && empty_msgp_len == 0);
    let _, wrong_msgp_root = X::AnyStringMapFromMsgp("\x91\x01");
    let _, wrong_msgp_key = X::AnyStringMapFromMsgp("\x81\x01\x00");
    let _, malformed_msgp = X::AnyStringMapFromMsgp("\x81");
    assert(!wrong_msgp_root && !wrong_msgp_key && !malformed_msgp);
    let generic_msgp, generic_msgp_ok = X::AnyFromMsgp(msgp_source);
    assert(generic_msgp_ok && X::AnyKind(generic_msgp) == X::AnyKindMap);
    let generic_json_integer, generic_json_valid = X::AnyFromJson("-7");
    assert(generic_json_valid && X::AnyKind(generic_json_integer) == X::AnyKindInt);
    let generic_map_integer, generic_map_valid = X::AnyMapFromJson("{\"n\":7}");
    let generic_map_number, generic_map_number_found = X::AnyMapGetString(generic_map_integer, "n");
    assert(generic_map_valid && generic_map_number_found && X::AnyKind(generic_map_number) == X::AnyKindUInt);
    let integer_key_map, integer_key_map_valid = X::AnyMapFromMsgp("\x81\x01\x02");
    let integer_key_value, integer_key_found = X::AnyMapGetInt(integer_key_map, 1);
    let integer_key_number, integer_key_number_valid = X::AnyAsInt(integer_key_value);
    assert(integer_key_map_valid && integer_key_found && integer_key_number_valid && integer_key_number == 2);
    let generic_map_with_trailing, generic_map_with_trailing_ok = X::AnyMapFromMsgp("\x80\x00");
    assert(generic_map_with_trailing_ok && X::AnyKind(generic_map_with_trailing) == X::AnyKindMap && X::AnyToMsgp(generic_map_with_trailing) == "\x80");

    let alias_json_map, alias_json_map_ok = X::JsonAsMap("{\"n\":1}");
    let alias_json_value, alias_json_found = X::AnyMapGetString(alias_json_map, "n");
    let alias_json_number, alias_json_number_ok = X::AnyAsFloat(alias_json_value);
    assert(alias_json_map_ok && alias_json_found && alias_json_number_ok && alias_json_number == 1.0);
    let alias_json_to_map = X::JsonToMap("{\"n\":2}");
    let alias_json_to_value, alias_json_to_found = X::AnyMapGetString(alias_json_to_map, "n");
    let alias_json_to_number, alias_json_to_number_ok = X::AnyAsFloat(alias_json_to_value);
    assert(alias_json_to_found && alias_json_to_number_ok && alias_json_to_number == 2.0);
    let alias_json_null, alias_json_null_ok = X::JsonAsMap("null");
    assert(alias_json_null_ok && X::AnyIsNull(alias_json_null));
    let _, alias_json_wrong_root = X::JsonAsMap("[]");
    assert(!alias_json_wrong_root);
    let alias_json_empty = X::JsonToMap("{");
    let alias_json_empty_len, alias_json_empty_ok = X::AnyMapLen(alias_json_empty);
    assert(alias_json_empty_ok && alias_json_empty_len == 0);

    let alias_msgp_map, alias_msgp_map_ok = X::MsgpAsMap("\x81\xA1x\x01");
    let alias_msgp_value, alias_msgp_found = X::AnyMapGetString(alias_msgp_map, "x");
    let alias_msgp_number, alias_msgp_number_ok = X::AnyAsInt(alias_msgp_value);
    assert(alias_msgp_map_ok && alias_msgp_found && alias_msgp_number_ok && alias_msgp_number == 1);
    let alias_msgp_to_map = X::MsgpToMap("\x81\xA1x\x03");
    let alias_msgp_to_value, alias_msgp_to_found = X::AnyMapGetString(alias_msgp_to_map, "x");
    let alias_msgp_to_number, alias_msgp_to_number_ok = X::AnyAsInt(alias_msgp_to_value);
    assert(alias_msgp_to_found && alias_msgp_to_number_ok && alias_msgp_to_number == 3);
    let alias_msgp_null, alias_msgp_null_ok = X::MsgpAsMap("\xC0");
    assert(alias_msgp_null_ok && X::AnyIsNull(alias_msgp_null));
    let _, alias_msgp_wrong_root = X::MsgpAsMap("\x91\x01");
    assert(!alias_msgp_wrong_root);
    let alias_msgp_empty = X::MsgpToMap("\x81");
    let alias_msgp_empty_len, alias_msgp_empty_ok = X::AnyMapLen(alias_msgp_empty);
    assert(alias_msgp_empty_ok && alias_msgp_empty_len == 0);
}
