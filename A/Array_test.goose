import std;
import binary;
import A from "../A";
import json;
import math;

fn main() {
    var packed_any = A::X { .. };
    assert(A::XPushInt(packed_any, -7));
    assert(A::XPushString(packed_any, "A"));
    assert(A::XLen(packed_any) == 2);
    let packed_any_json = A::ToJson(packed_any);
    assert(packed_any_json == "[-7,\"A\"]");
    let first_any, first_any_valid = A::XItemAt(packed_any, 0);
    assert(first_any_valid);
    match first_any {
        Int item => { assert(item.value == -7); },
        _ => { assert(false); },
    }
    let second_any, second_any_valid = A::XItemAt(packed_any, 1);
    assert(second_any_valid);
    match second_any {
        String item => {
            let bytes, bytes_valid = A::XPayloadAt(packed_any, item.start, item.end);
            assert(bytes_valid && bytes == "A");
        },
        _ => { assert(false); },
    }
    assert(A::ToMsgp(packed_any) == "\x92\xD3\xFF\xFF\xFF\xFF\xFF\xFF\xFF\xF9\xA1A");
    let packed_any_checked, packed_any_checked_ok = A::XToMsgpChecked(packed_any);
    assert(packed_any_checked_ok && packed_any_checked == A::ToMsgp(packed_any));

    var json_any = A::X { .. };
    assert(A::XPushNull(json_any));
    assert(A::XPushBool(json_any, true));
    assert(A::XPushInt(json_any, -7));
    assert(A::XPushUInt(json_any, 1));
    assert(A::XPushUInt(json_any, 18446744073709551615));
    assert(A::XPushFloat(json_any, 1.5));
    assert(A::XPushMessagePack(json_any, "\xCA\x3D\xCC\xCC\xCD"));
    assert(A::XPushMessagePack(json_any, "\xC7\x14\xFE0.100000000000000005"));
    assert(A::XPushString(json_any, "A<&\xE2\x80\xA8"));
    assert(A::XPushBinary(json_any, "\x00\xFF"));
    assert(A::XPushMessagePack(json_any, "\x92\x01\xA6nested"));
    assert(A::XPushMessagePack(json_any, "\x82\xA1z\x02\xA1a\xC0"));
    assert(A::XPushMessagePack(json_any, "\x82\x02\xA3two\xFF\xA5minus"));
    let json_any_result, json_any_ok = A::XToJsonChecked(json_any);
    assert(json_any_ok);
    assert(json_any_result == "[null,true,-7,1,18446744073709551615,1.5,0.1,0.100000000000000005,\"A\\u003c\\u0026\\u2028\",\"AP8=\",[1,\"nested\"],{\"a\":null,\"z\":2},{\"-1\":\"minus\",\"2\":\"two\"}]");
    assert(A::ToJson(json_any) == json_any_result);

    var msgpack_any = A::X { .. };
    assert(A::XPushNull(msgpack_any));
    assert(A::XPushBool(msgpack_any, true));
    assert(A::XPushInt(msgpack_any, -7));
    assert(A::XPushUInt(msgpack_any, 1));
    assert(A::XPushUInt(msgpack_any, 18446744073709551615));
    assert(A::XPushFloat(msgpack_any, 1.5));
    assert(A::XPushMessagePack(msgpack_any, "\xCA\x3D\xCC\xCC\xCD"));
    assert(A::XPushString(msgpack_any, "A"));
    assert(A::XPushBinary(msgpack_any, "\x00\xFF"));
    assert(A::XPushMessagePack(msgpack_any, "\x92\xD3\x00\x00\x00\x00\x00\x00\x00\x01\xA6nested"));
    let dynamic_array_msgpack = "\x9A\xC0\xC3\xD3\xFF\xFF\xFF\xFF\xFF\xFF\xFF\xF9\xCF\x00\x00\x00\x00\x00\x00\x00\x01\xCF\xFF\xFF\xFF\xFF\xFF\xFF\xFF\xFF\xCB\x3F\xF8\x00\x00\x00\x00\x00\x00\xCA\x3D\xCC\xCC\xCD\xA1A\xC4\x02\x00\xFF\x92\xD3\x00\x00\x00\x00\x00\x00\x00\x01\xA6nested";
    let msgpack_any_result, msgpack_any_ok = A::XToMsgpChecked(msgpack_any);
    assert(msgpack_any_ok && msgpack_any_result == dynamic_array_msgpack);
    assert(A::ToMsgp(msgpack_any) == dynamic_array_msgpack);

    var json_timestamp = A::X { .. };
    assert(A::XPushMessagePack(json_timestamp, "\xD6\xFF\x65\xE1\x37\x58"));
    assert(A::ToJson(json_timestamp) == "[\"2024-03-01T02:03:04Z\"]");
    var json_timestamp96 = A::X { .. };
    assert(A::XPushMessagePack(json_timestamp96, "\xC7\x0C\xFF\x3A\xDE\x68\xB1\xFF\xFF\xFF\xFF\xFF\xFF\xFF\xFF"));
    assert(A::ToJson(json_timestamp96) == "[\"1969-12-31T23:59:59.987654321Z\"]");
    var json_custom_extension = A::X { .. };
    assert(A::XPushMessagePack(json_custom_extension, "\xD4\x05\xAA"));
    let _, custom_extension_json_ok = A::XToJsonChecked(json_custom_extension);
    assert(!custom_extension_json_ok && A::ToJson(json_custom_extension).len == 0);
    var invalid_json_number = A::X { .. };
    assert(A::XPushMessagePack(invalid_json_number, "\xC7\x01\xFEx"));
    let _, invalid_json_number_ok = A::XToJsonChecked(invalid_json_number);
    assert(!invalid_json_number_ok);
    var json_non_finite = A::X { .. };
    assert(A::XPushFloat(json_non_finite, INF));
    let _, non_finite_json_ok = A::XToJsonChecked(json_non_finite);
    assert(!non_finite_json_ok && A::ToJson(json_non_finite).len == 0);
    var malformed_json_any = A::X { .. };
    malformed_json_any.items.push(A::XItem.String { start: 1, end: 0 });
    let _, malformed_json_any_ok = A::XToJsonChecked(malformed_json_any);
    assert(!malformed_json_any_ok);

    var nil_dynamic_array = A::X { .. };
    A::XSetNull(nil_dynamic_array);
    assert(A::XIsNull(nil_dynamic_array));
    assert(A::ToJson(nil_dynamic_array) == "null");
    let nil_dynamic_msgp, nil_dynamic_msgp_ok = A::XToMsgpChecked(nil_dynamic_array);
    assert(nil_dynamic_msgp_ok && nil_dynamic_msgp == "\xC0");
    A::XClear(nil_dynamic_array);
    assert(!A::XIsNull(nil_dynamic_array));
    assert(A::ToJson(nil_dynamic_array) == "[]");
    let empty_dynamic_msgp, empty_dynamic_msgp_ok = A::XToMsgpChecked(nil_dynamic_array);
    assert(empty_dynamic_msgp_ok && empty_dynamic_msgp == "\x90");
    A::XSetNull(nil_dynamic_array);
    assert(A::XPushInt(nil_dynamic_array, 7));
    assert(!A::XIsNull(nil_dynamic_array) && A::ToJson(nil_dynamic_array) == "[7]");

    var invalid_null_dynamic_array = A::X { .. };
    assert(A::XPushInt(invalid_null_dynamic_array, 7));
    invalid_null_dynamic_array.is_null = true;
    let _, invalid_null_dynamic_msgp_ok = A::XToMsgpChecked(invalid_null_dynamic_array);
    let _, invalid_null_dynamic_json_ok = A::XToJsonChecked(invalid_null_dynamic_array);
    assert(!invalid_null_dynamic_msgp_ok && !invalid_null_dynamic_json_ok);

    var typed_any = A::X { .. };
    assert(A::XPushNull(typed_any));
    assert(A::XPushBool(typed_any, true));
    assert(A::XPushUInt(typed_any, 18446744073709551615));
    assert(A::XPushFloat(typed_any, 1.5));
    assert(A::XPushBinary(typed_any, "\x00\xFF"));
    assert(A::XLen(typed_any) == 5 && A::ToMsgp(typed_any).len > 0);
    A::XClear(typed_any);
    assert(A::XLen(typed_any) == 0 && typed_any.payloads.len == 0);
    let empty_any_msgp, empty_any_msgp_ok = A::ToMsgpChecked(typed_any);
    assert(empty_any_msgp_ok && empty_any_msgp == "\x90");
    var malformed_any = A::X { .. };
    malformed_any.items.push(A::XItem.String { start: 1, end: 0 });
    let _, malformed_any_msgp_ok = A::XToMsgpChecked(malformed_any);
    assert(!malformed_any_msgp_ok);

    var raw_messagepack = A::X { .. };
    assert(A::XPushMessagePack(raw_messagepack, "\x92\x01\xC3"));
    assert(A::XPushMessagePack(raw_messagepack, "\x82\xA1a\x01\xA1b\xC0"));
    assert(A::XPushMessagePack(raw_messagepack, "\xC4\x02\x00\xFF"));
    assert(A::XPushMessagePack(raw_messagepack, "\xC7\x02\x05\xAA\xBB"));
    let raw_items_before_invalid = A::XLen(raw_messagepack);
    let raw_payload_before_invalid = raw_messagepack.payloads.len;
    assert(!A::XPushMessagePack(raw_messagepack, ""));
    assert(!A::XPushMessagePack(raw_messagepack, "\xC1"));
    assert(!A::XPushMessagePack(raw_messagepack, "\x01\x02"));
    assert(!A::XPushMessagePack(raw_messagepack, "\xD9"));
    assert(!A::XPushMessagePack(raw_messagepack, "\x91"));
    assert(A::XLen(raw_messagepack) == raw_items_before_invalid);
    assert(raw_messagepack.payloads.len == raw_payload_before_invalid);

    var deeply_nested_msgpack: u8[>..] = [];
    for _ in 65 { deeply_nested_msgpack.push(0x91); }
    deeply_nested_msgpack.push(1);
    var deeply_nested_json: u8[>..] = "[";
    for _ in 65 { deeply_nested_json.push('['); }
    deeply_nested_json.push('1');
    for _ in 65 { deeply_nested_json.push(']'); }
    deeply_nested_json.push(']');
    var deeply_nested_any = A::X { .. };
    assert(A::XPushMessagePack(deeply_nested_any, deeply_nested_msgpack));
    assert(A::ToJson(deeply_nested_any) == deeply_nested_json);

    var max_depth_msgpack: u8[>..] = [];
    for _ in 10000 { max_depth_msgpack.push(0x91); }
    max_depth_msgpack.push(1);
    var max_depth_any = A::X { .. };
    assert(A::XPushMessagePack(max_depth_any, max_depth_msgpack));
    let max_depth_json = A::ToJson(max_depth_any);
    assert(max_depth_json.len == 20003);
    assert(max_depth_json[0] == '[' && max_depth_json[max_depth_json.len - 1] == ']');

    var max_depth_map_msgpack: u8[>..] = [];
    for _ in 9999 { max_depth_map_msgpack.push(0x91); }
    max_depth_map_msgpack.push(0x81);
    max_depth_map_msgpack.push(0xA1);
    max_depth_map_msgpack.push('x');
    max_depth_map_msgpack.push(1);
    var expected_max_depth_map_json: u8[>..] = "[";
    for _ in 9999 { expected_max_depth_map_json.push('['); }
    expected_max_depth_map_json.append("{\"x\":1}");
    for _ in 9999 { expected_max_depth_map_json.push(']'); }
    expected_max_depth_map_json.push(']');
    var max_depth_map_any = A::X { .. };
    assert(A::XPushMessagePack(max_depth_map_any, max_depth_map_msgpack));
    assert(A::ToJson(max_depth_map_any) == expected_max_depth_map_json);

    var over_max_depth_msgpack: u8[>..] = [];
    for _ in 10001 { over_max_depth_msgpack.push(0x91); }
    over_max_depth_msgpack.push(1);
    var over_max_depth_any = A::X { .. };
    assert(!A::XPushMessagePack(over_max_depth_any, over_max_depth_msgpack));
    assert(A::XLen(over_max_depth_any) == 0 && over_max_depth_any.payloads.len == 0);

    let words = split("satu,dua,tiga", ',');
    assert(A::StrJoin(words, "-") == "satu-dua-tiga");
    assert(A::StrJoin(split("", ','), "-") == "");
    var packed_words = A::StringListFrom(words);
    assert(A::StrJoin(packed_words, "-") == "satu-dua-tiga");
    var empty_words = A::NewStringList();
    assert(A::StrJoin(empty_words, "-") == "");
    assert(A::StrContains(packed_words, "dua"));
    assert(!A::StrContains(packed_words, "four"));
    var numeric_words = A::StringListFrom(split("1,,invalid,2", ','));
    let parsed_packed_words = A::StrToInt(numeric_words);
    assert(parsed_packed_words.len == 3);
    assert(parsed_packed_words[0] == 1 && parsed_packed_words[1] == 0 && parsed_packed_words[2] == 2);
    let packed_words_with_existing = A::StrAppendIfNotExists(packed_words, "dua");
    assert(A::StringListLen(packed_words_with_existing) == 3);
    let packed_words_with_new = A::StrAppendIfNotExists(packed_words, "four");
    assert(A::StringListLen(packed_words_with_new) == 4);
    assert(A::StringListAt(packed_words_with_new, 3) == "four");
    var duplicate_words = A::StringListFrom(split("x,x", ','));
    let duplicate_words_unchanged = A::StrAppendIfNotExists(duplicate_words, "x");
    assert(A::StringListLen(duplicate_words_unchanged) == 2);

    let signed:   i64[3] = [1, -2, 3];
    let unsigned: u64[2] = [4, 5];
    assert(A::IntJoin(signed, "|") == "1|-2|3");
    assert(A::UIntJoin(unsigned, ",") == "4,5");

    let parsed = A::StrToInt(split("1,,invalid,2", ','));
    assert(parsed.len == 3);
    assert(parsed[0] == 1 && parsed[1] == 0 && parsed[2] == 2);
    assert(A::StrToInt(split("", ',')).len == 0);

    assert(A::StrContains(words, "dua"));
    assert(!A::StrContains(words, "four"));
    var strings = A::StrAppendIfNotExists(split("x,y", ','), "y");
    assert(A::StringListLen(strings) == 2);
    var additions = A::StringListFrom(split("y,z,z", ','));
    var more_strings = A::StrsAppendIfNotExists(strings, additions);
    assert(A::StringListLen(more_strings) == 3);
    assert(A::StringListAt(more_strings, 0) == "x");
    assert(A::StringListAt(more_strings, 1) == "y");
    assert(A::StringListAt(more_strings, 2) == "z");
    let slice_base = split("x,y", ',');
    let slice_additions = split("y,z,z", ',');
    let slice_strings = A::StrsAppendIfNotExists(slice_base, slice_additions);
    assert(A::StringListLen(slice_strings) == 3);
    assert(A::StringListAt(slice_strings, 0) == "x");
    assert(A::StringListAt(slice_strings, 1) == "y");
    assert(A::StringListAt(slice_strings, 2) == "z");
    var packed_base = A::StringListFrom(slice_base);
    let packed_base_strings = A::StrsAppendIfNotExists(packed_base, slice_additions);
    assert(A::StringListLen(packed_base_strings) == 3);
    assert(A::StringListAt(packed_base_strings, 2) == "z");
    var packed_additions = A::StringListFrom(slice_additions);
    let packed_addition_strings = A::StrsAppendIfNotExists(slice_base, packed_additions);
    assert(A::StringListLen(packed_addition_strings) == 3);
    assert(A::StringListAt(packed_addition_strings, 2) == "z");
    var duplicate_base = A::StringListFrom(split("x,x", ','));
    var duplicate_additions = A::StringListFrom(split("x,y,y", ','));
    let duplicates_preserved = A::StrsAppendIfNotExists(duplicate_base, duplicate_additions);
    assert(A::StringListLen(duplicates_preserved) == 3);
    assert(A::StringListAt(duplicates_preserved, 0) == "x");
    assert(A::StringListAt(duplicates_preserved, 1) == "x");
    assert(A::StringListAt(duplicates_preserved, 2) == "y");
    A::StringListClear(more_strings);
    assert(A::StringListLen(more_strings) == 0);
    A::StringListPush(more_strings, "reset");
    assert(A::StringListLen(more_strings) == 1 && A::StringListAt(more_strings, 0) == "reset");

    assert(A::IntContains(signed, -2));
    assert(!A::IntContains(signed, 9));
    let numbers = A::IntAppendIfNotExists(signed, 3);
    assert(numbers.len == 3);
    let more_numbers = A::IntsAppendIfNotExists(numbers, [3, 4, 4, 5]);
    assert(more_numbers.len == 5);
    assert(more_numbers[3] == 4 && more_numbers[4] == 5);

    let parsed_integer_boundaries = A::StrToInt([
        "9223372036854775808",
        "-9223372036854775809",
        "9223372036854775807",
        "-9223372036854775808",
        "x",
        "",
        "+17",
        "-17",
    ]);
    assert(parsed_integer_boundaries.len == 7);
    assert(parsed_integer_boundaries[0] == 0x7FFFFFFFFFFFFFFF);
    assert(parsed_integer_boundaries[1] == -0x7FFFFFFFFFFFFFFF - 1);
    assert(parsed_integer_boundaries[2] == 0x7FFFFFFFFFFFFFFF);
    assert(parsed_integer_boundaries[3] == -0x7FFFFFFFFFFFFFFF - 1);
    assert(parsed_integer_boundaries[4] == 0);
    assert(parsed_integer_boundaries[5] == 17);
    assert(parsed_integer_boundaries[6] == -17);

    var aliases = A::ParseEmail(" a@x.com, b@y.com , , c@z.com ", "Foo,Bar.<Q>(W)");
    assert(A::StringListLen(aliases) == 3);
    assert(A::StringListAt(aliases, 0) == "Foo_Bar__Q__W_<a@x.com>");
    assert(A::StringListAt(aliases, 1) == "Foo_Bar__Q__W_<b@y.com>");
    assert(A::StringListAt(aliases, 2) == "Foo_Bar__Q__W_<c@z.com>");
    var unicode_aliases = A::ParseEmail("\xC2\xA0a@x.com\xE3\x80\x80,\xE2\x80\x83b@y.com\xC2\xA0", "Móni,É.(Q)");
    assert(A::StringListLen(unicode_aliases) == 2);
    assert(A::StringListAt(unicode_aliases, 0) == "Móni_É__Q_<a@x.com>");
    assert(A::StringListAt(unicode_aliases, 1) == "Móni_É__Q_<b@y.com>");
    var whitespace_aliases = A::ParseEmail("\xC2\xA0,\xE3\x80\x80", "Name");
    assert(A::StringListLen(whitespace_aliases) == 0);

    let floats: f64[2] = [1.2, 3.4];
    assert(A::FloatExist(floats, 3.4));
    assert(!A::FloatExist(floats, 9.9));

    let encoded_ints = A::ToMsgpIntArray([1, -2, 300]);
    let expected_ints: u8[6] = [0x93, 0x01, 0xFE, 0xCD, 0x01, 0x2C];
    assert(encoded_ints == expected_ints);
    let encoded_bools = A::ToMsgpBoolArray([true, false]);
    let expected_bools: u8[3] = [0x92, 0xC3, 0xC2];
    assert(encoded_bools == expected_bools);
    var msgpack_strings = A::StringListFrom(split("a,world", ','));
    let encoded_strings = A::ToMsgpStringList(msgpack_strings);
    let expected_strings: u8[9] = [0x92, 0xA1, 'a', 0xA5, 'w', 'o', 'r', 'l', 'd'];
    assert(encoded_strings == expected_strings);

    let encoded_128 = A::ToMsgpIntArray([128]);
    assert(encoded_128.len == 3 && encoded_128[0] == 0x91 && encoded_128[1] == 0xCC && encoded_128[2] == 0x80);
    let encoded_minus_129 = A::ToMsgpIntArray([-129]);
    assert(encoded_minus_129.len == 4 && encoded_minus_129[1] == 0xD1 && encoded_minus_129[2] == 0xFF && encoded_minus_129[3] == 0x7F);
    let encoded_65536 = A::ToMsgpIntArray([65536]);
    assert(encoded_65536.len == 6 && encoded_65536[1] == 0xCE && encoded_65536[4] == 0x00 && encoded_65536[5] == 0x00);
    let encoded_large = A::ToMsgpIntArray([4294967296]);
    assert(encoded_large.len == 10 && encoded_large[1] == 0xCF && encoded_large[5] == 0x01);

    let many_ints: i64[16] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15];
    let encoded_many = A::ToMsgpIntArray(many_ints);
    assert(encoded_many.len == 19 && encoded_many[0] == 0xDC && encoded_many[1] == 0 && encoded_many[2] == 16);

    var long_strings = A::NewStringList();
    A::StringListPush(long_strings, "zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz");
    let encoded_long_string = A::ToMsgpStringList(long_strings);
    assert(encoded_long_string.len == 35 && encoded_long_string[1] == 0xD9 && encoded_long_string[2] == 32);

    let encoded_uint = A::ToMsgpUIntArray([4294967296]);
    assert(encoded_uint.len == 10 && encoded_uint[1] == 0xCF && encoded_uint[5] == 0x01);
    let encoded_float = A::ToMsgpFloatArray([1.5]);
    let expected_float: u8[10] = [0x91, 0xCB, 0x3F, 0xF8, 0, 0, 0, 0, 0, 0];
    assert(encoded_float == expected_float);

    assert(A::ToJsonIntArray([1, -2, 3]) == "[1,-2,3]");
    assert(A::ToJsonUIntArray([0, 4294967296]) == "[0,4294967296]");
    assert(A::ToJsonFloatArray([1.5, -2.25]) == "[1.5,-2.25]");
    let infinity:          f64 = INF;
    let negative_infinity: f64 = -INF;
    let nan:               f64 = NAN;
    assert(A::JsonFloat(infinity).len == 0);
    assert(A::JsonFloat(negative_infinity).len == 0);
    assert(A::JsonFloat(nan).len == 0);
    assert(A::ToJsonFloatArray([infinity]) == "");
    assert(A::ToJsonFloatArray([negative_infinity]) == "");
    assert(A::ToJsonFloatArray([nan]) == "");
    assert(A::ToJsonBoolArray([true, false]) == "[true,false]");
    assert(A::ToJsonStringArray(["a", "b\"c"]) == "[\"a\",\"b\\\"c\"]");
    assert(A::ToJsonStringList(msgpack_strings) == "[\"a\",\"world\"]");
    assert(A::ToJsonStringArray(["<tag>&\xE2\x80\xA8\xE2\x80\xA9"]) == "[\"\\u003ctag\\u003e\\u0026\\u2028\\u2029\"]");
    assert(A::ToJsonStringArray(["quote\" slash\\ tab\t nul\x00"]) == "[\"quote\\\" slash\\\\ tab\\t nul\\u0000\"]");
    assert(A::JsonString("<tag>&\xE2\x80\xA8\xE2\x80\xA9") == "\"\\u003ctag\\u003e\\u0026\\u2028\\u2029\"");
    assert(A::JsonString("quote\" slash\\ tab\t nul\x00") == "\"quote\\\" slash\\\\ tab\\t nul\\u0000\"");
    let invalid_json_text: u8[2] = [0xFF, 'x'];
    var invalid_json_texts = A::NewStringList();
    A::StringListPush(invalid_json_texts, invalid_json_text);
    assert(A::ToJsonStringList(invalid_json_texts) == "[\"\\ufffdx\"]");
    assert(A::JsonString(invalid_json_text) == "\"\\ufffdx\"");
    assert(A::ToJson(signed) == "[1,-2,3]");
    assert(A::ToJson(unsigned) == "[4,5]");
    assert(A::ToJson(floats) == "[1.2,3.4]");
    assert(A::JsonFloat(1.5e308) == "1.5e+308");
    assert(A::JsonFloat(1e21) == "1e+21");
    assert(A::JsonFloat(1e6) == "1000000");
    assert(A::JsonFloat(1e-6) == "0.000001");
    assert(A::JsonFloat(1e-7) == "1e-07");
    assert(A::JsonFloat(1e20) == "100000000000000000000");
    assert(A::JsonFloat(1.0) == "1");
    assert(A::JsonFloat(1.7976931348623157e308) == "1.7976931348623157e+308");
    assert(A::JsonFloat(2.2250738585072014e-308) == "2.2250738585072014e-308");
    assert(A::JsonFloat(5e-324) == "5e-324");
    assert(A::JsonFloat(1.0000000000000002) == "1.0000000000000002");
    assert(A::ToJson([1.5e308]) == "[1.5e+308]");
    assert(A::ToJson([true, false]) == "[true,false]");
    assert(A::ToJson(words) == "[\"satu\",\"dua\",\"tiga\"]");
    assert(A::ToJson(msgpack_strings) == "[\"a\",\"world\"]");
    assert(A::ToMsgp(signed) == A::ToMsgpIntArray(signed));
    assert(A::ToMsgp(unsigned).len > 0);
    assert(A::ToMsgp(floats).len > 0);
    assert(A::ToMsgp([true, false]) == A::ToMsgpBoolArray([true, false]));
    assert(A::ToMsgp(msgpack_strings) == A::ToMsgpStringList(msgpack_strings));

    print("Gotro Goose A array tests: ok");
}
