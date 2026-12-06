# Gotro in Goose

The existing Go packages remain the primary, complete implementation. Goose
source and package test programs live beside their corresponding Go files; they
do not replace or generate the Go sources. The root `smoke_test.goose` covers
the Goose test runner itself.

## Commands

Run these from the repository root:

```text
make goose-version
make goose-fetch
make goose-check
make goose-test
make goose-test-integration
make goose-format-check
make verify-goose-port
```

`goose-fetch` fetches dependencies declared by the port's Goose test programs,
including pinned `goose-http` and `goose-tls` for the HTTP clients and pinned
`goose-http` for W2. Both `goose-check` and `goose-test` run it as a
prerequisite. `goose-test` checks and runs every `*_test.goose` program in the
ported package directories. `goose-test-integration` exercises Tarantool
connection loss and recovery, Redis RESP2 commands, ClickHouse native primitive,
fixed-string, date/time, nullable, Decimal coefficient, settings, and string/scalar-parameter checks,
plus PostgreSQL startup, parameterized row reads, and command completion;
Elasticsearch request construction, hit traversal, and early-stop callbacks;
and Meilisearch search, document submission, task polling, and index settings
against local protocol or HTTP peers.
The port uses the Goose language compiler, not the unrelated Goose database
migration CLI.

## Current coverage

| Go package | Goose coverage | Notes |
| --- | --- | --- |
| `D` | Typed SQL placeholder builders and legacy `WhereIn` helpers; `D/Ch` adds a Goose HTTP/1.1 ClickHouse client plus a native TCP Hello/Ping client, native query-packet encoder, and no-row `Exec` response loop; `D/Es` adds caller-owned HTTP Elasticsearch raw search with `_id`/`_source` callbacks and early stop; `D/Ms` adds a caller-owned HTTP client for raw JSON Meilisearch search, document submission, task polling, index creation, and ranking-rule updates; `D/Pg` adds a blocking PostgreSQL adapter on `goose-postgres` v0.0.10 with a caller-owned `goose-http` v0.5.10 socket; `D/Tt` adds a caller-owned Tarantool `Client` that keeps reconnect settings, a blocking binary-protocol client with CHAP-SHA1, ping, SQL requests, reconnect-on-next-call after transport failure, raw MessagePack bind arrays, and bounded SQL response trees with row/column/metadata traversal | ClickHouse native `Exec` consumes progress, profile, table-column, and empty-block packets and preserves server exception text on the client; native row decoding covers common integer, float, boolean, string, `FixedString(n)`, `Date`, `Date32`, `DateTime`, `DateTime64`, `Decimal32`, `Decimal64`, and `Decimal(P,S)` up to precision 18, plus `Nullable` wrappers around supported scalar types. `ClickHouseNativeResultIsNull` reports null cells; date/time cells expose raw epoch units through signed/unsigned integer accessors; `ClickHouseNativeResultDecimal` returns an exact signed coefficient and scale without floating-point conversion. Native queries support string settings with important/custom flags; scalar string, `Int64`, `UInt64`, `Bool`, `Float64`, and UTC `DateTime`/`DateTime64` parameters; homogeneous arrays of `Int64`, `UInt64`, `Bool`, `Float64`, `String`, and UTC `DateTime`/`DateTime64`; and `Map(String, String)`. Date/time precision is 0, 3, 6, or 9; array elements must share one scale. Float formatting and fractional-second truncation follow Go's format behavior. Map and string values use clickhouse-go field-dump escaping. Decimal128/256 and other nested types, other array and map key/value types, arbitrary Go `any` parameter values, pooling, TLS, compression, and live-server verification remain unfinished. Elasticsearch accepts caller-encoded query JSON and returns raw search response/status plus callbacks containing the hit ID and compactly re-encoded `_source`; the Go client's `Connect1` ping setup, typed request/result APIs, and service management are not ported. PostgreSQL supports URL parsing, SCRAM-SHA-256 startup, bound byte-string/integer/bool/null/Float64 parameters, prepared query reuse, text-format `int`, `bool`, `Float64`, `text`, and raw-byte row accessors, checked `Int64`/`Uint64` text parsing, ISO `DATE` conversion, timestamp text conversion to Unix microseconds, and canonical UUID text decoding to 16 bytes. `TimestampUnixMicros` accepts UTC `Z` and fixed numeric offsets (`±HH`, `±HHMM`, `±HH:MM`); a timestamp without a zone is interpreted as UTC. `UuidBytes` accepts canonical 8-4-4-4-12 text with either hex case and rejects NULL or malformed values. Float64 parameters use decimal text and rely on the SQL statement's type context; NULL and invalid float reads return `0.0`. Date and timestamp parsers reject NULL and malformed input; BC dates, infinity, named time zones, array decoding, TLS, pooling, migration helpers, ORM generation, and live-server validation remain unfinished. The connection and SQL flow are checked against a local PostgreSQL protocol peer. Tarantool retries connection setup up to three times before sending an operation; errors after sending begins are treated as ambiguous, are not replayed, and the next call reconnects. Goose uses synchronous caller-owned connections rather than Go's database driver APIs. Local protocol tests cover ClickHouse primitive, fixed-string, date/time, nullable, exact Decimal coefficients, settings, scalar and array parameter encodings, plus string maps; Tarantool lost-Ping recovery, setup retries, bound SQL, matching response sync, and row decoding; PostgreSQL startup, parameterized integer/float row decoding, prepared-statement reuse, date parsing, timestamp offset and UUID decoding; Elasticsearch request construction, hit traversal, and early stop; and Meilisearch bearer auth, raw request bodies, async task polling, index creation, and ranking-rule updates. Actual live-server integration, migrations, and ORM generation remain unported. Goose's Tarantool result tree represents dynamic MessagePack values by node index rather than Go `map[any]any`/`[]any`, and borrows byte spans from the response buffer. The clients use `goose-http` sockets and `goose-hash` SHA1. The ClickHouse HTTP client remains the row-query fallback. Meilisearch accepts caller-encoded JSON and returns raw JSON responses, so the Go SDK's dynamic `SearchRequest`, typed result decoding, and full service-manager surface are not reproduced. `Gen*` returns typed parameter arrays; table names, column names, and `where` text are interpolated raw and must be trusted. The string-specific update builders preserve the Go empty-`unique_id` skip; generic `GenUpdateId`/`GenUpdateWhere` cannot inspect a static value type for that special case. The legacy `WhereIn` builders do not bind parameters. |
| `A` | Common statically typed array helpers plus `ToJson` and `ToMsgp` overloads for homogeneous primitive arrays | Variable-length strings use `A::StringList`; `[]any` encoders are not ported. |
| `B`, `C`, `I`, `F` | Boolean, character, integer, float, and date formatting helpers | Float and epoch date formatting have focused parity tests. |
| `M` | Generic dictionary operations including `Set`, typed `GetStr`, `GetInt`, `GetUint`, `GetFloat`, and `GetBool` accessors for supported maps, key sorting, prefix filtering, merging, `ToScylla`, `Pretty`, `PrettyFunc`, and deterministic JSON/MessagePack encoders for common typed maps | `GetBool` covers string, boolean, and numeric values with Gotro's false-value rules. `IntoJson`, `IntoJsonPretty`, and `IntoMsgp` cover the string-keyed boolean map. Dynamic `map[string]any` reflection and getters remain unsupported. |
| `L` | Basic file helpers, list- and callback-based line reading with early stop, stderr error reporting, abort guards, elapsed-time measurement, CPU/RAM usage sampling from Linux `/proc/stat` and `/proc/meminfo`, and the `WebBR` formatting constant | CPU sampling uses a caller-owned `CpuMeter` because Goose has no mutable package globals; its first sample establishes a baseline. The Go logger configuration, caller/stack inspection, and process launching remain Go-only. |
| `S` | Common string search, splitting (including predicate-based Unicode fields), slicing, validation, formatting, identifier casing, CB63 encoding/decoding/random generation, XXH3 64-bit hashing, unsalted SHA-256 password hashing, the `WebBR` formatting constant, legacy quoting helpers, secure password generation, typed JSON/MessagePack array readers, strict string-to-string map readers, a dynamic JSON document-tree owner with root/member/scalar accessors, typed MessagePack append helpers for nested arrays/maps, signed/unsigned integers, floats, strings, binary, and extensions, offset-based map/array traversal, bounded flat recursive MessagePack tree materialization with root lookup and typed scalar accessors, and recursive value-boundary checks | Case conversion, identifier casing, and phone digit filtering currently cover ASCII only. Predicate splits return the packed A::StringList type. JSON trees follow RFC 8259 and the caller-owned root must be parsed once; the owner retains parser nodes and decoded escapes while borrowing unescaped strings from the source. Go's `json5b` extensions are not accepted, and Goose does not convert JSON into Go-style `map[string]any`/`[]any` values. MessagePack tree nodes and byte spans borrow the source buffer; the tree is capped at 64 nesting levels and one million nodes, offers checked string/bytes/integer/unsigned/float/boolean/nil accessors, and does not create Go-style interface values. `RandomCB63` uses OS entropy for each chunk but omits the Go process-local atomic-counter suffix, so multi-chunk output is not guaranteed unique. Goose uses scalar XXH3 and does not include Go's architecture-specific SIMD paths. bcrypt-compatible `EncryptPassword` and `CheckPassword` remain Go-only. The legacy Z* quoting format is not a safe substitute for bound SQL parameters. |
| `T` | UTC date/time formatting for integer and fractional Unix seconds, human-readable dates, age calculations, Unix nanosecond conversions, current UTC clock helpers, sleep, random sleep, and closure-based elapsed-time tracking | Fractional Unix-second inputs truncate toward zero before formatting. Local time zones and Go `time.Time` values are not ported. |
| `W2` | Typed route descriptors, HTTP route matching and typed parameter extraction using `goose-http` v0.5.10, Goose HTTP server source generation, CLI dispatch source generation, API JavaScript docs, GraphQL SDL generation, common request metadata (including raw URI, POST detection, first-URI-segment extraction, and scheme/host formatting), query-only string/integer/float accessors, session user-agent prefix, random token candidate generation and validation, named scalar query/body helpers, descriptor-based scalar readers, JSON primitive-array and string-map readers, nested JSON node access, nested scalar and collection readers, callback traversal of root and nested object arrays, and response status/redirect/cookie handling | `GenerateGooseConfigSource` can emit descriptors from the Go AST; pure Goose projects declare them explicitly because Goose has no Go AST/reflection equivalent. `RouteParamInt`, `RouteParamU64`, and `RouteParamBool` apply the Go `X` conversions to the matched route value; absent or invalid numeric parameters become zero and absent booleans become false. `SessionUserAgentPrefix`, `SessionTokenCandidate`, and `SessionTokenMatchesUserAgent` reproduce W's SHA-256/base64 user-agent prefix and eight-chunk CB63 suffix; the application must still check candidate uniqueness and own the session store, renewal, and lifecycle policy. `SetSessionMaxAge` lets the application pass its session store's remaining TTL to the response cookie. `RequestURL` retains the raw request-target, including query and percent-encoding. `RequestIsAjax` matches the legacy W method check for POST; `RequestFirstPath` matches its URI-suffix behavior, including the query string when no later slash exists. `RequestProto` matches the forwarded-proto check and accepts transport TLS as an explicit caller input because `goose-http` requests do not retain TLS state; `RequestHostURL` combines that scheme with the request authority. Query-only numeric accessors use Go's conversion behavior: integer queries accept integer or decimal text and truncate decimals toward zero; invalid or absent values become zero. Named string, integer, unsigned integer, float, and boolean inputs follow query-then-JSON/form-body precedence and session cookies override the parsed token; redirects default to 302 with an explicit status override. JSON array/map readers use field tags and borrowed strings require the parsed input to remain alive. Large unsigned JSON numbers should be encoded as strings. Nested model readers cover primitive scalars, primitive arrays, and string maps, and clear collection outputs when a value has the wrong shape. Object-array readers validate all elements before visiting, then visitors use typed nested readers to assign fields. Generated handlers receive the raw request, body, response, and matched router. Assigning fields to application structs, recursive generated binding, non-JSON array/map binding, request IDs, client IP/proxy trust, tracing, dynamic `Debug any` serialization, GraphQL runtime/resolvers, and Go/Fiber domain invocation remain application-owned. |
| `W` | Partially represented through `W2` | Portable request and response helpers are listed under `W2`. The original Fiber context/server and middleware, session-store interface, HTML rendering and uploads, and SMTP mail transport remain Go-only or application-specific. |
| `X` | Statically typed scalar conversions and JSON output | Go's `any` type inspection, reflection, and arbitrary container conversions are not ported. |
| `Z` | `TemplateChain` construction from strings or files, cached marker offsets for `#{key}`, `/*!key*/`, `[/*key*/]`, and `{/*key*/}`, explicit reload, and auto-refresh based on file modification time; typed string dictionary rendering and stateless file rendering | The cache is stored in one growable byte buffer and updated in place. Auto-refresh stats on each render but reads and reparses only when the mtime changes. Dynamic `any` template values remain unsupported. |

### ClickHouse native integer parameters

The native named-parameter builder has scalar constructors and homogeneous
array constructors for signed and unsigned 8-, 16-, 32-, and 64-bit integers.
Values use exact decimal text; the query
placeholder type (`Int8`, `UInt32`, and so on) selects ClickHouse's destination
width. Boundary values are covered by the protocol encoder tests.

### W2 nested model readers

`RequestFieldJsonNode` exposes nested objects and arrays, and the
`RequestModelFieldNode` plus typed scalar readers resolve `json` tags inside a
nested object. `RequestFieldEachObject` and `RequestModelEachObject` visit
top-level and nested arrays of objects; they validate every element before
invoking the visitor, so a malformed element cannot leave partial model
updates. Visitors can use the `RequestModel*` readers for each item. Handlers
still assign values into concrete Goose structs; generated recursive struct
binding and Go/Fiber domain invocation remain unported.

### Tarantool DML parity

Goose `D/Tt` now encodes and sends Tarantool IProto select, insert, replace,
delete, update, and upsert requests. Callers choose numeric or name-based
space/index references and provide key, tuple, and operation values as complete
MessagePack arrays. `TarantoolSelect` takes offset, limit, and iterator
explicitly; pass the same values as the Go request builder to match its defaults
or overrides. Responses remain raw MessagePack bytes, with the existing bounded
`S::MsgpTree` accessors for typed reads. The connection is synchronous and
caller-owned: this does not port Go's schema resolver, dynamic `any` decoding,
connection pool, or concurrent request multiplexing. Unit tests compare request
body encodings. The local protocol peer checks all six request types and
bodies, echoes matching sync values for five requests, then returns a wrong sync
for the last one to verify the client rejects the response and disconnects.

The Redis session in `D/Rd` speaks RESP2 over `goose-http` sockets. It covers
string keys with string/integer values, TTL and expiring sets,
increments/decrements, string maps encoded as JSON, and list operations. It
applies the configured key prefix to string, TTL, counter, and map operations;
list helpers preserve the Go implementation's unprefixed-key behavior. It
reconnects/authenticates after a transport failure on the next call without
replaying the failed command. A session owns one blocking socket; connection
pooling and concurrent commands are not implemented. Its local peer integration
test checks binary-safe values, auth/database selection, prefixing, nil replies,
integers, and string arrays.

Other known gaps include remaining Go database drivers, additional ClickHouse
array/map parameter types beyond the currently supported scalar, primitive
array, `Map(String, String)`, and UTC date/time forms, non-UTC date/time
preservation, TLS, compression, nested/decimal result types, and pooling;
PostgreSQL TLS, pooling, and float/numeric/date-time/UUID/array
decoders; Tarantool's Go-style interface-map conversion and concurrent
request handling; migrations; reflection-based ORM and struct conversion;
Go-style `any` JSON map/slice conversion; caller/process introspection; AES;
bcrypt-compatible password encryption/checking; architecture-specific XXH3 SIMD
paths; and dynamic template values. Ambiguous Tarantool
operations are intentionally not replayed.
Goose templates currently use typed string maps.

The Goose W2 port uses the HTTP/router API in `github.com/kaitk/goose-http`
`v0.5.10`, the same pinned version used by the local WebSocket benchmark. Unlike
the Go generator, W2 route descriptors are declared explicitly in Goose code;
they are not inferred from Go source files. Route handlers are Goose functions
with signature `(req: const http::Request&, body: const u8[:], out: http::Reply,
router: http::Router&)`; they can use `http::param` for matched path values.
The CLI output expects a sibling `<handler>Cli(args: const u8[:][:])` function.
The GraphQL output is portable SDL rather than a Go resolver implementation.

Goose dictionaries require fixed-size key and value types. Use a concrete type
such as `dictionary<const u8[:], i64>` or `dictionary<const u8[:], bool>`;
Gotro's reflection-based access to arbitrary `any` values has no direct
equivalent in this port. The JSON map serializers accept valid UTF-8 string
keys and values; integer keys are serialized as decimal object keys. MessagePack
output covers homogeneous primitive arrays and maps with string or `i64` keys
and string, `i64`, boolean, or `f64` values.
The `M::ToJson` and `M::ToMsgp` overloads route dictionaries with those fixed
key/value types to the corresponding typed encoders; they do not accept
arbitrary `any` values. `M::IntoJson`, `M::IntoMsgp`, and `M::IntoJsonPretty`
cover the string-keyed boolean map (`M.SB`); Goose has no runtime `any` value
with which to mirror the dynamic `M.SX` variants.

`S::MsgpAsIntArr`, `S::MsgpAsFloatArr`, and `S::MsgpAsStrArr` decode MessagePack
integer, numeric, and string arrays respectively and return a success flag.
The float reader accepts integer and float encodings, converting unsigned 64-bit
integers to `f64` with the usual precision limit. `MsgpToIntArr` and
`MsgpToStrArr` preserve the Go convenience wrappers' empty-result-on-error
behavior. The readers accept fixarray, array16, and array32 headers, reject
truncated values and trailing bytes, and copy decoded strings into
`A::StringList` storage.

`S::JsonAsStrStrMap` and `S::MsgpAsStrStrMap` decode strict string-to-string
maps and return a success flag. Their `JsonToStrStrMap` and `MsgpToStrStrMap`
wrappers return an empty map on invalid input. Each call takes a caller-owned
grow-only byte arena; decoded keys and values are copied there, so keep the
arena alive and unchanged for as long as any returned map is used. JSON keys,
including escaped keys, are decoded before insertion. The readers reject
non-string entries, malformed input, and trailing data.

`Z::FromString` and `Z::ParseFile` create template chains; `Z::ParseTemplate`
returns a rebuilt chain with replacement source, and `Z::Reload` returns the
latest chain and a success flag. The chain stores its filename, source, and
compiled spans in one resizable cache buffer, so auto-refresh can replace that
buffer in place while preserving Goose's frozen variable-size field rules.
In-memory chains reload as themselves.
File-backed chains with auto-refresh enabled compare the file mtime on each
render and read/reparse only when it changes. A small `Z/zmtime.c` sidecar
provides the metadata lookup because the Goose standard `os` API does not yet
expose file timestamps. Parsed literal/key spans are cached and reused across
renders.
`print_debug` reports missing and unused parameter names through `L::Print`.
On this Linux machine with Goose v2026.5 JIT, a warm 2,000-iteration run over
a 32-marker template measured about 7.87 µs/render for the previous marker scan
and 4.78 µs/render for cached spans. For file-backed rendering, read+scan was
12.19 µs/render versus 6.10 µs/render with the mtime check and cache. These are
single-run local measurements, not portable performance guarantees.

`A::StringList` stores length-prefixed UTF-8 byte strings in one growable byte
buffer because Goose does not allow nested growable arrays. The Go APIs and
their behavior remain available in the original packages.

Coverage is intentionally recorded here as it grows. A package appearing in
the table means only the listed surface has been ported and tested, not that
every exported Go symbol in that package has a Goose equivalent.

`D/Pg` additionally exposes checked `Pg::Int64` and `Pg::Uint64` readers for
PostgreSQL text-format numeric columns, `Pg::ParamUint64` for exact decimal-text
binding, and `Pg::DateUnix` for ISO date text. The numeric readers report
`false` for `NULL`, malformed, or out-of-range values; the unsigned reader
also rejects negatives. `DateUnix` returns UTC midnight and supports four-digit
AD dates; use `Pg::Text` for other date representations. Bound values need a
compatible SQL type context. The local protocol-peer test covers signed and
unsigned limits, overflow, `NULL`, a maximum-`u64` round trip, leap-day parsing,
and malformed dates. Arbitrary-precision numeric, timestamp/time-zone, UUID,
and array decoding, pooling, migrations, ORM generation, and live-server
validation remain unfinished.
