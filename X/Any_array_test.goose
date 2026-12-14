import std;
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import S from "../S";
import X from "../X";

fn assert_any_array_item(values: X::AnyArray&, index: i64, expected: X::Any&) {
    let actual, valid = X::AnyArrayAt(values, index);
    assert(valid && X::AnyMessagePack(actual) == X::AnyMessagePack(expected));
}

fn main() {
    var values = X::AnyArray { .. };
    let null_value = X::AnyNull();
    let true_value = X::AnyBool(true);
    let false_value = X::AnyBool(false);
    let signed_value = X::AnyInt(-9223372036854775808);
    let unsigned_value = X::AnyUInt(18446744073709551615);
    let float_value = X::AnyFloat(12.5);
    let string_value = X::AnyString("hello 世界");
    let empty_string_value = X::AnyString("");
    let binary_value = X::AnyBinary("\x00\xFFpayload");
    let compound_value, compound_valid = X::AnyFromMsgp("\x92\x01\xC3");
    let extension_value = X::AnyExtension(2, "\xAA\xBB");
    let float32_value, float32_valid = X::AnyFromMsgp("\xCA\x3F\x80\x00\x00");
    assert(compound_valid && float32_valid);
    let positive_signed_value = X::AnyInt(0);

    assert(X::AnyArrayPush(values, null_value));
    assert(X::AnyArrayPush(values, true_value));
    assert(X::AnyArrayPush(values, signed_value));
    assert(X::AnyArrayPush(values, string_value));
    assert(X::AnyArrayPush(values, false_value));
    assert(X::AnyArrayPush(values, binary_value));
    assert(X::AnyArrayPush(values, unsigned_value));
    assert(X::AnyArrayPush(values, float_value));
    assert(X::AnyArrayPush(values, compound_value));
    assert(X::AnyArrayPush(values, extension_value));
    assert(X::AnyArrayPush(values, float32_value));
    assert(X::AnyArrayPush(values, empty_string_value));
    assert(X::AnyArrayPush(values, positive_signed_value));
    assert(X::AnyArrayLen(values) == 13);

    assert_any_array_item(values, 0, null_value);
    assert_any_array_item(values, 1, true_value);
    assert_any_array_item(values, 2, signed_value);
    assert_any_array_item(values, 3, string_value);
    assert_any_array_item(values, 4, false_value);
    assert_any_array_item(values, 5, binary_value);
    assert_any_array_item(values, 6, unsigned_value);
    assert_any_array_item(values, 7, float_value);
    assert_any_array_item(values, 8, compound_value);
    assert_any_array_item(values, 9, extension_value);
    assert_any_array_item(values, 10, float32_value);
    assert_any_array_item(values, 11, empty_string_value);
    let positive_signed, positive_signed_valid = X::AnyArrayAt(values, 12);
    assert(positive_signed_valid && positive_signed.kind == X::AnyTag.Int);

    var from_a_x = A::X { .. };
    assert(X::AnyArrayPush(from_a_x, positive_signed_value));
    assert(X::AnyArrayLen(from_a_x) == 1);
    let from_a_item, from_a_item_valid = X::AnyArrayAt(from_a_x, 0);
    assert(from_a_item_valid && from_a_item.kind == X::AnyTag.Int);
    var from_x_alias = X::AnyArray { .. };
    assert(A::XPushInt(from_x_alias, -8));
    assert(A::XLen(from_x_alias) == 1);

    let invalid_value = X::AnyInvalid();
    assert(!X::AnyArrayPush(values, invalid_value) && X::AnyArrayLen(values) == 13);
    let _, before_start_valid = X::AnyArrayAt(values, -1);
    let _, after_end_valid = X::AnyArrayAt(values, 13);
    assert(!before_start_valid && !after_end_valid);

    var mutated = X::AnyArray { .. };
    let mutation_one = X::AnyInt(1);
    let mutation_text = X::AnyString("old");
    let mutation_binary = X::AnyBinary("\x00\xFF");
    let mutation_four = X::AnyUInt(4);
    assert(X::AnyArrayPush(mutated, mutation_one));
    assert(X::AnyArrayPush(mutated, mutation_text));
    assert(X::AnyArrayPush(mutated, mutation_binary));
    assert(X::AnyArrayPush(mutated, mutation_four));

    let replacement_text = X::AnyString("a much longer replacement");
    assert(X::AnyArraySet(mutated, 1, replacement_text));
    let inserted_float = X::AnyFloat(2.5);
    assert(X::AnyArrayInsert(mutated, 2, inserted_float));
    assert(X::AnyArrayLen(mutated) == 5);
    assert_any_array_item(mutated, 0, mutation_one);
    assert_any_array_item(mutated, 1, replacement_text);
    assert_any_array_item(mutated, 2, inserted_float);
    assert_any_array_item(mutated, 3, mutation_binary);
    assert_any_array_item(mutated, 4, mutation_four);

    let removed_binary, removed_binary_ok = X::AnyArrayRemove(mutated, 3);
    assert(removed_binary_ok && X::AnyMessagePack(removed_binary) == X::AnyMessagePack(mutation_binary));
    let popped_four, popped_four_ok = X::AnyArrayPop(mutated);
    assert(popped_four_ok && X::AnyMessagePack(popped_four) == X::AnyMessagePack(mutation_four));
    assert(X::AnyArrayLen(mutated) == 3);
    assert_any_array_item(mutated, 0, mutation_one);
    assert_any_array_item(mutated, 1, replacement_text);
    assert_any_array_item(mutated, 2, inserted_float);

    assert(!X::AnyArraySet(mutated, 3, mutation_one));
    assert(!X::AnyArrayInsert(mutated, -1, mutation_one));
    let _, invalid_remove_ok = X::AnyArrayRemove(mutated, -1);
    assert(!invalid_remove_ok && X::AnyArrayLen(mutated) == 3);
    var empty_mutated = X::AnyArray { .. };
    let _, empty_pop_ok = X::AnyArrayPop(empty_mutated);
    assert(!empty_pop_ok && X::AnyArrayLen(empty_mutated) == 0);

    let encoded = X::AnyArrayToMsgp(values);
    assert(A::ToMsgp(values) == encoded);
    let checked_encoded, checked_encoded_ok = X::AnyArrayToMsgpChecked(values);
    assert(checked_encoded_ok && checked_encoded == encoded);
    var decoded = X::AnyArray { .. };
    let decoded_valid = X::AnyArrayFromMsgp(decoded, encoded);
    assert(decoded_valid && X::AnyArrayLen(decoded) == 13);
    for index in 13 {
        let original, original_valid = X::AnyArrayAt(values, index);
        let roundtrip, roundtrip_valid = X::AnyArrayAt(decoded, index);
        assert(original_valid && roundtrip_valid);
        assert(X::AnyMessagePack(original) == X::AnyMessagePack(roundtrip));
    }
    assert(!X::AnyArrayFromMsgp(decoded, "\x01") && X::AnyArrayLen(decoded) == 13);
    assert(!X::AnyArrayFromMsgp(decoded, "\x91\xC1") && X::AnyArrayLen(decoded) == 13);
    var empty = X::AnyArray { .. };
    assert(X::AnyArrayFromMsgp(empty, "\x90") && X::AnyArrayLen(empty) == 0);
    assert(X::AnyArrayToMsgp(empty) == "\x90");
    let checked_empty_msgp, checked_empty_msgp_ok = X::AnyArrayToMsgpChecked(empty);
    assert(checked_empty_msgp_ok && checked_empty_msgp == "\x90");

    var json_values = X::AnyArray { .. };
    let json_text_value = X::AnyString("array");
    let json_number_value = X::AnyInt(8);
    let json_bool_value = X::AnyBool(false);
    assert(X::AnyArrayPush(json_values, json_text_value));
    assert(X::AnyArrayPush(json_values, json_number_value));
    assert(X::AnyArrayPush(json_values, json_bool_value));
    let json_text, json_valid = X::AnyArrayToJson(json_values);
    assert(json_valid && json_text == "[\"array\",8,false]");
    var from_json = X::AnyArray { .. };
    assert(X::AnyArrayFromJson(from_json, json_text));
    assert(X::AnyArrayToMsgp(from_json) == X::AnyArrayToMsgp(json_values));
    assert(!X::AnyArrayFromJson(from_json, "{}") && X::AnyArrayLen(from_json) == 3);

    var large = X::AnyArray { .. };
    for index in 1000000 {
        let item = X::AnyInt(index);
        assert(X::AnyArrayPush(large, item));
    }
    assert(X::AnyArrayLen(large) == 1000000);
    let first, first_valid = X::AnyArrayAt(large, 0);
    let last, last_valid = X::AnyArrayAt(large, 999999);
    assert(first_valid && first.kind == X::AnyTag.Int && X::ToI(first) == 0);
    assert(last_valid && last.kind == X::AnyTag.Int && X::ToI(last) == 999999);
    let index_bytes = bytes_of(large.items).len;
    let payload_bytes = bytes_of(large.payloads).len;
    assert(index_bytes == 9000000 && payload_bytes == 0);
    print("Goose AnyArray 1M Int storage: ", index_bytes, " index bytes + ", payload_bytes, " payload bytes = ", index_bytes + payload_bytes, " bytes");

    var malformed = X::AnyArray { .. };
    malformed.items.push(A::XItem.String { start: 1, end: 0 });
    let _, malformed_range_valid = X::AnyArrayAt(malformed, 0);
    assert(!malformed_range_valid);
    let _, malformed_msgp_valid = X::AnyArrayToMsgpChecked(malformed);
    assert(!malformed_msgp_valid);
    let _, malformed_json_valid = X::AnyArrayToJson(malformed);
    assert(!malformed_json_valid);
    malformed.items[0] = A::XItem.Binary { start: 0, end: 1 };
    let _, out_of_bounds_range_valid = X::AnyArrayAt(malformed, 0);
    assert(!out_of_bounds_range_valid);
    malformed.payloads.push(0xC1);
    malformed.items[0] = A::XItem.MessagePack { start: 0, end: 1 };
    let _, malformed_raw_msgp_valid = X::AnyArrayToMsgpChecked(malformed);
    assert(!malformed_raw_msgp_valid);
    print("Gotro Goose X AnyArray tests: ok");
}
