import std;
import dictionary;
import A from "../A";
import L from "../L";
import Z from "../Z";

fn main() {
    var values = dictionary<const u8[:], const u8[:]> {};
    values.insert("name", "Tzuyu");
    values.insert("age", "21");
    assert(Z::Render("hi #{name}, age #{age}", values) == "hi Tzuyu, age 21");
    assert(Z::Str("x #{ name } y", values) == "x Tzuyu y");
    assert(Z::Render("missing #{ absent }", values) == "missing absent");
    assert(Z::Render("no markers", values) == "no markers");
    assert(Z::Render("#{name", values) == "#{name");
    assert(Z::Render("#{name} and #{name}", values) == "Tzuyu and Tzuyu");
    assert(Z::Render("#{age}", values) == "21");
    assert(Z::Render("#{this_key_is_longer_than_the_supported_thirty_two_character_limit}", values) == "#{this_key_is_longer_than_the_supported_thirty_two_character_limit}");
    assert(Z::Render("literal {name} and broken {/*name*/x}", values) == "literal {name} and broken {/*name*/x}");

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
    let file_result, file_ok = Z::RenderFile(path, values);
    assert(file_ok && file_result == "hello Tzuyu");
    assert(delete_file(path));
    let missing_result, missing_ok = Z::RenderFile(str(path, ".missing"), values);
    assert(!missing_ok && missing_result.len == 0);

    print("Gotro Goose Z template tests: ok");
}
