package W2

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync/atomic"
	"testing"

	graphql "github.com/gql-go/graphql"
)

type graphqlHTTPTestContextKey struct{}

func newGraphqlHTTPTestSchema(t *testing.T, greetCalls, userCalls, mutationCalls *atomic.Int64) graphql.Schema {
	t.Helper()

	user := graphql.NewObject(graphql.ObjectConfig{
		Name: "User",
		Fields: graphql.Fields{
			"name":   &graphql.Field{Type: graphql.String},
			"userId": &graphql.Field{Type: graphql.ID},
		},
	})
	profileOut := graphql.NewObject(graphql.ObjectConfig{
		Name: "profileOut",
		Fields: graphql.Fields{
			"name":   &graphql.Field{Type: graphql.String},
			"userId": &graphql.Field{Type: graphql.ID},
		},
	})
	query := graphql.NewObject(graphql.ObjectConfig{
		Name: "Query",
		Fields: graphql.Fields{
			"greet": &graphql.Field{
				Type: graphql.String,
				Args: graphql.FieldConfigArgument{
					"name": &graphql.ArgumentConfig{Type: graphql.NewNonNull(graphql.String)},
				},
				Resolve: func(p graphql.ResolveParams) (any, error) {
					greetCalls.Add(1)
					if p.Context.Value(graphqlHTTPTestContextKey{}) != "caller" {
						return nil, errors.New("request context did not reach resolver")
					}
					return "Hello, " + p.Args["name"].(string), nil
				},
			},
			"profile": &graphql.Field{
				Type: profileOut,
				Args: graphql.FieldConfigArgument{
					"limit":    &graphql.ArgumentConfig{Type: graphql.NewNonNull(graphql.Int)},
					"limits":   &graphql.ArgumentConfig{Type: graphql.Int},
					"limiting": &graphql.ArgumentConfig{Type: graphql.Int},
					"name":     &graphql.ArgumentConfig{Type: graphql.String},
				},
				Resolve: func(graphql.ResolveParams) (any, error) {
					return map[string]any{"name": "Ada", "userId": "profile-1"}, nil
				},
			},
			"echoInt": &graphql.Field{
				Type: graphql.Int,
				Args: graphql.FieldConfigArgument{
					"value": &graphql.ArgumentConfig{Type: graphql.NewNonNull(graphql.Int)},
				},
				Resolve: func(p graphql.ResolveParams) (any, error) {
					return p.Args["value"], nil
				},
			},
			"echoID": &graphql.Field{
				Type: graphql.ID,
				Args: graphql.FieldConfigArgument{
					"value": &graphql.ArgumentConfig{Type: graphql.NewNonNull(graphql.ID)},
				},
				Resolve: func(p graphql.ResolveParams) (any, error) {
					return p.Args["value"], nil
				},
			},
			"echoFloat": &graphql.Field{
				Type: graphql.Float,
				Args: graphql.FieldConfigArgument{
					"value": &graphql.ArgumentConfig{Type: graphql.NewNonNull(graphql.Float)},
				},
				Resolve: func(p graphql.ResolveParams) (any, error) {
					return p.Args["value"], nil
				},
			},
			"user": &graphql.Field{
				Type: user,
				Resolve: func(graphql.ResolveParams) (any, error) {
					if userCalls != nil {
						userCalls.Add(1)
					}
					return map[string]any{"name": "Ada", "userId": "user-42"}, nil
				},
			},
		},
	})
	mutation := graphql.NewObject(graphql.ObjectConfig{
		Name: "Mutation",
		Fields: graphql.Fields{
			"increment": &graphql.Field{
				Type: graphql.Int,
				Resolve: func(graphql.ResolveParams) (any, error) {
					return mutationCalls.Add(1), nil
				},
			},
		},
	})
	schema, err := graphql.NewSchema(graphql.SchemaConfig{Query: query, Mutation: mutation})
	if err != nil {
		t.Fatalf("build test GraphQL schema: %v", err)
	}
	return schema
}

func postGraphqlRequest(handler http.Handler, body string, ctx context.Context) *httptest.ResponseRecorder {
	request := httptest.NewRequest(http.MethodPost, "/graphql", strings.NewReader(body))
	request.Header.Set("Content-Type", "application/json")
	if ctx != nil {
		request = request.WithContext(ctx)
	}
	response := httptest.NewRecorder()
	handler.ServeHTTP(response, request)
	return response
}

func decodeGraphqlResponse(t *testing.T, response *httptest.ResponseRecorder) map[string]any {
	t.Helper()
	var payload map[string]any
	decoder := json.NewDecoder(response.Body)
	decoder.UseNumber()
	if err := decoder.Decode(&payload); err != nil {
		t.Fatalf("decode GraphQL response: %v; body=%q", err, response.Body.String())
	}
	return payload
}

func TestNewGraphqlHTTPHandlerRequiresSchemaAndAuthorization(t *testing.T) {
	if _, err := NewGraphqlHTTPHandler(GraphqlHTTPHandlerOptions{}); err == nil {
		t.Fatal("expected an empty schema to be rejected")
	}

	var greets, mutations atomic.Int64
	schema := newGraphqlHTTPTestSchema(t, &greets, nil, &mutations)
	if _, err := NewGraphqlHTTPHandler(GraphqlHTTPHandlerOptions{Schema: schema}); err == nil {
		t.Fatal("expected a missing authorization hook to be rejected")
	}
}

func TestGraphqlHTTPHandlerParsesValidatesExecutesAndPropagatesContext(t *testing.T) {
	var greets, mutations atomic.Int64
	var users atomic.Int64
	schema := newGraphqlHTTPTestSchema(t, &greets, &users, &mutations)
	authorizeCalls := 0
	handler, err := NewGraphqlHTTPHandler(GraphqlHTTPHandlerOptions{
		Schema: schema,
		Authorize: func(ctx context.Context, request GraphqlRequest) error {
			authorizeCalls++
			if ctx.Value(graphqlHTTPTestContextKey{}) != "caller" {
				t.Error("authorization hook did not receive request context")
			}
			if authorizeCalls == 1 && request.OperationName != "Greeting" {
				t.Errorf("operation name = %q, want Greeting", request.OperationName)
			}
			return nil
		},
	})
	if err != nil {
		t.Fatalf("NewGraphqlHTTPHandler: %v", err)
	}

	ctx := context.WithValue(context.Background(), graphqlHTTPTestContextKey{}, "caller")
	response := postGraphqlRequest(handler, `{"query":"query Greeting($name: String!) { greet(name: $name) }","operationName":"Greeting","variables":{"name":"Ada"}}`, ctx)
	if response.Code != http.StatusOK {
		t.Fatalf("query status = %d, want 200; body=%q", response.Code, response.Body.String())
	}
	if got := decodeGraphqlResponse(t, response)["data"].(map[string]any)["greet"]; got != "Hello, Ada" {
		t.Fatalf("query data.greet = %#v, want Hello, Ada", got)
	}
	response = postGraphqlRequest(handler, `{"query":"{ ... on Query { profile: user { ... on User { name } } } ... on Query { profile: user { ... on User { userId } } } }"}`, ctx)
	if response.Code != http.StatusOK {
		t.Fatalf("merged query status = %d, want 200; body=%q", response.Code, response.Body.String())
	}
	userData := decodeGraphqlResponse(t, response)["data"].(map[string]any)["profile"].(map[string]any)
	if userData["name"] != "Ada" || userData["userId"] != "user-42" {
		t.Fatalf("merged query data.profile = %#v, want both name and userId", userData)
	}
	if users.Load() != 1 {
		t.Fatalf("merged user resolver calls = %d, want 1", users.Load())
	}
	if authorizeCalls != 2 {
		t.Fatalf("authorization calls = %d, want 2", authorizeCalls)
	}

	response = postGraphqlRequest(handler, `{"query":"mutation { increment }"}`, ctx)
	if response.Code != http.StatusOK {
		t.Fatalf("mutation status = %d, want 200; body=%q", response.Code, response.Body.String())
	}
	if got := decodeGraphqlResponse(t, response)["data"].(map[string]any)["increment"]; got != json.Number("1") {
		t.Fatalf("mutation data.increment = %#v, want 1", got)
	}
	if mutations.Load() != 1 {
		t.Fatalf("mutation resolver calls = %d, want 1", mutations.Load())
	}

	response = postGraphqlRequest(handler, `{"query":"query Number($value: Int!) { echoInt(value: $value) }","variables":{"value":42}}`, ctx)
	if got := decodeGraphqlResponse(t, response)["data"].(map[string]any)["echoInt"]; got != json.Number("42") {
		t.Fatalf("integer variable result = %#v, want 42", got)
	}
	response = postGraphqlRequest(handler, `{"query":"query Identifier($value: ID!) { echoID(value: $value) }","variables":{"value":18446744073709551615}}`, ctx)
	if got := decodeGraphqlResponse(t, response)["data"].(map[string]any)["echoID"]; got != "18446744073709551615" {
		t.Fatalf("large ID variable result = %#v, want decimal string without precision loss", got)
	}
}

func TestGraphqlHTTPHandlerRejectsParseAndValidationErrorsBeforeResolvers(t *testing.T) {
	var greets, mutations atomic.Int64
	schema := newGraphqlHTTPTestSchema(t, &greets, nil, &mutations)
	handler, err := NewGraphqlHTTPHandler(GraphqlHTTPHandlerOptions{
		Schema: schema,
		Authorize: func(context.Context, GraphqlRequest) error {
			return nil
		},
	})
	if err != nil {
		t.Fatalf("NewGraphqlHTTPHandler: %v", err)
	}

	for _, query := range []string{`{ greet(`, `{ greet(name: "Ada") missing }`} {
		response := postGraphqlRequest(handler, `{"query":`+mustJSONString(t, query)+`}`, nil)
		if response.Code != http.StatusOK {
			t.Fatalf("GraphQL error status = %d, want 200; body=%q", response.Code, response.Body.String())
		}
		payload := decodeGraphqlResponse(t, response)
		if payload["errors"] == nil {
			t.Fatalf("query %q returned no GraphQL errors: %#v", query, payload)
		}
	}
	if mutations.Load() != 0 {
		t.Fatalf("mutation resolver calls = %d, want 0", mutations.Load())
	}
	if greets.Load() != 0 {
		t.Fatalf("greet resolver calls = %d, want 0 for parse/validation failures", greets.Load())
	}
}

func TestGraphqlHTTPHandlerDiagnosticCompatibility(t *testing.T) {
	var greets, mutations atomic.Int64
	schema := newGraphqlHTTPTestSchema(t, &greets, nil, &mutations)
	handler, err := NewGraphqlHTTPHandler(GraphqlHTTPHandlerOptions{
		Schema: schema,
		Authorize: func(context.Context, GraphqlRequest) error {
			return nil
		},
	})
	if err != nil {
		t.Fatalf("NewGraphqlHTTPHandler: %v", err)
	}

	cases := []struct {
		name          string
		query         string
		operationName string
		variables     map[string]any
		want          string
	}{
		{name: "syntax", query: `{ greet(`, want: "Syntax Error GraphQL request (1:9) Expected Name, found EOF\n\n1: { greet(\n           ^\n"},
		{name: "operation selection", query: `query First { user { name } } query Second { user { name } }`, want: "Must provide operation name if query contains multiple operations."},
		{name: "duplicate operation names without selection", query: `query Same { profile(limit: 1) { name } } query Same { profile(limit: 1) { name } }`, want: `There can only be one operation named "Same".`},
		{name: "duplicate selected operation name", operationName: "Same", query: `query Same { profile(limit: 1) { name } } query Same { profile(limit: 1) { name } }`, want: `There can only be one operation named "Same".`},
		{name: "duplicate fragment names without selection", query: `query Good { ...Same } fragment Same on Query { profile(limit: 1) { name } } fragment Same on Query { profile(limit: 1) { name } }`, want: `There can only be one fragment named "Same".`},
		{name: "duplicate unreferenced fragment names with selection", operationName: "Good", query: `query Good { profile(limit: 1) { name } } fragment Same on Query { profile(limit: 1) { name } } fragment Same on Query { profile(limit: 1) { name } }`, want: `There can only be one fragment named "Same".`},
		{name: "impossible named fragment spread", query: `{ profile(limit: 1) { ...RootFields } } fragment RootFields on Query { __typename }`, want: `Fragment "RootFields" cannot be spread here as objects of type "profileOut" can never be of type "Query".`},
		{name: "impossible named fragment spread at query root", query: `{ ...ProfileData } fragment ProfileData on profileOut { profile(limit: 1) { name } }`, want: `Fragment "ProfileData" cannot be spread here as objects of type "Query" can never be of type "profileOut".`},
		{name: "impossible named fragment spread with multiple root fields", query: `{ profile(limit: 1) { name } ...ProfileData } fragment ProfileData on profileOut { name }`, want: `Fragment "ProfileData" cannot be spread here as objects of type "Query" can never be of type "profileOut".`},
		{name: "impossible named fragment spread through a matching fragment", query: `{ ...RootFields } fragment RootFields on Query { ...ProfileData } fragment ProfileData on profileOut { name }`, want: `Fragment "ProfileData" cannot be spread here as objects of type "Query" can never be of type "profileOut".`},
		{name: "impossible fragment spread before unknown field", query: `{ ...ProfileData missing } fragment ProfileData on profileOut { name }`, want: `Fragment "ProfileData" cannot be spread here as objects of type "Query" can never be of type "profileOut".`},
		{name: "unknown field before impossible fragment spread", query: `{ missing ...ProfileData } fragment ProfileData on profileOut { name }`, want: `Cannot query field "missing" on type "Query".`},
		{name: "unknown argument before nested impossible fragment spread", query: `{ profile(mystery: 1) { ...RootFields } } fragment RootFields on Query { __typename }`, want: `Unknown argument "mystery" on field "profile" of type "Query".`},
		{name: "unknown nested field before impossible fragment spread", query: `{ profile(limit: 1) { missing ...RootFields } } fragment RootFields on Query { __typename }`, want: `Cannot query field "missing" on type "profileOut".`},
		{name: "nested impossible fragment spread before unknown field", query: `{ profile(limit: 1) { ...RootFields missing } } fragment RootFields on Query { __typename }`, want: `Fragment "RootFields" cannot be spread here as objects of type "profileOut" can never be of type "Query".`},
		{name: "unknown argument before later impossible fragment spread", query: `{ profile(mystery: 1) { name } ...ProfileData } fragment ProfileData on profileOut { name }`, want: `Unknown argument "mystery" on field "profile" of type "Query".`},
		{name: "impossible fragment spread before later unknown argument", query: `{ ...ProfileData profile(mystery: 1) { name } } fragment ProfileData on profileOut { name }`, want: `Fragment "ProfileData" cannot be spread here as objects of type "Query" can never be of type "profileOut".`},
		{name: "invalid directive before impossible fragment spread", query: `{ profile(limit: 1) @include(if: 1) { name } ...ProfileData } fragment ProfileData on profileOut { name }`, want: "Argument \"if\" has invalid value 1.\nExpected type \"Boolean\", found 1."},
		{name: "impossible fragment spread before invalid directive", query: `{ ...ProfileData profile(limit: 1) @include(if: 1) { name } } fragment ProfileData on profileOut { name }`, want: `Fragment "ProfileData" cannot be spread here as objects of type "Query" can never be of type "profileOut".`},
		{name: "unknown argument before later invalid directive", query: `{ first: profile(mystery: 1) { name } second: profile(limit: 1) @include(if: 1) { name } }`, want: `Unknown argument "mystery" on field "profile" of type "Query".`},
		{name: "invalid directive before later unknown argument", query: `{ first: profile(limit: 1) @include(if: 1) { name } second: profile(mystery: 1) { name } }`, want: "Argument \"if\" has invalid value 1.\nExpected type \"Boolean\", found 1."},
		{name: "unknown argument before later invalid directive in unselected operation", operationName: "Good", query: `query Good { profile(limit: 1) { name } } query Bad { first: profile(mystery: 1) { name } second: profile(limit: 1) @include(if: 1) { name } }`, want: `Unknown argument "mystery" on field "profile" of type "Query".`},
		{name: "invalid directive before later unknown argument in unselected operation", operationName: "Good", query: `query Good { profile(limit: 1) { name } } query Bad { first: profile(limit: 1) @include(if: 1) { name } second: profile(mystery: 1) { name } }`, want: "Argument \"if\" has invalid value 1.\nExpected type \"Boolean\", found 1."},
		{name: "fragment spread before invalid directive in unselected operation", operationName: "Good", query: `query Good { profile(limit: 1) { name } } query Bad { ...ProfileData profile(limit: 1) @include(if: 1) { name } } fragment ProfileData on profileOut { name }`, want: `Fragment "ProfileData" cannot be spread here as objects of type "Query" can never be of type "profileOut".`},
		{name: "invalid directive before fragment spread in unselected operation", operationName: "Good", query: `query Good { profile(limit: 1) { name } } query Bad { profile(limit: 1) @include(if: 1) { name } ...ProfileData } fragment ProfileData on profileOut { name }`, want: "Argument \"if\" has invalid value 1.\nExpected type \"Boolean\", found 1."},
		{name: "impossible inline fragment spread", query: `{ profile(limit: 1) { ... on Query { __typename } } }`, want: `Fragment cannot be spread here as objects of type "profileOut" can never be of type "Query".`},
		{name: "impossible fragment spread in unselected operation", operationName: "Good", query: `query Good { profile(limit: 1) { name } } query Bad { ...ProfileData } fragment ProfileData on profileOut { name }`, want: `Fragment "ProfileData" cannot be spread here as objects of type "Query" can never be of type "profileOut".`},
		{name: "undefined variable", query: `query Greeting { greet(name: $name) }`, want: `Variable "$name" is not defined by operation "Greeting".`},
		{name: "undefined variable in anonymous operation", query: `{ greet(name: $name) }`, want: `Variable "$name" is not defined.`},
		{name: "undefined variable in referenced fragment", query: `query Greeting { ...GreetingFragment } fragment GreetingFragment on Query { greet(name: $name) }`, want: `Variable "$name" is not defined by operation "Greeting".`},
		{name: "unused variable", query: `query Greeting($unused: String) { profile(limit: 1) { name } }`, want: `Variable "$unused" is never used in operation "Greeting".`},
		{name: "unused variable in anonymous operation", query: `query ($unused: String) { profile(limit: 1) { name } }`, want: `Variable "$unused" is never used.`},
		{name: "unused variable despite referenced fragment", query: `query Greeting($limit: Int = 1, $unused: String) { ...GreetingFragment } fragment GreetingFragment on Query { profile(limit: $limit) { name } }`, want: `Variable "$unused" is never used in operation "Greeting".`},
		{name: "unused fragment", query: `query { profile(limit: 1) { name } } fragment Unused on Query { greet(name: "Ada") }`, want: `Fragment "Unused" is never used.`},
		{name: "invalid unselected operation", operationName: "Good", query: `query Good { profile(limit: 1) { name } } query Bad { missing }`, want: `Cannot query field "missing" on type "Query".`},
		{name: "invalid field in unreferenced fragment", query: `query { profile(limit: 1) { name } } fragment Unused on Query { missing }`, want: `Cannot query field "missing" on type "Query".`},
		{name: "invalid nested field in unreferenced fragment", query: `query { profile(limit: 1) { name } } fragment Unused on Query { profile(limit: 1) { missing } }`, want: `Cannot query field "missing" on type "profileOut".`},
		{name: "invalid model field in unreferenced fragment", query: `query { profile(limit: 1) { name } } fragment Unused on profileOut { missing }`, want: `Cannot query field "missing" on type "profileOut".`},
		{name: "invalid directive variable type in unselected operation", operationName: "Good", query: `query Good { profile(limit: 1) { name } } query Bad($flag: String) { profile(limit: 1) @skip(if: $flag) { name } }`, want: `Variable "$flag" of type "String" used in position expecting type "Boolean!".`},
		{name: "undefined variable in unselected operation", operationName: "Good", query: `query Good { profile(limit: 1) { name } } query Bad { profile(limit: 1, name: $missing) { name } }`, want: `Variable "$missing" is not defined by operation "Bad".`},
		{name: "unused variable in unselected operation", operationName: "Good", query: `query Good { profile(limit: 1) { name } } query Bad($unused: String) { profile(limit: 1) { name } }`, want: `Variable "$unused" is never used in operation "Bad".`},
		{name: "invalid variable type in unselected operation", operationName: "Good", query: `query Good { profile(limit: 1) { name } } query Bad($name: Int) { profile(limit: 1, name: $name) { name } }`, want: `Variable "$name" of type "Int" used in position expecting type "String".`},
		{name: "duplicate variable definition in unselected operation", operationName: "Good", query: `query Good { profile(limit: 1) { name } } query Bad($name: String, $name: Int) { profile(limit: 1, name: $name) { name } }`, want: `There can only be one variable named "name".`},
		{name: "duplicate variable definition in selected operation", query: `query Bad($name: String, $name: Int) { profile(limit: 1, name: $name) { name } }`, want: `There can only be one variable named "name".`},
		{name: "missing directive argument in unselected operation", operationName: "Good", query: `query Good { profile(limit: 1) { name } } query Bad { profile(limit: 1) @skip { name } }`, want: `Directive "@skip" argument "if" of type "Boolean!" is required but not provided.`},
		{name: "duplicate directive argument in unselected operation", operationName: "Good", query: `query Good { profile(limit: 1) { name } } query Bad { profile(limit: 1) @skip(if: true, if: false) { name } }`, want: `There can be only one argument named "if".`},
		{name: "unknown directive argument in unselected operation", operationName: "Good", query: `query Good { profile(limit: 1) { name } } query Bad { profile(limit: 1) @skip(if: true, unless: true) { name } }`, want: `Unknown argument "unless" on directive "@skip".`},
		{name: "invalid directive literal in unselected operation", operationName: "Good", query: `query Good { profile(limit: 1) { name } } query Bad { profile(limit: 1) @skip(if: 1) { name } }`, want: "Argument \"if\" has invalid value 1.\nExpected type \"Boolean\", found 1."},
		{name: "missing directive argument in unselected operation fragment", operationName: "Good", query: `query Good { profile(limit: 1) { name } } query Bad { ...BadSkip } fragment BadSkip on Query { profile(limit: 1) @skip { name } }`, want: `Directive "@skip" argument "if" of type "Boolean!" is required but not provided.`},
		{name: "duplicate directive argument in unselected operation fragment", operationName: "Good", query: `query Good { profile(limit: 1) { name } } query Bad { ...BadSkip } fragment BadSkip on Query { profile(limit: 1) @skip(if: true, if: false) { name } }`, want: `There can be only one argument named "if".`},
		{name: "unknown directive argument in unselected operation fragment", operationName: "Good", query: `query Good { profile(limit: 1) { name } } query Bad { ...BadSkip } fragment BadSkip on Query { profile(limit: 1) @skip(if: true, unless: true) { name } }`, want: `Unknown argument "unless" on directive "@skip".`},
		{name: "invalid directive literal in unselected operation fragment", operationName: "Good", query: `query Good { profile(limit: 1) { name } } query Bad { ...BadSkip } fragment BadSkip on Query { profile(limit: 1) @skip(if: 1) { name } }`, want: "Argument \"if\" has invalid value 1.\nExpected type \"Boolean\", found 1."},
		{name: "invalid directive variable type in unselected operation fragment", operationName: "Good", query: `query Good { profile(limit: 1) { name } } query Bad($flag: String) { ...BadSkip } fragment BadSkip on Query { profile(limit: 1) @skip(if: $flag) { name } }`, want: `Variable "$flag" of type "String" used in position expecting type "Boolean!".`},
		{name: "unknown field", query: `{ missing }`, want: `Cannot query field "missing" on type "Query".`},
		{name: "input value", query: `{ greet(name: 5) }`, want: "Argument \"name\" has invalid value 5.\nExpected type \"String\", found 5."},
		{name: "variable value", query: `query Greeting($name: String!) { greet(name: $name) }`, variables: map[string]any{}, want: `Variable "$name" of required type "String!" was not provided.`},
		{name: "invalid variable value type", query: `query Profile($limit: Int!) { profile(limit: $limit) { name } }`, variables: map[string]any{"limit": "no"}, want: "Variable \"$limit\" got invalid value \"no\".\nExpected type \"Int\", found \"no\"."},
		{name: "unknown argument", query: `{ profile(mystery: "Ada") { name } }`, want: `Unknown argument "mystery" on field "profile" of type "Query".`},
		{name: "unknown argument single suggestion", query: `{ profile(nam: "Ada") { name } }`, want: `Unknown argument "nam" on field "profile" of type "Query". Did you mean "name"?`},
		{name: "object selection shape", query: `{ profile(limit: 1) }`, want: `Field "profile" of type "profileOut" must have a sub selection.`},
		{name: "directive value", query: `{ user @include(if: 1) { name } }`, want: "Argument \"if\" has invalid value 1.\nExpected type \"Boolean\", found 1."},
		{name: "unknown include directive argument with suggestion", query: `{ greet(name: "Ada") @include(if: true, iff: true) }`, want: `Unknown argument "iff" on directive "@include". Did you mean "if"?`},
		{name: "unknown skip directive argument", query: `{ greet(name: "Ada") @skip(if: true, unless: true) }`, want: `Unknown argument "unless" on directive "@skip".`},
		{name: "unknown include directive argument in referenced fragment", query: `query { ...BadInclude } fragment BadInclude on Query { profile(limit: 1) @include(if: true, iff: true) { name } }`, want: `Unknown argument "iff" on directive "@include". Did you mean "if"?`},
		{name: "unknown skip directive argument in referenced fragment", query: `query { ...BadSkip } fragment BadSkip on Query { profile(limit: 1) @skip(if: true, unless: true) { name } }`, want: `Unknown argument "unless" on directive "@skip".`},
		{name: "invalid include directive literal in referenced fragment", query: `query { ...BadIncludeValue } fragment BadIncludeValue on Query { profile(limit: 1) @include(if: 1) { name } }`, want: "Argument \"if\" has invalid value 1.\nExpected type \"Boolean\", found 1."},
		{name: "invalid skip directive literal in referenced fragment", query: `query { ...BadSkipValue } fragment BadSkipValue on Query { profile(limit: 1) @skip(if: "no") { name } }`, want: "Argument \"if\" has invalid value \"no\".\nExpected type \"Boolean\", found \"no\"."},
		{name: "invalid directive variable type in referenced fragment", query: `query BadVariable($flag: String) { ...BadVariableFragment } fragment BadVariableFragment on Query { profile(limit: 1) @skip(if: $flag) { name } }`, want: `Variable "$flag" of type "String" used in position expecting type "Boolean!".`},
		{name: "unknown directive", query: `{ profile(limit: 1) @unknown { name } }`, want: `Unknown directive "unknown".`},
		{name: "unknown directive in referenced fragment", query: `query { ...UnknownProfile } fragment UnknownProfile on Query { profile(limit: 1) @unknown { name } }`, want: `Unknown directive "unknown".`},
		{name: "include directive on operation", query: `query @include(if: true) { profile(limit: 1) { name } }`, want: `Directive "include" may not be used on QUERY.`},
		{name: "deprecated directive on field", query: `{ profile(limit: 1) @deprecated { name } }`, want: `Directive "deprecated" may not be used on FIELD.`},
		{name: "include directive on fragment definition", query: `query { ...ProfileData } fragment ProfileData on Query @include(if: true) { profile(limit: 1) { name } }`, want: `Directive "include" may not be used on FRAGMENT_DEFINITION.`},
		{name: "missing include directive argument", query: `{ profile(limit: 1) @include { name } }`, want: `Directive "@include" argument "if" of type "Boolean!" is required but not provided.`},
		{name: "duplicate skip directive argument", query: `{ profile(limit: 1) @skip(if: true, if: false) { name } }`, want: `There can be only one argument named "if".`},
		{name: "missing skip argument in referenced fragment", query: `query { ...NoCondition } fragment NoCondition on Query { profile(limit: 1) @skip { name } }`, want: `Directive "@skip" argument "if" of type "Boolean!" is required but not provided.`},
		{name: "duplicate include argument in referenced fragment", query: `query { ...RepeatedCondition } fragment RepeatedCondition on Query { profile(limit: 1) @include(if: true, if: false) { name } }`, want: `There can be only one argument named "if".`},
		{name: "resolver", query: `query Greeting($name: String!) { greet(name: $name) }`, variables: map[string]any{"name": "Ada"}, want: "request context did not reach resolver"},
	}
	for _, test := range cases {
		t.Run(test.name, func(t *testing.T) {
			body := `{"query":` + mustJSONString(t, test.query)
			if test.operationName != "" {
				body += `,"operationName":` + mustJSONString(t, test.operationName)
			}
			if test.variables != nil {
				variables, err := json.Marshal(test.variables)
				if err != nil {
					t.Fatalf("encode variables: %v", err)
				}
				body += `,"variables":` + string(variables)
			}
			body += `}`
			response := postGraphqlRequest(handler, body, nil)
			if response.Code != http.StatusOK {
				t.Fatalf("status = %d, want 200; body=%q", response.Code, response.Body.String())
			}
			if got := response.Header().Get("Cache-Control"); got != "no-store" {
				t.Fatalf("Cache-Control = %q, want no-store", got)
			}
			payload := decodeGraphqlResponse(t, response)
			errors, ok := payload["errors"].([]any)
			if !ok || len(errors) == 0 {
				t.Fatalf("response has no GraphQL errors: %#v", payload)
			}
			got, ok := errors[0].(map[string]any)["message"].(string)
			if !ok || got != test.want {
				t.Fatalf("message = %q, want %q; body=%q", got, test.want, response.Body.String())
			}
		})
	}
}

func TestGraphqlHTTPHandlerRepeatedDirectiveCompatibility(t *testing.T) {
	var greets atomic.Int64
	schema := newGraphqlHTTPTestSchema(t, &greets, nil, nil)
	handler, err := NewGraphqlHTTPHandler(GraphqlHTTPHandlerOptions{
		Schema: schema,
		Authorize: func(context.Context, GraphqlRequest) error {
			return nil
		},
	})
	if err != nil {
		t.Fatalf("NewGraphqlHTTPHandler: %v", err)
	}
	ctx := context.WithValue(context.Background(), graphqlHTTPTestContextKey{}, "caller")
	cases := []struct {
		name         string
		query        string
		wantIncluded bool
	}{
		{name: "include last true", query: `{ greet(name: "Ada") @include(if: false) @include(if: true) }`, wantIncluded: true},
		{name: "include last false", query: `{ greet(name: "Ada") @include(if: true) @include(if: false) }`},
		{name: "skip last false", query: `{ greet(name: "Ada") @skip(if: true) @skip(if: false) }`, wantIncluded: true},
		{name: "skip last true", query: `{ greet(name: "Ada") @skip(if: false) @skip(if: true) }`},
		{name: "directive repeated in fragment", query: `query { ...Repeat } fragment Repeat on Query { greet(name: "Ada") @skip(if: true) @skip(if: false) }`, wantIncluded: true},
	}
	for _, test := range cases {
		t.Run(test.name, func(t *testing.T) {
			greets.Store(0)
			response := postGraphqlRequest(handler, `{"query":`+mustJSONString(t, test.query)+`}`, ctx)
			if response.Code != http.StatusOK {
				t.Fatalf("status = %d, want 200; body=%q", response.Code, response.Body.String())
			}
			payload := decodeGraphqlResponse(t, response)
			if payload["errors"] != nil {
				t.Fatalf("response has GraphQL errors: %#v", payload)
			}
			data, ok := payload["data"].(map[string]any)
			if !ok {
				t.Fatalf("data = %#v, want object", payload["data"])
			}
			got, included := data["greet"]
			if included != test.wantIncluded {
				t.Fatalf("greet included = %t, want %t; body=%q", included, test.wantIncluded, response.Body.String())
			}
			if test.wantIncluded && got != "Hello, Ada" {
				t.Fatalf("data.greet = %#v, want Hello, Ada", got)
			}
			wantCalls := int64(0)
			if test.wantIncluded {
				wantCalls = 1
			}
			if calls := greets.Load(); calls != wantCalls {
				t.Fatalf("resolver calls = %d, want %d", calls, wantCalls)
			}
		})
	}
}

func TestGraphqlHTTPHandlerBooleanVariableCoercion(t *testing.T) {
	var greets, mutations atomic.Int64
	schema := newGraphqlHTTPTestSchema(t, &greets, nil, &mutations)
	handler, err := NewGraphqlHTTPHandler(GraphqlHTTPHandlerOptions{
		Schema: schema,
		Authorize: func(context.Context, GraphqlRequest) error {
			return nil
		},
	})
	if err != nil {
		t.Fatalf("NewGraphqlHTTPHandler: %v", err)
	}

	cases := []struct {
		name   string
		value  any
		truthy bool
	}{
		{name: "false boolean", value: false, truthy: false},
		{name: "true boolean", value: true, truthy: true},
		{name: "empty string", value: "", truthy: false},
		{name: "false string", value: "false", truthy: false},
		{name: "other string", value: "no", truthy: true},
		{name: "case-sensitive string", value: "False", truthy: true},
		{name: "zero number", value: float64(0), truthy: false},
		{name: "nonzero number", value: float64(2), truthy: true},
		{name: "empty object", value: map[string]any{}, truthy: false},
		{name: "empty array", value: []any{}, truthy: false},
	}
	for _, directive := range []struct {
		name    string
		include bool
	}{{name: "include", include: true}, {name: "skip", include: false}} {
		for _, test := range cases {
			t.Run(directive.name+"/"+test.name, func(t *testing.T) {
				query := "query Gate($condition: Boolean!) { profile(limit: 1) @" + directive.name + "(if: $condition) { name } }"
				body, err := json.Marshal(map[string]any{
					"query":     query,
					"variables": map[string]any{"condition": test.value},
				})
				if err != nil {
					t.Fatalf("marshal request: %v", err)
				}
				response := postGraphqlRequest(handler, string(body), nil)
				if response.Code != http.StatusOK {
					t.Fatalf("status = %d, want 200; body=%q", response.Code, response.Body.String())
				}
				payload := decodeGraphqlResponse(t, response)
				if errors, ok := payload["errors"].([]any); ok && len(errors) > 0 {
					t.Fatalf("unexpected GraphQL errors: %#v", errors)
				}
				data, ok := payload["data"].(map[string]any)
				if !ok {
					t.Fatalf("data = %#v, want object", payload["data"])
				}
				_, present := data["profile"]
				wantPresent := test.truthy == directive.include
				if present != wantPresent {
					t.Fatalf("profile present = %t, want %t; body=%q", present, wantPresent, response.Body.String())
				}
			})
		}
	}
}

func TestGraphqlHTTPHandlerScalarVariableCoercion(t *testing.T) {
	var greets, mutations atomic.Int64
	schema := newGraphqlHTTPTestSchema(t, &greets, nil, &mutations)
	handler, err := NewGraphqlHTTPHandler(GraphqlHTTPHandlerOptions{
		Schema: schema,
		Authorize: func(context.Context, GraphqlRequest) error {
			return nil
		},
	})
	if err != nil {
		t.Fatalf("NewGraphqlHTTPHandler: %v", err)
	}

	cases := []struct {
		name  string
		query string
		value any
		want  any
	}{
		{name: "string from boolean", query: `query Coerce($value: String!) { greet(name: $value) }`, value: true, want: "Hello, true"},
		{name: "string from number", query: `query Coerce($value: String!) { greet(name: $value) }`, value: 7, want: "Hello, 7"},
		{name: "string from array", query: `query Coerce($value: String!) { greet(name: $value) }`, value: []any{"a", 2}, want: "Hello, [a 2]"},
		{name: "string from object", query: `query Coerce($value: String!) { greet(name: $value) }`, value: map[string]any{"key": "value"}, want: "Hello, map[key:value]"},
		{name: "int from boolean", query: `query Coerce($value: Int!) { echoInt(value: $value) }`, value: true, want: json.Number("1")},
		{name: "int from fractional number", query: `query Coerce($value: Int!) { echoInt(value: $value) }`, value: 2.5, want: json.Number("2")},
		{name: "int from fractional string", query: `query Coerce($value: Int!) { echoInt(value: $value) }`, value: "2.5", want: json.Number("2")},
		{name: "float from boolean", query: `query Coerce($value: Float!) { echoFloat(value: $value) }`, value: true, want: json.Number("1")},
		{name: "float from numeric string", query: `query Coerce($value: Float!) { echoFloat(value: $value) }`, value: "2.5", want: json.Number("2.5")},
		{name: "id from boolean", query: `query Coerce($value: ID!) { echoID(value: $value) }`, value: true, want: "true"},
		{name: "id from number", query: `query Coerce($value: ID!) { echoID(value: $value) }`, value: 2.5, want: "2.5"},
		{name: "id from large number", query: `query Coerce($value: ID!) { echoID(value: $value) }`, value: 1e20, want: "1e+20"},
		{name: "id from object", query: `query Coerce($value: ID!) { echoID(value: $value) }`, value: map[string]any{"key": "value"}, want: "map[key:value]"},
	}
	for _, test := range cases {
		t.Run(test.name, func(t *testing.T) {
			body, err := json.Marshal(map[string]any{
				"query":     test.query,
				"variables": map[string]any{"value": test.value},
			})
			if err != nil {
				t.Fatalf("marshal request: %v", err)
			}
			ctx := context.WithValue(context.Background(), graphqlHTTPTestContextKey{}, "caller")
			response := postGraphqlRequest(handler, string(body), ctx)
			if response.Code != http.StatusOK {
				t.Fatalf("status = %d, want 200; body=%q", response.Code, response.Body.String())
			}
			payload := decodeGraphqlResponse(t, response)
			if errors, ok := payload["errors"].([]any); ok && len(errors) > 0 {
				t.Fatalf("unexpected GraphQL errors: %#v", errors)
			}
			data, ok := payload["data"].(map[string]any)
			if !ok || len(data) != 1 {
				t.Fatalf("data = %#v, want one field", payload["data"])
			}
			for _, got := range data {
				if got != test.want {
					t.Fatalf("coerced value = %#v, want %#v; body=%q", got, test.want, response.Body.String())
				}
			}
		})
	}
}

func TestGraphqlHTTPHandlerBlocksUnauthorizedRequestsBeforeResolvers(t *testing.T) {
	var greets, mutations atomic.Int64
	schema := newGraphqlHTTPTestSchema(t, &greets, nil, &mutations)
	handler, err := NewGraphqlHTTPHandler(GraphqlHTTPHandlerOptions{
		Schema: schema,
		Authorize: func(context.Context, GraphqlRequest) error {
			return errors.New("sensitive authorization detail")
		},
	})
	if err != nil {
		t.Fatalf("NewGraphqlHTTPHandler: %v", err)
	}

	response := postGraphqlRequest(handler, `{"query":"mutation { increment }"}`, nil)
	if response.Code != http.StatusForbidden {
		t.Fatalf("authorization status = %d, want 403; body=%q", response.Code, response.Body.String())
	}
	if strings.Contains(response.Body.String(), "sensitive authorization detail") || !strings.Contains(response.Body.String(), "forbidden") {
		t.Fatalf("authorization response leaked details or omitted public error: %q", response.Body.String())
	}
	if mutations.Load() != 0 {
		t.Fatalf("mutation resolver calls = %d, want 0", mutations.Load())
	}
}

func TestGraphqlHTTPHandlerRejectsInvalidHTTPRequests(t *testing.T) {
	var greets, mutations atomic.Int64
	schema := newGraphqlHTTPTestSchema(t, &greets, nil, &mutations)
	handler, err := NewGraphqlHTTPHandler(GraphqlHTTPHandlerOptions{
		Schema:       schema,
		MaxBodyBytes: 40,
		Authorize: func(context.Context, GraphqlRequest) error {
			return nil
		},
	})
	if err != nil {
		t.Fatalf("NewGraphqlHTTPHandler: %v", err)
	}

	cases := []struct {
		name        string
		method      string
		contentType string
		body        string
		status      int
	}{
		{name: "method", method: http.MethodGet, contentType: "application/json", status: http.StatusMethodNotAllowed},
		{name: "content type", method: http.MethodPost, contentType: "text/plain", body: `{}`, status: http.StatusUnsupportedMediaType},
		{name: "malformed JSON", method: http.MethodPost, contentType: "application/json", body: `{`, status: http.StatusBadRequest},
		{name: "trailing JSON", method: http.MethodPost, contentType: "application/json", body: `{"query":"{ __typename }"} {}`, status: http.StatusBadRequest},
		{name: "missing query", method: http.MethodPost, contentType: "application/json", body: `{}`, status: http.StatusBadRequest},
		{name: "oversized", method: http.MethodPost, contentType: "application/json", body: strings.Repeat(" ", 41), status: http.StatusRequestEntityTooLarge},
	}
	for _, test := range cases {
		t.Run(test.name, func(t *testing.T) {
			request := httptest.NewRequest(test.method, "/graphql", strings.NewReader(test.body))
			request.Header.Set("Content-Type", test.contentType)
			response := httptest.NewRecorder()
			handler.ServeHTTP(response, request)
			if response.Code != test.status {
				t.Fatalf("status = %d, want %d; body=%q", response.Code, test.status, response.Body.String())
			}
		})
	}
}

func TestGraphqlHTTPHandlerRejectsExcessiveNestingBeforeAuthorization(t *testing.T) {
	var greets, mutations atomic.Int64
	schema := newGraphqlHTTPTestSchema(t, &greets, nil, &mutations)
	authorizeCalls := 0
	handler, err := NewGraphqlHTTPHandler(GraphqlHTTPHandlerOptions{
		Schema:   schema,
		MaxDepth: 2,
		Authorize: func(context.Context, GraphqlRequest) error {
			authorizeCalls++
			return nil
		},
	})
	if err != nil {
		t.Fatalf("NewGraphqlHTTPHandler: %v", err)
	}

	response := postGraphqlRequest(handler, `{"query":"{ a { b { c } } }"}`, nil)
	if response.Code != http.StatusBadRequest {
		t.Fatalf("deep query status = %d, want 400; body=%q", response.Code, response.Body.String())
	}
	if authorizeCalls != 0 {
		t.Fatalf("authorization calls = %d, want 0 for rejected nesting", authorizeCalls)
	}
}

func mustJSONString(t *testing.T, value string) string {
	t.Helper()
	encoded, err := json.Marshal(value)
	if err != nil {
		t.Fatalf("encode GraphQL query: %v", err)
	}
	return string(encoded)
}
