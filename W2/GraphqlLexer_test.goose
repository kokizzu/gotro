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
    for document in valid_documents {
        assert(W2::GraphqlDocumentSyntaxValid(document));
        let _, parsed = W2::GraphqlParseDocument(document);
        assert(parsed);
    }

    let ast_source = "query Greeting($name: String!) { greeting: greet(name: $name) { id } }";
    let ast, ast_ok = W2::GraphqlParseDocument(ast_source);
    assert(ast_ok && ast.len == 10);
    assert(ast[0].Kind == W2::GraphqlNodeKind.Document && ast[0].FirstChild == 1);
    assert(ast[0].Start == 0 && ast[0].End == ast_source.len);
    assert(ast[1].Kind == W2::GraphqlNodeKind.Operation);
    assert(ast[1].Operation == W2::GraphqlOperationKind.Query);
    assert(ast_source[ast[1].NameStart..ast[1].NameEnd] == "Greeting");
    assert(ast[2].Kind == W2::GraphqlNodeKind.VariableDefinition && ast[2].Parent == 1);
    assert(ast[3].Kind == W2::GraphqlNodeKind.NamedType && ast[3].NonNull);
    assert(ast[4].Kind == W2::GraphqlNodeKind.SelectionSet);
    assert(ast[5].Kind == W2::GraphqlNodeKind.Field && ast[5].Parent == 4);
    assert(ast_source[ast[5].AliasStart..ast[5].AliasEnd] == "greeting");
    assert(ast_source[ast[5].NameStart..ast[5].NameEnd] == "greet");
    assert(ast[5].FirstChild == 6 && ast[6].NextSibling == 8);
    assert(ast[6].Kind == W2::GraphqlNodeKind.Argument && ast[6].FirstChild == 7);
    assert(ast[7].Kind == W2::GraphqlNodeKind.Variable);
    assert(ast_source[ast[7].NameStart..ast[7].NameEnd] == "name");
    assert(ast[8].Kind == W2::GraphqlNodeKind.SelectionSet && ast[8].Parent == 5);
    assert(ast[9].Kind == W2::GraphqlNodeKind.Field && ast[9].Parent == 8);

    let type_source = "query Items($ids: [ID!]!) { items(ids: $ids) }";
    let type_ast, type_ok = W2::GraphqlParseDocument(type_source);
    assert(type_ok && type_ast[3].Kind == W2::GraphqlNodeKind.ListType && type_ast[3].NonNull);
    assert(type_ast[4].Kind == W2::GraphqlNodeKind.NamedType && type_ast[4].NonNull);
    assert(type_source[type_ast[4].NameStart..type_ast[4].NameEnd] == "ID");

    let value_source = "{ field(arg: [{key: [1, true, null]}]) }";
    let value_ast, value_ok = W2::GraphqlParseDocument(value_source);
    assert(value_ok && value_ast.len == 12);
    assert(value_ast[4].Kind == W2::GraphqlNodeKind.Argument);
    assert(value_ast[5].Kind == W2::GraphqlNodeKind.ListValue);
    assert(value_ast[6].Kind == W2::GraphqlNodeKind.ObjectValue);
    assert(value_ast[7].Kind == W2::GraphqlNodeKind.ObjectField);
    assert(value_ast[8].Kind == W2::GraphqlNodeKind.ListValue);
    assert(value_ast[9].Kind == W2::GraphqlNodeKind.IntValue);
    assert(value_ast[10].Kind == W2::GraphqlNodeKind.EnumValue);
    assert(value_ast[11].Kind == W2::GraphqlNodeKind.EnumValue);

    let fragment_source = "fragment UserBits on User { id } query Find { user { ...UserBits } }";
    let fragment_ast, fragment_ok = W2::GraphqlParseDocument(fragment_source);
    assert(fragment_ok);
    var saw_fragment = false;
    var saw_spread = false;
    for index in fragment_ast.len {
        if fragment_ast[index].Kind == W2::GraphqlNodeKind.FragmentDefinition { saw_fragment = true; }
        if fragment_ast[index].Kind == W2::GraphqlNodeKind.FragmentSpread { saw_spread = true; }
    }
    assert(saw_fragment && saw_spread);

    let mutation_ast, mutation_ok = W2::GraphqlParseDocument("mutation Change { change }");
    assert(mutation_ok && mutation_ast[1].Operation == W2::GraphqlOperationKind.Mutation);
    let subscription_ast, subscription_ok = W2::GraphqlParseDocument("subscription Watch { changed }");
    assert(subscription_ok && subscription_ast[1].Operation == W2::GraphqlOperationKind.Subscription);

    let multiple_source = "query First { first } query Second { second } fragment Shared on Query { id }";
    let multiple_ast, multiple_ok = W2::GraphqlParseDocument(multiple_source);
    assert(multiple_ok);
    let selected_second, selected_second_ok = W2::GraphqlSelectOperation(multiple_source, multiple_ast, "Second", true);
    assert(selected_second_ok && multiple_ast[selected_second].Operation == W2::GraphqlOperationKind.Query);
    assert(multiple_source[multiple_ast[selected_second].NameStart..multiple_ast[selected_second].NameEnd] == "Second");
    let _, missing_operation = W2::GraphqlSelectOperation(multiple_source, multiple_ast, "Missing", true);
    assert(!missing_operation);
    let _, unnamed_multiple = W2::GraphqlSelectOperation(multiple_source, multiple_ast, "", false);
    assert(!unnamed_multiple);

    let single_source = "fragment Shared on User { id } { user { ...Shared } }";
    let single_ast, single_ok = W2::GraphqlParseDocument(single_source);
    assert(single_ok);
    let selected_single, selected_single_ok = W2::GraphqlSelectOperation(single_source, single_ast, "", false);
    assert(selected_single_ok && selected_single == 5);
    let _, named_anonymous = W2::GraphqlSelectOperation(single_source, single_ast, "Shared", true);
    assert(!named_anonymous);

    for document in ["{}", "query", "{ field } trailing", "{ field() }", "{ field(arg:) }", "fragment on User { id }", "{ ... }", "query Q($x) { field }", "query Q($x: Int = $y) { field }", "{ field { child }", "{ field(arg: [1 }"] {
        assert(!W2::GraphqlDocumentSyntaxValid(document));
        let _, invalid_ast = W2::GraphqlParseDocument(document);
        assert(!invalid_ast);
    }
    let _, empty_ast = W2::GraphqlParseDocument("");
    assert(!empty_ast);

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
