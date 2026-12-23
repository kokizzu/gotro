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

fn assert_any_array_matches(actual: X::AnyArray&, expected: X::AnyArray&) {
    assert(X::AnyArrayLen(actual) == X::AnyArrayLen(expected));
    for index in X::AnyArrayLen(expected) {
        let actual_item, actual_valid = X::AnyArrayAt(actual, index);
        let expected_item, expected_valid = X::AnyArrayAt(expected, index);
        assert(actual_valid && expected_valid);
        assert(X::AnyMessagePack(actual_item) == X::AnyMessagePack(expected_item));
    }
}

fn assert_msx_item(values: A::MSX&, index: i64, expected: X::Any&) {
    let actual, valid = X::MSXAt(values, index);
    assert(valid && X::AnyMessagePack(actual) == X::AnyMessagePack(expected));
}

fn assert_msx_matches_array(values: A::MSX&, expected: X::AnyArray&) {
    assert(X::MSXLen(values) == X::AnyArrayLen(expected));
    for index in X::AnyArrayLen(expected) {
        let actual, actual_valid = X::MSXAt(values, index);
        let wanted, wanted_valid = X::AnyArrayAt(expected, index);
        assert(actual_valid && wanted_valid);
        assert(X::AnyMessagePack(actual) == X::AnyMessagePack(wanted));
    }
}

fn assert_msx_json_matches_array(values: A::MSX&, expected: X::AnyArray&) {
    let actual_json, actual_valid = X::MSXToJson(values);
    let expected_json, expected_valid = X::AnyArrayToJson(expected);
    assert(actual_valid && expected_valid && actual_json == expected_json);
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

    var scalar_set = X::AnyArray { .. };
    let scalar_set_left = X::AnyString("left payload");
    let scalar_set_null = X::AnyNull();
    let scalar_set_right = X::AnyBinary("right\x00payload");
    assert(X::AnyArrayPush(scalar_set, scalar_set_left));
    assert(X::AnyArrayPush(scalar_set, scalar_set_null));
    assert(X::AnyArrayPush(scalar_set, scalar_set_right));
    let scalar_set_replacement = X::AnyFloat(7.5);
    assert(X::AnyArraySet(scalar_set, 1, scalar_set_replacement));
    assert(X::AnyArrayLen(scalar_set) == 3);
    assert_any_array_item(scalar_set, 0, scalar_set_left);
    assert_any_array_item(scalar_set, 1, scalar_set_replacement);
    assert_any_array_item(scalar_set, 2, scalar_set_right);

    var scalar_only = X::AnyArray { .. };
    let scalar_only_null = X::AnyNull();
    let scalar_only_bool = X::AnyBool(true);
    let scalar_only_int = X::AnyInt(-9);
    assert(X::AnyArrayPush(scalar_only, scalar_only_null));
    assert(X::AnyArrayPush(scalar_only, scalar_only_bool));
    assert(X::AnyArrayPush(scalar_only, scalar_only_int));
    let scalar_only_uint = X::AnyUInt(18446744073709551615);
    let scalar_only_float = X::AnyFloat(-2.5);
    let scalar_only_replacement_null = X::AnyNull();
    assert(X::AnyArraySet(scalar_only, 0, scalar_only_uint));
    assert(X::AnyArraySet(scalar_only, 1, scalar_only_float));
    assert(X::AnyArraySet(scalar_only, 2, scalar_only_replacement_null));
    assert(X::AnyArrayLen(scalar_only) == 3 && scalar_only.payloads.len == 0);
    assert_any_array_item(scalar_only, 0, scalar_only_uint);
    assert_any_array_item(scalar_only, 1, scalar_only_float);
    assert_any_array_item(scalar_only, 2, scalar_only_replacement_null);

    let removed_binary, removed_binary_ok = X::AnyArrayRemove(mutated, 3);
    assert(removed_binary_ok && X::AnyMessagePack(removed_binary) == X::AnyMessagePack(mutation_binary));
    let popped_four, popped_four_ok = X::AnyArrayPop(mutated);
    assert(popped_four_ok && X::AnyMessagePack(popped_four) == X::AnyMessagePack(mutation_four));
    assert(X::AnyArrayLen(mutated) == 3);
    assert_any_array_item(mutated, 0, mutation_one);
    assert_any_array_item(mutated, 1, replacement_text);
    assert_any_array_item(mutated, 2, inserted_float);

    var payload_edits = X::AnyArray { .. };
    let payload_edit_first = X::AnyString("first payload");
    let payload_edit_binary = X::AnyBinary("\x00binary payload");
    let payload_edit_compound, payload_edit_compound_valid = X::AnyFromMsgp("\x92\x01\xC3");
    let payload_edit_empty = X::AnyString("");
    let payload_edit_last = X::AnyString("last payload");
    assert(payload_edit_compound_valid);
    assert(X::AnyArrayPush(payload_edits, payload_edit_first));
    assert(X::AnyArrayPush(payload_edits, payload_edit_binary));
    assert(X::AnyArrayPush(payload_edits, payload_edit_compound));
    assert(X::AnyArrayPush(payload_edits, payload_edit_empty));
    assert(X::AnyArrayPush(payload_edits, payload_edit_last));
    let payload_edit_replacement = X::AnyBinary("replacement payload is longer");
    assert(X::AnyArraySet(payload_edits, 0, payload_edit_replacement));
    let payload_edit_inserted = X::AnyString("inserted payload");
    assert(X::AnyArrayInsert(payload_edits, 2, payload_edit_inserted));
    let payload_edit_removed, payload_edit_removed_ok = X::AnyArrayRemove(payload_edits, 3);
    assert(payload_edit_removed_ok
        && X::AnyMessagePack(payload_edit_removed) == X::AnyMessagePack(payload_edit_compound));
    assert(X::AnyArrayLen(payload_edits) == 5);
    assert_any_array_item(payload_edits, 0, payload_edit_replacement);
    assert_any_array_item(payload_edits, 1, payload_edit_binary);
    assert_any_array_item(payload_edits, 2, payload_edit_inserted);
    assert_any_array_item(payload_edits, 3, payload_edit_empty);
    assert_any_array_item(payload_edits, 4, payload_edit_last);
    let payload_edit_appended = X::AnyBinary("appended payload");
    assert(X::AnyArrayInsert(payload_edits, X::AnyArrayLen(payload_edits), payload_edit_appended));
    assert(X::AnyArrayLen(payload_edits) == 6);
    assert_any_array_item(payload_edits, 5, payload_edit_appended);
    let removed_after_compaction, removed_after_compaction_ok = X::AnyArrayToMsgpChecked(payload_edits);
    assert(removed_after_compaction_ok && removed_after_compaction.len > 0);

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
    assert(!X::AnyArrayFromMsgp(decoded, "\x92\x01\xC1"));
    assert_any_array_matches(decoded, values);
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
    let from_json_text, from_json_valid = X::AnyArrayToJson(from_json);
    assert(from_json_valid && from_json_text == json_text);
    let from_json_number, from_json_number_valid = X::AnyArrayAt(from_json, 1);
    let from_json_number_kind = X::AnyKind(from_json_number);
    assert(from_json_number_valid
        && (from_json_number_kind == X::AnyKindInt || from_json_number_kind == X::AnyKindUInt)
        && X::ToI(from_json_number) == 8);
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

    var malformed_sibling = X::AnyArray { .. };
    malformed_sibling.items.push(A::XItem.String { start: 1, end: 0 });
    malformed_sibling.items.push(A::XItem.Int { value: 1 });
    let malformed_sibling_replacement = X::AnyInt(2);
    assert(X::AnyArraySet(malformed_sibling, 1, malformed_sibling_replacement));
    let _, malformed_sibling_valid = X::AnyArrayAt(malformed_sibling, 0);
    let updated_sibling, updated_sibling_valid = X::AnyArrayAt(malformed_sibling, 1);
    let _, malformed_sibling_encoded_valid = X::AnyArrayToMsgpChecked(malformed_sibling);
    assert(!malformed_sibling_valid && updated_sibling_valid
        && X::ToI(updated_sibling) == 2 && !malformed_sibling_encoded_valid);

    var malformed_payload_edit = X::AnyArray { .. };
    malformed_payload_edit.payloads.append("bad span");
    malformed_payload_edit.items.push(A::XItem.Int { value: 1 });
    malformed_payload_edit.items.push(A::XItem.String { start: 0, end: 9 });
    let malformed_payload_replacement = X::AnyString("replacement");
    assert(!X::AnyArraySet(malformed_payload_edit, 0, malformed_payload_replacement));
    assert(malformed_payload_edit.items.len == 2 && malformed_payload_edit.payloads.len == 8);
    let malformed_payload_first, malformed_payload_first_ok = X::AnyArrayAt(malformed_payload_edit, 0);
    assert(malformed_payload_first_ok && X::ToI(malformed_payload_first) == 1);
    let _, malformed_payload_remove_ok = X::AnyArrayRemove(malformed_payload_edit, 0);
    assert(!malformed_payload_remove_ok
        && malformed_payload_edit.items.len == 2 && malformed_payload_edit.payloads.len == 8);

    var malformed_msgp_edit = X::AnyArray { .. };
    malformed_msgp_edit.payloads.push(0xC1);
    malformed_msgp_edit.items.push(A::XItem.Int { value: 2 });
    malformed_msgp_edit.items.push(A::XItem.MessagePack { start: 0, end: 1 });
    let malformed_msgp_insert = X::AnyInt(3);
    assert(!X::AnyArrayInsert(malformed_msgp_edit, 0, malformed_msgp_insert));
    assert(malformed_msgp_edit.items.len == 2 && malformed_msgp_edit.payloads.len == 1);

    var first_map_builder = X::AnyMapBegin();
    let first_map_id = X::AnyInt(7);
    assert(X::AnyMapAppendString(first_map_builder, "id", first_map_id));
    let first_map = X::AnyMapFinish(first_map_builder);
    var second_map_builder = X::AnyMapBegin();
    let second_map_label = X::AnyString("second");
    assert(X::AnyMapAppendString(second_map_builder, "label", second_map_label));
    let second_map = X::AnyMapFinish(second_map_builder);

    var map_array = A::MSX { .. };
    assert(X::MSXPush(map_array, first_map));
    assert(X::MSXPush(map_array, second_map));
    assert(X::MSXLen(map_array) == 2);
    assert_msx_item(map_array, 0, first_map);
    assert_msx_item(map_array, 1, second_map);
    let map_array_json, map_array_json_ok = X::MSXToJson(map_array);
    assert(map_array_json_ok && map_array_json == "[{\"id\":7},{\"label\":\"second\"}]");
    let map_array_msgp, map_array_msgp_ok = X::MSXToMsgpChecked(map_array);
    assert(map_array_msgp_ok && map_array_msgp == X::MSXToMsgp(map_array));
    var expected_map_array_builder = X::AnyArrayBegin();
    assert(X::AnyArrayAppend(expected_map_array_builder, first_map));
    assert(X::AnyArrayAppend(expected_map_array_builder, second_map));
    let expected_map_array = X::AnyArrayFinish(expected_map_array_builder);
    assert(map_array_msgp == X::AnyMessagePack(expected_map_array));

    let nil_map = X::AnyNull();
    var nullable_map_array = A::MSX { .. };
    assert(X::MSXPush(nullable_map_array, nil_map));
    assert(X::MSXPush(nullable_map_array, first_map));
    assert(X::MSXLen(nullable_map_array) == 2);
    let nullable_map_json, nullable_map_json_ok = X::MSXToJson(nullable_map_array);
    assert(nullable_map_json_ok && nullable_map_json == "[null,{\"id\":7}]");
    let nullable_map_msgp, nullable_map_msgp_ok = X::MSXToMsgpChecked(nullable_map_array);
    assert(nullable_map_msgp_ok);
    var nullable_reference_builder = X::AnyArrayBegin();
    assert(X::AnyArrayAppend(nullable_reference_builder, nil_map));
    assert(X::AnyArrayAppend(nullable_reference_builder, first_map));
    let nullable_reference = X::AnyArrayFinish(nullable_reference_builder);
    assert(nullable_map_msgp == X::AnyMessagePack(nullable_reference));
    var nullable_from_json = A::MSX { .. };
    assert(X::MSXFromJson(nullable_from_json, nullable_map_json));
    assert(X::MSXToJson(nullable_from_json) == nullable_map_json);
    var nullable_from_msgp = A::MSX { .. };
    assert(X::MSXFromMsgp(nullable_from_msgp, nullable_map_msgp));
    assert(X::MSXToJson(nullable_from_msgp) == nullable_map_json);
    let decoded_nil_map, decoded_nil_map_ok = X::MSXAt(nullable_from_msgp, 0);
    assert(decoded_nil_map_ok && X::AnyIsNull(decoded_nil_map));
    assert(X::MSXSet(nullable_map_array, 1, nil_map));
    assert(X::MSXInsert(nullable_map_array, 1, first_map));
    let removed_nil_map, removed_nil_map_ok = X::MSXRemove(nullable_map_array, 2);
    assert(removed_nil_map_ok && X::AnyIsNull(removed_nil_map));
    assert(X::MSXToJson(nullable_map_array) == nullable_map_json);

    var parsed_map_array = A::MSX { .. };
    assert(X::MSXFromJson(parsed_map_array, map_array_json));
    assert(X::MSXLen(parsed_map_array) == 2);
    assert(X::MSXToJson(parsed_map_array) == map_array_json);
    var parsed_map_array_msgp = A::MSX { .. };
    assert(X::MSXFromMsgp(parsed_map_array_msgp, map_array_msgp));
    assert(X::MSXToJson(parsed_map_array_msgp) == map_array_json);
    assert(!X::MSXFromJson(parsed_map_array, "[1]") && X::MSXLen(parsed_map_array) == 2);
    assert(!X::MSXFromMsgp(parsed_map_array, "\x91\x01") && X::MSXLen(parsed_map_array) == 2);

    let scalar_for_msx = X::AnyInt(9);
    assert(!X::MSXPush(map_array, scalar_for_msx) && X::MSXLen(map_array) == 2);
    var integer_key_builder = X::AnyMapBegin();
    assert(X::AnyMapAppendInt(integer_key_builder, 1, first_map_id));
    let integer_key_map = X::AnyMapFinish(integer_key_builder);
    assert(!X::MSXPush(map_array, integer_key_map) && X::MSXLen(map_array) == 2);
    var duplicate_key_builder = X::AnyMapBegin();
    assert(X::AnyMapAppendString(duplicate_key_builder, "id", first_map_id));
    assert(X::AnyMapAppendString(duplicate_key_builder, "id", first_map_id));
    let duplicate_key_map = X::AnyMapFinish(duplicate_key_builder);
    assert(!X::MSXPush(map_array, duplicate_key_map) && X::MSXLen(map_array) == 2);
    var invalid_msx_array_builder = X::AnyArrayBegin();
    assert(X::AnyArrayAppend(invalid_msx_array_builder, integer_key_map));
    let invalid_msx_array = X::AnyArrayFinish(invalid_msx_array_builder);
    assert(!X::MSXFromMsgp(parsed_map_array, X::AnyMessagePack(invalid_msx_array)));
    var parsed_duplicate_msx = A::MSX { .. };
    assert(X::MSXFromJson(parsed_duplicate_msx, "[{\"id\":1,\"id\":2}]") && X::MSXLen(parsed_duplicate_msx) == 1);
    let duplicate_msx_map, duplicate_msx_map_ok = X::MSXAt(parsed_duplicate_msx, 0);
    let duplicate_msx_id, duplicate_msx_id_found = X::AnyMapGetString(duplicate_msx_map, "id");
    let duplicate_msx_id_value, duplicate_msx_id_ok = X::AnyAsInt(duplicate_msx_id);
    assert(duplicate_msx_map_ok && duplicate_msx_id_found && duplicate_msx_id_ok && duplicate_msx_id_value == 2);

    var empty_msx = A::MSX { .. };
    let empty_msx_json, empty_msx_json_ok = X::MSXToJson(empty_msx);
    assert(empty_msx_json_ok && empty_msx_json == "[]");
    let _, empty_msx_pop_ok = X::MSXPop(empty_msx);
    assert(!empty_msx_pop_ok && X::MSXLen(empty_msx) == 0);

    var invalid_msx = A::MSX { .. };
    invalid_msx.items.push(A::XItem.Int { value: 1 });
    let _, invalid_msx_msgp_ok = X::MSXToMsgpChecked(invalid_msx);
    assert(!invalid_msx_msgp_ok);
    assert(!X::MSXSet(map_array, 0, scalar_for_msx) && X::MSXLen(map_array) == 2);
    assert(!X::MSXInsert(map_array, -1, first_map) && X::MSXLen(map_array) == 2);
    let _, invalid_msx_remove_ok = X::MSXRemove(map_array, 2);
    assert(!invalid_msx_remove_ok && X::MSXLen(map_array) == 2);

    assert(X::MSXSet(map_array, 0, second_map));
    assert(X::MSXInsert(map_array, 1, first_map));
    assert(X::MSXLen(map_array) == 3);
    let removed_msx_map, removed_msx_map_ok = X::MSXRemove(map_array, 1);
    assert(removed_msx_map_ok && X::AnyMessagePack(removed_msx_map) == X::AnyMessagePack(first_map));
    let popped_msx_map, popped_msx_map_ok = X::MSXPop(map_array);
    assert(popped_msx_map_ok && X::AnyMessagePack(popped_msx_map) == X::AnyMessagePack(second_map));
    assert(X::MSXLen(map_array) == 1);
    assert_msx_item(map_array, 0, second_map);
    X::MSXClear(map_array);
    assert(X::MSXLen(map_array) == 0);

    var edited_msx = A::MSX { .. };
    var edited_reference = X::AnyArray { .. };
    for step in 40 {
        let action = (step * 7 + 3) % 4;
        let length = X::AnyArrayLen(edited_reference);
        if action == 0 || length == 0 {
            let index = step % (length + 1);
            if step % 2 == 0 {
                assert(X::MSXInsert(edited_msx, index, first_map));
                assert(X::AnyArrayInsert(edited_reference, index, first_map));
            } else {
                assert(X::MSXInsert(edited_msx, index, second_map));
                assert(X::AnyArrayInsert(edited_reference, index, second_map));
            }
        } else if action == 1 {
            let index = step % length;
            if step % 2 == 0 {
                assert(X::MSXSet(edited_msx, index, second_map));
                assert(X::AnyArraySet(edited_reference, index, second_map));
            } else {
                assert(X::MSXSet(edited_msx, index, first_map));
                assert(X::AnyArraySet(edited_reference, index, first_map));
            }
        } else if action == 2 {
            let index = step % length;
            let actual_removed, actual_removed_ok = X::MSXRemove(edited_msx, index);
            let expected_removed, expected_removed_ok = X::AnyArrayRemove(edited_reference, index);
            assert(actual_removed_ok && expected_removed_ok);
            assert(X::AnyMessagePack(actual_removed) == X::AnyMessagePack(expected_removed));
        } else {
            let actual_popped, actual_popped_ok = X::MSXPop(edited_msx);
            let expected_popped, expected_popped_ok = X::AnyArrayPop(edited_reference);
            assert(actual_popped_ok && expected_popped_ok);
            assert(X::AnyMessagePack(actual_popped) == X::AnyMessagePack(expected_popped));
        }

        assert_msx_matches_array(edited_msx, edited_reference);
        let edited_msgp, edited_msgp_ok = X::MSXToMsgpChecked(edited_msx);
        assert(edited_msgp_ok);
        var edited_msgp_roundtrip = A::MSX { .. };
        assert(X::MSXFromMsgp(edited_msgp_roundtrip, edited_msgp));
        assert_msx_matches_array(edited_msgp_roundtrip, edited_reference);
        if step % 8 == 0 {
            let edited_json, edited_json_ok = X::MSXToJson(edited_msx);
            assert(edited_json_ok);
            var edited_json_roundtrip = A::MSX { .. };
            assert(X::MSXFromJson(edited_json_roundtrip, edited_json));
            assert_msx_json_matches_array(edited_json_roundtrip, edited_reference);
        }
    }
    print("Gotro Goose X AnyArray tests: ok");
}
