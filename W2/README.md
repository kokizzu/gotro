
# Codegen for Web Framework

This framework aims to reduce common task that happened during backend API development which are:

1. generating ORM and migrating model
2. generate for other type of input and output encoding/presentation format (JSON, MsgPack, YAML, JSON5, GraphQL, etc), command line, or different transport (REST, WebSocket, gRPC, CLI, etc)
3. generate API documentation and API clients for different programming languages
4. testable business logic (by untangling `domain/` and decorator/adapter/presentation)

W2's Go route generator targets Fiber by default. Its examples use Tarantool for OLTP and ClickHouse for OLAP. Opt-in Breeze v1 and v2 route emitters are also available; their comparison fixtures live in nested modules, and they leave the Fiber generator and root-module dependencies unchanged. W2 is tested for JSON REST/GraphQL transport, JavaScript REST clients, and API docs. You can create another generator for other databases, web frameworks, or API clients.

## FAQ

Why is it tied to [Tarantool](//www.tarantool.io/en/developers)?
- because it's currently the fastest SQL-OLTP database that also works as in-memory cache, so I can do [integration testing](//kokizzu.blogspot.com/2021/07/mock-vs-fake-and-classical-testing.html) without noticable overhead (can do ~200K writes per second), your first scalability issue would mostly always be the database, unless you're using slow untyped programming language.

Why is it tied to [Clickhouse](//clickhouse.tech)?
- because it's currently the fastest OLAP database (can do ~600K inserts per second).

Why is [Fiber](//gofiber.io/) the default web target?
- `GenerateFiberAndCli` is the established W2 route generator. Opt-in Breeze v1 and v2 route emitters are also available; the Breeze fixtures compare their generated routes with Fiber while preserving the existing Fiber output. See [Optional Breeze route generation](#optional-breeze-route-generation).

Can I replace the components/database (so instead of using Tarantool/Clickhouse/Fiber)?
- yes, write your own codegen for database and api generator, it's possible

Why using `github.com/goccy/go-json`?
- because I couldn't find any other faster alternative (other than slower `encoding/json`) that can properly parse int64/uint64 (already tried `jsoniter` and `easyjson`, both give wrong result for `{"id":"89388457092187654"}` with `json:"id,string"` tag).

Why tying between business logic and data store (not using Repository pattern)?
- because we are rarely changing database product, like 90% of the time we'll never switch database since it's too costly (time consuming), if read part is the bottleneck we usually cache it (or precalculate or create static snapshot on every update), but if the write is the bottleneck, we usually shard it to different machine (either manual sharding, eg. A to L on node 1, K to Z on node 2, or automatic like with 2 level hash), even when we have to switch database, we usually have to do double-write first, which using `interface{anything}` totally have a very little benefit, compared to the cost (reduced agility when doing source code navigation, since you cannot jump properly to the declaration/implementation/usage if using interface), I still believe that only good time to use interface is for third party (to replace it with fakes for testing 3rd party that usually have a very slow I/O)
- because the data store itself are fast (in-mem) and can be tested using docker-compose or dockertest, no noticable difference between fake/mock and integration test with this database product.
- because we shouldn't separate between memory (data structure) and business logic (algorithm), since they are both the brain of our application, without memory there's nothing to think, without thinking/processing it's just uninformative raw data blob.
- because most entity/repository have 1 to 1 relationship with the persistent/data store adapter, so it would be a overengineering to split when you not yet need it (YAGNI).

How to scale out or load balance?
you can use strategies in this [blog](//kokizzu.blogspot.com/2022/04/automatic-load-balancer.html)

## Usage

### Optional Breeze route generation

`GenerateBreezeRoutes` writes a separate Breeze route file. It does not change
`GenerateFiberAndCli`, `WriteWebRoutes`, the generated Fiber routes, or Gotro's
root dependencies. Existing applications can continue using their current
Fiber server and middleware.

```go
err := W2.GenerateBreezeRoutes(&W2.BreezeGeneratorConfig{
	ProjectName:  PROJECT_NAME,
	WebRoutesFile: "../main_restApi_breeze_routes.GEN.go",
	// Methods defaults to Fiber v2's default request-method list.
	// Methods: fiber.DefaultMethods,
	// InlineRoutes: []string{"Health"}, // only when this route never blocks
})
if err != nil {
	return err
}
```

Breeze matches an exact method and pattern. The default list matches Fiber v2's
default `RequestMethods`; pass `Methods` when the Fiber app uses a custom list.
Every generated route uses `HandleBlocking` by default because a domain method
may perform database, filesystem, or network I/O. List a route name in
`InlineRoutes` only after confirming its handler and adapters are nonblocking.
The emitter accepts static paths and standalone `:name` parameters. It returns
an error for wildcard, optional, constrained, embedded, or otherwise ambiguous
Fiber patterns so an opt-in migration cannot silently change matching.

### Optional Breeze v2 route generation

`GenerateBreezeV2Routes` is a separate opt-in generator for Breeze v2. It emits
`func(*breeze.Context) error` handlers and uses `HandleBlocking` by default;
only route names listed in `InlineRoutes` use inline `Handle`. It applies the
same exact-method and route-pattern checks as the v1 emitter. The generated
code expects versioned Breeze v2 adapters such as
`webApiParseBreezeV2Input`, `webApiHandleBreezeV2Error`, and
`RequestCommon.FromBreezeV2Ctx`.

Breeze v2.5.4 requires Go 1.27.4, so its comparison fixture is isolated at
[`W2/breeze/v2`](breeze/v2/go.mod). Gotro's root module remains on Go 1.26.10;
Fiber and Breeze v1 users do not inherit the newer toolchain requirement. Run
`make -s test-w2-breeze-v2-integration` for route and lifecycle parity checks,
or `make -s benchmark-w2-breeze-v2` for five matched repetitions with
alternating framework order.

Breeze v1 has its own `*breeze.Context` and no Fiber-style returned handler errors.
The generated file therefore requires project adapters named
`webApiBreezeTraceContext`, `webApiParseBreezeInput`, and
`webApiHandleBreezeError`, plus `RequestCommon.FromBreezeCtx`,
`RequestCommon.ToBreezeCtx`, and `ResponseCommon.ToBreezeCtx` methods. These
adapters own query/body/form precedence, cookies, headers, uploads, response
formatting, and error mapping. Middleware, static files, and server lifecycle
remain app-level Breeze setup. The route emitter alone does not make an existing
Fiber app a Breeze app.

The runnable side-by-side fixtures live in [`W2/breeze`](breeze/README.md) and
[`W2/breeze/v2`](breeze/v2/go.mod), each in a nested module. The root Gotro
module does not acquire either Breeze version, and existing
`GenerateFiberAndCli` callers continue to emit the same Fiber output.

| W2 backend | Handler and error contract | Route coverage | Runtime setup |
| --- | --- | --- | --- |
| Fiber v2 | `*fiber.Ctx` handler returns an error; Fiber owns the error handler | `app.All` uses Fiber's configured request methods and supports Fiber path syntax | Fiber middleware, static files, and shutdown APIs |
| Breeze v1 | `*breeze.Context` handler returns no error; generated code calls app-owned error adapters | Exact method registration; by default W2 emits Fiber's default method list; only static paths and standalone `:name` parameters are accepted | Breeze middleware, static routes, and gnet lifecycle are app-owned |
| Breeze v2 | `*breeze.Context` handler returns an error; W2 emits app-owned parse and response adapters | Exact method registration; blocking by default, with explicitly selected inline routes; only static paths and standalone `:name` parameters are accepted | Breeze middleware, static routes, `Stop(context.Context)`, and caller-owned worker-pool shutdown |

Treat Breeze as an explicit Go application migration. A project must add
Breeze in its own module, implement the W2 request/response/context adapters,
and configure middleware, static routes, and server lifecycle. Existing apps
such as Street, Tacticduar, and Benakun stay on Fiber unless they opt into that
migration. Fiber-specific route syntax that the emitter cannot map is rejected
before output is written.

Breeze v1.6.2's server type has no public `Stop` method. The integration fixture
uses gnet's stop-by-address API with its unique listen port and separately
shuts down the worker pool. This is a version-specific lifecycle constraint;
the generated route file does not manage server shutdown. Breeze v2 requires a
newer Go toolchain than this root module, so the fixture pins v1.6.2.

#### Local route comparison

The five-run median below compares the same generated `GET /api/echo/:user`
route through Fiber v2.52.14 and Breeze v1.6.2 on an AMD Ryzen 9 5950X with Go
1.26.11. Each run used four concurrent Go `net/http` clients for one second;
Breeze used 32 gnet event loops. The latency percentiles come from a separate
1,000-request sample at four clients. Go runtime CPU and memory include both
client and server in the same test process; they are not server-only measures.
The runtime memory figure is Go's runtime total-bytes metric, not OS RSS.

| Backend | Throughput | ns/op | p50 | p95 | p99 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Fiber v2.52.14 | 54,189 req/s | 18,454 | 54.851 µs | 161.565 µs | 248.247 µs |
| Breeze v1.6.2 | 31,248 req/s | 32,002 | 107.583 µs | 261.487 µs | 340.549 µs |

| Backend | Runtime CPU/request | Peak heap | Peak runtime total | B/op | allocs/op |
| --- | ---: | ---: | ---: | ---: | ---: |
| Fiber v2.52.14 | 69.695 µs | 2.529 MiB | 17.87 MiB | 7,101 | 97 |
| Breeze v1.6.2 | 127.273 µs | 6.246 MiB | 22.12 MiB | 6,558 | 97 |

This run does not support the claim that Breeze is faster for this W2 route.
The machine had elevated background load and near-full swap during measurement,
so keep the figures as a local reference and repeat on an idle host before
choosing a backend for production. Run `make -s benchmark-w2-breeze` to repeat
the five-run comparison.

#### Breeze v2 comparison

The v2.5.4 fixture uses the same generated `GET /api/echo/:user` route and
request as Fiber v2.52.14. Five one-second repetitions alternated which
framework ran first. Go 1.27.4 used four client workers and four gnet event
loops. Latency, CPU, and runtime memory are sampled in the same process as the
client and server. At run time the host had 42 GiB available RAM, all 15 GiB of
swap in use, and no current full-memory PSI stall; these are local results.

| Backend | Median throughput (range) | Median ns/op | p50 | p95 | p99 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Fiber v2.52.14 | 51,812 req/s (51,164–53,453) | 19,301 | 64.162 µs | 185.065 µs | 267.797 µs |
| Breeze v2.5.4 | 35,931 req/s (33,526–38,043) | 27,831 | 93.312 µs | 192.935 µs | 314.529 µs |

| Backend | Median CPU/request | Peak heap | Peak runtime total | B/op | allocs/op |
| --- | ---: | ---: | ---: | ---: | ---: |
| Fiber v2.52.14 | 81.052 µs | 2.891 MiB | 17.87 MiB | 7,103 | 98 |
| Breeze v2.5.4 | 115.342 µs | 4.099 MiB | 18.12 MiB | 6,522 | 96 |

All five pairs favored Fiber for this generated W2 handler: Breeze v2 median
throughput was about 31% lower, despite using two fewer allocations and fewer
bytes per operation. Keep Fiber as the default. Breeze v2 remains available as
an opt-in backend for apps that want to evaluate its other features; this
measurement does not establish it as a faster W2 replacement. Repeat with
`make -s benchmark-w2-breeze-v2` on an idle host before comparing new changes.

### Generated JavaScript REST client

Call `GenerateApiClient` from the domain directory to create
`../svelte/api-client.js` and its `api-client.d.ts` TypeScript declarations.
The declarations include route-specific input and output types, including
nested model records. The generated module exports `API_ROUTES`, a ready to use
`api` client, and `createApiClient` for custom base URLs, default headers, or a
test `fetch` implementation. Each method accepts a typed input object and an
optional request options object, sends JSON with a same-origin POST, and
returns parsed JSON (or text). Route parameters are URL-encoded from matching
input fields. Per-call headers override client defaults, and an `AbortSignal`
can cancel an individual request. HTTP failures throw an error with `status`,
`data`, and `response` properties.

JSON integer tokens outside JavaScript's safe integer range are returned as
decimal strings so their digits are not rounded. The declarations represent
wide response integers as `ApiInteger` (`number | string`). For wide integer
request fields, pass a `bigint` (`ApiIntegerInput`) so the client emits the
exact JSON number token; unsafe integer `number` values are rejected before a
request is sent. Fields tagged with Go's JSON `,string` option use strings.

```go
W2.GenerateApiClient(&W2.GeneratorConfig{ProjectName: PROJECT_NAME})
```

Pass request-specific headers or cancellation as the second method argument:

```js
const controller = new AbortController();
const profile = await api.UserProfile({ userId }, {
	headers: { Authorization: `Bearer ${accessToken}` },
	signal: controller.signal,
});
```

The `W2/internal/example1/svelte/_components/button.svelte` component shows
the generated `api.Health()` client in use. Run `make gen-apiclient` from
`W2/internal/example1` to regenerate it, and `make test-w2-js-client` from the
repository root to exercise request construction, lossless integer handling,
and TypeScript declarations.

`GenerateGooseConfigSource` also emits `W2::GenerateApiClient` into the Goose
generator program. That generator builds the same route-aware JavaScript
client and TypeScript declarations from the explicit route and model
descriptors, including JSON field names, `omitempty`/`,string`, pointers,
arrays, maps, nested models, and required or optional path parameters. Set
`GooseSourceOptions.ApiClientPath` and `ApiClientTypesPath` to choose the
outputs; their defaults are `svelte/api-client.js` and `svelte/api-client.d.ts`.
The focused Go oracle and Goose descriptor checks run with
`make test-w2-api-client-codegen`.

### Exporting Go route metadata for Goose

`GenerateGooseConfigSource` reuses W2's Go AST scan to write a Goose generator
program. Running that program emits Goose HTTP routes using `goose-http`, CLI
metadata, API docs, a JavaScript REST client with TypeScript declarations, and
optional GraphQL SDL. It carries route paths, input and
output fields, models, database reads/writes, statistics, third-party
dependencies, and errors into typed Goose descriptors. Native Go map fields
retain their key and value types in those descriptors; the current request map
reader handles JSON maps with string keys and `string`, signed integer,
`float64`, `bool`, or `[]string` values. GraphQL codegen omits `sessionToken`
response fields, fields tagged `graphql:"-"`, and duplicate output fields.
Apply `graphql:"-"` to route input/output or model fields that must not appear
in the Go GraphQL schema or Goose SDL; the tag does not remove them from request
binding or API docs. Implement the named Goose handler functions in the
application. Goose W2 generates SDL and exposes GraphQL parsing,
field-validation, execution, and HTTP request-decoding helpers. The native
`GraphqlHTTPHandleRequest` entry point composes those stages with authorization,
resolver dispatch, and response writing; the application supplies the callbacks
and still owns its server lifecycle and domain logic. Set
`GooseSourceOptions.GraphqlResolversPath` to also generate a Go file containing
one HTTP resolver per route. Those resolvers POST GraphQL field
arguments as JSON to the matching Goose route and return its JSON object, so a
GraphQL library can use Goose handlers as its execution layer without moving
the business logic back into Go. The generated file is in `package main` and
requires the same `GooseImportPath` as the generated W2 config source.

The Go and Goose SDL generators map booleans to `Boolean`, strings and map
fields to `String`, floating-point widths to `Float`, and integer widths and
aliases (`byte`, `rune`, and `uintptr` included) to `Int`. Integer fields whose
names end in `Id` or `By` use `ID`. Array wrappers remain lists, and map-of-array
fields retain the existing `[String]` SDL representation in both generators.
Model-typed route arguments use distinct `ModelInput` object types in both
generators; nested fields refer to matching input types. The Go schema uses
gql-go input objects, and Goose emits the same SDL shape. Model input fields
tagged `graphql:"-"` and the W2 `Adapter` field are omitted from these input
types. Recursive model graphs keep their recursive SDL and GraphQL input/output
validation shape. Generated Goose input bindings keep finite paths typed and
use `X::Any` when a recursive or resizable branch cannot fit a finite by-value
struct layout; application code that consumes that branch reads it from the
dynamic value. Validation bounds recursive model input and output selections to
128 levels.

For example, adapt a generated resolver to a GraphQL field with
`Resolve: func(p graphql.ResolveParams) (any, error) { return resolvers["Login"](p.Context, p.Args) }`.
Pass a caller-owned `*http.Client`; when the adapter creates its own client it
uses a ten-second timeout. `GooseGraphqlResolverOptions.Headers` can forward
request-scoped authentication or other headers. Regular named path parameters,
including constrained and embedded parameters, are expanded from the GraphQL
arguments. Wildcard routes need a custom resolver. The adapter bounds request
and response JSON to 16 MiB and does not include error response bodies in
transport errors; response numbers decode as `json.Number` to preserve large
integer values.

For Go GraphQL endpoints, `NewGraphqlHTTPHandler` uses the same
`github.com/gql-go/graphql` API emitted by W2's Go schema generator. It accepts
JSON POST requests, runs GraphQL parsing, schema validation, and query or
mutation execution, and passes the request context to field resolvers. A
request authorization callback is required; it runs before GraphQL parsing or
resolver execution, and its internal error is returned only as a generic 403
response. Public endpoints must opt in with an explicit allow-all callback.
The body limit defaults to 1 MiB and syntax nesting is capped at 64; both limits
can be configured. GraphQL parse, validation, and execution errors use the
GraphQL `errors` response. This HTTP handler does not serve subscriptions.

```go
handler, err := W2.NewGraphqlHTTPHandler(W2.GraphqlHTTPHandlerOptions{
    Schema: initGraphqlSchemaResolver(domain),
    Authorize: func(ctx context.Context, _ W2.GraphqlRequest) error {
        return authorizeGraphqlRequest(ctx)
    },
})
if err != nil {
    return err
}
http.Handle("/graphql", handler)
```

The authorization callback owns the application policy; individual resolvers
must still enforce resource-level access where needed. Pure Goose code can
generate SDL and HTTP resolver adapters. `W2.GraphqlTokenize` and
`W2.GraphqlTokenText` expose lexical tokens as byte spans into the original
query. `W2.GraphqlParseDocument` builds a flat executable-document syntax tree;
each node stores source byte spans and parent/child/sibling indexes, so nested
values do not require nested resizable fields. `W2.GraphqlDocumentSyntaxValid`
uses that parser and checks executable-document syntax for operations,
variables and types, arguments, directives, fragments, and nested values.
`W2.GraphqlSelectOperation` selects a named operation, or requires exactly one
operation when no name was supplied. `W2.GraphqlValidateOperationFields` checks
the selected operation's query/mutation root, known route and model response
fields, fragment type conditions, and scalar-versus-object selection shape
against the typed descriptors. It checks argument names and duplicates,
built-in scalar/list literal types, and variable definition types against their
argument locations. `W2.GraphqlValidateOperationFieldsWithVariables` adds
checks for a parsed JSON `variables` object: required values, nullable values,
valid defaults, built-in scalar/list values, scalar values accepted by
GraphQL's singleton-to-list input coercion, custom model input objects and their
nested fields, and ignored extra variable keys. Goose checks model input field
names, scalar/list value shapes, nested model values, and duplicate or unknown
fields in query literals; the raw-JSON variables variant checks corresponding
object shapes too. These helpers validate inputs but do not return normalized or
coerced argument values. For built-in scalar variables, validation accepts the
same coercible JSON categories as `gql-go/graphql`: String and ID accept any
non-null JSON value; Int accepts booleans, numbers, and numeric strings within
the signed 32-bit range (non-finite values are rejected before integer casts);
Float accepts booleans, numbers, and numeric strings;
Boolean accepts the same boolean, string, and numeric categories described
below. Goose resolver callbacks still receive raw JSON values, so applications
can use the scalar accessors below when they need gql-go-normalized values.
`W2.GraphqlValidateOperationFieldsWithVariablesJSON` accepts the raw JSON text
and preserves signed and unsigned 64-bit integer tokens for numeric `ID`
variables, including values through `uint64`. `W2.GraphqlVariableIDText` reads
one JSON ID variable from that same raw JSON; it preserves integer
tokens through `uint64` and formats decimal/exponent values as floating-point
text. The parsed-node validator cannot recover an oversized integer after the
standard JSON parser has rounded it; numeric IDs beyond `uint64` should be sent
as strings. For a callback that reads multiple variables, parse its raw
`VariablesJson` once with `X::AnyFromJsonExact`, retrieve a value with
`X::AnyMapGetString`, then pass that `X::Any` to `GraphqlVariableAsBool`,
`GraphqlVariableAsInt`, `GraphqlVariableAsFloat`, or `GraphqlVariableAsText`.
The text helper serves both String and ID and formats arrays and objects with
Go-style `%v` spelling. Missing or null values return an invalid result for
the caller to handle as GraphQL null or absence.
Both field validators check the built-in `@include` and `@skip` directives,
including their locations, required Boolean `if` argument, variable type rules,
and duplicate use on one location. Boolean directive variables follow
`gql-go/graphql` scalar coercion: JSON booleans retain their value; numeric
zero, the empty string, and the exact lowercase string `"false"` coerce to
false; other nonempty strings and nonzero numbers coerce to true; objects and
arrays coerce to false. Explicit null still fails for a non-null directive
variable. The Go oracle tests this matrix through HTTP; Goose's focused
GraphQL tests exercise the same values through directive selection plus a
representative native HTTP request.
When a request contains multiple known field/argument, fragment-spread, or
directive validation errors, Goose reports the earliest one in query source
order, matching the Go HTTP oracle for selected and unselected operations.
`W2.GraphqlVisitOperationRootFields` supplies a callback over selected root
fields in source order, using aliases as response keys, expanding root-level
inline/named fragments, and applying runtime include/skip conditions. Call it
after field/schema validation; nested selections remain the field resolver's
responsibility, and a callback returning false stops traversal.
`W2.GraphqlVisitObjectSelectionFields` does the same for one nested object
selection, matching inline/named fragment type conditions against the supplied
model name. A resolver can use it to project only selected child fields.
`W2.GraphqlExecuteObjectFields` assembles those selected fields into caller-owned
JSON and error buffers. Its callback receives the absolute response path and
per-field output buffers, so it can call the object executor recursively.
Resolver failures and malformed JSON become `null` fields with `errors` paths;
nested error arrays are propagated with their existing absolute paths.
Byte-identical repeated field source spans execute once; conflicting text for
one response key fails before any resolver runs. Call the field validator first.
`W2.GraphqlExecuteListItems` projects a resolver-owned list from its item count.
Its callback receives each item index and absolute response path, so object
items can be projected recursively with `GraphqlExecuteObjectFields`. Failed
items become `null`, and item or nested-field errors retain numeric list indexes
in their paths. Negative item counts and invalid path prefixes fail before
calling the resolver.
`W2.GraphqlExecuteRootFields` uses a typed resolver callback to invoke each
selected root field and assemble a compact GraphQL `data` response. A resolver
returns one complete JSON value or an error; errors produce `null` for that
field and an `errors` entry with the root response-key path. Invalid resolver
JSON is reported the same way. Call the field validator first. The callback
still owns nested-field projection, argument coercion, application context, and
resolver-specific behavior. Byte-identical repeated field source spans execute
once; conflicting text for one response key is rejected before resolver calls.
Use the merged-selection executor below when compatible repeated fields need
their child selections combined.
`W2.GraphqlExecuteRootFieldsWithNestedErrors` is the buffer-based root variant.
Its callback receives the absolute response path and per-field output buffers,
so an object resolver can call `GraphqlExecuteObjectFields`; nested errors then
appear in the final root response. Use this variant when executing nested
objects. It coalesces byte-identical repeated root fields and rejects
conflicting response-key text before calling resolvers.
`W2.GraphqlExecuteRootFieldsWithMergedSelections` and
`W2.GraphqlExecuteObjectFieldsWithMergedSelections` are additive variants for
compatible repeated fields. They group fields with the same response key and
underlying field name when their argument names and value source spans match;
argument order does not matter. The resolver is invoked once with all field
node indexes in that group. Pass those indexes to the object variant to merge
child selections recursively; it verifies that the parent indexes form one
compatible group. Runtime include/skip directives are applied before groups
are formed. `GraphqlValidateOperationFields` checks response-key conflicts and
merged child selections through known object levels before execution. Each
executor also checks the group it receives before invoking that group's
resolver. These variants require byte-identical argument value spellings and
do not return normalized or coerced argument values. Call the field validator
first, then let the application callback decode the validated arguments.
`Int` values use GraphQL's signed 32-bit range after gql-go-compatible numeric
coercion, including truncation when a fractional number is converted during
Go execution. `ID` accepts values that gql-go stringifies, including strings,
booleans, numbers, arrays, and objects. For raw request text, use
`GraphqlValidateOperationFieldsWithVariablesJSON` and
`GraphqlVariableIDText` to preserve integer tokens through `uint64`; the
parsed-node validator cannot recover tokens above `int64` after `std/json`
widens them to floats. Send numeric IDs beyond `uint64` as strings.
`W2.GraphqlHTTPDecodeRequest` accepts only POST requests with the
`application/json` media type, rejects unknown or mistyped envelope fields and
multiple JSON values, requires a nonempty query, and preserves raw `variables`
and `extensions` JSON. Its body limit defaults to 1 MiB and can be overridden
by the caller. It returns the matching 405, 415, 400, or 413 status for request
boundary errors. `W2.GraphqlHTTPQueryExceedsMaxNestingDepth` applies the Go
handler's delimiter-depth limit (default 64), ignoring comments and quoted or
block-quoted string contents. Check it after decoding and before authorization.
`W2.GraphqlHTTPAuthorizeRequest` composes the envelope and depth checks before
calling the application authorization callback with the request and raw decoded
envelope. It returns 403 on denial and does not parse GraphQL, so callers only
parse and validate the query after a 200 result.
`W2.GraphqlHTTPSelectAndValidateOperation` performs that next step: it parses
the document, selects the named or only operation, and validates route/model
fields, raw variables, and directives. It sets the operation index only when
all checks pass. Raw variable JSON remains available for exact integer IDs.
After authorization succeeds, `W2.GraphqlHTTPExecuteAuthorizedRequest` selects
and validates the operation, dispatches each compatible query or mutation root
field, and writes the GraphQL result as HTTP 200 JSON with
`Cache-Control: no-store`. Its resolver callback receives the transport
request, the unchanged decoded envelope (including raw variable JSON), and the
selected operation index; capture additional application context in the
callback closure. Use
`W2.GraphqlExecuteObjectFieldsWithMergedSelectionsAfterValidation` for nested
object projections so large numeric IDs are not rechecked after standard JSON
nodes have rounded them. The existing non-HTTP object executor continues to
validate variables itself.
`W2.GraphqlHTTPWriteErrorResponse` writes a safe public error envelope for
earlier 405/415/400/413/403 boundary results, using the same JSON content type
and no-store policy. `W2.GraphqlHTTPSelectAndValidateOperationWithError` and
the HTTP executor return stage-level public diagnostics for syntax, operation
selection, field/selection, variable-value, and directive failures. Field and
selection checks also cover unselected operations in the document before the
selected operation's variables are coerced. Matching Go's `gql-go/graphql` text
is covered for variable references and position checks, including unselected
operations, duplicate variable, operation, and fragment names, directive
argument/type/value errors in operations and fragments referenced only by
unselected operations, and unknown fields in unreferenced root and output
fragments before unused-fragment diagnostics, plus EOF syntax errors
expecting a name, ambiguous operation selection, unknown root fields, invalid
scalar arguments, unused fragment definitions, missing required variables,
invalid scalar variable values, unknown root-field arguments with and without gql-go typo suggestions,
missing object selections,
incompatible inline/named fragment type conditions in selected and unselected
operations, including transitive spreads and source-order selection among
multiple field and fragment errors,
unknown arguments on `@include`/`@skip` with and without typo suggestions,
invalid `@include`/`@skip` Boolean values and locations, including literal and
variable-type diagnostics inside referenced fragments, `@deprecated` on an
executable field, required and duplicate `@include`/`@skip` arguments, repeated
`@include`/`@skip` directives with gql-go's last-condition behavior, unknown
directive arguments in referenced fragments, and unknown directives in the
selected operation and referenced fragments.
Goose orders multiple root-argument
suggestions by distance; gql-go's candidate order can vary because its sorter
swaps names without swapping their distances. Other validation failures keep
their stage-level fallback text; complete
message parity across every GraphQL validation rule remains open. Resolver
error messages pass through unchanged, and GraphQL failures retain HTTP 200
with `Cache-Control: no-store`.

`W2.GraphqlHTTPHandleRequest` is the one-call native Goose route entry point.
It composes body decoding, nesting checks, authorization, operation validation,
resolver dispatch, and response writing. Pass the application context followed
by named authorization and resolver functions; Goose passes these callbacks as
compile-time function values and shares the context by reference:

```goose
let response_status = W2::GraphqlHTTPHandleRequest(
    request, body, 0, 0, config, reply, app_context,
    authorize_graphql_request, resolve_graphql_field,
);
```

The authorizer receives the request and decoded envelope before GraphQL syntax
validation. The resolver receives that same envelope, the selected operation,
merged field indexes, variables, and response path. It owns application
argument decoding and nested model projection. The function returns 405, 415,
400, 413, or 403 for boundary failures and 200 for all GraphQL result/error
envelopes; 405 also includes `Allow: POST`.

The Go-side handler bridge remains `NewGraphqlHTTPHandler` with generated Go
resolvers calling Goose HTTP routes. Those generated resolvers and the native
Goose route entry point are separate integration paths.

Set `GooseSourceOptions.UploadFields` by Go handler method name to carry a
multipart field into the generated `RouteSpec`. The upload-enabled generated
route validates the multipart body and calls that handler with a final
`W2::UploadedFile&` parameter; invalid or missing fields return HTTP 400.
Without an `UploadFields` entry, the normal four-argument handler signature is
preserved.

Set `InputBindingsPath` and explicitly select routes with `InputBindingMethods`
to generate route-specific root structs and `Bind<Method>Input` functions.
Binders support scalar strings, booleans, signed and unsigned integers, and
floats; arrays of strings, signed integers, `float32`, `float64`, and booleans
from JSON, query, or form input; and JSON maps with string keys and supported
primitive values plus `map[string][]string`. Scalar and collection `float32`
values narrow to `f32` and reject values beyond Go's `float32` range. Repeated query and
form values preserve order, `name[]` is accepted, form values replace query
values, and malformed present values return `false`. Scalar body values
override query values, and matched path parameters apply last to match Fiber.
Goose string-array fields use `A::StringList`; read them with
`A::StringListLen` and `A::StringListAt`. Routes with typed JSON maps or nested
typed models containing borrowed strings take an extra caller-owned
`W2::ParsedRequestInput&` argument. Initialize fresh storage for each bound
request and keep it and the source body alive and unchanged while using bound
string views; string arrays own their packed values, and numeric and boolean
arrays are copied into the output root. Known nested Go models with supported
scalar and collection fields are generated as typed Goose structs and bind
recursively when their layout fits Goose's nested-struct rules; nested strings
borrow from the parsed request storage too.
`map[string][]string` fields use `W2::StringArrayMap`; read a key with
`W2::StringArrayMapTryGet`, which returns the string values and a separate
flag for nil versus empty slices. Its values are stored in a compact owned
event buffer so repeated nested JSON objects merge in source order without
copying self-relative parser nodes. Key lookup scans the event buffer and is
intended for small filter maps. Returned string values borrow the buffer; keep
the map unchanged while using them. `StringArrayMapReset` resets the event
buffer; `StringArrayMapClear` clears it immediately.
Repeated nested struct objects merge in source order. Null scalar and nested
struct values leave previously decoded fields intact, matching Go's JSON
decoder. Repeated map-valued fields retain earlier entries, with later values
overwriting matching keys in source order; a later `null` map clears it.
Top-level slices of fixed-size known Go models bind from JSON arrays; null
slices become empty and null elements become zero-valued models. If a nested
model has multiple resizable collection paths, or a model array cannot use
fixed-size elements, the generator stores the smallest unrepresentable subtree
as an owned `X::Any` value instead of rejecting the route. Read its object
fields with `X::AnyMapGetString` or `X::AnyMapGetStringValue`, and arrays with
`X::AnyArrayLen` and `X::AnyArrayAt`. This fallback owns its MessagePack data
and does not borrow request storage. It preserves the parsed JSON values, but
does not validate nested values against the Go field types; repeated
occurrences of a model object keep the last dynamic object instead of merging
fields as Go's typed decoder does. `X::AnyFromJsonNode` also inherits the
standard parser's numeric limits: integer tokens outside its signed `i64`
range are rounded to `f64`, and nesting deeper than 64 containers is rejected.
Unsupported collection types and custom Go types fail generation with route and
field context.

Generated handlers receive the `goose-http` request, body, reply, and matched
router. Set `RouteSpec.UploadField` to a multipart field name to make the
generated route parse that file before dispatch and pass a final
`W2::UploadedFile&` argument to its handler. Missing or malformed uploads get
HTTP 400 without invoking the handler. Keep the server's body limit appropriate
for the files you accept; the selected file content is copied into memory. The
handler must choose a safe destination instead of using the uploaded filename
as a path. `GeneratorConfig.GooseImportPath` selects the W2 import used by an
upload-enabled generated server and defaults to `github.com/kokizzu/gotro/W2`.
Generated route patterns may start with or omit `/`; generated routes
join `ApiPrefix` and route paths using Fiber group-path rules. `RouteMatches`
follows Fiber's default path behavior: ASCII case-insensitive matching, ignored
trailing slashes, and `HEAD` handled by `GET`; path parameter values keep their
original escaped bytes. Full-segment optional
parameters (`:name?`) are supported: a missing middle value keeps an empty path
segment, while a trailing optional segment may be omitted. Greedy `*` captures
are optional, and greedy `+` captures require at least one character. Goose
routes also retain goose-http's named `*name` extension. W2 route matching
supports up to 30 captures, matching Fiber's limit. `RouteParam` and generated
`w2_route_param` handlers can read any capture; the goose-http `router.params`
adapter still exposes only its first eight because that dependency fixes its
router capacity at eight. Routes containing
multiple `*`/`+` wildcards and fixed literals use Fiber's greedy, right-to-left
delimiter matching and numbered capture names (`*1`, `*2`, `+1`, and so on).
Multiple wildcards may be combined with dynamic `:param` tokens and their
supported constraints before, between, and after wildcard captures. A segment
wildcard may also be followed by fixed literals and parameters. A single
wildcard between fixed literals in one segment also works, such as `/foo*bar`
and `/foo+bar`; `*` may capture an empty string while `+` requires at least one
character. Fiber's inline `+.json` and `*.json` forms also work with a fixed
literal suffix in the same segment.
Single wildcard captures keep W2's `*` and `+` names, and the named `*name`
extension keeps its W2 capture name. Fiber
constraints supported by the Goose adapter are `int`, `bool`, `float`, `min`,
`max`, `range`, `minLen`, `maxLen`, `len`, `betweenLen`, `guid`, `alpha`, and
`regex`, including
multiple semicolon-separated constraints and Fiber's lowercase aliases
`minlen`, `maxlen`, and `betweenlen`. `bool` follows Go's
`strconv.ParseBool` accepted forms. GUID accepts canonical, raw hex, a
38-byte wrapper (the outer bytes are ignored), and `urn:uuid:` forms like
`google/uuid.Parse`. `float` follows Go's `strconv.ParseFloat(value, 32)` syntax
and range behavior, including hexadecimal float literals, valid digit
underscores, overflow rejection, and underflow to zero. `alpha` uses Go's
Unicode Letter categories from Unicode 15.0 and validates the captured bytes
as-is, rejecting percent-escaped letters, combining marks, and invalid UTF-8.
Constraint names are matched as Fiber parses them, without trimming spaces.
Numeric bounds use Fiber's comma splitting and unchecked `strconv.Atoi`
behavior: length and min/max checks use the first bound, while range checks use
the first two; invalid bound conversions become zero.
`datetime` supports Go `time.Parse` date and clock layouts: numeric and textual
months, two- and four-digit years, padded and day-of-year fields, weekday
labels, 12- and 24-hour clocks, fixed/variable fractional seconds, optional
fraction suffixes when the layout omits one, Go's `MST`-layout zone forms
(including `UTC`, `GMT` offsets, and `ChST`/`MeST`), and numeric UTC offsets
with or without colons and seconds.
Omitted fields use Go's zero-value defaults; weekday labels are validated but
not compared with the date. Zone abbreviations are syntax-checked without
resolving a location, since this constraint only returns a match result. W2
fixes path settings to Fiber's defaults (`CaseSensitive: false`, `StrictRouting: false`, and
`UnescapePath: false`); it has no switches for Fiber's alternate settings.
Percent escapes remain in captured values, matching Fiber's default
`UnescapePath: false`; `alpha` validates the captured bytes as-is, so percent-
escaped letters do not satisfy it. Goose HTTP also rejects dot segments and
escaped control bytes. Regex patterns use Goose's regex standard library and
match unanchored text like Fiber's `regexp.MatchString`. With Fiber's default
`CaseSensitive: false`, Fiber lowercases the registered route pattern before
compiling regexes, while matching against original captured bytes; Goose
preserves this behavior. Inline regex flags before edge anchors, such as
`(?i)^word$`, are supported and retained across top-level alternatives.
Top-level alternatives are compiled branch by branch, preserving edge anchors
such as `^left|right$`; simple whole-pattern `^`, `$`, `\A`, and `\z` anchors
are supported too. ASCII word boundaries (`\b`) work at branch edges and
between top-level regex pieces using Go's ASCII letters, digits, and underscore
definition. Fiber's default case-insensitive registration lowercases regex
source, so registered `\B` is also interpreted as `\b`. Boundaries inside
simple, unquantified capture groups are supported by removing those groups
before splitting the match around the boundary. Unquantified capture groups
with alternatives touching a word boundary are expanded into equivalent
top-level branches, so every candidate is checked. Expansion is limited to 64
generated branches. Boundaries inside special or quantified groups remain
unsupported because Goose's regex API does not expose all match ranges needed
to preserve Go backtracking. Boundaries in character classes are also
unsupported. Lazy quantifiers are normalized to greedy equivalents for matching; route constraints
check match existence rather than captures. Fiber lowercases regex source before Go
compiles it, so `(?U)` becomes invalid `(?u)` and cannot be registered.
Other anchor placements and syntax not supported by Goose's regex library also
mark a compiled route invalid and reject the match.
The stateless `RouteMatches` and
`RouteParam` helpers do not compile
regexes during each request; call `W2::CompileFiberRoute` once, then use
`W2::RouteMatchesCompiled` or `W2::RouteParamCompiled`. The compiled descriptor
borrows its path bytes, which must remain alive and unchanged while it is used.
Generated servers emit precompiled regexes and do not compile them per request.
Common embedded parameters such as `:from-:to` and
`:filename.:extension` are supported, including parameter-name lookup and
generated-server extraction. Fiber constraints apply to each embedded
parameter, including multiple constrained parameters in one segment. Optional
markers on embedded parameters allow an empty capture while retaining the
adjacent literal delimiter, as Fiber does; empty optional captures skip their
constraints.
Handlers can read path values through `W2::RouteParam`, or use
`W2::RouteParamInt`, `W2::RouteParamU64`, and `W2::RouteParamBool` to match
the Go context's numeric and boolean conversion helpers. Missing or malformed
numeric parameters become zero, and missing booleans become false. API docs
omit the `XXX` route and deduplicate repeated output fields, matching the
Fiber generator. `W2::RouteParamJsonMap` mirrors `W.Context.ParamJsonMap` as an
owned `X::Any` map with a parse-status result. Pass a `W2::RouteParam` result
to `W2::RouteParamJsonObject` when a borrowed, caller-owned `S::JsonTree` is
more useful; keep the source text alive and unchanged while reading the tree.
`W2::RouteParamJsonStrArr` returns an owned string list for
`W.Context.ParamJsonStrArr`.

For Fiber's common request fields, W2 provides `RequestSessionToken` (decoded
query, then JSON/form body, then cookie), `RequestUserAgent`, `RequestReferer`,
`RequestHeader`, and `RequestHeaders`. `RequestReferer` returns the first
matching field like Go `Request.Referer()`. `RequestHeader` returns an owned copy
of the first matching value; `RequestHeaderValues` preserves all values in wire
order.
Both unfold obsolete continuation lines into one value separated by a space,
while `req.fields` retains the original bytes. `RequestHeaders` snapshots
headers with lowercase names like `W.Context.Headers`; repeated ordinary names
keep the last value visited.
Header values are trimmed at their boundaries as fasthttp does, before the
snapshot applies special-field rules such as `Connection: close`.
Special fields follow fasthttp's replacement rules, so a later empty Host,
Content-Type, User-Agent, or Trailer field removes an earlier value; empty
ordinary fields remain present. Trailer declarations are comma-split and
canonicalized, and the last Trailer field replaces earlier values. Cookie
fields are parsed across all lines and serialized together to match
fasthttp's cookie handling, including quote removal and invalid-pair
filtering. Requests that fasthttp marks non-persistent expose its synthesized
`connection: close` value, including HTTP/1.0 requests without a Connection
field. Repeated Connection fields follow fasthttp's wire-order close-state
rules; for HTTP/1.0's final keep-alive inference, fasthttp checks the first
retained non-`close` value while the visible snapshot keeps the last value.
Pass caller-owned key storage and keep it alive while using the
map; values borrow from the request except for normalized Cookie and Trailer
values and unfolded continuation values, which are stored in that caller-owned
buffer.
For Go's lazy, mutable per-request cache behavior, keep one
`RequestHeadersCache` beside the request and call `RequestHeadersCacheInit` on
first access. Its `Values` map and normalization storage stay together, and
later calls preserve caller edits instead of rebuilding from the request.

`NewAjax` and the `AjaxInfo`, `AjaxError`, `AjaxErrorIf`, `AjaxTestError`,
`AjaxLastError`, `AjaxHasError`, `AjaxClearErrors`, and `AjaxOverwriteInfo`
helpers reproduce the JSON info/error accumulator from `W.Ajax`. The value is
an explicit `X::Any` map, so unrelated application fields survive updates.
`AjaxErrorIf` and `AjaxTestError` take an `is_error` boolean in place of Go's
`error` interface. `AjaxInfo`, `AjaxOverwriteInfo`, and `AjaxClearErrors`
return `false` for a non-map; error append operations leave malformed error
arrays unchanged.
`LegacyErrorTitle`, `LegacyMimeExtension`, and `LegacyYouTubeMimeExtension`
expose the default entries from `W.Errors`, `W.MIME2EXT`, and
`W.YOUTUBE_MIME2EXT`; unknown keys return an empty string. These are immutable
defaults because Goose has no mutable module globals. Go applications that
modify those maps need an equivalent caller-owned mapping in Goose. The
`LegacyYouTubeMimeTypes` helper fills a caller-owned list with the same nine
MIME values in deterministic order; Go's `YOUTUBE_MIME_LIST` is built from a
map and its order varies.
The `test-w2-legacy-globals-parity` target checks all default entries and unknown
keys against the shared `W/legacy_globals_parity.tsv` fixture. The same fixture
checks `LegacyPublicSubdir`, `LegacyViewsSubdir`, `LegacyLogSubdir`, and
`LegacyDefaultFileDirPerm` against W's path constants and initial `0755` mode.
`LegacyDefaultErrorContent` and `LegacyDefaultLayoutContent` expose W's default
HTML templates; the shared fixture checks their exact bytes by digest.
`LegacyNanosecondsPerSecond` and `LegacyDefaultSessionKey` expose W's `NS2SEC`
conversion factor and initial `SESS_KEY` value. Session expiry and renewal
remain application-owned through `SessionOptions`; `SessionOptionsFromNanoseconds`
matches `W.InitSession`'s signed integer division from nanoseconds to seconds,
including truncation toward zero.
`PostsGetBool` preserves `W.Posts.GetBool`'s exact, case-sensitive false
markers when applied to a decoded form value; use `W2Http::RequestPostFormValue`
to retrieve that value from URL-encoded or multipart form data. Its `found`
result also matches `W.Posts.IsSet`, including a present field with an empty
value. `W2Http::RequestPostFields` snapshots all text fields into an owned
`X::Any` string map, matching `W.Posts.FromContext`: URL-encoded duplicates
use the last value, multipart duplicates use the first, and file parts are
skipped. A malformed multipart body returns an empty map and `false`. For
Go's lazy, mutable per-request cache behavior, keep one
`W2::RequestPostFieldsCache` beside the request and call
`W2::RequestPostFieldsCacheInit`; it caches both the result map and parse
status, preserving caller edits on later access.
Go `W.Posts` also embeds mutable `*fasthttp.Args`. The read-only
`W2Http::RequestPostArg` and `RequestPostArgValues` helpers cover its common
body-argument access: URL-encoded bodies only, regardless of HTTP method,
without query fallback. They return the first value or all duplicate values
in source order and preserve present-empty values. The caller supplies the
already-read body. Use `RequestPostFields` when a last-value-wins map is the
desired representation.
`RequestPostArgBool`, `RequestPostArgUint`, and `RequestPostArgUfloat` apply
the corresponding `fasthttp.Args` typed getter semantics to the first decoded
value, sharing conversion logic with W2's query getters. The numeric helpers
return `-1,false` for missing or invalid input; their `OrZero` variants return
zero on failure.
`PostsGetJsonMap`, `PostsGetJsonStrArr`, `PostsGetJsonIntArr`, and
`PostsGetJsonObjArr` parse a decoded form value and return a success flag.
Dynamic maps and arrays use owned `X::Any`; the object-array helper accepts
objects and null elements and preserves a null array. Empty form strings keep
the legacy empty-container result. Map and object-array helpers parse RFC
8259 JSON. String and integer array helpers accept JSON5 array syntax also
accepted by Go's `json5b` helpers:
comments, single-quoted strings, trailing commas, signed integers, and
hexadecimal integers. JSON5 object roots are not accepted by these typed array
helpers. Valid arrays with a wrong element type preserve the decoded zero-value
entry and report `false`; malformed JSON5 syntax returns an empty array. When
skipping a wrong-type nested value, Goose limits nesting to 64 containers.
`PostsString` and `PostsNewlineString` format a string-valued `X::Any` map like
`W.Posts.String` and `W.Posts.NewlineString`: keys are sorted, each field keeps
the original trailing separator, and ordinary values are truncated at 64 or
4096 bytes. Exact `pass` and `password` keys are fully masked before truncation
so long secrets are not partially exposed.

W2 ports the request and data helpers from the deprecated `W` package, not its
application-wide engine. `RequestPostFields`, `PostsGetJson*`, and
`RouteParamJsonMap` cover the corresponding form, JSON, and route-value cases.
`SessionString`, `SessionNewlineString`, and `SessionHeaderString` format the
caller-owned `SessionState` like Go's session methods. `SessionIsWebMaster`
checks the session email against the caller-supplied webmaster map. `RequestLogStr`,
`RequestDebugStr`, and `RequestHtmlStr` combine parsed request metadata, session
state, and decoded form values like Go's `W.Context` formatters; debug and HTML
formatters take the local date/time text explicitly, while the session and
request formatting helpers that process dynamic maps return a validity flag.
`RequestLogStr` returns text without
selecting or invoking a process-global logger. The process-global `W.Engine`,
middleware ordering and `Next`, error-page/layout orchestration, and server
lifecycle remain application-owned; W2 provides composable request, response,
route, session, template, and diagnostic primitives. `W.Engine.MinifyAssets`
is a Go build-time step using `tdewolff/minify`; W2 does not provide a Goose
asset minifier.

The basic net/http-style accessors live in the `W2/http` module
(`W2/http/W2Http.goose`), in the `W2Http` namespace, separate from W2's route
and generator helpers. Import the module as
`github.com/kokizzu/gotro/W2/http`. `RequestHeaderValues` preserves every
matching header value in wire order, `RequestCookieValues` preserves all
matching request-cookie values, and `RequestQueryValues` returns every matching
query value in order after percent-decoding; each returns owned `A::StringList`
values. `RequestCookiesNamed` returns ordered name/value/quoted triples matching
Go's `Request.CookiesNamed`; `RequestCookies` returns all valid request cookies
in the same triple format. The quoted field is the string `true` or `false`.
Invalid cookie pairs are skipped, and an empty name filter matches none.
`RequestHeaderHasToken` checks the first matching header value with net/http's
case-insensitive comma/space/tab token boundaries.
`RequestCookieValue` returns the first matching cookie.
`RequestBasicAuth` returns decoded username/password pairs for valid Basic
authorization fields. `BasicAuthHeaderValue` creates the value used by
`Request.SetBasicAuth`; `AddCookieHeaderValue` adds one sanitized cookie to an
existing `Cookie` header value, matching `Request.AddCookie` quoting and
separator behavior. `RequestFormValue` and `RequestPostFormValue` provide
first-value access with standard form precedence: URL-encoded POST, PUT, and
PATCH bodies are checked first; `RequestFormValue` then checks the query
before multipart text fields, while `RequestPostFormValue` never falls back to
the query. Multipart file parts are skipped. The boolean result from
`RequestCookieValue`, `RequestFormValue`, and `RequestPostFormValue` distinguishes
a missing item from a present empty value. `RequestPostFields` snapshots every
URL-encoded field regardless of method and multipart text fields; other content
types produce an empty map. URL-encoded duplicates keep the last value, while
multipart duplicates keep the first and files are skipped, matching
`W.Posts.FromContext`. Malformed multipart bodies return an empty map and
`false`. These helpers take the complete body already read by the server
adapter; existing `RequestInput*` and `RequestField*` precedence is unchanged.
`RequestParseForm` separately mirrors the buffered part of
`net/http.Request.ParseForm`: it returns a `Form` map and a `PostForm` map whose
values are arrays of strings. It reads URL-encoded bodies only for POST, PUT,
and PATCH, and appends query values after body values. Malformed semicolon or
percent-encoded pairs are skipped while valid values are retained; its boolean
is false if any pair was malformed. The caller supplies the already-buffered
body and is responsible for applying a body-size limit. This adapter does not
read or cap streams, report body-reader errors, surface Go MIME Content-Type
parse errors, or parse multipart bodies. Missing and unknown valid content
types leave the body unparsed. The shared fixture covers 15 ParseForm cases
from Go's request tests, including POST/PATCH/PUT/GET semicolon-query handling,
body-over-query ordering, duplicates, malformed form pairs, and methods or
content types that skip the body.
`WriteRequestHead` serializes a prepared HTTP/1.1 request head with Go's
default method and User-Agent behavior and sorted, sanitized headers. It
replaces CR/LF in User-Agent, empties invalid direct-request Host values, and
removes IPv6 zone identifiers; callers provide the already-derived RequestURI
and IDNA-normalized Host. For a complete request,
`WriteRequest` writes a buffered body with a derived Content-Length or an
optional single-chunk HTTP/1.1 body, and ignores caller-supplied managed framing
fields. It emits zero length for empty POST/PUT/PATCH requests and a terminal
zero chunk for an empty chunked request. The shared body tests compare these
W2/http bytes with Go's `Request.Write`, including UTF-8 byte counts and
chunked bodies. `WriteProxyRequest` builds absolute-form targets from prepared
scheme/host/request-target parts, including CONNECT when a scheme is present;
a scheme-less CONNECT uses authority form only for an empty URL path. It returns
false without writing when Host contains invalid bytes, matching Go's
error-before-write behavior. Ten shared cases compare this with Go's
`Request.WriteProxy`; 18 more cases compare `ValidRequestHost` against the
same Go writer, including accepted non-ASCII bytes and rejected whitespace,
URL separators, and CRLF injection. It does not parse URLs, perform IDNA
conversion, or open a proxy connection.
`WriteRequestWithClose` and `WriteProxyRequestWithClose` add Go's
`Request.Close` wire field while preserving the existing writer APIs. Five
shared cases adapted from `requestwrite_test.go` compare complete request and
proxy-request bytes for chunked GET, close plus chunked/fixed POST, empty
chunked POST, and empty PATCH. They check the exact position of
`Connection: close`, framing headers, request line, and body bytes.
The pinned `goose-http` client has a separate fixed-length buffered writer; it
rejects caller-supplied Content-Length/Transfer-Encoding
and cannot emit chunked request bodies. Streaming bodies, trailers,
opaque URL handling, stream read/close failures, and destination write failures
remain outside W2/http's buffered serializer.
The shared tests adapt applicable cases from Go's `net/http/request_test.go`,
`net/http/readrequest_test.go`, and `net/http/cookie_test.go`: 49
request/query/form cases, 10 parsed request-field cases (`Method`,
`RequestURI`, `Host`, `UserAgent`, and `Referer`), plus 10 `ReadRequest`
field/body cases checking protocol and connection metadata, framing, fixed and
chunked body bytes, and a parsed trailer, 9 raw-header cases covering
`Header.Get` and `Header.Values`, 32 token cases adapted from
`net/http/header_test.go`, 14 inbound cookie-value cases, seven `Cookies` and
`CookiesNamed` cases including `Cookie.Quoted`, and four combined-cookie
count-limit cases, 15 inbound Basic
authorization cases, 4 `SetBasicAuth` cases, eight rows covering Go's four
`AddCookie` cases, 12 `Cookie.Valid` cases, 16 `Request.Write` head cases,
12 request-body framing cases, 10 proxy-form request cases, 18 request-host
validation cases, and five exact-wire
`Request.Write`/`Request.WriteProxy` cases,
10 `ParseCookie` cases, 36 `ParseSetCookie` cases, 30 cookie serialization
cases adapted from Go's `TestWriteSetCookies`, 17 `ParseHTTPVersion` cases,
50 `DetectContentType` cases, six `http.Error` cases, four
`Response.Cookies` header collections, 45 response-read cases, 40
response-read error cases, 12 `Response.Location` cases, 16 `ParseTime` cases,
44 raw request-parser cases, 18 request-framing cases, two response-body
boundary cases adapted from Go's `TestReadResponseCloseInMiddle`, 10 multipart
file cases, and four combined multipart request cases. The combined cases
exercise Go's `TestMultipartRequest` behavior through `FormValue`,
`PostFormValue`, and `FormFile` on the same body: query/body precedence,
duplicate text fields, GET multipart parsing, file-only values, and empty
filenames treated as text. The counts
exclude auxiliary fixture rows that provide header fields for other cases, and
the 3000/3001-pair `ParseCookie` and `Request.Cookies` limit boundary checks.
The cookie-limit target also compares `GODEBUG=httpcookiemaxnum` values `1`,
`2`, `0`, a negative value, an invalid value, and repeated settings.
The `Request.Write` cases include Go's `TestRequestBadHostHeader` and
`TestRequestBadUserAgent`, and the parser covers `TestStarRequest`. Go's
reader-based `NewRequest` length/get-body inference and `MaxBytesReader`'s
streaming limit behavior have no Goose equivalent: this adapter accepts
buffered bodies and does not expose `io.Reader` semantics.
`W2Http::RequestCookieValues`, `RequestCookiesNamed`, and `RequestCookies`
match `net/http`'s 3000-pair default: they count semicolons plus one across
every Cookie field before filtering by name, and return no matches when the
configured limit is exceeded. `ParseCookie`, `RequestCookiesNamed`,
`RequestCookies`, `RequestCookieValues`, and both response-cookie adapters read
`GODEBUG=httpcookiemaxnum` at call time.
The last matching setting wins, invalid or empty values use the 3000 default,
and zero means unlimited, matching Go's behavior.
The multipart fixtures compare Goose's
`RequestMultipartFile` with Go's `Request.FormFile`, including repeated file
fields, file order, empty and missing filenames, malformed multipart tails,
and basename handling for path-like filenames. They also cover repeated and
absent headers/cookies, case handling, empty values, query decoding,
URL-encoded method and content-type rules, malformed bodies, and request
framing. Go's `http.ReadRequest` and Goose's `http::parse` agree on 34 of the
44 parser cases. The added Go `TestStarRequest` input verifies that Go accepts
an asterisk-form M-SEARCH request without Host; the pinned Goose parser rejects
it under its HTTP/1.1 Host requirement. The paired writer case checks its
bodyless outgoing wire format. The standalone Goose parser also rejects all
four tested `CONNECT` forms, `NOTIFY *`, the HTTP/2 `PRI` preface, and one
valid chunked request that also carries a numeric `Content-Length`; Go accepts
that request and ignores the field. When Goose rejects a non-`OPTIONS`
asterisk-form request, `W2HttpServer::ParseRequest` validates an equivalent
`OPTIONS *` copy, then restores the original method and target; a live Go
server case covers `NOTIFY *` among 96 shared server-status cases, including
CONNECT authority with matching and conflicting Host fields, CONNECT path
form, absolute-form Host precedence, and Go's lenient Host-byte set. For the
chunked request, the adapter removes `Content-Length`
from a validation copy, accepts it, and preserves the original request
slices. A completed
matching multipart text field is retained if a later part is malformed; an
unterminated matching field is discarded, as in Go's `net/http` behavior. The
underlying Goose `http::parse` rejects raw invalid percent escapes.
`W2HttpServer::ParseRequest`
validates malformed query escapes through an encoded copy and returns the
original target, so `RequestParseForm` can retain valid query pairs and report
the same partial error as Go; malformed path escapes remain rejected.
For every complete request each parser accepts, the suite also checks every
header prefix before `\r\n\r\n`: each prefix stays incomplete, and the complete
header parses. Twenty cases based on Go's `transfer_test.go` compare parsed
Content-Length and chunked framing, including empty, signed, duplicate,
overflow, and maximum-int64 lengths plus invalid, repeated, and combined
Transfer-Encoding values. The standalone Goose parser rejects the Go-valid
maximum-int64 Content-Length because it limits the decimal field to 18 digits;
it also rejects Transfer-Encoding together with Content-Length as a safeguard
against request smuggling. `W2HttpServer::ParseRequest` compensates with a
checked `i64` pre-scan: it normalizes longer valid lengths in a parser copy,
applies Go's textual duplicate-value rule, and removes `Content-Length` from
that copy when valid chunked framing overrides it. It then returns request
slices into the original input. The server adapter lifts the standalone
parser's body limit, matching Go's acceptance of large declared lengths. A transfer-coding
chain ending in `chunked` returns 501 from Goose and a parse error from Go.
The 10 `ReadRequest` field/body cases check Go's `Close`, `ContentLength`, and
`TransferEncoding` against Goose's `keep_alive`, declared `body` length, and
`chunked` fields. Both sides also consume the same fixed-length and chunked
body fixtures; these verify that fixed-length reading leaves following bytes
alone and that the chunked trailer value is available after the final chunk.
Goose keeps the request target as sent and exposes its parsed URL fields via
`RequestURLComponents`, with `RequestURLIsAbs`, `RequestURLHostname`, and
`RequestURLPort` matching those `url.URL` methods. It does not return Go's
`url.URL` type. Its incremental `read_body` state machine does not expose the
general `io.ReadCloser` methods or read/close error semantics of `Request.Body`.
`W2Http::ParseHTTPVersion` matches Go's exact `HTTP/X.Y` shape and returns
zero values for malformed, signed, multi-digit, or otherwise unsupported forms;
17 shared cases use Go's `request_test.go` table.
`W2Http::DetectContentType` mirrors Go's MIME signature order and text/binary
fallback over the first 512 bytes. Fifty shared cases adapt `sniff_test.go` and
cover extra PDF, PostScript, BOM, web font, archive, and HTML/XML fallback
signatures; a separate case checks the 512-byte cutoff. `W2Http::FinishResponse`
applies that sniffing to a nonempty buffered body if the caller has not already
written `Content-Type` and the response does not have a nonempty
`Content-Encoding` or `Transfer-Encoding`, then delegates body framing and
HEAD/status suppression to goose-http for ordinary replies. Write
`Content-Encoding` and `Transfer-Encoding` before calling the helper; an absent
or empty value still permits sniffing, while any nonempty value suppresses it.
An otherwise unframed empty response gets `Content-Length: 0` to match Go's
`TestContentLengthZero` on HTTP/1.0 and HTTP/1.1; HEAD, bodyless statuses,
explicit lengths, and nonempty Transfer-Encoding are excluded.
Transfer-Encoding also suppresses the automatically derived Content-Length.
For HTTP/1.1, `FinishResponse` keeps a non-identity coding field, adds
`Transfer-Encoding: chunked` unless the value is exactly `chunked`, and frames
the supplied already-coded body as one chunk plus the terminating chunk. An
exact `identity` value is omitted and sends the raw body; an explicit
Content-Length is retained, and default Content-Type sniffing stays suppressed.
This matches Go's `TestNoContentLengthIfTransferEncoding`,
`TestHandlerSetTransferEncoding{Chunked,Gzip}`, and the fixed-length part of
`TestIdentityResponse`. Eight shared cases check empty, identity, `foo`,
`chunked`, and `gzip` responses, exact chunk framing, and the absence of
automatic Content-Type/Content-Length where appropriate; HEAD, 204, and 304
responses suppress Transfer-Encoding and the body. The helper buffers the
whole body and does not perform gzip coding itself. Pass `content_type_set=true`
when the header already exists, including an explicitly empty value. Fifty
shared cases adapted from Go's `TestServerContentTypeSniff` compare the response
header and exact body; extra
cases check the 512-byte cutoff, empty bodies, 204/304 body suppression, an
explicit type on 204, and the explicit-empty-header rule from
`TestServerIssue5953`. Five more shared cases check absent, empty, gzip, zlib,
and nonstandard `Content-Encoding` values while verifying exact body bytes.
GET and HEAD shared raw-response cases adapt
`TestNoContentLengthIfTransferEncoding`.
Thirteen more cases cover body lengths 0, 1, 511, 512, and 513, signatures at
and across the sniff limit, and empty-body server behavior. Go's live
`ResponseWriter` oracle repeats each through whole writes, bytewise writes,
`io.Copy` from a `bytes.Buffer`, a reader-only wrapper, and a one-byte reader;
Goose's buffered response helper checks the same final body and content type.
Raw `http::finish` does not sniff automatically, so use this W2 helper when
matching Go's default is desired. Streaming writes and flush-time behavior
remain outside this buffered adapter.
`W2Http::WriteErrorResponse` follows `net/http.Error`: it removes a supplied
Content-Length, overwrites Content-Type and X-Content-Type-Options, preserves
other headers, and appends one newline to the message. Six shared server
fixtures cover overwritten and absent headers, a custom status, retained
Content-Encoding, empty text, an existing newline, HEAD, and 204 body
suppression.
The request fixtures target the helper APIs exposed by `W2/http`. The optional
`W2HttpClient::Do` adapter adds a buffered HTTP client over `goose-http` and
follows Go's default redirect policy; it defaults an empty method to GET and
rejects invalid HTTP method tokens before dialing. Like `net/http.Client`, it
derives Basic `Authorization` from destination URL userinfo unless a non-empty
explicit value is supplied. Redirects derive credentials from each target URL;
explicit authorization follows the standard sensitive-header redirect policy.
`DoWithCookieJar` adds caller-supplied cookie-jar callbacks. `DoWithTrailers`
returns an owned, grouped trailer list for the final response, including
declared fields without values. `DoWithRequestTrailers` sends a buffered request body with chunked
framing and sorted trailer declarations; repeated values and declared keys
without values are supported. It rejects invalid trailer names and control
bytes before opening a connection. Six shared Go/Goose cases cover those
behaviors through a local HTTP peer. `DoWithHTTPProxy` sends HTTP URLs through
an explicit `http://` or `https://` proxy using absolute-form request targets.
It also sends HTTPS URLs through an HTTP proxy with CONNECT, then verifies the
target certificate and hostname using the session's TLS context.
`DoWithTLSClientServerName` mirrors `Transport.TLSClientConfig.ServerName`: it
keeps the URL host for peer selection and the HTTP Host field while using the
supplied name for TLS SNI and certificate verification on direct HTTPS
requests. Proxy-specific entry points continue to derive the TLS name from the
URL host. Callers can
provide `Proxy-Authorization` as a request header. When the proxy URL contains
userinfo, Basic credentials are added for HTTP proxy requests and CONNECT;
they override a static CONNECT value, matching Go's `Transport` behavior.
`DoWithHTTPProxyConnectHeaders` sets validated headers on HTTPS CONNECT only,
matching Go's `Transport.ProxyConnectHeader`; those fields do not reach the
tunneled origin request. `DoWithHTTPProxyGetConnectHeaders` lets a callback
build those fields from the proxy URL and target authority, matching the
header-selection portion of `Transport.GetProxyConnectHeader`. W2 has no
request context for the callback; it runs before dialing and returns the first
redirect response so target-specific headers are not reused for another host.
`DoWithHTTPProxyOnConnectResponse` exposes the proxy URL, target authority,
status, and raw CONNECT response headers before the 200 check. Returning an
error closes the connection and fails the request; shared cases cover accepted
200 and callback-rejected 403 responses, matching `TestOnProxyConnectResponse`.
`DoWithHTTPProxyMaxResponseHeaderBytes` applies one explicit limit to both the
CONNECT response and the tunneled response. A 1 KiB malicious infinite CONNECT
response is rejected and its socket is closed, matching
`TestProxyWithInfiniteHeader`. A stalled CONNECT response also times out and
closes the proxy socket, matching the cleanup behavior in
`TestTransportProxyHTTPSConnectLeak`; the external Go parity test uses a
short dialer read deadline because that Go test shortens an internal timer
through a private hook, while Goose uses its session read timeout.
`DoWithSOCKS5Proxy` supports `socks5://` and `socks5h://` URLs with either the
no-auth method or RFC 1929 username/password authentication from URL userinfo.
Userinfo is percent-decoded before authentication, and each credential must be
1–255 bytes. It sends IP literals as SOCKS address bytes and hostnames as domain
names for proxy-side resolution; HTTPS uses the session's TLS trust and
hostname checks. Each request opens a fresh tunnel; HTTP/2 is not implemented.
`DoWithProxyFromEnvironment` preserves SOCKS5 userinfo when selecting the
environment proxy.
Shared Go/Goose cases cover HTTP and HTTPS proxies for HTTP targets, a
`TestTransportProxy`-style CONNECT for GET and HEAD, target trust and hostname
failures, static and callback-selected CONNECT-only headers, proxy URL
credentials, and a proxy's 407 rejection. Four SOCKS5 cases cover HTTP over
IPv4, HTTP with a DNS hostname, HTTPS over IPv4, and percent-decoded RFC 1929
credentials, matching the HTTP/1 part of Go's `TestSOCKS5Proxy`.
`ProxyFromEnvironment` reads `HTTP_PROXY`,
`HTTPS_PROXY`, and `NO_PROXY`, preferring uppercase values and falling back to
lowercase. It defaults a proxy written as `host[:port]` to `http://`, selects
by target scheme, bypasses localhost/loopback, and supports `NO_PROXY` wildcard,
exact and suffix domains, IPv4 and IPv6 literals/CIDRs, and optional ports.
Shared rows cover IPv6 subnet hits, misses, and exact `/128` matches. It rejects
an HTTP proxy from CGI environments where `REQUEST_METHOD` is set.
`ProxyFromEnvironmentValues` accepts explicit values
for deterministic parity tests; shared rows are checked against Go's actual
`net/http.ProxyFromEnvironment` in isolated processes. `DoWithProxyFromEnvironment`
applies that selection to each redirect. A live integration confirms an
environment-selected `socks5h` proxy carries a domain target through the SOCKS
tunnel. HTTPS targets also work through HTTPS proxies: the client validates
the proxy TLS peer, sends CONNECT inside that TLS connection, then validates
the target TLS peer inside the tunnel. The redirect/TLS integration exercises
redirects, CONNECT-only headers, an upload, certificate rejection, the overall
timeout, and an environment-selected `HTTPS_PROXY` tunnel to a non-loopback
`example.com` target through that nested connection. Six shared
cases adapt Go's `TestRequestInvalidMethod`: GET and M-SEARCH are sent, while methods
with spaces, slash, CRLF injection, or non-ASCII bytes are rejected before the
peer receives a request. A shared 45-row fixture compares redirect
status/method/body rules against Go's `http.Client`; Goose checks the same
policy rows and sends 37 supported method cases through a local HTTP peer.
Eight rows for the arbitrary `MADEUPMETHOD` token remain policy-unit cases
because Node's HTTP parser rejects that method before the integration handler
can inspect it. A shared 16-row fixture ports the multi-hop POST and DELETE
sequences from Go's `TestPostRedirects` and `TestDeleteRedirects`, checking
final status and each hop's method, body, and Content-Type in both Go and
Goose. Three shared cases also port Go's `TestClientHeadContentLength`,
checking explicit, zero, and absent Content-Length while the response body
stays empty. Separate shared fixtures cover 14 Referer cases and 18
sensitive-header host-policy cases, exercising all six header names that Go
classifies as sensitive. The local integration also verifies multi-hop
body-header removal and that a 307 after a 301 does not restore the dropped
body, Go's custom `Request.Host` behavior across relative and absolute
redirects, CookieJar lookup URLs using that effective host, relative redirects
and generated Referer, redirect-body draining with same-connection reuse,
five `TestTransportUserAgent` cases for default, custom, repeated, empty, and
nil values, request/response `Connection: close`, fixed/chunked
`TestTransportReadToEndReusesConn` socket reuse, and `CloseIdleConnections`
forcing the next Goose request onto a fresh socket, explicit
Referer, HEAD body
suppression, chunked-framed HEAD responses with same-socket reuse, same-domain
credential forwarding, sticky stripping after a cross-domain hop,
missing and invalid Location values, and Go's ten-redirect limit including
the retained last response. Nine shared `TestTransportRejectsInvalidHeaders`
rows compare valid and invalid field names and values; Goose rejects invalid
headers before opening a socket. One hundred empty 200 responses and four 204
responses also confirm that Go and Goose reuse their HTTP/1 connection, covering
Go's `TestChunkedNoContent` empty-response transport case. Eleven shared response-sequence
fixtures cover Go's `TestTransportReading100Continue`,
`TestTransportIgnore1xxResponses`, and `TestTransportTreat101Terminal`: `100`
and unknown `123` responses are skipped before the final response, ten interim
responses are skipped in one exchange, and `101` is returned as terminal. The
same fixture ports `TestTransportResponseHeaderLength` and
`TestTransportLimits1xxResponses`: a response header under a configured cap is
accepted, while an oversized final header and cumulative oversized interim
headers fail before a response is returned, including Go's 1 MiB header with
a 512 KiB cap case. `DoWithGot1xxResponse` delivers
each nonterminal 1xx status and its raw CRLF-separated header lines; the shared
ten-response case verifies callback delivery resets Go's per-response header
limit, and a callback error aborts after its first 1xx.
`InformationalHeaderValue` provides case-insensitive field lookup. The `101`
session is closed after its status and headers are read because Goose
does not expose a duplex protocol-switch body. The shared `100` case exercises
interim parsing with a buffered request body; the separate Expect-Continue
cases verify the request-body gate and timeout against Go's transport.
The `TestTransportEmptyMethod` case also confirms that an
empty method is sent as `GET`; nonnumeric ports and a missing URL host are
rejected before dialing. A fifth response sequence ports
`TestTransportIgnores408`: a stray `408` after a complete `200` response does
not replace its status or body. `TestTransportRejectsSignInContentLength`
confirms `Content-Length: +3` fails before returning a response. A policy check
covers Referer behavior across an HTTPS-to-HTTP-to-HTTPS chain. The custom Host
case from `TestRequestSanitization` verifies that CRLF injection is removed and
that valid Unicode host overrides are sent as IDNA A-labels.

Six shared TLS scenarios cover a CA-trusted IP certificate, rejection by
system roots of an untrusted certificate, rejection of a trusted certificate
for the wrong hostname, `TestHTTPSClientDetectsHTTPServer`, and
`TestTransportUsesTLSConfigServerName` with a URL host distinct from the
certificate name, plus rejection when the override itself mismatches. The
Goose TLS peer is TLS 1.3 and uses the generated certificate as its test CA.
Two shared
timeout scenarios compare Go `Client.Timeout` while waiting for response
headers and while reading a partial body with Goose's session wait limit in
those phases. Goose detects
both timeouts, but its buffered `Do` returns an error with status zero; Go
returns the body-phase response headers and the bytes read before the timeout.
A separate `DoWithResponseHeaderTimeout` option ports the HTTP/1
`Transport.ResponseHeaderTimeout` behavior. Eight shared Go/Goose cases cover
fast/slow/fast responses, a delayed body that exceeds the header deadline, a
disabled deadline, a delayed 103 followed by a stalled final response, and a
two-hop redirect whose per-hop waits are each below the limit while their sum
exceeds it. The deadline starts after request transmission, continues across
partial and informational headers, resets for each redirect request, and is
removed once final headers arrive so the Session timeout governs body reads.
Goose reports the header timeout with `ETIMEDOUT` and the call name
`timeout awaiting response headers`.
`DoWithClientTimeout` applies one overall deadline to direct HTTP/1 requests.
`DoWithHTTPProxyClientTimeout`, `DoWithSOCKS5ProxyClientTimeout`, and
`DoWithProxyFromEnvironmentClientTimeout` apply the same budget through explicit
HTTP proxy, SOCKS5, or environment-selected proxy requests. The deadline covers
connection or tunnel setup, request writing, buffered response reading, and all
redirect hops. Shared Go/Goose cases cover timeout before headers,
timeout while a response body is incomplete, fast completion, and two redirect
hops that each fit the budget but exceed it together. A stalled TLS peer also
checks that this deadline bounds the handshake. A shorter Session timeout
still takes precedence. Stalled HTTP-proxy CONNECT and SOCKS5 target responses
compare Go's timeout result, and Goose integration confirms the stalled proxy
sockets close; the SOCKS5 environment-selected route is covered too.
Every client option wrapper also accepts an optional final `client_timeout_ms`
argument, so TLS server-name, response-header limits/timeouts, Expect-Continue,
HTTP/SOCKS/environment proxies, request and response trailers, redirect policy,
CookieJar, Got1xxResponse, and proxy CONNECT callbacks can share the same
overall deadline. Existing calls omit it and keep their previous behavior. A
shared five-case Go/Goose fixture checks timeout composition across redirect
policy, CookieJar, request/response trailers, and Got1xxResponse; proxy CONNECT
timeout checks cover the Session deadline, the overall client deadline, and
the callback-bearing wrapper.
The Goose adapter buffers response bodies, so a body timeout returns an error
and status zero from these timeout helpers; Go returns
the response headers first and reports the timeout while the caller reads the
body. Goose reports `ETIMEDOUT` with the call name `Client.Timeout exceeded`,
without Go's `url.Error` and `context.DeadlineExceeded` wrapping.
A stalled local TLS peer also ports `TestTransportTLSHandshakeTimeout`; the Go
transport's handshake timer and Goose's session wait limit both fail before
the peer can send an HTTP response.

`W2HttpClient::DoWithCookieJar` exposes Go `Client.Jar`-style callbacks before
each request and after responses with valid `Set-Cookie` fields. On request
events, the callback appends cookie name/value/quoted triples with
`CookieJarPush`; on response events, it receives the valid raw cookie lines to
store. `W2HttpCookieJar::CookieJar` supplies an optional worker-local store with
RFC 6265 host/domain/path matching, expiry and deletion, secure-cookie rules,
replacement, and longest-path/creation-order sorting. Call `SetCookies` from a
response event and `Cookies` from a request event when those operations are
outside the same generic callback. `Cookies` is read-only: expired entries are
skipped and the next `SetCookies` call removes them. Its returned triples
borrow the jar's storage and remain valid only until its next mutation. The
current Goose ownership checker rejects calling `SetCookies` on a captured
multi-array jar from inside a `DoWithCookieJar` callback. Use
`DoWithOwnedCookieJar` to pass the store directly; it applies response cookies
before following redirects and selects cookies for each next request. It owns
copies of request fields so jar mutation cannot invalidate borrowed input. The
default jar matches Go's `cookiejar.New(nil)` behavior. `SetPublicSuffixRules`
adds an owned ASCII public-suffix rule set using exact (`co.uk`), wildcard
(`*.ck`), and exception (`!www.ck`) rules. Cookie acceptance and site keys use
the configured rules, including during automatic redirects. Invalid rules and
policy changes while cookies exist are rejected; `Reset` clears cookies but
keeps the configured policy. Callers can supply the rules shipped with their
chosen PSL implementation. The 262-action shared Go/Goose fixture uses
Go's `net/http/cookiejar` as the oracle for default paths, nested subdomain
scope, invalid and case-insensitive domain attributes, exact IP-domain
matching, IDNA host/domain matching, malformed Unicode/IPv6 domain attributes,
nil-PSL host-bucket isolation, the standard library's default-path edge cases,
path boundaries and ordering, expiry/deletion, secure localhost cookies,
quoted values, and host canonicalization. It includes cases adapted from Go's
`ChromiumBasics`, `ChromiumDomain`, and `ChromiumDeletion` tests, plus
`TestIssue19384`'s empty/all-dot host regression. Tests that inject a custom
`PublicSuffixList` use a custom Go PSL oracle and verify exact, wildcard,
exception, public-suffix-host, and cross-site cases; a live redirect confirms
that `Domain=co.uk` is rejected before the next request. Goose client
integrations send cookies selected from a preloaded owned jar across
automatic redirects and verify the final Cookie header; a second test exercises
`DoWithOwnedCookieJar` replacing cookies automatically between redirect hops,
while a stopped-hop test checks the same storage updates explicitly. Separate callback tests check
response-update/deletion policy, event order, valid-cookie filtering, and Go's
`Header.Get("Cookie")` merge behavior when jar cookies meet repeated explicit
Cookie fields. A four-hop sequence switches between
two hosts and verifies that the callback receives each redirect URL and that
host-scoped cookie state is not leaked across hosts. A custom `Host` case
verifies that jar callbacks use the overridden authority on relative redirects
and return to the URL authority after an absolute redirect.
Shared `TestClientRedirects` callback cases also verify the pending response,
the `via` count, POST-to-GET conversion, last-response selection, rejection
with the redirect response preserved, and a custom policy that follows 15 hops
despite Go's default ten-hop limit.

This adapter takes an already-buffered body, so any nonempty body can be
replayed for 307/308; it cannot represent Go's non-replayable reader without
`GetBody`. The caller owns the `Session`, including its per-connect/send/read
wait limit. All option wrappers can compose their behavior with an overall
client timeout. Cookie-jar persistence, public-suffix enforcement, and
request-context cancellation, body streaming/close behavior, transport retries
and multi-connection pooling remain outside this client surface.
The corresponding Go tests are outside the adapter contract: automatic HTTP/2
(`TestTransportAutomaticHTTP2*`); bidirectional CONNECT and protocol upgrades
(`TestTransportCONNECTBidi`, `TestTransportCONNECTRejected`,
`TestTransportResponseBodyWritableOnProtocolSwitch`);
context cancellation (`TestClientDoCanceledVsTimeout`, `TestTransportCancelRequest*`);
streaming body read/close lifecycles (`TestTransportBodyReadError`,
`TestTransportCloseResponseBody`, `TestClientCallsCloseOnlyOnce`); custom dial
hooks and transport tracing (`TestTransportDialContext*`,
`TestTransportDialTLS*`, `TestTransportEventTrace*`); and pooled connection
limits, concurrency, and automatic idle eviction (`TestTransportConcurrency`,
`TestTransportMaxConnsPerHost*`, `TestTransportIdleConnTimeout`). W2 buffers
request and response bodies and reuses the single HTTP/1 socket held by a Goose
session when keep-alive permits. `CloseIdleConnections` closes that idle
socket; the adapter does not manage Go Transport's multi-connection pool,
concurrent request limits, or automatic idle timeout. Tests that inject a
custom `RoundTripper`, such as `TestClientRedirectResponseWithoutRequest`, also
have no W2 equivalent. `responsecontroller_test.go`'s Flush, Hijack, socket
deadline, and full-duplex controls are outside W2's buffered request/reply API.
The internal proxy cache-key tests in `proxy_test.go` likewise have no public
Goose helper to exercise.
`W2HttpClient` automatically requests gzip when the caller has no nonempty
`Accept-Encoding`, the method is not HEAD, and Range is absent. It transparently
decodes only a gzip response it requested itself, then removes
`Content-Encoding` and `Content-Length`, matching `net/http.Transport`. Explicit
nonempty encoding preferences pass through without automatic decoding. An
explicit empty value still triggers Go-compatible automatic negotiation and
the caller's header slice is left unchanged. The Gotro-owned decoder uses the
system zlib runtime when available and caps decoded output at the Goose
session's response-body limit; if zlib is unavailable, W2 does not advertise
gzip support. Because this API buffers the response, gzip read failures are
returned from `Do` alongside the parsed status instead of later from
`Response.Body.Read`. Shared Go/Goose fixtures cover fixed-length and chunked
bodies, empty and explicit request values, HEAD, Range, case-insensitive and
compound encodings, concatenated members, one-level decoding, and malformed
streams.
`W2HttpClient::DoWithRedirectPolicy` adds a `CheckRedirect`-
style callback with current/next URL and method, response status, and redirect
chain counts. It can follow, return the last response, or reject with an error;
custom callbacks can allow more than Go's default ten-redirect limit. The
callback cannot mutate next-request headers, and a rejection returns the
buffered response alongside the policy error. Go's
generated Referer is suppressed on an HTTPS-to-HTTP downgrade, while an
explicit Referer header is preserved when redirect headers are copied, matching
`net/http.Client`. A live TLS-to-HTTP redirect check covers that distinction.
Sensitive-header redirect forwarding also follows Go's exact ASCII host
comparison behavior. `W2::RequestURL` retains Go's raw `RequestURI`.
`RequestClone` fills a caller-owned `RequestSnapshot` with an owned method,
target, and raw header block plus parsed scalar framing fields. Six shared
header cases and ten parsed-request cases use Go `Request.Clone` as the
deep-copy oracle, including fixed-length and chunked requests, connection
close behavior, and `Expect: 100-continue`. Goose tests also mutate the source
request buffer to check clone independence. Goose's compact request has no
`context.Context`, parsed trailer map, or body reader, so those parts of Go's
request-lifetime behavior remain separate. `RequestURLComponents` fills a
caller-owned `RequestURLInfo` root struct with
the parsed scheme, opaque data, user and password presence, host, decoded and
raw path, `OmitHost`, `ForceQuery`, and raw query. It preserves Go's nil versus
empty `URL.User` distinctions with `UserPresent` and `PasswordSet`. Twenty-one
shared Go/Goose fixtures cover origin, absolute, CONNECT, and asterisk forms,
including IPv6 zones, escaped hosts, opaque targets, and request-target `#`
handling. `RequestURLPath` and `RequestURLRawQuery` return copies of the
corresponding parsed fields. `RequestURLEscapedPath` matches
`url.URL.EscapedPath`, preserving a valid raw-path hint or escaping the decoded
path. `RequestURLEscapedFragment` matches `url.URL.EscapedFragment`, preserving
`RawFragment` only when it is a valid escaping of `Fragment`; otherwise it
uses fragment-specific escaping. Fourteen shared direct URL values cover empty,
Unicode, reserved, malformed, and mismatched raw-fragment cases.
`RequestURLString` matches `url.URL.String` for the represented fields,
including opaque URLs, host and userinfo escaping, `OmitHost`, relative paths,
queries, and fragments. Sixteen shared direct URL values cover those URL forms.
`RequestURLJoinPath` has parsed-URL and string-base overloads matching Go's
`URL.JoinPath` and `url.JoinPath`. Both join already-escaped elements with Go's
slash and dot-segment cleanup while preserving the other URL fields and a
requested trailing slash. The parsed-URL form leaves its copied base unchanged
for malformed element escapes; the string-base form returns false and clears
its output for an invalid base or element. A shared 29-case fixture compares
both Go forms, including empty and relative bases.
`RequestURLMarshalBinary` and `RequestURLAppendBinary` emit URL string bytes;
the append helper retains a caller-provided prefix. `RequestURLUnmarshalBinary`
parses into temporary state and leaves its destination unchanged on failure.
All three are checked against the 17 direct URL string cases, with an extra
invalid-input preservation case.
`RequestURLRedacted` matches `url.URL.Redacted`, replacing only a present
password with `xxxxx` before formatting. Nine shared cases cover missing,
empty, nonempty, and ignored password values, plus opaque URLs.
`RequestURLRequestURI` matches `url.URL.RequestURI`, including opaque targets,
empty-path slash fallback, and forced queries. Thirteen shared request cases
plus three direct URL values cover origin, absolute, CONNECT, asterisk, opaque,
and forced-query behavior. The result exposes URL fields rather than Go's
`url.URL` type; `RequestURLIsAbs`,
`RequestURLHostname`, and `RequestURLPort` mirror those common methods. Other
`url.URL` methods are not exposed. Sixteen additional shared cases verify
`EscapedPath`, plus a direct non-ASCII `Path` case. Three more shared cases
verify that raw UTF-8 request targets keep their original `RequestURI`, decoded
path, and raw query while matching Go's parser behavior.
`RequestClone` does not provide Go's context propagation or streaming body
lifecycle.
ServeMux matching returns named
path/value pairs through its separate helper instead of storing Go's
`Request.PathValue` map. Reader inference and `GetBody` remain unavailable for
buffered request bodies. `W2::RequestHeaderClone` returns an owned `X::Any`
map of canonical names to ordered string arrays, matching the values and
duplicate handling of Go's `Request.Header.Clone`; Goose does not expose the
same static map-of-slices type.
Go's five `TestTransportExpect100Continue*` outcomes are covered: send after
100, send after early 200/500 when the connection remains open, skip the body
for an early close response, and send after the configured wait expires.
`DoWithExpectContinueTimeout` configures that wait in milliseconds; the other
client entry points use a one-second default. The body is buffered by the
caller, so streaming request readers and `GetBody` semantics remain outside
this adapter; request trailer values are final when this API is called rather
than being mutated while a reader streams. `W2HttpClient::DoWithMaxResponseHeaderBytes`
provides the Go transport's aggregate response-header cap, counting interim
1xx blocks; a nonpositive value uses Go's 10 MiB default.
`TestTransportDoesNotLimitDelivered1xxResponses` is covered through
`DoWithGot1xxResponse`. W2 keeps Go's two Unicode host forms separate: the
request `Host` uses the case-preserving Punycode form, while transport lookup
and the default TLS server name use a lowercased A-label. Shared cases cover
Go's distinct `BÜCHER.example` outputs (`xn--BCHER-2pa.example` in `Host`,
`xn--bcher-kva.example` for dialing), Cyrillic, `bücher.example`, fullwidth
ASCII letters, and the U+3002 dot separator. The Goose integration checks the
emitted `Host`; Go's paired test checks `GetConn`, custom `DialContext`, and the
request `Host`. The shared redirect policy fixture checks Unicode/Punycode
same-host and subdomain handling. Goose does not expose Go's per-host resolver
callback or `DNSStart`/`DNSDone` trace events. A separate TLS 1.3 integration
verifies Punycode SNI and certificate name against a local trusted certificate;
Goose's HTTP/2 branch of Go's test is not covered. Lookup mapping covers case,
fullwidth ASCII, Unicode dot separators, and the UTS #46 ignored code points
U+00AD, U+034F, U+200B, U+2060, U+FE00–U+FE0F, and U+FEFF. The local Go
transport oracle and Goose integration verify those ignored characters resolve
to the same A-label. Lookup compatibility mappings are generated from the
pinned `golang.org/x/text/unicode/norm` Unicode 15.0.0 NFKC data, then filtered
by Go's local `net/http` transport oracle so a mapping is included only when the
NFKC form and the original code point resolve to the same dial address. The
generator stops at a custom `DialContext` and makes no network connection.
Twenty paired cases cover the mapped compatibility examples, including
ordinal letters, superscripts, Roman numerals, ligatures, and the telephone
sign. The nontransitional deviations `ß` and Greek final sigma remain unchanged
and resolve to their expected A-labels. NFC normalization uses generated
canonical-decomposition, combining-class ordering, and composition tables, plus
algorithmic Hangul handling. The paired Go transport oracle and Goose
integration verify precomposed/decomposed `bücher`, reordered combining marks
for `ḉ`, and decomposed Hangul `각` resolve to the same A-label. Regenerate the
tables with `make -s generate-w2-idna-nfc-tables`. Other UTS #46 mapping statuses
and complete IDNA validation remain unsupported. The lookup mapper rejects
Unicode 15.0 unassigned code points, noncharacters, and private-use code points.
As in Go's `net/http`, the request path preserves the original host for transport
resolution when lookup fails, while the request `Host` continues to use the
Punycode form. `Do` derives Basic
authorization from destination URL userinfo when no non-empty explicit
Authorization is supplied.
Nine shared cases cover escaped and empty credentials, explicit-header precedence,
HTTP and HTTPS requests, and credential derivation across redirects. The
W2-owned exchange honors caller-selected
`Host` values while retaining the URL peer and TLS authority. The separate
`W2/http/server` module parses and matches Go 1.22+ `ServeMux` patterns, selects
the most-specific route from non-conflicting patterns, and returns decoded
`PathValue` pairs. `W2HttpServer::PathValue(values, name)` retrieves a named
value from those pairs and returns an empty string when the name is absent,
matching Go `Request.PathValue`. `SetPathValue` replaces a wildcard value or
adds a custom name/value pair, matching Go `Request.SetPathValue`. Returned
values borrow from the packed pair list and should be reacquired after a setter
call, which may rebuild that list.
`W2HttpServer::SelectedPattern(patterns, index)` retrieves the matched pattern
from `MatchPatterns`' index and returns an empty string for an unmatched or
invalid index, matching Go `Request.Pattern`.
`PatternsValid` checks a set for syntax errors and registration conflicts. The
95 single-pattern cases include public registration
and matching behavior adapted from valid and invalid examples in Go 1.26.11's
`pattern_test.go`, plus encoded literal paths and braces from
`TestEscapedPathsAndPatterns`. Twelve route-selection cases and thirty
conflicting/non-conflicting registration sets also compare against Go's public
`net/http.ServeMux`. Eight more cases check method
mismatch status and sorted `Allow` values, including GET's implicit HEAD support.
`MatchingMethods` returns the `Allow` value for matching hosts and paths.
`RequestOutcome` adds 47 Go-oracle cases for 307 path-cleaning and implicit
trailing-slash redirects, preserved non-empty query strings, CONNECT's
uncleaned paths, catch-all exactness, route status, and port handling. The
Sixteen `TestFindHandler` cases exercise one competing-route set across GET
and CONNECT, including the empty CONNECT path. This helper does not register
handlers or replace W2's existing Fiber route semantics; wildcard identifiers
currently use the ASCII subset of Go identifiers.
`W2HttpServer::CrossOriginProtection` mirrors Go's `Check` decisions for safe
methods, `Sec-Fetch-Site`, `Origin` host comparison, exact trusted origins,
and direct ServeMux bypass matches. Forty-nine shared policy cases and twenty
trusted-origin validation cases use Go 1.26.11 `net/http` as the oracle. Build
the caller-owned policy before serving requests: Goose does not provide Go's
concurrent mutation guarantees or generic `http.Handler` wrapper. The helper
returns a deny boolean so the caller chooses its response; invalid or
conflicting bypass patterns return false instead of panicking. The absolute
Origin parser covers hierarchical `scheme://host` URLs and common URL escapes,
not every corner of Go's `net/url` parser.
The `W2/http/server/servecontent` module adds `ServeContentBytes` for immutable
in-memory bodies. It mirrors Go's byte ranges, multipart range responses,
ETag/date preconditions, `If-Range`, error-header cleanup, content sniffing,
and common MIME extensions; the public `ParseByteRanges` helper also matches
Go's default range-count boundary: 200 ranges are accepted and 201 are ignored.
Eighty-four shared Go-oracle cases cover default HTML/HTM
lookup, HEAD and explicit Content-Type precedence, plus default and opt-in
error-header behavior using Go's public `net/http.ServeContent` as the oracle.
All 72 GET fixture rows also run as HEAD in Goose. The 58 ordinary and
single-range cases compare their fixture headers and suppressed bodies against
Go's `ServeContent`; the remaining 14 error and multipart-range cases use a
live Go server to verify GET/HEAD status and header parity plus HEAD body
suppression. Multipart boundaries and server-generated error lengths are
normalized because their framing differs between the recorder and buffered
Goose helper.
`ServeContentBytesWithOptions(..., true)`
opts into preserving `Cache-Control`, `Content-Encoding`, `ETag`, and
`Last-Modified` on range errors, matching Go's
`httpservecontentkeepheaders=1` behavior for this path; the existing
`ServeContentBytes` keeps the default cleanup behavior. The option is explicit
and does not read process `GODEBUG`. This helper accepts a canonical HTTP date
string and does not provide filesystem or `io.Seeker` support, nor the complete
platform MIME database.
Server tests for sockets, deadlines, hijacking, connection state and
request-context cancellation, plus `ResponseWriter` flush/hijack/write-state
tests, also have no equivalent Goose server hooks. `WriteErrorResponse` and
`WriteRedirectResponse` cover portable wire behavior; they do not implement Go's
server lifecycle. `FinishResponseWithoutContentLength`
mirrors a nil `Content-Length` header: it uses chunked framing for HTTP/1.1 and
close-delimited framing for HTTP/1.0 while retaining content sniffing. A shared
fixture covers GET, HEAD, empty-body, 204, and HTTP/1.0 variants. Another 96
shared cases exercise live server statuses for method, Host, protocol-version,
and header validation plus unsupported request transfer encodings. They include
extension and malformed method tokens, leading blank-line and request-line
whitespace rejection, control and high-byte Host/header fields, tab handling
in header names and values, HTTP/0.9 and HTTP/2/3 requests,
the HTTP/2 PRI preface, CONNECT authority form, opaque, empty-authority, and
userinfo-only URI targets, 9 KiB headers and request lines,
101 header fields, a 17-byte method, a body over 1 MiB, a 2 MiB header
rejected with 431, and Go's accepted LF-only request/header lines and body plus
a CORS bypass check using an LF-only request.
Four framing cases additionally cover `MaxInt64`, long
leading-zero lengths, repeated lengths whose trimmed text differs despite an
equal numeric value, and valid chunked framing alongside `Content-Length`.
Seven transfer cases verify that Go ignores empty, unsupported, and chunked
Transfer-Encoding values on HTTP/1.0, still uses an HTTP/1.0 Content-Length,
rejects a control byte in the header, and returns 501 for an empty HTTP/1.1
value and HTTP/1.1 `identity` coding. The `RequestHeader` and
`RequestHeaderValues` accessors hide
Transfer-Encoding on HTTP/1.0 and chunked requests, and hide Content-Length
when chunked framing overrides it. The Gotro-style `W2::RequestHeaders`
snapshot instead includes a normalized `transfer-encoding: chunked` entry and
omits `Content-Length` for chunked requests, consumes raw identity coding, and
synthesizes `Content-Length: 0` for empty requests other than GET and HEAD,
and `Connection: close` for non-persistent requests, matching
`W.Context.Headers`; the raw `request.fields` slice continues to
expose the original wire headers.
The adapter normalizes long valid lengths only in its validation copy and
returns original method, target, and header slices. `W2HttpServer::ParseRequest`
applies Go's default 1 MiB request-header cap and widens goose-http's standalone
parser limits to match; callers can provide a positive custom header cap. It
does not impose a request body limit, matching Go's server default. When
goose-http rejects Host bytes accepted by Go, the Goose adapter retries with a
safe Host value no longer than the original, then restores the original field
slice; invalid Host bytes and duplicate Host fields remain rejected. The Go
server accepts the PRI preface and CONNECT request with status 200. Goose's
server adapter now accepts CONNECT authority form with or without a Host
header. It validates a copy using the target authority as Host and preserves
the original method, target, and header slices; `W2::RequestHost` returns the
authority as Go does. The parser also accepts CONNECT path-form requests with
a Host header, such as the `net/rpc` `/_goRPC_` target. The underlying
goose-http parser still rejects authority form. The adapter also accepts Go's
observed `PRI * HTTP/2.0` request with status 200 and preserves its `PRI`
method, `*` target, and empty Host. It also accepts `PRI * HTTP/1.1` like Go.
The goose-http request type retains the minor version but has no `ProtoMajor`
field. `W2HttpServer::RequestProtoMajor` and `RequestProtoMinor` read both
versions from the original request line, while `RequestProtoAtLeast` mirrors
Go's protocol-threshold comparison, including 2 for the HTTP/2 PRI preface.
For LF-only requests, it normalizes only the parser's temporary request head,
counts the original wire bytes against the header cap, leaves the body and
returned raw header slice unchanged, and makes Gotro's W2 header, host, and
cookie accessors and CORS checks handle either line ending. Goose-http's direct
low-level `http::field_of` and `http::each_field` helpers still require CRLF;
use the W2 accessors when a request was accepted with LF-only lines.
Fasthttp's `Request.Read` rejects LF-only wire requests before a Gotro
`W.Context.Headers()` snapshot exists. The Go-style W2 adapter accepts LF-only
requests, but these cannot have a matching Gotro header snapshot.
Goose matches Go's 501 response for four unsupported transfer-encoding
values, including when a later malformed header is also present; unrelated
malformed method, Host, and header cases remain 400. The W2 adapter now accepts
malformed query escapes for Go-compatible partial `RequestParseForm` results
while retaining the raw request target; malformed path escapes still return
400. These cases are kept in the shared fixtures.
`test-w2-parity` currently contains 122 shared Go-oracle test groups. All 100
checked-in `net_http_*` fixture files are consumed by a Goose parity test or
local-peer integration. Other standard-library tests
require APIs or protocols outside that surface, including HTTP/2, streaming
bodies, request contexts, custom transport hooks, and managed connection pools.
The Go suite also checks that every `net_http_*` fixture remains referenced by
both a Go parity test and a Goose parity or integration test, so a case cannot
silently become Go-only when fixtures are added or reorganized.
Run `make test-w2-net-http` for the complete supported suite: shared Go/Goose
fixtures plus the local-peer Goose HTTP client, SOCKS5, and W2 server
integrations.

The response status-line fixture covers all 62 non-empty Go
`net/http.StatusText` values, the unknown-code fallback for 306 and 599, and
HTTP/1.0 versus HTTP/1.1 output. It verifies that 1xx, 204, and 304 responses
retain bodyless framing.
Two body-boundary cases cover fixed-length and chunked messages followed by a
second response. Go reads part of the first body, closes it, then parses the
second response; Goose verifies its buffered first body excludes the following
response and parses that next response separately. Goose's response body is a
complete byte slice, so incremental reads and close-driven draining are not
available through `ClientResponse`.
One additional shared case ports Go's `TestResponseWritesOnlySingleConnectionClose`
through `W2::BeginResponse` and verifies that both Go and Goose emit exactly one
`Connection: close` field for an HTTP/1.0 response.

`RequestOutputFormat`, `RequestDebug`, `RequestRawBody`, `RequestHost`,
`RequestClone`, `RequestURL`, `RequestURLComponents`, `RequestURLPath`,
`RequestURLQueryValues`, `RequestURLQueryValue`, `RequestURLEscapedPath`,
`RequestURLEscapedFragment`, `RequestURLString`, `RequestURLJoinPath`,
`RequestURLMarshalBinary`, `RequestURLAppendBinary`, `RequestURLUnmarshalBinary`,
`RequestURLRedacted`, `RequestURLRequestURI`, `RequestURLRawQuery`,
`RequestURLIsAbs`, `RequestURLHostname`, `RequestURLPort`,
`RequestURLUsername`, `RequestURLPassword`,
`RequestURLParse`, `RequestURLResolveReference`,
`RequestIsAjax`, and `RequestFirstPath`. `RequestURL` keeps the raw
request-target, including its query and percent-encoding. `RequestURLComponents`
fills a caller-owned `RequestURLInfo` with parsed `url.URL` fields for
origin-form, absolute-form, CONNECT, and asterisk targets. `RequestURLPath`
returns the decoded path, `RequestURLEscapedPath` returns a valid RawPath or
the encoded Path, `RequestURLEscapedFragment` returns a valid RawFragment or
the encoded Fragment, `RequestURLString` assembles the URL from its represented
fields, `RequestURLJoinPath` copies a base URL with cleaned escaped path
elements appended, `RequestURLMarshalBinary` returns URL string bytes,
`RequestURLAppendBinary` appends those bytes,
`RequestURLUnmarshalBinary` parses URL bytes into caller-owned fields,
`RequestURLRedacted` masks a present password, and `RequestURLRequestURI`
builds the HTTP request URI from those fields.
`RequestURLRawQuery` returns the raw query.
`RequestURLQueryValues` and `RequestURLQueryValue` match `url.URL.Query` and
`url.Values.Get`, including strict percent decoding, duplicate order, and
first-value lookup. They are separate from the fasthttp-style
`RequestQueryValues` and `RequestQuery` helpers.
`RequestURLUsername` and `RequestURLPassword` match the methods on Go's
`url.Userinfo`; the password result includes a presence flag so an explicit
empty password stays distinct from no password. Check `RequestURLInfo.UserPresent`
to distinguish absent user-info from an empty username.
`RequestURLParse` parses a URL reference into caller-owned `RequestURLInfo`;
it preserves RawPath and RawFragment hints and leaves RawQuery undecoded, like
`url.Parse`. It returns false for invalid control bytes, malformed component
escapes, invalid IPv6 literals, invalid host bytes or ports, or a colon in the
first relative-path segment. Its base-URL overload matches `url.URL.Parse` by
resolving a valid reference against caller-owned base fields; on invalid input
it leaves the output unchanged. `RequestURLResolveReference` fills caller-owned
output with Go's scheme, authority, dot-segment, query, and fragment resolution
behavior. Shared cases cover 37 relative, absolute, scheme-relative, escaped,
opaque, and inherited-reference forms; both resolution entry points are
checked against Go's `url.URL.Parse` and `ResolveReference`. Thirteen direct
parse cases also compare all represented URL fields against Go's `url.Parse`
result.
`RequestURLParseRequestURI` matches Go's `url.ParseRequestURI` by accepting
absolute URIs, absolute paths, and `*`; it keeps literal `#` inside the path or
raw query and leaves output unchanged on invalid input. Twenty-five shared
Go/Goose cases compare URL fields and rejections. Request targets parsed from
`http::Request` also do not split fragments: a literal `#` remains part of the
path. `RequestURLInfo` and its helpers mirror selected `url.URL` fields and
methods, but do not expose the complete Go `url.URL` API.
`RequestProto`
accepts the connection's TLS state explicitly because the parsed `goose-http`
request does not retain it; it also supports Fiber's `X-Forwarded-Proto`,
`X-Forwarded-Protocol`, `X-Forwarded-Ssl`, and `X-Url-Scheme` headers.
`RequestHost` uses the first `X-Forwarded-Host` value when present, and
otherwise uses the authority from CONNECT or the Host field. URI targets with a
nonempty authority use that parsed host without userinfo and ignore the Host
field, like Go `net/http`; opaque and empty-authority URIs fall back to the Host
field. `W2HttpServer::ParseRequest` validates those no-authority URI forms using
a path-only copy and preserves the original request target. `RequestHostURL`
combines that host with the selected scheme.
For exact Gotro Go `W.Context` parity, `RequestContextAuthority` mirrors
`fasthttp.RequestCtx.Host`, `RequestContextProto` uses transport TLS or only an
exact `X-Forwarded-Proto: https` value, and `RequestContextHost` combines the
two. These helpers ignore `X-Forwarded-Host` and the extra Fiber proxy-scheme
headers; `RequestHost`, `RequestProto`, and `RequestHostURL` retain their
Fiber-style behavior.
The ten-case Go/Goose fixture compares these context helpers with requests
accepted by fasthttp, including conflicting forwarded-host values, duplicate
and case-sensitive scheme headers, absolute URIs with userinfo, and CONNECT
with a `Host` value that differs from its target. For this `W.Context` path,
CONNECT uses the explicit `Host` field and an absolute URI with userinfo but no
host produces an empty authority. Opaque and single-slash absolute targets are
rejected by fasthttp and remain covered by the separate URL parser tests.
Named request-cookie lookup has a separate five-case Go/Goose fixture for
plain and quoted values, first-duplicate selection, tab preservation, and
missing names. `W2::RequestCookie` follows fasthttp's space-only trimming; run
`make -s test-w2-request-context-parity` for this focused check.
`RequestFirstPath` handles origin-form and absolute-form request targets,
strips the absolute URI authority, and removes the query before returning the
first path segment. A query before any absolute-form path yields an empty
segment, matching the legacy Go `W.Context.FirstPath` behavior.
`RequestQuery` mirrors `fasthttp.Args.Peek`: it returns the first duplicate,
turns `+` into a space, decodes valid percent escapes, and preserves malformed
percent escapes literally. `RequestQueryInt` and `RequestQueryFloat` provide the
legacy query-only numeric conversions.
`W2::RequestQueryValues` and `RequestQueryHas` mirror `fasthttp.Args.PeekMulti`
and `Has`, including duplicate order and the distinction between missing and
present-empty arguments. These use fasthttp-style permissive decoding and are
separate from the net/http-style `W2Http::RequestQueryValues` helper.
`RequestQueryBool` matches `Args.GetBool`'s exact true spellings.
`RequestQueryUint` and `RequestQueryUfloat` return `(value, parsed_ok)`; they
return `-1,false` for the same invalid inputs as Go's error-returning getters.
Their `OrZero` variants match the corresponding Go helpers.
Go `W.QueryParams` and `W.Posts` also embed mutable `*fasthttp.Args`. Goose's
`W2Http::Args` now covers the portable mutable subset: parse/reset, length and
indexed iteration, key/value/presence access, first/all-value reads, presence
checks, copy, add/set/delete (including no-value variants), and fasthttp-style
query serialization. `ArgsHasValueAt` and `ArgsPeekEntry` distinguish `key`
from `key=`. `RequestQueryArgs` and `RequestPostArgs` initialize the collection
from a request target or URL-encoded body. Since Goose root structs cannot be
returned by value, initialize one with `var args = W2Http::Args { .. }` and
`W2Http::ArgsInit(args)`, then pass it to these helpers. `ArgsGetStr`,
`ArgsGetInt`, and `ArgsGetFloat` match Go's `W.QueryParams` first-value
accessors, including zero/empty results for missing or invalid values.
`ArgsGetBool`, `ArgsGetUint`/`ArgsGetUintOrZero`, and
`ArgsGetUfloat`/`ArgsGetUfloatOrZero` match fasthttp's first-value typed
getters; `ArgsSetUint` serializes a
nonnegative integer like `fasthttp.Args.SetUint`. `ArgsAppendBytes` appends to
a caller-owned output buffer, while `ArgsQueryString` returns the serialized
query bytes. `ArgsAll` and `ArgsVisitAll` visit borrowed key/value byte views
in insertion order; `ArgsAll` stops when its callback returns false and
reports whether iteration completed. Do not retain those views or mutate the
collection during iteration. Goose's callback form covers Go's `All` and
`VisitAll` behavior; Go's native `range` syntax has no Goose equivalent.
`ArgsSort` and `ArgsSortKeys` accept the same three-way comparator style as
fasthttp (`-1` for less, `0` for equal, `1` for greater) and preserve input
order for equal entries. Go's `WriteTo(io.Writer)` writes the serialized
query once and returns the writer's byte count and error. Goose exposes
the equivalent `ArgsWriteTo` callback, which receives the serialized query once
and returns `ArgsWriterResult{written, has_error}`. It preserves short-write
counts and whether the sink returned an error; the callback receives borrowed
bytes and must copy them to retain them. Goose does not represent Go error
objects or error text.
Goose's single `u8[:]` input APIs cover the byte-slice use cases without
separate overloads.
`RequestId` preserves an inbound `X-Request-ID` or generates an `r-`-prefixed
ID with 128 random bits, a concurrency-safe default. `SetRequestId` stores the
ID on `ResponseCommon`, and `BeginResponse` echoes it in the response header.
For Go `lexid.ID`-style time/counter IDs, initialize one caller-owned
`RequestIdGenerator` and use `RequestIdWithGenerator` or
`BuildRequestContextWithGenerator`. It emits the same CB63 time, counter,
separator, and identity format. Serialize calls that share a generator and use
a distinct identity for each process. `RequestClientIP` accepts the transport
peer address from the server adapter; it reads the first
`X-Forwarded-For` address, then `X-Real-IP`, only when the caller explicitly
marks forwarding headers trusted. An empty peer address falls back to
`0.0.0.0`.
`BuildRequestContext` fills a caller-owned `RequestContext` with these request
helpers plus the session cookie, selected output format, route action, latitude
and longitude, request body preview, configured header, and caller-supplied
Unix time (or the current Unix time when `Now` is zero). Pass the same route URL
used by the Go Fiber adapter as `RequestContextConfig.Action`. Coordinates use
the same JSON/form/query precedence as the scalar input helpers. Its config makes cookie,
proxy, TLS, debug, and required-header-route policy explicit. For multipart
uploads, `RequestMultipartFile` returns the first named file's filename, MIME
type, size, and owned content, skips text fields with the same name, and verifies
the complete body before accepting it. This makes one in-memory copy of the
selected file, so the server adapter should set an appropriate body limit and
gather larger bodies before calling it. `SaveUploadedFile` writes the content
to a caller-selected path; do not use the untrusted uploaded filename as a
destination. `RequestMultipartFile` preserves the part MIME header for
`net/http.FormFile` parity. `RequestContextUploadedFile` adapts the upload to
deprecated `W.Context.UploadedFile` semantics: it ignores the part's declared MIME type,
sniffs the first 512 content bytes, and exposes the lowercased filename
extension in a caller-owned `ContextUploadedFile`. The Go helper now sniffs only
the bytes actually read, so short text files are not classified as binary due
to zero-filled buffer padding. Tracer context remains adapter-owned. It records
a monotonic start time;
`RequestLatency` reports elapsed seconds like `RequestCommon.Latency`. Goose
root structs are filled via an output parameter rather than returned by value.
`RequestContext.IsAjax` is set from the request method. The small Go
`W.RequestModel` holder is represented by `RequestModel`, with both Go-style
constructors, `RequestModelIdInt`, and `RequestModelIsAjax`. Goose constructors
fill an output root struct; `Posts`, `Ajax`, and `Level` use `X::Any`. Invalid
Ajax input creates an empty map, while valid Ajax data is preserved. `IdInt`
matches `S.ToI`, including its saturated integer-overflow result. Goose root
structs cannot contain another root struct, so `CtxIsAjax` stores the context's
POST result; call `RequestModelSetContext` with the context after building it.
This is a scalar snapshot rather than Go's live `*Context` pointer.
`SessionUserAgentPrefix`, `SessionTokenCandidate`, and
`SessionTokenMatchesUserAgent` preserve the W session's user-agent-bound token
format. The candidate includes eight random CB63 chunks; the caller must still
check it against its session store before saving it. `SessionState`,
`SessionLoad`, `SessionLogin`, `SessionLogout`, `SessionTouch`, and
`SessionSave` reproduce
the W lifecycle over caller-owned state and explicit `X::Any` string-keyed
maps. Load and logout return a previous key for the application to delete;
`SessionLogin` also adds `login_at` to the caller-supplied values map, matching
Go's map mutation, after validation succeeds.
Mutations expose `PersistTTLSeconds`, and the application persists `Values`
with its own backend. `SessionSave` applies the remaining TTL read
from that backend through `SetSessionMaxAge` before `BeginResponse` writes the
cookie. Go `W.Session.Save` uses the same relative `Max-Age` representation,
including immediate expiry for a nonpositive remaining TTL. Goose does not
create a process-global store or perform storage I/O for session state.
`RequestRawBody` takes the configured required-header-route flag and otherwise
keeps at most 1024 bytes for debug output, matching Fiber. `RequestInputString`,
`RequestInputInt`, `RequestInputUint`, `RequestInputFloat`, and
`RequestInputBool` apply the same precedence to named scalar fields. They read
JSON values for media types ending in `json` (including vendor `+json` types),
URL-encoded form values when the content type is
`application/x-www-form-urlencoded`, and decoded query parameters. Large
`uint64` JSON scalar values should use the Go `,string` form. Recursive typed
struct binding remains the handler's responsibility outside the generated
binders described above. Map binding is JSON-only, matching Fiber's default
schema decoder, which does not bind map fields from query or form values. For a body with
several fields, call `ParseRequestInput` once, then use the typed accessor
overloads that accept its `ParsedRequestInput`; its JSON tree stays alive and
is not rebuilt for each field. `RequestFieldString`, `RequestFieldInt`,
`RequestFieldUint`, `RequestFieldFloat`, and `RequestFieldBool` accept a
`StructField` descriptor and select its `json`, `form`, and `query` tag names,
including numeric JSON values tagged with `,string`. `RequestField*` and
`RequestModel*` readers require JSON strings when that option is present and
JSON primitives otherwise; query and form values remain textual. For
`RequestInput*`, a present non-null JSON value with the wrong shape or type
fails conversion instead of falling back to a query value; missing and `null`
JSON fields still allow query fallback. `RequestInputStringChecked` reports
invalid JSON and non-string JSON values with a `false` result;
`RequestInputString` returns an empty string for those errors.
These helpers bind individual scalar fields. `RequestFieldStringChecked`
returns a success flag for string fields, and `RequestFieldPresent`
distinguishes a missing optional field from a present malformed value. JSON
`null` is a no-op for scalar fields, matching Go's JSON decoder; when a query
value exists, a body `null` leaves that value intact. Nested scalar `null`
values return their zero values, and null arrays/maps clear the output and
succeed, matching non-pointer Go fields. Null collection elements also receive
zero values.
Null model slices are empty and null model elements represent zero-valued
models. StructField-based signed and unsigned integer
readers enforce the declared `int8`/`int16`/`int32` and
`uint8`/`uint16`/`uint32` bounds for JSON values, and for scalar or array
values from query and form inputs. JSON integer maps use the same bounds.
Scalar JSON field names match case-insensitively. Scalar duplicate values are
read in source order; a later non-null value wins, while `null` leaves the
previous scalar value intact.
`RequestFieldStringArray`,
`RequestFieldIntArray`, `RequestFieldUintArray`, `RequestFieldFloatArray`,
`RequestFieldFloat32Array`, `RequestFieldBoolArray`, and
`RequestField{String,Int,Uint,Float,Float32,Bool}Map` and
`RequestFieldStringArrayMap` read JSON map shapes.
String-keyed maps support strings, signed and unsigned integers, `float32`,
`float64`, booleans, and string arrays; `null` maps become empty maps and null
entries use their zero value (array maps preserve nil slices). Unsigned array
and map JSON numbers must fit in `int64`, which is the exact integer range
currently exposed by Goose's JSON reader;
larger `uint64` collection values need application-specific decoding. The
generated-input variants
`RequestField{String,Int,Uint,Float,Float32,Bool}ArrayInput` additionally bind repeated
query and form values, including the full unsigned range supported by the
declared Go type. Go `[]byte` and `[]uint8` fields use base64 strings in JSON,
matching `encoding/json`; repeated query and form values are decimal bytes in
the range 0–255. `RequestFieldBytesArrayInput` handles both forms. Invalid
base64, malformed text, and out-of-range bytes fail binding and clear the
destination. `RequestFieldJsonNode` exposes nested JSON
objects and arrays for application-specific model handling. Use
`RequestModelFieldNode`, `RequestModelString`, `RequestModelInt`,
`RequestModelUint`, `RequestModelFloat`, and `RequestModelBool` to read tagged
scalar fields from a nested object. `RequestModelBytesArray`,
`RequestModelStringArray`,
`RequestModelIntArray`, `RequestModelUintArray`, `RequestModelFloatArray`,
`RequestModelFloat32Array`, `RequestModelBoolArray`, and
`RequestModel{String,Int,Uint,Float,Float32,Bool}Map` read the same collection
shapes inside nested objects;
invalid collection elements clear the destination and report failure. Handlers
can compose these calls for deeper objects and array elements.
`RequestFieldEachModel` and `RequestModelEachModel` validate model arrays before
visiting them; a null slice is empty and a null member becomes a zero-valued
model in generated binders. Nested model strings are views into the parsed
request, so keep
`ParsedRequestInput` alive while using them. Generated binders with string
maps or nested model strings take caller-owned `ParsedRequestInput` storage.
The Go AST bridge generates recursive binders for known nested models whose
fields use supported scalar and collection types, and binds top-level slices
of known models from JSON arrays. A nested type can have one resizable field
path, emitted last; model arrays require fixed-size element models. Null model
slices become empty and null members become zero-valued models. When a model
with resizable fields must be processed as an array, use `RequestFieldEachModel`
or `RequestModelEachModel`, bind each callback item into a local model, and
consume it before returning; the helper validates the complete array before
visiting any items. This streams the values without storing dynamic models in a
Goose array. Unsupported collection shapes fail generation. Pure Goose handlers
still assign fields themselves because Goose has no Go-style runtime reflection.
The caller supplies the transport peer address, decides which proxies are
trusted, and passes any tracing context.
`RequestHost` returns Fiber's hostname, including its first forwarded-host
value when present.

`ResponseCommon` supplies `HasError`, `SetError`, and `SetRedirect` (302 by
default, matching Fiber's current W2 example; callers can request 303). It also
provides `AddTrace`, string-valued `AddDbChange`, typed string-triple batches
through `AddDbChangeLogs`, and `Traces`, preserving the Go JSON-array shape for
string trace values. `AddAnyTrace` appends JSON-compatible `X::Any` values,
including nested maps, arrays, and scalars; `AddDbChangeAnyValues` supports
dynamic old/new values in the `[field, old, new]` form. Both validate and
serialize the full input before changing the trace, preserve wide integers,
and apply Go's default HTML escaping. MessagePack extension values are rejected.
`DbTraceValue` and `AddDbChangeValueLogs` also preserve JSON types for strings,
signed and unsigned integers, floats, booleans, and null. `DbTraceRawJsonValue`
continues to accept caller-serialized nested JSON and validates and compacts it.
Other custom Go values still need an application serializer.
`BeginResponse` applies status, redirect, and configurable session-cookie
headers. Cookie lifetime uses `CookieConfig.Days` by default; call
`SetSessionMaxAge` to apply a per-session remaining lifetime, while the logout
sentinel always expires the cookie immediately. `W2Http::StartResponse` uses
Go's status phrases and unknown-code fallback; `W2Http::WriteResponseHeader`
matches `net/http.Header.Write` by replacing CR/LF in `Location` and
`X-Request-Id` values with spaces and trimming surrounding ASCII whitespace.
Eight shared cases cover ordinary values, whitespace, and attempted header
injection. The general `W2Http::WriteResponseHeaderSubset` helper matches
`net/http.Header.WriteSubset`: it sorts keys bytewise, checks exclusions
against the original key, preserves value order, skips invalid names and
empty-value keys, and sanitizes CR/LF in values. Eight shared cases adapt
Go's `header_test.go`, including repeated values, exact-key exclusions,
empty value lists, large-key sorting, and invalid names. Goose checks body
suppression for 1xx, 204, and 304, and four-byte body framing for other status
cases. The standard-library `Header` tests' `Get`/`Values`, token matching,
`ParseTime`, and `WriteSubset` behavior have shared Go/Goose cases. W2 exposes
field-oriented helpers rather than a mutable `http.Header` map, so map-only
`Add`/`Set`/`Del`/`Clone` and internal clone-helper tests do not have direct
Goose API equivalents; the standard-library allocation test is not claimed as
ported. A Go `httptest` server verifies the
`ResponseWriter` body and Content-Length behavior for all 61 final statuses in
the shared status table; informational 1xx responses are interim in Go's
server API. A shared HEAD case compares the Go server and Goose `Reply.head`
for an explicit Content-Type, preserved body length, and an empty transmitted
body. Five shared cases adapt the basic Go `TestWriteResponse` cases for fixed
and empty bodies, HEAD body suppression with the declared length retained, and
bodyless 204/304 responses. W2's server reply follows `Reply.keep_alive` when
writing `Connection`; Go's standalone `Response.Write` derives close behavior
from `Response.Close` and request protocol state, so HTTP/1.0 cases with
implicit connection policy are outside this byte-for-byte subset. Six shared
redirect cases cover absolute HTTP,
HTTPS, and custom-scheme URLs, plus scheme-relative, root-relative, and
query-preserving Location values.
`W2Http::WriteRedirectResponse` mirrors `net/http.Redirect`'s relative-path
cleanup, percent-escaped non-ASCII Location, default HTML content type, and
GET-only escaped body. It suppresses that body when Content-Type already exists
and for HEAD or other methods. Thirty-five shared cases cover Go's redirect URL
table, escaped request paths, malformed request paths, relative/dot paths,
queries, absolute and scheme-relative URLs, Unicode, HTML metacharacters,
malformed percent escapes, explicit empty Content-Type, and GET/HEAD/POST body
rules.
Forty-four shared response-read cases compare Go `net/http.ReadResponse` with
`W2HttpClient::ReadResponse`, the W2/http adapter over goose-http. They cover
fixed and duplicate lengths, chunk extensions, trailers, connection-close
bodies, skipped 100/103 interim responses, HEAD, 204/304, reasonless status
lines, multipart ranges, HTTP/1.0 transfer encoding, and malformed or truncated
responses, including bodyless 204/304 responses that advertise chunked framing.
Each Goose case is also checked at every shorter input prefix to
ensure it does not report an incomplete response as complete. The adapter
normalizes the duplicated status-line space, accepted non-1.0/1.1 protocol
versions, and status codes outside goose-http's range; it also ignores
Transfer-Encoding in HTTP/1.0 responses as Go does. The temporary normalized
status and protocol are not exposed by goose-http's `ClientResponse`, so the
adapter restores Go-accepted status codes after parsing.
`W2HttpClient::ResponseHeaderValue` presents Go's `Response.Header` view. It
hides Transfer-Encoding and chunked Trailer declarations, and ignores
Content-Length when transfer framing is present, even though the underlying
Goose response retains that raw Content-Length line. The shared fixture records
Go and Goose outcomes separately: malformed inputs are rejected by both, and
successful responses match on status, body, and the Go-visible headers. Five
close-delimited responses return `READ_AT_CLOSE` from Goose; Go's body reader
completes at EOF, so those completion signals differ at the API level while
both return the same body. Go's declared chunk trailer and parsed
`ContentLength` are validated after reading; in particular, a 304
retains its wire `Content-Length` header while Go reports a zero-length body.
For a closed short fixed-length body, Go returns a response with its declared
length and partial bytes, then `io.ReadAll` reports `io.ErrUnexpectedEOF`;
Goose reports `READ_MALFORMED`, and the adapter preserves those available bytes
in the response value.
One row also adapts `net/http/transfer_test.go`'s
`TestFinalChunkedBodyReadEOF`: a 10-byte chunk ending in a newline followed by
a 9-byte chunk must produce the exact concatenated body.
`ReadResponseWithTrailers` returns an owned, canonicalized `TrailerList`
separately from the initial headers. It groups repeated values by field name,
preserves declared names with no values, and includes received fields even if
the response did not declare them. `DoWithTrailers` provides the same output
for the final buffered response while discarding trailer fields from followed
redirects. The normal `Do` wrapper continues to return goose-http's
`ClientResponse`, which has no trailer map or parsed length field. The fixture
does not cover 101 protocol upgrades, which are outside this response reader's
API.
Another 40 shared cases port Go's `TestReadResponseErrors`: truncated input,
invalid status/version syntax, duplicate and empty Content-Length values
(including 204/304), and leading-space/tab header names. The Go tests check
`io.ErrUnexpectedEOF` separately from malformed-response errors; Goose checks
`INCOMPLETE` separately from `READ_MALFORMED`. This includes Go-accepted status
codes 000, 001, and 999 and versions HTTP/1.2 and HTTP/2.0, which the adapter
normalizes internally because goose-http only parses its supported HTTP/1.x
form and its response type has no protocol-version field.
Four cases port and extend Go's `TestInvalidHeaderResponse`: `Foo : bar` remains
available as `Header.Get("Foo ")`, `Fo o` and repeated spaces in a name are
preserved, and literal `%20`/`%20%20` fields stay distinct from the equivalent
space-bearing names. W2 encodes spaces after the first name byte and percent
signs before passing names to goose-http, then maps the original lookup through
`ResponseHeaderValue`; a leading-space first header line remains rejected,
matching Go.
Three additional shared cases cover Go's obsolete folded-header behavior:
space and tab continuation lines are joined to the preceding value with one
space, including multiple continuations. W2 unfolds those lines before passing
the response to goose-http.
Programs using the optional `W2HttpClient` module must import goose-http's
`http.client` package and goose-tls v0.0.6 from their root Goose file.
`W2Http::ResponseLocation` mirrors `net/http.Response.Location` for missing
headers, absolute references, root and scheme-relative locations, relative
paths including `.`/`..`, query-only and fragment-only references, and absent
request URLs. Its error code 1 means no Location header; code 2 means the base
is not a hierarchical absolute URL.
`W2Http::ParseHTTPTime` parses the RFC1123, RFC850, and ANSI C date layouts used
by `net/http.ParseTime` into UTC Unix seconds. Sixteen shared cases cover those
layouts, Go's RFC850 two-digit-year pivot, malformed dates, leap-day validation,
weekday text, and rejection of non-GMT zone abbreviations.
`W2Http::SetResponseCookie` quotes spaces and commas in values, sanitizes the
path, omits invalid domains, strips an optional leading domain dot, and writes
valid GMT expiry, Max-Age, HttpOnly, Secure, SameSite, and Partitioned fields
in Go's `Cookie.String` order. `CookieConfig.Expires` takes a
`net/http.TimeFormat`-compatible GMT date string; malformed or pre-1601 dates
are omitted. Thirty-two shared cases compare the complete serialized cookie from
Go and Goose, including lifetime, logout, value/path sanitization, domain and
expiry boundaries, Partitioned, invalid names, and Go's behavior of omitting
an unrecognized SameSite attribute while preserving the cookie.
`W2Http::ParseSetCookie` parses the cookie name/value and Path, Domain, Max-Age,
Expires, Secure, HttpOnly, SameSite, and Partitioned attributes; it also
preserves `Raw` and returns unknown or malformed attributes in `Unparsed`.
`W2Http::ParseCookie` returns name/value/quoted triples and rejects a header if
any pair is malformed, matching `net/http.ParseCookie`'s strict behavior.
`ResponseCookieLines` skips malformed response fields in order like
`Response.Cookies`, then callers can parse each returned line. The same
GODEBUG-aware count limit applies before any cookie fields are parsed.
The shared parser cases cover the two Go date layouts, with invalid dates kept
in `RawExpires` and reported in `Unparsed`. The handler then writes its body with
`goose-http`'s `finish`. To mirror Fiber's
`ResponseCommon.Debug`,
call `SetDebugAny` with an explicit `X::Any` value, or `SetDebugJson` with a
caller-serialized input value, then pass the output object body through
`ResponseJsonWithDebug`; it validates the JSON, escapes it like Go's encoder,
and rejects non-object bodies or an existing top-level `debug` field.
Serialization of custom Go input types remains application or generated-binder
work because Goose does not provide Go reflection.

```go
W2.GenerateGooseConfigSource(&W2.GeneratorConfig{
    ProjectName:  PROJECT_NAME,
    ThirdParties: []string{"mailer"},
}, W2.GooseSourceOptions{
    ApiPrefix:      "/api",
    Port:           8080,
    UpdatedAt:      1700000000,
    HandlerNames:   map[string]string{"Login": "loginHandler"},
    WebRoutesPath:  "main_routes.GEN.goose",
    CliArgsPath:    "cli_args.GEN.goose",
    ApiDocsPath:    "svelte/src/pages/api.js",
    ApiClientPath:  "svelte/api-client.js",
    ApiClientTypesPath: "svelte/api-client.d.ts",
    GraphqlSDLPath: "api.graphqls",
}, "w2_codegen.goose")
```

Run `goose run w2_codegen.goose` from the project directory. Set `ModelPath`
when the models are not under W2's usual `../model` location.

See `example/` directory for minimum framework template, or if you want to do codegen manually:

1. create a test file `0_generator_test.go` inside your `domain/` project folder

```go
package domain_test

import (
	"testing"
	`github.com/kokizzu/gotro/W2`
)

//go:generate go test -run=XXX -bench=Benchmark_Generate_WebApiRoutes_CliArgs
//go:generate go test -run=XXX -bench=Benchmark_Generate_SvelteApiDocs

func Benchmark_Generate_WebApiRoutes_CliArgs(b *testing.B) {
	W2.GenerateFiberAndCli(&WW.GeneratorConfig{
		ProjectName: PROJECT_NAME,
	})
	b.SkipNow()
}

func Benchmark_Generate_SvelteApiDocs(b *testing.B) {
	W2.GenerateApiDocs(&WW.GeneratorConfig{
		ProjectName: PROJECT_NAME,
	})
	b.SkipNow()
}

func Benchmark_Generate_SvelteApiClient(b *testing.B) {
	W2.GenerateApiClient(&WW.GeneratorConfig{
		ProjectName: PROJECT_NAME,
	})
	b.SkipNow()
}

```

2. create a makefile to do the codegen
```Makefile

gen-route:
	cd domain ; rm -f *MSG.GEN.go 
	cd domain ; go test -bench=Benchmark_Generate_WebApiRoutes_CliArgs 0_generator_test.go
	cd domain ; cat *.go | grep '//go:generate ' | cut -d ' ' -f 2- | sh -x
	cd domain ; go test -bench=Benchmark_Generate_SvelteApiDocs 0_generator_test.go
	cd domain ; go test -bench=Benchmark_Generate_SvelteApiClient 0_generator_test.go

```

3. run `make gen-route`

this would create few generated file:

```
main_cli_args.GEN.go --> cli arguments handler
main_restApi_routes.GEN.go --> used to generating fiber route handlers
svelte/src/pages/api.js --> generated API docs
svelte/api-client.js --> generated JavaScript REST client
```

## Goose SMTP and MIME mail adapter

`W2/mail/W2Mail.goose` provides a Goose SMTP client for the portable
`W.SmtpConfig` send helpers. `SMTPConfig` defaults to required,
certificate-verified STARTTLS and system trust roots; set `TrustedCAPEM` to a
specific PEM trust bundle when needed. Authenticated non-loopback sends are
refused unless TLS is active. `SendMessage` and the BCC helpers use `AUTH
PLAIN`; `SendRaw` prefers `AUTH CRAM-MD5` when advertised and falls back to
`AUTH PLAIN` when it is not. Envelope sender/recipient validation, multiline
SMTP replies, Bcc envelope recipients, and dot-terminated DATA transfers are
supported.

`SendSyncBCC` and `SendSyncAttachBCC` mirror W's visible-To sender, Bcc
recipients, HTML signature, and optional file attachments. `SendBCC` and
`SendAttachBCC` start Goose threads for fire-and-forget sends; they snapshot
configuration, recipients, message content, and attachment paths before
starting. They return a thread handle that callers may pass to `thread_wait`.
These two helpers require compiled Goose because the current Goose JIT does not
support threads. Like `W.SmtpConfig.SendSyncAttachBCC`, unreadable attachment
paths are logged and skipped while the message is still sent. `SendMessage` and
`SendRaw` accept an explicit Goose `Message`; `SendRaw` fills an empty `From`
with the configured username, matching Go's `SmtpConfig.SendRaw`. It also uses
Go-compatible CRAM-MD5 challenge responses when that mechanism is advertised;
failed CRAM-MD5 authentication does not downgrade to PLAIN. `BuildMessage`
creates MIME headers, encoded Unicode subjects, text/HTML alternatives, and
base64 attachments. `AddInlineAttachment` adds a base64 inline part with a bare
caller Content-ID, defaulting to its filename. Inline parts require an HTML body and
use `multipart/related`; text plus HTML wraps that related body in
`multipart/alternative`, with ordinary attachments in `multipart/mixed`.
`AddAttachmentHeader` takes a zero-based attachment index and preserves repeated
part-header values. Attachment `ContentType` (or the octet-stream fallback)
always sets `Content-Type`; absent `Content-Disposition`, `Content-ID`, and
transfer-encoding headers receive the same defaults as Go's email attachment.
`AddHeader` appends repeated custom MIME header values; standard
message fields such as `Subject`, `From`, and `Message-ID` override generated
defaults. Header names must be RFC token bytes. Header values reject line
breaks and controls other than horizontal tabs; Bcc and body MIME headers remain
reserved. Bcc addresses are never copied into message headers. The
`From` helper preserves Go's `Name <Username>` string, including its leading
space when `Name` is empty; message header rendering trims that space as Go's
email MIME writer does. The
`test-w2-mail` target uses Go and Goose tests plus local mock SMTP peers; it
sends no external email and checks CRAM-MD5 against Go's local authentication
oracle, STARTTLS, and both trusted and hostname-mismatched TLS certificates.

The adapter uses Goose TLS 1.3 and STARTTLS; implicit TLS on port 465, OAuth,
and read receipts are not implemented. MIME is generated by this module rather than
`jordan-wright/email`. File-extension lookup is case-insensitive and includes
Go's built-in `mime.TypeByExtension` mappings, plus the common Linux database
entries `.aac`, `.log`, `.md`, `.markdown`, `.mkd`, and `.mkv`; unknown extensions
fall back to `application/octet-stream`. Go also loads MIME databases from the
host, so mappings outside this static common set can vary by platform. The
`test-w2-mail` SMTP peer verifies the generated types for mixed-case MP3, JSON,
and ZIP attachment filenames. `AddHeader` and
`AddAttachmentHeader` store borrowed name/value slices; direct `Headers` entries,
`Attachment` fields, and inline Content-ID slices are also borrowed and must
remain alive through `BuildMessage` or `SendMessage`.

## Example Generated API Docs

![image](https://user-images.githubusercontent.com/1061610/131266708-44935872-e34a-4538-885a-6056946c9482.png)

## TODO

- add gRPC codegen
