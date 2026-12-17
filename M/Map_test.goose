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

fn main() {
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
    let dynamic_map_parsed = S::JsonParseTree(
        dynamic_map_tree,
        "{\"ints\":{\"one\":1,\"negative\":-2,\"parsed\":\"-9\",\"skip\":true},\"floats\":{\"pi\":3.5,\"text\":\"1.25\",\"integer\":2},\"bools\":{\"ready\":true,\"skip\":\"not-bool\"},\"integer_bools\":{\"-3\":false,\"2\":true,\"bad-key\":true,\"4\":\"false\"},\"nested\":{\"child\":\"value\"},\"items\":[1,\"two\"]}",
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
    assert(dynamic_bools_ok && M::GetOr(dynamic_bools, "ready", false) && M::Keys(dynamic_bools).len == 1);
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
    var scylla_strings = dictionary<const u8[:], const u8[:]> {};
    M::Put(scylla_strings, "z'", "O'K");
    M::Put(scylla_strings, "a", "v");
    assert(M::ToScylla(scylla_strings) == "{'a':'v','z&apos;':'O&apos;K','':''}");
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

    let dynamic_getters, dynamic_getters_ok = X::AnyFromJson("{\"i\":7,\"u\":\"8\",\"f\":\"9.5\",\"s1\":10,\"s2\":false,\"b1\":\" false \",\"b2\":\"yes\",\"b3\":0,\"b4\":1,\"none\":null}");
    assert(dynamic_getters_ok);
    assert(M::GetInt(dynamic_getters, "i") == 7);
    assert(M::GetUint(dynamic_getters, "u") == 8);
    assert(M::GetFloat(dynamic_getters, "f") == 9.5);
    assert(M::GetInt(dynamic_getters, "f") == 9 && M::GetUint(dynamic_getters, "f") == 9);
    assert(M::GetStr(dynamic_getters, "s1") == "10");
    assert(M::GetStr(dynamic_getters, "s2") == "false");
    assert(M::GetStr(dynamic_getters, "b4") == "1");
    assert(M::GetInt(dynamic_getters, "b4") == 1 && M::GetFloat(dynamic_getters, "b4") == 1.0);
    assert(M::GetInt(dynamic_getters, "none") == 0 && M::GetInt(dynamic_getters, "missing") == 0);
    assert(!M::GetBool(dynamic_getters, "b1") && M::GetBool(dynamic_getters, "b2"));
    assert(!M::GetBool(dynamic_getters, "b3") && M::GetBool(dynamic_getters, "b4"));
    assert(!M::GetBool(dynamic_getters, "none") && !M::GetBool(dynamic_getters, "missing"));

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
