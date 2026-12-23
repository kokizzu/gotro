import std;
import dictionary;
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import L from "../L";
import M from "../M";
import Z from "../Z";
import X from "../X";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import S from "../S";
import T from "../T";

fn main() {
    assert(Z::template_mtime_unchanged(123, 123));
    assert(!Z::template_mtime_unchanged(0, 0));
    assert(!Z::template_mtime_unchanged(123, 456));

    let state_source = "hello #{ name } / #{age}";
    var state_chain = Z::FromString(state_source);
    let state_parts = Z::Parts(state_chain);
    let state_keys = Z::Keys(state_chain);
    assert(state_parts.len == 3);
    assert(state_parts[0] == "hello " && state_parts[1] == " / " && state_parts[2] == "");
    assert(state_keys.len == 2 && state_keys[0] == "name" && state_keys[1] == "age");
    assert(Z::Filename(state_chain) == state_source);
    let state_mod_time = Z::ModTime(state_chain);
    assert(state_mod_time.UnixSeconds > 0 && state_mod_time.Nanoseconds >= 0 && state_mod_time.Nanoseconds < 1000000000);
    assert(!Z::AutoRefresh(state_chain) && !Z::PrintDebug(state_chain) && Z::InMemory(state_chain));
    Z::SetAutoRefresh(state_chain, true);
    Z::SetPrintDebug(state_chain, true);
    Z::SetInMemory(state_chain, false);
    assert(Z::AutoRefresh(state_chain) && Z::PrintDebug(state_chain) && !Z::InMemory(state_chain));
    var static_chain = Z::FromString("static");
    let static_parts = Z::Parts(static_chain);
    let static_keys = Z::Keys(static_chain);
    assert(static_parts.len == 1 && static_parts[0] == "static" && static_keys.len == 0);
    var empty_chain = Z::FromString("");
    let empty_parts = Z::Parts(empty_chain);
    assert(empty_parts.len == 1 && empty_parts[0] == "");

    var values = dictionary<const u8[:], const u8[:]> {};
    values.insert("name", "Tzuyu");
    values.insert("age", "21");
    assert(Z::Render("hi #{name}, age #{age}", values) == "hi Tzuyu, age 21");
    assert(Z::Str("x #{ name } y", values) == "x Tzuyu y");
    assert(Z::Render("unicode=#{\xC2\xA0name\xE3\x80\x80}", values) == "unicode=Tzuyu");
    var key31: u8[>..] = [];
    for _ in 31 { key31.push('x'); }
    var key32: u8[>..] = [];
    for _ in 32 { key32.push('x'); }
    var boundary_values = dictionary<const u8[:], const u8[:]> {};
    boundary_values.insert(key31, "value");
    boundary_values.insert(key32, "long-value");
    assert(Z::Render(str("#{", key31, "}"), boundary_values) == "value");
    assert(Z::Render(str("#{", key32, "}"), boundary_values) == str("#{", key32, "}"));
    var empty_key_values = dictionary<const u8[:], const u8[:]> {};
    empty_key_values.insert("", "empty-key");
    assert(Z::Render("#{}", empty_key_values) == "#{}");
    assert(Z::Render("a#{}b", empty_key_values) == "aempty-keyb");
    assert(Z::Render("missing #{ absent }", values) == "missing absent");
    assert(Z::Render("no markers", values) == "no markers");
    assert(Z::Render("#{name", values) == "#{name");
    assert(Z::Render("#{name} and #{name}", values) == "Tzuyu and Tzuyu");
    assert(Z::Render("#{age}", values) == "21");
    var float32_edge = dictionary<const u8[:], f32> {};
    float32_edge.insert("value", 0.1);
    assert(Z::Render("#{value}", float32_edge) == "0.10000000149011612");
    var edge_values_builder = X::AnyMapBegin();
    let edge_null = X::AnyNull();
    let edge_false = X::AnyBool(false);
    let edge_binary = X::AnyBinary("raw \x00\xFF");
    let edge_binary_payload = X::AnyBinary("\x00\xFF");
    let edge_wide = X::AnyUInt(18446744073709551615);
    let edge_nan = X::AnyFloat(NAN);
    let edge_positive_infinity = X::AnyFloat(INF);
    let edge_negative_infinity = X::AnyFloat(-INF);
    assert(X::AnyMapAppendString(edge_values_builder, "nil", edge_null));
    assert(X::AnyMapAppendString(edge_values_builder, "false", edge_false));
    assert(X::AnyMapAppendString(edge_values_builder, "binary", edge_binary));
    assert(X::AnyMapAppendString(edge_values_builder, "wide", edge_wide));
    assert(X::AnyMapAppendString(edge_values_builder, "nan", edge_nan));
    assert(X::AnyMapAppendString(edge_values_builder, "positive", edge_positive_infinity));
    assert(X::AnyMapAppendString(edge_values_builder, "negative", edge_negative_infinity));
    let edge_timestamp = X::AnyTimestamp(X::Timestamp { UnixSeconds: 1709258584, Nanoseconds: 123456789 });
    assert(X::AnyMapAppendString(edge_values_builder, "timestamp", edge_timestamp));
    var edge_array_builder = X::AnyArrayBegin();
    let edge_item_int = X::AnyInt(-2);
    let edge_item_text = X::AnyString("text");
    assert(X::AnyArrayAppend(edge_array_builder, edge_item_int));
    assert(X::AnyArrayAppend(edge_array_builder, edge_item_text));
    assert(X::AnyArrayAppend(edge_array_builder, edge_null));
    let edge_array = X::AnyArrayFinish(edge_array_builder);
    assert(X::AnyMapAppendString(edge_values_builder, "array", edge_array));
    var edge_typed_array_builder = X::AnyArrayBegin();
    let edge_typed_array_first = X::AnyInt(2);
    let edge_typed_array_second = X::AnyInt(3);
    assert(X::AnyArrayAppend(edge_typed_array_builder, edge_typed_array_first));
    assert(X::AnyArrayAppend(edge_typed_array_builder, edge_typed_array_second));
    let edge_typed_array = X::AnyArrayFinish(edge_typed_array_builder);
    assert(X::AnyMapAppendString(edge_values_builder, "typed_array", edge_typed_array));
    var edge_binary_array_builder = X::AnyArrayBegin();
    assert(X::AnyArrayAppend(edge_binary_array_builder, edge_binary_payload));
    let edge_binary_array = X::AnyArrayFinish(edge_binary_array_builder);
    assert(X::AnyMapAppendString(edge_values_builder, "binary_array", edge_binary_array));
    var edge_object_builder = X::AnyMapBegin();
    let edge_object_value = X::AnyUInt(7);
    assert(X::AnyMapAppendString(edge_object_builder, "x", edge_object_value));
    let edge_object = X::AnyMapFinish(edge_object_builder);
    assert(X::AnyMapAppendString(edge_values_builder, "object", edge_object));
    var edge_typed_object_builder = X::AnyMapBegin();
    let edge_typed_object_value = X::AnyInt(7);
    assert(X::AnyMapAppendString(edge_typed_object_builder, "x", edge_typed_object_value));
    let edge_typed_object = X::AnyMapFinish(edge_typed_object_builder);
    assert(X::AnyMapAppendString(edge_values_builder, "typed_object", edge_typed_object));
    var edge_binary_object_builder = X::AnyMapBegin();
    assert(X::AnyMapAppendString(edge_binary_object_builder, "bytes", edge_binary_payload));
    let edge_binary_object = X::AnyMapFinish(edge_binary_object_builder);
    assert(X::AnyMapAppendString(edge_values_builder, "binary_object", edge_binary_object));
    var edge_integer_object_builder = X::AnyMapBegin();
    let edge_integer_key = X::AnyInt(1);
    let edge_integer_value = X::AnyString("value");
    assert(X::AnyMapAppend(edge_integer_object_builder, edge_integer_key, edge_integer_value));
    let edge_integer_object = X::AnyMapFinish(edge_integer_object_builder);
    assert(X::AnyMapAppendString(edge_values_builder, "integer_object", edge_integer_object));
    let edge_values = X::AnyMapFinish(edge_values_builder);
    assert(Z::Render("#{nil}|#{false}|#{binary}|#{wide}|#{nan}|#{positive}|#{negative}|#{timestamp}", edge_values) == "|false|raw \x00\xFF|18446744073709551615|NaN|+Inf|-Inf|2024-03-01 02:03:04.123456789 +0000 UTC");
    assert(Z::Render("#{array}|#{typed_array}|#{object}|#{typed_object}|#{integer_object}", edge_values) == "[-2,\"text\",null]|[2,3]|{\"x\":7}|{\"x\":7}|{1:\"value\"}");
    assert(Z::Render("#{binary_array}|#{binary_object}", edge_values) == "[\"AP8=\"]|{\"bytes\":\"AP8=\"}");
    var int_values = dictionary<const u8[:], i64> {};
    int_values.insert("count", -42);
    assert(Z::Render("count=#{count}", int_values) == "count=-42");
    var uint_values = dictionary<const u8[:], u64> {};
    uint_values.insert("count", 18446744073709551615);
    assert(Z::Str("count=#{count}", uint_values) == "count=18446744073709551615");
    var float_values = dictionary<const u8[:], f64> {};
    float_values.insert("ratio", 1.25);
    assert(Z::Render("ratio=#{ratio}", float_values) == "ratio=1.25");
    var bool_values = dictionary<const u8[:], bool> {};
    bool_values.insert("enabled", true);
    let typed_chain = Z::FromString("enabled=#{enabled}");
    assert(Z::ByteBuffer(typed_chain, bool_values) == "enabled=true");

    var render_values = dictionary<const u8[:], const u8[:]> {};
    render_values.insert("name", "Tzuyu");
    let render_chain = Z::FromString("#{name} / #{missing}");
    var render_calls = 0;
    var render_output: u8[>..] = [];
    let render_written, render_failed = Z::RenderTo(render_chain, render_values) { piece =>
        render_calls++;
        if render_calls == 1 { assert(piece == ""); }
        else if render_calls == 2 { assert(piece == "Tzuyu"); }
        else if render_calls == 3 { assert(piece == " / "); }
        else if render_calls == 4 { assert(piece == "missing"); }
        else if render_calls == 5 { assert(piece == ""); }
        render_output.append(piece);
        Z::TemplateWriterResult { written: piece.len, has_error: false }
    };
    assert(render_calls == 5);
    assert(render_output == "Tzuyu / missing");
    assert(render_written == render_output.len && !render_failed);

    var partial_calls = 0;
    var partial_output: u8[>..] = [];
    let partial_written, partial_failed = Z::RenderTo(render_chain, render_values) { piece =>
        partial_calls++;
        let accepted = if partial_calls == 4 && piece.len > 2 { 2 } else { piece.len };
        partial_output.append(piece[..accepted]);
        Z::TemplateWriterResult { written: accepted, has_error: partial_calls == 4 }
    };
    assert(partial_calls == 5);
    assert(partial_output == "Tzuyu / mi");
    assert(partial_written == partial_output.len && partial_failed);
    var error_calls = 0;
    var error_output: u8[>..] = [];
    let error_written, error_failed = Z::RenderTo(render_chain, render_values) { piece =>
        error_calls++;
        error_output.append(piece);
        Z::TemplateWriterResult { written: piece.len, has_error: error_calls == 2 }
    };
    assert(error_calls == 5);
    assert(error_output == "Tzuyu / missing");
    assert(error_written == error_output.len && error_failed);
    var int8_values = dictionary<const u8[:], i8> {};
    int8_values.insert("value", -8);
    assert(Z::Render("#{value}", int8_values) == "-8");
    var int16_values = dictionary<const u8[:], i16> {};
    int16_values.insert("value", -16);
    assert(Z::Render("#{value}", int16_values) == "-16");
    var int32_values = dictionary<const u8[:], i32> {};
    int32_values.insert("value", -32);
    assert(Z::Render("#{value}", int32_values) == "-32");
    var uint8_values = dictionary<const u8[:], u8> {};
    uint8_values.insert("value", 8);
    assert(Z::Render("#{value}", uint8_values) == "8");
    var uint16_values = dictionary<const u8[:], u16> {};
    uint16_values.insert("value", 16);
    assert(Z::Render("#{value}", uint16_values) == "16");
    var uint32_values = dictionary<const u8[:], u32> {};
    uint32_values.insert("value", 32);
    assert(Z::Render("#{value}", uint32_values) == "32");
    var float32_values = dictionary<const u8[:], f32> {};
    float32_values.insert("value", 1.25);
    assert(Z::Render("#{value}", float32_values) == "1.25");
    var mixed_values = dictionary<const u8[:], Z::TemplateValue> {};
    mixed_values.insert("name", Z::ValueString("Tzuyu"));
    mixed_values.insert("signed", Z::ValueInt(-42));
    mixed_values.insert("unsigned", Z::ValueUint(18446744073709551615));
    mixed_values.insert("ratio", Z::ValueFloat(1.25));
    mixed_values.insert("enabled", Z::ValueBool(true));
    mixed_values.insert("empty", Z::ValueNull());
    assert(Z::Render("#{name} #{signed} #{unsigned} #{ratio} #{enabled} #{empty}", mixed_values) == "Tzuyu -42 18446744073709551615 1.25 true ");
    var dynamic_template_builder = X::AnyMapBegin();
    let dynamic_name = X::AnyString("Tzuyu");
    let dynamic_age = X::AnyInt(21);
    let dynamic_enabled = X::AnyBool(true);
    let dynamic_null = X::AnyNull();
    assert(X::AnyMapAppendString(dynamic_template_builder, "name", dynamic_name));
    assert(X::AnyMapAppendString(dynamic_template_builder, "age", dynamic_age));
    assert(X::AnyMapAppendString(dynamic_template_builder, "enabled", dynamic_enabled));
    assert(X::AnyMapAppendString(dynamic_template_builder, "empty", dynamic_null));
    let dynamic_template_values = X::AnyMapFinish(dynamic_template_builder);
    assert(Z::Render("#{name} #{age} #{enabled} [#{empty}]", dynamic_template_values) == "Tzuyu 21 true []");
    assert(Z::Render("missing=#{unknown}", dynamic_template_values) == "missing=unknown");
    var dynamic_render_chain = Z::FromString("name=#{name}");
    var dynamic_render_output: u8[>..] = [];
    let dynamic_render_written, dynamic_render_failed = Z::RenderTo(dynamic_render_chain, dynamic_template_values) { piece =>
        dynamic_render_output.append(piece);
        Z::TemplateWriterResult { written: piece.len, has_error: false }
    };
    assert(dynamic_render_output == "name=Tzuyu");
    assert(dynamic_render_written == dynamic_render_output.len && !dynamic_render_failed);
    let dynamic_template_chain = Z::FromString("#{name}:#{age}");
    assert(Z::Str(dynamic_template_chain, dynamic_template_values) == "Tzuyu:21");
    assert(Z::ByteBuffer(dynamic_template_chain, dynamic_template_values) == "Tzuyu:21");
    assert(Z::Render("#{this_key_is_longer_than_the_supported_thirty_two_character_limit}", values) == "#{this_key_is_longer_than_the_supported_thirty_two_character_limit}");
    assert(Z::Render("literal {name} and broken {/*name*/x}", values) == "literal {name} and broken {/*name*/x}");
    var memory_chain = Z::FromString("hello #{name}");
    assert(Z::Str(memory_chain, values) == "hello Tzuyu");
    Z::SetAutoRefresh(memory_chain, true);
    assert(Z::Render(memory_chain, values) == "hello Tzuyu");
    let updated_memory_chain = Z::ParseTemplate(memory_chain, "updated #{name}");
    assert(Z::Str(updated_memory_chain, values) == "updated Tzuyu");
    assert(Z::Str(memory_chain, values) == "updated Tzuyu");
    let debug_chain = Z::FromString("hello #{name}", true);
    let debug_filename = debug_chain.cache[..debug_chain.filename_len];
    assert(find(debug_filename, "ZTemplate_test.goose") >= 0);
    var debug_keys: const u8[:][>..] = ["alpha", "beta"];
    assert(Z::template_debug_key_list(debug_keys) == "[alpha beta]");
    assert(Z::Render(debug_chain, values) == "hello Tzuyu");
    let unchanged_memory_chain, memory_reload_ok = Z::Reload(updated_memory_chain);
    assert(memory_reload_ok && Z::Str(unchanged_memory_chain, values) == "updated Tzuyu");

    let patterns = [
        "hi my name /*!name*/, my age /*!age*/",
        "hi my name /*! name*/, my age /*! age*/",
        "hi my name /*!name */, my age /*!age */",
        "hi my name /*! name */, my age /*! age */",
        "hi my name [/*name*/], my age [/*age*/]",
        "hi my name [/* name*/], my age [/* age*/]",
        "hi my name [/*name */], my age [/*age */]",
        "hi my name [/* name */], my age [/* age */]",
        "hi my name {/*name*/}, my age {/*age*/}",
        "hi my name {/* name*/}, my age {/* age*/}",
        "hi my name {/*name */}, my age {/*age */}",
        "hi my name {/* name */}, my age {/* age */}",
        "hi my name { /* name */ }, my age { /* age */ }",
        "hi my name [ /* name */ ], my age [ /* age */ ]",
    ];
    for pattern in patterns {
        assert(Z::Render(pattern, values) == "hi my name Tzuyu, my age 21");
    }

    let path = str("/tmp/gotro-goose-template-", time_ns(), ".txt");
    assert(L::CreateFile(path, "hello #{name}"));
    let file_chain, parse_ok = Z::ParseFile(false, false, path);
    assert(parse_ok && Z::Str(file_chain, values) == "hello Tzuyu");
    let file_parts = Z::Parts(file_chain);
    let file_keys = Z::Keys(file_chain);
    assert(Z::Filename(file_chain) == path && !Z::AutoRefresh(file_chain) && !Z::PrintDebug(file_chain) && !Z::InMemory(file_chain));
    assert(file_parts.len == 2 && file_parts[0] == "hello " && file_parts[1] == "");
    assert(file_keys.len == 1 && file_keys[0] == "name");
    let file_mod_time = Z::ModTime(file_chain);
    assert(file_mod_time.UnixSeconds > 0 && file_mod_time.Nanoseconds >= 0 && file_mod_time.Nanoseconds < 1000000000);
    Z::SetAutoRefresh(file_chain, true);
    assert(Z::AutoRefresh(file_chain));
    assert(Z::template_debug_line(file_chain, 0) == "0 hello ");
    assert(Z::template_debug_line(file_chain, 1) == "1 ");
    let auto_chain, auto_parse_ok = Z::ParseFile(true, false, path);
    assert(auto_parse_ok && Z::Render(auto_chain, values) == "hello Tzuyu");
    assert(Z::AutoRefresh(auto_chain));
    let file_buffer = Z::ByteBuffer(file_chain, values);
    assert(file_buffer == "hello Tzuyu");
    Z::Print(file_chain);
    assert(L::CreateFile(path, "bye #{name}"));
    assert(Z::Str(file_chain, values) == "bye Tzuyu");
    assert(Z::Str(auto_chain, values) == "bye Tzuyu");
    let reloaded_chain, reload_ok = Z::Reload(file_chain);
    assert(reload_ok && Z::Str(reloaded_chain, values) == "bye Tzuyu");
    let file_result, file_ok = Z::RenderFile(path, values);
    assert(file_ok && file_result == "bye Tzuyu");
    let dynamic_file_result, dynamic_file_ok = Z::RenderFile(path, dynamic_template_values);
    assert(dynamic_file_ok && dynamic_file_result == "bye Tzuyu");
    assert(L::CreateFile(path, "count #{count}"));
    let int_file_result, int_file_ok = Z::RenderFile(path, int_values);
    assert(int_file_ok && int_file_result == "count -42");
    assert(L::CreateFile(path, "#{name} is #{enabled}"));
    let mixed_file_result, mixed_file_ok = Z::RenderFile(path, mixed_values);
    assert(mixed_file_ok && mixed_file_result == "Tzuyu is true");
    assert(delete_file(path));
    let failed_reload, failed_reload_ok = Z::Reload(reloaded_chain);
    let failed_reload_text = Z::Str(failed_reload, values);
    assert(!failed_reload_ok && find(failed_reload_text, "failed to stat the template: gotro-goose-template-") == 0);
    let missing_chain, missing_parse_ok = Z::ParseFile(false, false, str(path, ".missing"));
    let missing_parse_text = Z::Str(missing_chain, values);
    assert(!missing_parse_ok && find(missing_parse_text, "failed to stat the template: gotro-goose-template-") == 0);
    let missing_result, missing_ok = Z::RenderFile(str(path, ".missing"), values);
    assert(!missing_ok && missing_result.len == 0);

    let refresh_path = str("/tmp/gotro-goose-auto-refresh-", time_ns(), ".txt");
    assert(L::CreateFile(refresh_path, "old #{name}"));
    let parsed_auto_chain, parsed_auto_ok = Z::ParseFile(true, false, refresh_path);
    assert(parsed_auto_ok);
    var refresh_chain = parsed_auto_chain;
    assert(Z::Render(refresh_chain, values) == "old Tzuyu");
    sleep_ms(5);
    assert(L::CreateFile(refresh_path, "new #{name}"));
    assert(Z::Render(refresh_chain, values) == "new Tzuyu");
    sleep_ms(5);
    assert(L::CreateFile(refresh_path, "latest #{name}"));
    assert(Z::Render(refresh_chain, values) == "latest Tzuyu");
    assert(delete_file(refresh_path));
    assert(Z::Render(refresh_chain, values) == "latest Tzuyu");

    print("Gotro Goose Z template tests: ok");
}
