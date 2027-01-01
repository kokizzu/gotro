import std;
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import L from "../L";
import M from "../M";
import S from "../S";
import X from "../X";
import W2Http from "./http";
import W2 from "../W2";

fn main() {
    let operation = "# header\nquery Greeting($name: String!,) { greet(name: $name,) }";
    let tokens, operation_ok = W2::GraphqlTokenize(operation);
    assert(operation_ok);
    assert(tokens.len == 18);
    assert(tokens[0].Kind == W2::GraphqlTokenKind.Name);
    assert(W2::GraphqlTokenText(operation, tokens[0]) == "query");
    assert(W2::GraphqlTokenText(operation, tokens[1]) == "Greeting");
    assert(tokens[3].Kind == W2::GraphqlTokenKind.Punctuator && W2::GraphqlTokenText(operation, tokens[3]) == "$");
    assert(tokens[7].Kind == W2::GraphqlTokenKind.Punctuator && W2::GraphqlTokenText(operation, tokens[7]) == "!");

    let valid_documents = [
        "{ greet(name: \"Ada\") }",
        "query Greeting($name: String!, $ids: [ID!]! = []) @skip(if: false) { greet(name: $name) }",
        "mutation Update($input: Input = {x: 1, y: [true, null]}) { update(input: $input) }",
        "subscription Changed { changed }",
        "fragment UserFields on User { id ... on Person @include(if: true) { name } ...Other }",
        "{ field(alias: value, list: [1, 2.0, \"s\"], object: {inner: null}) }",
        "query Search($term: String!, $limit: Int = 10) { search(term: $term, limit: $limit) { ...SearchFields } } fragment SearchFields on Item { id }",
        "{ node { ... @include(if: true) { id } } }",
    ];
    for document in valid_documents { assert(W2::GraphqlDocumentSyntaxValid(document)); }
    for document in ["{}", "query", "{ field } trailing", "{ field() }", "{ field(arg:) }", "fragment on User { id }", "{ ... }", "query Q($x) { field }", "query Q($x: Int = $y) { field }", "{ field { child }", "{ field(arg: [1 }"] {
        assert(!W2::GraphqlDocumentSyntaxValid(document));
    }

    let values = "-2 0 42 -0.5 1.25e+4";
    let value_tokens, values_ok = W2::GraphqlTokenize(values);
    assert(values_ok && value_tokens.len == 5);
    assert(value_tokens[0].Kind == W2::GraphqlTokenKind.Int);
    assert(value_tokens[1].Kind == W2::GraphqlTokenKind.Int);
    assert(value_tokens[2].Kind == W2::GraphqlTokenKind.Int);
    assert(value_tokens[3].Kind == W2::GraphqlTokenKind.Float);
    assert(value_tokens[4].Kind == W2::GraphqlTokenKind.Float);

    let strings = "{ f(text: \"quoted\\nvalue\", block: \"\"\"first\nsecond\"\"\") }";
    let string_tokens, strings_ok = W2::GraphqlTokenize(strings);
    assert(strings_ok);
    var ordinary_strings = 0;
    var block_strings = 0;
    for index in string_tokens.len {
        if string_tokens[index].Kind == W2::GraphqlTokenKind.String { ordinary_strings++; }
        if string_tokens[index].Kind == W2::GraphqlTokenKind.BlockString { block_strings++; }
    }
    assert(ordinary_strings == 1 && block_strings == 1);

    let spread = "{ user { ... on Person { name } } }";
    let spread_tokens, spread_ok = W2::GraphqlTokenize(spread);
    assert(spread_ok);
    var spread_count = 0;
    for index in spread_tokens.len {
        if spread_tokens[index].Kind == W2::GraphqlTokenKind.Spread {
            assert(W2::GraphqlTokenText(spread, spread_tokens[index]) == "...");
            spread_count++;
        }
    }
    assert(spread_count == 1);

    let empty_tokens, empty_ok = W2::GraphqlTokenize("");
    assert(empty_ok && empty_tokens.len == 0);
    for invalid in ["01", "1.", "1e", "-", "1name", "..", "?", "\"unterminated", "\"bad\\q\"", "\"bad\\u12x4\"", "\"\"\"unterminated"] {
        let _, invalid_ok = W2::GraphqlTokenize(invalid);
        assert(!invalid_ok);
    }

    print("W2 GraphQL lexer/parser: ok");
}
