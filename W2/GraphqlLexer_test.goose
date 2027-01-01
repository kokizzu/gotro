import std;
import json;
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

fn graphql_test_variables_valid(
    source: const u8[:], config: W2::GeneratorConfig, variables_json: const u8[:],
) -> bool {
    let nodes, parsed = W2::GraphqlParseDocument(source);
    if !parsed { return false; }
    let operation, selected = W2::GraphqlSelectOperation(source, nodes, "", false);
    if !selected { return false; }
    var variable_nodes: json::Node[>..] = [];
    var decoded:        u8[>..]         = [];
    let variables, parse_error = json::parse(variables_json, variable_nodes, decoded);
    if parse_error.len > 0 { return false; }
    return W2::GraphqlValidateOperationFieldsWithVariables(source, nodes, operation, config, variables);
}

fn graphql_test_variables_json_valid(
    source: const u8[:], config: W2::GeneratorConfig, variables_json: const u8[:],
) -> bool {
    let nodes, parsed = W2::GraphqlParseDocument(source);
    if !parsed { return false; }
    let operation, selected = W2::GraphqlSelectOperation(source, nodes, "", false);
    if !selected { return false; }
    return W2::GraphqlValidateOperationFieldsWithVariablesJSON(source, nodes, operation, config, variables_json);
}

fn graphql_test_variable_any(variables_json: const u8[:], name: const u8[:]) -> X::Any, bool {
    let variables, parsed = X::AnyFromJsonExact(variables_json);
    if !parsed || X::AnyKind(variables) != X::AnyKindMap { return X::AnyInvalid(), false; }
    return X::AnyMapGetString(variables, name);
}

fn graphql_test_visit_root_fields(
    source: const u8[:], variables_json: const u8[:], output: A::StringList&,
) -> bool {
    let nodes, parsed = W2::GraphqlParseDocument(source);
    if !parsed { return false; }
    let operation, selected = W2::GraphqlSelectOperation(source, nodes, "", false);
    if !selected { return false; }
    var variable_nodes: json::Node[>..] = [];
    var decoded:        u8[>..]         = [];
    let variables, parse_error = json::parse(variables_json, variable_nodes, decoded);
    if parse_error.len > 0 { return false; }
    return W2::GraphqlVisitOperationRootFields(source, nodes, operation, variables) { response_key, _ =>
        A::StringListPush(output, response_key);
        true
    };
}

fn graphql_test_visit_boolean_directives(variables_json: const u8[:], expected_field: const u8[:]) -> bool {
    let source = "query Coerce($condition: Boolean!) { included: greet @include(if: $condition) { count } skipped: greet @skip(if: $condition) { count } }";
    var visited = A::NewStringList();
    if !graphql_test_visit_root_fields(source, variables_json, visited) { return false; }
    return A::StringListLen(visited) == 1 && A::StringListAt(visited, 0) == expected_field;
}

fn graphql_test_recursive_model_schema() {
    let node_fields: W2::StructField[2] = [
        W2::StructField { Name: "Value", Type: "string", MapKeyType: "", Tags: "", Comment: "", IsArray: false, IsMap: false },
        W2::StructField { Name: "Child", Type: "rqAuth.Node", MapKeyType: "", Tags: "", Comment: "", IsArray: false, IsMap: false },
    ];
    let input_fields: W2::StructField[1] = [
        W2::StructField { Name: "Node", Type: "rqAuth.Node", MapKeyType: "", Tags: "", Comment: "", IsArray: false, IsMap: false },
    ];
    let output_fields: W2::StructField[1] = [
        W2::StructField { Name: "Node", Type: "rqAuth.Node", MapKeyType: "", Tags: "", Comment: "", IsArray: false, IsMap: false },
    ];
    let no_errors: W2::ErrorSpec[0] = [];
    var no_names: const u8[:][>..] = [];
    let routes: W2::RouteSpec[1] = [
        W2::RouteSpec {
            Name:        "echo", Method: "POST", Path: "/echo", Handler: "Echo", UploadField: "",
            InputFields: input_fields, OutputFields: output_fields,
            Reads:       no_names, Writes: no_names, Statistics: no_names, Dependencies: no_names, Errors: no_errors,
        },
    ];
    let models: W2::ModelSpec[1] = [
        W2::ModelSpec { Name: "rqAuth.Node", Fields: node_fields },
    ];
    let config = W2::GeneratorConfig {
        ProjectName: "recursive-graphql-test", ApiPrefix: "/api", GooseImportPath: "", UpdatedAt: 0, Port: 8080,
        Routes:      routes, Models: models, ThirdParties: no_names,
    };
    let sdl = W2::BuildGraphqlSDL(config);
    assert(find(sdl, "input rqAuth_NodeInput {\n  value: String\n  child: rqAuth_NodeInput\n}") >= 0);
    assert(find(sdl, "type rqAuth_Node {\n  value: String\n  child: rqAuth_Node\n}") >= 0);

    let nested_source = "{ echo(node: { value: \"root\", child: { value: \"leaf\" } }) { node { value child { value } } } }";
    let nested_nodes, nested_parsed = W2::GraphqlParseDocument(nested_source);
    assert(nested_parsed);
    let nested_operation, nested_selected = W2::GraphqlSelectOperation(nested_source, nested_nodes, "", false);
    assert(nested_selected);
    assert(W2::GraphqlValidateOperationFields(nested_source, nested_nodes, nested_operation, config));

    let variables_query = "query Recursive($node: rqAuth_NodeInput!) { echo(node: $node) { node { value child { value } } } }";
    assert(graphql_test_variables_json_valid(
        variables_query, config,
        "{\"node\":{\"value\":\"root\",\"child\":{\"value\":\"leaf\"}}}",
    ));
    assert(!graphql_test_variables_json_valid(
        variables_query, config,
        "{\"node\":{\"value\":\"root\",\"child\":{\"value\":7}}}",
    ));
}

root struct GraphqlHTTPHandleTestState {
    Allowed:        bool,
    AuthorizeCalls: i64,
    ResolverCalls:  i64,
}

fn graphql_http_handle_authorize(
    state:   GraphqlHTTPHandleTestState&,
    req:     const http::Request&,
    request: const W2::GraphqlHTTPRequest&,
) -> bool {
    state.AuthorizeCalls++;
    assert(req.method == "POST");
    assert(request.Query.len > 0);
    return state.Allowed;
}

fn graphql_http_handle_resolver(
    state:           GraphqlHTTPHandleTestState&,
    req:             const http::Request&,
    request:         const W2::GraphqlHTTPRequest&,
    source:          const u8[:],
    nodes:           const W2::GraphqlNode[:],
    operation_index: i64,
    response_key:    const u8[:],
    fields:          const i64[:],
    variables:       json::Node?,
    path:            const u8[:],
    field_json:      u8[>..]&,
    field_errors:    u8[>..]&,
) -> W2::GraphqlResolverStatus {
    state.ResolverCalls++;
    assert(req.method == "POST" && request.Query.len > 0);
    if response_key != "greet" || fields.len != 1 {
        return W2::GraphqlResolverStatus { ErrorMessage: "unexpected field", HasError: true };
    }
    return W2::GraphqlExecuteObjectFieldsWithMergedSelectionsAfterValidation(
        source, nodes, operation_index, fields, "greetOut", variables, path, field_json, field_errors,
    ) { child_source, child_nodes, child_key, child_fields, child_variables, child_path, child_json, child_errors =>
        assert(child_key == "count" && child_fields.len == 1);
        child_json.append("7");
        W2::GraphqlResolverStatus { ErrorMessage: "", HasError: false }
    };
}

fn graphql_http_expect_diagnostic(
    request: const http::Request&, schema: W2::GeneratorConfig,
    body:    const u8[:], encoded_message: const u8[:],
) -> bool {
    var response_buf: u8[>..] = [];
    var keep_alive = true;
    var stream = http::Stream { .. };
    var reply = http::Reply { buf: response_buf, common: "", keep_alive: keep_alive, minor: 1, head: false, stream: stream, .. };
    var state = GraphqlHTTPHandleTestState { Allowed: true, .. };
    let status = W2::GraphqlHTTPHandleRequest(
        request, body, 0, 0, schema, reply, state, graphql_http_handle_authorize, graphql_http_handle_resolver,
    );
    if status != 200 || state.AuthorizeCalls != 1 || state.ResolverCalls != 0 { return false; }
    if find(response_buf, "HTTP/1.1 200 ") != 0 || find(response_buf, "Cache-Control: no-store\r\n") < 0 { return false; }
    let body_at = find(response_buf, "\r\n\r\n");
    if body_at < 0 { return false; }
    if find(response_buf[body_at + 4..], encoded_message) < 0 {
        print("GraphQL diagnostic expected:", encoded_message);
        print("GraphQL diagnostic response:", response_buf[body_at + 4..]);
        return false;
    }
    return true;
}

fn graphql_http_expect_body(
    request:       const http::Request&, schema: W2::GeneratorConfig, body: const u8[:],
    expected_body: const u8[:], expected_resolver_calls: i64,
) -> bool {
    var response_buf: u8[>..] = [];
    var keep_alive = true;
    var stream = http::Stream { .. };
    var reply = http::Reply { buf: response_buf, common: "", keep_alive: keep_alive, minor: 1, head: false, stream: stream, .. };
    var state = GraphqlHTTPHandleTestState { Allowed: true, .. };
    let status = W2::GraphqlHTTPHandleRequest(
        request, body, 0, 0, schema, reply, state, graphql_http_handle_authorize, graphql_http_handle_resolver,
    );
    if status != 200 || state.AuthorizeCalls != 1 || state.ResolverCalls != expected_resolver_calls { return false; }
    if find(response_buf, "HTTP/1.1 200 ") != 0 || find(response_buf, "Cache-Control: no-store\r\n") < 0 { return false; }
    let body_at = find(response_buf, "\r\n\r\n");
    if body_at < 0 { return false; }
    if response_buf[body_at + 4..] != expected_body {
        print("GraphQL response expected:", expected_body);
        print("GraphQL response actual:", response_buf[body_at + 4..]);
        return false;
    }
    return true;
}

fn main() {
    graphql_test_recursive_model_schema();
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

    let user_fields: W2::StructField[4] = [
        W2::StructField { Name: "UserId", Type: "int64", MapKeyType: "", Tags: "", Comment: "", IsArray: false, IsMap: false },
        W2::StructField { Name: "Name", Type: "string", MapKeyType: "", Tags: "", Comment: "", IsArray: false, IsMap: false },
        W2::StructField { Name: "Location", Type: "Location", MapKeyType: "", Tags: "", Comment: "", IsArray: false, IsMap: false },
        W2::StructField { Name: "Adapter", Type: "string", MapKeyType: "", Tags: "", Comment: "", IsArray: false, IsMap: false },
    ];
    let location_fields: W2::StructField[1] = [
        W2::StructField { Name: "City", Type: "string", MapKeyType: "", Tags: "", Comment: "", IsArray: false, IsMap: false },
    ];
    let greet_fields: W2::StructField[3] = [
        W2::StructField { Name: "User", Type: "rqAuth.User", MapKeyType: "", Tags: "", Comment: "", IsArray: false, IsMap: false },
        W2::StructField { Name: "Count", Type: "int64", MapKeyType: "", Tags: "", Comment: "", IsArray: false, IsMap: false },
        W2::StructField { Name: "Adapter", Type: "string", MapKeyType: "", Tags: "", Comment: "", IsArray: false, IsMap: false },
    ];
    let greet_inputs: W2::StructField[9] = [
        W2::StructField { Name: "Name", Type: "string", MapKeyType: "", Tags: "", Comment: "", IsArray: false, IsMap: false },
        W2::StructField { Name: "Limit", Type: "int64", MapKeyType: "", Tags: "", Comment: "", IsArray: false, IsMap: false },
        W2::StructField { Name: "Secret", Type: "string", MapKeyType: "", Tags: "graphql:\"-\"", Comment: "", IsArray: false, IsMap: false },
        W2::StructField { Name: "Names", Type: "string", MapKeyType: "", Tags: "", Comment: "", IsArray: true, IsMap: false },
        W2::StructField { Name: "Enabled", Type: "bool", MapKeyType: "", Tags: "", Comment: "", IsArray: false, IsMap: false },
        W2::StructField { Name: "UserId", Type: "int64", MapKeyType: "", Tags: "", Comment: "", IsArray: false, IsMap: false },
        W2::StructField { Name: "Score", Type: "float64", MapKeyType: "", Tags: "", Comment: "", IsArray: false, IsMap: false },
        W2::StructField { Name: "Profile", Type: "rqAuth.User", MapKeyType: "", Tags: "", Comment: "", IsArray: false, IsMap: false },
        W2::StructField { Name: "Profiles", Type: "rqAuth.User", MapKeyType: "", Tags: "", Comment: "", IsArray: true, IsMap: false },
    ];
    let profile_inputs: W2::StructField[4] = [
        W2::StructField { Name: "Limit", Type: "int64", MapKeyType: "", Tags: "", Comment: "", IsArray: false, IsMap: false },
        W2::StructField { Name: "Limits", Type: "int64", MapKeyType: "", Tags: "", Comment: "", IsArray: false, IsMap: false },
        W2::StructField { Name: "Limiting", Type: "int64", MapKeyType: "", Tags: "", Comment: "", IsArray: false, IsMap: false },
        W2::StructField { Name: "Name", Type: "string", MapKeyType: "", Tags: "", Comment: "", IsArray: false, IsMap: false },
    ];
    let rename_fields: W2::StructField[1] = [
        W2::StructField { Name: "Name", Type: "string", MapKeyType: "", Tags: "", Comment: "", IsArray: false, IsMap: false },
    ];
    let empty_fields: W2::StructField[0] = [];
    var empty_names:    const u8[:][>..] = [];
    var mutation_names: const u8[:][>..] = [];
    mutation_names.push("User");
    let empty_errors: W2::ErrorSpec[0] = [];
    let models: W2::ModelSpec[2] = [
        W2::ModelSpec { Name: "rqAuth.User", Fields: user_fields },
        W2::ModelSpec { Name: "rqAuth.Location", Fields: location_fields },
    ];
    let routes: W2::RouteSpec[3] = [
        W2::RouteSpec {
            Name:        "greet", Method: "GET", Path: "/greet", Handler: "Greet", UploadField: "",
            InputFields: greet_inputs, OutputFields: greet_fields,
            Reads:       empty_names, Writes: empty_names,
            Statistics:  empty_names, Dependencies: empty_names, Errors: empty_errors,
        },
        W2::RouteSpec {
            Name:        "profile", Method: "GET", Path: "/profile", Handler: "Profile", UploadField: "",
            InputFields: profile_inputs, OutputFields: user_fields,
            Reads:       empty_names, Writes: empty_names,
            Statistics:  empty_names, Dependencies: empty_names, Errors: empty_errors,
        },
        W2::RouteSpec {
            Name:        "rename", Method: "POST", Path: "/rename", Handler: "Rename", UploadField: "",
            InputFields: empty_fields, OutputFields: rename_fields, Reads: empty_names, Writes: mutation_names,
            Statistics:  empty_names, Dependencies: empty_names, Errors: empty_errors,
        },
    ];
    let schema = W2::GeneratorConfig {
        ProjectName: "graphql-test", ApiPrefix: "/api", GooseImportPath: "", UpdatedAt: 0, Port: 8080,
        Routes:      routes, Models: models, ThirdParties: empty_names,
    };
    let test_sdl = W2::BuildGraphqlSDL(schema);
    assert(find(test_sdl, "greet(name: String, limit: Int, names: [String], enabled: Boolean, userId: ID, score: Float, profile: rqAuth_UserInput, profiles: [rqAuth_UserInput]): greetOut!") >= 0);
    assert(find(test_sdl, "user: rqAuth_User") >= 0 && find(test_sdl, "adapter: String") >= 0);
    assert(find(test_sdl, "secret:") < 0 && find(test_sdl, "rqAuth_User {\n  userId: ID") >= 0);
    assert(find(test_sdl, "input rqAuth_UserInput {\n  userId: ID\n  name: String\n  location: rqAuth_LocationInput\n}") >= 0);
    assert(find(test_sdl, "input rqAuth_LocationInput {\n  city: String\n}") >= 0);

    for valid in [
        "{ greet { user { userId name } count } }",
        "{ greet { user { location { city } } } }",
        "{ greet { adapter } }",
        "{ greet(name: \"Ada\", limit: 5) { count } }",
        "{ greet(profile: { userId: 7, name: \"Ada\", location: { city: \"London\" } }) { count } }",
        "{ greet(profiles: [{ name: \"Ada\" }, { location: { city: \"London\" } }]) { count } }",
        "{ greet(profiles: { name: \"Ada\" }) { count } }",
        "{ greet(name: null, limit: -2147483648, names: \"Ada\", enabled: true, userId: 5) { count } }",
        "query Find($limit: Int!, $names: [String!]!) { greet(limit: $limit, names: $names) { count } }",
        "query Find($userId: ID) { greet(userId: $userId) { count } }",
        "query Include($show: Boolean!) { greet @include(if: $show) { count } }",
        "query IncludeDefault($show: Boolean = false) { greet @include(if: $show) { count } }",
        "{ greet(name: \"Ada\") @include(if: false) @include(if: true) { count } }",
        "{ greet(name: \"Ada\") @skip(if: true) @skip(if: false) { count } }",
        "{ ... on Query @skip(if: false) { greet { count } } }",
        "{ greet { count } }",
        "query Find { result: greet { user { ...UserFields } } } fragment UserFields on rqAuth_User { id: userId name }",
        "{ ... on Query { greet { ... on greetOut { user { ... on rqAuth_User { name } } } } } }",
        "mutation Change { rename { name } }",
        "{ greet { __typename user { __typename name } } }",
    ] {
        let field_ast, field_ok = W2::GraphqlParseDocument(valid);
        assert(field_ok);
        let operation, selected = W2::GraphqlSelectOperation(valid, field_ast, "", false);
        assert(selected);
        assert(W2::GraphqlValidateOperationFields(valid, field_ast, operation, schema));
    }
    for invalid in [
        "{ unknown { count } }",
        "{ greet(unknown: 1) { count } }",
        "{ greet(secret: \"not-exposed\") { count } }",
        "{ greet(name: \"Ada\", name: \"Grace\") { count } }",
        "{ greet(name: 5) { count } }",
        "{ greet(profile: { unknown: \"Ada\" }) { count } }",
        "{ greet(profile: { location: { unknown: \"London\" } }) { count } }",
        "{ greet(profile: { location: \"London\" }) { count } }",
        "{ greet(profile: { name: \"Ada\", name: \"Grace\" }) { count } }",
        "query WrongModel($profile: rqAuth_LocationInput) { greet(profile: $profile) { count } }",
        "query WrongModel($profile: String) { greet(profile: $profile) { count } }",
        "{ greet(limit: \"5\") { count } }",
        "{ greet(limit: 1.5) { count } }",
        "{ greet(limit: 2147483648) { count } }",
        "{ greet(names: [\"Ada\", 5]) { count } }",
        "{ greet(enabled: \"true\") { count } }",
        "{ greet(userId: true) { count } }",
        "query Wrong($limit: String) { greet(limit: $limit) { count } }",
        "{ greet @include { count } }",
        "{ greet @include(if: \"yes\") { count } }",
        "{ greet @include(if: true, extra: false) { count } }",
        "{ greet @custom(flag: true) { count } }",
        "query WrongLocation @include(if: true) { greet { count } }",
        "query NullableDirective($show: Boolean) { greet @include(if: $show) { count } }",
        "query NullDefaultDirective($show: Boolean = null) { greet @include(if: $show) { count } }",
        "{ greet(limit: $missing) { count } }",
        "{ rename { name } }",
        "mutation Change { greet { count } }",
        "{ greet { missing } }",
        "{ greet { user } }",
        "{ greet { count { nested } } }",
        "{ greet { user { name { nested } } } }",
        "{ greet { user { location { unknown } } } }",
        "{ greet { user(name: \"Ada\") { name } } }",
        "{ greet { user { adapter } } }",
        "{ greet { ...UserFields } } fragment UserFields on rqAuth_User { name }",
        "{ greet { ...UserFields } } fragment UserFields on Query { name }",
        "{ greet { ...Loop } } fragment Loop on greetOut { ...Loop }",
    ] {
        let field_ast, field_ok = W2::GraphqlParseDocument(invalid);
        assert(field_ok);
        let operation, selected = W2::GraphqlSelectOperation(invalid, field_ast, "", false);
        assert(selected);
        let valid_fields = W2::GraphqlValidateOperationFields(invalid, field_ast, operation, schema);
        if valid_fields { print("unexpectedly valid GraphQL document:", invalid); }
        assert(!valid_fields);
    }

    let variables_query = "query Vars($limit: Int!, $names: [String!]!, $enabled: Boolean, $userId: ID, $score: Float!) { greet(limit: $limit, names: $names, enabled: $enabled, userId: $userId, score: $score) { count } }";
    assert(graphql_test_variables_valid(
        variables_query, schema,
        "{\"limit\":5,\"names\":\"Ada\",\"enabled\":true,\"userId\":7,\"score\":1.5,\"extra\":{\"ignored\":true}}",
    ));
    assert(graphql_test_variables_json_valid(
        "query ModelInput($profile: rqAuth_UserInput!, $profiles: [rqAuth_UserInput!]) { greet(profile: $profile, profiles: $profiles) { count } }",
        schema,
        "{\"profile\":{\"userId\":7,\"name\":\"Ada\",\"location\":{\"city\":\"London\"}},\"profiles\":[{\"name\":\"Grace\"}]}",
    ));
    assert(graphql_test_variables_json_valid(
        "query ModelInput($profile: rqAuth_UserInput, $profiles: [rqAuth_UserInput!]) { greet(profile: $profile, profiles: $profiles) { count } }",
        schema,
        "{\"profiles\":{\"name\":\"Grace\"}}",
    ));
    assert(!graphql_test_variables_json_valid(
        "query ModelInput($profile: rqAuth_UserInput!) { greet(profile: $profile) { count } }",
        schema,
        "{\"profile\":{\"location\":\"London\"}}",
    ));
    assert(!graphql_test_variables_json_valid(
        "query ModelInput($profile: rqAuth_UserInput!) { greet(profile: $profile) { count } }",
        schema,
        "{\"profile\":{\"unknown\":\"Ada\"}}",
    ));
    assert(graphql_test_variables_valid(
        "query List($names: [String!]!, $score: Float) { greet(names: $names, score: $score) { count } }", schema,
        "{\"names\":[\"Ada\",\"Grace\"],\"score\":2.5}",
    ));
    let absent_required_source = "query Required($limit: Int!) { greet(limit: $limit) { count } }";
    let absent_required_ast, absent_required_parse = W2::GraphqlParseDocument(absent_required_source);
    assert(absent_required_parse);
    let absent_required_operation, absent_required_selected = W2::GraphqlSelectOperation(absent_required_source, absent_required_ast, "", false);
    assert(absent_required_selected);
    assert(!W2::GraphqlValidateOperationFieldsWithVariables(absent_required_source, absent_required_ast, absent_required_operation, schema, null));
    let absent_optional_source = "query Optional($enabled: Boolean) { greet(enabled: $enabled) { count } }";
    let absent_optional_ast, absent_optional_parse = W2::GraphqlParseDocument(absent_optional_source);
    assert(absent_optional_parse);
    let absent_optional_operation, absent_optional_selected = W2::GraphqlSelectOperation(absent_optional_source, absent_optional_ast, "", false);
    assert(absent_optional_selected);
    assert(W2::GraphqlValidateOperationFieldsWithVariables(absent_optional_source, absent_optional_ast, absent_optional_operation, schema, null));
    assert(graphql_test_variables_valid(
        "query Defaulted($limit: Int! = 5) { greet(limit: $limit) { count } }", schema, "{}",
    ));
    assert(graphql_test_variables_valid(
        "query DefaultedList($names: [String!]! = [\"Ada\"]) { greet(names: $names) { count } }", schema, "{}",
    ));
    assert(graphql_test_variables_valid(
        "query Include($show: Boolean!) { greet @include(if: $show) { count } }", schema, "{\"show\":true}",
    ));
    assert(graphql_test_variables_valid(
        "query IncludeDefault($show: Boolean = false) { greet @include(if: $show) { count } }", schema, "{}",
    ));
    assert(graphql_test_variables_valid(
        "query IncludeFragment($show: Boolean!) { greet { user { ...UserFields @include(if: $show) } } } fragment UserFields on rqAuth_User { name }", schema,
        "{\"show\":false}",
    ));
    assert(graphql_test_variables_valid(
        "query Optional($enabled: Boolean) { greet(enabled: $enabled) { count } }", schema, "{\"enabled\":null}",
    ));
    assert(graphql_test_variables_valid(
        "query Optional($enabled: Boolean) { greet(enabled: $enabled) { count } }", schema, "{}",
    ));
    assert(graphql_test_variables_valid(
        "query Optional($enabled: Boolean) { greet(enabled: $enabled) { count } }", schema, "null",
    ));
    assert(graphql_test_variables_valid(
        "query Identifier($userId: ID!) { greet(userId: $userId) { count } }", schema,
        "{\"userId\":\"acct-7\"}",
    ));
    assert(graphql_test_variables_valid(
        "query Identifier($userId: ID!) { greet(userId: $userId) { count } }", schema,
        "{\"userId\":1,\"userId\":\"last-wins\"}",
    ));
    assert(graphql_test_variables_json_valid(
        "query Identifier($userId: ID!) { greet(userId: $userId) { count } }", schema,
        "{\"userId\":18446744073709551615}",
    ));
    assert(!graphql_test_variables_valid(
        "query Identifier($userId: ID!) { greet(userId: $userId) { count } }", schema,
        "{\"userId\":18446744073709551615}",
    ));
    var exact_id_text: u8[>..] = [];
    assert(W2::GraphqlVariableIDText("{\"userId\":18446744073709551615}", "userId", exact_id_text));
    assert(exact_id_text == "18446744073709551615");
    assert(W2::GraphqlVariableIDText("{\"userId\":\"acct-7\"}", "userId", exact_id_text));
    assert(exact_id_text == "acct-7");
    assert(W2::GraphqlVariableIDText("{\"userId\":-9223372036854775808}", "userId", exact_id_text));
    assert(exact_id_text == "-9223372036854775808");
    assert(W2::GraphqlVariableIDText("{\"userId\":-0}", "userId", exact_id_text));
    assert(exact_id_text == "0");
    assert(W2::GraphqlVariableIDText("{\"userId\":2.5}", "userId", exact_id_text));
    assert(exact_id_text == "2.5");
    assert(W2::GraphqlVariableIDText("{\"userId\":1.0}", "userId", exact_id_text));
    assert(exact_id_text == "1");
    assert(W2::GraphqlVariableIDText("{\"userId\":1e20}", "userId", exact_id_text));
    assert(exact_id_text == "1e+20");
    let composite_id, composite_id_found = graphql_test_variable_any("{\"userId\":{\"z\":2,\"a\":[true,null,\"x\"]}}", "userId");
    assert(composite_id_found && W2::GraphqlVariableAsText(composite_id, exact_id_text));
    assert(exact_id_text == "map[a:[true <nil> x] z:2]");
    var scalar_text: u8[>..] = [];
    let composite_string, composite_string_found = graphql_test_variable_any("{\"value\":{\"z\":2,\"a\":[true,null,\"x\"]}}", "value");
    assert(composite_string_found && W2::GraphqlVariableAsText(composite_string, scalar_text));
    assert(scalar_text == "map[a:[true <nil> x] z:2]");
    let string_bool, string_bool_found = graphql_test_variable_any("{\"value\":true}", "value");
    assert(string_bool_found && W2::GraphqlVariableAsText(string_bool, scalar_text));
    assert(scalar_text == "true");
    let string_array, string_array_found = graphql_test_variable_any("{\"value\":[\"a\",2]}", "value");
    assert(string_array_found && W2::GraphqlVariableAsText(string_array, scalar_text));
    assert(scalar_text == "[a 2]");
    let bool_arg, bool_found = graphql_test_variable_any("{\"value\":\"no\"}", "value");
    let coerced_bool, bool_valid = W2::GraphqlVariableAsBool(bool_arg);
    assert(bool_found && bool_valid && coerced_bool);
    let false_string_arg, false_string_found = graphql_test_variable_any("{\"value\":\"false\"}", "value");
    let false_string, false_string_valid = W2::GraphqlVariableAsBool(false_string_arg);
    assert(false_string_found && false_string_valid && !false_string);
    let zero_bool_arg, zero_bool_found = graphql_test_variable_any("{\"value\":0}", "value");
    let zero_bool, zero_bool_valid = W2::GraphqlVariableAsBool(zero_bool_arg);
    assert(zero_bool_found && zero_bool_valid && !zero_bool);
    let object_arg, object_found = graphql_test_variable_any("{\"value\":{}}", "value");
    let coerced_false, false_valid = W2::GraphqlVariableAsBool(object_arg);
    assert(object_found && false_valid && !coerced_false);
    let int_arg, int_found = graphql_test_variable_any("{\"value\":\"-2.5\"}", "value");
    let coerced_int, int_valid = W2::GraphqlVariableAsInt(int_arg);
    assert(int_found && int_valid && coerced_int == -2);
    let bool_int_arg, bool_int_found = graphql_test_variable_any("{\"value\":true}", "value");
    let bool_int, bool_int_valid = W2::GraphqlVariableAsInt(bool_int_arg);
    assert(bool_int_found && bool_int_valid && bool_int == 1);
    let large_int_arg, large_int_found = graphql_test_variable_any("{\"value\":2147483648}", "value");
    let invalid_int, invalid_int_valid = W2::GraphqlVariableAsInt(large_int_arg);
    assert(large_int_found && !invalid_int_valid && invalid_int == 0);
    let nan_int_arg, nan_int_found = graphql_test_variable_any("{\"value\":\"NaN\"}", "value");
    let nan_int, nan_int_valid = W2::GraphqlVariableAsInt(nan_int_arg);
    assert(nan_int_found && !nan_int_valid && nan_int == 0);
    assert(!graphql_test_variables_valid(
        "query Coerce($value: Int!) { greet(limit: $value) { count } }", schema, "{\"value\":\"NaN\"}",
    ));
    let float_arg, float_arg_found = graphql_test_variable_any("{\"value\":true}", "value");
    let coerced_float, float_valid = W2::GraphqlVariableAsFloat(float_arg);
    assert(float_arg_found && float_valid && coerced_float == 1.0);
    let string_float_arg, string_float_found = graphql_test_variable_any("{\"value\":\"2.5\"}", "value");
    let string_float, string_float_valid = W2::GraphqlVariableAsFloat(string_float_arg);
    assert(string_float_found && string_float_valid && string_float == 2.5);
    let array_float_arg, array_float_found = graphql_test_variable_any("{\"value\":[]}", "value");
    let invalid_float, invalid_float_valid = W2::GraphqlVariableAsFloat(array_float_arg);
    assert(array_float_found && !invalid_float_valid && invalid_float == 0.0);
    let null_text, null_text_found = graphql_test_variable_any("{\"value\":null}", "value");
    assert(null_text_found && !W2::GraphqlVariableAsText(null_text, scalar_text));
    assert(graphql_test_variables_json_valid(
        "query IdentifierWithDirective($userId: ID!, $show: Boolean!) { greet(userId: $userId) @include(if: $show) { count } }",
        schema, "{\"userId\":18446744073709551615,\"show\":true}",
    ));
    assert(!graphql_test_variables_json_valid(
        "query Identifier($userId: ID!) { greet(userId: $userId) { count } }", schema,
        "{\"userId\":18446744073709551616}",
    ));
    assert(graphql_test_variables_json_valid(
        "query Identifier($userId: ID!) { greet(userId: $userId) { count } }", schema,
        "{\"userId\":1.5}",
    ));
    for invalid_variables in [
        "{}",
        "null",
        "{\"limit\":null,\"names\":[]}",
        "{\"limit\":5,\"names\":[\"Ada\",3]}",
        "{\"limit\":2147483648,\"names\":[]}",
        "[]",
    ] {
        assert(!graphql_test_variables_valid(variables_query, schema, invalid_variables));
    }
    assert(!graphql_test_variables_valid(
        "query BadDefault($limit: Int = \"five\") { greet(limit: $limit) { count } }", schema, "{}",
    ));
    assert(!graphql_test_variables_valid(
        "query BadDefaultList($names: [String!] = [\"Ada\", 5]) { greet(names: $names) { count } }", schema, "{}",
    ));
    assert(!graphql_test_variables_valid(
        "query Include($show: Boolean!) { greet @include(if: $show) { count } }", schema, "{\"show\":null}",
    ));
    assert(graphql_test_variables_valid(
        "query Include($show: Boolean!) { greet @include(if: $show) { count } }", schema, "{\"show\":\"yes\"}",
    ));
    assert(!graphql_test_variables_valid(
        "query IncludeDefault($show: Boolean = false) { greet @include(if: $show) { count } }", schema, "{\"show\":null}",
    ));

    let root_fields_source = "query Select($show: Boolean!, $omit: Boolean!) { first: greet @include(if: $show) { count } second: greet @skip(if: $omit) { count } ...Extras } fragment Extras on Query { third: greet @skip(if: false) { count } fourth: greet @include(if: $show) { count } }";
    var visited_root_fields = A::NewStringList();
    assert(graphql_test_visit_root_fields(root_fields_source, "{\"show\":true,\"omit\":true}", visited_root_fields));
    assert(A::StringListLen(visited_root_fields) == 3);
    assert(A::StringListAt(visited_root_fields, 0) == "first" && A::StringListAt(visited_root_fields, 1) == "third" && A::StringListAt(visited_root_fields, 2) == "fourth");

    assert(graphql_test_visit_boolean_directives("{\"condition\":false}", "skipped"));
    assert(graphql_test_visit_boolean_directives("{\"condition\":true}", "included"));
    assert(graphql_test_visit_boolean_directives("{\"condition\":\"\"}", "skipped"));
    assert(graphql_test_visit_boolean_directives("{\"condition\":\"false\"}", "skipped"));
    assert(graphql_test_visit_boolean_directives("{\"condition\":\"no\"}", "included"));
    assert(graphql_test_visit_boolean_directives("{\"condition\":\"False\"}", "included"));
    assert(graphql_test_visit_boolean_directives("{\"condition\":0}", "skipped"));
    assert(graphql_test_visit_boolean_directives("{\"condition\":2}", "included"));
    assert(graphql_test_visit_boolean_directives("{\"condition\":{}}", "skipped"));
    assert(graphql_test_visit_boolean_directives("{\"condition\":[]}", "skipped"));

    assert(graphql_test_variables_valid(
        "query Coerce($value: String!) { greet(name: $value) { count } }", schema, "{\"value\":true}",
    ));
    assert(graphql_test_variables_valid(
        "query Coerce($value: String!) { greet(name: $value) { count } }", schema, "{\"value\":7}",
    ));
    assert(graphql_test_variables_valid(
        "query Coerce($value: String!) { greet(name: $value) { count } }", schema, "{\"value\":[\"a\",2]}",
    ));
    assert(graphql_test_variables_valid(
        "query Coerce($value: String!) { greet(name: $value) { count } }", schema, "{\"value\":{\"key\":\"value\"}}",
    ));
    assert(graphql_test_variables_valid(
        "query Coerce($value: Int!) { greet(limit: $value) { count } }", schema, "{\"value\":true}",
    ));
    assert(graphql_test_variables_valid(
        "query Coerce($value: Int!) { greet(limit: $value) { count } }", schema, "{\"value\":2.5}",
    ));
    assert(graphql_test_variables_valid(
        "query Coerce($value: Int!) { greet(limit: $value) { count } }", schema, "{\"value\":\"2.5\"}",
    ));
    assert(graphql_test_variables_valid(
        "query Coerce($value: Float!) { greet(score: $value) { count } }", schema, "{\"value\":true}",
    ));
    assert(graphql_test_variables_valid(
        "query Coerce($value: Float!) { greet(score: $value) { count } }", schema, "{\"value\":\"2.5\"}",
    ));
    assert(graphql_test_variables_valid(
        "query Coerce($value: ID!) { greet(userId: $value) { count } }", schema, "{\"value\":true}",
    ));
    assert(graphql_test_variables_valid(
        "query Coerce($value: ID!) { greet(userId: $value) { count } }", schema, "{\"value\":2.5}",
    ));
    assert(graphql_test_variables_valid(
        "query Coerce($value: ID!) { greet(userId: $value) { count } }", schema, "{\"value\":{\"key\":\"value\"}}",
    ));

    let default_directive_source = "query Default($show: Boolean = false) { first: greet @include(if: $show) { count } second: greet @skip(if: $show) { count } }";
    var default_directive_fields = A::NewStringList();
    assert(graphql_test_visit_root_fields(default_directive_source, "{}", default_directive_fields));
    assert(A::StringListLen(default_directive_fields) == 1 && A::StringListAt(default_directive_fields, 0) == "second");

    let repeated_include_last_true = "{ greet(name: \"Ada\") @include(if: false) @include(if: true) }";
    var repeated_include_true_fields = A::NewStringList();
    assert(graphql_test_visit_root_fields(repeated_include_last_true, "{}", repeated_include_true_fields));
    assert(A::StringListLen(repeated_include_true_fields) == 1 && A::StringListAt(repeated_include_true_fields, 0) == "greet");
    let repeated_include_last_false = "{ greet(name: \"Ada\") @include(if: true) @include(if: false) }";
    var repeated_include_false_fields = A::NewStringList();
    assert(graphql_test_visit_root_fields(repeated_include_last_false, "{}", repeated_include_false_fields));
    assert(A::StringListLen(repeated_include_false_fields) == 0);
    let repeated_skip_last_false = "{ greet(name: \"Ada\") @skip(if: true) @skip(if: false) }";
    var repeated_skip_false_fields = A::NewStringList();
    assert(graphql_test_visit_root_fields(repeated_skip_last_false, "{}", repeated_skip_false_fields));
    assert(A::StringListLen(repeated_skip_false_fields) == 1 && A::StringListAt(repeated_skip_false_fields, 0) == "greet");
    let repeated_skip_last_true = "{ greet(name: \"Ada\") @skip(if: false) @skip(if: true) }";
    var repeated_skip_true_fields = A::NewStringList();
    assert(graphql_test_visit_root_fields(repeated_skip_last_true, "{}", repeated_skip_true_fields));
    assert(A::StringListLen(repeated_skip_true_fields) == 0);
    let repeated_fragment_directive = "query DirectiveCase { ...DirectiveCaseFragment } fragment DirectiveCaseFragment on Query { greet(name: \"Ada\") @skip(if: true) @skip(if: false) }";
    var repeated_fragment_fields = A::NewStringList();
    assert(graphql_test_visit_root_fields(repeated_fragment_directive, "{}", repeated_fragment_fields));
    assert(A::StringListLen(repeated_fragment_fields) == 1 && A::StringListAt(repeated_fragment_fields, 0) == "greet");

    var stopped_visits = 0;
    let stopped_source = "query Stop { first: greet { count } second: greet { count } }";
    let stopped_nodes, stopped_parsed = W2::GraphqlParseDocument(stopped_source);
    assert(stopped_parsed);
    let stopped_operation, stopped_selected = W2::GraphqlSelectOperation(stopped_source, stopped_nodes, "", false);
    assert(stopped_selected);
    let stopped = W2::GraphqlVisitOperationRootFields(stopped_source, stopped_nodes, stopped_operation, null) { key, field =>
        stopped_visits++;
        false
    };
    assert(!stopped && stopped_visits == 1);

    let execute_source = "query Execute { first: greet { count } second: greet { count } }";
    let execute_nodes, execute_parsed = W2::GraphqlParseDocument(execute_source);
    assert(execute_parsed);
    let execute_operation, execute_selected = W2::GraphqlSelectOperation(execute_source, execute_nodes, "", false);
    assert(execute_selected);
    var resolver_calls = 0;
    let execute_response = W2::GraphqlExecuteRootFields(execute_source, execute_nodes, execute_operation, null) { source, nodes, response_key, field, variables =>
        resolver_calls++;
        if response_key == "first" {
            W2::GraphqlRootFieldResult { Json: "{\"count\":1}", ErrorMessage: "", HasError: false }
        } else {
            W2::GraphqlRootFieldResult { Json: "null", ErrorMessage: "", HasError: false }
        }
    };
    assert(resolver_calls == 2);
    assert(execute_response == "{\"data\":{\"first\":{\"count\":1},\"second\":null}}");

    let error_response = W2::GraphqlExecuteRootFields(stopped_source, stopped_nodes, stopped_operation, null) { source, nodes, response_key, field, variables =>
        W2::GraphqlRootFieldResult { Json: "", ErrorMessage: "denied \"user\"", HasError: true }
    };
    assert(error_response == "{\"data\":{\"first\":null,\"second\":null},\"errors\":[{\"message\":\"denied \\\"user\\\"\",\"path\":[\"first\"]},{\"message\":\"denied \\\"user\\\"\",\"path\":[\"second\"]}]}");

    let invalid_json_response = W2::GraphqlExecuteRootFields(stopped_source, stopped_nodes, stopped_operation, null) { source, nodes, response_key, field, variables =>
        W2::GraphqlRootFieldResult { Json: "{broken", ErrorMessage: "", HasError: false }
    };
    assert(invalid_json_response == "{\"data\":{\"first\":null,\"second\":null},\"errors\":[{\"message\":\"resolver returned invalid JSON\",\"path\":[\"first\"]},{\"message\":\"resolver returned invalid JSON\",\"path\":[\"second\"]}]}");

    let duplicate_source = "query Duplicate { same: greet { count } same: greet { count } }";
    let duplicate_nodes, duplicate_parsed = W2::GraphqlParseDocument(duplicate_source);
    assert(duplicate_parsed);
    let duplicate_operation, duplicate_selected = W2::GraphqlSelectOperation(duplicate_source, duplicate_nodes, "", false);
    assert(duplicate_selected);
    assert(W2::GraphqlValidateOperationFields(duplicate_source, duplicate_nodes, duplicate_operation, schema));
    var duplicate_resolver_calls = 0;
    let duplicate_response = W2::GraphqlExecuteRootFields(duplicate_source, duplicate_nodes, duplicate_operation, null) { source, nodes, response_key, field, variables =>
        duplicate_resolver_calls++;
        W2::GraphqlRootFieldResult { Json: "{\"count\":1}", ErrorMessage: "", HasError: false }
    };
    assert(duplicate_resolver_calls == 1);
    assert(duplicate_response == "{\"data\":{\"same\":{\"count\":1}}}");

    let nested_source = "query Nested($show: Boolean = false) { user { id: key @include(if: $show) ...UserBits ... on Other { ignored } } } fragment UserBits on User { displayName: name @skip(if: false) ... on User { active } }";
    let nested_nodes, nested_parsed = W2::GraphqlParseDocument(nested_source);
    assert(nested_parsed);
    let nested_operation, nested_selected = W2::GraphqlSelectOperation(nested_source, nested_nodes, "", false);
    assert(nested_selected);
    var nested_root_field = -1;
    for node_index in nested_nodes.len {
        let node = nested_nodes[node_index];
        if node.Kind == W2::GraphqlNodeKind.Field && node.NameStart >= 0 && nested_source[node.NameStart..node.NameEnd] == "user" {
            nested_root_field = node_index;
            break;
        }
    }
    assert(nested_root_field >= 0);
    var nested_selection = -1;
    for node_index in nested_nodes.len {
        if nested_nodes[node_index].Kind == W2::GraphqlNodeKind.SelectionSet && nested_nodes[node_index].Parent == nested_root_field {
            nested_selection = node_index;
            break;
        }
    }
    assert(nested_selection >= 0);
    var nested_variable_nodes: json::Node[>..] = [];
    var nested_decoded:        u8[>..]         = [];
    let nested_variables, nested_parse_error = json::parse("{\"show\":true}", nested_variable_nodes, nested_decoded);
    assert(nested_parse_error.len == 0);
    var nested_fields = A::NewStringList();
    let nested_visited = W2::GraphqlVisitObjectSelectionFields(nested_source, nested_nodes, nested_operation, nested_selection, "User", nested_variables) { response_key, field_index =>
        A::StringListPush(nested_fields, response_key);
        true
    };
    assert(nested_visited);
    assert(A::StringListLen(nested_fields) == 3);
    assert(A::StringListAt(nested_fields, 0) == "id" && A::StringListAt(nested_fields, 1) == "displayName" && A::StringListAt(nested_fields, 2) == "active");

    var nested_default_fields = A::NewStringList();
    let nested_default_visited = W2::GraphqlVisitObjectSelectionFields(nested_source, nested_nodes, nested_operation, nested_selection, "User", null) { response_key, field_index =>
        A::StringListPush(nested_default_fields, response_key);
        true
    };
    assert(nested_default_visited);
    assert(A::StringListLen(nested_default_fields) == 2);
    assert(A::StringListAt(nested_default_fields, 0) == "displayName" && A::StringListAt(nested_default_fields, 1) == "active");

    let object_source = "query Object { user { name: displayName friend { city problem } denied invalid badErrors } }";
    let object_nodes, object_parsed = W2::GraphqlParseDocument(object_source);
    assert(object_parsed);
    let object_operation, object_selected = W2::GraphqlSelectOperation(object_source, object_nodes, "", false);
    assert(object_selected);
    var object_field = -1;
    for node_index in object_nodes.len {
        if object_nodes[node_index].Kind == W2::GraphqlNodeKind.Field &&
            object_source[object_nodes[node_index].NameStart..object_nodes[node_index].NameEnd] == "user" {
            object_field = node_index;
            break;
        }
    }
    assert(object_field >= 0);
    var object_selection = -1;
    for node_index in object_nodes.len {
        if object_nodes[node_index].Kind == W2::GraphqlNodeKind.SelectionSet && object_nodes[node_index].Parent == object_field {
            object_selection = node_index;
            break;
        }
    }
    assert(object_selection >= 0);
    var object_resolver_calls = 0;
    var object_json:   u8[>..] = [];
    var object_errors: u8[>..] = [];
    let object_executed = W2::GraphqlExecuteObjectFields(object_source, object_nodes, object_operation, object_selection, "User", null, "[\"user\"]", object_json, object_errors) { source, nodes, response_key, field_index, variables, path, field_json, field_errors =>
        object_resolver_calls++;
        if response_key == "name" {
            assert(path == "[\"user\",\"name\"]");
            field_json.append("\"Ada\"");
            field_errors.append("[]");
            W2::GraphqlResolverStatus { ErrorMessage: "", HasError: false }
        } else if response_key == "friend" {
            assert(path == "[\"user\",\"friend\"]");
            var friend_selection = -1;
            for node_index in nodes.len {
                if nodes[node_index].Kind == W2::GraphqlNodeKind.SelectionSet && nodes[node_index].Parent == field_index {
                    friend_selection = node_index;
                    break;
                }
            }
            assert(friend_selection >= 0);
            let friend_executed = W2::GraphqlExecuteObjectFields(source, nodes, object_operation, friend_selection, "Friend", variables, path, field_json, field_errors) { child_source, child_nodes, child_key, child_field, child_variables, child_path, child_json, child_errors =>
                if child_key == "city" {
                    child_json.append("\"Oslo\"");
                    child_errors.append("[]");
                    W2::GraphqlResolverStatus { ErrorMessage: "", HasError: false }
                } else {
                    assert(child_key == "problem" && child_path == "[\"user\",\"friend\",\"problem\"]");
                    W2::GraphqlResolverStatus { ErrorMessage: "offline", HasError: true }
                }
            };
            assert(!friend_executed.HasError);
            W2::GraphqlResolverStatus { ErrorMessage: "", HasError: false }
        } else if response_key == "denied" {
            assert(path == "[\"user\",\"denied\"]");
            W2::GraphqlResolverStatus { ErrorMessage: "forbidden", HasError: true }
        } else if response_key == "invalid" {
            assert(response_key == "invalid" && path == "[\"user\",\"invalid\"]");
            field_json.append("{broken");
            field_errors.append("[]");
            W2::GraphqlResolverStatus { ErrorMessage: "", HasError: false }
        } else {
            assert(response_key == "badErrors" && path == "[\"user\",\"badErrors\"]");
            field_json.append("42");
            field_errors.append("not-json");
            W2::GraphqlResolverStatus { ErrorMessage: "", HasError: false }
        }
    };
    assert(!object_executed.HasError);
    assert(object_resolver_calls == 5);
    assert(object_json == "{\"name\":\"Ada\",\"friend\":{\"city\":\"Oslo\",\"problem\":null},\"denied\":null,\"invalid\":null,\"badErrors\":null}");
    assert(object_errors == "[{\"message\":\"offline\",\"path\":[\"user\",\"friend\",\"problem\"]},{\"message\":\"forbidden\",\"path\":[\"user\",\"denied\"]},{\"message\":\"resolver returned invalid JSON\",\"path\":[\"user\",\"invalid\"]},{\"message\":\"resolver returned invalid nested errors\",\"path\":[\"user\",\"badErrors\"]}]");

    let nested_root_source = "query NestedRoot { user { friend { problem } } rootFail }";
    let nested_root_nodes, nested_root_parsed = W2::GraphqlParseDocument(nested_root_source);
    assert(nested_root_parsed);
    let nested_root_operation, nested_root_selected = W2::GraphqlSelectOperation(nested_root_source, nested_root_nodes, "", false);
    assert(nested_root_selected);
    var nested_root_response: u8[>..] = [];
    let nested_root_status = W2::GraphqlExecuteRootFieldsWithNestedErrors(nested_root_source, nested_root_nodes, nested_root_operation, null, nested_root_response) { source, nodes, response_key, field_index, variables, path, field_json, field_errors =>
        if response_key == "rootFail" {
            W2::GraphqlResolverStatus { ErrorMessage: "root failed", HasError: true }
        } else {
            assert(response_key == "user" && path == "[\"user\"]");
            var user_selection = -1;
            for node_index in nodes.len {
                if nodes[node_index].Kind == W2::GraphqlNodeKind.SelectionSet && nodes[node_index].Parent == field_index {
                    user_selection = node_index;
                    break;
                }
            }
            assert(user_selection >= 0);
            let user_status = W2::GraphqlExecuteObjectFields(source, nodes, nested_root_operation, user_selection, "User", variables, path, field_json, field_errors) { user_source, user_nodes, user_key, user_field, user_variables, user_path, user_json, user_errors =>
                assert(user_key == "friend");
                var friend_selection = -1;
                for node_index in user_nodes.len {
                    if user_nodes[node_index].Kind == W2::GraphqlNodeKind.SelectionSet && user_nodes[node_index].Parent == user_field {
                        friend_selection = node_index;
                        break;
                    }
                }
                assert(friend_selection >= 0);
                let friend_status = W2::GraphqlExecuteObjectFields(user_source, user_nodes, nested_root_operation, friend_selection, "Friend", user_variables, user_path, user_json, user_errors) { friend_source, friend_nodes, friend_key, friend_field, friend_variables, friend_path, friend_json, friend_errors =>
                    assert(friend_key == "problem" && friend_path == "[\"user\",\"friend\",\"problem\"]");
                    W2::GraphqlResolverStatus { ErrorMessage: "offline", HasError: true }
                };
                assert(!friend_status.HasError);
                W2::GraphqlResolverStatus { ErrorMessage: "", HasError: false }
            };
            assert(!user_status.HasError);
            W2::GraphqlResolverStatus { ErrorMessage: "", HasError: false }
        }
    };
    assert(!nested_root_status.HasError);
    assert(nested_root_response == "{\"data\":{\"user\":{\"friend\":{\"problem\":null}},\"rootFail\":null},\"errors\":[{\"message\":\"offline\",\"path\":[\"user\",\"friend\",\"problem\"]},{\"message\":\"root failed\",\"path\":[\"rootFail\"]}]}");

    var nested_duplicate_calls = 0;
    var nested_duplicate_response: u8[>..] = [];
    let nested_duplicate_status = W2::GraphqlExecuteRootFieldsWithNestedErrors(duplicate_source, duplicate_nodes, duplicate_operation, null, nested_duplicate_response) { source, nodes, response_key, field_index, variables, path, field_json, field_errors =>
        nested_duplicate_calls++;
        field_json.append("{\"count\":1}");
        field_errors.append("[]");
        W2::GraphqlResolverStatus { ErrorMessage: "", HasError: false }
    };
    assert(!nested_duplicate_status.HasError && nested_duplicate_calls == 1);
    assert(nested_duplicate_response == "{\"data\":{\"same\":{\"count\":1}}}");

    let conflicting_duplicate_source = "query ConflictingDuplicate { same: greet { count } same: greet { user { name } } }";
    let conflicting_duplicate_nodes, conflicting_duplicate_parsed = W2::GraphqlParseDocument(conflicting_duplicate_source);
    assert(conflicting_duplicate_parsed);
    let conflicting_duplicate_operation, conflicting_duplicate_selected = W2::GraphqlSelectOperation(conflicting_duplicate_source, conflicting_duplicate_nodes, "", false);
    assert(conflicting_duplicate_selected);
    assert(W2::GraphqlValidateOperationFields(conflicting_duplicate_source, conflicting_duplicate_nodes, conflicting_duplicate_operation, schema));
    var conflicting_duplicate_calls = 0;
    var conflicting_duplicate_response: u8[>..] = [];
    let conflicting_duplicate_status = W2::GraphqlExecuteRootFieldsWithNestedErrors(conflicting_duplicate_source, conflicting_duplicate_nodes, conflicting_duplicate_operation, null, conflicting_duplicate_response) { source, nodes, response_key, field_index, variables, path, field_json, field_errors =>
        conflicting_duplicate_calls++;
        W2::GraphqlResolverStatus { ErrorMessage: "", HasError: false }
    };
    assert(conflicting_duplicate_status.HasError && conflicting_duplicate_calls == 0);
    assert(conflicting_duplicate_status.ErrorMessage == "conflicting root response key is unsupported");
    assert(conflicting_duplicate_response == "{\"errors\":[{\"message\":\"conflicting root response key is unsupported\"}]}");

    let merged_source = "query Merged($show: Boolean = true) { ... on Query { same: greet(name: \"Ada\", limit: 5) { ...GreetMergedFields } } ... on Query { same: greet(limit: 5, name: \"Ada\") { ... on greetOut { user { ... on rqAuth_User { userId } } } } } } fragment GreetMergedFields on greetOut { count user { ... on rqAuth_User { sameName: name @include(if: $show) } } }";
    let merged_nodes, merged_parsed = W2::GraphqlParseDocument(merged_source);
    assert(merged_parsed);
    let merged_operation, merged_selected = W2::GraphqlSelectOperation(merged_source, merged_nodes, "", false);
    assert(merged_selected);
    assert(graphql_test_variables_valid(merged_source, schema, "{\"show\":true}"));
    var merged_variable_nodes:   json::Node[>..] = [];
    var merged_variable_decoded: u8[>..]         = [];
    let merged_variables, merged_variable_error = json::parse("{\"show\":true}", merged_variable_nodes, merged_variable_decoded);
    assert(merged_variable_error.len == 0);
    var merged_root_calls = 0;
    var merged_response: u8[>..] = [];
    let merged_status = W2::GraphqlExecuteRootFieldsWithMergedSelections(merged_source, merged_nodes, merged_operation, merged_variables, merged_response) { source, nodes, response_key, fields, variables, path, field_json, field_errors =>
        merged_root_calls++;
        assert(response_key == "same" && fields.len == 2);
        let object_status = W2::GraphqlExecuteObjectFieldsWithMergedSelections(source, nodes, merged_operation, fields, "greetOut", variables, path, field_json, field_errors) { child_source, child_nodes, child_key, child_fields, child_variables, child_path, child_json, child_errors =>
            if child_key == "count" {
                assert(child_fields.len == 1);
                child_json.append("7");
                W2::GraphqlResolverStatus { ErrorMessage: "", HasError: false }
            } else if child_key == "user" {
                assert(child_fields.len == 2);
                W2::GraphqlExecuteObjectFieldsWithMergedSelections(child_source, child_nodes, merged_operation, child_fields, "rqAuth_User", child_variables, child_path, child_json, child_errors) { user_source, user_nodes, user_key, user_fields, user_variables, user_path, user_json, user_errors =>
                    assert(user_fields.len == 1);
                    if user_key == "sameName" {
                        user_json.append("\"Ada\"");
                        W2::GraphqlResolverStatus { ErrorMessage: "", HasError: false }
                    } else if user_key == "userId" {
                        user_json.append("42");
                        W2::GraphqlResolverStatus { ErrorMessage: "", HasError: false }
                    } else { W2::GraphqlResolverStatus { ErrorMessage: "unexpected merged User field", HasError: true } }
                }
            } else { W2::GraphqlResolverStatus { ErrorMessage: "unexpected merged greetOut field", HasError: true } }
        };
        object_status
    };
    assert(!merged_status.HasError && merged_root_calls == 1);
    assert(merged_response == "{\"data\":{\"same\":{\"count\":7,\"user\":{\"sameName\":\"Ada\",\"userId\":42}}}}");

    let incompatible_merged_source = "query IncompatibleMerged { same: greet(name: \"Ada\") { count } same: greet(name: \"Grace\") { count } }";
    let incompatible_merged_nodes, incompatible_merged_parsed = W2::GraphqlParseDocument(incompatible_merged_source);
    assert(incompatible_merged_parsed);
    let incompatible_merged_operation, incompatible_merged_selected = W2::GraphqlSelectOperation(incompatible_merged_source, incompatible_merged_nodes, "", false);
    assert(incompatible_merged_selected);
    assert(!W2::GraphqlValidateOperationFields(incompatible_merged_source, incompatible_merged_nodes, incompatible_merged_operation, schema));
    var incompatible_merged_calls = 0;
    var incompatible_merged_response: u8[>..] = [];
    let incompatible_merged_status = W2::GraphqlExecuteRootFieldsWithMergedSelections(incompatible_merged_source, incompatible_merged_nodes, incompatible_merged_operation, null, incompatible_merged_response) { source, nodes, response_key, fields, variables, path, field_json, field_errors =>
        incompatible_merged_calls++;
        field_json.append("null");
        W2::GraphqlResolverStatus { ErrorMessage: "", HasError: false }
    };
    assert(incompatible_merged_status.HasError && incompatible_merged_calls == 0);
    assert(incompatible_merged_status.ErrorMessage == "conflicting root response key is unsupported");
    assert(incompatible_merged_response == "{\"errors\":[{\"message\":\"conflicting root response key is unsupported\"}]}");

    var incompatible_parent_fields: i64[>..] = [];
    for node_index in incompatible_merged_nodes.len {
        if incompatible_merged_nodes[node_index].Kind == W2::GraphqlNodeKind.Field &&
            incompatible_merged_source[incompatible_merged_nodes[node_index].NameStart..incompatible_merged_nodes[node_index].NameEnd] == "greet" {
            incompatible_parent_fields.push(node_index);
        }
    }
    assert(incompatible_parent_fields.len == 2);
    var incompatible_parent_calls = 0;
    var incompatible_parent_json:   u8[>..] = [];
    var incompatible_parent_errors: u8[>..] = [];
    let incompatible_parent_status = W2::GraphqlExecuteObjectFieldsWithMergedSelections(
        incompatible_merged_source, incompatible_merged_nodes, incompatible_merged_operation,
        incompatible_parent_fields, "greetOut", null, "[\"same\"]", incompatible_parent_json, incompatible_parent_errors,
    ) { source, nodes, response_key, fields, variables, path, field_json, field_errors =>
        incompatible_parent_calls++;
        field_json.append("null");
        W2::GraphqlResolverStatus { ErrorMessage: "", HasError: false }
    };
    assert(incompatible_parent_status.HasError && incompatible_parent_calls == 0);

    let incompatible_nested_source = "query IncompatibleNested { greet { user { same: name } user { same: userId } } }";
    let incompatible_nested_nodes, incompatible_nested_parsed = W2::GraphqlParseDocument(incompatible_nested_source);
    assert(incompatible_nested_parsed);
    let incompatible_nested_operation, incompatible_nested_selected = W2::GraphqlSelectOperation(incompatible_nested_source, incompatible_nested_nodes, "", false);
    assert(incompatible_nested_selected);
    assert(!W2::GraphqlValidateOperationFields(incompatible_nested_source, incompatible_nested_nodes, incompatible_nested_operation, schema));

    let duplicate_object_source = "query DuplicateObject { user { same: name same: userId } }";
    let duplicate_object_nodes, duplicate_object_parsed = W2::GraphqlParseDocument(duplicate_object_source);
    assert(duplicate_object_parsed);
    let duplicate_object_operation, duplicate_object_selected = W2::GraphqlSelectOperation(duplicate_object_source, duplicate_object_nodes, "", false);
    assert(duplicate_object_selected);
    assert(!W2::GraphqlValidateOperationFields(duplicate_object_source, duplicate_object_nodes, duplicate_object_operation, schema));
    var duplicate_object_field = -1;
    for node_index in duplicate_object_nodes.len {
        if duplicate_object_nodes[node_index].Kind == W2::GraphqlNodeKind.Field &&
            duplicate_object_source[duplicate_object_nodes[node_index].NameStart..duplicate_object_nodes[node_index].NameEnd] == "user" {
            duplicate_object_field = node_index;
            break;
        }
    }
    assert(duplicate_object_field >= 0);
    var duplicate_object_selection = -1;
    for node_index in duplicate_object_nodes.len {
        if duplicate_object_nodes[node_index].Kind == W2::GraphqlNodeKind.SelectionSet && duplicate_object_nodes[node_index].Parent == duplicate_object_field {
            duplicate_object_selection = node_index;
            break;
        }
    }
    assert(duplicate_object_selection >= 0);
    var duplicate_object_calls = 0;
    var duplicate_object_json:   u8[>..] = [];
    var duplicate_object_errors: u8[>..] = [];
    let duplicate_object_executed = W2::GraphqlExecuteObjectFields(duplicate_object_source, duplicate_object_nodes, duplicate_object_operation, duplicate_object_selection, "User", null, "[\"user\"]", duplicate_object_json, duplicate_object_errors) { source, nodes, key, field_index, variables, path, field_json, field_errors =>
        duplicate_object_calls++;
        field_json.append("null");
        field_errors.append("[]");
        W2::GraphqlResolverStatus { ErrorMessage: "", HasError: false }
    };
    assert(duplicate_object_executed.HasError && duplicate_object_calls == 0);
    assert(duplicate_object_executed.ErrorMessage == "conflicting object response key is unsupported");
    assert(duplicate_object_json == "null" && duplicate_object_errors == "[]");

    let identical_object_source = "query IdenticalObject { greet { user { same: name same: name } } }";
    let identical_object_nodes, identical_object_parsed = W2::GraphqlParseDocument(identical_object_source);
    assert(identical_object_parsed);
    let identical_object_operation, identical_object_selected = W2::GraphqlSelectOperation(identical_object_source, identical_object_nodes, "", false);
    assert(identical_object_selected);
    var identical_object_field = -1;
    for node_index in identical_object_nodes.len {
        if identical_object_nodes[node_index].Kind == W2::GraphqlNodeKind.Field &&
            identical_object_source[identical_object_nodes[node_index].NameStart..identical_object_nodes[node_index].NameEnd] == "user" {
            identical_object_field = node_index;
            if identical_object_nodes[node_index].Parent >= 0 && identical_object_nodes[identical_object_nodes[node_index].Parent].Kind == W2::GraphqlNodeKind.SelectionSet {
                let parent = identical_object_nodes[identical_object_nodes[node_index].Parent].Parent;
                if parent >= 0 && identical_object_nodes[parent].Kind == W2::GraphqlNodeKind.Field &&
                    identical_object_source[identical_object_nodes[parent].NameStart..identical_object_nodes[parent].NameEnd] == "greet" { break; }
            }
        }
    }
    assert(identical_object_field >= 0);
    assert(W2::GraphqlValidateOperationFields(identical_object_source, identical_object_nodes, identical_object_operation, schema));
    var identical_object_selection = -1;
    for node_index in identical_object_nodes.len {
        if identical_object_nodes[node_index].Kind == W2::GraphqlNodeKind.SelectionSet && identical_object_nodes[node_index].Parent == identical_object_field {
            identical_object_selection = node_index;
            break;
        }
    }
    assert(identical_object_selection >= 0);
    var identical_object_calls = 0;
    var identical_object_json:   u8[>..] = [];
    var identical_object_errors: u8[>..] = [];
    let identical_object_status = W2::GraphqlExecuteObjectFields(identical_object_source, identical_object_nodes, identical_object_operation, identical_object_selection, "User", null, "[\"user\"]", identical_object_json, identical_object_errors) { source, nodes, key, field_index, variables, path, field_json, field_errors =>
        identical_object_calls++;
        assert(key == "same");
        field_json.append("\"Ada\"");
        field_errors.append("[]");
        W2::GraphqlResolverStatus { ErrorMessage: "", HasError: false }
    };
    assert(!identical_object_status.HasError && identical_object_calls == 1);
    assert(identical_object_json == "{\"same\":\"Ada\"}" && identical_object_errors == "[]");

    var invalid_path_calls = 0;
    var invalid_path_json:   u8[>..] = [];
    var invalid_path_errors: u8[>..] = [];
    let invalid_path_executed = W2::GraphqlExecuteObjectFields(object_source, object_nodes, object_operation, object_selection, "User", null, "{}", invalid_path_json, invalid_path_errors) { source, nodes, key, field_index, variables, path, field_json, field_errors =>
        invalid_path_calls++;
        W2::GraphqlResolverStatus { ErrorMessage: "", HasError: false }
    };
    assert(invalid_path_executed.HasError && invalid_path_calls == 0);
    assert(invalid_path_executed.ErrorMessage == "invalid GraphQL response path");
    assert(invalid_path_json == "null" && invalid_path_errors == "[]");

    let list_source = "query ListItems { users { id name } }";
    let list_nodes, list_parsed = W2::GraphqlParseDocument(list_source);
    assert(list_parsed);
    let list_operation, list_selected = W2::GraphqlSelectOperation(list_source, list_nodes, "", false);
    assert(list_selected);
    var list_response: u8[>..] = [];
    let list_status = W2::GraphqlExecuteRootFieldsWithNestedErrors(list_source, list_nodes, list_operation, null, list_response) { source, nodes, response_key, field_index, variables, path, field_json, field_errors =>
        assert(response_key == "users" && path == "[\"users\"]");
        var list_selection = -1;
        for node_index in nodes.len {
            if nodes[node_index].Kind == W2::GraphqlNodeKind.SelectionSet && nodes[node_index].Parent == field_index {
                list_selection = node_index;
                break;
            }
        }
        assert(list_selection >= 0);
        let list_result = W2::GraphqlExecuteListItems(2, path, field_json, field_errors) { item_index, item_path, item_json, item_errors =>
            let expected_item_path = if item_index == 0 { "[\"users\",0]" } else { "[\"users\",1]" };
            assert(item_path == expected_item_path);
            let item_result = W2::GraphqlExecuteObjectFields(source, nodes, list_operation, list_selection, "User", variables, item_path, item_json, item_errors) { item_source, item_nodes, item_key, item_field, item_variables, item_field_path, item_field_json, item_field_errors =>
                if item_key == "id" {
                    item_field_json.append(X::ToJson(item_index + 1));
                    item_field_errors.append("[]");
                    W2::GraphqlResolverStatus { ErrorMessage: "", HasError: false }
                } else if item_index == 0 {
                    item_field_json.append("\"Ada\"");
                    item_field_errors.append("[]");
                    W2::GraphqlResolverStatus { ErrorMessage: "", HasError: false }
                } else {
                    assert(item_key == "name" && item_field_path == "[\"users\",1,\"name\"]");
                    W2::GraphqlResolverStatus { ErrorMessage: "name unavailable", HasError: true }
                }
            };
            assert(!item_result.HasError);
            W2::GraphqlResolverStatus { ErrorMessage: "", HasError: false }
        };
        assert(!list_result.HasError);
        W2::GraphqlResolverStatus { ErrorMessage: "", HasError: false }
    };
    assert(!list_status.HasError);
    assert(list_response == "{\"data\":{\"users\":[{\"id\":1,\"name\":\"Ada\"},{\"id\":2,\"name\":null}]},\"errors\":[{\"message\":\"name unavailable\",\"path\":[\"users\",1,\"name\"]}]}");

    var empty_list_json:   u8[>..] = [];
    var empty_list_errors: u8[>..] = [];
    var empty_list_calls = 0;
    let empty_list_status = W2::GraphqlExecuteListItems(0, "[\"users\"]", empty_list_json, empty_list_errors) { item_index, item_path, item_json, item_errors =>
        empty_list_calls++;
        W2::GraphqlResolverStatus { ErrorMessage: "unexpected list callback", HasError: true }
    };
    assert(!empty_list_status.HasError && empty_list_calls == 0);
    assert(empty_list_json == "[]" && empty_list_errors == "[]");

    var invalid_list_json:   u8[>..] = [];
    var invalid_list_errors: u8[>..] = [];
    var invalid_list_calls = 0;
    let invalid_list_status = W2::GraphqlExecuteListItems(-1, "[]", invalid_list_json, invalid_list_errors) { item_index, item_path, item_json, item_errors =>
        invalid_list_calls++;
        W2::GraphqlResolverStatus { ErrorMessage: "unexpected list callback", HasError: true }
    };
    assert(invalid_list_status.HasError && invalid_list_calls == 0);
    assert(invalid_list_status.ErrorMessage == "invalid GraphQL list item count");
    assert(invalid_list_json == "null" && invalid_list_errors == "[]");

    var invalid_list_path_json:   u8[>..] = [];
    var invalid_list_path_errors: u8[>..] = [];
    var invalid_list_path_calls = 0;
    let invalid_list_path_status = W2::GraphqlExecuteListItems(1, "{}", invalid_list_path_json, invalid_list_path_errors) { item_index, item_path, item_json, item_errors =>
        invalid_list_path_calls++;
        W2::GraphqlResolverStatus { ErrorMessage: "unexpected list callback", HasError: true }
    };
    assert(invalid_list_path_status.HasError && invalid_list_path_calls == 0);
    assert(invalid_list_path_status.ErrorMessage == "invalid GraphQL response path");
    assert(invalid_list_path_json == "null" && invalid_list_path_errors == "[]");

    let graphql_http_body =
        "{\"query\":\"query Greeting($userId: ID!) { user(id: $userId) { id } }\",\"operationName\":\"Greeting\",\"variables\":{\"userId\":18446744073709551615},\"extensions\":{\"trace\":true}}";
    var graphql_http_request = http::Request {
        method: "POST", target: "/graphql", minor: 1, keep_alive: true,
        fields: "Host: example.test\r\nContent-Type: application/json; charset=utf-8\r\n", ..
    };
    var graphql_http_decoded = W2::GraphqlHTTPRequest { .. };
    assert(W2::GraphqlHTTPDecodeRequest(graphql_http_request, graphql_http_body, 0, graphql_http_decoded) == 200);
    assert(graphql_http_decoded.Query == "query Greeting($userId: ID!) { user(id: $userId) { id } }");
    assert(graphql_http_decoded.HasOperationName && graphql_http_decoded.OperationName == "Greeting");
    assert(graphql_http_decoded.VariablesJson == "{\"userId\":18446744073709551615}");
    assert(graphql_http_decoded.ExtensionsJson == "{\"trace\":true}");

    var graphql_http_case_request = http::Request {
        method: "POST", target: "/graphql", minor: 1, keep_alive: true,
        fields: "Host: example.test\r\nContent-Type: Application/JSON\r\n", ..
    };
    var graphql_http_case_decoded = W2::GraphqlHTTPRequest { .. };
    assert(W2::GraphqlHTTPDecodeRequest(
        graphql_http_case_request,
        "{\"\\u0071uery\":\"{ hello }\",\"operationName\":null,\"variables\":null,\"extensions\":null}",
        0,
        graphql_http_case_decoded,
    ) == 200);
    assert(graphql_http_case_decoded.Query == "{ hello }");
    assert(!graphql_http_case_decoded.HasOperationName && graphql_http_case_decoded.OperationName.len == 0);
    assert(graphql_http_case_decoded.VariablesJson == "null" && graphql_http_case_decoded.ExtensionsJson == "null");

    assert(W2::GraphqlHTTPDecodeRequest(
        graphql_http_request,
        "{\"query\":\"{ hello }\",\"operationName\":\"\"}",
        -1,
        graphql_http_case_decoded,
    ) == 200);
    assert(!graphql_http_case_decoded.HasOperationName && graphql_http_case_decoded.OperationName.len == 0);

    var graphql_http_get_request = http::Request {
        method: "GET", target: "/graphql", minor: 1, keep_alive: true,
        fields: "Host: example.test\r\nContent-Type: application/json\r\n", ..
    };
    assert(W2::GraphqlHTTPDecodeRequest(graphql_http_get_request, "{}", 0, graphql_http_decoded) == 405);
    var graphql_http_vendor_request = http::Request {
        method: "POST", target: "/graphql", minor: 1, keep_alive: true,
        fields: "Host: example.test\r\nContent-Type: application/problem+json\r\n", ..
    };
    assert(W2::GraphqlHTTPDecodeRequest(graphql_http_vendor_request, "{}", 0, graphql_http_decoded) == 415);
    var graphql_http_missing_type_request = http::Request {
        method: "POST", target: "/graphql", minor: 1, keep_alive: true,
        fields: "Host: example.test\r\n", ..
    };
    assert(W2::GraphqlHTTPDecodeRequest(graphql_http_missing_type_request, "{}", 0, graphql_http_decoded) == 415);

    let invalid_graphql_http_bodies = [
        "",
        "[]",
        "{\"query\":\"   \"}",
        "{\"query\":null}",
        "{\"query\":\"{ hello }\",\"other\":true}",
        "{\"query\":\"{ hello }\",\"variables\":[]}",
        "{\"query\":\"{ hello }\",\"extensions\":false}",
        "{\"query\":\"{ hello }\"} {\"query\":\"{ goodbye }\"}",
    ];
    for invalid_graphql_http_body in invalid_graphql_http_bodies {
        assert(W2::GraphqlHTTPDecodeRequest(graphql_http_request, invalid_graphql_http_body, 0, graphql_http_decoded) == 400);
    }
    assert(W2::GraphqlHTTPDecodeRequest(graphql_http_request, "{\"query\":\"{hello}\"}", 4, graphql_http_decoded) == 413);

    assert(!W2::GraphqlHTTPQueryExceedsMaxNestingDepth("{ field }", 1));
    assert(W2::GraphqlHTTPQueryExceedsMaxNestingDepth("{ field { nested } }", 1));
    assert(!W2::GraphqlHTTPQueryExceedsMaxNestingDepth("{ field(text: \"{[()]}\") # { ignored }\n other }", 2));
    assert(!W2::GraphqlHTTPQueryExceedsMaxNestingDepth("{ field(text: \"\"\" } \\\"\"\" { \"\"\") }", 2));
    assert(!W2::GraphqlHTTPQueryExceedsMaxNestingDepth("{ field(arg: [1]) }", 3));
    assert(W2::GraphqlHTTPQueryExceedsMaxNestingDepth("{ field(arg: [1]) }", 2));
    assert(!W2::GraphqlHTTPQueryExceedsMaxNestingDepth("{ field }", 0));

    var graphql_depth_64: u8[>..] = [];
    var graphql_depth_65: u8[>..] = [];
    for _ in 0..64 { graphql_depth_64.push('{'); }
    for _ in 0..65 { graphql_depth_65.push('{'); }
    for _ in 0..65 { graphql_depth_64.push('}'); }
    for _ in 0..65 { graphql_depth_65.push('}'); }
    assert(!W2::GraphqlHTTPQueryExceedsMaxNestingDepth(graphql_depth_64, 64));
    assert(W2::GraphqlHTTPQueryExceedsMaxNestingDepth(graphql_depth_65, 64));
    assert(W2::GraphqlHTTPQueryExceedsMaxNestingDepth(graphql_depth_65, 0));
    assert(W2::GraphqlHTTPQueryExceedsMaxNestingDepth(graphql_depth_65, -1));

    var graphql_http_authorized_request = W2::GraphqlHTTPRequest { .. };
    var graphql_http_authorize_calls = 0;
    var graphql_http_authorized_query:     u8[>..] = [];
    var graphql_http_authorized_variables: u8[>..] = [];
    let graphql_http_authorized_status = W2::GraphqlHTTPAuthorizeRequest(
        graphql_http_request,
        "{\"query\":\"query Broken {\",\"variables\":{\"id\":18446744073709551615}}",
        0,
        0,
        graphql_http_authorized_request,
    ) { request, decoded =>
        graphql_http_authorize_calls++;
        assert(request.method == "POST");
        graphql_http_authorized_query = str(decoded.Query);
        graphql_http_authorized_variables = str(decoded.VariablesJson);
        true
    };
    assert(graphql_http_authorized_status == 200 && graphql_http_authorize_calls == 1);
    assert(graphql_http_authorized_query == "query Broken {");
    assert(graphql_http_authorized_variables == "{\"id\":18446744073709551615}");

    var graphql_http_denied_request = W2::GraphqlHTTPRequest { .. };
    let graphql_http_denied_status = W2::GraphqlHTTPAuthorizeRequest(
        graphql_http_request, "{\"query\":\"{ hello }\"}", 0, 0, graphql_http_denied_request,
    ) { request, decoded => false };
    assert(graphql_http_denied_status == 403);

    var graphql_http_deep_request = W2::GraphqlHTTPRequest { .. };
    let graphql_http_deep_status = W2::GraphqlHTTPAuthorizeRequest(
        graphql_http_request, "{\"query\":\"{ hello { nested } }\"}", 0, 1, graphql_http_deep_request,
    ) { request, decoded =>
        graphql_http_authorize_calls++;
        true
    };
    assert(graphql_http_deep_status == 400 && graphql_http_authorize_calls == 1);

    var graphql_http_method_request = W2::GraphqlHTTPRequest { .. };
    let graphql_http_method_status = W2::GraphqlHTTPAuthorizeRequest(
        graphql_http_get_request, "{\"query\":\"{ hello }\"}", 0, 0, graphql_http_method_request,
    ) { request, decoded =>
        graphql_http_authorize_calls++;
        true
    };
    assert(graphql_http_method_status == 405 && graphql_http_authorize_calls == 1);

    var graphql_http_operation_request = W2::GraphqlHTTPRequest {
        Query:         "query First { greet { count } } query Second { greet { count } }",
        OperationName: "Second", HasOperationName: true, VariablesJson: "{}", ..
    };
    var graphql_http_operation_nodes: W2::GraphqlNode[>..] = [];
    var graphql_http_operation_index = -1;
    assert(W2::GraphqlHTTPSelectAndValidateOperation(
        graphql_http_operation_request, schema, graphql_http_operation_nodes, graphql_http_operation_index,
    ));
    assert(graphql_http_operation_index >= 0);
    assert(graphql_http_operation_nodes[graphql_http_operation_index].Operation == W2::GraphqlOperationKind.Query);
    assert(graphql_http_operation_request.Query[
        graphql_http_operation_nodes[graphql_http_operation_index].NameStart..
        graphql_http_operation_nodes[graphql_http_operation_index].NameEnd
    ] == "Second");

    var graphql_http_mutation_request = W2::GraphqlHTTPRequest {
        Query: "mutation Change { rename { name } }", VariablesJson: "{}", ..
    };
    var graphql_http_mutation_nodes: W2::GraphqlNode[>..] = [];
    var graphql_http_mutation_index = -1;
    assert(W2::GraphqlHTTPSelectAndValidateOperation(
        graphql_http_mutation_request, schema, graphql_http_mutation_nodes, graphql_http_mutation_index,
    ));
    assert(graphql_http_mutation_nodes[graphql_http_mutation_index].Operation == W2::GraphqlOperationKind.Mutation);

    var graphql_http_id_request = W2::GraphqlHTTPRequest {
        Query:         "query ById { greet { count } }",
        VariablesJson: "{\"userId\":18446744073709551615}", ..
    };
    var graphql_http_id_nodes: W2::GraphqlNode[>..] = [];
    var graphql_http_id_index = -1;
    assert(W2::GraphqlHTTPSelectAndValidateOperation(
        graphql_http_id_request, schema, graphql_http_id_nodes, graphql_http_id_index,
    ));

    var graphql_http_invalid_request = W2::GraphqlHTTPRequest {
        Query: "{ greet(", VariablesJson: "{}", ..
    };
    var graphql_http_invalid_nodes: W2::GraphqlNode[>..] = [];
    var graphql_http_invalid_index = 42;
    assert(!W2::GraphqlHTTPSelectAndValidateOperation(
        graphql_http_invalid_request, schema, graphql_http_invalid_nodes, graphql_http_invalid_index,
    ));
    assert(graphql_http_invalid_index == -1);

    var graphql_http_ambiguous_request = W2::GraphqlHTTPRequest {
        Query: "query First { greet { count } } query Second { greet { count } }", VariablesJson: "{}", ..
    };
    var graphql_http_ambiguous_nodes: W2::GraphqlNode[>..] = [];
    var graphql_http_ambiguous_index = 42;
    assert(!W2::GraphqlHTTPSelectAndValidateOperation(
        graphql_http_ambiguous_request, schema, graphql_http_ambiguous_nodes, graphql_http_ambiguous_index,
    ));
    assert(graphql_http_ambiguous_index == -1);

    var graphql_http_ambiguous_error_nodes: W2::GraphqlNode[>..] = [];
    var graphql_http_ambiguous_error_index = -1;
    var graphql_http_ambiguous_error_message: u8[>..] = [];
    assert(!W2::GraphqlHTTPSelectAndValidateOperationWithError(
        graphql_http_ambiguous_request, schema, graphql_http_ambiguous_error_nodes,
        graphql_http_ambiguous_error_index, graphql_http_ambiguous_error_message,
    ));
    assert(graphql_http_ambiguous_error_index == -1);
    assert(graphql_http_ambiguous_error_message == "Must provide operation name if query contains multiple operations.");

    var graphql_http_syntax_error_nodes: W2::GraphqlNode[>..] = [];
    var graphql_http_syntax_error_index = -1;
    var graphql_http_syntax_error_message: u8[>..] = [];
    assert(!W2::GraphqlHTTPSelectAndValidateOperationWithError(
        graphql_http_invalid_request, schema, graphql_http_syntax_error_nodes,
        graphql_http_syntax_error_index, graphql_http_syntax_error_message,
    ));
    assert(graphql_http_syntax_error_index == -1);
    assert(graphql_http_syntax_error_message == "Syntax Error GraphQL request (1:9) Expected Name, found EOF\n\n1: { greet(\n           ^\n");

    var graphql_http_field_error_request = W2::GraphqlHTTPRequest { Query: "{ unknown }", VariablesJson: "{}", .. };
    var graphql_http_field_error_nodes: W2::GraphqlNode[>..] = [];
    var graphql_http_field_error_index = -1;
    var graphql_http_field_error_message: u8[>..] = [];
    assert(!W2::GraphqlHTTPSelectAndValidateOperationWithError(
        graphql_http_field_error_request, schema, graphql_http_field_error_nodes,
        graphql_http_field_error_index, graphql_http_field_error_message,
    ));
    assert(graphql_http_field_error_index == -1);
    assert(graphql_http_field_error_message == "Cannot query field \"unknown\" on type \"Query\".");

    var graphql_http_input_error_request = W2::GraphqlHTTPRequest {
        Query: "{ greet(name: 5) { count } }", VariablesJson: "{}", ..
    };
    var graphql_http_input_error_nodes: W2::GraphqlNode[>..] = [];
    var graphql_http_input_error_index = -1;
    var graphql_http_input_error_message: u8[>..] = [];
    assert(!W2::GraphqlHTTPSelectAndValidateOperationWithError(
        graphql_http_input_error_request, schema, graphql_http_input_error_nodes,
        graphql_http_input_error_index, graphql_http_input_error_message,
    ));
    assert(graphql_http_input_error_index == -1);
    assert(graphql_http_input_error_message == "Argument \"name\" has invalid value 5.\nExpected type \"String\", found 5.");

    var graphql_http_variable_error_request = W2::GraphqlHTTPRequest {
        Query:         "query Greeting($name: String!) { greet(name: $name) { count } }",
        VariablesJson: "{}", ..
    };
    var graphql_http_variable_error_nodes: W2::GraphqlNode[>..] = [];
    var graphql_http_variable_error_index = -1;
    var graphql_http_variable_error_message: u8[>..] = [];
    assert(!W2::GraphqlHTTPSelectAndValidateOperationWithError(
        graphql_http_variable_error_request, schema, graphql_http_variable_error_nodes,
        graphql_http_variable_error_index, graphql_http_variable_error_message,
    ));
    assert(graphql_http_variable_error_index == -1);
    assert(graphql_http_variable_error_message == "Variable \"$name\" of required type \"String!\" was not provided.");

    var graphql_http_extra_diagnostics_match = true;
    var graphql_http_invalid_variable_request = W2::GraphqlHTTPRequest {
        Query:         "query Profile($limit: Int!) { profile(limit: $limit) { name } }",
        VariablesJson: "{\"limit\":\"no\"}", ..
    };
    var graphql_http_invalid_variable_nodes: W2::GraphqlNode[>..] = [];
    var graphql_http_invalid_variable_index = -1;
    var graphql_http_invalid_variable_message: u8[>..] = [];
    let graphql_http_invalid_variable_valid = W2::GraphqlHTTPSelectAndValidateOperationWithError(
        graphql_http_invalid_variable_request, schema, graphql_http_invalid_variable_nodes,
        graphql_http_invalid_variable_index, graphql_http_invalid_variable_message,
    );
    if graphql_http_invalid_variable_valid || graphql_http_invalid_variable_message !=
        "Variable \"$limit\" got invalid value \"no\".\nExpected type \"Int\", found \"no\"." {
        print("invalid variable value diagnostic:", graphql_http_invalid_variable_message);
        graphql_http_extra_diagnostics_match = false;
    }

    var graphql_http_unknown_argument_request = W2::GraphqlHTTPRequest {
        Query: "{ profile(mystery: \"Ada\") { name } }", VariablesJson: "{}", ..
    };
    var graphql_http_unknown_argument_nodes: W2::GraphqlNode[>..] = [];
    var graphql_http_unknown_argument_index = -1;
    var graphql_http_unknown_argument_message: u8[>..] = [];
    let graphql_http_unknown_argument_valid = W2::GraphqlHTTPSelectAndValidateOperationWithError(
        graphql_http_unknown_argument_request, schema, graphql_http_unknown_argument_nodes,
        graphql_http_unknown_argument_index, graphql_http_unknown_argument_message,
    );
    if graphql_http_unknown_argument_valid || graphql_http_unknown_argument_message !=
        "Unknown argument \"mystery\" on field \"profile\" of type \"Query\"." {
        print("unknown argument diagnostic:", graphql_http_unknown_argument_message);
        graphql_http_extra_diagnostics_match = false;
    }

    var graphql_http_suggested_argument_request = W2::GraphqlHTTPRequest {
        Query: "{ profile(nam: \"Ada\") { name } }", VariablesJson: "{}", ..
    };
    var graphql_http_suggested_argument_nodes: W2::GraphqlNode[>..] = [];
    var graphql_http_suggested_argument_index = -1;
    var graphql_http_suggested_argument_message: u8[>..] = [];
    let graphql_http_suggested_argument_valid = W2::GraphqlHTTPSelectAndValidateOperationWithError(
        graphql_http_suggested_argument_request, schema, graphql_http_suggested_argument_nodes,
        graphql_http_suggested_argument_index, graphql_http_suggested_argument_message,
    );
    if graphql_http_suggested_argument_valid || graphql_http_suggested_argument_message !=
        "Unknown argument \"nam\" on field \"profile\" of type \"Query\". Did you mean \"name\"?" {
        print("single suggested unknown argument:", graphql_http_suggested_argument_message);
        graphql_http_extra_diagnostics_match = false;
    }

    var graphql_http_multiple_suggestions_request = W2::GraphqlHTTPRequest {
        Query: "{ profile(limt: 1) { name } }", VariablesJson: "{}", ..
    };
    var graphql_http_multiple_suggestions_nodes: W2::GraphqlNode[>..] = [];
    var graphql_http_multiple_suggestions_index = -1;
    var graphql_http_multiple_suggestions_message: u8[>..] = [];
    let graphql_http_multiple_suggestions_valid = W2::GraphqlHTTPSelectAndValidateOperationWithError(
        graphql_http_multiple_suggestions_request, schema, graphql_http_multiple_suggestions_nodes,
        graphql_http_multiple_suggestions_index, graphql_http_multiple_suggestions_message,
    );
    if graphql_http_multiple_suggestions_valid || graphql_http_multiple_suggestions_message !=
        "Unknown argument \"limt\" on field \"profile\" of type \"Query\". Did you mean \"limit\", \"limits\", or \"limiting\"?" {
        print("multiple suggested unknown arguments:", graphql_http_multiple_suggestions_message);
        graphql_http_extra_diagnostics_match = false;
    }

    var graphql_http_selection_shape_request = W2::GraphqlHTTPRequest {
        Query: "{ profile(limit: 1) }", VariablesJson: "{}", ..
    };
    var graphql_http_selection_shape_nodes: W2::GraphqlNode[>..] = [];
    var graphql_http_selection_shape_index = -1;
    var graphql_http_selection_shape_message: u8[>..] = [];
    let graphql_http_selection_shape_valid = W2::GraphqlHTTPSelectAndValidateOperationWithError(
        graphql_http_selection_shape_request, schema, graphql_http_selection_shape_nodes,
        graphql_http_selection_shape_index, graphql_http_selection_shape_message,
    );
    if graphql_http_selection_shape_valid || graphql_http_selection_shape_message !=
        "Field \"profile\" of type \"profileOut\" must have a sub selection." {
        print("object selection diagnostic:", graphql_http_selection_shape_message);
        graphql_http_extra_diagnostics_match = false;
    }
    assert(!graphql_http_invalid_variable_valid && graphql_http_invalid_variable_index == -1);
    assert(!graphql_http_unknown_argument_valid && graphql_http_unknown_argument_index == -1);
    assert(!graphql_http_suggested_argument_valid && graphql_http_suggested_argument_index == -1);
    assert(!graphql_http_multiple_suggestions_valid && graphql_http_multiple_suggestions_index == -1);
    assert(!graphql_http_selection_shape_valid && graphql_http_selection_shape_index == -1);
    assert(graphql_http_extra_diagnostics_match);
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query Greeting { greet(name: $name) }\"}",
        "Variable \\\"$name\\\" is not defined by operation \\\"Greeting\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"{ greet(name: $name) }\"}",
        "Variable \\\"$name\\\" is not defined.",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query Greeting { ...GreetingFragment } fragment GreetingFragment on Query { greet(name: $name) }\"}",
        "Variable \\\"$name\\\" is not defined by operation \\\"Greeting\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query Greeting($unused: String) { profile(limit: 1) { name } }\"}",
        "Variable \\\"$unused\\\" is never used in operation \\\"Greeting\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query ($unused: String) { profile(limit: 1) { name } }\"}",
        "Variable \\\"$unused\\\" is never used.",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query Greeting($limit: Int = 1, $unused: String) { ...GreetingFragment } fragment GreetingFragment on Query { profile(limit: $limit) { name } }\"}",
        "Variable \\\"$unused\\\" is never used in operation \\\"Greeting\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query { profile(limit: 1) { name } } fragment Unused on Query { profile(limit: 1) { name } }\"}",
        "Fragment \\\"Unused\\\" is never used.",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query Good { profile(limit: 1) { name } } query Bad { missing }\",\"operationName\":\"Good\"}",
        "Cannot query field \\\"missing\\\" on type \\\"Query\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query Same { profile(limit: 1) { name } } query Same { profile(limit: 1) { name } }\"}",
        "There can only be one operation named \\\"Same\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query Same { profile(limit: 1) { name } } query Same { profile(limit: 1) { name } }\",\"operationName\":\"Same\"}",
        "There can only be one operation named \\\"Same\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query Good { ...Same } fragment Same on Query { profile(limit: 1) { name } } fragment Same on Query { profile(limit: 1) { name } }\"}",
        "There can only be one fragment named \\\"Same\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query Good { profile(limit: 1) { name } } fragment Same on Query { profile(limit: 1) { name } } fragment Same on Query { profile(limit: 1) { name } }\",\"operationName\":\"Good\"}",
        "There can only be one fragment named \\\"Same\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"{ profile(limit: 1) { ...RootFields } } fragment RootFields on Query { __typename }\"}",
        "Fragment \\\"RootFields\\\" cannot be spread here as objects of type \\\"profileOut\\\" can never be of type \\\"Query\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"{ ...ProfileData } fragment ProfileData on profileOut { profile(limit: 1) { name } }\"}",
        "Fragment \\\"ProfileData\\\" cannot be spread here as objects of type \\\"Query\\\" can never be of type \\\"profileOut\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"{ profile(limit: 1) { ... on Query { __typename } } }\"}",
        "Fragment cannot be spread here as objects of type \\\"profileOut\\\" can never be of type \\\"Query\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query Good { profile(limit: 1) { name } } query Bad { ...ProfileData } fragment ProfileData on profileOut { name }\",\"operationName\":\"Good\"}",
        "Fragment \\\"ProfileData\\\" cannot be spread here as objects of type \\\"Query\\\" can never be of type \\\"profileOut\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"{ profile(limit: 1) { name } ...ProfileData } fragment ProfileData on profileOut { name }\"}",
        "Fragment \\\"ProfileData\\\" cannot be spread here as objects of type \\\"Query\\\" can never be of type \\\"profileOut\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"{ ...RootFields } fragment RootFields on Query { ...ProfileData } fragment ProfileData on profileOut { name }\"}",
        "Fragment \\\"ProfileData\\\" cannot be spread here as objects of type \\\"Query\\\" can never be of type \\\"profileOut\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"{ ...ProfileData missing } fragment ProfileData on profileOut { name }\"}",
        "Fragment \\\"ProfileData\\\" cannot be spread here as objects of type \\\"Query\\\" can never be of type \\\"profileOut\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"{ missing ...ProfileData } fragment ProfileData on profileOut { name }\"}",
        "Cannot query field \\\"missing\\\" on type \\\"Query\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"{ profile(mystery: 1) { ...RootFields } } fragment RootFields on Query { __typename }\"}",
        "Unknown argument \\\"mystery\\\" on field \\\"profile\\\" of type \\\"Query\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"{ profile(limit: 1) { missing ...RootFields } } fragment RootFields on Query { __typename }\"}",
        "Cannot query field \\\"missing\\\" on type \\\"profileOut\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"{ profile(limit: 1) { ...RootFields missing } } fragment RootFields on Query { __typename }\"}",
        "Fragment \\\"RootFields\\\" cannot be spread here as objects of type \\\"profileOut\\\" can never be of type \\\"Query\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"{ profile(mystery: 1) { name } ...ProfileData } fragment ProfileData on profileOut { name }\"}",
        "Unknown argument \\\"mystery\\\" on field \\\"profile\\\" of type \\\"Query\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"{ ...ProfileData profile(mystery: 1) { name } } fragment ProfileData on profileOut { name }\"}",
        "Fragment \\\"ProfileData\\\" cannot be spread here as objects of type \\\"Query\\\" can never be of type \\\"profileOut\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"{ profile(limit: 1) @include(if: 1) { name } ...ProfileData } fragment ProfileData on profileOut { name }\"}",
        "Argument \\\"if\\\" has invalid value 1.\\nExpected type \\\"Boolean\\\", found 1.",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"{ ...ProfileData profile(limit: 1) @include(if: 1) { name } } fragment ProfileData on profileOut { name }\"}",
        "Fragment \\\"ProfileData\\\" cannot be spread here as objects of type \\\"Query\\\" can never be of type \\\"profileOut\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"{ first: profile(mystery: 1) { name } second: profile(limit: 1) @include(if: 1) { name } }\"}",
        "Unknown argument \\\"mystery\\\" on field \\\"profile\\\" of type \\\"Query\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"{ first: profile(limit: 1) @include(if: 1) { name } second: profile(mystery: 1) { name } }\"}",
        "Argument \\\"if\\\" has invalid value 1.\\nExpected type \\\"Boolean\\\", found 1.",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"operationName\":\"Good\",\"query\":\"query Good { profile(limit: 1) { name } } query Bad { first: profile(mystery: 1) { name } second: profile(limit: 1) @include(if: 1) { name } }\"}",
        "Unknown argument \\\"mystery\\\" on field \\\"profile\\\" of type \\\"Query\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"operationName\":\"Good\",\"query\":\"query Good { profile(limit: 1) { name } } query Bad { first: profile(limit: 1) @include(if: 1) { name } second: profile(mystery: 1) { name } }\"}",
        "Argument \\\"if\\\" has invalid value 1.\\nExpected type \\\"Boolean\\\", found 1.",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"operationName\":\"Good\",\"query\":\"query Good { profile(limit: 1) { name } } query Bad { ...ProfileData profile(limit: 1) @include(if: 1) { name } } fragment ProfileData on profileOut { name }\"}",
        "Fragment \\\"ProfileData\\\" cannot be spread here as objects of type \\\"Query\\\" can never be of type \\\"profileOut\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"operationName\":\"Good\",\"query\":\"query Good { profile(limit: 1) { name } } query Bad { profile(limit: 1) @include(if: 1) { name } ...ProfileData } fragment ProfileData on profileOut { name }\"}",
        "Argument \\\"if\\\" has invalid value 1.\\nExpected type \\\"Boolean\\\", found 1.",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query { profile(limit: 1) { name } } fragment Unused on Query { missing }\"}",
        "Cannot query field \\\"missing\\\" on type \\\"Query\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query { profile(limit: 1) { name } } fragment Unused on Query { profile(limit: 1) { missing } }\"}",
        "Cannot query field \\\"missing\\\" on type \\\"profileOut\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query { profile(limit: 1) { name } } fragment Unused on profileOut { missing }\"}",
        "Cannot query field \\\"missing\\\" on type \\\"profileOut\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query Good { profile(limit: 1) { name } } query Bad($flag: String) { profile(limit: 1) @skip(if: $flag) { name } }\",\"operationName\":\"Good\"}",
        "Variable \\\"$flag\\\" of type \\\"String\\\" used in position expecting type \\\"Boolean!\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query Good { profile(limit: 1) { name } } query Bad { profile(limit: 1, name: $missing) { name } }\",\"operationName\":\"Good\"}",
        "Variable \\\"$missing\\\" is not defined by operation \\\"Bad\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query Good { profile(limit: 1) { name } } query Bad($unused: String) { profile(limit: 1) { name } }\",\"operationName\":\"Good\"}",
        "Variable \\\"$unused\\\" is never used in operation \\\"Bad\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query Good { profile(limit: 1) { name } } query Bad($name: Int) { profile(limit: 1, name: $name) { name } }\",\"operationName\":\"Good\"}",
        "Variable \\\"$name\\\" of type \\\"Int\\\" used in position expecting type \\\"String\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query Good { profile(limit: 1) { name } } query Bad($name: String, $name: Int) { profile(limit: 1, name: $name) { name } }\",\"operationName\":\"Good\"}",
        "There can only be one variable named \\\"name\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query Bad($name: String, $name: Int) { profile(limit: 1, name: $name) { name } }\"}",
        "There can only be one variable named \\\"name\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query Good { profile(limit: 1) { name } } query Bad { profile(limit: 1) @skip { name } }\",\"operationName\":\"Good\"}",
        "Directive \\\"@skip\\\" argument \\\"if\\\" of type \\\"Boolean!\\\" is required but not provided.",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query Good { profile(limit: 1) { name } } query Bad { profile(limit: 1) @skip(if: true, if: false) { name } }\",\"operationName\":\"Good\"}",
        "There can be only one argument named \\\"if\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query Good { profile(limit: 1) { name } } query Bad { profile(limit: 1) @skip(if: true, unless: true) { name } }\",\"operationName\":\"Good\"}",
        "Unknown argument \\\"unless\\\" on directive \\\"@skip\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query Good { profile(limit: 1) { name } } query Bad { profile(limit: 1) @skip(if: 1) { name } }\",\"operationName\":\"Good\"}",
        "Argument \\\"if\\\" has invalid value 1.\\nExpected type \\\"Boolean\\\", found 1.",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query Good { profile(limit: 1) { name } } query Bad { ...BadSkip } fragment BadSkip on Query { profile(limit: 1) @skip { name } }\",\"operationName\":\"Good\"}",
        "Directive \\\"@skip\\\" argument \\\"if\\\" of type \\\"Boolean!\\\" is required but not provided.",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query Good { profile(limit: 1) { name } } query Bad { ...BadSkip } fragment BadSkip on Query { profile(limit: 1) @skip(if: true, if: false) { name } }\",\"operationName\":\"Good\"}",
        "There can be only one argument named \\\"if\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query Good { profile(limit: 1) { name } } query Bad { ...BadSkip } fragment BadSkip on Query { profile(limit: 1) @skip(if: true, unless: true) { name } }\",\"operationName\":\"Good\"}",
        "Unknown argument \\\"unless\\\" on directive \\\"@skip\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query Good { profile(limit: 1) { name } } query Bad { ...BadSkip } fragment BadSkip on Query { profile(limit: 1) @skip(if: 1) { name } }\",\"operationName\":\"Good\"}",
        "Argument \\\"if\\\" has invalid value 1.\\nExpected type \\\"Boolean\\\", found 1.",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query Good { profile(limit: 1) { name } } query Bad($flag: String) { ...BadSkip } fragment BadSkip on Query { profile(limit: 1) @skip(if: $flag) { name } }\",\"operationName\":\"Good\"}",
        "Variable \\\"$flag\\\" of type \\\"String\\\" used in position expecting type \\\"Boolean!\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query Profile($limit: Int!) { profile(limit: $limit) { name } }\",\"variables\":{\"limit\":\"no\"}}",
        "Variable \\\"$limit\\\" got invalid value \\\"no\\\".\\nExpected type \\\"Int\\\", found \\\"no\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"{ profile(mystery: \\\"Ada\\\") { name } }\"}",
        "Unknown argument \\\"mystery\\\" on field \\\"profile\\\" of type \\\"Query\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"{ profile(nam: \\\"Ada\\\") { name } }\"}",
        "Unknown argument \\\"nam\\\" on field \\\"profile\\\" of type \\\"Query\\\". Did you mean \\\"name\\\"?",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"{ profile(limt: 1) { name } }\"}",
        "Unknown argument \\\"limt\\\" on field \\\"profile\\\" of type \\\"Query\\\". Did you mean \\\"limit\\\", \\\"limits\\\", or \\\"limiting\\\"?",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"{ greet(name: \\\"Ada\\\") @include(if: true, iff: true) { count } }\"}",
        "Unknown argument \\\"iff\\\" on directive \\\"@include\\\". Did you mean \\\"if\\\"?",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"{ greet(name: \\\"Ada\\\") @skip(if: true, unless: true) { count } }\"}",
        "Unknown argument \\\"unless\\\" on directive \\\"@skip\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"{ profile(limit: 1) @unknown { name } }\"}",
        "Unknown directive \\\"unknown\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query { ...UnknownProfile } fragment UnknownProfile on Query { profile(limit: 1) @unknown { name } }\"}",
        "Unknown directive \\\"unknown\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query @include(if: true) { profile(limit: 1) { name } }\"}",
        "Directive \\\"include\\\" may not be used on QUERY.",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"{ profile(limit: 1) @deprecated { name } }\"}",
        "Directive \\\"deprecated\\\" may not be used on FIELD.",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query { ...ProfileData } fragment ProfileData on Query @include(if: true) { profile(limit: 1) { name } }\"}",
        "Directive \\\"include\\\" may not be used on FRAGMENT_DEFINITION.",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"{ profile(limit: 1) @include { name } }\"}",
        "Directive \\\"@include\\\" argument \\\"if\\\" of type \\\"Boolean!\\\" is required but not provided.",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"{ profile(limit: 1) @skip(if: true, if: false) { name } }\"}",
        "There can be only one argument named \\\"if\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query { ...NoCondition } fragment NoCondition on Query { profile(limit: 1) @skip { name } }\"}",
        "Directive \\\"@skip\\\" argument \\\"if\\\" of type \\\"Boolean!\\\" is required but not provided.",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query { ...RepeatedCondition } fragment RepeatedCondition on Query { profile(limit: 1) @include(if: true, if: false) { name } }\"}",
        "There can be only one argument named \\\"if\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query { ...BadInclude } fragment BadInclude on Query { profile(limit: 1) @include(if: true, iff: true) { name } }\"}",
        "Unknown argument \\\"iff\\\" on directive \\\"@include\\\". Did you mean \\\"if\\\"?",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query { ...BadSkip } fragment BadSkip on Query { profile(limit: 1) @skip(if: true, unless: true) { name } }\"}",
        "Unknown argument \\\"unless\\\" on directive \\\"@skip\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query { ...BadIncludeValue } fragment BadIncludeValue on Query { profile(limit: 1) @include(if: 1) { name } }\"}",
        "Argument \\\"if\\\" has invalid value 1.\\nExpected type \\\"Boolean\\\", found 1.",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query { ...BadSkipValue } fragment BadSkipValue on Query { profile(limit: 1) @skip(if: \\\"no\\\") { name } }\"}",
        "Argument \\\"if\\\" has invalid value \\\"no\\\".\\nExpected type \\\"Boolean\\\", found \\\"no\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"query BadVariable($flag: String) { ...BadVariableFragment } fragment BadVariableFragment on Query { profile(limit: 1) @skip(if: $flag) { name } }\"}",
        "Variable \\\"$flag\\\" of type \\\"String\\\" used in position expecting type \\\"Boolean!\\\".",
    ));
    assert(graphql_http_expect_diagnostic(
        graphql_http_request, schema,
        "{\"query\":\"{ profile(limit: 1) }\"}",
        "Field \\\"profile\\\" of type \\\"profileOut\\\" must have a sub selection.",
    ));

    var graphql_http_directive_error_request = W2::GraphqlHTTPRequest {
        Query: "{ greet @include(if: 1) { count } }", VariablesJson: "{}", ..
    };
    var graphql_http_directive_error_nodes: W2::GraphqlNode[>..] = [];
    var graphql_http_directive_error_index = -1;
    var graphql_http_directive_error_message: u8[>..] = [];
    assert(!W2::GraphqlHTTPSelectAndValidateOperationWithError(
        graphql_http_directive_error_request, schema, graphql_http_directive_error_nodes,
        graphql_http_directive_error_index, graphql_http_directive_error_message,
    ));
    assert(graphql_http_directive_error_index == -1);
    assert(graphql_http_directive_error_message == "Argument \"if\" has invalid value 1.\nExpected type \"Boolean\", found 1.");

    var graphql_http_unknown_directive_argument_request = W2::GraphqlHTTPRequest {
        Query: "{ greet(name: \"Ada\") @include(if: true, iff: true) { count } }", VariablesJson: "{}", ..
    };
    var graphql_http_unknown_directive_argument_nodes: W2::GraphqlNode[>..] = [];
    var graphql_http_unknown_directive_argument_index = -1;
    var graphql_http_unknown_directive_argument_message: u8[>..] = [];
    assert(!W2::GraphqlHTTPSelectAndValidateOperationWithError(
        graphql_http_unknown_directive_argument_request, schema, graphql_http_unknown_directive_argument_nodes,
        graphql_http_unknown_directive_argument_index, graphql_http_unknown_directive_argument_message,
    ));
    assert(graphql_http_unknown_directive_argument_index == -1);
    assert(graphql_http_unknown_directive_argument_message ==
        "Unknown argument \"iff\" on directive \"@include\". Did you mean \"if\"?");

    var graphql_http_distant_directive_argument_request = W2::GraphqlHTTPRequest {
        Query: "{ greet(name: \"Ada\") @skip(if: true, unless: true) { count } }", VariablesJson: "{}", ..
    };
    var graphql_http_distant_directive_argument_nodes: W2::GraphqlNode[>..] = [];
    var graphql_http_distant_directive_argument_index = -1;
    var graphql_http_distant_directive_argument_message: u8[>..] = [];
    assert(!W2::GraphqlHTTPSelectAndValidateOperationWithError(
        graphql_http_distant_directive_argument_request, schema, graphql_http_distant_directive_argument_nodes,
        graphql_http_distant_directive_argument_index, graphql_http_distant_directive_argument_message,
    ));
    assert(graphql_http_distant_directive_argument_index == -1);
    assert(graphql_http_distant_directive_argument_message ==
        "Unknown argument \"unless\" on directive \"@skip\".");

    var graphql_http_unknown_directive_request = W2::GraphqlHTTPRequest {
        Query: "{ profile(limit: 1) @unknown { name } }", VariablesJson: "{}", ..
    };
    var graphql_http_unknown_directive_nodes: W2::GraphqlNode[>..] = [];
    var graphql_http_unknown_directive_index = -1;
    var graphql_http_unknown_directive_message: u8[>..] = [];
    assert(!W2::GraphqlHTTPSelectAndValidateOperationWithError(
        graphql_http_unknown_directive_request, schema, graphql_http_unknown_directive_nodes,
        graphql_http_unknown_directive_index, graphql_http_unknown_directive_message,
    ));
    assert(graphql_http_unknown_directive_index == -1);
    assert(graphql_http_unknown_directive_message == "Unknown directive \"unknown\".");

    var graphql_http_unknown_fragment_directive_request = W2::GraphqlHTTPRequest {
        Query:         "query { ...UnknownProfile } fragment UnknownProfile on Query { profile(limit: 1) @unknown { name } }",
        VariablesJson: "{}", ..
    };
    var graphql_http_unknown_fragment_directive_nodes: W2::GraphqlNode[>..] = [];
    var graphql_http_unknown_fragment_directive_index = -1;
    var graphql_http_unknown_fragment_directive_message: u8[>..] = [];
    assert(!W2::GraphqlHTTPSelectAndValidateOperationWithError(
        graphql_http_unknown_fragment_directive_request, schema, graphql_http_unknown_fragment_directive_nodes,
        graphql_http_unknown_fragment_directive_index, graphql_http_unknown_fragment_directive_message,
    ));
    assert(graphql_http_unknown_fragment_directive_index == -1);
    assert(graphql_http_unknown_fragment_directive_message == "Unknown directive \"unknown\".");

    var graphql_http_operation_directive_request = W2::GraphqlHTTPRequest {
        Query: "query @include(if: true) { profile(limit: 1) { name } }", VariablesJson: "{}", ..
    };
    var graphql_http_operation_directive_nodes: W2::GraphqlNode[>..] = [];
    var graphql_http_operation_directive_index = -1;
    var graphql_http_operation_directive_message: u8[>..] = [];
    assert(!W2::GraphqlHTTPSelectAndValidateOperationWithError(
        graphql_http_operation_directive_request, schema, graphql_http_operation_directive_nodes,
        graphql_http_operation_directive_index, graphql_http_operation_directive_message,
    ));
    assert(graphql_http_operation_directive_index == -1);
    assert(graphql_http_operation_directive_message == "Directive \"include\" may not be used on QUERY.");

    var graphql_http_missing_directive_argument_request = W2::GraphqlHTTPRequest {
        Query: "{ profile(limit: 1) @include { name } }", VariablesJson: "{}", ..
    };
    var graphql_http_missing_directive_argument_nodes: W2::GraphqlNode[>..] = [];
    var graphql_http_missing_directive_argument_index = -1;
    var graphql_http_missing_directive_argument_message: u8[>..] = [];
    assert(!W2::GraphqlHTTPSelectAndValidateOperationWithError(
        graphql_http_missing_directive_argument_request, schema, graphql_http_missing_directive_argument_nodes,
        graphql_http_missing_directive_argument_index, graphql_http_missing_directive_argument_message,
    ));
    assert(graphql_http_missing_directive_argument_index == -1);
    assert(graphql_http_missing_directive_argument_message ==
        "Directive \"@include\" argument \"if\" of type \"Boolean!\" is required but not provided.");

    var graphql_http_duplicate_directive_argument_request = W2::GraphqlHTTPRequest {
        Query: "{ profile(limit: 1) @skip(if: true, if: false) { name } }", VariablesJson: "{}", ..
    };
    var graphql_http_duplicate_directive_argument_nodes: W2::GraphqlNode[>..] = [];
    var graphql_http_duplicate_directive_argument_index = -1;
    var graphql_http_duplicate_directive_argument_message: u8[>..] = [];
    assert(!W2::GraphqlHTTPSelectAndValidateOperationWithError(
        graphql_http_duplicate_directive_argument_request, schema, graphql_http_duplicate_directive_argument_nodes,
        graphql_http_duplicate_directive_argument_index, graphql_http_duplicate_directive_argument_message,
    ));
    assert(graphql_http_duplicate_directive_argument_index == -1);
    assert(graphql_http_duplicate_directive_argument_message == "There can be only one argument named \"if\".");

    var graphql_http_unknown_fragment_directive_argument_request = W2::GraphqlHTTPRequest {
        Query:         "query { ...BadInclude } fragment BadInclude on Query { profile(limit: 1) @include(if: true, iff: true) { name } }",
        VariablesJson: "{}", ..
    };
    var graphql_http_unknown_fragment_directive_argument_nodes: W2::GraphqlNode[>..] = [];
    var graphql_http_unknown_fragment_directive_argument_index = -1;
    var graphql_http_unknown_fragment_directive_argument_message: u8[>..] = [];
    assert(!W2::GraphqlHTTPSelectAndValidateOperationWithError(
        graphql_http_unknown_fragment_directive_argument_request, schema, graphql_http_unknown_fragment_directive_argument_nodes,
        graphql_http_unknown_fragment_directive_argument_index, graphql_http_unknown_fragment_directive_argument_message,
    ));
    assert(graphql_http_unknown_fragment_directive_argument_index == -1);
    assert(graphql_http_unknown_fragment_directive_argument_message ==
        "Unknown argument \"iff\" on directive \"@include\". Did you mean \"if\"?");

    var graphql_http_invalid_fragment_directive_literal_request = W2::GraphqlHTTPRequest {
        Query:         "query { ...BadIncludeValue } fragment BadIncludeValue on Query { profile(limit: 1) @include(if: 1) { name } }",
        VariablesJson: "{}", ..
    };
    var graphql_http_invalid_fragment_directive_literal_nodes: W2::GraphqlNode[>..] = [];
    var graphql_http_invalid_fragment_directive_literal_index = -1;
    var graphql_http_invalid_fragment_directive_literal_message: u8[>..] = [];
    assert(!W2::GraphqlHTTPSelectAndValidateOperationWithError(
        graphql_http_invalid_fragment_directive_literal_request, schema, graphql_http_invalid_fragment_directive_literal_nodes,
        graphql_http_invalid_fragment_directive_literal_index, graphql_http_invalid_fragment_directive_literal_message,
    ));
    assert(graphql_http_invalid_fragment_directive_literal_index == -1);
    assert(graphql_http_invalid_fragment_directive_literal_message ==
        "Argument \"if\" has invalid value 1.\nExpected type \"Boolean\", found 1.");

    var graphql_http_invalid_fragment_directive_variable_request = W2::GraphqlHTTPRequest {
        Query:         "query BadVariable($flag: String) { ...BadVariableFragment } fragment BadVariableFragment on Query { profile(limit: 1) @skip(if: $flag) { name } }",
        VariablesJson: "{}", ..
    };
    var graphql_http_invalid_fragment_directive_variable_nodes: W2::GraphqlNode[>..] = [];
    var graphql_http_invalid_fragment_directive_variable_index = -1;
    var graphql_http_invalid_fragment_directive_variable_message: u8[>..] = [];
    assert(!W2::GraphqlHTTPSelectAndValidateOperationWithError(
        graphql_http_invalid_fragment_directive_variable_request, schema, graphql_http_invalid_fragment_directive_variable_nodes,
        graphql_http_invalid_fragment_directive_variable_index, graphql_http_invalid_fragment_directive_variable_message,
    ));
    assert(graphql_http_invalid_fragment_directive_variable_index == -1);
    assert(graphql_http_invalid_fragment_directive_variable_message ==
        "Variable \"$flag\" of type \"String\" used in position expecting type \"Boolean!\".");

    let graphql_http_caller_context = W2::RequestContext { RequestId: "req-graphql-context", .. };
    let graphql_http_raw_id_variables = "{\"userId\":18446744073709551615}";
    var graphql_http_execute_request = W2::GraphqlHTTPRequest {
        Query:         "query ById($userId: ID!) { greet(userId: $userId) { count } }",
        VariablesJson: graphql_http_raw_id_variables, ..
    };
    var graphql_http_execute_calls = 0;
    var graphql_http_nested_execute_calls = 0;
    var graphql_http_execute_buf: u8[>..] = [];
    var graphql_http_execute_keep_alive = true;
    var graphql_http_execute_stream = http::Stream { .. };
    var graphql_http_execute_reply = http::Reply {
        buf:   graphql_http_execute_buf, common: "", keep_alive: graphql_http_execute_keep_alive,
        minor: 1, head: false, stream: graphql_http_execute_stream, ..
    };
    let graphql_http_execute_ok = W2::GraphqlHTTPExecuteAuthorizedRequest(
        graphql_http_request, graphql_http_execute_request, schema, graphql_http_execute_reply,
    ) { req, decoded, source, nodes, operation_index, response_key, fields, variables, path, field_json, field_errors =>
        graphql_http_execute_calls++;
        assert(req.method == "POST" && response_key == "greet" && fields.len == 1);
        assert(decoded.VariablesJson == graphql_http_raw_id_variables);
        assert(graphql_http_caller_context.RequestId == "req-graphql-context");
        W2::GraphqlExecuteObjectFieldsWithMergedSelectionsAfterValidation(
            source, nodes, operation_index, fields, "greetOut", variables, path, field_json, field_errors,
        ) { child_source, child_nodes, child_key, child_fields, child_variables, child_path, child_json, child_errors =>
            graphql_http_nested_execute_calls++;
            assert(child_key == "count" && child_fields.len == 1);
            child_json.append("7");
            W2::GraphqlResolverStatus { ErrorMessage: "", HasError: false }
        }
    };
    assert(graphql_http_execute_calls == 1 && graphql_http_nested_execute_calls == 1);
    assert(graphql_http_execute_ok);
    assert(find(graphql_http_execute_buf, "HTTP/1.1 200 ") == 0);
    assert(find(graphql_http_execute_buf, "Content-Type: application/json; charset=utf-8\r\n") >= 0);
    assert(find(graphql_http_execute_buf, "Cache-Control: no-store\r\n") >= 0);
    let graphql_http_execute_body_at = find(graphql_http_execute_buf, "\r\n\r\n");
    assert(graphql_http_execute_body_at >= 0);
    assert(graphql_http_execute_buf[graphql_http_execute_body_at + 4..] == "{\"data\":{\"greet\":{\"count\":7}}}");

    var graphql_http_handle_buf: u8[>..] = [];
    var graphql_http_handle_keep_alive = true;
    var graphql_http_handle_stream = http::Stream { .. };
    var graphql_http_handle_reply = http::Reply {
        buf:   graphql_http_handle_buf, common: "", keep_alive: graphql_http_handle_keep_alive,
        minor: 1, head: false, stream: graphql_http_handle_stream, ..
    };
    var graphql_http_handle_state = GraphqlHTTPHandleTestState { Allowed: true, .. };
    let graphql_http_handle_status = W2::GraphqlHTTPHandleRequest(
        graphql_http_request, "{\"query\":\"{ greet { count } }\"}", 0, 0, schema,
        graphql_http_handle_reply, graphql_http_handle_state,
        graphql_http_handle_authorize, graphql_http_handle_resolver,
    );
    assert(graphql_http_handle_status == 200);
    assert(graphql_http_handle_state.AuthorizeCalls == 1 && graphql_http_handle_state.ResolverCalls == 1);
    assert(find(graphql_http_handle_buf, "HTTP/1.1 200 ") == 0);
    assert(find(graphql_http_handle_buf, "Cache-Control: no-store\r\n") >= 0);
    let graphql_http_handle_body_at = find(graphql_http_handle_buf, "\r\n\r\n");
    assert(graphql_http_handle_body_at >= 0);
    assert(graphql_http_handle_buf[graphql_http_handle_body_at + 4..] == "{\"data\":{\"greet\":{\"count\":7}}}");
    assert(graphql_http_expect_body(
        graphql_http_request, schema,
        "{\"query\":\"{ greet @include(if: false) @include(if: true) { count } }\"}",
        "{\"data\":{\"greet\":{\"count\":7}}}", 1,
    ));
    assert(graphql_http_expect_body(
        graphql_http_request, schema,
        "{\"query\":\"{ greet @include(if: true) @include(if: false) { count } }\"}",
        "{\"data\":{}}", 0,
    ));
    assert(graphql_http_expect_body(
        graphql_http_request, schema,
        "{\"query\":\"{ greet @skip(if: true) @skip(if: false) { count } }\"}",
        "{\"data\":{\"greet\":{\"count\":7}}}", 1,
    ));
    assert(graphql_http_expect_body(
        graphql_http_request, schema,
        "{\"query\":\"query Repeat { ...RepeatedDirective } fragment RepeatedDirective on Query { greet @skip(if: true) @skip(if: false) { count } }\"}",
        "{\"data\":{\"greet\":{\"count\":7}}}", 1,
    ));

    graphql_http_handle_state.AuthorizeCalls = 0;
    graphql_http_handle_state.ResolverCalls = 0;
    var graphql_http_boolean_buf: u8[>..] = [];
    var graphql_http_boolean_keep_alive = true;
    var graphql_http_boolean_stream = http::Stream { .. };
    var graphql_http_boolean_reply = http::Reply {
        buf:   graphql_http_boolean_buf, common: "", keep_alive: graphql_http_boolean_keep_alive,
        minor: 1, head: false, stream: graphql_http_boolean_stream, ..
    };
    let graphql_http_boolean_status = W2::GraphqlHTTPHandleRequest(
        graphql_http_request,
        "{\"query\":\"query Gate($condition: Boolean!) { greet @include(if: $condition) { count } }\",\"variables\":{\"condition\":\"false\"}}",
        0, 0, schema, graphql_http_boolean_reply, graphql_http_handle_state,
        graphql_http_handle_authorize, graphql_http_handle_resolver,
    );
    assert(graphql_http_boolean_status == 200);
    assert(graphql_http_handle_state.AuthorizeCalls == 1 && graphql_http_handle_state.ResolverCalls == 0);
    let graphql_http_boolean_body_at = find(graphql_http_boolean_buf, "\r\n\r\n");
    assert(graphql_http_boolean_body_at >= 0);
    assert(graphql_http_boolean_buf[graphql_http_boolean_body_at + 4..] == "{\"data\":{}}");

    graphql_http_handle_state.Allowed = false;
    graphql_http_handle_state.AuthorizeCalls = 0;
    graphql_http_handle_state.ResolverCalls = 0;
    var graphql_http_handle_denied_buf: u8[>..] = [];
    var graphql_http_handle_denied_keep_alive = true;
    var graphql_http_handle_denied_stream = http::Stream { .. };
    var graphql_http_handle_denied_reply = http::Reply {
        buf:   graphql_http_handle_denied_buf, common: "", keep_alive: graphql_http_handle_denied_keep_alive,
        minor: 1, head: false, stream: graphql_http_handle_denied_stream, ..
    };
    assert(W2::GraphqlHTTPHandleRequest(
        graphql_http_request, "{\"query\":\"query Broken {\"}", 0, 0, schema,
        graphql_http_handle_denied_reply, graphql_http_handle_state,
        graphql_http_handle_authorize, graphql_http_handle_resolver,
    ) == 403);
    assert(graphql_http_handle_state.AuthorizeCalls == 1 && graphql_http_handle_state.ResolverCalls == 0);
    assert(find(graphql_http_handle_denied_buf, "HTTP/1.1 403 ") == 0);
    let graphql_http_handle_denied_body_at = find(graphql_http_handle_denied_buf, "\r\n\r\n");
    assert(graphql_http_handle_denied_body_at >= 0);
    assert(graphql_http_handle_denied_buf[graphql_http_handle_denied_body_at + 4..] == "{\"errors\":[{\"message\":\"forbidden\"}]}");

    graphql_http_handle_state.Allowed = true;
    graphql_http_handle_state.AuthorizeCalls = 0;
    graphql_http_handle_state.ResolverCalls = 0;
    var graphql_http_handle_bad_query_buf: u8[>..] = [];
    var graphql_http_handle_bad_query_keep_alive = true;
    var graphql_http_handle_bad_query_stream = http::Stream { .. };
    var graphql_http_handle_bad_query_reply = http::Reply {
        buf:   graphql_http_handle_bad_query_buf, common: "", keep_alive: graphql_http_handle_bad_query_keep_alive,
        minor: 1, head: false, stream: graphql_http_handle_bad_query_stream, ..
    };
    assert(W2::GraphqlHTTPHandleRequest(
        graphql_http_request, "{\"query\":\"query Broken {\"}", 0, 0, schema,
        graphql_http_handle_bad_query_reply, graphql_http_handle_state,
        graphql_http_handle_authorize, graphql_http_handle_resolver,
    ) == 200);
    assert(graphql_http_handle_state.AuthorizeCalls == 1 && graphql_http_handle_state.ResolverCalls == 0);
    assert(find(graphql_http_handle_bad_query_buf, "HTTP/1.1 200 ") == 0);
    let graphql_http_handle_bad_query_body_at = find(graphql_http_handle_bad_query_buf, "\r\n\r\n");
    assert(graphql_http_handle_bad_query_body_at >= 0);
    assert(find(
        graphql_http_handle_bad_query_buf[graphql_http_handle_bad_query_body_at + 4..],
        "Expected Name, found EOF",
    ) >= 0);
    assert(find(graphql_http_handle_bad_query_buf, "Cache-Control: no-store\r\n") >= 0);

    graphql_http_handle_state.AuthorizeCalls = 0;
    graphql_http_handle_state.ResolverCalls = 0;
    var graphql_http_handle_method_buf: u8[>..] = [];
    var graphql_http_handle_method_keep_alive = true;
    var graphql_http_handle_method_stream = http::Stream { .. };
    var graphql_http_handle_method_reply = http::Reply {
        buf:   graphql_http_handle_method_buf, common: "", keep_alive: graphql_http_handle_method_keep_alive,
        minor: 1, head: false, stream: graphql_http_handle_method_stream, ..
    };
    assert(W2::GraphqlHTTPHandleRequest(
        graphql_http_get_request, "{}", 0, 0, schema, graphql_http_handle_method_reply,
        graphql_http_handle_state, graphql_http_handle_authorize, graphql_http_handle_resolver,
    ) == 405);
    assert(graphql_http_handle_state.AuthorizeCalls == 0 && graphql_http_handle_state.ResolverCalls == 0);
    assert(find(graphql_http_handle_method_buf, "HTTP/1.1 405 ") == 0);
    assert(find(graphql_http_handle_method_buf, "Allow: POST\r\n") >= 0);

    graphql_http_handle_state.AuthorizeCalls = 0;
    graphql_http_handle_state.ResolverCalls = 0;
    var graphql_http_handle_depth_buf: u8[>..] = [];
    var graphql_http_handle_depth_keep_alive = true;
    var graphql_http_handle_depth_stream = http::Stream { .. };
    var graphql_http_handle_depth_reply = http::Reply {
        buf:   graphql_http_handle_depth_buf, common: "", keep_alive: graphql_http_handle_depth_keep_alive,
        minor: 1, head: false, stream: graphql_http_handle_depth_stream, ..
    };
    assert(W2::GraphqlHTTPHandleRequest(
        graphql_http_request, "{\"query\":\"{ greet { count } }\"}", 0, 1, schema,
        graphql_http_handle_depth_reply, graphql_http_handle_state,
        graphql_http_handle_authorize, graphql_http_handle_resolver,
    ) == 400);
    assert(graphql_http_handle_state.AuthorizeCalls == 0 && graphql_http_handle_state.ResolverCalls == 0);
    assert(find(graphql_http_handle_depth_buf, "HTTP/1.1 400 ") == 0);
    assert(find(graphql_http_handle_depth_buf, "GraphQL query nesting is too deep") >= 0);

    var graphql_http_resolver_error_buf: u8[>..] = [];
    var graphql_http_resolver_error_keep_alive = true;
    var graphql_http_resolver_error_stream = http::Stream { .. };
    var graphql_http_resolver_error_reply = http::Reply {
        buf:   graphql_http_resolver_error_buf, common: "", keep_alive: graphql_http_resolver_error_keep_alive,
        minor: 1, head: false, stream: graphql_http_resolver_error_stream, ..
    };
    assert(W2::GraphqlHTTPExecuteAuthorizedRequest(
        graphql_http_request, graphql_http_execute_request, schema, graphql_http_resolver_error_reply,
    ) { req, decoded, source, nodes, operation_index, response_key, fields, variables, path, field_json, field_errors =>
        W2::GraphqlResolverStatus { ErrorMessage: "request context did not reach resolver", HasError: true }
    });
    assert(find(graphql_http_resolver_error_buf, "HTTP/1.1 200 ") == 0);
    let graphql_http_resolver_error_body_at = find(graphql_http_resolver_error_buf, "\r\n\r\n");
    assert(graphql_http_resolver_error_body_at >= 0);
    assert(find(graphql_http_resolver_error_buf[graphql_http_resolver_error_body_at + 4..], "\"message\":\"request context did not reach resolver\"") >= 0);
    assert(find(graphql_http_resolver_error_buf[graphql_http_resolver_error_body_at + 4..], "\"path\":[\"greet\"]") >= 0);

    var graphql_http_mutation_request = W2::GraphqlHTTPRequest {
        Query: "mutation Change { rename { name } }", VariablesJson: "{}", ..
    };
    var graphql_http_mutation_buf: u8[>..] = [];
    var graphql_http_mutation_keep_alive = true;
    var graphql_http_mutation_stream = http::Stream { .. };
    var graphql_http_mutation_reply = http::Reply {
        buf:   graphql_http_mutation_buf, common: "", keep_alive: graphql_http_mutation_keep_alive,
        minor: 1, head: false, stream: graphql_http_mutation_stream, ..
    };
    let graphql_http_mutation_ok = W2::GraphqlHTTPExecuteAuthorizedRequest(
        graphql_http_request, graphql_http_mutation_request, schema, graphql_http_mutation_reply,
    ) { req, decoded, source, nodes, operation_index, response_key, fields, variables, path, field_json, field_errors =>
        assert(response_key == "rename" && fields.len == 1);
        W2::GraphqlExecuteObjectFieldsWithMergedSelectionsAfterValidation(
            source, nodes, operation_index, fields, "renameOut", variables, path, field_json, field_errors,
        ) { child_source, child_nodes, child_key, child_fields, child_variables, child_path, child_json, child_errors =>
            assert(child_key == "name" && child_fields.len == 1);
            child_json.append("\"Ada\"");
            W2::GraphqlResolverStatus { ErrorMessage: "", HasError: false }
        }
    };
    assert(graphql_http_mutation_ok);
    let graphql_http_mutation_body_at = find(graphql_http_mutation_buf, "\r\n\r\n");
    assert(graphql_http_mutation_body_at >= 0);
    assert(graphql_http_mutation_buf[graphql_http_mutation_body_at + 4..] == "{\"data\":{\"rename\":{\"name\":\"Ada\"}}}");

    var graphql_http_invalid_exec_request = W2::GraphqlHTTPRequest { Query: "{ unknown }", VariablesJson: "{}", .. };
    var graphql_http_invalid_exec_buf: u8[>..] = [];
    var graphql_http_invalid_exec_keep_alive = true;
    var graphql_http_invalid_exec_stream = http::Stream { .. };
    var graphql_http_invalid_exec_reply = http::Reply {
        buf:   graphql_http_invalid_exec_buf, common: "", keep_alive: graphql_http_invalid_exec_keep_alive,
        minor: 1, head: false, stream: graphql_http_invalid_exec_stream, ..
    };
    var graphql_http_invalid_exec_calls = 0;
    assert(!W2::GraphqlHTTPExecuteAuthorizedRequest(
        graphql_http_request, graphql_http_invalid_exec_request, schema, graphql_http_invalid_exec_reply,
    ) { req, decoded, source, nodes, operation_index, response_key, fields, variables, path, field_json, field_errors =>
        graphql_http_invalid_exec_calls++;
        W2::GraphqlResolverStatus { ErrorMessage: "unexpected invalid operation resolver", HasError: true }
    });
    assert(graphql_http_invalid_exec_calls == 0);
    assert(find(graphql_http_invalid_exec_buf, "HTTP/1.1 200 ") == 0);
    let graphql_http_invalid_exec_body_at = find(graphql_http_invalid_exec_buf, "\r\n\r\n");
    assert(graphql_http_invalid_exec_body_at >= 0);
    assert(find(
        graphql_http_invalid_exec_buf[graphql_http_invalid_exec_body_at + 4..],
        "Cannot query field",
    ) >= 0);
    assert(find(graphql_http_invalid_exec_buf, "Cache-Control: no-store\r\n") >= 0);

    var graphql_http_denied_buf: u8[>..] = [];
    var graphql_http_denied_keep_alive = true;
    var graphql_http_denied_stream = http::Stream { .. };
    var graphql_http_denied_reply = http::Reply {
        buf:   graphql_http_denied_buf, common: "", keep_alive: graphql_http_denied_keep_alive,
        minor: 1, head: false, stream: graphql_http_denied_stream, ..
    };
    W2::GraphqlHTTPWriteErrorResponse(graphql_http_denied_reply, 403, "forbidden");
    assert(find(graphql_http_denied_buf, "HTTP/1.1 403 ") == 0);
    assert(find(graphql_http_denied_buf, "Cache-Control: no-store\r\n") >= 0);
    let graphql_http_denied_body_at = find(graphql_http_denied_buf, "\r\n\r\n");
    assert(graphql_http_denied_body_at >= 0);
    assert(graphql_http_denied_buf[graphql_http_denied_body_at + 4..] == "{\"errors\":[{\"message\":\"forbidden\"}]}");

    print("W2 GraphQL HTTP route handling, decoding/depth/auth/operation validation/execution/response boundaries, parser/input/field/variable/directive/ID precision validation, visitors, merged selections, and root/object/list execution: ok");
}
