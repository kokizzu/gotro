import std;
import binary;
import dictionary;
import json;
import A from "../A";
import L from "../L";
import M from "../M";
import B from "../B";
import F from "../F";
import I from "../I";
import X from "../X";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import S from "../S";

fn pretty_identity(key: u8[:], value: u8[:]) -> u8[:] {
    return value;
}

root struct PrettyFormatterRecord {
    Name:  u8[>..],
    Score: i64,
}

fn pretty_formatter_record_to_any(value: PrettyFormatterRecord&) -> X::Any {
    var builder = X::AnyMapBegin();
    let name = X::AnyString(value.Name);
    let score = X::AnyInt(value.Score);
    if !X::AnyMapAppendString(builder, "name", name) { return X::Any { .. }; }
    if !X::AnyMapAppendString(builder, "score", score) { return X::Any { .. }; }
    return X::AnyMapFinish(builder);
}

fn pretty_any_formatter(key: const u8[:], value: X::Any&) -> u8[>..] {
    if key == "nilPointer" { return "<nil>"; }
    if key == "record" || key == "pointer" {
        let name_value, name_found = X::AnyMapGetString(value, "name");
        let name, name_ok = X::AnyAsString(name_value);
        let score_value, score_found = X::AnyMapGetString(value, "score");
        let score, score_ok = X::AnyAsInt(score_value);
        if !name_found || !name_ok || !score_found || !score_ok { return "<invalid record>"; }
        var result: u8[>..] = [];
        result.append(name);
        result.push('/');
        format_int(result, score);
        return result;
    }
    if key == "stringer" {
        let text, valid = X::AnyAsString(value);
        if !valid { return "<invalid stringer>"; }
        var result: u8[>..] = [];
        result.append("status:");
        result.append(text);
        return result;
    }
    return "<unsupported>";
}

fn assert_pretty_nested_entry(key: const u8[:], value: X::Any&, expected: const u8[:]) {
    var builder = X::AnyMapBegin();
    assert(X::AnyMapAppendString(builder, key, value));
    let root = X::AnyMapFinish(builder);
    let actual, valid = M::Pretty(root, "|");
    assert(valid && actual == expected);
}

fn main() {
    var dynamic_set_map, dynamic_set_map_ok = X::AnyFromJson("{\"keep\":true,\"replace\":1}");
    assert(dynamic_set_map_ok);
    let dynamic_set_replacement = X::AnyFloat(2.5);
    assert(M::Set(dynamic_set_map, "replace", dynamic_set_replacement));
    let dynamic_set_added = X::AnyString("value");
    assert(M::Set(dynamic_set_map, "added", dynamic_set_added));
    let dynamic_set_replaced, dynamic_set_replaced_ok = X::AnyMapGetString(dynamic_set_map, "replace");
    let dynamic_set_replaced_float, dynamic_set_replaced_float_ok = X::AnyAsFloat(dynamic_set_replaced);
    let dynamic_set_keep, dynamic_set_keep_ok = X::AnyMapGetString(dynamic_set_map, "keep");
    let dynamic_set_keep_bool, dynamic_set_keep_bool_ok = X::AnyAsBool(dynamic_set_keep);
    let dynamic_set_added_value, dynamic_set_added_ok = X::AnyMapGetString(dynamic_set_map, "added");
    let dynamic_set_added_text, dynamic_set_added_text_ok = X::AnyAsString(dynamic_set_added_value);
    assert(dynamic_set_replaced_ok && dynamic_set_replaced_float_ok && dynamic_set_replaced_float == 2.5);
    assert(dynamic_set_keep_ok && dynamic_set_keep_bool_ok && dynamic_set_keep_bool);
    assert(dynamic_set_added_ok && dynamic_set_added_text_ok && dynamic_set_added_text == "value");

    let dynamic_set_null = X::AnyNull();
    assert(!M::Set(dynamic_set_null, "key", dynamic_set_replacement));
    let dynamic_set_scalar = X::AnyInt(1);
    assert(!M::Set(dynamic_set_scalar, "key", dynamic_set_replacement));
    let dynamic_set_invalid_item = X::AnyInvalid();
    let dynamic_set_before_invalid_item = X::AnyToMsgp(dynamic_set_map);
    assert(!M::Set(dynamic_set_map, "invalid", dynamic_set_invalid_item));
    assert(X::AnyToMsgp(dynamic_set_map) == dynamic_set_before_invalid_item);

    var dynamic_set_non_string_builder = X::AnyMapBegin();
    let dynamic_set_non_string_item = X::AnyBool(true);
    assert(X::AnyMapAppendInt(dynamic_set_non_string_builder, 1, dynamic_set_non_string_item));
    var dynamic_set_non_string_map = X::AnyMapFinish(dynamic_set_non_string_builder);
    let dynamic_set_before_non_string = X::AnyToMsgp(dynamic_set_non_string_map);
    assert(!M::Set(dynamic_set_non_string_map, "key", dynamic_set_replacement));
    assert(X::AnyToMsgp(dynamic_set_non_string_map) == dynamic_set_before_non_string);

    let dynamic_key_map, dynamic_key_map_ok = X::AnyFromJson("{\"z\":1,\"a\":2,\"m\":3}");
    assert(dynamic_key_map_ok);
    let dynamic_keys, dynamic_keys_ok = M::Keys(dynamic_key_map);
    assert(dynamic_keys_ok && A::StringListLen(dynamic_keys) == 3);
    assert(A::StringListContains(dynamic_keys, "a") && A::StringListContains(dynamic_keys, "m") && A::StringListContains(dynamic_keys, "z"));
    let sorted_dynamic_keys, sorted_dynamic_keys_ok = M::SortedKeys(dynamic_key_map);
    assert(sorted_dynamic_keys_ok && A::StringListLen(sorted_dynamic_keys) == 3);
    assert(A::StringListAt(sorted_dynamic_keys, 0) == "a" && A::StringListAt(sorted_dynamic_keys, 1) == "m" && A::StringListAt(sorted_dynamic_keys, 2) == "z");

    var empty_dynamic_key_builder = X::AnyMapBegin();
    let empty_dynamic_key_map = X::AnyMapFinish(empty_dynamic_key_builder);
    let empty_dynamic_keys, empty_dynamic_keys_ok = M::Keys(empty_dynamic_key_map);
    let empty_sorted_dynamic_keys, empty_sorted_dynamic_keys_ok = M::SortedKeys(empty_dynamic_key_map);
    assert(empty_dynamic_keys_ok && A::StringListLen(empty_dynamic_keys) == 0);
    assert(empty_sorted_dynamic_keys_ok && A::StringListLen(empty_sorted_dynamic_keys) == 0);
    let null_dynamic_key_map = X::AnyNull();
    let null_dynamic_keys, null_dynamic_keys_ok = M::Keys(null_dynamic_key_map);
    let null_sorted_dynamic_keys, null_sorted_dynamic_keys_ok = M::SortedKeys(null_dynamic_key_map);
    assert(null_dynamic_keys_ok && A::StringListLen(null_dynamic_keys) == 0);
    assert(null_sorted_dynamic_keys_ok && A::StringListLen(null_sorted_dynamic_keys) == 0);
    let scalar_dynamic_key = X::AnyInt(7);
    let scalar_dynamic_keys, scalar_dynamic_keys_ok = M::Keys(scalar_dynamic_key);
    assert(!scalar_dynamic_keys_ok && A::StringListLen(scalar_dynamic_keys) == 0);

    var duplicate_dynamic_key_builder = X::AnyMapBegin();
    let duplicate_dynamic_key_first = X::AnyInt(1);
    let duplicate_dynamic_key_second = X::AnyInt(2);
    assert(X::AnyMapAppendString(duplicate_dynamic_key_builder, "same", duplicate_dynamic_key_first));
    assert(X::AnyMapAppendString(duplicate_dynamic_key_builder, "same", duplicate_dynamic_key_second));
    assert(X::AnyMapAppendString(duplicate_dynamic_key_builder, "other", duplicate_dynamic_key_second));
    let duplicate_dynamic_key_map = X::AnyMapFinish(duplicate_dynamic_key_builder);
    let duplicate_dynamic_keys, duplicate_dynamic_keys_ok = M::Keys(duplicate_dynamic_key_map);
    let duplicate_sorted_dynamic_keys, duplicate_sorted_dynamic_keys_ok = M::SortedKeys(duplicate_dynamic_key_map);
    assert(duplicate_dynamic_keys_ok && A::StringListLen(duplicate_dynamic_keys) == 2);
    assert(duplicate_sorted_dynamic_keys_ok && A::StringListLen(duplicate_sorted_dynamic_keys) == 2);
    assert(A::StringListAt(duplicate_sorted_dynamic_keys, 0) == "other" && A::StringListAt(duplicate_sorted_dynamic_keys, 1) == "same");

    var non_string_dynamic_key_builder = X::AnyMapBegin();
    let non_string_dynamic_value = X::AnyBool(true);
    assert(X::AnyMapAppendInt(non_string_dynamic_key_builder, 1, non_string_dynamic_value));
    let non_string_dynamic_key_map = X::AnyMapFinish(non_string_dynamic_key_builder);
    let invalid_dynamic_keys, invalid_dynamic_keys_ok = M::Keys(non_string_dynamic_key_map);
    let invalid_sorted_dynamic_keys, invalid_sorted_dynamic_keys_ok = M::SortedKeys(non_string_dynamic_key_map);
    assert(!invalid_dynamic_keys_ok && A::StringListLen(invalid_dynamic_keys) == 0);
    assert(!invalid_sorted_dynamic_keys_ok && A::StringListLen(invalid_sorted_dynamic_keys) == 0);

    var typed_string_keys_map = dictionary<const u8[:], const u8[:]> {};
    assert(typed_string_keys_map.insert("z", "last"));
    assert(typed_string_keys_map.insert("a", "first"));
    assert(typed_string_keys_map.insert("m", "middle"));
    let typed_string_keys = M::Keys(typed_string_keys_map);
    assert(typed_string_keys.len == 3);
    assert(contains(typed_string_keys, "a") && contains(typed_string_keys, "m") && contains(typed_string_keys, "z"));

    var typed_bool_keys_map = dictionary<const u8[:], bool> {};
    assert(typed_bool_keys_map.insert("ready", true));
    assert(typed_bool_keys_map.insert("pending", false));
    let typed_bool_keys = M::Keys(typed_bool_keys_map);
    assert(typed_bool_keys.len == 2);
    assert(contains(typed_bool_keys, "pending") && contains(typed_bool_keys, "ready"));

    var typed_integer_keys_map = dictionary<i64, i64> {};
    assert(typed_integer_keys_map.insert(-2, 9));
    assert(typed_integer_keys_map.insert(3, 8));
    assert(typed_integer_keys_map.insert(10, 7));
    let typed_integer_keys = M::Keys(typed_integer_keys_map);
    assert(typed_integer_keys.len == 3 && contains(typed_integer_keys, -2) && contains(typed_integer_keys, 3) && contains(typed_integer_keys, 10));

    var typed_integer_bool_keys_map = dictionary<i64, bool> {};
    assert(typed_integer_bool_keys_map.insert(-8, true));
    assert(typed_integer_bool_keys_map.insert(2, false));
    let typed_integer_bool_keys = M::Keys(typed_integer_bool_keys_map);
    assert(typed_integer_bool_keys.len == 2 && contains(typed_integer_bool_keys, -8) && contains(typed_integer_bool_keys, 2));

    var empty_typed_string_keys_map = dictionary<const u8[:], const u8[:]> {};
    var empty_typed_integer_keys_map = dictionary<i64, bool> {};
    let empty_typed_string_keys = M::Keys(empty_typed_string_keys_map);
    let empty_typed_integer_keys = M::Keys(empty_typed_integer_keys_map);
    assert(empty_typed_string_keys.len == 0);
    assert(empty_typed_integer_keys.len == 0);

    var integer_concat_values = dictionary<i64, i64> {};
    assert(integer_concat_values.insert(-3, 7));
    assert(integer_concat_values.insert(5, 9));
    let integer_concat = M::KeysConcat(integer_concat_values, "|");
    assert(integer_concat == "-3|5" || integer_concat == "5|-3");
    assert(M::IntKeysConcat(integer_concat_values, "|") == integer_concat);
    var empty_integer_concat_values = dictionary<i64, i64> {};
    assert(M::KeysConcat(empty_integer_concat_values, "|").len == 0);
    var integer_bool_concat_values = dictionary<i64, bool> {};
    assert(integer_bool_concat_values.insert(-8, true));
    assert(integer_bool_concat_values.insert(2, false));
    let integer_bool_concat = M::KeysConcat(integer_bool_concat_values, ",");
    assert(integer_bool_concat == "-8,2" || integer_bool_concat == "2,-8");

    let map_accessor_fixture = L::ReadFile("M/testdata/map_get_int_arr.json");
    assert(map_accessor_fixture.len > 0);
    var map_accessor_tree = S::JsonTree { .. };
    assert(S::JsonParseTree(map_accessor_tree, map_accessor_fixture));
    let map_int_values, map_int_values_ok = M::JsonTreeGetIntArr(map_accessor_tree, "int_values");
    assert(map_int_values_ok && map_int_values.len == 5);
    assert(map_int_values[0] == 0 && map_int_values[1] == 1 && map_int_values[2] == -2);
    assert(map_int_values[3] == 3 && map_int_values[4] == -4);
    let map_string_values, map_string_values_ok = M::JsonTreeGetIntArr(map_accessor_tree, "string_values");
    assert(map_string_values_ok && map_string_values.len == 4);
    assert(map_string_values[0] == 6 && map_string_values[1] == 6);
    assert(map_string_values[2] == 7 && map_string_values[3] == 1);
    let map_empty_values, map_empty_values_ok = M::JsonTreeGetIntArr(map_accessor_tree, "empty_values");
    assert(map_empty_values_ok && map_empty_values.len == 0);
    let map_invalid_values, map_invalid_values_ok = M::JsonTreeGetIntArr(map_accessor_tree, "not_array");
    assert(!map_invalid_values_ok && map_invalid_values.len == 0);
    let map_missing_values, map_missing_values_ok = M::JsonTreeGetIntArr(map_accessor_tree, "missing");
    assert(!map_missing_values_ok && map_missing_values.len == 0);

    var dynamic_map_tree = S::JsonTree { .. };
    let nested_any_map_source = "{\"ints\":{\"one\":1,\"negative\":-2,\"parsed\":\"-9\",\"skip\":true},\"floats\":{\"pi\":3.5,\"text\":\"1.25\",\"integer\":2},\"bools\":{\"ready\":true,\"disabled\":false,\"skip\":\"not-bool\"},\"integer_bools\":{\"-3\":false,\"2\":true,\"bad-key\":true,\"4\":\"false\"},\"nested\":{\"child\":\"value\"},\"items\":[1,\"two\"],\"nullable\":null}";
    let dynamic_map_parsed = S::JsonParseTree(
        dynamic_map_tree,
        nested_any_map_source,
    );
    assert(dynamic_map_parsed);
    var dynamic_map_backing: u8[>..] = [];
    let dynamic_ints, dynamic_ints_ok = M::JsonTreeGetMSI(dynamic_map_tree, "ints", dynamic_map_backing);
    assert(dynamic_ints_ok && M::GetOr(dynamic_ints, "one", 0) == 1 && M::GetOr(dynamic_ints, "negative", 0) == -2);
    assert(M::GetOr(dynamic_ints, "parsed", 0) == -9 && !M::Has(dynamic_ints, "skip") && M::Keys(dynamic_ints).len == 3);
    let dynamic_floats, dynamic_floats_ok = M::JsonTreeGetMSF(dynamic_map_tree, "floats", dynamic_map_backing);
    assert(dynamic_floats_ok && M::GetOr(dynamic_floats, "pi", 0.0) == 3.5);
    assert(M::GetOr(dynamic_floats, "text", 0.0) == 1.25 && M::GetOr(dynamic_floats, "integer", 0.0) == 2.0);
    let dynamic_bools, dynamic_bools_ok = M::JsonTreeGetMSB(dynamic_map_tree, "bools", dynamic_map_backing);
    assert(dynamic_bools_ok && M::GetOr(dynamic_bools, "ready", false) && M::Keys(dynamic_bools).len == 2);
    assert(!M::GetOr(dynamic_bools, "disabled", true));
    let dynamic_integer_bools, dynamic_integer_bools_ok = M::JsonTreeGetMIB(dynamic_map_tree, "integer_bools");
    assert(dynamic_integer_bools_ok && M::GetOr(dynamic_integer_bools, -3, true) == false && M::GetOr(dynamic_integer_bools, 2, false));
    assert(M::Keys(dynamic_integer_bools).len == 2);
    let dynamic_nested, dynamic_nested_ok = M::JsonTreeGetNode(dynamic_map_tree, "nested");
    assert(dynamic_nested_ok && S::JsonTreeKind(dynamic_nested) == S::JSON_KIND_OBJECT);
    let dynamic_items, dynamic_items_ok = M::JsonTreeGetArrayNode(dynamic_map_tree, "items");
    assert(dynamic_items_ok && S::JsonTreeCount(dynamic_items) == 2);
    let missing_dynamic_node, missing_dynamic_node_ok = M::JsonTreeGetNode(dynamic_map_tree, "missing");
    let wrong_dynamic_array, wrong_dynamic_array_ok = M::JsonTreeGetArrayNode(dynamic_map_tree, "nested");
    let wrong_dynamic_map, wrong_dynamic_map_ok = M::JsonTreeGetMSI(dynamic_map_tree, "items", dynamic_map_backing);
    assert(!missing_dynamic_node_ok && S::JsonTreeKind(missing_dynamic_node) == S::JSON_KIND_MISSING);
    assert(!wrong_dynamic_array_ok && S::JsonTreeKind(wrong_dynamic_array) == S::JSON_KIND_OBJECT);
    assert(!wrong_dynamic_map_ok && M::Keys(wrong_dynamic_map).len == 0);

    let nested_any_map, nested_any_map_ok = X::AnyFromJson(nested_any_map_source);
    assert(nested_any_map_ok);
    var nested_any_backing: u8[>..] = [];
    let nested_any_ints, nested_any_ints_ok = M::GetMSI(nested_any_map, "ints", nested_any_backing);
    assert(nested_any_ints_ok);
    assert(M::Keys(nested_any_ints).len == 2);
    assert(!M::Has(nested_any_ints, "one"));
    assert(M::GetOr(nested_any_ints, "negative", 0) == -2 && M::GetOr(nested_any_ints, "parsed", 0) == -9);
    assert(!M::Has(nested_any_ints, "skip") && M::Keys(nested_any_ints).len == 2);

    var typed_projection_floats_builder = X::AnyMapBegin();
    let typed_projection_float = X::AnyFloat(1.5);
    let typed_projection_float_integer = X::AnyInt(2);
    let typed_projection_float_unsigned = X::AnyUInt(3);
    let typed_projection_float_text = X::AnyString("4.25");
    let typed_projection_float_bad_text = X::AnyString("not-a-number");
    assert(X::AnyMapAppendString(typed_projection_floats_builder, "float", typed_projection_float));
    assert(X::AnyMapAppendString(typed_projection_floats_builder, "integer", typed_projection_float_integer));
    assert(X::AnyMapAppendString(typed_projection_floats_builder, "unsigned", typed_projection_float_unsigned));
    assert(X::AnyMapAppendString(typed_projection_floats_builder, "text", typed_projection_float_text));
    assert(X::AnyMapAppendString(typed_projection_floats_builder, "bad", typed_projection_float_bad_text));
    let typed_projection_floats = X::AnyMapFinish(typed_projection_floats_builder);
    var typed_projection_ints_builder = X::AnyMapBegin();
    let typed_projection_integer = X::AnyInt(-6);
    let typed_projection_unsigned = X::AnyUInt(7);
    let typed_projection_int_float = X::AnyFloat(8.5);
    let typed_projection_int_text = X::AnyString("9");
    let typed_projection_int_bad_text = X::AnyString("not-an-int");
    assert(X::AnyMapAppendString(typed_projection_ints_builder, "integer", typed_projection_integer));
    assert(X::AnyMapAppendString(typed_projection_ints_builder, "unsigned", typed_projection_unsigned));
    assert(X::AnyMapAppendString(typed_projection_ints_builder, "float", typed_projection_int_float));
    assert(X::AnyMapAppendString(typed_projection_ints_builder, "text", typed_projection_int_text));
    assert(X::AnyMapAppendString(typed_projection_ints_builder, "bad", typed_projection_int_bad_text));
    let typed_projection_ints = X::AnyMapFinish(typed_projection_ints_builder);
    var typed_projection_root_builder = X::AnyMapBegin();
    assert(X::AnyMapAppendString(typed_projection_root_builder, "floats", typed_projection_floats));
    assert(X::AnyMapAppendString(typed_projection_root_builder, "ints", typed_projection_ints));
    let typed_projection_root = X::AnyMapFinish(typed_projection_root_builder);
    var typed_projection_backing: u8[>..] = [];
    let typed_floats, typed_floats_ok = M::GetMSF(typed_projection_root, "floats", typed_projection_backing);
    let typed_ints, typed_ints_ok = M::GetMSI(typed_projection_root, "ints", typed_projection_backing);
    assert(typed_floats_ok && M::GetOr(typed_floats, "float", 0.0) == 1.5);
    assert(M::GetOr(typed_floats, "text", 0.0) == 4.25);
    assert(M::Has(typed_floats, "bad") && M::GetOr(typed_floats, "bad", 1.0) == 0.0);
    assert(!M::Has(typed_floats, "integer") && !M::Has(typed_floats, "unsigned"));
    assert(typed_ints_ok && M::GetOr(typed_ints, "integer", 0) == -6);
    assert(M::GetOr(typed_ints, "text", 0) == 9);
    assert(M::Has(typed_ints, "bad") && M::GetOr(typed_ints, "bad", 1) == 0);
    assert(!M::Has(typed_ints, "unsigned") && !M::Has(typed_ints, "float"));

    let float_width_f32, float_width_f32_ok = X::AnyFromMsgp("\xCA\x3F\xC0\x00\x00");
    assert(float_width_f32_ok);
    let float_width_f64 = X::AnyFloat(2.5);
    assert(X::AnyIsFloat32(float_width_f32) && !X::AnyIsFloat32(float_width_f64));
    var float_width_values_builder = X::AnyMapBegin();
    assert(X::AnyMapAppendString(float_width_values_builder, "float32", float_width_f32));
    assert(X::AnyMapAppendString(float_width_values_builder, "float64", float_width_f64));
    let float_width_values = X::AnyMapFinish(float_width_values_builder);
    var float_width_root_builder = X::AnyMapBegin();
    assert(X::AnyMapAppendString(float_width_root_builder, "floats", float_width_values));
    let float_width_root = X::AnyMapFinish(float_width_root_builder);
    let float_width_projection, float_width_projection_ok = M::GetMSF(float_width_root, "floats", typed_projection_backing);
    assert(float_width_projection_ok && M::GetOr(float_width_projection, "float64", 0.0) == 2.5);
    assert(!M::Has(float_width_projection, "float32"));

    let nested_any_floats, nested_any_floats_ok = M::GetMSF(nested_any_map, "floats", nested_any_backing);
    assert(nested_any_floats_ok && M::GetOr(nested_any_floats, "pi", 0.0) == 3.5);
    assert(M::GetOr(nested_any_floats, "text", 0.0) == 1.25);
    assert(!M::Has(nested_any_floats, "integer") && M::Keys(nested_any_floats).len == 2);
    let nested_any_bools, nested_any_bools_ok = M::GetMSB(nested_any_map, "bools", nested_any_backing);
    assert(nested_any_bools_ok && M::GetOr(nested_any_bools, "ready", false));
    assert(!M::GetOr(nested_any_bools, "disabled", true));
    assert(!M::Has(nested_any_bools, "skip") && M::Keys(nested_any_bools).len == 2);
    let wrong_nested_any_ints, wrong_nested_any_ints_ok = M::GetMSI(nested_any_map, "items", nested_any_backing);
    assert(!wrong_nested_any_ints_ok && M::Keys(wrong_nested_any_ints).len == 0);
    let nested_any_integer_bools, nested_any_integer_bools_ok = M::GetMIB(nested_any_map, "integer_bools");
    assert(nested_any_integer_bools_ok && M::GetOr(nested_any_integer_bools, -3, true) == false);
    assert(M::GetOr(nested_any_integer_bools, 2, false) && M::Keys(nested_any_integer_bools).len == 2);
    var explicit_integer_bools_builder = X::AnyMapBegin();
    let explicit_false = X::AnyBool(false);
    let explicit_true = X::AnyBool(true);
    let explicit_text = X::AnyString("true");
    assert(X::AnyMapAppendInt(explicit_integer_bools_builder, -9, explicit_false));
    assert(X::AnyMapAppendInt(explicit_integer_bools_builder, 5, explicit_true));
    assert(X::AnyMapAppendString(explicit_integer_bools_builder, "8", explicit_true));
    assert(X::AnyMapAppendString(explicit_integer_bools_builder, "bad", explicit_true));
    assert(X::AnyMapAppendString(explicit_integer_bools_builder, "ignored", explicit_text));
    let explicit_integer_bools = X::AnyMapFinish(explicit_integer_bools_builder);
    var explicit_integer_root_builder = X::AnyMapBegin();
    assert(X::AnyMapAppendString(explicit_integer_root_builder, "mib", explicit_integer_bools));
    let explicit_integer_root = X::AnyMapFinish(explicit_integer_root_builder);
    let explicit_integer_projection, explicit_integer_projection_ok = M::GetMIB(explicit_integer_root, "mib");
    assert(explicit_integer_projection_ok && M::GetOr(explicit_integer_projection, -9, true) == false);
    assert(M::GetOr(explicit_integer_projection, 5, false) && M::GetOr(explicit_integer_projection, 8, false));
    assert(M::Keys(explicit_integer_projection).len == 3);
    let decimal_keyed_bools, decimal_keyed_bools_ok = X::AnyFromJson("{\"mib\":{\"-9\":false,\"5\":true,\"8\":true,\"9223372036854775808\":true,\"bad\":true,\"ignored\":\"true\"}}");
    assert(decimal_keyed_bools_ok);
    let decimal_keyed_projection, decimal_keyed_projection_ok = M::GetMIB(decimal_keyed_bools, "mib");
    assert(decimal_keyed_projection_ok && M::GetOr(decimal_keyed_projection, -9, true) == false);
    assert(M::GetOr(decimal_keyed_projection, 5, false) && M::GetOr(decimal_keyed_projection, 8, false));
    assert(M::Keys(decimal_keyed_projection).len == 3);
    let nested_any_child, nested_any_child_ok = M::GetMSX(nested_any_map, "nested");
    let nested_any_child_value, nested_any_child_value_ok = X::AnyMapGetString(nested_any_child, "child");
    let nested_any_child_text, nested_any_child_text_ok = X::AnyAsString(nested_any_child_value);
    assert(nested_any_child_ok && nested_any_child_value_ok && nested_any_child_text_ok && nested_any_child_text == "value");
    var nested_any_items: X::AnyArray = X::AnyArray { .. };
    let nested_any_items_ok = M::GetAX(nested_any_map, "items", nested_any_items);
    assert(nested_any_items_ok && X::AnyArrayLen(nested_any_items) == 2);
    let nested_any_first, nested_any_first_ok = X::AnyArrayAt(nested_any_items, 0);
    let nested_any_second, nested_any_second_ok = X::AnyArrayAt(nested_any_items, 1);
    let nested_any_second_text, nested_any_second_text_ok = X::AnyAsString(nested_any_second);
    assert(nested_any_first_ok && nested_any_second_ok && X::ToI(nested_any_first) == 1);
    assert(nested_any_second_text_ok && nested_any_second_text == "two");
    let null_any_items_ok = M::GetAX(nested_any_map, "nullable", nested_any_items);
    assert(null_any_items_ok && X::AnyArrayLen(nested_any_items) == 0);
    let wrong_any_items_ok = M::GetAX(nested_any_map, "nested", nested_any_items);
    let missing_any_items_ok = M::GetAX(nested_any_map, "missing", nested_any_items);
    let missing_any_nested, missing_any_nested_ok = M::GetMSX(nested_any_map, "missing");
    let null_any_nested, null_any_nested_ok = M::GetMSX(nested_any_map, "nullable");
    let wrong_any_nested, wrong_any_nested_ok = M::GetMSX(nested_any_map, "items");
    assert(!wrong_any_items_ok && X::AnyArrayLen(nested_any_items) == 0);
    assert(!missing_any_items_ok && X::AnyArrayLen(nested_any_items) == 0);
    assert(!missing_any_nested_ok && X::AnyKind(missing_any_nested) == X::AnyKindInvalid);
    let null_any_nested_count, null_any_nested_valid = X::AnyMapLen(null_any_nested);
    assert(null_any_nested_ok && null_any_nested_valid && null_any_nested_count == 0);
    assert(!wrong_any_nested_ok && X::AnyKind(wrong_any_nested) == X::AnyKindInvalid);
    assert(!M::Has(nested_any_ints, "one"));

    var bool_strings = dictionary<const u8[:], const u8[:]> {};
    bool_strings.insert("yes", " YES ");
    bool_strings.insert("false", " F ");
    bool_strings.insert("no", " no ");
    assert(M::GetBool(bool_strings, "yes"));
    assert(!M::GetBool(bool_strings, "false"));
    assert(M::GetBool(bool_strings, "no"));
    assert(!M::GetBool(bool_strings, "missing"));

    var bool_values = dictionary<const u8[:], bool> {};
    bool_values.insert("true", true);
    assert(M::GetBool(bool_values, "true"));
    assert(!M::GetBool(bool_values, "missing"));

    var int_values = dictionary<const u8[:], i64> {};
    int_values.insert("negative", -1);
    assert(M::GetBool(int_values, "negative"));
    assert(!M::GetBool(int_values, "missing"));

    var narrow_int_values = dictionary<const u8[:], u8> {};
    narrow_int_values.insert("one", 1);
    assert(M::GetBool(narrow_int_values, "one"));
    assert(!M::GetBool(narrow_int_values, "missing"));

    var int8_values = dictionary<const u8[:], i8> {};
    int8_values.insert("negative", -1);
    assert(M::GetBool(int8_values, "negative"));
    var int16_values = dictionary<const u8[:], i16> {};
    int16_values.insert("negative", -1);
    assert(M::GetBool(int16_values, "negative"));
    var int32_values = dictionary<const u8[:], i32> {};
    int32_values.insert("negative", -1);
    assert(M::GetBool(int32_values, "negative"));

    var uint16_values = dictionary<const u8[:], u16> {};
    uint16_values.insert("one", 1);
    assert(M::GetBool(uint16_values, "one"));
    var uint32_values = dictionary<const u8[:], u32> {};
    uint32_values.insert("one", 1);
    assert(M::GetBool(uint32_values, "one"));
    var uint64_values = dictionary<const u8[:], u64> {};
    uint64_values.insert("one", 1);
    assert(M::GetBool(uint64_values, "one"));

    var float32_values = dictionary<const u8[:], f32> {};
    float32_values.insert("nonzero", -0.5);
    assert(M::GetBool(float32_values, "nonzero"));
    assert(!M::GetBool(float32_values, "missing"));

    var float_values = dictionary<const u8[:], f64> {};
    float_values.insert("nonzero", -0.5);
    assert(M::GetBool(float_values, "nonzero"));
    assert(!M::GetBool(float_values, "missing"));

    var set_values = dictionary<const u8[:], i64> {};
    M::Set(set_values, "name", 1);
    assert(M::GetOr(set_values, "name", 0) == 1);
    M::Set(set_values, "name", 2);
    assert(M::GetOr(set_values, "name", 0) == 2);

    var numbers = dictionary<const u8[:], i64> {};
    assert(M::Put(numbers, "one", 1));
    assert(!M::Put(numbers, "one", 10));
    assert(M::Put(numbers, "two", 2));
    assert(M::Has(numbers, "one"));
    assert(!M::Has(numbers, "missing"));
    assert(M::GetOr(numbers, "two", 0) == 2);
    assert(M::GetOr(numbers, "missing", -1) == -1);
    let present, present_ok = M::TryGet(numbers, "two");
    assert(present_ok && present == 2);
    let missing, missing_ok = M::TryGet(numbers, "missing");
    assert(!missing_ok && missing == 0);
    let one_value = numbers.get("one");
    assert(one_value);
    if one_value { assert(one_value == 10); }

    let keys = M::Keys(numbers);
    assert(keys.len == 2 && contains(keys, "one") && contains(keys, "two"));
    let values = M::Values(numbers);
    assert(values.len == 2 && contains(values, 10) && contains(values, 2));

    var html_strings = dictionary<const u8[:], const u8[:]> {};
    M::Put(html_strings, "<x>&", "<y>");
    let escaped_html_json = M::StringMapToJson(html_strings);
    let html_escape_ok = escaped_html_json == "{\"\\u003cx\\u003e\\u0026\":\"\\u003cy\\u003e\"}";
    var invalid_utf8: u8[>..] = [];
    invalid_utf8.push(0xFF);
    var invalid_strings = dictionary<const u8[:], const u8[:]> {};
    M::Put(invalid_strings, invalid_utf8, invalid_utf8);
    let invalid_utf8_json = M::StringMapToJson(invalid_strings);
    let invalid_utf8_ok = invalid_utf8_json == "{\"\\ufffd\":\"\\ufffd\"}";
    var separator_strings = dictionary<const u8[:], const u8[:]> {};
    M::Put(separator_strings, "separator", "\xE2\x80\xA8\xE2\x80\xA9");
    let separator_json = M::StringMapToJson(separator_strings);
    let separator_escape_ok = separator_json == "{\"separator\":\"\\u2028\\u2029\"}";
    assert(html_escape_ok && invalid_utf8_ok && separator_escape_ok);

    var string_map = dictionary<const u8[:], const u8[:]> {};
    M::Put(string_map, "quote\"", "line\nslash\\");
    var control: u8[>..] = [];
    control.push(1);
    M::Put(string_map, "ctrl", control);
    let encoded = M::StringMapToJson(string_map);
    let pretty_encoded = M::ToJsonPretty(string_map);
    var document: json::Node[>..] = [];
    var decoded:  u8[>..]         = [];
    let parsed, error = json::parse(encoded, document, decoded);
    assert(error.len == 0 && parsed);
    var pretty_document: json::Node[>..] = [];
    var pretty_decoded:  u8[>..]         = [];
    let pretty_parsed, pretty_error = json::parse(pretty_encoded, pretty_document, pretty_decoded);
    assert(pretty_error.len == 0 && pretty_parsed);
    let quote_value, quote_ok = json::as_string(json::member(parsed, "quote\""));
    let control_value, control_ok = json::as_string(json::member(parsed, "ctrl"));
    assert(quote_ok && quote_value == "line\nslash\\");
    assert(control_ok && control_value.len == 1 && control_value[0] == 1);

    var integer_values = dictionary<const u8[:], i64> {};
    M::Put(integer_values, "n", -7);
    let integer_json = M::StringIntMapToJson(integer_values);
    var integer_document: json::Node[>..] = [];
    var integer_decoded:  u8[>..]         = [];
    let integer_root, integer_error = json::parse(integer_json, integer_document, integer_decoded);
    let integer_value, integer_ok = json::as_i64(json::member(integer_root, "n"));
    assert(integer_error.len == 0 && integer_ok && integer_value == -7);

    var unsigned_values = dictionary<const u8[:], u64> {};
    M::Put(unsigned_values, "zero", 0);
    M::Put(unsigned_values, "max", 18446744073709551615);
    assert(M::StringUIntMapToJson(unsigned_values) == "{\"max\":18446744073709551615,\"zero\":0}");
    assert(M::ToJson(unsigned_values) == M::StringUIntMapToJson(unsigned_values));
    assert(M::ToJsonPretty(unsigned_values) == "{\n  \"max\": 18446744073709551615,\n  \"zero\": 0\n}");

    var boolean_values = dictionary<const u8[:], bool> {};
    M::Put(boolean_values, "ready", true);
    assert(M::StringBoolMapToJson(boolean_values) == "{\"ready\":true}");
    assert(M::ToJsonPretty(boolean_values) == "{\n  \"ready\": true\n}");
    var false_values = dictionary<const u8[:], bool> {};
    M::Put(false_values, "off", false);
    assert(M::StringBoolMapToJson(false_values) == "{\"off\":false}");
    let false_msgpack = M::StringBoolMapToMsgp(false_values);
    assert(false_msgpack.len == 6 && false_msgpack[5] == 0xC2);

    var float_values = dictionary<const u8[:], f64> {};
    M::Put(float_values, "pi", 3.5);
    assert(M::ToJsonPretty(float_values) == "{\n  \"pi\": 3.5\n}");
    let float_json = M::StringFloatMapToJson(float_values);
    var float_document: json::Node[>..] = [];
    var float_decoded:  u8[>..]         = [];
    let float_root, float_error = json::parse(float_json, float_document, float_decoded);
    let float_value, float_ok = json::as_f64(json::member(float_root, "pi"));
    assert(float_error.len == 0 && float_ok && float_value == 3.5);

    var large_floats = dictionary<const u8[:], f64> {};
    M::Put(large_floats, "large", 1.5e308);
    let large_float_json = M::ToJson(large_floats);
    var large_float_document: json::Node[>..] = [];
    var large_float_decoded:  u8[>..]         = [];
    let large_float_root, large_float_error = json::parse(large_float_json, large_float_document, large_float_decoded);
    let large_float_value, large_float_ok = json::as_f64(json::member(large_float_root, "large"));
    assert(large_float_error.len == 0 && large_float_ok && large_float_value == 1.5e308);
    assert(M::ToJsonPretty(large_floats).len > 0);
    var large_int_floats = dictionary<i64, f64> {};
    M::Put(large_int_floats, 1, 1.5e308);
    let large_int_float_json = M::ToJson(large_int_floats);
    var large_int_float_document: json::Node[>..] = [];
    var large_int_float_decoded:  u8[>..]         = [];
    let large_int_float_root, large_int_float_error = json::parse(large_int_float_json, large_int_float_document, large_int_float_decoded);
    let large_int_float_value, large_int_float_ok = json::as_f64(json::member(large_int_float_root, "1"));
    assert(large_int_float_error.len == 0 && large_int_float_ok && large_int_float_value == 1.5e308);
    assert(M::ToJsonPretty(large_int_floats).len > 0);

    var non_finite_string_floats = dictionary<const u8[:], f64> {};
    M::Put(non_finite_string_floats, "nan", INF - INF);
    assert(M::ToJson(non_finite_string_floats).len == 0);
    assert(M::ToJsonPretty(non_finite_string_floats).len == 0);
    var infinite_int_floats = dictionary<i64, f64> {};
    M::Put(infinite_int_floats, 1, INF);
    assert(M::ToJson(infinite_int_floats).len == 0);
    assert(M::ToJsonPretty(infinite_int_floats).len == 0);

    var int_key_values = dictionary<i64, const u8[:]> {};
    M::Put(int_key_values, -2, "minus two");
    assert(M::IntStringMapToJson(int_key_values) == "{\"-2\":\"minus two\"}");

    var ordered_int_strings = dictionary<i64, const u8[:]> {};
    M::Put(ordered_int_strings, 2, "two");
    M::Put(ordered_int_strings, 10, "ten");
    M::Put(ordered_int_strings, -2, "negative");
    assert(M::IntStringMapToJson(ordered_int_strings) == "{\"-2\":\"negative\",\"10\":\"ten\",\"2\":\"two\"}");
    var int_int_json = dictionary<i64, i64> {};
    M::Put(int_int_json, 2, -7);
    assert(M::IntIntMapToJson(int_int_json) == "{\"2\":-7}");
    var int_uint_json = dictionary<i64, u64> {};
    M::Put(int_uint_json, 2, 18446744073709551615);
    assert(M::IntUIntMapToJson(int_uint_json) == "{\"2\":18446744073709551615}");
    var int_bool_json = dictionary<i64, bool> {};
    M::Put(int_bool_json, 2, true);
    assert(M::IntBoolMapToJson(int_bool_json) == "{\"2\":true}");
    var int_float_json = dictionary<i64, f64> {};
    M::Put(int_float_json, 2, 1.5);
    assert(M::IntFloatMapToJson(int_float_json) == "{\"2\":1.5}");

    assert(M::ToJson(string_map) == M::StringMapToJson(string_map));
    assert(M::ToJson(numbers) == M::StringIntMapToJson(numbers));
    assert(M::ToJson(boolean_values) == M::StringBoolMapToJson(boolean_values));
    assert(M::ToJson(float_values) == M::StringFloatMapToJson(float_values));
    assert(M::ToJson(int_key_values) == M::IntStringMapToJson(int_key_values));
    assert(M::ToJson(int_int_json) == M::IntIntMapToJson(int_int_json));
    assert(M::ToJson(int_uint_json) == M::IntUIntMapToJson(int_uint_json));
    assert(M::ToJson(int_bool_json) == M::IntBoolMapToJson(int_bool_json));
    assert(M::ToJson(int_float_json) == M::IntFloatMapToJson(int_float_json));
    assert(M::ToMsgp(string_map) == M::StringMapToMsgp(string_map));
    assert(M::ToMsgp(numbers) == M::StringIntMapToMsgp(numbers));
    assert(M::ToMsgp(unsigned_values) == M::StringUIntMapToMsgp(unsigned_values));
    assert(M::ToMsgp(boolean_values) == M::StringBoolMapToMsgp(boolean_values));
    assert(M::ToMsgp(float_values) == M::StringFloatMapToMsgp(float_values));
    assert(M::ToMsgp(int_key_values) == M::IntStringMapToMsgp(int_key_values));
    assert(M::ToMsgp(int_int_json) == M::IntIntMapToMsgp(int_int_json));
    assert(M::ToMsgp(int_uint_json) == M::IntUIntMapToMsgp(int_uint_json));
    assert(M::ToMsgp(int_bool_json) == M::IntBoolMapToMsgp(int_bool_json));
    assert(M::ToMsgp(int_float_json) == M::IntFloatMapToMsgp(int_float_json));

    var int_string_msgp = dictionary<i64, const u8[:]> {};
    M::Put(int_string_msgp, 2, "v");
    let encoded_int_string = M::IntStringMapToMsgp(int_string_msgp);
    assert(encoded_int_string.len == 4 && encoded_int_string[0] == 0x81 && encoded_int_string[1] == 0x02 && encoded_int_string[2] == 0xA1 && encoded_int_string[3] == 'v');
    var int_int_msgp = dictionary<i64, i64> {};
    M::Put(int_int_msgp, 2, -2);
    let encoded_int_int = M::IntIntMapToMsgp(int_int_msgp);
    assert(encoded_int_int.len == 3 && encoded_int_int[0] == 0x81 && encoded_int_int[1] == 0x02 && encoded_int_int[2] == 0xFE);
    var string_uint_msgp = dictionary<const u8[:], u64> {};
    M::Put(string_uint_msgp, "max", 18446744073709551615);
    let encoded_string_uint = M::StringUIntMapToMsgp(string_uint_msgp);
    assert(encoded_string_uint.len == 14 && encoded_string_uint[0] == 0x81 && encoded_string_uint[1] == 0xA3 && encoded_string_uint[5] == 0xCF);
    for index in 6..14 { assert(encoded_string_uint[index] == 0xFF); }
    var int_uint_msgp = dictionary<i64, u64> {};
    M::Put(int_uint_msgp, 2, 18446744073709551615);
    let encoded_int_uint = M::IntUIntMapToMsgp(int_uint_msgp);
    assert(encoded_int_uint.len == 11 && encoded_int_uint[0] == 0x81 && encoded_int_uint[1] == 0x02 && encoded_int_uint[2] == 0xCF);
    for index in 3..11 { assert(encoded_int_uint[index] == 0xFF); }
    var int_bool_msgp = dictionary<i64, bool> {};
    M::Put(int_bool_msgp, 2, true);
    let encoded_int_bool = M::IntBoolMapToMsgp(int_bool_msgp);
    assert(encoded_int_bool.len == 3 && encoded_int_bool[0] == 0x81 && encoded_int_bool[1] == 0x02 && encoded_int_bool[2] == 0xC3);
    var int_float_msgp = dictionary<i64, f64> {};
    M::Put(int_float_msgp, 2, 1.5);
    let encoded_int_float = M::IntFloatMapToMsgp(int_float_msgp);
    assert(encoded_int_float.len == 11 && encoded_int_float[0] == 0x81 && encoded_int_float[1] == 0x02 && encoded_int_float[2] == 0xCB);

    var integer_map = dictionary<i64, bool> {};
    M::Put(integer_map, 2, true);
    M::Put(integer_map, -3, false);
    let joined = M::IntKeysConcat(integer_map, ",");
    assert(contains(split(joined, ","), "2") && contains(split(joined, ","), "-3"));

    assert(M::Delete(numbers, "one"));
    assert(!M::Delete(numbers, "one"));
    M::Clear(numbers);
    assert(M::Keys(numbers).len == 0);
    assert(M::StringMapToJson(string_map).len > 0);
    var ordered_strings = dictionary<const u8[:], const u8[:]> {};
    M::Put(ordered_strings, "z", "last");
    M::Put(ordered_strings, "a", "first");
    M::Put(ordered_strings, "m", "middle");
    assert(M::StringMapToJson(ordered_strings) == "{\"a\":\"first\",\"m\":\"middle\",\"z\":\"last\"}");
    let sorted_string_keys = M::SortedKeys(ordered_strings);
    assert(sorted_string_keys.len == 3 && sorted_string_keys[0] == "a" && sorted_string_keys[1] == "m" && sorted_string_keys[2] == "z");
    assert(M::ToJsonPretty(ordered_strings) == "{\n  \"a\": \"first\",\n  \"m\": \"middle\",\n  \"z\": \"last\"\n}");

    var display_strings = dictionary<const u8[:], const u8[:]> {};
    M::Put(display_strings, "b", "2");
    M::Put(display_strings, "a", "1");
    assert(M::Pretty(display_strings, ",") == "a 1b 2,");
    assert(M::PrettyFunc(display_strings, ",", pretty_identity) == "a 1,b 2,");

    var pretty_func_record = PrettyFormatterRecord { Name: "Ada", Score: 7 };
    var pretty_func_pointer = PrettyFormatterRecord { Name: "Lin", Score: 9 };
    let pretty_func_record_any = pretty_formatter_record_to_any(pretty_func_record);
    let pretty_func_pointer_any = pretty_formatter_record_to_any(pretty_func_pointer);
    let pretty_func_nil_pointer = X::AnyNull();
    let pretty_func_stringer = X::AnyString("ready");
    var pretty_func_builder = X::AnyMapBegin();
    assert(X::AnyMapAppendString(pretty_func_builder, "stringer", pretty_func_stringer));
    assert(X::AnyMapAppendString(pretty_func_builder, "record", pretty_func_record_any));
    assert(X::AnyMapAppendString(pretty_func_builder, "pointer", pretty_func_pointer_any));
    assert(X::AnyMapAppendString(pretty_func_builder, "nilPointer", pretty_func_nil_pointer));
    let pretty_func_map = X::AnyMapFinish(pretty_func_builder);
    let pretty_func_text, pretty_func_ok = M::PrettyFunc(pretty_func_map, "|") {
        key, value => pretty_any_formatter(key, value)
    };
    assert(
        pretty_func_ok &&
            pretty_func_text == "nilPointer <nil>|pointer Lin/9|record Ada/7|stringer status:ready|",
    );

    var pretty_func_empty_builder = X::AnyMapBegin();
    let pretty_func_empty = X::AnyMapFinish(pretty_func_empty_builder);
    let pretty_func_empty_text, pretty_func_empty_ok = M::PrettyFunc(pretty_func_empty, "|") {
        key, value => pretty_any_formatter(key, value)
    };
    assert(pretty_func_empty_ok && pretty_func_empty_text == "");

    let pretty_func_non_map = X::AnyInt(1);
    let _, pretty_func_non_map_ok = M::PrettyFunc(pretty_func_non_map, "|") {
        key, value => pretty_any_formatter(key, value)
    };
    assert(!pretty_func_non_map_ok);

    let pretty_func_nil_root = X::AnyNull();
    let pretty_func_nil_text, pretty_func_nil_ok = M::PrettyFunc(pretty_func_nil_root, "|") {
        key, value => pretty_any_formatter(key, value)
    };
    assert(pretty_func_nil_ok && pretty_func_nil_text == "");

    var pretty_func_duplicate_builder = X::AnyMapBegin();
    let pretty_func_duplicate_value = X::AnyString("same");
    assert(X::AnyMapAppendString(pretty_func_duplicate_builder, "duplicate", pretty_func_duplicate_value));
    assert(X::AnyMapAppendString(pretty_func_duplicate_builder, "duplicate", pretty_func_duplicate_value));
    let pretty_func_duplicate = X::AnyMapFinish(pretty_func_duplicate_builder);
    let _, pretty_func_duplicate_ok = M::PrettyFunc(pretty_func_duplicate, "|") {
        key, value => pretty_any_formatter(key, value)
    };
    assert(!pretty_func_duplicate_ok);

    var pretty_func_non_string_builder = X::AnyMapBegin();
    let pretty_func_non_string_value = X::AnyString("value");
    assert(X::AnyMapAppendInt(pretty_func_non_string_builder, 1, pretty_func_non_string_value));
    let pretty_func_non_string = X::AnyMapFinish(pretty_func_non_string_builder);
    let _, pretty_func_non_string_ok = M::PrettyFunc(pretty_func_non_string, "|") {
        key, value => pretty_any_formatter(key, value)
    };
    assert(!pretty_func_non_string_ok);

    let pretty_fixture_source = L::ReadFile("M/testdata/map_pretty_any.json");
    assert(pretty_fixture_source.len > 0);
    let pretty_fixture, pretty_fixture_ok = X::AnyFromJson(pretty_fixture_source);
    assert(pretty_fixture_ok);
    let pretty_cases, pretty_cases_found = X::AnyMapGetString(pretty_fixture, "cases");
    assert(pretty_cases_found);
    let pretty_case_count, pretty_case_count_ok = X::AnyArrayLen(pretty_cases);
    assert(pretty_case_count_ok);
    for index in pretty_case_count {
        let pretty_case, pretty_case_found = X::AnyArrayAt(pretty_cases, index);
        assert(pretty_case_found);
        let pretty_input, pretty_input_found = X::AnyMapGetString(pretty_case, "input");
        let pretty_separator_value, pretty_separator_found = X::AnyMapGetString(pretty_case, "separator");
        let pretty_separator, pretty_separator_ok = X::AnyAsString(pretty_separator_value);
        let pretty_want_value, pretty_want_found = X::AnyMapGetString(pretty_case, "want");
        let pretty_want, pretty_want_ok = X::AnyAsString(pretty_want_value);
        assert(pretty_input_found && pretty_separator_found && pretty_separator_ok && pretty_want_found && pretty_want_ok);
        let pretty_got, pretty_got_ok = M::Pretty(pretty_input, pretty_separator);
        if !pretty_got_ok || pretty_got != pretty_want {
            print("SX.Pretty fixture ", index, " mismatch: ", pretty_got, " want ", pretty_want, " ok ", pretty_got_ok);
        }
        assert(pretty_got_ok && pretty_got == pretty_want);
    }

    let pretty_timestamp_fixture = L::ReadFile("M/testdata/map_pretty_timestamp.json");
    assert(pretty_timestamp_fixture.len > 0);
    var pretty_timestamp_tree = S::JsonTree { .. };
    assert(S::JsonParseTree(pretty_timestamp_tree, pretty_timestamp_fixture));
    let pretty_timestamp_cases = S::JsonTreeMember(S::JsonTreeRoot(pretty_timestamp_tree), "cases");
    assert(S::JsonTreeKind(pretty_timestamp_cases) == S::JSON_KIND_ARRAY);
    for index in S::JsonTreeCount(pretty_timestamp_cases) {
        let pretty_timestamp_case = S::JsonTreeElement(pretty_timestamp_cases, index);
        let pretty_timestamp_key, pretty_timestamp_key_ok = S::JsonTreeAsString(
            S::JsonTreeMember(pretty_timestamp_case, "key"),
        );
        let pretty_timestamp_seconds, pretty_timestamp_seconds_ok = S::JsonTreeAsInt(
            S::JsonTreeMember(pretty_timestamp_case, "unix_seconds"),
        );
        let pretty_timestamp_nanos, pretty_timestamp_nanos_ok = S::JsonTreeAsInt(
            S::JsonTreeMember(pretty_timestamp_case, "nanoseconds"),
        );
        let pretty_timestamp_want, pretty_timestamp_want_ok = S::JsonTreeAsString(
            S::JsonTreeMember(pretty_timestamp_case, "want"),
        );
        assert(
            pretty_timestamp_key_ok && pretty_timestamp_seconds_ok && pretty_timestamp_nanos_ok &&
                pretty_timestamp_want_ok,
        );
        let pretty_timestamp_value = X::AnyTimestamp(X::Timestamp {
            UnixSeconds: pretty_timestamp_seconds,
            Nanoseconds: pretty_timestamp_nanos,
        });
        assert(X::AnyIsValid(pretty_timestamp_value));
        assert_pretty_nested_entry(pretty_timestamp_key, pretty_timestamp_value, pretty_timestamp_want);
    }

    var pretty_binary_builder = X::AnyMapBegin();
    let pretty_binary_value = X::AnyBinary("\x00\xFF");
    assert(X::AnyMapAppendString(pretty_binary_builder, "bytes", pretty_binary_value));
    let pretty_binary_map = X::AnyMapFinish(pretty_binary_builder);
    let pretty_binary_text, pretty_binary_ok = M::Pretty(pretty_binary_map, "|");
    assert(pretty_binary_ok && pretty_binary_text == "bytes [0 255]|");

    var pretty_float32_msgp: u8[>..] = [];
    S::MsgpAppendFloat32(pretty_float32_msgp, 0.1);
    let pretty_float32_value, pretty_float32_value_ok = X::AnyFromMsgp(pretty_float32_msgp);
    assert(pretty_float32_value_ok);
    var pretty_float32_builder = X::AnyMapBegin();
    assert(X::AnyMapAppendString(pretty_float32_builder, "float32", pretty_float32_value));
    let pretty_float32_map = X::AnyMapFinish(pretty_float32_builder);
    let pretty_float32_text, pretty_float32_ok = M::Pretty(pretty_float32_map, "|");
    assert(pretty_float32_ok && pretty_float32_text == "float32 0.1|");

    var pretty_float32_large_msgp: u8[>..] = [];
    S::MsgpAppendFloat32(pretty_float32_large_msgp, 1000000.0);
    let pretty_float32_large_value, pretty_float32_large_value_ok = X::AnyFromMsgp(pretty_float32_large_msgp);
    assert(pretty_float32_large_value_ok);
    var pretty_float32_large_builder = X::AnyMapBegin();
    assert(X::AnyMapAppendString(pretty_float32_large_builder, "float32", pretty_float32_large_value));
    let pretty_float32_large_map = X::AnyMapFinish(pretty_float32_large_builder);
    let pretty_float32_large_text, pretty_float32_large_ok = M::Pretty(pretty_float32_large_map, "|");
    assert(pretty_float32_large_ok && pretty_float32_large_text == "float32 1e+06|");

    var pretty_float32_small_msgp: u8[>..] = [];
    S::MsgpAppendFloat32(pretty_float32_small_msgp, 0.00001);
    let pretty_float32_small_value, pretty_float32_small_value_ok = X::AnyFromMsgp(pretty_float32_small_msgp);
    assert(pretty_float32_small_value_ok);
    var pretty_float32_small_builder = X::AnyMapBegin();
    assert(X::AnyMapAppendString(pretty_float32_small_builder, "float32", pretty_float32_small_value));
    let pretty_float32_small_map = X::AnyMapFinish(pretty_float32_small_builder);
    let pretty_float32_small_text, pretty_float32_small_ok = M::Pretty(pretty_float32_small_map, "|");
    assert(pretty_float32_small_ok && pretty_float32_small_text == "float32 1e-05|");

    var pretty_float32_boundary_msgp: u8[>..] = [];
    S::MsgpAppendFloat32(pretty_float32_boundary_msgp, 0.0001);
    let pretty_float32_boundary_value, pretty_float32_boundary_value_ok = X::AnyFromMsgp(pretty_float32_boundary_msgp);
    assert(pretty_float32_boundary_value_ok);
    var pretty_float32_boundary_builder = X::AnyMapBegin();
    assert(X::AnyMapAppendString(pretty_float32_boundary_builder, "float32", pretty_float32_boundary_value));
    let pretty_float32_boundary_map = X::AnyMapFinish(pretty_float32_boundary_builder);
    let pretty_float32_boundary_text, pretty_float32_boundary_ok = M::Pretty(pretty_float32_boundary_map, "|");
    assert(pretty_float32_boundary_ok && pretty_float32_boundary_text == "float32 0.0001|");

    var pretty_float32_negative_zero_msgp: u8[>..] = [];
    S::MsgpAppendFloat32(pretty_float32_negative_zero_msgp, -0.0);
    let pretty_float32_negative_zero_value, pretty_float32_negative_zero_value_ok = X::AnyFromMsgp(pretty_float32_negative_zero_msgp);
    assert(pretty_float32_negative_zero_value_ok);
    var pretty_float32_negative_zero_builder = X::AnyMapBegin();
    assert(X::AnyMapAppendString(pretty_float32_negative_zero_builder, "float32", pretty_float32_negative_zero_value));
    let pretty_float32_negative_zero_map = X::AnyMapFinish(pretty_float32_negative_zero_builder);
    let pretty_float32_negative_zero_text, pretty_float32_negative_zero_ok = M::Pretty(pretty_float32_negative_zero_map, "|");
    assert(pretty_float32_negative_zero_ok && pretty_float32_negative_zero_text == "float32 -0|");

    var pretty_integer_key_builder = X::AnyMapBegin();
    let pretty_integer_key_value = X::AnyString("two");
    assert(X::AnyMapAppendInt(pretty_integer_key_builder, 2, pretty_integer_key_value));
    let pretty_integer_key_map = X::AnyMapFinish(pretty_integer_key_builder);
    var pretty_nested_integer_key_builder = X::AnyMapBegin();
    assert(X::AnyMapAppendString(pretty_nested_integer_key_builder, "nested", pretty_integer_key_map));
    let pretty_nested_integer_key_map = X::AnyMapFinish(pretty_nested_integer_key_builder);
    let pretty_nested_integer_key_text, pretty_nested_integer_key_ok = M::Pretty(pretty_nested_integer_key_map, "|");
    assert(pretty_nested_integer_key_ok && pretty_nested_integer_key_text == "nested map[2:two]|");

    var pretty_signed_keys_builder = X::AnyMapBegin();
    let pretty_signed_ten = X::AnyString("ten");
    let pretty_signed_negative = X::AnyString("negative");
    let pretty_signed_two = X::AnyString("two");
    assert(X::AnyMapAppendInt(pretty_signed_keys_builder, 10, pretty_signed_ten));
    assert(X::AnyMapAppendInt(pretty_signed_keys_builder, -2, pretty_signed_negative));
    assert(X::AnyMapAppendInt(pretty_signed_keys_builder, 2, pretty_signed_two));
    let pretty_signed_keys = X::AnyMapFinish(pretty_signed_keys_builder);
    assert_pretty_nested_entry("signed", pretty_signed_keys, "signed map[-2:negative 2:two 10:ten]|");

    var pretty_unsigned_keys_builder = X::AnyMapBegin();
    let pretty_unsigned_ten = X::AnyString("ten");
    let pretty_unsigned_two = X::AnyString("two");
    assert(X::AnyMapAppendUInt(pretty_unsigned_keys_builder, 10, pretty_unsigned_ten));
    assert(X::AnyMapAppendUInt(pretty_unsigned_keys_builder, 2, pretty_unsigned_two));
    let pretty_unsigned_keys = X::AnyMapFinish(pretty_unsigned_keys_builder);
    assert_pretty_nested_entry("unsigned", pretty_unsigned_keys, "unsigned map[2:two 10:ten]|");

    var pretty_boolean_keys_builder = X::AnyMapBegin();
    let pretty_boolean_false = X::AnyString("false");
    let pretty_boolean_true = X::AnyString("true");
    let pretty_boolean_false_key = X::AnyBool(false);
    let pretty_boolean_true_key = X::AnyBool(true);
    assert(X::AnyMapAppend(pretty_boolean_keys_builder, pretty_boolean_true_key, pretty_boolean_true));
    assert(X::AnyMapAppend(pretty_boolean_keys_builder, pretty_boolean_false_key, pretty_boolean_false));
    let pretty_boolean_keys = X::AnyMapFinish(pretty_boolean_keys_builder);
    assert_pretty_nested_entry("boolean", pretty_boolean_keys, "boolean map[false:false true:true]|");

    var pretty_float_keys_builder = X::AnyMapBegin();
    let pretty_float_high = X::AnyString("high");
    let pretty_float_low = X::AnyString("low");
    let pretty_float_high_key = X::AnyFloat(2.5);
    let pretty_float_low_key = X::AnyFloat(-1.25);
    assert(X::AnyMapAppend(pretty_float_keys_builder, pretty_float_high_key, pretty_float_high));
    assert(X::AnyMapAppend(pretty_float_keys_builder, pretty_float_low_key, pretty_float_low));
    let pretty_float_keys = X::AnyMapFinish(pretty_float_keys_builder);
    assert_pretty_nested_entry("float", pretty_float_keys, "float map[-1.25:low 2.5:high]|");

    var pretty_string_keys_builder = X::AnyMapBegin();
    let pretty_string_last = X::AnyString("last");
    let pretty_string_first = X::AnyString("first");
    let pretty_string_last_key = X::AnyString("z");
    let pretty_string_first_key = X::AnyString("a");
    assert(X::AnyMapAppend(pretty_string_keys_builder, pretty_string_last_key, pretty_string_last));
    assert(X::AnyMapAppend(pretty_string_keys_builder, pretty_string_first_key, pretty_string_first));
    let pretty_string_keys = X::AnyMapFinish(pretty_string_keys_builder);
    assert_pretty_nested_entry("string", pretty_string_keys, "string map[a:first z:last]|");

    var pretty_mixed_keys_builder = X::AnyMapBegin();
    let pretty_mixed_int_value = X::AnyString("integer");
    let pretty_mixed_string_value = X::AnyString("string");
    let pretty_mixed_string_key = X::AnyString("key");
    assert(X::AnyMapAppendInt(pretty_mixed_keys_builder, 1, pretty_mixed_int_value));
    assert(X::AnyMapAppend(pretty_mixed_keys_builder, pretty_mixed_string_key, pretty_mixed_string_value));
    let pretty_mixed_keys = X::AnyMapFinish(pretty_mixed_keys_builder);
    var pretty_mixed_root_builder = X::AnyMapBegin();
    assert(X::AnyMapAppendString(pretty_mixed_root_builder, "mixed", pretty_mixed_keys));
    let pretty_mixed_root = X::AnyMapFinish(pretty_mixed_root_builder);
    let _, pretty_mixed_keys_ok = M::Pretty(pretty_mixed_root, "|");
    assert(!pretty_mixed_keys_ok);

    let pretty_extension_value = X::AnyExtension(5, "raw");
    var pretty_extension_builder = X::AnyMapBegin();
    assert(X::AnyMapAppendString(pretty_extension_builder, "extension", pretty_extension_value));
    let pretty_extension_map = X::AnyMapFinish(pretty_extension_builder);
    let _, pretty_extension_ok = M::Pretty(pretty_extension_map, "|");
    assert(!pretty_extension_ok);

    let pretty_malformed_timestamp = X::AnyExtension(-1, "raw");
    var pretty_malformed_timestamp_builder = X::AnyMapBegin();
    assert(X::AnyMapAppendString(pretty_malformed_timestamp_builder, "timestamp", pretty_malformed_timestamp));
    let pretty_malformed_timestamp_map = X::AnyMapFinish(pretty_malformed_timestamp_builder);
    let _, pretty_malformed_timestamp_ok = M::Pretty(pretty_malformed_timestamp_map, "|");
    assert(!pretty_malformed_timestamp_ok);

    let pretty_scalar_value = X::AnyInt(1);
    let _, pretty_scalar_ok = M::Pretty(pretty_scalar_value, "|");
    assert(!pretty_scalar_ok);

    var pretty_non_string_root_builder = X::AnyMapBegin();
    let pretty_non_string_root_value = X::AnyString("value");
    assert(X::AnyMapAppendInt(pretty_non_string_root_builder, 1, pretty_non_string_root_value));
    let pretty_non_string_root = X::AnyMapFinish(pretty_non_string_root_builder);
    let _, pretty_non_string_root_ok = M::Pretty(pretty_non_string_root, "|");
    assert(!pretty_non_string_root_ok);

    var pretty_duplicate_root_builder = X::AnyMapBegin();
    assert(X::AnyMapAppendString(pretty_duplicate_root_builder, "same", pretty_non_string_root_value));
    assert(X::AnyMapAppendString(pretty_duplicate_root_builder, "same", pretty_non_string_root_value));
    let pretty_duplicate_root = X::AnyMapFinish(pretty_duplicate_root_builder);
    let _, pretty_duplicate_root_ok = M::Pretty(pretty_duplicate_root, "|");
    assert(!pretty_duplicate_root_ok);
    var scylla_strings = dictionary<const u8[:], const u8[:]> {};
    M::Put(scylla_strings, "z'", "O'K");
    M::Put(scylla_strings, "a", "v");
    assert(M::ToScylla(scylla_strings) == "{'a':'v','z&apos;':'O&apos;K','':''}");
    var scylla_ordered = dictionary<const u8[:], const u8[:]> {};
    M::Put(scylla_ordered, "h", "8");
    M::Put(scylla_ordered, "a", "1");
    M::Put(scylla_ordered, "g", "7");
    M::Put(scylla_ordered, "b", "2");
    M::Put(scylla_ordered, "f", "6");
    M::Put(scylla_ordered, "c", "3");
    M::Put(scylla_ordered, "e", "5");
    M::Put(scylla_ordered, "d", "4");
    assert(M::ToScylla(scylla_ordered) == "{'a':'1','b':'2','c':'3','d':'4','e':'5','f':'6','g':'7','h':'8','':''}");
    let empty_strings = dictionary<const u8[:], const u8[:]> {};
    assert(M::Pretty(empty_strings, ",") == "");
    assert(M::PrettyFunc(empty_strings, ",", pretty_identity) == "");
    assert(M::ToScylla(empty_strings) == "{'':''}");

    let into_json, into_json_ok = M::IntoJson(boolean_values);
    assert(into_json_ok && into_json == M::ToJson(boolean_values));
    let into_msgp, into_msgp_ok = M::IntoMsgp(boolean_values);
    assert(into_msgp_ok && into_msgp == M::ToMsgp(boolean_values));
    let into_pretty, into_pretty_ok = M::IntoJsonPretty(boolean_values);
    assert(into_pretty_ok && into_pretty == M::ToJsonPretty(boolean_values));

    var scalar_strings = dictionary<const u8[:], const u8[:]> {};
    M::Put(scalar_strings, "int", "-12");
    M::Put(scalar_strings, "uint", "42");
    M::Put(scalar_strings, "float", "3.5");
    M::Put(scalar_strings, "invalid", "not a number");
    assert(M::GetStr(scalar_strings, "int") == "-12");
    assert(M::GetInt(scalar_strings, "int") == -12);
    assert(M::GetUint(scalar_strings, "uint") == 42);
    assert(M::GetFloat(scalar_strings, "float") == 3.5);
    assert(M::GetInt(scalar_strings, "invalid") == 0);
    assert(M::GetUint(scalar_strings, "invalid") == 0);
    assert(M::GetFloat(scalar_strings, "invalid") == 0.0);
    assert(M::GetStr(scalar_strings, "missing") == "");
    assert(M::GetInt(scalar_strings, "missing") == 0);
    assert(M::GetUint(scalar_strings, "missing") == 0);
    assert(M::GetFloat(scalar_strings, "missing") == 0.0);

    var ordered_ints = dictionary<const u8[:], i64> {};
    M::Put(ordered_ints, "z", 3);
    M::Put(ordered_ints, "a", 1);
    M::Put(ordered_ints, "m", 2);
    assert(M::StringIntMapToJson(ordered_ints) == "{\"a\":1,\"m\":2,\"z\":3}");
    let sorted_string_int_keys = M::SortedKeys(ordered_ints);
    assert(sorted_string_int_keys.len == 3 && sorted_string_int_keys[0] == "a" && sorted_string_int_keys[1] == "m" && sorted_string_int_keys[2] == "z");
    assert(M::ToJsonPretty(ordered_ints) == "{\n  \"a\": 1,\n  \"m\": 2,\n  \"z\": 3\n}");

    let sorted_int_keys = M::SortedKeys(ordered_int_strings);
    assert(sorted_int_keys.len == 3 && sorted_int_keys[0] == -2 && sorted_int_keys[1] == 2 && sorted_int_keys[2] == 10);
    assert(M::ToJsonPretty(ordered_int_strings) == "{\n  \"-2\": \"negative\",\n  \"10\": \"ten\",\n  \"2\": \"two\"\n}");
    let encoded_strings = M::StringMapToMsgp(ordered_strings);
    let expected_strings: u8[9] = [0x83, 0xA1, 'a', 0xA5, 'f', 'i', 'r', 's', 't'];
    assert(encoded_strings[0..9] == expected_strings);
    let empty_map = dictionary<const u8[:], i64> {};
    assert(M::StringIntMapToMsgp(empty_map).len == 1 && M::StringIntMapToMsgp(empty_map)[0] == 0x80);
    assert(M::ToJsonPretty(empty_map) == "{}");

    var ints_for_msgp = dictionary<const u8[:], i64> {};
    M::Put(ints_for_msgp, "a", -2);
    let encoded_int_map = M::StringIntMapToMsgp(ints_for_msgp);
    assert(encoded_int_map.len == 4 && encoded_int_map[0] == 0x81 && encoded_int_map[3] == 0xFE);
    var bools_for_msgp = dictionary<const u8[:], bool> {};
    M::Put(bools_for_msgp, "a", true);
    let encoded_bool_map = M::StringBoolMapToMsgp(bools_for_msgp);
    assert(encoded_bool_map.len == 4 && encoded_bool_map[3] == 0xC3);
    var floats_for_msgp = dictionary<const u8[:], f64> {};
    M::Put(floats_for_msgp, "a", 1.5);
    let encoded_float_map = M::StringFloatMapToMsgp(floats_for_msgp);
    assert(encoded_float_map.len == 12 && encoded_float_map[3] == 0xCB && encoded_float_map[4] == 0x3F);

    let dynamic_map, dynamic_map_ok = X::AnyFromJson("{\"angka\":\"dia\",\"buah\":123,\"nested\":{\"ok\":true}}");
    let dynamic_map_json, dynamic_map_json_ok = M::ToJson(dynamic_map);
    assert(dynamic_map_ok && dynamic_map_json_ok);
    assert(dynamic_map_json == "{\"angka\":\"dia\",\"buah\":123,\"nested\":{\"ok\":true}}");

    var from_json_existing, from_json_existing_ok = X::AnyMapFromJson(
        "{\"keep\":1,\"replace\":\"old\",\"remove\":true}",
    );
    assert(from_json_existing_ok);
    assert(M::FromJson(from_json_existing, "{\"replace\":2,\"nested\":{\"ok\":true}}"));
    let from_json_keep, from_json_keep_ok = X::AnyMapGetString(from_json_existing, "keep");
    let from_json_keep_int, from_json_keep_int_ok = X::AnyAsInt(from_json_keep);
    let from_json_replaced, from_json_replaced_ok = X::AnyMapGetString(from_json_existing, "replace");
    let from_json_replaced_float, from_json_replaced_float_ok = X::AnyAsFloat(from_json_replaced);
    let from_json_removed, from_json_removed_ok = X::AnyMapGetString(from_json_existing, "remove");
    let from_json_removed_bool, from_json_removed_bool_ok = X::AnyAsBool(from_json_removed);
    let from_json_nested, from_json_nested_ok = X::AnyMapGetString(from_json_existing, "nested");
    let from_json_nested_json, from_json_nested_json_ok = X::AnyToJson(from_json_nested);
    assert(from_json_keep_ok && from_json_keep_int_ok && from_json_keep_int == 1);
    assert(from_json_replaced_ok && from_json_replaced_float_ok && X::AnyKind(from_json_replaced) == X::AnyKindFloat && from_json_replaced_float == 2.0);
    assert(from_json_removed_ok && from_json_removed_bool_ok && from_json_removed_bool);
    assert(from_json_nested_ok && from_json_nested_json_ok && from_json_nested_json == "{\"ok\":true}");

    var from_json_numeric_builder = X::AnyMapBegin();
    let from_json_numeric_keep = X::AnyBool(true);
    let from_json_numeric_old = X::AnyString("old");
    assert(X::AnyMapAppendString(from_json_numeric_builder, "keep", from_json_numeric_keep));
    assert(X::AnyMapAppendString(from_json_numeric_builder, "replace", from_json_numeric_old));
    var from_json_numeric = X::AnyMapFinish(from_json_numeric_builder);
    assert(M::FromJson(from_json_numeric, "{\"replace\":1,\"large\":9007199254740993,\"nested\":{\"n\":2},\"array\":[3]}"));
    let from_json_numeric_replace, from_json_numeric_replace_ok = X::AnyMapGetString(from_json_numeric, "replace");
    let from_json_numeric_large, from_json_numeric_large_ok = X::AnyMapGetString(from_json_numeric, "large");
    let from_json_numeric_replace_float, from_json_numeric_replace_float_ok = X::AnyAsFloat(from_json_numeric_replace);
    let from_json_numeric_large_float, from_json_numeric_large_float_ok = X::AnyAsFloat(from_json_numeric_large);
    let from_json_numeric_nested, from_json_numeric_nested_ok = X::AnyMapGetString(from_json_numeric, "nested");
    let from_json_numeric_nested_value, from_json_numeric_nested_value_ok = X::AnyMapGetString(from_json_numeric_nested, "n");
    let from_json_numeric_nested_float, from_json_numeric_nested_float_ok = X::AnyAsFloat(from_json_numeric_nested_value);
    let from_json_numeric_array, from_json_numeric_array_ok = X::AnyMapGetString(from_json_numeric, "array");
    let from_json_numeric_array_value, from_json_numeric_array_value_ok = X::AnyArrayAt(from_json_numeric_array, 0);
    let from_json_numeric_array_float, from_json_numeric_array_float_ok = X::AnyAsFloat(from_json_numeric_array_value);
    let from_json_numeric_keep, from_json_numeric_keep_ok = X::AnyMapGetString(from_json_numeric, "keep");
    let from_json_numeric_keep_bool, from_json_numeric_keep_bool_ok = X::AnyAsBool(from_json_numeric_keep);
    assert(X::AnyKind(from_json_numeric_replace) == X::AnyKindFloat);
    assert(X::AnyKind(from_json_numeric_large) == X::AnyKindFloat);
    assert(X::AnyKind(from_json_numeric_nested_value) == X::AnyKindFloat);
    assert(X::AnyKind(from_json_numeric_array_value) == X::AnyKindFloat);
    assert(from_json_numeric_replace_ok && from_json_numeric_replace_float_ok && from_json_numeric_replace_float == 1.0);
    assert(from_json_numeric_large_ok && from_json_numeric_large_float_ok && from_json_numeric_large_float == 9007199254740992.0);
    assert(from_json_numeric_nested_ok && from_json_numeric_nested_value_ok && from_json_numeric_nested_float_ok && from_json_numeric_nested_float == 2.0);
    assert(from_json_numeric_array_ok && from_json_numeric_array_value_ok && from_json_numeric_array_float_ok && from_json_numeric_array_float == 3.0);
    assert(from_json_numeric_keep_ok && from_json_numeric_keep_bool_ok && from_json_numeric_keep_bool);
    let from_json_before_invalid, from_json_before_invalid_ok = X::AnyToJson(from_json_existing);
    assert(from_json_before_invalid_ok);
    assert(!M::FromJson(from_json_existing, "{\"a\":123,\"b\":\"abc\""));
    assert(!M::FromJson(from_json_existing, "{bad json}"));
    assert(!M::FromJson(from_json_existing, "[1,2]"));
    assert(!M::FromJson(from_json_existing, "{}"));
    let from_json_after_invalid, from_json_after_invalid_ok = X::AnyToJson(from_json_existing);
    assert(from_json_after_invalid_ok && from_json_after_invalid == from_json_before_invalid);
    var from_json_empty = X::AnyInvalid();
    assert(M::FromJson(from_json_empty, "{\"ready\":true}"));
    assert(X::AnyKind(from_json_empty) == X::AnyKindMap);
    let from_json_empty_before_null, from_json_empty_before_null_ok = X::AnyToJson(from_json_empty);
    assert(from_json_empty_before_null_ok);
    assert(M::FromJson(from_json_empty, "null"));
    let from_json_empty_after_null, from_json_empty_after_null_ok = X::AnyToJson(from_json_empty);
    assert(from_json_empty_after_null_ok && from_json_empty_after_null == from_json_empty_before_null);
    var null_on_invalid = X::AnyInvalid();
    assert(M::FromJson(null_on_invalid, "null"));
    assert(X::AnyKind(null_on_invalid) == X::AnyKindInvalid);
    var from_json_non_string_builder = X::AnyMapBegin();
    let from_json_non_string_value = X::AnyInt(1);
    assert(X::AnyMapAppendInt(from_json_non_string_builder, 1, from_json_non_string_value));
    var from_json_non_string = X::AnyMapFinish(from_json_non_string_builder);
    let from_json_non_string_before = X::AnyToMsgp(from_json_non_string);
    assert(!M::FromJson(from_json_non_string, "{\"ready\":true}"));
    assert(X::AnyToMsgp(from_json_non_string) == from_json_non_string_before);

    var integer_key_map_builder = X::AnyMapBegin();
    let integer_key_negative_value = X::AnyString("negative");
    let integer_key_nested_value, integer_key_nested_ok = X::AnyFromJson("{\"enabled\":true}");
    assert(integer_key_nested_ok);
    assert(X::AnyMapAppendInt(integer_key_map_builder, -2, integer_key_negative_value));
    assert(X::AnyMapAppendInt(integer_key_map_builder, 10, integer_key_nested_value));
    let integer_key_map = X::AnyMapFinish(integer_key_map_builder);
    let string_key_map, string_key_map_ok = M::ToSX(integer_key_map);
    let negative_key_value, negative_key_value_ok = X::AnyMapGetString(string_key_map, "-2");
    let negative_key_text, negative_key_text_ok = X::AnyAsString(negative_key_value);
    let converted_nested_value, converted_nested_value_ok = X::AnyMapGetString(string_key_map, "10");
    let converted_nested_json, converted_nested_json_ok = X::AnyToJson(converted_nested_value);
    assert(string_key_map_ok && X::AnyKind(string_key_map) == X::AnyKindMap);
    assert(negative_key_value_ok && negative_key_text_ok && negative_key_text == "negative");
    assert(converted_nested_value_ok && converted_nested_json_ok && converted_nested_json == "{\"enabled\":true}");
    let string_key_map_json, string_key_map_json_ok = M::ToJson(string_key_map);
    assert(string_key_map_json_ok && string_key_map_json == "{\"-2\":\"negative\",\"10\":{\"enabled\":true}}");
    let non_integer_key_map, non_integer_key_map_ok = X::AnyFromJson("{\"1\":\"text key\"}");
    let rejected_to_sx, rejected_to_sx_ok = M::ToSX(non_integer_key_map);
    assert(non_integer_key_map_ok && !rejected_to_sx_ok);
    assert(X::AnyKind(rejected_to_sx) == X::AnyKindInvalid);
    var maximum_integer_key_builder = X::AnyMapBegin();
    let maximum_integer_key_value = X::AnyBool(true);
    assert(X::AnyMapAppendUInt(maximum_integer_key_builder, 9223372036854775807, maximum_integer_key_value));
    let maximum_integer_key_map = X::AnyMapFinish(maximum_integer_key_builder);
    let maximum_integer_string_map, maximum_integer_string_map_ok = M::ToSX(maximum_integer_key_map);
    let maximum_integer_value, maximum_integer_value_ok = X::AnyMapGetString(maximum_integer_string_map, "9223372036854775807");
    let maximum_integer_bool, maximum_integer_bool_ok = X::AnyAsBool(maximum_integer_value);
    assert(maximum_integer_string_map_ok && maximum_integer_value_ok && maximum_integer_bool_ok && maximum_integer_bool);
    var overflow_integer_key_builder = X::AnyMapBegin();
    assert(X::AnyMapAppendUInt(overflow_integer_key_builder, 9223372036854775808, maximum_integer_key_value));
    let overflow_integer_key_map = X::AnyMapFinish(overflow_integer_key_builder);
    let rejected_overflow_key, rejected_overflow_key_ok = M::ToSX(overflow_integer_key_map);
    assert(!rejected_overflow_key_ok && X::AnyKind(rejected_overflow_key) == X::AnyKindInvalid);
    var minimum_integer_key_builder = X::AnyMapBegin();
    let minimum_integer_key_value = X::AnyString("minimum");
    assert(X::AnyMapAppendInt(minimum_integer_key_builder, -9223372036854775808, minimum_integer_key_value));
    let minimum_integer_key_map = X::AnyMapFinish(minimum_integer_key_builder);
    let minimum_integer_string_map, minimum_integer_string_map_ok = M::ToSX(minimum_integer_key_map);
    let minimum_integer_string_value, minimum_integer_string_value_ok =
        X::AnyMapGetString(minimum_integer_string_map, "-9223372036854775808");
    let minimum_integer_text, minimum_integer_text_ok = X::AnyAsString(minimum_integer_string_value);
    assert(minimum_integer_string_map_ok && minimum_integer_string_value_ok && minimum_integer_text_ok);
    assert(minimum_integer_text == "minimum");

    let dynamic_map_pretty, dynamic_map_pretty_ok = M::ToJsonPretty(dynamic_map);
    let expected_dynamic_map_pretty, expected_dynamic_map_pretty_ok = X::AnyToJsonPretty(dynamic_map);
    let dynamic_map_into_json, dynamic_map_into_json_ok = M::IntoJson(dynamic_map);
    let dynamic_map_into_msgp, dynamic_map_into_msgp_ok = M::IntoMsgp(dynamic_map);
    let dynamic_map_into_pretty, dynamic_map_into_pretty_ok = M::IntoJsonPretty(dynamic_map);
    assert(dynamic_map_pretty_ok && expected_dynamic_map_pretty_ok);
    assert(dynamic_map_pretty == expected_dynamic_map_pretty && dynamic_map_into_pretty == dynamic_map_pretty);
    assert(dynamic_map_into_json_ok && dynamic_map_into_json == dynamic_map_json);
    assert(dynamic_map_into_msgp_ok && dynamic_map_into_msgp == M::ToMsgp(dynamic_map));
    assert(dynamic_map_into_pretty_ok);
    let dynamic_map_msgp, dynamic_map_msgp_ok = M::ToMsgp(dynamic_map);
    let dynamic_map_roundtrip, dynamic_map_roundtrip_ok = X::AnyFromMsgp(dynamic_map_msgp);
    let dynamic_map_roundtrip_json, dynamic_map_roundtrip_json_ok = X::AnyToJson(dynamic_map_roundtrip);
    assert(dynamic_map_msgp_ok && dynamic_map_roundtrip_ok && dynamic_map_roundtrip_json_ok);
    assert(dynamic_map_roundtrip_json == dynamic_map_json);

    let dynamic_getters, dynamic_getters_ok = X::AnyFromJson("{\"i\":7,\"u\":\"8\",\"f\":\"9.5\",\"hex\":\"0x1p2\",\"under\":\"1_2\",\"space\":\" 12 \",\"overflow\":\"1e1000\",\"s1\":10,\"s2\":false,\"u64max\":18446744073709551615,\"b1\":\" false \",\"b2\":\"yes\",\"b3\":0,\"b4\":1,\"none\":null}");
    assert(dynamic_getters_ok);
    var timestamp_string_builder = X::AnyMapBegin();
    let timestamp_string_value = X::AnyTimestamp(X::Timestamp { UnixSeconds: 0, Nanoseconds: 123456000 });
    assert(X::AnyMapAppendString(timestamp_string_builder, "timestamp", timestamp_string_value));
    let timestamp_pre_epoch = X::AnyTimestamp(X::Timestamp { UnixSeconds: -1, Nanoseconds: 987654321 });
    assert(X::AnyMapAppendString(timestamp_string_builder, "pre_epoch", timestamp_pre_epoch));
    let timestamp_zero = X::AnyTimestamp(X::Timestamp { UnixSeconds: -62135596800, Nanoseconds: 0 });
    assert(X::AnyMapAppendString(timestamp_string_builder, "zero", timestamp_zero));
    let timestamp_string_map = X::AnyMapFinish(timestamp_string_builder);
    assert(M::GetStr(timestamp_string_map, "timestamp") == "1970-01-01 00:00:00.123456 +0000 UTC");
    assert(M::GetStr(timestamp_string_map, "pre_epoch") == "1969-12-31 23:59:59.987654321 +0000 UTC");
    assert(M::GetStr(timestamp_string_map, "zero") == "0001-01-01 00:00:00 +0000 UTC");
    assert(M::GetBool(timestamp_string_map, "timestamp"));
    assert(M::GetBool(timestamp_string_map, "zero"));
    let u64_max_string = X::AnyString("18446744073709551615");
    assert(M::Set(dynamic_getters, "u64str", u64_max_string));
    assert(M::GetUint(dynamic_getters, "u64str") == 18446744073709551615);
    let int_binary = X::AnyBinary("123");
    let uint_binary = X::AnyBinary("123");
    let float_binary = X::AnyBinary("3.5");
    assert(M::Set(dynamic_getters, "i_bytes", int_binary));
    assert(M::Set(dynamic_getters, "u_bytes", uint_binary));
    assert(M::Set(dynamic_getters, "f_bytes", float_binary));
    assert(M::GetInt(dynamic_getters, "i_bytes") == 0);
    assert(M::GetUint(dynamic_getters, "u_bytes") == 0);
    assert(M::GetFloat(dynamic_getters, "f_bytes") == 0.0);
    assert(M::GetInt(dynamic_getters, "i") == 7);
    assert(M::GetUint(dynamic_getters, "u") == 8);
    assert(M::GetFloat(dynamic_getters, "f") == 9.5);
    assert(M::GetInt(dynamic_getters, "f") == 9 && M::GetUint(dynamic_getters, "f") == 9);
    assert(M::GetInt(dynamic_getters, "hex") == 4);
    assert(M::GetUint(dynamic_getters, "hex") == 4 && M::GetFloat(dynamic_getters, "hex") == 4.0);
    assert(M::GetInt(dynamic_getters, "under") == 12 && M::GetUint(dynamic_getters, "under") == 12);
    assert(M::GetFloat(dynamic_getters, "under") == 12.0);
    assert(M::GetInt(dynamic_getters, "space") == 0 && M::GetUint(dynamic_getters, "space") == 0);
    assert(M::GetFloat(dynamic_getters, "space") == 0.0 && M::GetFloat(dynamic_getters, "overflow") == 0.0);
    assert(M::GetStr(dynamic_getters, "s1") == "10");
    assert(M::GetStr(dynamic_getters, "s2") == "false");
    assert(M::GetStr(dynamic_getters, "u64max") == "18446744073709551615");
    assert(M::GetStr(dynamic_getters, "b4") == "1");
    assert(M::GetInt(dynamic_getters, "b4") == 1 && M::GetFloat(dynamic_getters, "b4") == 1.0);
    assert(M::GetInt(dynamic_getters, "none") == 0 && M::GetInt(dynamic_getters, "missing") == 0);
    assert(!M::GetBool(dynamic_getters, "b1") && M::GetBool(dynamic_getters, "b2"));
    assert(!M::GetBool(dynamic_getters, "b3") && M::GetBool(dynamic_getters, "b4"));
    assert(!M::GetBool(dynamic_getters, "none") && !M::GetBool(dynamic_getters, "missing"));
    let dynamic_arrays, dynamic_arrays_ok = X::AnyFromJson(map_accessor_fixture);
    assert(dynamic_arrays_ok);
    assert(M::GetIntArr(dynamic_arrays, "int_values") == [0, 1, -2, 3, -4]);
    assert(M::GetIntArr(dynamic_arrays, "string_values") == [6, 6, 7, 1]);
    assert(M::GetIntArr(dynamic_arrays, "empty_values").len == 0);
    assert(M::GetIntArr(dynamic_arrays, "not_array").len == 0);
    assert(M::GetIntArr(dynamic_arrays, "nullable").len == 0);
    assert(M::GetIntArr(dynamic_arrays, "missing").len == 0);
    let dynamic_uint_array, dynamic_uint_array_ok = X::AnyFromJson("{\"values\":[18446744073709551615]}");
    assert(dynamic_uint_array_ok);
    assert(M::GetIntArr(dynamic_uint_array, "values") == [-1]);

    let nil_dynamic_map = X::AnyNull();
    let nil_dynamic_json, nil_dynamic_json_ok = M::ToJson(nil_dynamic_map);
    let nil_dynamic_msgp, nil_dynamic_msgp_ok = M::ToMsgp(nil_dynamic_map);
    assert(nil_dynamic_json_ok && nil_dynamic_json == "null");
    assert(nil_dynamic_msgp_ok && nil_dynamic_msgp == "\xC0");
    let empty_dynamic_map, empty_dynamic_map_ok = X::AnyFromJson("{}");
    let empty_dynamic_json, empty_dynamic_json_ok = M::ToJson(empty_dynamic_map);
    let empty_dynamic_msgp, empty_dynamic_msgp_ok = M::ToMsgp(empty_dynamic_map);
    assert(empty_dynamic_map_ok && empty_dynamic_json_ok && empty_dynamic_json == "{}");
    assert(empty_dynamic_msgp_ok && empty_dynamic_msgp == X::AnyMessagePack(empty_dynamic_map));

    let scalar_dynamic_value = X::AnyInt(7);
    let invalid_dynamic_json, invalid_dynamic_json_ok = M::ToJson(scalar_dynamic_value);
    let invalid_dynamic_msgp, invalid_dynamic_msgp_ok = M::ToMsgp(scalar_dynamic_value);
    let invalid_dynamic_pretty, invalid_dynamic_pretty_ok = M::ToJsonPretty(scalar_dynamic_value);
    let invalid_dynamic_into_json, invalid_dynamic_into_json_ok = M::IntoJson(scalar_dynamic_value);
    let invalid_dynamic_into_msgp, invalid_dynamic_into_msgp_ok = M::IntoMsgp(scalar_dynamic_value);
    let invalid_dynamic_into_pretty, invalid_dynamic_into_pretty_ok = M::IntoJsonPretty(scalar_dynamic_value);
    assert(!invalid_dynamic_json_ok && invalid_dynamic_json.len == 0);
    assert(!invalid_dynamic_msgp_ok && invalid_dynamic_msgp.len == 0);
    assert(!invalid_dynamic_pretty_ok && invalid_dynamic_pretty.len == 0);
    assert(!invalid_dynamic_into_json_ok && invalid_dynamic_into_json.len == 0);
    assert(!invalid_dynamic_into_msgp_ok && invalid_dynamic_into_msgp.len == 0);
    assert(!invalid_dynamic_into_pretty_ok && invalid_dynamic_into_pretty.len == 0);
    let invalid_dynamic_value, invalid_dynamic_value_ok = X::AnyFromMsgp("\xC1");
    let malformed_dynamic_json, malformed_dynamic_json_ok = M::ToJson(invalid_dynamic_value);
    let malformed_dynamic_msgp, malformed_dynamic_msgp_ok = M::ToMsgp(invalid_dynamic_value);
    let malformed_dynamic_pretty, malformed_dynamic_pretty_ok = M::ToJsonPretty(invalid_dynamic_value);
    let _, malformed_dynamic_into_json_ok = M::IntoJson(invalid_dynamic_value);
    let _, malformed_dynamic_into_msgp_ok = M::IntoMsgp(invalid_dynamic_value);
    let _, malformed_dynamic_into_pretty_ok = M::IntoJsonPretty(invalid_dynamic_value);
    assert(!invalid_dynamic_value_ok && !malformed_dynamic_json_ok && malformed_dynamic_json.len == 0);
    assert(!malformed_dynamic_msgp_ok && malformed_dynamic_msgp.len == 0);
    assert(!malformed_dynamic_pretty_ok && malformed_dynamic_pretty.len == 0);
    assert(!malformed_dynamic_into_json_ok && !malformed_dynamic_into_msgp_ok && !malformed_dynamic_into_pretty_ok);
    var non_string_map_builder = X::AnyMapBegin();
    let non_string_map_value = X::AnyString("value");
    assert(X::AnyMapAppendInt(non_string_map_builder, 1, non_string_map_value));
    let non_string_key_map = X::AnyMapFinish(non_string_map_builder);
    let rejected_non_string_json, rejected_non_string_json_ok = M::ToJson(non_string_key_map);
    let rejected_non_string_msgp, rejected_non_string_msgp_ok = M::ToMsgp(non_string_key_map);
    assert(!rejected_non_string_json_ok && rejected_non_string_json.len == 0);
    assert(!rejected_non_string_msgp_ok && rejected_non_string_msgp.len == 0);
    let extension_key = X::AnyString("extension");
    let extension_value = X::AnyExtension(2, "opaque");
    var extension_map_builder = X::AnyMapBegin();
    assert(X::AnyMapAppend(extension_map_builder, extension_key, extension_value));
    let extension_map = X::AnyMapFinish(extension_map_builder);
    let _, extension_json_ok = M::IntoJson(extension_map);
    let _, extension_pretty_ok = M::IntoJsonPretty(extension_map);
    let extension_msgp, extension_msgp_ok = M::IntoMsgp(extension_map);
    let extension_roundtrip, extension_roundtrip_ok = X::AnyFromMsgp(extension_msgp);
    assert(!extension_json_ok && !extension_pretty_ok);
    assert(extension_msgp_ok && extension_roundtrip_ok && X::AnyIsValid(extension_roundtrip));

    var prefixed = dictionary<const u8[:], i64> {};
    M::Put(prefixed, "user:1", 1);
    M::Put(prefixed, "user:2", 2);
    M::Put(prefixed, "system:1", 3);
    let user_keys = M::KeysStartedWith(prefixed, "user:");
    assert(A::StringListLen(user_keys) == 2);
    assert(A::StringListContains(user_keys, "user:1"));
    assert(A::StringListContains(user_keys, "user:2"));
    let named_string_keys = M::SSKeysStartedWith(string_map, "quote");
    assert(A::StringListLen(named_string_keys) == 1 && A::StringListAt(named_string_keys, 0) == "quote\"");
    let missing_string_keys = M::SSKeysStartedWith(string_map, "missing");
    assert(A::StringListLen(missing_string_keys) == 0);

    var merged = dictionary<const u8[:], i64> {};
    M::Put(merged, "keep", 1);
    M::Put(merged, "replace", 2);
    var replacements = dictionary<const u8[:], i64> {};
    M::Put(replacements, "replace", 20);
    M::Put(replacements, "add", 3);
    M::Merge(merged, replacements);
    assert(M::GetOr(merged, "keep", 0) == 1);
    assert(M::GetOr(merged, "replace", 0) == 20);
    assert(M::GetOr(merged, "add", 0) == 3);

    print("Gotro Goose M typed map tests: ok");
}
