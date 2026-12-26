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
make goose-test-tarantool-pool
make goose-format-check
make verify-goose-port
```

`goose-fetch` fetches dependencies declared by the port's Goose test programs,
including pinned `goose-http` and `goose-tls` for HTTP and database TLS
clients, plus pinned `goose-http` for W2. Both `goose-check` and `goose-test` run it as a
prerequisite. `goose-test` checks and runs every `*_test.goose` program in the
ported package directories. `goose-test-integration` exercises Tarantool
connection loss and recovery plus the concurrent pool's queue, CHAP-SHA1,
sync validation, and timeout cleanup; Redis RESP2 commands; ClickHouse native primitive,
fixed-string, date/time, nullable, Decimal coefficient, settings, and string/scalar-parameter checks,
including a native TLS query and rejection of a trusted certificate with a
mismatched IP SAN, plus PostgreSQL startup, parameterized row
reads, command completion, and TLS startup against local protocol peers;
Elasticsearch request construction, hit traversal, and early-stop callbacks;
and Meilisearch search, document submission, task polling, and index settings
against local protocol or HTTP peers.
The port uses the Goose language compiler, not the unrelated Goose database
migration CLI.

The generic fixed-array `X::FromMsgp` overloads require Goose's inferred
`i64` generic array-extent support (upstream compiler commit `e954da1` or
later). Goose v2026.5 cannot parse those signatures. Set `GOOSE_BIN` to a
compiler that includes this feature when running Goose checks or tests.

## Current coverage

ClickHouse's supported nested JSON shapes and depth limits are documented in
`D/Ch/README.md`. Tuple fields in `Array(Map(...))` values can recurse through
the 64-level type-depth bound when their leaves are supported scalars, scalar
arrays, or Maps with supported scalar or scalar-array values. Recursively
nested Tuple fields also accept Array-of-Tuple leaves when their Tuple members
are supported scalars or scalar arrays. Nested Map chains inside those
recursively nested Tuple fields use the iterative reader when their terminal
leaves are supported scalars or scalar arrays, within the 64-level bound.

The Goose `D` namespace also exports Go's six adapter-name constants for
Redis, Scylla, PostgreSQL, Dummy, ArangoDB, and Aerospike, plus `Z`, `ZZ`,
`ZJ`, `ZI`, `ZLIKE`, and `ZS` aliases for the corresponding `S` SQL-literal
helpers. `ZJ` matches Go's `D.ZJ` alias to `S.ZJJ`. Goose exposes these as
statically bound functions; Go's package-level aliases are mutable function
variables.

For the in-memory Dummy adapter, stateless `Dummy::Product()` matches Go's
`DummySession.Product()`. Goose's `Dummy::NewDummy(session)` clears caller-owned
storage because Goose cannot return a newly allocated Go-style session pointer.

Goose `Z::RenderTo(chain, values) { piece => ... }` is the writer-callback
counterpart to Go's `TemplateChain.Render(io.Writer)`. It sends literal and
placeholder pieces in order, including empty literal pieces, and returns the
accepted byte count plus a failure flag. The callback should consume each byte
slice synchronously or copy it before retaining it. A short write or callback
error sets the failure flag but does not prevent later pieces from being sent.

Goose `Z::Parts` and `Z::Keys` expose read-only snapshots of Go's corresponding
`TemplateChain` fields; their byte slices borrow the cached source until the
chain is reparsed or refreshed. `Z::Filename`, `Z::ModTime` (as `T::Timestamp`),
`Z::AutoRefresh`, `Z::PrintDebug`, and `Z::InMemory` expose the other chain
state, with setters for its boolean flags. `Z::ParseTemplate` remains the safe
way to replace content while keeping the internal offset cache consistent.

| Go package | Goose coverage | Notes |
| --- | --- | --- |
| `D` | Typed SQL builders; Goose clients for ClickHouse (HTTP/native), Elasticsearch, Meilisearch, PostgreSQL, rqlite, Tarantool, and Redis; typed `DummySession` and PostgreSQL session adapter | ClickHouse has Go-compatible table/materialized-view SQL builders and automatic ordinal rename/type/add-column migrations, plus explicit table-list migration and schema-check functions. Clients use caller-owned `goose-http` sockets; PostgreSQL uses the goose-postgres protocol core, Gotro-owned `D/Pg/PgPool.goose` event-loop pool, and blocking `Pg::Adapter`; the blocking PostgreSQL adapter verifies TLS 1.2 and TLS 1.3, while the event-loop pool supports verified TLS 1.3 only. ClickHouse HTTP supports `http` and verified `https`; its native TCP client supports plaintext, opt-in verified TLS 1.3 with system roots or a supplied CA PEM, and optional LZ4/LZ4HC compression, plus common scalar and nullable results including UUID as canonical lowercase text, exact Decimal32/64/128/256 coefficients, `Date`/`Date32` ISO-text accessors, and UTC `DateTime`/`DateTime64` text accessors preserving declared fractional scale. Native result arrays, scalar maps, and tuples can be read as compact JSON for integer, boolean, Float32/64, exact decimal, UUID, string, and fixed-string values, including nullable array elements, map values, and tuple fields; named tuples become JSON objects and unnamed tuples become arrays. Nested arrays through 128 levels over supported scalar or tuple leaves are accepted with a depth bound. Tuples can recursively contain supported scalar fields, further tuples, scalar arrays, and Maps with supported scalar or scalar-array values up to the 64-level type-depth bound. Tuple fields also support `Array(Tuple(...))` with supported scalar, scalar-array, and Map members; Map members support scalar/scalar-array values, nullable values, and nested Maps whose terminal values are supported scalars or scalar arrays. Top-level and Tuple-field `Array(Map(...))` columns support Map values that are supported scalars, arrays of supported scalars, arrays of Tuples with supported scalar or scalar-array fields, or Tuples with supported scalar, scalar-array, and Map fields, including nullable values and nested Maps inside Tuple fields; nested Map values with supported scalar or scalar-array leaves are also supported through the 64-level type-depth bound. Nested Tuple members within Array(Tuple(...)) can recurse through the 64-level type-depth bound when their leaves use supported scalars, scalar arrays, or Maps with supported scalar/scalar-array values, including nullable values and nested Maps; Tuple-valued Map entries inside Array(Tuple(...)) support nullable Tuple values whose fields use supported scalars, scalar arrays, or Maps with supported scalar/scalar-array values, including nested Maps. Other tuple fields may use Maps whose values are supported scalars, scalar arrays, or Tuples with supported scalar or scalar-array fields. Tuple-field Map chains are decoded iteratively through the 64-level overall type-depth bound when their leaves are supported scalars or scalar arrays. Other nested Map/Tuple values beyond those shapes remain unsupported. Arrays deeper than 128 levels and non-finite floats are unsupported. Native named parameters support strings, signed/unsigned integers, booleans, floats, UTC date/time, and exact-text Decimal scalars and arrays; maps support String, signed/unsigned integers, Bool, Float32/64, Date, Date32, UTC DateTime/DateTime64, and exact-text Decimal values, with nullable values through `is_null` entries and matching `Map(String, Nullable(T))` placeholders. PostgreSQL covers URL/SCRAM startup, verified TLS 1.2 and TLS 1.3 in the blocking adapter and TLS 1.3 in the pool for `sslmode=require`, `verify-ca`, and `verify-full`, hostname verification, system CA roots or an `sslrootcert` PEM file, prepared queries, typed parameters, `QInt`/`QFloat`/`QBool`/`QStr` first-row readers with explicit found and error results, caller-owned-cache `CQInt`/`CQFloat`/`CQBool`/`CQStr` scalar readers with explicit found/errors, per-query deletion and bucket invalidation, `QIntArr`/`QStrArr`/`QJsonIntArr` first-column collectors with validity and error results, `QTsv` text export with Go-compatible tab/newline and NULL formatting, transactional `FixSerialSequence`, exact arbitrary-precision finite NUMERIC coefficients and scales plus tagged NaN and infinity values, checked integer/date/timestamp/UUID parsing, and one-dimensional text arrays with nullable string plus checked signed/unsigned integer, float64, and boolean accessors. `CQ*` uses the `RamCache::Init` TTL chosen by its caller; use three seconds to match Go's default. `QJsonIntArr` applies Go's `X.ToI` conversions to JSON scalar array members. `sslmode=disable` is plaintext-only; `allow` tries plaintext first and retries TLS after a failed startup; `prefer` tries TLS first and downgrades only when the server explicitly responds `N` to PostgreSQL's SSLRequest. `QStr` copies its result so it remains valid after the row callback ends. Tarantool covers CHAP-SHA1, ping, SQL/DML, reconnect-on-next-call, bounded MessagePack traversal, call-based static schema creation, append-column and type-change migrations with Go-compatible default replacement, shorter declared formats, auto-increment sequences, parallel 20,000-ID stable-range backfills (up to eight compiled workers with a usable integer `id` and at least two ranges; otherwise sequential), unique/compound/spatial/ordinary index creation, phase callbacks before reformat and unique1/2/3, compound-unique, and spatial index stages, and field checks. The opt-in Goose `TarantoolReconcileIndexes` API alters changed indexes, creates requested indexes, and removes declared stale secondary indexes when fields and engine are unchanged; field checks do not verify indexes. Redis covers RESP2 strings, counters, Cluster topology discovery via `CLUSTER SHARDS` with `CLUSTER SLOTS` fallback and slot-aware routing, typed primitive JSON maps with optional TTL, nested JSON object trees through `RedisGetMSXTree`, and lists. `DummySession` uses a caller-owned typed tagged value (`string`, `int64`, `float64`, `bool`, or validated JSON text), TTLs, expiry, increment, and deletion; JSON text is the typed substitute for `M.SX`, and explicit `X::Any` MessagePack values are supported through `SetAny`/`FadeAny`/`GetAny`; concurrent access remains unsupported. Elasticsearch and Meilisearch expose raw JSON-oriented REST operations. Rqlite supports authenticated or unauthenticated JSON statement batches for `/db/execute` and `/db/query`, returns the raw JSON response, and reports HTTP plus per-statement SQL errors. Driver-specific limitations and remaining parity differences are noted in this row. |
| `D.RamCache` | Caller-owned typed in-memory cache | Both implementations apply the constructor TTL by default and support per-entry TTL through `SetValueTTL`/`SetAnyTTL`, typed `SetStr`/`SetInt`/`SetFloat`/`SetBool` and `GetStr`/`GetInt`/`GetFloat`/`GetBool`, plus checked JSON and dynamic Any helpers. Go accepts arbitrary Go values through `Set`/`SetValue`/`SetValueTTL` and distinguishes explicit `SetAny` values; Goose accepts tagged `Dummy::Value` plus string, `i64`, `f64`, and bool overloads on `Set`/`SetValue`/`SetValueTTL`, with dynamic `X::Any` through `SetAny`/`SetAnyTTL`. Both reject keys longer than 65,535 bytes before eviction or storage, matching BigCache's 16-bit key header. Go uses BigCache's FNV-1a 1,024-shard hard byte cap and FIFO byte queue; Goose `Init` mirrors per-shard capacity, FIFO marker retention, queue growth, and ring-wrap behavior. Goose's caller-owned key index is single-threaded; Go's concurrent map and BigCache are concurrency-safe. `InitBytes` provides a Goose-only global byte cap. Stored value bytes are outside both caps. |
| `A` | Common statically typed array helpers, packed indexed `A::X` storage, and JSON/MessagePack conversion for heterogeneous values | `A::X` is the packed Goose counterpart of Go's `[]any` and is also aliased as `X::AnyArray`. `XSetNull`/`XIsNull` preserve a nil slice separately from an empty one; `XClear` and pushes create a non-nil array. `ToJson`/`XToJsonChecked` cover null, booleans, signed/unsigned integers, finite Float32/64, strings, binary as base64, JSON-number tokens, nested JSON-compatible MessagePack values, and standard timestamp extensions; unsupported extensions, malformed payloads, and non-finite floats are rejected. `ToMsgp`/`XToMsgpChecked` encode Goose `i64`/`u64` values with the fixed-width markers used by Go's MessagePack encoder for dynamic `int64`/`uint64`; typed integer-array helpers retain compact integer encoding. Native Go `int`/`uint` values are compactly encoded by the Go library and serialize to the same JSON numbers, but Goose does not distinguish those native Go types from its 64-bit integer fields. `X::Any*` adapters read/write tagged values over this same storage. Primitive `A` array overloads remain typed. |
| `B`, `C`, `I`, `F` | Boolean, character, integer, float, and date formatting helpers | Go `int`/`uint` helpers map to Goose `i64`/`u64`, matching on 64-bit targets. Boolean text, ASCII-only character classes, integer and float boundary formatting, signed/unsigned min/max, padding, ordinal suffixes, and epoch-date edge cases have paired parity coverage. |
| `M` | Generic dictionary operations including `Set`, typed `GetStr`, `GetInt`, `GetUint`, `GetFloat`, and `GetBool` accessors for supported maps, key sorting, prefix filtering, merging, `ToScylla`, `Pretty`, `PrettyFunc`, and deterministic JSON/MessagePack encoders for typed maps and explicit `X::Any` string-keyed maps | `KeysConcat` supports both string-keyed and signed-integer-keyed dictionaries; `IntKeysConcat` remains available as a Goose compatibility alias. `GetInt`, `GetUint`, `GetFloat`, `GetStr`, and `GetBool` also read supported scalar values from explicit `X::Any` maps using X's conversion rules; missing or unsupported values return zero values. `FromJson` merges JSON object fields into an existing string-keyed `X::Any` map, initializes invalid/null values from objects, and treats a JSON `null` root as a successful no-op; invalid JSON and non-object roots are rejected without changing it. `ToSX` converts an explicit integer-keyed `X::Any` map to string keys, preserving values and rejecting non-integer keys or unsigned keys above `i64`. `IntoJson`, `IntoJsonPretty`, and `IntoMsgp` cover the string-keyed boolean map and explicit `X::Any` values. The `ToJson*`, `ToMsgp`, and matching `Into*` overloads accept explicit `X::Any` nulls or maps with string root keys and report success; JSON rejects unsupported nested values while MessagePack preserves valid extensions. Custom Go types, pointers, and `fmt.Stringer` behavior are not introspected; Go-side `M.GenerateGooseStructMapperSource` emits explicit converters for supported struct fields and recursively validates nested dynamic collections. |
| `L` | Basic file helpers, list- and callback-based line reading with early stop, call-site-labeled print/error/panic and slow-call logging, CPU/RAM usage sampling from Linux `/proc/stat` and `/proc/meminfo`, and the `WebBR` formatting constant. Optional process execution is in `LProcess`; caller-owned logging is in `L/log`. | Call-site file and line are available, but Goose has no runtime stack walk or function-name metadata; parent helpers report their direct call site unless the caller supplies another location. CPU sampling uses a caller-owned `CpuMeter` because Goose has no mutable package globals; its first sample establishes a baseline. `L/log` provides severity filtering and optional Go-compatible ANSI level colors, call-site output, and explicit `X::Any` arrays rendered as JSON to stderr; it uses Go-compatible local millisecond timestamps by default, with an opt-out, and avoids global state but does not provide Go's configurable backends or variadic `any` formatting. `LProcess::RunCmd` captures joined output; `LProcess::PipeRunCmd` streams separate stdout/stderr while the child runs. Both expose explicit process status/code and optional timeout/cwd/environment settings, rather than Go's error-return and logging side effects. Cross-stream interleaving is not preserved. |
| `S` | Common string search, splitting (including predicate-based Unicode fields), slicing, validation, formatting, identifier casing, CB63 encoding/decoding/random generation, XXH3 64-bit hashing, unsalted SHA-256 and bcrypt password hashing, the `WebBR` formatting constant, legacy quoting helpers, secure password generation, typed JSON/MessagePack array readers, strict primitive JSON and MessagePack map readers, a dynamic JSON document-tree owner with root/member/scalar accessors, typed MessagePack append helpers for nested arrays/maps, signed/unsigned integers, floats, strings, binary, and extensions, offset-based map/array traversal, bounded flat recursive MessagePack tree materialization with root lookup and typed scalar accessors, recursive JSON-tree to MessagePack and MessagePack-tree to JSON encoders, recursive value-boundary checks, and AES-CTR/MessagePack/base62, versioned AES-256-GCM/MessagePack/base62, and bcrypt helpers in `S/Crypto` | `ToLower` and `ToUpper` use generated Go Unicode simple-case mappings; `ToTitle` matches Go's English `x/text/cases.Title` behavior, including multi-rune mappings and contextual final sigma. `LowerFirst` and `UpperFirst` map one UTF-8 code point; identifier casing remains ASCII-only. `ValidatePhone` preserves Unicode decimal digits using generated Go Unicode digit ranges. Predicate splits return the packed A::StringList type. JSON trees follow RFC 8259 and the caller-owned root must be parsed once; the owner retains parser nodes and decoded escapes while borrowing unescaped strings from the source. `JsonToStrArr` and `JsonToIntArr` accept the JSON5 array subset described below; `JsonTree` remains strict RFC 8259. Goose exposes `X::AnyFromJson` for an owned dynamic value; `S::JsonTree` remains a separate parsed-tree API. The typed JSON map readers cover string, signed and unsigned integers, float, and boolean values. `JsonAsStrUIntMap` scans original unsigned integer tokens to preserve exact full-range `u64` values; the generic JSON tree stores values above `i64` as `f64`, while `JsonTreeToMsgp` preserves original integer tokens through `u64` and rejects larger integers. Typed MessagePack map readers cover string keys with signed/unsigned integers, floats, booleans, and strings. MessagePack tree nodes and byte spans borrow the source buffer; the tree is capped at 64 nesting levels and one million nodes, offers checked string/bytes/integer/unsigned/float/boolean/nil accessors, and does not create Go-style interface values; `X::Any` is the separate owned dynamic representation. `JsonTreeToMsgp` encodes JSON-compatible nodes to MessagePack; `MsgpTreeToJson` encodes the reverse direction, renders binary payloads as base64 strings, and supports string, binary, nil, signed, and unsigned map keys and rejects other key types, extension values, non-finite floats, and invalid UTF-8 rather than emitting invalid JSON. `S/Crypto`'s byte-oriented helpers accept one caller-encoded MessagePack value; `EncryptAESAny`/`DecryptAESAny` and the GCM counterparts accept explicit `X::Any` values, while Goose cannot implicitly convert arbitrary Go records. AES-GCM uses a 32-byte key, a random 12-byte nonce, and authenticates the `gcm1:` version prefix. The legacy AES-CTR format remains unauthenticated. Bcrypt `EncryptPassword` uses Go's default cost (10) and aborts for passwords longer than 72 bytes; `CheckPassword` returns false for either a mismatch or invalid hash, `CheckPasswordStatus` in both languages distinguishes `Valid`, `Mismatch`, and `InvalidHash`; Go `CheckPassword` also returns the underlying bcrypt error. `RandomCB63` remains random-only; `InitCB63Generator` and `RandomCB63WithGenerator` reproduce Go's monotonic final chunk for multi-chunk IDs. Serialize access to one initialized generator for process-wide uniqueness; concurrent calls need caller synchronization, and independent generators have independent counters. Goose uses scalar XXH3 and does not include Go's architecture-specific SIMD paths. The legacy Z* quoting format is not a safe substitute for bound SQL parameters. |
| `T` | Go's exported time-layout string constants; local-zone current-time and `UnixTo*` formatting, explicit UTC and caller-supplied IANA-zone formatting, age calculations, Unix nanosecond conversions, sleep, random sleep, and closure-based elapsed-time tracking | `LocalOffsetAt` and `UnixAtLocal` use the platform C runtime for the host zone, whose timezone data stays cached instead of being reparsed per call. Current-time helpers and `UnixTo*` match Go's `time.Now` and `time.Unix` local-zone behavior for file-backed zones; the FFI returns Go's UTC fallback for POSIX-form `TZ` text without a matching TZif file. `UnixAtOffset` applies a checked caller-supplied fixed UTC offset; `LoadLocation("", ...)` and `LoadLocation("UTC", ...)` return fixed UTC, while named `LoadLocation` lookups check `ZONEINFO` first as a directory or uncompressed ZIP, then common Unix TZif directories. `LoadLocationFrom` accepts either source form, and `ParseLocationData` reads TZif bytes. `LocationOffsetAt` applies transitions and POSIX footer rules, including future DST. Callers can reuse a `Location` across timestamps with `UnixAtLocation` and the `To*AtLocation` formatters. `ToIsoNanoStrAtLocation` takes Unix seconds and the subsecond nanoseconds separately, so it preserves Go's full `time.Time` range while matching the six-digit fractional ISO precision and IANA-zone rules. The direct `To*` formatters remain UTC-based because Goose timestamps do not carry a Go `time.Time` location; `ToIsoStr(Timestamp)` keeps Go's six-digit fractional precision. The `EMPTY` sentinel is preserved, and offset application rejects values outside ±24 hours and signed overflow. Fractional Unix-second inputs truncate toward zero before formatting. `LoadLocation("Local", ...)` follows Go's Unix process `TZ` rules: an unset variable reads `/etc/localtime`; empty, `UTC`, and unresolved values select UTC; one leading colon is stripped; absolute paths load TZif data directly; and relative names use Go's standard Unix zoneinfo roots without consulting `ZONEINFO`. POSIX TZ expressions are treated as zone names by Go's `time.Local` and fall back to UTC when no matching file exists. |
| `W2` | Typed route descriptors, HTTP route matching and typed parameter extraction using `goose-http` v0.5.10, Goose HTTP server source generation, CLI dispatch source generation, API JavaScript docs, GraphQL SDL generation, common request metadata (including raw URI, POST detection, first-URI-segment extraction, and scheme/host formatting), query-only string/integer/float accessors, a typed request-context builder, session user-agent prefix, random token candidate generation and validation, named scalar query/body helpers, descriptor-based scalar readers, JSON primitive-array and string-map readers, generated JSON/query/form primitive-array binders, model collection binders, and top-level known-model array binders, nested JSON node access, nested scalar and collection readers, callback traversal of root and nested object arrays, multipart file extraction and saving, response status/redirect/cookie handling, the `X::Any`-backed `W.Ajax` info/error accumulator, and JSON response traces | `GenerateGooseConfigSource` can emit descriptors from the Go AST; pure Goose projects declare them explicitly because Goose has no Go AST/reflection equivalent. `RouteParamInt`, `RouteParamU64`, and `RouteParamBool` apply the Go `X` conversions to the matched route value; absent or invalid numeric parameters become zero and absent booleans become false. Generated route paths may omit their leading slash and `ApiPrefix` joins paths using Fiber group-path rules. Route matching follows Fiber's defaults: ASCII case-insensitive paths, ignored trailing slashes, and `HEAD` handled by `GET`. W2 matching supports up to 30 captures. `RouteParam` and generated `w2_route_param` can read any capture, while the raw `goose-http` `router.params` adapter exposes only the first eight; dot-segment and escaped-control rejection remains in effect. `SessionUserAgentPrefix`, `SessionTokenCandidate`, and `SessionTokenMatchesUserAgent` reproduce W's SHA-256/base64 user-agent prefix and eight-chunk CB63 suffix; the application must still check candidate uniqueness and own the session store, renewal, and lifecycle policy. `SetSessionMaxAge` lets the application pass its session store's remaining TTL to the response cookie. `RequestURL` retains the raw request-target, including query and percent-encoding. `RequestIsAjax` matches the legacy W method check for POST; `RequestFirstPath` matches `W.Context.FirstPath` by stripping the query before selecting the first path segment. The `NewAjax`/`Ajax*` helpers preserve the JSON response accumulator over explicit `X::Any`; `AjaxErrorIf` and `AjaxTestError` accept a boolean in place of Go's `error` interface. `RequestProto` matches Fiber's default proxy-scheme headers (`X-Forwarded-Proto`, `X-Forwarded-Protocol`, `X-Forwarded-Ssl`, and `X-Url-Scheme`) and accepts transport TLS as an explicit caller input because `goose-http` requests do not retain TLS state. `RequestHost` uses the first `X-Forwarded-Host` value when present; `RequestHostURL` combines that hostname with the selected scheme. `BuildRequestContext` fills a caller-owned typed context with the scalar HTTP metadata from Go's `RequestCommon`; callers supply transport peer/TLS and policy values, and the server adapter supplies the request body and attaches tracer context. `RequestMultipartFile` parses a named upload from that body, and `SaveUploadedFile` writes the extracted content to a caller-selected path. Query-only numeric accessors use Go's conversion behavior: integer queries accept integer or decimal text and truncate decimals toward zero; invalid or absent values become zero. Named string, integer, unsigned integer, float, and boolean inputs follow query-then-JSON/form-body precedence and session cookies override the parsed token; redirects default to 302 with an explicit status override. JSON array/map readers use field tags and borrowed strings require the parsed input to remain alive. Large unsigned JSON numbers should be encoded as strings. Nested model readers cover primitive scalars, primitive arrays, and string maps, and clear collection outputs when a value has the wrong shape. Object-array readers validate all elements before visiting, then visitors use typed nested readers to assign fields. Generated handlers receive the raw request, body, response, and matched router. `AddTrace`, `AddDbChange`, and `Traces` preserve Go's JSON trace shape. `AddAnyTrace` and `AddDbChangeAnyValues` accept explicit `X::Any` values, including nested maps, arrays, and scalars; they validate and serialize before mutating the trace, preserve wide integers, apply Go's default HTML escaping, and reject MessagePack extensions. The typed `DbTraceValue` helpers cover strings, signed/unsigned integers, finite floats, booleans, and null; `DbTraceRawJsonValue` accepts and validates caller-serialized nested JSON. `AddDbChangeLogs` handles string triples and `AddDbChangeValueLogs` validates typed batches atomically. Arbitrary reflected Go values and custom Go types still need an application serializer. Assigning generated fields to application structs, non-JSON map binding, reading transport peer/TLS state, hosting generated routes and choosing upload destinations, GraphQL authorization policy, and Go/Fiber domain invocation remain application-owned. `SetDebugJson` accepts caller-serialized JSON; callers can convert an explicit `X::Any` with `X::AnyToJson` first. `NewGraphqlHTTPHandler` parses, validates, and executes GraphQL queries and mutations using `github.com/gql-go/graphql`, with a required pre-execution authorization callback; pure Goose SDL generation still needs a GraphQL runtime. W2 can generate upload-aware routes and HTTP resolver adapters. |
| `W` | Partially represented through `W2`, including `W.Ajax`, `W.RequestModel` constructors/`IdInt`/`IsAjax`, `Posts.GetBool`/JSON getters and formatting, caller-owned session lifecycle transitions, and SMTP/MIME send helpers | `W2Http::RequestPostFormValue` returns both the first decoded form value and a `found` flag, covering `Posts.IsSet` including present-empty values. `PostsGetJsonMap`, `PostsGetJsonStrArr`, `PostsGetJsonIntArr`, and `PostsGetJsonObjArr` accept decoded form strings and return explicit parse status; dynamic values use owned `X::Any`. `PostsString` and `PostsNewlineString` match `W.Posts.String` and `NewlineString` for string-valued maps: sorted keys, trailing separators, 64/4096-byte truncation, and full masking of exact `pass`/`password` keys before truncation. `RequestModel` uses owned byte strings and `X::Any` for dynamic maps, with output-parameter constructors, `S.ToI`-matching `IdInt`, and the context POST flag copied by `RequestModelSetContext`; `CtxIsAjax` is a scalar snapshot because Goose root structs cannot be nested. Map and object-array helpers accept RFC 8259 JSON; string and integer array helpers accept the JSON5 array subset documented below. `RequestQuery` mirrors `fasthttp.Args.Peek`: the first duplicate wins, `+` becomes a space, valid escapes decode, and malformed percent escapes remain literal. Query, URL-encoded form, multipart text/file, response, session-token, and email helpers are listed under `W2`. `W2/mail` provides verified STARTTLS, system or caller-supplied CA roots, `AUTH PLAIN` plus `AUTH CRAM-MD5` for `SendRaw`, HTML/text alternatives, ordinary and inline HTML attachments, repeatable message and per-attachment MIME headers with Go-style defaulting, hidden Bcc envelope recipients, and compiled-Goose thread-backed `SendBCC`/`SendAttachBCC` wrappers that snapshot caller inputs; Goose JIT currently does not support threads. `SendRaw` fills an empty message `From` with the configured username, matching Go. Implicit TLS, OAuth, and read receipts remain unsupported. The process-global `SessionConnector` bindings and backend wiring remain application-owned; W2 exposes load/login/logout/touch/save transitions over explicit `X::Any` maps. `PanicFilter` depends on Go panic recovery and runtime stack walking; `LogFilter`, `SessionFilter`, `Engine.StartServer`, and `Context.Next` depend on Fiber/fasthttp middleware and server lifecycle. `Context.Render`/`Finish`/`Error` combine application templates and layout with a Fiber response; Goose has Z templates and W2 response builders but no equivalent Fiber context. W2 multipart and generated route helpers leave file destinations and server lifecycle to the application. |
| `X` | Statically typed conversions plus explicit `X::Any` values and adapters over packed `A::X`, with JSON/MessagePack conversion, checked dynamic-array, string-map, and object-array decoding, caller-backed nested typed-slice and typed-slice-map MessagePack decoding, nested array/map access, and string/integer-keyed map updates | Go-compatible dynamic decoders preserve null roots and MessagePack first-value semantics; packed `AnyArrayFromJson/Msgp` also preserve nil roots separately from empty arrays while retaining exact integer values and strict full-input validation. Object-array decoders also accept null elements. `AnyIntegerMapBuilder` indexes signed or unsigned keys and retains the last value for each key while preserving first insertion order. `X::Any` owns one dynamic value; `X::AnyArray` aliases the indexed `A::X` root type. Neither inspects custom structs at runtime; the Go-side `M.GenerateGooseStructMapperSource` emits explicit typed converters for supported fields. |
| `Z` | `TemplateChain` construction from strings or files, cached marker offsets for `#{key}`, `/*!key*/`, `[/*key*/]`, and `{/*key*/}`, explicit reload, auto-refresh based on file modification time, and indexed literal-part debug printing; rendering from homogeneous scalar dictionaries, mixed `TemplateValue` dictionaries, or string-keyed `X::Any` maps, including stateless file rendering | The cache is stored in one growable byte buffer and updated in place. `ParseTemplate` updates the caller-owned chain and returns a value snapshot, matching Go's in-place mutation behavior. Auto-refresh stats on each render but reads and reparses only when the mtime changes; if a refresh fails, both Go and Goose retain the last successfully loaded template. Explicit `Reload` and initial `ParseFile` failures return a diagnostic template plus a failure result, matching Go's error-bearing template chain. `Print` lists each literal template part with its index, matching Go. `print_debug` uses the caller source location for in-memory templates and emits grouped, sorted missing/unused key lists. `TemplateValue` supports null, string, signed/unsigned integer, float, and boolean values. Homogeneous dictionaries accept every Goose integer width, `f32`/`f64`, strings, and booleans, matching Go's scalar `X.ToS` formatting. `ValueString` borrows its input bytes, which must remain alive through rendering. Custom Go values still need an explicit adapter. |

PostgreSQL dynamic projections also expose Go's base helper names:
`QArray`, `QFirstArray`, `QFirstMap`, `QMapArray`, `QStrIdxArrMap`,
`QStrShiftArrMap`, `QStrArrMap`, and `QStrMapMap`, with matching query-param
overloads. Cached projections expose `CQMapArray`, `CQFirstMap`, and
`CQStrMapMap`, plus their custom-TTL `CTQ*` counterparts. These names forward
to the existing `*Any` helpers and keep Goose's caller-owned `X::Any` result,
validity flag, and `pg::Error[]` result model. The explicit `*Any` spellings
remain available.

PostgreSQL cached dynamic projections expose Go-named checked aliases
`CQMapArrayChecked`, `CQFirstMapChecked`, `CQStrMapMapChecked`,
`CTQMapArrayChecked`, `CTQFirstMapChecked`, and `CTQStrMapMapChecked`. They
forward to the owned `X::Any` APIs and retain Goose's explicit validity and
`pg::Error[]` results; Go's `RDBMS` exposes the matching checked methods with
Go dynamic-map results and `(value, valid, error)` returns. Typed cached
collections also expose `CQIntArrChecked`,
`CQStrArrChecked`, `CQStrStrMapChecked`, `CQIntStrMapChecked`, and their
`CTQ*Checked` custom-TTL counterparts. They preserve the typed result and
validity flag, return query failures in `pg::Error[]`, and take caller-owned
text storage for string-map keys and values.

Goose W2 now exposes pure counterparts for Go's session helpers and request
diagnostic formatters: `SessionString`, `SessionNewlineString`,
`SessionHeaderString`, `SessionIsWebMaster`, `RequestLogStr`, `RequestDebugStr`,
and `RequestHtmlStr`. `SessionIsWebMaster` takes the application-owned
webmaster map explicitly. The formatters take explicit
request, `SessionState`, and form-map inputs; debug and HTML formatting also
take the local date/time text, and dynamic-map formatting returns a validity
flag. `RequestLogStr` returns the log text without invoking a global logger.

Go `W.Context.AppendBytes`, `AppendBuffer`, and `AppendString` write through a
Fiber-owned buffer. W2 leaves response bytes with the caller: append to a
caller-owned growable byte buffer, serialize explicit `X::Any` values with
`X::AnyToJson`, and pass the body through the response builder. `AppendMap` and
`AppendAjax` therefore have composable Goose equivalents without another
Fiber-style `Context` wrapper. Template rendering, layout finishing, error
pages, and action-chain advancement remain coupled to the Go application's
Fiber context and lifecycle.

W2's `GenerateGooseConfigSource` also emits the route-aware JavaScript REST
client and TypeScript declarations from its explicit descriptors. The Goose
generator carries pointer, array-element pointer, JSON tag, and nested model
metadata so its generated client covers the same request/response shapes and
path-parameter requirements as Go's `GenerateApiClient`.

`Tt::TarantoolCallAny` accepts a valid caller-owned `X::Any` array as the
dynamic argument list for an `IPROTO_CALL`, matching the argument-array shape
of Go's `CallRequest.Args`; the raw `TarantoolCall` path still accepts encoded
MessagePack. Empty argument arrays are valid and malformed or non-array values
are rejected.

Goose `T::Timestamp` carries normalized UTC Unix seconds and nanoseconds for
Go `time.Time` values. `T::ToDateStr`, `ToDateTimeStr`, `ToDateHourStr`,
`ToHhmmssStr`, and `ToHumanStr` accept either a `Timestamp` or Unix seconds;
the timestamp overloads format in UTC and ignore sub-second precision, while
`ToIsoStr(Timestamp)` preserves Go's six-digit fractional precision.
`T::IsValidTimeRange` accepts either Unix seconds or three `Timestamp` values;
the timestamp overload compares nanosecond-accurate UTC instants with exclusive
start and end boundaries, like Go's `time.Time` implementation.
`T::Age` and `T::AgeAt` accept `Timestamp` overloads while retaining their
Unix-second overloads; `AgeTimestamp` and `AgeAtTimestamp` remain available as
explicit names. They preserve the sub-second precision used by `time.Since`
and `time.Sub` before truncating to whole hours. Goose timestamps do not retain
Go location or monotonic-clock metadata.

Goose function types are compile-time only and cannot be stored or passed as
runtime callback parameters. Callback APIs therefore use generic block syntax,
such as `T::Track() { ... }`.

The mutable argument-collection disparity exposed by Go `W.QueryParams` and
`W.Posts` is partly closed by `W2Http::Args`: Goose now supports parsing,
indexed iteration, first/all-value reads, add/set/delete, no-value entries,
copying, request adapters, typed bool/uint/ufloat getters, uint setting, and
fasthttp-compatible query serialization, including appending into a caller
buffer and returning query bytes. Goose uses indexed iteration and `u8[:]`
inputs instead of separate byte-slice overloads. Callback-based `ArgsAll` and
`ArgsVisitAll` preserve insertion order over borrowed byte views; `ArgsAll`
supports early termination and reports whether the callback consumed all
entries. Do not retain those views or mutate the collection during iteration.
`ArgsSort` and `ArgsSortKeys` match fasthttp's three-way comparator behavior
(`-1` for less, `0` for equal, `1` for greater) and retain input order for
equal entries. Go's native `range` syntax is language-specific, and
`WriteTo(io.Writer)` writes the serialized query once and returns the sink's
byte count and error. Goose `ArgsWriteTo` serializes once and calls a synchronous
writer callback once; its `ArgsWriterResult` returns the sink's byte count and
whether it reported an error, including short-write counts. The callback gets a
borrowed view and must copy it to retain the bytes. Goose does not carry a Go
`error` object or its error text.

Goose `A::StrJoin`, `StrToInt`, `StrContains`, and `StrAppendIfNotExists` also
accept the packed `A::StringList` type produced by Goose helpers, as well as
their slice forms. `StrsAppendIfNotExists` accepts all slice and `StringList`
input combinations. This lets those results flow through the same helper names
without conversion. `A::StrToInt` matches Go's `strconv.ParseInt` behavior: it
skips empty entries, maps invalid text to zero, and saturates signed overflow
at the `i64` boundary, matching the value Go retains when `A.StrToInt` ignores
the overflow error. `A::ParseEmail` trims address whitespace with Go's Unicode
whitespace set and preserves non-ASCII names while replacing its configured
punctuation characters.
Goose `A::JsonString` matches Go's JSON string quoting, including HTML-sensitive
and U+2028/U+2029 escapes plus invalid UTF-8 replacement. `A::ToJson` string
arrays/lists and `X::ToJson(u8[:])` share this formatter; dynamic `X::Any` JSON
uses it as well. Goose float arrays and `X::ToJson(f64)` accept the full finite
`f64` range and reject only NaN and infinities. `A::JsonFloat` centralizes Go's
float notation, including positive exponent signs and fixed/scientific thresholds.

Goose Tarantool also provides `TarantoolDropTable` and
`TarantoolTruncateTable`, matching Go `Adapter.DropTable` and
`Adapter.TruncateTable` with checked space names and returned call errors.

W2 covers the portable form, JSON, and route-value helpers of the deprecated
`W` package, including `RequestPostFields` and `RouteParamJsonMap`, with owned
`X::Any` results. It also exposes pure session/request diagnostic formatters
(`SessionString`, `SessionNewlineString`, `SessionHeaderString`,
`SessionIsWebMaster`, `RequestLogStr`, `RequestDebugStr`, and `RequestHtmlStr`);
`RequestLogStr` returns text without selecting or invoking a process-global
logger. `SessionHeaderString` matches Go's format, including its raw session
key, so applications still own any redaction policy before logging. The
process-global engine, middleware order, error-page/layout orchestration, and
server lifecycle remain application composition; `W.Engine.MinifyAssets`
remains a Go build-time step using `tdewolff/minify`.

For the typed JSON arrays, `S::JsonToStrArr` and `S::JsonToIntArr` use
Goose-local JSON5 array readers for line/block comments, single-quoted strings,
trailing commas, signed decimal and hexadecimal integers, quoted decimal/hex
integer coercion (including decimal strings with leading zeroes), and valid
JSON5 values that produce zero-valued entries when their element types
mismatch. Syntax errors reject the full array before returning any elements,
matching `json5b`'s validation-before-decoding behavior. Skipping a wrong-type nested
value is limited to 64 container levels. `S::JsonTree`, `X::AnyFromJson`, and
W2 JSON map/object helpers remain strict RFC 8259 JSON; Goose does not expose a
general JSON5 object-tree parser.

The `W2/http` module provides Goose HTTP accessors for multi-value
header/cookie/query fields, Basic authorization, `net/http`-style form-value
precedence, multipart file extraction, and buffered response Content-Type
sniffing through `W2Http::FinishResponse`, including Go's rule that a nonempty
`Content-Encoding` suppresses automatic sniffing. Shared Go/Goose fixtures
adapt the applicable request, header, cookie, response, and transfer cases from Go's
`net/http` tests; `W2/README.md` maintains current per-fixture counts and known
behavior differences. They cover parsed request fields (`RequestURI`, `Host`,
`UserAgent`, and `Referer`), a 10-case `ReadRequest` field/body/trailer
comparison, `Header.Get`/`Values`, request-cookie name/value/
quoted triples, `Request.FormFile`
metadata/content, response sniffing/body preservation, and malformed request
framing. `W2HttpServer::ParseRequest` applies the Go server's
default 1 MiB request-header cap before delegating to goose-http and returns
431 for oversized headers; a positive caller limit can override it. The W2
server adapter also accepts CONNECT authority form without a Host header and
preserves the method, target, headers, and effective host like Go. A nonempty
authority in an absolute-form URI or CONNECT target takes precedence over the
Host field, and URI userinfo is stripped from the reported host. Opaque,
empty-authority, and userinfo-only URI forms fall back to Host; the adapter
validates no-authority URI forms using a path-only copy and restores the
original request target. Ninety-six shared server-status cases cover Go
method/host/header validation, protocol
boundaries, and request framing, including a 2 MiB header rejected by the Go
server and W2 shim, plus LF-only request/header line endings, an LF-only request
body, and a CORS bypass check using an LF-only request. For these cases, the
adapter normalizes just its temporary parser head, keeps the raw body and request
slices unchanged, and its W2 header, host, cookie, and CORS helpers support both
line endings. Goose-http's direct `http::field_of`/`http::each_field` helpers
still expect CRLF. Go ignores
Transfer-Encoding on HTTP/1.0, including empty,
unsupported, and `chunked` values; it still rejects a control byte in that
header, and an empty HTTP/1.1 value returns 501. The adapter matches these
cases and keeps Content-Length framing on HTTP/1.0. It accepts valid
`Content-Length` values through
`MaxInt64` and long leading-zero values, rejects repeated lengths whose trimmed
text differs even if their numeric values match, and accepts valid chunked
requests that also carry a valid `Content-Length`. It performs these parser
workarounds on a validation copy and returns the original request slices.
`RequestContextAuthority`, `RequestContextProto`, and `RequestContextHost`
mirror the corresponding authority, scheme, and combined host behavior of
Gotro Go's fasthttp-backed `W.Context`; the explicit TLS argument supplies the
connection state absent from goose-http. The separate `RequestHost` and
`RequestProto` helpers retain Fiber's broader forwarded-header rules.
The adapter accepts Go's observed `PRI * HTTP/2.0` request and `PRI * HTTP/1.1`,
preserving the parsed method, target, and minor version; the HTTP/2 case also
preserves Go's close behavior.
Goose's request model has no `ProtoMajor` field, so
`W2HttpServer::RequestProtoMajor` and `RequestProtoMinor` read both versions
from the same original request text; `RequestProtoAtLeast` matches Go's
threshold comparison. `PathValue` and `SetPathValue` expose Go's ServeMux
wildcard and custom path-value behavior over the selected name/value pairs.

`W2::RequestURLComponents` fills a caller-owned root `RequestURLInfo` with the
parsed URL fields (scheme, opaque data, user/password presence, host, decoded
and raw path, `OmitHost`, `ForceQuery`, and raw query) for origin-form,
absolute-form, CONNECT, and asterisk targets. `RequestURLPath` and
`RequestURLRawQuery` return copies of the matching path/query fields, while
`RequestURLQueryValues` and `RequestURLQueryValue` match Go's
`url.URL.Query` and `url.Values.Get`, including strict percent decoding,
duplicate order, and first-value lookup. They remain separate from
fasthttp-style `RequestQueryValues`. `RequestURLUsername` and
`RequestURLPassword` match Go's `url.Userinfo` methods; password lookup
returns both the value and its presence flag, and `UserPresent` distinguishes
missing user-info from a present empty username.
`RequestURLParse` fills a caller-owned `RequestURLInfo` from a URL reference,
preserving escaped path and fragment hints and raw query text; it rejects
invalid control bytes, malformed component escapes, invalid IPv6 literals,
invalid host bytes, invalid ports, and relative first-segment colons.
The base-URL overload matches `url.URL.Parse` by resolving a parsed reference
against caller-owned base fields; a rejected reference leaves its output
unchanged.
`RequestURLParseRequestURI` matches `url.ParseRequestURI`: it accepts only an
absolute URI, an absolute path, or `*`, keeps literal `#` in path/query data,
and leaves its output unchanged for invalid input. Twenty-five shared Go/Goose
cases compare parsed fields and rejection behavior.
`RequestURLResolveReference` fills caller-owned output using Go's scheme,
authority, dot-segment, query-inheritance, and fragment-inheritance rules.
`RequestURLJoinPath` has parsed-URL and string-base overloads matching Go's
`URL.JoinPath` and `url.JoinPath`. Both join already-escaped path elements with
Go's slash and dot-segment cleanup rules while preserving query, fragment,
authority, and a requested trailing slash. The parsed-URL overload leaves its
caller-owned copy unchanged for a malformed element escape; the string-base
overload returns false and clears its result for an invalid base or element.
The shared 29-case fixture compares both Go forms, including empty and relative
bases.
`RequestURLMarshalBinary` and `RequestURLAppendBinary` emit the same URL
string bytes as Go's binary marshaler methods; the append form preserves a
caller-provided prefix. `RequestURLUnmarshalBinary` parses into a temporary
URL and copies it into caller-owned state only on success, so invalid input
leaves the destination unchanged. The shared URL-string fixture checks all
three methods across its 17 direct URL values.
`RequestURLEscapedPath` matches `url.URL.EscapedPath` for valid raw paths and
otherwise escapes the decoded path. `RequestURLRequestURI` matches
`url.URL.RequestURI`, including opaque URLs, empty-path fallback, and forced
queries. `RequestURLEscapedFragment` matches `url.URL.EscapedFragment`, keeping
a valid raw fragment hint and otherwise using fragment escaping. Fourteen
shared direct URL values cover empty, Unicode, reserved, malformed, and
mismatched raw-fragment cases. `RequestURLString` matches `url.URL.String` for
the represented fields, including authority/userinfo formatting, host/path
escaping, `OmitHost`, query flags, and fragments; sixteen shared direct URL
values cover those forms. `RequestURLRedacted` matches `url.URL.Redacted`,
replacing only a present password with `xxxxx` before formatting. Nine shared
cases cover absent, empty, and nonempty passwords, plus opaque URLs. Thirteen
request cases and three direct URL values cover `RequestURI`. Shared fixtures
cover escaped paths and hosts, IPv6 zones, opaque targets, and Go
`ParseRequestURI`'s handling of request-target
`#` as path content. The structure supplies fields plus `RequestURLIsAbs`,
`RequestURLHostname`, and `RequestURLPort` helpers for Go's matching
`url.URL` methods.
The Goose request parser percent-encodes raw UTF-8 request-target bytes only in
its validation copy, then restores the original target and header slices,
matching Go's accepted path and query values.
`W2::RequestClone` fills a caller-owned `RequestSnapshot` with owned method,
target, and raw header bytes plus scalar framing fields. Six shared header
cases and ten parsed-request cases compare its copied fields with Go
`Request.Clone`, including fixed-length and chunked requests, connection-close
behavior, and `Expect: 100-continue`. Goose tests also mutate the source buffer
to verify snapshot independence. Context and streaming body semantics remain
outside Goose's compact request model.
`W2::RequestHeaderClone` snapshots canonical header names and ordered values
into an owned `X::Any` map.
For malformed query escapes, the adapter validates an encoded copy but returns
the original target; `W2Http::RequestParseForm` keeps valid pairs and reports a
partial error like Go. Malformed path escapes remain rejected.
The adapter widens goose-http's parser head, line, field-count, and body limits
to match Go's 1 MiB default request-header cap and unbounded default request
bodies; callers can override the header cap. It scans `Content-Length` with
Go's signed 64-bit range and textual duplicate rule, normalizes values over
the standalone parser's 18-digit limit in a temporary validation copy, and
removes `Content-Length` from that copy for valid chunked requests before
restoring the original request slices. `W2::RequestHeader` and
`W2Http::RequestHeaderValues` hide framing fields after chunked transfer
framing. The `W2::RequestHeaders` snapshot follows Gotro's fasthttp-backed
`W.Context.Headers`: chunked requests omit `Content-Length` and expose the
normalized `transfer-encoding: chunked` value; empty requests other than GET
and HEAD expose the synthesized `content-length: 0`. It consumes raw identity
coding and canonicalizes Trailer names; the last Trailer field replaces earlier
declarations. Connection state follows fasthttp's per-field wire-order rules
and synthesizes `connection: close` when needed. The raw request `fields` slice
retains the original bytes.
Obsolete folded header continuations are unfolded into a single-space value
for `RequestHeader`, `RequestHeaderValues`, and the snapshot; only the parser's
validation copy is unfolded, so callers still see the raw header bytes.
The server adapter follows net/http's 501 rejection for `Transfer-Encoding:
identity`; the fasthttp-style snapshot behavior is separately tested against
the request-header state after fasthttp consumes that field.
`W2HttpServer::CrossOriginProtection` adds Go-oracle coverage for safe methods,
fetch metadata, Origin host matching, trusted origins, and direct ServeMux
bypass patterns: 49 policy cases and 20 origin-validation cases. Goose exposes
a deny decision for caller-owned response handling; it has no generic
`http.Handler` wrapper or Go-style concurrent configuration mutation.
Response tests also port Go's `TestInvalidHeaderResponse`: embedded and
repeated spaces in field names remain
visible and distinct from their literal `%20` spellings; W2 preserves them
through goose-http's stricter parser while leaving a leading-space first header
line rejected, matching Go. Three shared response cases also cover Go's folded
header continuations. Go's
`http.ReadRequest` and
Goose's `http::parse` agree on 34 of 44 parser cases. Go accepts the
asterisk-form `M-SEARCH *` request without `Host` in `TestStarRequest`, while
the pinned Goose parser rejects it under its HTTP/1.1 Host requirement. Goose
also rejects the four tested `CONNECT` forms, `NOTIFY`, the HTTP/2 `PRI`
preface, and one valid chunked request that also carries a numeric
`Content-Length`; Go accepts the request and ignores that field.
The `ReadRequest` cases compare shared request metadata and fixed/chunked body
consumption, including preservation of bytes after a fixed-length body and a
chunked trailer value. Goose keeps the request target raw and exposes parsed
URL fields through `W2::RequestURLComponents`, along with
`RequestURLIsAbs`/`RequestURLHostname`/`RequestURLPort` for those common
`url.URL` methods. It does not return Go's `url.URL` type. Its incremental body
state machine does not provide Go's general `io.ReadCloser` interface or
read/close error semantics.
The optional `W2HttpClient::Do` adapter also tests Go's default redirect policy
for buffered requests: 45 shared method/status/body-policy cases, 16 multi-hop
POST/DELETE sequences adapted from Go's `TestPostRedirects` and
`TestDeleteRedirects`, three shared HEAD/Content-Length cases, 14 Referer cases,
and 14 sensitive-header host-policy cases. Four shared TLS fixtures cover a
trusted CA, unknown authority, hostname mismatch, and HTTPS-to-HTTP mismatch;
the TLS peer uses TLS 1.3. Two shared timeout cases compare Go's
`Client.Timeout` at the header and body phases with Goose's per-I/O Session
wait limit; four more cases check the overall timeout budget across direct
requests and redirects. Goose detects both phase timeouts, but its buffered
response returns a body failure from `Do` with status zero, while Go exposes
the response and partial body before the body-read timeout. Its local HTTP
integration covers 37 supported method/status rows
plus the same redirect sequences, HEAD body suppression, body-header
stripping, custom `Request.Host` on relative versus absolute redirects,
redirect-body draining with connection reuse, five `TestTransportUserAgent`
cases, request/response `Connection: close`, fixed/chunked
`TestTransportReadToEndReusesConn` reuse, `CloseIdleConnections` forcing a
fresh socket, chunked-framed HEAD responses retaining socket reuse, Referer,
credential handling,
invalid/missing Location, the redirect limit, and nine
`TestTransportRejectsInvalidHeaders` cases that reject invalid fields before
opening a socket while accepting non-ASCII values and empty values. One
hundred empty-body responses confirm HTTP/1 connection reuse.
`W2HttpClient::DoWithCookieJar` mirrors Go's per-request and response-cookie
callback order. `W2HttpCookieJar::CookieJar` is an optional in-memory store
with host/domain/path matching, expiry, secure-cookie rules, and Go-compatible
path/creation ordering; its 262-action shared fixture, including cases adapted
from Go's `ChromiumBasics`, `ChromiumDomain`, `ChromiumDeletion`, and
`TestIssue19384` tests, is checked against `net/http/cookiejar.New(nil)`. Call
`SetPublicSuffixRules` to install owned canonical ASCII rules with standard
exact (`co.uk`), wildcard (`*.ck`), and exception (`!www.ck`) forms. The jar
applies them to domain-cookie rejection and site keys, and
`DoWithOwnedCookieJar` retains the policy across automatic redirects. Invalid
rules and policy changes while cookies exist are rejected; `Reset` clears
cookies but retains the policy. A Go custom-PSL oracle checks exact, wildcard,
exception, host-only public-suffix, and cross-site cases, and a live redirect
confirms that a `Domain=co.uk` cookie is rejected before the next request. The
live redirect integration also sends cookies selected from a preloaded jar and
verifies the final request header.
`DoWithOwnedCookieJar` also applies response cookies before automatic redirect
requests and selects the updated values on each hop. `Cookies` skips expired
entries without mutating the jar; a subsequent `SetCookies` call prunes them.
Goose's ownership checker rejects mutating the same multi-array jar from inside
a generic `DoWithCookieJar` callback, so that callback API remains for custom
cookie sources. The default jar matches Go's nil-PSL behavior; callers needing
site isolation can supply public-suffix rules. One live client test uses a
preloaded jar through automatic redirects; another stops at each redirect,
applies its `Set-Cookie` response to the owned jar, then verifies the
replacement cookie on the next hop. Shared redirect checks also cover
explicit-cookie replacement/deletion, host-scoped callbacks across two hosts,
and URL matching with a custom `Request.Host`.
`DoWithHTTPProxy` supports HTTP target URLs through explicit
`http://` and `https://` proxies with absolute-form request targets and
caller-supplied `Proxy-Authorization`; three shared cases compare plain and
TLS proxy requests with Go `net/http`. The session verifies HTTPS proxy
certificates. HTTPS targets use CONNECT over HTTP or HTTPS proxies; the
session verifies both the proxy certificate and the tunneled target
certificate. The nested TLS integration covers target hostname rejection,
redirects, CONNECT-only headers, uploads, and the overall deadline. It also
verifies an environment-selected `HTTPS_PROXY=https://…` tunnel to a
non-loopback target, so `NO_PROXY` cannot mask proxy selection.
`DoWithProxyFromEnvironment`
selects HTTP/HTTPS proxies from the environment, including `NO_PROXY`; HTTP
proxy URL credentials and SOCKS5 no-auth or RFC 1929 URL-userinfo credentials
are also implemented for explicitly selected and environment-selected proxies.
`DoWithClientTimeout` and its HTTP proxy, SOCKS5, and environment-selected
variants apply one overall budget through connection setup, redirects, and
buffered response reads. Shared direct and HTTP CONNECT timeout cases compare
Go's `Client.Timeout`, while local SOCKS5 integration verifies direct and
environment-selected timeout behavior and socket closure. Goose buffers the
response, so a body timeout returns status zero rather than Go's response plus
partial-body error. Every W2 option wrapper also accepts an optional trailing
`client_timeout_ms`, allowing its redirect, CookieJar, trailer, informational
response, TLS-name, proxy CONNECT, and other option behavior to share the same
overall deadline. Five shared Go/Goose cases verify timeout composition with
redirect policy, a CookieJar that carries a cookie to the next hop, request and
response trailers, and the `Got1xxResponse` callback. Request-context
cancellation, non-replayable streaming
bodies, transport retry/pooling, and full server-lifecycle tests remain outside
this surface; see `W2/README.md` for the exact case breakdown and limits. Four shared
TLS fixtures cover trusted and untrusted certificates, hostname mismatch, and
HTTPS-to-HTTP protocol mismatch; the TLS peer uses TLS 1.3. Separately,
W2 has 65 shared response status-line cases covering every
Go `StatusText`, unknown-code fallbacks, HTTP/1.0, and bodyless responses; eight
fixed response-header cases; eight `Header.WriteSubset` cases for sorting,
exclusions, invalid names, repeated values, and value sanitization; a shared
HEAD response case; 32 exact Set-Cookie comparisons; 12 `Cookie.Valid` cases;
four outbound Basic-auth cases; eight rows adapted from Go's four outbound
`AddCookie` cases; and 15 `Request.Write` head cases covering derived
opaque/CONNECT targets, IPv6 host zone removal, header ordering, and absent
value lists. The buffered W2/http writer also checks body framing and five
exact-wire close/chunked request cases against Go's `Request.Write` and
`Request.WriteProxy`; streaming readers, body-close behavior, and transport
lifecycle remain outside this helper. The W2 HTTP module supplies
Go-compatible status phrases and cookie serialization where
`goose-http`'s status table and stricter cookie-octet writer differ. See
`W2/README.md` for the case breakdown and parser differences.

### Explicit dynamic values with `X::Any`

`X::Any` is an owned representation of exactly one MessagePack value. It
provides constructors for null, booleans, signed and unsigned integers, floats,
strings, binary data, and extensions; array and map builders support nesting.
`AnyFromMsgp` validates and copies one complete value, while `AnyFromJson`
parses JSON into the same representation, preserving integer tokens in the
signed/unsigned 64-bit ranges and rejecting integer overflow. Unlike Go's
default interface decoding to `float64`, this preserves integers above 2^53
exactly. JSON object duplicates keep the last value, and invalid UTF-8 is
replaced with U+FFFD like Go's JSON decoder. `AnyMessagePack` and `AnyToJson`
serialize it, and `AnyArray*`/`AnyMap*` helpers provide checked lookup,
iteration, and string-keyed map updates. `X::ToI`, `ToU`, `ToF`, `ToS`, and
`ToBool` have `X::Any` overloads. `ToBool` accepts strings using the same
truthiness rules as Go; binary values return false like Go's unsupported
`[]byte` input, including when the binary value is wrapped in MessagePack.
Scalar text-to-number fallbacks use Go-compatible `strconv.ParseFloat`
syntax, including hexadecimal floats, digit separators, and case-insensitive
`Inf`/`Infinity`/`NaN`; invalid and range-overflow inputs use Go's zero
fallback.
`X::FromMsgp` also accepts direct scalar destinations, resizable byte buffers,
`X::AnyArray`, `A::MSX`, and native dictionaries with string, boolean, Float32,
Float64, or signed/unsigned integer keys and scalar or string values. Integer
narrowing follows Go's truncating MessagePack casts, and each overload consumes
the first value while ignoring trailing bytes. Resizable byte buffers accept
both MessagePack strings and binary values. Nil zeros scalar destinations and
clears byte-buffer/array destinations; Goose's slice-like values do not
distinguish nil from empty, while `A::MSX` and `X::Any` retain explicit null
state. A nil root clears a
native Goose dictionary, which also cannot distinguish nil from empty. Native
dictionary decoding merges complete entries into an existing map, keeps the
last duplicate, and retains earlier entries if a later pair is malformed, like
Go. String keys and values are views into the source buffer, so that buffer
must remain alive and unchanged while the dictionary uses them. Scalar
destinations reset to zero on decode failure; incompatible root types leave
byte-buffer and array destinations unchanged, matching Go. For `A::MSX`,
direct `FromMsgp` converts string, binary, and nil map keys to Go strings and
keeps the last duplicate; lower-level `MSXFromMsgp` remains strict and rejects
duplicate or non-string keys.
`AnyObjectArrayFromJson` and `AnyObjectArrayFromMsgp` validate arrays of
objects or null elements and return owned values; null roots remain `AnyNull`.
The object-array JSON decoder represents numbers as `Float64` like Go's
`encoding/json` decoder, while generic `AnyFromJson` retains integer tokens.
`AnyObjectArrayFromMsgp` accepts string, binary, and nil object keys; lookups
through `AnyMapGetString` return the last matching key after Go-compatible key
conversion. It reads the first encoded value, owns its bytes, and uses the tree
validator's 64-level/one-million-node bounds. `S::JsonAsObjArrTree` and
`S::MsgpAsObjArrTree` remain borrowed-tree alternatives.
`AnyDynamicArrayFromJson` and `AnyDynamicArrayFromMsgp` return an owned `X::Any`
array or `AnyNull` for a null root, matching Go's dynamic `[]any` readers. JSON
numbers become `Float64`; MessagePack nil roots are accepted and only the first
value is read. MessagePack parsing uses the same 64-level/one-million-node
bounds. The packed `AnyArrayFromJson/Msgp` functions remain unchanged: they
preserve JSON integer tags and require one complete MessagePack array.
`AnyStringMapFromJson` maps JSON numbers to `Float64` and represents a null
root as `AnyNull`, matching Go's `S.JsonAsMap`. `AnyStringMapFromMsgp` accepts
nil roots, reads only the first encoded value, and retains Go-compatible
string, binary, and nil key conversion of `S.MsgpAsMap`. The generic
`AnyMapFromJson` preserves its exact-number and heterogeneous-key behavior;
`AnyMapFromMsgp` preserves heterogeneous keys and reads only the first encoded
value, like `AnyFromMsgp` and Go `FromMsgp`. Generic `AnyFromJson` keeps its
exact-number behavior, while `AnyFromMsgp` and `AnyMapFromMsgp` ignore trailing
MessagePack bytes. `M::FromJson` uses the same float-number decoding
when merging an object into an explicit dynamic string-keyed map: imported
numbers, including nested values, become `Float64`, while fields missing from
the patch remain unchanged. Direct `X::AnyFromJson` continues to preserve
integer tags.

The Go-style `X::JsonAsMap`/`JsonToMap`, `JsonAsArr`/`JsonToArr`,
`JsonAsObjArr`/`JsonToObjArr`, and matching `Msgp*` aliases wrap the owned
decoders. `As` forms return `(X::Any, bool)`; `To` forms return an empty map or
array for invalid input, while valid JSON `null` and MessagePack `nil` remain
`AnyNull`. These names live in `X` because the dynamic return type is `X::Any`
and `X` already imports `S`.
Primitive `X::ToBool`, `ToByte`, `ToF`, `ToI`, `ToS`, and `ToU` overloads also
accept `i8/i16/i32`, `u8/u16/u32`, and `f32`. `X::ToS(f32)` widens exactly to
`f64` before formatting, matching Go's `float32` conversion path. `X::ToBool`
uses Go-compatible Unicode trimming and lowercasing for string inputs. It
returns true for a valid MessagePack timestamp, matching Go's nonempty
`time.Time.String()` truthiness; malformed timestamp extensions return false.
`X::ToU` trims surrounding Unicode whitespace and preserves exact unsigned
integer text. It accepts decimal/exponent text using Go's conversion path and
rejects a bare negative integer string instead of wrapping it to a large
unsigned value.

`X::AnyToJsonPretty` emits two-space-indented JSON for the supported explicit
dynamic values and sorts object keys by their JSON text, matching Go's default
`json.MarshalIndent` escaping, including HTML-sensitive characters. It does not
reflect over Go structs; invalid UTF-8 bytes are replaced like Go's encoder,
while non-finite floats, unsupported map keys, and MessagePack extensions return
`valid = false`.

`X::AnyToJson` uses the same supported values and Go-compatible key ordering,
escaping, binary-to-base64 conversion, and invalid UTF-8 replacement, but emits
compact JSON.
Scalar `X::ToJson` overloads accept signed and unsigned integers through 64
bits, Float32/Float64, booleans, and strings. Unsigned 64-bit values retain
their full range, and Float32 uses Go's shortest Float32 JSON representation.
Typed-slice overloads accept signed/unsigned integer widths, Float32/Float64,
booleans, and string slices, plus `A::StringList`; empty slices encode as `[]`.
Float64 non-finite elements return an empty result, while Float32 follows Go's
current typed-slice fallback formatting. Goose cannot distinguish a nil slice
from an empty slice, so use `X::AnyNull` when JSON `null` is required.
`X::ToJson` also accepts native dictionaries with string, signed-integer, or
unsigned-integer keys. Values can be supported scalars and strings, or nested
slices/fixed arrays of those values. Byte slices use explicit `X::AnyBinary` to
retain Go's base64 JSON behavior, nil slices use `X::AnyNull`, and fixed byte
arrays use an explicit `X::Any` array because native byte arrays are ambiguous
with string slices. Integer keys are quoted as JSON and sorted by rendered text
to match Go's map encoding; a non-finite float leaves an empty result after
Go's marshal error path.
`X::ToJsonPretty` has matching scalar overloads; scalar output has no added
indentation, as with Go's `json.MarshalIndent`. It also accepts the same native
typed slices, `A::StringList`, and native typed dictionaries as `X::ToJson` and
formats them with two-space indentation and Go-compatible key ordering. Goose
cannot distinguish nil slices from empty slices; use `X::AnyNull` for JSON
`null`. Float32 slices preserve Go's current NaN and infinity text output,
while Float64 non-finite slices return an empty result. Raw `u8[:]` remains a
JSON string; use `X::AnyBinary` for base64 JSON byte data.

Go-named converter entry points `X::ToJsonPretty`, `X::ToJson5`, and `X::ToYaml`
delegate to their `AnyTo...` forms for explicit `X::Any` values and provide
direct scalar overloads for strings, booleans, integer widths, and Float32/64.
`X::ToJson5` also accepts `X::AnyArray`, `A::MSX`, and native dictionaries with
string, signed-integer, or unsigned-integer keys and scalar, string, or nested
slice/fixed-array values; its checked dictionary overloads sort keys as text
and retain Go's typed-map branches for `i64`/bool keys and string/`i64` values.
It accepts typed primitive slices (signed and unsigned integers, Float32/64,
bool, and strings) and `A::StringList` with Go-compatible JSON array formatting.
Non-finite Float64 arrays return `valid = false`; Float32 arrays preserve Go's
existing typed-slice formatting, including its NaN text behavior. Goose slices
do not distinguish nil from empty, so an empty slice encodes as `[]` rather than
Go's `null` for a nil slice.
`X::ToYaml` also accepts
native dictionaries with string, boolean, Float32/64, signed-integer, or
unsigned-integer keys. Their values can be supported scalars and strings or
nested slices/fixed arrays of those values, including non-finite floats and
empty arrays; nil Go slices also encode as `[]`. Float32/64 array elements use
Go's typed-map number formatting. Native typed slices, including nested slices
and fixed-array views, also serialize directly; `A::StringList` has a checked
packed-string overload. These checked packed overloads return a validity flag
for unsupported contents. It matches Go's YAML key quoting and text ordering.
For packed `A::X` and `A::MSX`, nil roots render as `[]`, matching Go's YAML
marshaler; nil map entries in `A::MSX` render as `{}`. JSON and MessagePack
continue to preserve those null states.
`X::ToMsgp` also accepts native dictionaries with string, boolean, Float32/64,
or signed/unsigned integer keys and scalar values, preserving static-width
MessagePack markers. Map entry order is not a stable byte-level contract
because Go maps are unordered.
The direct Float32 YAML overload and explicit `X::AnyFloat32` value preserve
Float32 formatting. The `u8[:]` YAML overload is a string, while `X::AnyBinary`
preserves Go's byte-slice sequence behavior. A fixed `u8[N]` value is ambiguous
with a string slice in the native overload; build an `X::Any` array for numeric
byte arrays. Goose's `X::ToAX` adapter copies an encoded array into `X::AnyArray`,
treating null as an empty result. `X::ToMSX` copies a string-keyed dynamic map
into canonical map form. `X::ToMSS` projects only string-to-string maps into
Goose's statically typed `dictionary<const u8[:], const u8[:]>`; callers provide
and retain a backing byte array for the returned string slices. These adapters
report unsupported input through a boolean result instead of Go's runtime type
checks.

`X::AnyToJson5` ports the corresponding `X.ToJson5` behavior for explicitly
represented values: nil becomes `''`, scalars and binary values use Go's
`X.ToJson5` formatting, arrays and string-keyed maps use compact JSON, signed
integer-keyed maps keep bare integer keys, and unsigned-keyed maps use JSON's
quoted keys. Direct scalar `X::ToJson5` overloads cover strings, signed and
unsigned integer widths through 64 bits, Float32/64, and bool; Float32 widens to
Float64 before formatting, matching Go's `float32` branch. Typed dictionary
overloads preserve Go's sorted JSON fallback, the `M.IB` bare signed-key form,
and `M.SI`'s single-quoted key spelling. Non-finite dictionary floats return
`valid = false`. `AnyMapAppend` and `AnyMapAppendInt` preserve positive
signed-key intent with MessagePack's signed integer markers. For externally
supplied MessagePack, the marker is the only available signedness information;
the original static Go map type and arbitrary struct fields cannot be recovered.
Mixed or unsupported map keys and MessagePack extensions return `valid = false`.
For `X::ToS`, compound arrays and maps use this JSON5 representation when it is
supported, matching Go's `X.ToS` fallback through `X.ToJson5`; mixed or
unsupported maps fall back to compact JSON when possible. Timestamp extensions
use Go's UTC `time.Time.String()` layout; Goose retains the instant but not a
Go location name or monotonic clock reading.

For a persistent indexed heterogeneous array, use the root `X::AnyArray` with
`AnyArrayPush`, `AnyArrayLen`, and `AnyArrayAt`. Its fixed-size tagged-union
entries keep scalar values inline; strings, binary values, and MessagePack
fallback values share one byte buffer and store checked start/end offsets.
`AnyArrayToMsgp` and `AnyArrayFromMsgp` bridge this representation to the
existing encoded-array APIs. This is separate from `AnyArrayBegin`,
`AnyArrayAppend`, and `AnyArrayFinish`, which build one encoded array `Any`.
`X::AnyArray` is an alias of `A::X`; the lower-level `A::XPush*`, `XLen`,
`XItemAt`, `XPayloadAt`, and `ToMsgp` helpers operate on the same storage.
`AnyArraySet`, `AnyArrayInsert`, `AnyArrayRemove`, and `AnyArrayPop` provide
indexed edits. Scalar-to-scalar `AnyArraySet` uses a direct slot update when the
array has no payload bytes, matching Go slice assignment without rebuilding the
array. The direct path updates only its target slot; whole-array serializers
still validate every entry. Payload-backed replacements and structural edits
rebuild and compact the shared payload buffer so all remaining string, binary,
and MessagePack offsets stay valid; their cost is O(n + p), where `p` is the
number of stored payload bytes. Rebuilds copy each validated packed payload
span directly, avoiding an owned intermediate `Any`; MessagePack spans are
checked to contain exactly one complete value before they are copied.
`A::XToMsgpChecked` checks packed payload offsets, while
`X::AnyArrayToMsgpChecked` also validates each tagged value and its MessagePack
payload. `A::XPushMessagePack` accepts only one complete valid MessagePack
value, using the shared `A::MsgpValueEnd` scanner. The checked serializers
distinguish failure from valid empty-array encoding; the existing
`A::ToMsgp` and `X::AnyArrayToMsgp` remain convenience wrappers.
The MessagePack value-boundary scanner and dynamic JSON renderer use explicit
frames and accept the Go JSON nesting limit of 10000 levels. Deeper values are
rejected before they are appended. Tests cover deeply nested arrays and maps,
and verify that over-limit inputs leave the destination unchanged.
`X::AnyArrayToJson` and `X::AnyArrayToJsonPretty` return success flags; the
Go-named `X::ToJson(AnyArray&)` and `X::ToJsonPretty(AnyArray&)` overloads are
their convenience entry points for dynamic arrays. The packed map-array type
`A::MSX` has the corresponding checked `MSXToJson`/`MSXToJsonPretty` helpers and
`ToJson`/`ToJsonPretty` overloads. JSON parsing uses `X::AnyArrayFromJson` and
`X::MSXFromJson`. MessagePack and JSON imports build a temporary array and
replace the destination only after the complete input has been accepted.
`X::MSXSetNull` and `X::MSXIsNull` preserve Go's nil-versus-empty `A.MSX` state:
nil serializes as JSON `null` and MessagePack `nil` (`0xC0`), while a default
empty Goose `A::MSX` serializes as `[]` and MessagePack's empty-array marker
(`0x90`). Parsing either null representation restores the null state. Pushing a
map into a null value materializes a non-null array; clearing explicitly resets
it to an empty, non-null array.

`A::MSX` is the distinct packed counterpart of Go's `[]map[string]any`. Use
the `X::MSX*` helpers to append, read, edit, clear, and convert it. They accept
maps with unique string keys and explicit `X::AnyNull` values for nil map
elements; checked serialization and parsing reject other entry types or maps
with duplicate or non-string keys. It uses the same compact tagged-entry and
shared-payload layout as `A::X`, but generic AnyArray functions cannot accept
it. Direct mutation of its public storage fields can still bypass validation.

The `any.msx_edit_encode_128x8` workload in `make benchmark-goose-any` builds
128 maps with eight string-keyed fields, then times 20 indexed replacements
and checked whole-array MessagePack serializations per sample. Fixture setup is
outside the timed region; all samples produced checksum `124800`. On Goose
v2026.5 and an AMD Ryzen 9 5950X, the median across 15 samples was:

| Runtime | Before (`d4cdd5f`) | After packed-span reuse | Speedup |
| --- | ---: | ---: | ---: |
| Goose JIT | 101.268 ms | 13.726 ms | 7.38x |
| Goose compiled | 14.398 ms | 1.934 ms | 7.45x |

The edit and serialization paths now validate each stored map once per
operation and copy its encoded span directly instead of decoding and
re-encoding each map. The benchmark is a local reference measurement, not a
cross-machine performance guarantee.

This explicit value lets Goose code work with heterogeneous data without Go
reflection. JSON conversion accepts JSON-compatible values, stringifies
integer map keys, and encodes binary values with Go's base64 convention; it
rejects extensions, non-finite floats, invalid UTF-8, and unsupported map-key
types. It does not automatically serialize arbitrary Go structs or replace
the existing typed overloads in `A`, `M`, database query parameters, or other
packages. Those APIs can add explicit `X::Any` adapters where needed.

### W2 Fiber route constraints

W2's compiled direct route matching and generated Goose HTTP servers support Fiber's
`int`, `bool`, `float`, `min`, `max`, `range`, `minLen`, `maxLen`, `len`,
`betweenLen`, `guid`, Unicode-aware `alpha`, and `regex` constraints. Lowercase length aliases are supported,
`bool` follows Go's `strconv.ParseBool` forms, and GUID parsing accepts the same canonical, raw-hex, 38-byte wrapper, and
`urn:uuid:` forms as `google/uuid.Parse`. The `float` constraint follows Go's
`strconv.ParseFloat(value, 32)` syntax and range behavior, including hexadecimal
float literals, valid digit underscores, overflow rejection, and underflow to
zero.
Alpha validates captured bytes as-is against the same Unicode 15.0 Letter
category table used by Go's Unicode data; percent-escaped letters therefore
do not satisfy the constraint with Fiber's default `UnescapePath: false`.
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
resolving a location, since this constraint only returns a match result.
Regex uses Goose's regex standard library with unanchored `MatchString` behavior.
With Fiber's default `CaseSensitive: false`, Fiber lowercases registered route
patterns, including regex source, before matching against original capture
bytes; Goose preserves that behavior. Inline flags before edge anchors such as
`(?i)^word$` are supported, and a global flag prefix applies to each top-level
alternative.
Top-level alternatives are compiled branch by branch, preserving edge anchors
such as `^left|right$`;
simple whole-pattern `^`, `$`, `\A`, and `\z` anchors are also supported. ASCII
word boundaries (`\b`) are supported at branch edges and between top-level
regex pieces; they use Go's ASCII letters, digits, and underscore definition.
Fiber's default case-insensitive route registration lowercases regex source,
so a registered `\B` is also interpreted as `\b`. Boundaries inside simple,
unquantified capture groups are supported by removing those groups before
splitting the match around the boundary. Unquantified capture groups with
alternatives touching a word boundary are expanded into equivalent top-level
branches, so every candidate is checked. Expansion is limited to 64 generated
branches. Boundaries inside special or quantified groups remain unsupported
because Goose's regex API does not expose all match ranges needed to preserve
Go's backtracking behavior. Boundaries in character classes are also
unsupported. Lazy quantifiers are normalized to greedy equivalents while
matching, which preserves the accepted language because route constraints
inspect only whether a match exists. Fiber lowercases regex source before Go
compiles it, so its `(?U)` flag becomes the
invalid `(?u)` syntax and cannot be registered through Fiber. Other
anchor placements and syntax not supported by Goose's regex library also mark
compiled regex routes invalid. `CompileFiberRoute` builds the regexes once; use
`RouteMatchesCompiled` or `RouteParamCompiled` for direct matching. Stateless
`RouteMatches` and `RouteParam` reject regex constraints instead of compiling on
every request. Generated servers also precompile regexes. Common embedded
parameters such as `:from-:to` and `:filename.:extension` are supported in
direct and generated-server matching, including parameter-name lookup.
Constraints are checked against each embedded parameter, including multiple
constraints in one segment. Optional markers on embedded parameters allow an
empty capture while retaining the adjacent literal delimiter, as Fiber does;
an empty optional capture skips its constraints. A greedy wildcard may precede
fixed literals, parameters, and supported constraints. A single wildcard
between fixed literals in one segment also works, such as `/foo*bar` and
`/foo+bar`; `*` may capture an empty string while `+` requires at least one
character. Fiber's inline `+.json` and `*.json` forms also work with a fixed
literal suffix. Multiple `*`/`+` wildcards work with fixed literals using
Fiber's greedy, right-to-left delimiter matching and numbered names (`*1`,
`*2`, `+1`, and so on), up to Fiber's 30-capture limit. `RouteParam` and
generated `w2_route_param` can retrieve any capture; the raw goose-http router
adapter still exposes only its first eight. Dynamic `:param` tokens with
supported constraints may appear before, between, or after multiple wildcard
captures.
Single wildcard captures keep W2's `*` and `+` names, while the named `*name`
extension keeps its W2 capture name. Other Go time layout tokens remain
unsupported.
Unsupported recognized constraints reject the route instead of silently
matching every value. See
`W2/README.md` for the route adapter's other matching and ownership limits.

### SQL callsite trace helpers

`S::ZT` accepts a single string or an `A::StringList`, joins list entries with
`|`, replaces actual and escaped newlines with spaces, and formats the
compile-time source file and line as a SQL comment. Both helpers accept an
optional caller-supplied function name; `S::ZT2` adds a trailing newline.
Goose does not expose Go's runtime function name or stack walk, and these typed
overloads do not accept Go's variadic `...string` directly.

### ClickHouse HTTP schema operations

`Ch::ClickHouseCreateTable` sends only the CREATE statement built from the
provided table properties, matching Go `Adapter.CreateTable`. It returns the
HTTP or ClickHouse SQL error and does not inspect or alter existing columns.
`ClickHouseUpsertTable` retains the broader create-and-migrate behavior.
The isolated HTTP peer test checks the execute-only request separately from
schema migration.

### ClickHouse native inserts

`ClickHouseNativeInsert` supports typed scalar columns and integer arrays from
8 through 64 bits, `Array(String)`, `Array(Bool)`, `Array(Float32)`, and
`Array(Float64)`. Array rows may be ragged or empty. Numeric and boolean arrays
use cumulative 64-bit offsets; string arrays encode each value with ClickHouse's
length prefix.
Exact native packet tests cover these encodings, including `UInt64` maximum
values.

### Z template benchmark

On 2026-12-14, `make benchmark-z-template` compared the same 32-marker fixture
and expected output across Go, Goose JIT, and compiled Goose on an AMD Ryzen 9
5950X. Setup and output checks are outside the timed loops; Goose medians use
three processes with five samples of 100,000 renders each, and Go uses five
300 ms benchmark runs. Auto-refresh stats the file on each render and reads or
reparses only when its nonzero modification time changes. The file stayed
unchanged during these measurements. Refresh-off skips the stat check. Goose
keeps the filename, source, and cached span offsets in one growable buffer,
while Go stores parts and keys in slices.

| Scenario | Go median | Goose JIT median | Goose compiled median |
| --- | ---: | ---: | ---: |
| In memory | 8.828 µs/render | 4.479 µs/render | 0.738 µs/render |
| File, refresh off | 8.553 µs/render | 4.688 µs/render | 0.691 µs/render |
| File, auto-refresh on, unchanged mtime | 13.491 µs/render | 6.290 µs/render | 2.047 µs/render |

The host load average was 31 with Ollama and ffmpeg active, so these are
loaded-machine reference measurements, not an idle-system baseline. The Goose
benchmark uses a homogeneous string dictionary while Go uses `M.SX`, so their
container representations differ. The earlier table had no compiled Goose
column because its runner only invoked `goose run`; the target now measures
both JIT and compiled modes. See `Z/README.md` for details.

Both Goose and Go `DummySession` reads enforce TTL deadlines without deleting an expired record. `Expiry` returns zero for missing or persistent keys and the remaining seconds for a TTL key, including a negative value after it expires; expired data remains stored until overwritten or explicitly deleted. Both expose `SetAny`, `FadeAny`, and `GetAny` for values explicitly marked dynamic. Go stores and returns the original Go value; Goose validates and owns an `X::Any` MessagePack value. Go's in-memory Any setters always succeed, while Goose can reject an invalid tagged value. Both also expose `SetJsonChecked`, `SetJson`, `FadeJson`, and `GetJson`; valid JSON text remains unmodified, and failed checked writes leave the old value intact. Go's `GetJson` marshals explicitly stored Any values, matching Goose's `X::Any` conversion. Go also retains arbitrary-value `SetVal`; Goose uses typed `Value` records and explicit `X::Any` or JSON for dynamic values. Goose overloads `SetVal` and `FadeVal` for strings, `i64`, `f64`, booleans, and explicit `X::Any`, while preserving the tagged `Value` overload. Goose mirrors Go's `SetMSX`, `FadeMSX`, and `GetMSX` through string-keyed `X::Any` object maps or null maps, with an explicit success result when validation fails. Both numeric getters follow Go `X.ToI`/`X.ToF` parsing for stored text: valid decimal text converts, integer reads truncate parsed decimals, and malformed or surrounding-whitespace text returns zero. Go `ClearAll` deletes keys from a concurrent-map key snapshot, so a write racing after that snapshot may remain; Goose sessions are caller-owned and single-threaded. Goose provides caller-owned `Dummy::NewDummy(session&)` to initialize or reset that storage; its zero-argument Go factory still cannot be matched because Goose cannot return root structs, so callers construct `Dummy::Session { .. }` in their own scope.

Go and Goose `D.RamCache` both apply the configured TTL by default and allow per-entry TTLs through `SetValueTTL` and `SetAnyTTL`. Goose `Set`, `SetValue`, and `SetValueTTL` accept strings, `i64`, `f64`, and bool directly while retaining the `Dummy::Value` overloads; callers use `SetAny` and `SetAnyTTL` for explicit dynamic `X::Any` values. The Go cache now also exposes Goose-matched `SetValue`, typed `SetStr`/`SetInt`/`SetFloat`/`SetBool`, `SetJson`/`SetJsonChecked`, `GetValue`, `GetAny`, typed getters, and `GetJson`, while preserving its generic `Set`/`Get` API. Both reject keys longer than 65,535 bytes before changing cache state; BigCache stores key lengths in a 16-bit header, and accepting a longer key would leave a truncated eviction marker. Go marks values passed to `SetAny` as dynamic and stores checked JSON as `json.RawMessage`; `GetJson` returns checked JSON text or JSON-encodes an explicit dynamic value, returning an empty string for values the JSON encoder cannot represent. Both check and remove expired values on reads. An unrelated insertion without capacity pressure does not sweep unaccessed expired entries in either implementation; capacity eviction may still remove an old entry. Go stores literal keys and arbitrary Go values; Goose uses caller-owned key/value arrays and explicit `X::Any` MessagePack values through `SetAny`/`SetAnyTTL`.

Both Go `cache.SetDebug(enabled)` and Goose `RamCache::SetDebug(cache, enabled)` scope debug logging to one cache. They log successful writes, reads, misses, observed expiry, and deletion events with keys but not cached values. The setting survives Go `ClearAll` and Goose `ClearAll`/`Init` until disabled.

Go configures BigCache with 1,024 FNV-1a shards, no background cleanup, a hard byte cap, and 1 MiB total initial queue allocation; BigCache defaults would preallocate about 286 MiB. Goose `Init` mirrors the shard count, FNV-1a placement, 1 KiB initial per-shard queue, capacity growth, and physical FIFO positions. Both include the four-byte record-length header in each marker cost, reserve a 36-byte gap when wrapping, retain costs for overwritten and deleted markers until FIFO eviction, and compare marker generations so stale overwrites cannot delete newer values. If a marker cannot fit in one shard's queue, both may evict that shard's old records before rejecting the write. Paired tests cover 1 MiB and 2 MiB wrap/growth traces and a marker whose encoded cost equals the shard capacity. `InitBytes` retains Goose's global byte-cap option. Stored value bytes are outside both caps, as in the Go concurrent map. Both expose `DeletePrefix` over literal keys. Goose has no automatic Go reflection or arbitrary Go-value representation.

Go's `RamCache.DeleteWhere` and Goose's `RamCache::DeleteWhere` remove keys
selected by a predicate during infrequent grouped invalidation. Predicates must
not mutate the same cache. Go treats a nil predicate as a no-op; Goose supplies
the predicate as a required generic callback.

The Goose source is `D/RamCache.goose`, alongside Go's `D/ramcache.go`; it
keeps the `RamCache` namespace so existing `RamCache::...` calls remain stable.

Go's `NewRamCache` returns a `*RamCache`; Goose callers initialize a
caller-owned `RamCache::Cache` with `RamCache::Init` or `InitBytes`. Goose root
structs cannot be returned as values, so its cache uses caller-owned storage.

PostgreSQL `Pg::InsertReturningId` executes `GenInsert` with homogeneous typed
dictionary values and returns the inserted ID; callers control the transaction.
`Pg::DoTransaction` runs a compile-time callback, commits when it returns an
empty `pg::Error[]`, and rolls back when it returns errors. It returns begin,
callback, or commit errors explicitly; unlike Go's helper, it does not recover
panics or use a string return value to request rollback.
`Pg::QBaseById` and `Pg::QBaseByUnique` expose separate found/valid flags and
adapter errors for 13-column Base reads. Go now has matching
`RDBMS`/`Tx.QBaseChecked` and `QBaseUniqChecked` methods with bound lookup
values and the same invalid-JSON handling; legacy Go Base readers preserve
their signatures and panic on database or scan errors. Goose also exposes
`Pg::QBaseChecked` and `Pg::QBaseUniqChecked` as Go-name aliases over the
caller-owned Base output.
`Pg::DoDelete2` and `Pg::DoRestore2` load a `Pg::Base` and invoke a trailing
policy callback; an empty returned string allows the soft delete or restore,
while a nonempty message is appended to the caller-owned Ajax map and prevents
the write. Database failures remain explicit in `pg::Error[]`.

`Pg::CQInt`, `CQFloat`, `CQBool`, and `CQStr` cache first-row scalar results
in a caller-owned `RamCache::Cache`, retaining both the row-found flag and
database errors. The caller selects the cache TTL in `RamCache::Init` (three
seconds matches Go's default). Go's `RDBMS.CQ*` and `CTQ*` helpers now use the
same length-delimited bucket/key namespace and type-specific suffixes for
collection and custom-TTL entries. SQL text is deliberately not part of the
key, so a `ram_key` must continue to mean the same query within its bucket.
Go adds `CQIntChecked`, `CQFloatChecked`, `CQBoolChecked`, and `CQStrChecked`,
plus custom-TTL `CTQ*Checked` variants with matching `(value, found, error)`
results. Goose exposes matching `Pg::CQ*Checked` and `Pg::CTQ*Checked` names
over its existing cache functions, returning `(value, found, pg::Error[])`.
The checked scalar helpers cache successful no-row results with
`found=false` and avoid caching query errors; nonpositive custom TTL bypasses
reads and writes. Go's `DeleteCachedQuery(bucket, ram_key)` removes one
bucket/key, while its legacy `RamDel_ByQuery` deletes matching keys across
buckets. Goose provides `Pg::DeleteCachedQueriesByKey(cache, ram_key)` for the
same cross-bucket behavior, including deletion of a literal unscoped key; it
returns the number of removed entries. Goose keeps a caller-owned cache; Go
keeps the existing process-wide store with its fixed three-second default.

`Pg::CQIntArr` and `Pg::CQStrArr` cache `QIntArr` and `QStrArr` results as
validated JSON under type-specific keys. Cache hits rebuild owned Goose arrays
and retain the original validity result.

`Pg::CQStrStrMap` caches string-to-string maps as validated JSON and rebuilds
their key/value views into the caller's `text_storage`, matching the ownership
contract of `QStrStrMap`. Goose exposes JSON-tree equivalents for Go's dynamic
`CQMapArray`, `CQFirstMap`, `CQStrMapMap`, and `CTQMapArray`, `CTQFirstMap`, and
`CTQStrMapMap` results as `CQ*Tree` and `CTQ*Tree`. These preserve nested JSON
values in `S::JsonTree`; callers can use `X::Any` for an owned dynamic value,
but these query helpers do not return Go's `M.SX` and `A.MSX` types directly.
Custom-TTL tree variants honor their supplied TTL, including bypassing cache
reads and writes when it is zero or negative.

`Pg::FieldModel` and `Pg::TableModel` port PostgreSQL SQL-column expressions,
SELECT/no-join generation, query composition, form/grid metadata, and field
lookup. Their packed field list is a separate caller-owned `X::AnyArray`
because Goose root arrays cannot be nested in another record. Use
`TableModelAppendField`, `TableModelFieldAt`, and `TableModelFieldSet`; the
model owns its SELECT cache, which those helpers invalidate. Form/grid outputs
are written to caller-owned `X::AnyArray` values. `Pg::QueryParams` also ports
Go's portable search path through `QueryParamsPrepareSearch`,
`QueryParamsCountSQL`, `QueryParamsDataSQL`, and `QueryParamsSearch`: filters
are a string-keyed `X::Any` map, ordering is a caller-owned `X::AnyArray` of
strings, and page rows are returned in a caller-owned `S::JsonTree`.
`QueryParamsSearch` executes count and data queries, applies count-based offset
correction, and returns explicit adapter errors. `QueryParamsFromPostFields`
adapts the owned map from `W2Http::RequestPostFields`; `QueryParamsToAnyMap`,
`QueryParamsToMSX`, and `QueryParamsToAjax` write the response into a
caller-owned `X::Any` map. The latter two are Go-named aliases for
`QueryParams.ToMSX` and `QueryParams.ToAjax`. Goose takes rows and model fields
separately because root arrays cannot be nested in `QueryParams`.

`Pg::Row` in `D/Pg/PostgreSQL_row.goose` ports the portable record state and
lifecycle over caller-owned `X::Any` maps for JSON data, non-data columns,
request fields, and Ajax output. Initialize it explicitly with `RowInit` or
`RowInitEmpty`; use `RowSet*`/`RowGet*` for field changes and
`RowLoadById`/`RowLoadByUnique`, `RowInsert`, `RowUpdate`, `RowUpsert`,
`RowIndate`, `RowDelete`, `RowRestore`, and `RowPermanentErase` for persistence.
Database methods return operation status and `pg::Error[]` instead of panicking.
SQL nulls in the initialized non-data map stay bound as SQL `NULL` for row
writes; `RowSetNonDataVal` continues to ignore null values like Go's setter.
`RowSetIntlPhone` matches Go's `+xx xxxxxx` validation, trims outer whitespace,
and leaves the stored value unchanged while adding an Ajax error for invalid
nonempty input. Email fields are categorized by `RowSetUserEmails` using
caller-supplied office suffix and table name; field and value comparisons use
bound parameters. Table names and non-data column names are trusted SQL
identifiers. `Pg::JsonRow` is an explicit callback adapter for Go's
`RDBMS.JsonRow`: a successful callback returns the row data (including callback
changes) plus `unique_id` and `is_deleted`; a nonempty callback message returns
a W2 Ajax error map. Goose also returns lookup/valid flags and PostgreSQL
adapter errors separately, and invokes the callback for a missing row as Go
does. Request parsing, Ajax structures, and transaction ownership remain
explicit; Go's `W.RequestModel`, `W.Posts`/`W.Ajax` object model, and global
office-mail setting are not implicitly reproduced.

`D/Pg/Session` ports PostgreSQL session reads, writes, expiry, soft deletion, and
atomic increment using the existing Goose PostgreSQL adapter and parameterized
queries. String, integer, float, and boolean values have typed setters and
expiring setters. `GetMSX`/`SetMSX`/`FadeMSX` match Go's map-valued helper names
over Goose's owned `X::Any` representation; the getter succeeds only for an
object, and the setters accept an object or null for a nil Go map.
`GetJson`/`SetJson`/`FadeJson` provide the corresponding JSON-text object
boundary. `GetAny`/`SetAny`/`FadeAny` add a broader owned dynamic-value boundary that
accepts any JSON shape, including arrays and scalars, and preserves signed and
unsigned 64-bit integer values through JSONB. Decimal JSON numbers use `X::Any`'s
float64 representation; MessagePack extension values are rejected, while
binary values follow Go JSON's base64-string encoding. Non-finite float writes
are rejected before sending SQL. The adapter uses Go's default session actor
ID (`1`), and callers supply trusted table identifiers as they do to the
existing PostgreSQL table helpers. `GetInt` and `Expiry` apply Go's JSON-map
number conversion through `float64` and preserve boolean conversion (`true`
to `1`, `false` to `0`); numeric strings use Go's integer-then-float parsing.
`GetStr` returns an empty string for stored JSON null, array, and object values,
matching Go's `M.SX.GetStr`.
Go's `PostgreSession.GetAnyChecked` returns the corresponding native Go JSON
values and preserves signed/unsigned 64-bit integers like Goose `GetAny`; it
reports missing values separately and returns database errors.
Go also exposes additive `GetStrChecked`, `GetIntChecked`, `GetMSXChecked`, and
`ExpiryChecked` methods so callers can observe lookup and database failures
without changing the legacy zero-value getters. `found` means an active row
exists for the scalar and expiry methods, even when the field is absent;
`GetMSXChecked` reports found only for an object value, matching Goose
`GetJson`. These methods return database errors, and checked map decoding also
returns malformed stored JSON errors.
For writes, Go adds `SetValChecked` and `FadeValChecked` with the row ID, found
status, and encoding/database error, plus `DelChecked` with the affected-row
status and database error. The existing void setters and `Del` delegate to
these operations and keep their signatures. The upsert preserves unrelated
session fields (and keeps existing expiry on `SetVal`); `FadeVal` replaces the
expiry. Session values must be JSON-marshalable in Go, while Goose accepts its
explicit `X::Any` JSON-compatible subset.
Go also provides typed `SetFloat`, `SetBool`, `FadeFloat`, and `FadeBool`
wrappers matching the Goose session API, along with checked `SetStrChecked`,
`SetIntChecked`, `SetFloatChecked`, `SetBoolChecked`, `FadeStrChecked`,
`FadeIntChecked`, `FadeFloatChecked`, and `FadeBoolChecked` variants that return
the row ID, found flag, and error. The older void typed setters keep their
signatures and panic on encoding/database errors.
Goose's PostgreSQL session module also exports Go-named checked aliases:
`DelChecked`, `ExpiryChecked`, `GetStrChecked`, `GetIntChecked`,
`GetMSXChecked`, `GetAnyChecked`, `IncChecked`, `IncCheckedWithStatus`,
`SetValChecked`, `FadeValChecked`, and the typed `Set*Checked`/`Fade*Checked`
methods. `SetValChecked` and `FadeValChecked` take an explicit `X::Any` value,
which is Goose's supported JSON-compatible dynamic boundary in place of Go's
arbitrary `any`; the aliases retain Goose's caller-owned adapter/table
arguments and PostgreSQL error-list result. `IncChecked` returns Go's
`(value, error)` shape, while `IncCheckedWithStatus` retains Goose's
`(value, found, errors)` result.
For stored JSON numbers, Goose parses JSONB's numeric text into `float64` and
uses Go-compatible fixed-format output; this also matches Go's precision loss
for integer values above 2^53.
Both PostgreSQL session increment implementations merge through the shared
`jsonb_merge` function, bind the user-supplied session key, and read the value
from `RETURNING`. Go retains `PostgreSession.IncChecked` with its existing
`(value, error)` signature and adds
`IncCheckedWithStatus` as `(value, found, error)` to match Goose's result
contract. The legacy Go `Inc` method logs database errors and returns zero to
preserve its signature; Goose's `PgSession::Inc` returns the value, success
flag, and PostgreSQL error list.

Session initialization also has checked Go entry points:
`InitTriggerChecked`, `InitFunctionsChecked`, `RDBMS.CreateBaseTableChecked`,
and `NewSessionChecked` return the first PostgreSQL error with stage context;
failed statements roll back their current transaction, and commit errors are
returned directly. The original Go methods keep their signatures and panic on
initialization errors. Go and Goose both install the timestamp function,
helper functions, and base/audit tables in three separate transactions. The Go
base-table initializer now uses Goose's named `__unique__pattern` and
`_data_idx` indexes and parameterizes index/trigger catalog lookups; this also
fixes the old misspelled unique-index check and unnamed GIN-index DDL. Goose
returns its adapter error list, while Go exposes the first wrapped `error`.
For sequence resets, Go also exposes `RDBMS.FixSerialSequenceChecked`; it
returns query and `ALTER SEQUENCE` failures after rolling back the active
transaction, and returns begin/commit errors directly. The existing
`FixSerialSequence` signature remains and panics on those errors, matching
Go's legacy transaction style.
Goose exposes `InitTriggerChecked`, `InitFunctionsChecked`,
`CreateBaseTableChecked`, `FixSerialSequenceChecked`, `ViewExistsChecked`, and
`TableExistsChecked` as exact Go-name aliases over its error-list operations.
Go's `ViewExistsChecked` and `TableExistsChecked` bind relation names and
return `(exists, found, error)`; their original bool-only methods remain as
panic-on-database-error wrappers.
Go `RDBMS` and `Tx` both expose `QIntChecked`, `QFloatChecked`, `QBoolChecked`,
and `QStrChecked` with Goose's `(value, found, error)` shape and parameter
support. If a later row read fails, the first row's value and `found` flag are
preserved alongside the returned error, matching Goose's callback readers.
They distinguish no row/NULL from database errors; integer text that is
malformed or out of range returns `found=false`, while malformed non-NULL float
text returns zero with `found=true`, matching Goose's scalar reader behavior.
Checked and unchecked Go string readers use PostgreSQL's text representation,
including `t`/`f` for boolean columns; the unchecked method signatures remain
unchanged.
Go `RDBMS` and `Tx` also expose `QIntArrChecked`, `QStrArrChecked`, and
`QJsonIntArrChecked` with the array readers' `(values, valid, error)` contract.
Invalid or NULL cells preserve their positions as zero/empty values while
marking the result invalid; empty row results are valid. JSON integer-array
reads use the first row, preserve signed 64-bit JSON integers, and distinguish
missing/NULL/malformed/non-array input from a valid empty array. Driver errors
are returned and any values collected before a later row error are retained;
the existing unchecked Go helpers remain unchanged.
Go `RDBMS` and `Tx` also expose checked pair readers `QIntStrChecked`,
`QStrIntChecked`, and `QStrStrChecked`. They match Goose's first-row
`(values, valid, error)` contract: wrong column counts, missing rows, NULLs, and
invalid integer text return zero values with `valid=false`; later row errors
are still returned after preserving the first row's values. Goose exposes the
same `Pg::QIntStrChecked`, `QStrIntChecked`, and `QStrStrChecked` names as
aliases, including `pg::Params` overloads.
Go `RDBMS` and `Tx` also expose checked count/set readers
`QIntCountMapChecked`, `QStrCountMapChecked`, `QIntBoolMapChecked`, and
`QStrBoolMapChecked`. They return partial maps with a validity flag and query
error; count readers use the zero-value key for invalid rows, while set readers
retain the previous key on scan failure, matching the existing Go loops.
Goose exposes these exact `Pg::*Checked` names; its string-keyed variants take
caller-owned key storage to keep returned keys valid.
The checked two-column map readers `QIntIntMapChecked`, `QIntStrMapChecked`,
`QStrIntMapChecked`, and `QStrStrMapChecked` also return `(map, valid, error)`
for both `RDBMS` and `Tx`. They preserve Goose's last-row-wins duplicate-key
behavior and zero-value entries for invalid rows, return partial maps on query
read errors, bind query parameters, and render PostgreSQL booleans as `t`/`f`
in string columns.
Goose exposes the same exact `Pg::*Checked` names with and without
`pg::Params`; readers that return string keys or values take caller-owned
storage that must outlive them.
Checked string arrays, pairs, and count/set maps use the same PostgreSQL text
conversion, so boolean columns are `t` or `f` instead of Go's `true` or `false`.
Unchecked pair readers also leave both return values zero when either scanned
column is NULL or invalid, matching Goose's pair result values.

Goose keeps zero-time formatting separate from epoch formatting: `T::To*`
helpers treat `EMPTY` as Go's zero `time.Time` and return empty text, while
`T::UnixTo*` treats that integer as an ordinary UTC Unix timestamp
(`0001-01-01 00:00:00`).

ClickHouse native `ResultJson` also emits `Date` and `Date32` array elements as
ISO date strings and `DateTime`/`DateTime64` values as ISO date-time strings,
using the declared IANA timezone or the server Hello timezone when unqualified.
Nested array, map, and tuple readers reuse one loaded location per field while
decoding values, and nullable elements remain JSON `null`.

It preserves native nested ClickHouse arrays through 128 dimensions for
supported scalar or tuple leaves, including nullable leaf values. The decoder bounds
nested arrays at 128 levels and total result cells to prevent unbounded allocation;
arrays deeper than 128 dimensions remain unsupported.

Native ClickHouse `UUID` scalar results are returned through the string
accessor in canonical lowercase form. Array elements and map keys and values
also use that form, preserving nullable UUID values as JSON `null`.

`S::Trim` uses Go's Unicode whitespace set, and `S::TrimChars` matches its
cutset by decoded UTF-8 code points rather than individual bytes.

### Go APIs without a direct Goose counterpart

- `M.StructMapper`, `FromStruct`, `ToStruct`, and the `Fastest*` struct-copy helpers
  rely on Go reflection and arbitrary `any` values. For selected data models,
  `M.GenerateGooseStructMapperSource` parses a Go struct at generation time and
  emits a Goose record plus conversion functions; the generated runtime code
  uses no reflection. It supports exported scalar fields including imported
  `time.Time` (mapped to `X::Timestamp` and MessagePack timestamp extension -1),
  pointers to supported fields, nested local structs including exported
  anonymous local struct fields, and selectable struct-tag
  namespaces (default `json`; use `msgpack` for Tarantool records). It also
  supports fixed-size boolean, numeric, and timestamp scalar arrays with literal
  lengths, fixed-size string arrays stored as `A::StringList` with exact-length
  validation, and fixed-size arrays containing nested structs, arrays, or
  supported slice/map values stored as `X::Any` arrays with exact-length and
  recursive element validation;
  slices of supported scalar values and slices
  of nested local structs represented as validated `X::Any` arrays
  (Goose does not permit growable records as native array elements); `[]byte`
  and `[]uint8`, maps with string, signed integer, or unsigned integer keys and
  supported scalar values or nested maps, slices, and local structs (validated
  recursively),
  `time.Duration` mapped to signed `i64` nanoseconds,
  and `time.Time` mapped to timestamps for scalar, pointer, slice, and fixed-array
  fields. Imported `encoding/json.Number` fields keep their exact spelling as
  JSON-number tokens through `X::AnyJsonNumber`/`X::AnyAsJsonNumber`; direct and
  pointer fields, slice and fixed-array elements, and decoded map values are
  validated as JSON numbers. Imported `encoding/json.RawMessage` fields use
  byte slices in the generated record and convert through `X::Any`, preserving
  exact JSON-number spellings while canonicalizing object key order and
  whitespace. A nil Go `RawMessage` encodes as JSON `null`; explicitly empty or
  malformed non-nil raw JSON is rejected. Direct, pointer, slice,
  fixed-array, and string-keyed map fields are supported. Nested collection
  values are owned `X::Any` values and are checked recursively against their Go
  field types, including fixed-size
  scalar arrays, composite fixed arrays, and nullable pointer elements inside
  slices, maps, and fixed arrays. Nil pointers remain null, while non-nil pointers
  to zero values retain those values; null non-pointer struct elements still become zero-valued
  nested records, and nil slice/map elements remain null. Pointer chains on
  supported fields and collection elements use one nullable Goose value: a nil
  at any pointer layer encodes as JSON `null`, while a non-nil chain encodes its
  leaf. Decoding follows Go JSON behavior and reconstructs a non-nil value for
  non-null input; JSON does not preserve the original pointer-layer shape.
  With the default `json` tag namespace, the `string` option matches Go for
  bool, integer, unsigned integer, float, string, and `encoding/json.Number`
  fields, including pointer fields. It adds the JSON string layer and
  validates that layer when decoding; Go ignores the option on other field
  shapes, which the generator also leaves unchanged. Empty `json.Number`
  fields encode as `0`, and float32 decoding rejects values outside float32's
  finite range.
  Map fields remain dynamic `X::Any` values. JSON object names for integer-keyed
  maps are parsed as base-10 signed or unsigned integers, checked against the
  Go key type's width, and stored as integer MessagePack keys; equivalent
  spellings such as `1` and `01` collapse to one key with the last value, as in
  Go. Timestamp entries use `X::AnyTimestamp`. Timestamp extensions serialize
  as RFC3339 UTC strings in
  JSON, JSON5, and YAML helpers. Numeric fixed arrays preserve their exact
  length in `X::Any` arrays; byte arrays are numeric arrays, while byte slices
  retain the binary mapping.
  Fixed string arrays use `A::StringList` with exact-length validation. Fixed
  composite fixed arrays use dynamic arrays with exact-length validation and
  recursively checked elements. Zero-length Go fixed arrays use empty `X::Any`
  arrays and reject non-empty input. Go map
  fields use owning `X::Any` maps in the Goose record because Goose dictionaries borrow
  string keys. The generator honors the selected tag's field names, skips
  unexported fields and fields tagged `-`, and applies Go-compatible `omitempty`
  checks to supported scalar, pointer, slice, map, and array fields. Multi-level
  pointer fields keep outer-pointer presence separate from a nil payload:
  a nil outer pointer is omitted, while a non-nil outer pointer with a nil inner
  pointer is encoded as JSON `null`.
  For JSON tags, `omitzero` supports built-in scalar values, `json.Number`,
  `json.RawMessage`, `time.Time`, maps, typed slices, direct local struct
  fields, and pointer chains to those values. Direct structs use recursive
  zero-value checks for their supported members, matching Go's struct
  zero-value rule; their package method set must be fully supplied so custom
  `IsZero` methods can be rejected. Structs with unexported or `json:"-"`
  fields are rejected because Goose cannot inspect those values. Pointer-chain
  omission follows outer-pointer presence, and
  JSON `null` clears that presence during decoding. Fixed arrays with
  supported scalar elements, including strings, `json.Number`, and `time.Time`,
  and zero-length fixed arrays also follow Go's zero-value rule. Plain aliases to
  supported types are accepted. Composite fixed arrays tagged with `omitzero`
  are supported when their elements can be inspected exactly, including nested
  structs, fixed arrays (including nested arrays with `json.Number` elements),
  scalar values, maps, and `X::Any`-backed collections. Pointer elements are
  supported when their values can be inspected. Pointers to maps, slices, raw
  JSON, and additional pointer layers can encode as `null` even when the outer
  pointer is non-nil, so generated records add a
  `hasNonNilNullPointer<Field>` flag for those fixed-array fields. When
  assigning one manually, store the length-matched `X::Any` array and set this
  flag if any element is a non-nil pointer to a nil payload; generated decoding
  clears it after a non-null array is decoded and leaves it unchanged for JSON
  `null`, which Go treats as no update to a fixed array. `X::Any` alone cannot
  distinguish those pointer states. Native slice elements preserve nil versus
  non-nil empty values
  with `X::AnyNull` and an empty array or binary value; paired cases cover
  integer, string, and byte slices. Direct raw JSON message elements remain
  unsupported.
  Struct slices and nested collection slices
  stored as `X::Any` also preserve nil versus non-nil empty values: `omitzero`
  omits nil and retains an empty non-nil slice, while `omitempty` omits both.
  Generated fields start as `X::AnyNull()` for Go's nil zero value; assign
  `X::AnyEmptyArray()` to represent a non-nil empty slice.
  Typed primitive, string, and byte slices also preserve nil versus non-nil empty
  values. Generated records include an `isNil<Field>` flag for each such slice;
  set it to `false` when assigning a non-nil empty slice manually. Generated
  decoding updates this flag from JSON `null` versus an array/string; byte-slice
  JSON strings use standard base64 decoding, matching `encoding/json`. One-level
  pointer-to-slice fields combine the nil flag with `has<Field>` presence.
  `omitzero` omits nil slices and retains non-nil empty slices; when combined with
  `omitempty`, both nil and empty slices are omitted.
  Direct RawMessage fields also have an `isNil<Field>` flag. `omitempty` omits
  nil and empty raw data, while `omitzero` omits only nil data; a non-nil empty
  value still fails JSON conversion like Go's `json.Marshal`. JSON `null` decoded
  into a direct RawMessage becomes the non-nil bytes `null`; for a pointer field,
  JSON `null` clears its `has<Field>` presence bit.
  Named scalar, map, fixed-array, and `X::Any`-backed slice types are supported when
  `GooseStructMapperOptions.PackageSources` contains every other non-test
  source file from the same package, proving that no custom `IsZero` method is
  present; without that complete method-set input, generation rejects named
  types. Nil maps and `X::Any`-backed slices are omitted while non-nil empty
  values are retained unless `omitempty` is also present. Custom `IsZero`
  methods on directly tagged named values and named types with an unavailable
  method set remain unsupported.
  Unsupported field types fail generation instead of being silently dropped.
  The decoder ignores unknown keys, preserves existing values for missing
  fields, treats null map and `X::Any`-backed slice values as dynamic null,
  marks pointer fields absent on null, and leaves the record unchanged if a
  value is invalid.
  Set `GenerateCryptoAdapters: true` in `GooseStructMapperOptions` to emit
  typed AES and AES-GCM decrypt functions for the root record. They decrypt through
  `SCrypto::DecryptAES`/`DecryptAESGCM`, then apply the generated checked
  mapper using the selected tag namespace.
- The old QLDB adapter is omitted because AWS has shut the service down. Several
  other `D/*` folders only provide Docker test helpers, not Gotro client
  adapters, so they are not missing Goose drivers.
- The built-in values in `W.Errors`, `W.MIME2EXT`, and `W.YOUTUBE_MIME2EXT`
  are available through `W2::LegacyErrorTitle`, `W2::LegacyMimeExtension`,
  and `W2::LegacyYouTubeMimeExtension`. A shared fixture checks every default
  entry and unknown-key behavior. Since Goose has no mutable module globals,
  Go-side changes to these process-wide maps need an equivalent caller-owned
  mapping in Goose. `W2::LegacyYouTubeMimeTypes` returns the same nine MIME
  values in deterministic order, while Go's `W.YOUTUBE_MIME_LIST` order varies
  because it is built from map iteration. `W2::LegacyPublicSubdir`,
  `LegacyViewsSubdir`, `LegacyLogSubdir`, and `LegacyDefaultFileDirPerm` expose
  the Go directory defaults and initial `0755` permission. `W2::LegacyDefaultErrorContent`
  and `LegacyDefaultLayoutContent` expose the exact default HTML templates,
  checked byte-for-byte against Go through the shared digest fixture.
  `LegacyNanosecondsPerSecond` and `LegacyDefaultSessionKey` expose the `NS2SEC`
  conversion factor and initial `SESS_KEY` value. Session expiry and renewal
  stay caller-owned through `SessionOptions`; `SessionOptionsFromNanoseconds`
  matches `W.InitSession`'s signed nanosecond-to-second conversion, including
  truncation toward zero. Callers who mutate Go globals need equivalent
  caller-owned state in Goose.
- Go's `D.DEBUG` and `D.Pg.DEBUG` are mutable process-wide switches. Goose does
  not support mutable module globals. `Pg::SetDebug(adapter, enabled)` provides
  caller-owned query timing for successful `Pg::Query` calls that take at least
  100 ms, matching Go's default `Pg.DEBUG`/`RDBMS.QAll` threshold; each adapter
  can be configured independently. Both Go and Goose RamCache implementations
  provide caller-scoped `SetDebug`/`DebugEnabled` controls and log cache reads,
  misses, writes, observed expiry, and deletion events without logging cached
  values.
- ClickHouse and Tarantool Goose modules provide the runtime clients and typed
  schema/migration operations. The Go `GenerateOrm` functions are host-language
  source generators that emit Go models, database-specific helpers, and Go
  tests from caller-specific package definitions; Goose callers can use the
  typed runtime APIs directly. PostgreSQL's
  request/admin model helpers remain coupled to the Go `W` request layer.
  Goose Redis uses RESP2. `RedisClusterConnect` enforces Redis Cluster's DB 0
  rule, discovers slot ranges with `CLUSTER SHARDS` and falls back to
  `CLUSTER SLOTS` on servers that reject SHARDS, and caches up to 64 node
  sockets per session. Redis CRC16/hash-tag routing selects the slot owner;
  `MOVED` replies update slot routes and `ASK` redirects one command. The
  blocking `RedisSession` remains sequential. `RedisEventPool` and
  `RedisPoolTicket` multiplex concurrent RESP2 commands through a bounded
  worker-local connection pool. `RedisPoolOpen` handles standalone endpoints;
  `RedisClusterPoolOpen` performs one blocking topology discovery at worker
  startup, then routes single-key requests by an explicit key argument index.
  Cluster MOVED replies update the cached slot and ASK uses a one-command
  `ASKING` exchange. Topology is not periodically refreshed, and the raw API
  does not infer multi-key routing. Create one pool inside each `thread_fn`.
- `W` is the deprecated Fiber web framework and has no standalone Goose port.
  `W2` provides portable multipart parsing, generated upload-aware routes, and
  optional HTTP resolver adapters. Its Go `NewGraphqlHTTPHandler` integrates
  GraphQL parsing, validation, and query/mutation execution with a required
  authorization callback and bounded JSON input. Applications still own
  server lifecycle, Go/Fiber domain invocation, and the authorization policy;
  pure Goose SDL generation does not include a GraphQL runtime. Gotro's Goose
  sources and the local Goose v2026.5 package cache have no parser, validator,
  or executor dependency. Closing the runtime gap requires a reviewed, pinned
  Goose-compatible engine or a new engine implementation; until then the Go
  `NewGraphqlHTTPHandler` is the supported GraphQL execution path.
- `L` ports direct call-site locations for text logging and provides
  `DefaultIsError(bool, message, file_name, line)` as a boolean-based counterpart
  to Go's error helper; it delegates to `IsError` and cannot print a Go error
  value or runtime stack trace. L also provides explicit `Trace(enabled)`,
  per-call timing thresholds, and caller-owned CPU/RAM meters
  that preserve one-second sampling caches without package globals. Go now
  exposes `TimeTrackWithMinimum` and `LogTrackWithMinimum` counterparts to
  Goose's per-call timing thresholds while retaining its package-wide default.
  Go also exposes caller-owned `CpuMeter`/`RamMeter` APIs and deterministic
  `/proc` snapshot parsers/cache helpers. Its legacy no-argument samplers retain
  their global cache and signatures while using the same CPU/RAM calculations.
  `L/log` adds a caller-owned logger with severity filtering, call-site locations,
  and MessagePack-backed `X::Any` argument arrays rendered as JSON values to stderr.
  It avoids global logger state and Go's variadic `any` formatting; callers
  explicitly build an `X::Any` array, and the logger currently writes only to
  stderr without configurable backends. It includes a local millisecond
  timestamp by default and supports opt-in Go-compatible ANSI level colors
  through the fourth `NewLogger` argument.
  Goose parent helpers can receive an explicit source location when the caller
  knows it. Runtime caller-chain and stack-trace introspection remain unavailable
  because Goose does not expose a runtime stack walk. Process execution lives
  under `LProcess`; `RunCmdWithOptions` and `PipeRunCmdWithOptions` mirror
  Go's entry-point names and accept either Goose `process::Options` or a
  caller-owned `LProcess::CommandOptions` with millisecond timeout, directory,
  and environment settings. Goose returns process status and code, while the
  Go result also retains the underlying `error`.
  Goose also exposes Go's exact `PercentCPUWithMeter` name and retains
  `PercentCPU(meter)` as an alias.
- Automatic Go reflection-driven `map[string]any`/`[]any` conversion and
  arbitrary struct serialization remain unsupported. `X::Any` supports
  explicitly constructed or parsed dynamic values without reflection.
  `X::AnyToYaml` serializes those values and sorts boolean, numeric, and string
  map keys by their formatted text, matching Go's YAML encoder. It rejects nil
  keys because the pinned Go encoder panics on them, as well as binary and
  compound keys that do not fit Go's comparable map-key behavior.

### Tagged dynamic values

`X::Any` is the single dynamic-value representation. It stores bool,
signed/unsigned integer, float64, string, and binary values in typed fields;
arrays, maps, extensions, Float32 values, and NaNs use an owned MessagePack
fallback. The old MessagePack-buffer-only `Any` implementation has been
removed. Existing `X::Any*` constructors, accessors, and container helpers
remain available. Goose `i64` and `u64` MessagePack values use fixed-width
markers matching Go `int64` and `uint64`; `AnyIntegerBits` reports widths
preserved when decoding Go's `int8`/`int16`/`int32` and unsigned equivalents.
Direct `X::ToMsgp` scalar overloads preserve Go's MessagePack marker for each
integer width, Float32/64, booleans, and strings. Goose's `u8[:]` overload is a
string; `X::AnyBinary` retains binary semantics. `X::ToMsgp` also accepts
`X::AnyArray` and `A::MSX`, using their checked MessagePack encoders. Native
typed dictionaries also accept nested slices and fixed arrays of supported
scalar/string values, preserving each element's static MessagePack marker.
Use `X::AnyBinary` for Go `[]byte` binary encoding and `X::AnyNull` for a nil
typed slice; Goose slices do not distinguish nil from empty.
Positive and negative fixints decode like Go's `DecodeInterface` as `int8` and
re-encode with the `int8` marker. `AnyFromMsgp` consumes the first value and
ignores trailing bytes like Go `FromMsgp`; malformed first values still fail.
Typed-map decoding also accepts fixed two-element arrays of supported scalar
and string values, preserving existing entries and Go's short/long array
zero-fill or excess-element behavior. Goose cannot currently store a resizable
typed slice as a native dictionary value; use `X::AnyMapFromMsgp` for
variable-length array values.
`AnyFloat32(f32)` preserves Go's Float32 marker for constructed dynamic values;
`AnyFloat(f64)` continues to emit Float64. JSON and YAML render Float32 values
at their original precision, while JSON5 follows Go `X.ToJson5`'s existing
Float64-style formatting for `float32` inputs.
Go native `int`/`uint` may use compact markers, which Goose's 64-bit fields do
not distinguish from explicit 64-bit integers. Directly supplied compound and
fallback values retain the first value's input bytes; container builders encode
new scalar children and signed/unsigned integer keys with the same Go-compatible
64-bit markers, and mutations retain untouched entry bytes while writing a
canonical container header. The current Goose C backend cannot bind resizable
ADT payloads, so `Any` keeps a C-like enum tag, a shared `u64` slot for
bool/signed/unsigned values, a separate `f64` slot, and one resizable payload
buffer. `AnyKind` groups Float32 and Float64 as floats; `AnyIsFloat32` checks
whether a value retains the Float32 wire width. `AnyKind` keeps its
existing `i64` return type for API compatibility. `AnyFromJsonExact` also
preserves decimal, exponent, and out-of-range integer tokens as
`AnyKindJsonNumber`; callers can inspect the original spelling with
`AnyAsJsonNumber` while using ordinary numeric conversions when needed.

The benchmark is `make benchmark-goose-any`; it measures the current API's
scalar create/read, scalar create/encode, and map build/read/encode workloads
in Goose JIT and compiled modes, with checksum assertions. The table below
records the paired 15-sample medians captured on 2026-12-11, before the old
implementation was removed, using Goose v2026.5 on an AMD Ryzen 9 5950X:

| Runtime | Workload | Legacy MessagePack `Any` ns/op | Tagged `Any` ns/op | Speedup |
| --- | --- | ---: | ---: | ---: |
| JIT | Scalar integer create + read | 78.69 | 10.73 | 7.33x |
| JIT | Scalar integer create + MessagePack encode | 103.95 | 49.91 | 2.08x |
| JIT | 3-entry map build + lookup + encode | 1,377.12 | 1,158.60 | 1.19x |
| Compiled | Scalar integer create + read | 9.86 | 3.26 | 3.03x |
| Compiled | Scalar integer create + MessagePack encode | 14.33 | 7.01 | 2.04x |
| Compiled | 3-entry map build + lookup + encode | 197.26 | 137.77 | 1.43x |

The paired measurements favored the tagged representation in all three
workloads. They do not measure retained-value memory: the tagged record carries
all scalar slots, while the legacy value carried only its variable-size
MessagePack buffer. Goose stores resizable data inline and has no allocator
counter, so these timings should not be read as evidence of lower memory use.

The separate `AnyArray` comparison uses `make benchmark-go-any-array` and
`make benchmark-goose-any-array`; it does not rerun the scalar/map workload
above. Both sides build 250,000 deterministic values in the same repeating
`int64`, `float64`, `bool`, and unique-string pattern, then either read and
validate every value or encode the array as MessagePack. The Go test pins the
expected read checksum (`23437878473`), wire checksum (`15176392082`), and
encoded length (1,722,228 bytes); Goose asserts the same reference values.
All 15 samples in each runtime had matching checksums and encoded lengths.

On 2026-12-23 with Go 1.26.11, Goose v2026.5, and an AMD Ryzen 9 5950X, the
median times were approximately:

| Runtime | Build + validate all values | Build + MessagePack encode |
| --- | ---: | ---: |
| Go `[]any` | 7.2 ms | about 20 ms |
| Goose JIT `X::AnyArray` | 21.8 ms | 29.8 ms |
| Goose compiled `X::AnyArray` | 4.6 ms | 7.4 ms |

Go reported about 7.0 MB/op and 312,412 allocations for build/read, and 11.2
MB/op and 312,438 allocations for build/encode. The live slot-plus-string
payload representation was 4,472,223 bytes for Go `[]any` (4,000,000 bytes of
interface slots plus 472,223 string bytes) and 2,722,223 bytes for Goose
`X::AnyArray` (2,250,000 bytes of tagged slots plus the same string bytes).
That is a 39% reduction in these live bytes, not a total heap measurement:
the Goose runtime exposes no allocator counter here, and the figures exclude
backing-array spare capacity, allocator metadata, and other runtime overhead.
Go preallocates the outer slice; Goose `AnyArrayPush` grows its two backing
arrays through the current public API, so construction timings include that
API-level difference.

A separate scalar-set benchmark starts with 100,000 `int64` values and times
writes to distinct slots, validating all changed slots after timing. Setup and
validation are excluded. Go and optimized Goose each time 65,536 writes; the
pre-fast-path Goose rebuild baseline times 16 writes because each update
reconstructs all 100,000 entries. Fifteen Goose samples per runtime were taken
across three process repetitions; the Go result is the median of five
65,536-operation runs. Median per-operation results on the same machine were:

| Runtime | Previous full rebuild | Direct scalar assignment | Go allocations |
| --- | ---: | ---: | ---: |
| Go `[]any` | — | 11.21 ns/op | 8 B/op, 1 alloc/op |
| Goose JIT | 5.86 ms/op | 36.7 ns/op | not reported by Goose |
| Compiled Goose | 1.56 ms/op | 2.2 ns/op | not reported by Goose |

Goose retains the rebuild path for arrays with payload bytes, so this result
applies to payload-free scalar arrays. The old baseline is included in the
benchmark source as the previous `AnyArraySet` rebuild loop.

Payload-backed edits were measured separately with 20,000 mixed entries and
about 480 KB of packed payload data. Each operation's setup and full-result
verification are outside the timer. The table reports the median of 15 samples
across three process runs on Goose v2026.5 / AMD Ryzen 9 5950X; the legacy mode
uses the previous `AnyArrayAt` plus `AnyArrayPush` rebuild path in the same
benchmark process.

| Operation | JIT legacy | JIT packed-span copy | JIT faster | Compiled legacy | Compiled packed-span copy | Compiled faster |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Set | 2,062,256 ns/op | 1,583,273 ns/op | 23% | 359,869 ns/op | 244,826 ns/op | 32% |
| Insert | 2,170,069 ns/op | 1,563,362 ns/op | 28% | 333,829 ns/op | 247,737 ns/op | 26% |
| Remove | 2,012,574 ns/op | 1,383,658 ns/op | 31% | 362,479 ns/op | 227,776 ns/op | 37% |

Run this comparison with `make benchmark-goose-any-array-payload-edit`.

An experiment compared the enum tag with a `u8` tag. The table shows medians of
three process medians, normalized per loop iteration, from adjacent 15-sample
runs with Goose v2026.5 on an AMD Ryzen 9 5950X; all samples checked the same
checksums:

| Runtime | Workload | Enum tag ns/op | `u8` tag ns/op | `u8` relative speed |
| --- | --- | ---: | ---: | ---: |
| JIT | Scalar integer create + read | 10.84 | 6.97 | 1.55x faster |
| JIT | Scalar integer create + MessagePack encode | 29.25 | 15.63 | 1.87x faster |
| JIT | 3-entry map build + lookup + encode | 1,527.54 | 1,464.56 | 1.04x faster |
| Compiled | Scalar integer create + read | 3.31 | 3.72 | 0.89x |
| Compiled | Scalar integer create + MessagePack encode | 1.53 | 1.75 | 0.87x |
| Compiled | 3-entry map build + lookup + encode | 218.64 | 235.46 | 0.93x |

The JIT improved, but the compiled runs regressed; an earlier candidate run
showed compiled parity, so the result was not consistent across runs. The `u8`
experiment was rejected and the enum representation retained. Goose documents
a C-like enum with no payload as one byte, so `u8` did not make the tag narrower
([language reference](https://aardappel.github.io/goose/docs/reference.html)).
The benchmark does not measure total `Any` value size, so it makes no claim
about per-value memory savings.

A follow-up measured `u16` and `u32` tags against the enum. These widen the tag
field and replace the exported `AnyTag` type. Values below are medians of three
process medians, normalized per loop iteration, from one sequence of 15-sample
runs on the same Goose version and CPU; all checksums matched. The system load
average was 9.69 when the enum baseline was taken, so treat this as exploratory:

| Runtime | Workload | Enum ns/op | `u16` ns/op | `u32` ns/op | `u16` vs enum | `u32` vs enum |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| JIT | Scalar integer create + read | 12.38 | 6.76 | 6.73 | 1.83x | 1.84x |
| JIT | Scalar integer create + MessagePack encode | 34.17 | 15.39 | 15.72 | 2.22x | 2.17x |
| JIT | 3-entry map build + lookup + encode | 1,759.86 | 1,435.76 | 1,396.11 | 1.23x | 1.26x |
| Compiled | Scalar integer create + read | 3.26 | 3.34 | 3.27 | 0.98x | 1.00x |
| Compiled | Scalar integer create + MessagePack encode | 1.53 | 1.54 | 1.75 | 1.00x | 0.87x |
| Compiled | 3-entry map build + lookup + encode | 214.19 | 198.34 | 216.06 | 1.08x | 0.99x |

The JIT gains were similar for both widths. Compiled scalar cases were near
parity for `u16`; `u32` encoding regressed, `u32` map handling was flat, and
`u16` map handling improved. Since the enum already uses one byte and preserves
the tag API, the wider integer tags were rejected.

A 2026-12-12 layout experiment kept the exported C-like `AnyTag` and direct
scalar reads, but merged bool, signed integer, and unsigned integer storage into
one `u64` field. It reduced the fixed scalar prefix from 26 to 17 bytes per
value (34.6%); the comparison excludes the resizable byte payload, which both
layouts share. The constructors and accessors remain the supported way to
create and inspect scalar values.

The table reports medians of three process medians, each process taking five
checksummed samples, normalized per operation. All candidate samples matched
the expected checksums on Goose v2026.5 and the same AMD Ryzen 9 5950X used for
the preceding Any measurements:

| Runtime | Workload | Shared-slot `Any` ns/op |
| --- | --- | ---: |
| JIT | Scalar integer create + read | 10.37 |
| JIT | Scalar integer create + MessagePack encode | 29.90 |
| JIT | 3-entry map build + lookup + encode | 1,552.12 |
| Compiled | Scalar integer create + read | 3.03 |
| Compiled | Scalar integer create + MessagePack encode | 1.69 |
| Compiled | 3-entry map build + lookup + encode | 206.39 |

The runs are comparable to the immediately preceding separate-slot baseline:
JIT medians were similar to its earlier sample ranges, while compiled read and
map medians were lower; compiled encode was about 2% above the baseline's usual
samples and within the run-to-run spread. A smaller payload-bearing enum
occupied 9 bytes, but its additional pattern matches roughly doubled JIT scalar
read time and increased scalar encoding time by about 40%, so it was rejected.

A process-level memory check ran the earlier short checksummed `Any` workload
three times in Goose JIT mode and three times as compiled executables, timing
each process with `/usr/bin/time` peak RSS. Median peak RSS for the old
separate-slot layout versus the shared-slot layout was 53,460 versus 53,520 KiB
in JIT mode (+60 KiB, +0.1%) and 2,200 versus 2,184 KiB when compiled (-16 KiB,
-0.7%). Those differences are within process-level noise and do not show a
whole-process memory reduction.

The timing workload was then increased to 25,000,000 scalar operations and
500,000 map operations per sample. Each runtime uses five samples per process
and three processes; the table reports medians of the three process medians,
normalized per operation. The separate-slot baseline is source from commit
`c5aeb35`; the shared-slot source is commit `8e941e2`. Goose v2026.5 ran both
with the same deterministic inputs and checksums on the AMD Ryzen 9 5950X:

| Runtime | Workload | Separate-slot ns/op | Shared-slot ns/op | Change |
| --- | --- | ---: | ---: | ---: |
| JIT | Scalar integer create + read | 10.81 | 9.76 | 9.7% faster |
| JIT | Scalar integer create + MessagePack encode | 29.51 | 28.43 | 3.7% faster |
| JIT | 3-entry map build + lookup + encode | 1,491.80 | 1,426.74 | 4.4% faster |
| Compiled | Scalar integer create + read | 3.78 | 3.18 | 15.8% faster |
| Compiled | Scalar integer create + MessagePack encode | 1.89 | 1.49 | 21.4% faster |
| Compiled | 3-entry map build + lookup + encode | 270.36 | 187.79 | 30.5% faster |

All checksums matched. These longer runs made the timing differences clearer,
though the table remains a local measurement from one sequence of runs.

The Goose compiler still rejects an array of `X::Any` because `Any` owns a
resizable payload. `X::AnyArray` provides indexed storage using a separate
fixed-size tagged union and one shared payload buffer. A focused `bytes_of`
check retained one million signed integers in 9,000,000 bytes of entries
(9 bytes per value) and zero payload bytes; this counts the array data, not
allocator capacity or process RSS. The test also covers strings, binary,
MessagePack fallbacks, range validation, and conversion round trips.

`S::MaxStrLenCB63` and `S::ModCB63` expose the Go CB63 chunk width and powers
table. Goose stores `ModCB63` as a fixed-size read-only array; Go exposes a
mutable slice. Both implementations expose `EncodeCB63Int64` and
`DecodeCB63Int64` convenience names alongside the generic `EncodeCB63` and
`DecodeCB63` APIs. Signed decoding preserves Go's two's-complement overflow
behavior, and negative signed values encode as zero.

### Bcrypt password result parity

`SCrypto::CheckPassword` keeps its boolean success/failure contract. Use
`SCrypto::CheckPasswordStatus` to distinguish `Valid`, `Mismatch`, and
`InvalidHash`; Go exposes the matching `S.CheckPasswordStatus` categories while
`S.CheckPassword` continues to return the underlying bcrypt error.

### AES MessagePack compatibility

`S/Crypto` exposes `SCrypto::EncryptAESMsgpack` and
`SCrypto::DecryptAESMsgpack` for MessagePack bytes. The envelope is compatible
with Go's `S.EncryptAES` for values serialized to the same MessagePack bytes;
Goose also exposes the Go-named `SCrypto::EncryptAES` and `SCrypto::DecryptAES`
adapters for explicit `X::Any` values. The `EncryptAESAny` and `DecryptAESAny`
names remain aliases; the decrypt adapters return tagged `X::Any` values,
including nested maps and arrays. The byte-oriented helper still accepts one
already-encoded MessagePack value. Decoding into a custom Goose
record requires a caller-specific mapper. For generated Go struct mappers, set
`GenerateCryptoAdapters: true` in `GooseStructMapperOptions` to generate
`<Record>DecryptAES` and `<Record>DecryptAESGCM` functions. These provide the
typed decrypt-into-record workflow without runtime reflection. AES-GCM
authenticates before mapping, and either helper returns false without changing
the output record when decryption or field validation fails. The generated
adapter supports the same field types and tag rules documented above; arbitrary
Go records still cannot be introspected by Goose at runtime. The legacy AES-CTR
format has no authentication tag.

`SCrypto::EncryptAESGCMMsgpack` and `SCrypto::DecryptAESGCMMsgpack` operate on
MessagePack bytes. The Go-named `SCrypto::EncryptAESGCM` and
`SCrypto::DecryptAESGCM` adapters operate on explicit `X::Any` values; the
`EncryptAESGCMAny` and `DecryptAESGCMAny` names remain aliases. These use the same
versioned authenticated AES-256-GCM envelope as Go's `EncryptAESGCM` and
`DecryptAESGCM`. They require exactly 32 key bytes, use an OS-random 12-byte
nonce, authenticate the `gcm1:` prefix, and reject malformed MessagePack or
unauthenticated ciphertext. The `Any` helpers use Goose's explicitly owned
`X::Any` values; the MessagePack helpers take and return encoded bytes rather
than Go's implicit `any` values. Generated struct mapper decryptors use the
Go-named adapters.

The program root declares the AES modules alongside its existing Gotro imports:

```goose
import bignum from "SorinS/bigmongoose@v0.9.5";
import bignum.aes;
import bignum.gcm;
import SCrypto from "./S/Crypto";
```

Build a MessagePack value with the `S::MsgpAppend*` helpers, then pass the
resulting bytes and key to the two `SCrypto` functions.

### ClickHouse native integer parameters

The native named-parameter builder has scalar, homogeneous-array, and
string-keyed-map constructors for signed and unsigned 8-, 16-, 32-, and 64-bit
integers. Values use exact decimal text; the query
placeholder type (`Int8`, `UInt32`, and so on) selects ClickHouse's destination
width. Boundary values for all four array widths and signed/unsigned integer
map widths are covered by the protocol encoder tests.

### ClickHouse native `X::Any` parameters

`ClickHouseNativeParameterAny` adds an explicit dynamic-value path for native
named parameters. It recursively formats supported `X::Any` scalars, byte
arrays, arrays, and maps using the same ClickHouse expression form as the
typed builders. Pass a caller-owned MessagePack backing buffer and keep it
alive and unchanged through the query call. String, signed/unsigned integer,
boolean, and floating-point map keys are supported; null, binary, array, map,
and extension keys are rejected. MessagePack extensions, containers above the
10,000,000-cell limit, and values nested beyond 64 levels are rejected. This
accepts values explicitly represented by `X::Any`; it does not provide Go's
arbitrary reflection-based formatting.

### W2 nested model readers

`RequestFieldJsonNode` exposes nested objects and arrays, and the
`RequestModelFieldNode` plus typed scalar readers resolve `json` tags inside a
nested object. `RequestFieldEachObject` and `RequestModelEachObject` visit
top-level and nested arrays of objects; they validate every element before
invoking the visitor, so a malformed element cannot leave partial model
updates. Visitors can use the `RequestModel*` readers for each item. Tagged
scalar readers honor Go's `json:",string"` option for integers, floats,
unsigned integers, and booleans: tagged values must be JSON strings, while
untagged values must use the corresponding JSON primitive. Generated binders
can use these readers for known nested Go models with supported scalar and
collection fields; top-level slices of known models also bind from JSON arrays.
Null slices are empty and null slice members become zero-valued models.
Collections inside nested models can bind when the nested type has one
resizable field path,
emitted last; arrays require fixed-size model element types. Go/Fiber domain
invocation remains unported.

The Go AST bridge can optionally generate typed Goose input roots and checked
binders for explicitly selected routes. These binders support scalar strings,
booleans, signed and unsigned integers, and floats; arrays of strings, signed
integers, floats, and booleans from JSON, repeated query parameters, or form
values; JSON maps with string keys and string, signed integer, float64, or
boolean values, plus `map[string][]string`; and known nested Go models whose
fields use supported scalar or collection shapes. Top-level slices of known Go
models bind from JSON arrays. String-array fields use
`A::StringList`; numeric and boolean arrays are copied into the generated
root. Go `[]byte` and `[]uint8` fields use base64 strings in JSON and decimal
byte values (0–255) for repeated query or form inputs. Repeated values preserve
order, bracketed names such as
`tags[]` are accepted, and a present form field replaces query values,
matching Fiber's query-then-body decoding. Malformed present values fail
binding, scalar body values take precedence over query values, and matched
path parameters override both to match Fiber. Routes with JSON maps and nested
models with string fields take fresh caller-owned
`W2::ParsedRequestInput` storage per request; both it and the source body must
remain alive while borrowed nested strings are used.
Map readers clear partial results on type errors, accept JSON `null` as an
empty map, and map null entries to the value type's zero value.
`map[string][]string` uses `W2::StringArrayMap`; `StringArrayMapTryGet` returns
the values and a flag that distinguishes a nil slice from an empty slice.
The map stores owned updates in an event buffer so repeated nested JSON objects
merge in source order without copying self-relative parser nodes. Key lookup
scans the buffer and is intended for small filter maps. Returned string views
borrow the buffer; keep the map unchanged while using them. `StringArrayMapReset`
resets the buffer, while `StringArrayMapClear` clears it immediately.
Signed and unsigned integer maps enforce the supported range; float32 maps
reject values outside Float32's finite range. Unsigned JSON map values above
`i64` should be encoded as strings because the request parser cannot preserve
their exact integer tokens. Non-string keys and other composite or dynamic
values remain unsupported. Map binding is JSON-only: Fiber's default schema
decoder does not support maps in query or form values either.
Typed nested models can contain one resizable collection path, emitted last.
When a nested model has multiple direct or nested collection paths, or a model
array would need resizable elements, the generator uses an owned `X::Any`
fallback for the smallest unrepresentable subtree instead of rejecting the
route. Read fallback object fields with `X::AnyMapGetString` or
`X::AnyMapGetStringValue`, and arrays with `X::AnyArrayLen` and
`X::AnyArrayAt`. The fallback owns its MessagePack backing and does not borrow
request storage. It preserves the parsed JSON values but does not validate
nested values against the Go field types; repeated occurrences of a fallback
model object keep the last dynamic object instead of merging fields as Go's
typed decoder does. `X::AnyFromJsonNode` rounds integer tokens outside signed
`i64` range to `f64` and rejects nesting deeper than 64 containers. Other
unsupported collection types and custom Go types still fail generation.
Strings in typed nested models borrow from parsed request storage; keep both
that storage and the source body alive while using them. JSON `null` follows
Go value-struct behavior and leaves previously decoded nested fields intact.
Mapping bound Goose values into Go domain structs and invoking Go/Fiber domain
logic remain application-owned.

### W2 request IDs and client IP

`RequestId` preserves an inbound `X-Request-ID` or generates an `r-`-prefixed
ID with 128 random bits, which is the concurrency-safe default.
`SetRequestId` stores it in `ResponseCommon`, and `BeginResponse` echoes it in
the response header. For Go `lexid.ID`-style time/counter IDs, initialize one
caller-owned `RequestIdGenerator` and use `RequestIdWithGenerator` or
`BuildRequestContextWithGenerator`; these emit lexid's CB63 time, counter,
separator, and identity format. Calls sharing a generator must be serialized,
and separate processes need distinct identities. `RequestClientIP` accepts the
transport peer address from the server adapter and only trusts
`X-Forwarded-For` or `X-Real-IP` when the caller enables forwarding-header
trust; it uses the first forwarded address and falls back to the peer address,
then `0.0.0.0`.

`BuildRequestContext` records a monotonic nanosecond start value on the
caller-owned context. `RequestLatency` converts the elapsed interval to seconds,
matching `RequestCommon.Latency` without depending on wall-clock adjustments.

`RequestContextUploadedFile` matches deprecated Go `W.Context.UploadedFile`:
the part's declared MIME header is ignored, the first 512 file bytes determine
the content type, and the filename extension is returned in lowercase. It fills
a caller-owned `ContextUploadedFile`; the upload body is copied into its content
field. The Go helper passes only the bytes actually read to
`http.DetectContentType`, avoiding zero-filled padding for short uploads.

### Tarantool DML parity

Goose `D/Tt` now encodes and sends Tarantool IProto select, insert, replace,
delete, update, and upsert requests. Callers choose numeric or name-based
space/index references and provide key, tuple, and operation values as complete
MessagePack arrays. SQL execution also accepts ordered bind-map slices with
explicit null, bool, signed/unsigned integer, Float32/64, string, and binary
values, matching Go's `MSX` wire shape for those types; duplicate keys and
unsupported tags are rejected. `TarantoolBindJsonText` handles nested JSON
objects and arrays as MessagePack. `TarantoolBindMessagePackValue` accepts one
complete validated MessagePack value for nested arrays, maps, or extensions.
`TarantoolBindAny` accepts a valid `X::Any` value, serializes it to one
validated MessagePack value, and copies it into caller-owned backing. Keep that
backing alive through query serialization and the request. This is an explicit
dynamic-value adapter; it does not infer or serialize arbitrary Go `any` values
automatically.
`TarantoolSelect` takes offset, limit, and iterator explicitly; pass the same
values as the Go request builder to match its defaults or overrides. Responses
remain raw MessagePack bytes, with the existing bounded `S::MsgpTree` accessors
for typed reads; convert a node from that tree to an owned dynamic value with
`X::AnyFromMsgpTree(tree, node)`, including nested arrays/maps, Float32 values,
and extensions. `X::AnyFromMsgp` remains available for a separate complete
encoded value. Generic response helpers traverse `IPROTO_DATA` rows encoded
as arrays or string-keyed maps; map fields and array columns are read through
checked node accessors. `TarantoolPipeline` sends multiple independent requests
in one write and dispatches replies by sync ID, including out-of-order replies.
`Tt/TtPool.goose` adds an opt-in bounded event-loop pool for concurrent handlers:
one pool per worker, one owned socket per active ticket, a FIFO waiter queue,
one-time-per-connection greeting and CHAP-SHA1 authentication, sync checks, and
socket cleanup on timeout or protocol failure. It caps request bodies at
65,522 bytes and MessagePack response frames at 65,536 bytes because each
request ticket owns a fixed 65,664-byte buffer. Non-literal hostnames,
including `localhost`, are resolved once when each worker opens its pool; each
connection tries returned addresses with nonblocking connects. Restart the
worker to refresh DNS results. The buffer is per live HTTP connection, so
configure `http::Config.max_conns` to budget for that memory. Transport,
timeout, or protocol failures close the affected socket, and the
pool does not replay a request after an error. The pipeline connection
remains caller-owned: one caller must own it during a
pipeline, and Goose threads cannot share its socket or variable-length buffers.
Use separate worker-owned connections for parallel
backfills. The pool is explicit rather than the Go driver's transparent
future-based API. Goose does not port Go's schema resolver or automatic
conversion of arbitrary dynamic `any` values. The blocking
`TarantoolRequestWithAttempts` API retries the explicit `0x4001`
closed-connection response for up to three request
attempts; transport errors after sending a request are not replayed because
execution may be ambiguous. Unit tests compare request
body encodings. The local protocol peer checks all six request types and
bodies, echoes matching sync values for five requests, then returns a wrong sync
for the last one to verify the client rejects the response and disconnects.

The Redis session in `D/Rd` speaks RESP2 over `goose-http` sockets. It covers
string keys with string/integer values, TTL and expiring sets,
increments/decrements, JSON maps of strings, integers, floats, and booleans, and
list operations. Typed map readers use caller-owned backing for their string
keys and reject JSON values of the wrong type. `RedisSetMSX` and `RedisFadeMSX`
validate object JSON text before storing it, with `RedisFadeMSX` applying a TTL.
`RedisGetMSX`, `RedisSetMSX`, and `RedisFadeMSX` also have `X::Any` overloads
matching Go's dynamic `map[string]any` helpers. The descriptive
`RedisSetAnyMap`, `RedisFadeAnyMap`, and `RedisGetAnyMap` entry points remain
available; root keys must be strings, values may include nested objects, arrays,
numbers, booleans, strings, and null, and missing/empty reads return an empty map.
JSON numbers on reads become Float64 at every nesting level, matching Go's
`encoding/json` decode into `map[string]any`.
`RedisGetMSXTree` remains
available for borrowed `S::JsonTree` reads whose node and string spans reference
the caller-owned tree and backing buffer. Both APIs reject malformed JSON and
non-object roots on reads. `RedisSession` applies the configured key prefix to
string, TTL, counter, map, and list operations. It reconnects/authenticates
after a transport failure on the next call without replaying the failed
command. Standalone sessions own one blocking socket; cluster sessions cache
one socket per endpoint (up to 64) and reuse it for sequential commands.
Both Go `RedisSession.Close` and Goose `Rd::Close` release session resources.
Goose retains `Rd::RedisClose` as a compatibility alias. Rueidis rejects later
calls through its closed-client error; Goose marks the session closed and
returns an explicit error.
Go's `TryRedisSession(host, pass, dbNum, prefix)` and `NewRedisSession` have
caller-owned Goose counterparts, `Rd::TryRedisSession(session&, address,
password, database, prefix)` and `Rd::NewRedisSession` with the same arguments.
They accept Go's combined `host:port` form, including bracketed IPv6, use Go's
default endpoint for an empty address, and return connection errors directly.
Go's `NewRedisSession` panics on connection failure; the Goose form returns
`http::Error` explicitly. Goose cannot return the root session value, so
callers pass the storage explicitly.
Go's legacy blocking Redis methods retain their signatures. Goose's ordinary
Go-named wrappers now match their unchecked return behavior: writes/deletes
return no value; `GetStr`, numeric readers, `GetMSX`, and `Lrange` return
Go-compatible defaults on errors (empty string, zero or -1, empty map, and
empty list, respectively). `Lpush`/`Rpush` discard errors. `Del`, `Fade*`,
`GetStr`, `GetMSX`, `Inc`/`Dec`, and `Set*` log errors where their Go methods
do.
This changes the return signatures of Goose's earlier Go-named wrappers;
callers that read an error from those functions should use the corresponding
`*Checked` variant or `Redis*` helper. The checked variants preserve direct
Redis and transport errors, missing-key and invalid-integer defaults, and
strict `GetMSXChecked` rejection of malformed or non-object JSON. The
`Redis*` helpers remain available with explicit `http::Error` results.
`D/Rd/RedisPool.goose` adds bounded event-loop pooling for raw RESP2 commands,
with 64 KiB request/reply frames and AUTH/SELECT on new sockets. Its standalone
API routes one endpoint; its Cluster API discovers topology at worker startup,
routes caller-selected key argument indexes, sends keyless commands to the seed,
and accepts multi-key commands only when every key hashes to the same slot.
Cross-slot input is rejected before send. The pool caches MOVED slots and
performs one-shot ASKING retries. Cluster topology is not refreshed
periodically, and command key specifications are not inferred. Callers apply
key prefixes and decode command-specific replies themselves. Isolated peer integrations check
concurrent tickets, FIFO saturation, exact reply framing, authentication,
timeout cleanup, malformed replies, reconnection, MOVED caching, and one-shot
ASK routing, keyless PING, same-slot MGET, and local CROSSSLOT rejection. The
`RedisSession` peer integrations separately verify
binary-safe values, prefixing, typed replies, Cluster topology discovery,
endpoint reuse, and redirects.

The event-loop pool resolves hostname seeds and startup-discovered Cluster
nodes once per worker, and resolves new redirect nodes when added. Socket
connect attempts remain nonblocking and advance through the resolved addresses
after failure; IP literals use the existing direct path. Hostname lookup is
synchronous.

`D/README.md` is a service glossary; many additional entries have Docker test
helpers but no Go client adapter API to port. The Go QLDB adapter in
`D/Ql/Qldb_adapter.go` depends on AWS's QLDB Session client and Amazon Ion
binary decoding. This repository has no Goose Ion or AWS Session/signing
client, so a port would require implementing those protocol pieces for a
service whose full AWS shutdown date was July 31, 2025
([AWS service shutdown list](https://docs.aws.amazon.com/general/latest/gr/full_shutdown_services.html)).
Other known ClickHouse gaps include arrays deeper than the 128-level bound and
nested Map values whose terminal leaves use unsupported types.
Tuple-field Map chains are
decoded iteratively through the 64-level overall type-depth bound when their
leaves are supported scalars or scalar arrays. Tuple fields support
`Array(Tuple(...))` when tuple members are supported scalars, scalar arrays, or
Maps with supported scalar/scalar-array values (including nested Maps). For
recursively nested Tuple members, leaves may be supported scalars, scalar
arrays, or Maps with supported scalar or scalar-array values through the
64-level type-depth bound; Array-of-Tuple leaves inside those recursive Tuple
shapes support scalar and scalar-array members. Nested Map chains inside those
recursive Tuple shapes are decoded iteratively when their terminal leaves are
supported scalars or scalar arrays, within the 64-level overall type-depth bound.
Map members may also hold nullable Tuples whose
fields use supported scalars, scalar arrays, or Maps with supported
scalar/scalar-array values, including nested Maps. Other Map fields and Tuples
also support those leaves. Top-level and Tuple-field `Array(Map(...))` columns support
Map values that are supported scalars, arrays of supported scalars, arrays of
Tuples with supported scalar or scalar-array fields, or Tuples
whose fields use supported scalar, scalar-array, and Map shapes, or nested
Maps whose terminal values are supported scalars or scalar arrays. Nullable
values and nested Maps inside Tuple fields are supported. Tuple arrays used as
Map values also support recursively nested Tuple fields through the 64-level
type-depth bound when the leaves are supported scalars, scalar arrays, or Maps
with supported scalar or scalar-array values. Nested Map chains inside those
recursively nested Tuple fields use the iterative Map reader when their
terminal leaves are supported scalars or scalar arrays. Array-of-Tuple fields
now use a bounded recursive decoder and may contain nested `Array(Tuple(...))`
members through the 64-level type-depth limit, with the existing per-result
cell and text limits still applied. A five-level columnar fixture is verified
against clickhouse-go. Nested Tuple and Map support within these fields remains
subject to the supported leaf shapes described above.
Scalar native
`DateTime`/`DateTime64` text accessors and nested JSON readers load IANA timezone
data and apply daylight-saving rules, using the server Hello timezone when the
type is unqualified. The UTC-specific accessors remain strict, and raw epoch
values remain available through the integer accessors.
Go and Goose Tarantool migrations keep their existing create-if-missing
behavior by default and both expose opt-in `TarantoolReconcileIndexes` helpers
with schema-safety checks for changed, added, and removed secondary indexes.
Existing Go schema-helper APIs for PostgreSQL base
tables, trigger/function setup, table renames and sequence repair, ClickHouse
tables/materialized views, Meilisearch indexes, and Tarantool tables/indexes
already have Goose counterparts. The other adapters expose generic SQL or REST
operations rather than a portable Go schema-migration contract, so
application-specific schema changes remain caller-owned. PostgreSQL has a
Gotro-owned event-loop pool in `D/Pg/PgPool.goose`, adapted from the `pg.pool`
route API. Build one pool per HTTP worker, keep a `pg::Ticket` in each request
state, and call `pg::query` again for `WAKE`, `TIMEOUT`, and `CLOSED` events.
The pool queues requests when every connection is busy, reopens connections
after failures, and closes its sockets when the worker exits. It accepts one
query per route with up to eight parameters, text-format rows, a 64 KiB response
buffer, IP or Unix socket hosts, and hostnames resolved once before the worker
enters its event loop. `pg::pool_tls` adds nonblocking TLS 1.3 with system
roots or a PEM CA and host verification. Its `prefer` mode downgrades only
after explicit SSLRequest refusal; `allow` tries plaintext first and retries
TLS on a startup failure. Both PostgreSQL Goose transports retain their
blocking and asynchronous APIs.
ClickHouse HTTP and native
execution now have bounded `goose-http` lane pools: each lane owns and reuses
its connection, route calls resume through `WAKE`/`TIMEOUT`/`CLOSED` events, and
failed SQL is never replayed. The HTTP pool returns raw status/body and maps
ClickHouse SQL errors; the native pool handles statements without result rows,
while result-bearing calls retain the existing typed `ClickHouseNativeQuery`
API. Both pool APIs and their queue/response limits are documented in
`D/Ch/README.md`. The blocking PostgreSQL adapter supports TLS 1.2 and TLS
1.3 with certificate and hostname verification. The event-loop pool still
uses the TLS 1.3-only `goose-tls` client. Compile probes show that the
`PgTls::feed` wrapper can run with a live `http::Reply`, `PgTls::Conn` fits in
the connection-slot array, and a pool-shaped value plus `PgTls::Config` can be
returned as separate values. A config cannot be stored beside the ordinary
pool's resizable slot array, but a caller-owned root can hold copies of both
values. The remaining integration blocker is a package-root name collision:
both `goose-tls` and `tlsgoose` expose a root `tls.goose` package; Goose
requires the package alias to match that file, so one compiler root cannot
import both sources under distinct aliases. Keep the
pool TLS 1.3-only until an additive dependency arrangement can use `tlsgoose`
without changing existing `goose-tls` imports;
Tarantool's automatic Go interface-value conversion for non-JSON custom values
and its transparent future-based driver API; reflection-based ORM
and struct conversion; automatic Go reflection from `any` to JSON maps/slices;
caller/stack introspection; automatic AES unmarshaling into arbitrary Go
struct destinations;
architecture-specific XXH3 SIMD
paths; custom Go template values and automatic reflection formatting; and
automatic reflection of arbitrary Go values in W2 response traces. Explicit
`X::Any` values are supported by `AddAnyTrace` and
`AddDbChangeAnyValues`; callers can pass `X::AnyToJson` output to
`SetDebugJson`.

`EsPing` performs the explicit Elasticsearch root `GET` and JSON decode used by
Go's `Client.Ping(url).Do`; it normalizes one trailing slash and returns the
HTTP status in the response for the caller to inspect. The Go `Connect1`
constructor also starts the Elasticsearch client's `HEAD` health-check loop.
Goose keeps the HTTP session caller-owned and does not start that background
client lifecycle.
`EsQueryAny` accepts a string-keyed `X::Any` query map, serializes it with
Go-compatible JSON key ordering, and sends each `_id` and compact `_source`
through the same callback behavior as Go `Adapter.QueryRaw`. It rejects
non-map and non-string-key query roots before sending a request. A local peer
checks that a map query produces the same JSON request body as Go's `M.SX`.

`MeiliQueryAny` accepts an `X::Any` map for the dynamic search request and
applies Go's request mutations: a non-empty query replaces `q`, while an empty
query preserves a string `q` or supplies `"q":""`. It supplies
`"hybrid":null` when absent and removes `indexUid` because the index comes
from the URL. The input map is mutated like Go's `SearchRequest`. It rejects
non-map or non-string-key requests, non-string `q` values, and `hybrid` values
that are neither maps nor null. `MeiliUpsertOneAny` accepts a nil array or an
array of string-keyed maps and nil entries, and rejects other roots or element
types. Both typed methods serialize through the existing JSON implementations;
the JSON entry points remain available. `make goose-test-meili-integration`
verifies their request bodies and task polling against a local HTTP peer.

Meilisearch `WaitForTask` stops polling on any status other than `enqueued` or
`processing`, including `failed` and `canceled`; Go's SDK and Goose both return
that task without an adapter error. Callers must inspect the returned task
status and its error details to determine whether the operation succeeded.

Tarantool replays only explicit `0x4001` closed-connection replies; ambiguous
transport operations are not replayed.
Goose templates accept homogeneous maps of strings, `i64`, `u64`, `f64`, or
`bool`, mixed maps of `Z::TemplateValue`, or string-keyed `X::Any` maps. Any
values render through `X::ToS`; null renders as an empty string and compatible
arrays/maps render as JSON. Custom Go values and reflection-driven formatting
still need an application adapter.

The Goose W2 port uses the HTTP/router API in `github.com/kaitk/goose-http`
`v0.5.10`, the same pinned version used by the local WebSocket benchmark. Unlike
the Go generator, W2 route descriptors are declared explicitly in Goose code;
they are not inferred from Go source files. Route handlers are Goose functions
with signature `(req: const http::Request&, body: const u8[:], out: http::Reply,
router: http::Router&)`; they can use `http::param` for matched path values.
The CLI output expects a sibling `<handler>Cli(args: const u8[:][:])` function.
The GraphQL schema output is portable SDL; `GraphqlResolversPath` separately
generates Go HTTP resolver adapters. `NewGraphqlHTTPHandler` provides a Go
JSON-POST endpoint that parses, validates, and executes query and mutation
documents against a schema built with `github.com/gql-go/graphql`. Its required
authorization hook runs before resolver execution, and the request context
reaches resolvers. The endpoint defaults to a 1 MiB body limit and 64 levels of
syntax nesting. Pure Goose applications can generate SDL and route resolvers,
but still need a GraphQL runtime to parse and execute documents.
W2 response traces support typed JSON scalars through `DbTraceValue`:
strings, signed/unsigned integers, finite floats, booleans, and null.
`AddAnyTrace` and `AddDbChangeAnyValues` accept explicit `X::Any` values for
nested maps, arrays, and scalars. They validate and serialize the complete
input before changing the trace, preserve wide integers, and apply Go's default
HTML escaping; MessagePack extensions are rejected. `DbTraceRawJsonValue`
accepts caller-serialized nested JSON objects and arrays and validates and
compacts them. Arbitrary reflected Go values and custom Go types still need an
application serializer. `SetDebugAny` applies the same explicit-`X::Any`
conversion to Fiber's debug payload; `SetDebugJson` remains available when the
caller already has JSON text.

Goose dictionaries require fixed-size key and value types. Use a concrete type
such as `dictionary<const u8[:], i64>` or `dictionary<const u8[:], bool>`;
use `X::Any` when one value must contain heterogeneous data. Gotro's automatic
reflection-based access to arbitrary Go values has no direct equivalent. The JSON map serializers accept valid UTF-8 string
keys and values; integer keys are serialized as decimal object keys. MessagePack
output covers homogeneous primitive arrays and maps with string or `i64` keys
and string, `i64`, boolean, or `f64` values.
`X::FromMsgp` also decodes top-level native typed slices of supported scalar and
string values, plus two-element fixed-array elements, and supports byte slices
encoded as MessagePack binary, string, or numeric arrays. It reuses destination
storage and matches Go's prefix decoding and partial updates on malformed array
elements. Two-element fixed-array destinations are supported: short arrays
preserve the untouched destination tail, overlong arrays fail without mutation,
and a nil root leaves the destination unchanged. Goose slices do not distinguish
a nil slice from an empty slice, so a MessagePack nil root clears the destination
to empty. Direct nested resizable slice types and resizable dictionary values
remain unsupported by the current Goose type system. `X::MsgpNestedSlicesFlatLen<T>`
and `X::FromMsgpNestedSlices` provide a caller-backed decoder for one nested
slice level: the first reports the needed scalar capacity, and the second
replaces the outer rows with fixed-size views into prepared flat storage. Nil
inner rows become empty views, trailing bytes are ignored, and the row array is
validated before it changes. Clear the row views before resizing their backing
storage.
For dictionaries with typed-slice values, `X::MsgpSliceMapFlatLen<K, T>`
validates the map and reports required scalar capacity. `X::FromMsgpSliceMap`
merges entries into a `dictionary<K, const T[:]>` using caller-owned flat
backing and a used-element count. Existing entries are preserved, the last
duplicate key wins, nil map roots clear the map and reset the count, and invalid
input or insufficient storage leave outputs unchanged. String keys and string
slice elements borrow from the MessagePack source, which must stay alive and
unchanged. Do not resize or overwrite backing storage while map entries still
reference it; clear the map before resizing or repurposing that storage. Use
`X::Any` for more general heterogeneous nested values.
`X::ToArr(value, out)` copies a root MessagePack array held by `X::Any` into
the compact `AnyArray` (`A::X`) representation; it clears `out` and returns
false for a non-array or invalid value. The caller-owned output follows Goose's
root-struct ownership rules. `X::ArrToStrArr`, `X::ArrToIntArr`, and `X::ToAF`
convert elements in order with `X::ToS`, `X::ToI`, and `X::ToF`, respectively.
The `M::ToJson`, `M::ToJsonPretty`, and `M::ToMsgp` overloads route dictionaries
with those fixed key/value types to the corresponding typed encoders. Their
string keys and values use `A::AppendJsonString`, matching Go's HTML-sensitive,
Unicode-separator, and invalid UTF-8 replacement rules. Their
`X::Any` overloads accept null or maps whose root keys are all strings, matching
the Go `map[string]any` helpers for explicit dynamic values. The matching
`M::IntoJson`, `M::IntoMsgp`, and `M::IntoJsonPretty` overloads report failures
through a success flag; JSON rejects unsupported nested values, while
MessagePack preserves valid extensions. Float-map JSON accepts every finite
`f64` and returns empty output for NaN or either infinity, matching Go's JSON
marshal failure result. `M::FromJson` merges JSON object fields into an
existing string-keyed map, initializes invalid or null values from an object,
and treats a JSON `null` root as a successful no-op, matching Go's `SX` map
receiver. Invalid JSON and non-object roots return false without mutation.
`M::Pretty(X::Any, separator)` mirrors
`M.SX.Pretty` for explicit dynamic maps: it sorts string keys, formats scalar
values, byte slices, arrays, and nested maps like Go's `%+v`, then appends the
separator after each entry. Nested maps support homogeneous bool, signed
integer, unsigned integer, float, or string keys, sorted within their
MessagePack key type. Mixed key kinds (including float32 with float64),
duplicate encoded keys, and non-scalar key types are rejected because `X::Any`
does not retain enough Go reflection type identity to reproduce `fmt` ordering
for heterogeneous interface-key maps. A null root produces an empty string.
It returns `(text, ok)` and rejects non-map roots and unknown or malformed
MessagePack extensions instead of emitting misleading text. Standard
MessagePack timestamp extensions are formatted like UTC Go `time.Time` values,
with fractional seconds trimmed to their meaningful precision. The dynamic
`M::PrettyFunc(X::Any, separator)` overload visits sorted string root keys and
calls an explicit formatter once for each `X::Any` value, appending the
separator after each entry; its behavior matches the
new Go `SX.PrettyFunc` callback API. Use it as
`M::PrettyFunc(values, "|") { key, value => render_value(key, value) }`.
The `M::Keys(X::Any)` and `M::SortedKeys(X::Any)` overloads return owned
`A::StringList` values with a success flag. They accept null as an empty map,
require a map with string keys, collapse duplicate MessagePack keys, and return
bytewise-sorted unique keys; `Keys` is deterministic where Go's `SX.Keys`
order is unspecified.
`M::Set(X::Any&, key, item)` inserts or replaces a value in an explicit
string-keyed map and returns success. It rejects null/non-map roots, mixed or
non-string keys, and invalid `X::Any` values without changing the map.
Generated struct converters or hand-written
adapters can format record and nullable-pointer values, and callbacks can
implement Stringer-style text. Null roots and empty maps produce empty output;
non-map roots, non-string or duplicate root keys return `ok = false`. Goose
does not infer or reflect custom Go types. `M::GetInt`,
`GetUint`, `GetFloat`,
`GetStr`, and `GetBool` also expose X's scalar conversion rules for dynamic
maps; missing or unsupported values return zero values. `GetStr` preserves the
full unsigned decimal range. Numeric string getters use Go-compatible
`strconv` parsing; unsigned string values use the full `uint64` range before
falling back to float parsing. Integer getters also fall back to float parsing
when integer parsing fails. Binary values return zero from numeric getters,
matching Go's unsupported `[]byte` inputs. Standard MessagePack timestamp
extensions are truthy in `GetBool`, matching Go's nonempty `time.Time.String()`.
`M::GetIntArr` projects
numeric and numeric-string array members to `i64`; integer strings are appended
once by each successful integer and float parse, matching Go. Other values are
skipped, and missing or non-array values produce an empty array. Custom Go
types, pointers, and `fmt.Stringer` behavior cannot be reflected from Goose. For
parsed JSON documents,
`M::JsonTreeGetNode` and `M::JsonTreeGetArrayNode` expose borrowed nested nodes,
and `M::JsonTreeGetMSI`/`MSF`/`MSB`/`MIB` project supported nested maps into
typed dictionaries. Keep the source `S::JsonTree` alive while using borrowed
nodes; incompatible map members are skipped as in the Go getters.

For explicit `X::Any` maps, `M::GetMSI`, `GetMSF`, and `GetMSB` project nested
maps into typed dictionaries and return a success flag for the nested map
shape. They skip incompatible members; string-keyed results use a caller-owned
byte backing buffer that must stay alive while those dictionaries are used.
`GetMSI` accepts signed-integer members and converts string members with
`S::ToI`; `GetMSF` accepts Float64 members, skips preserved Float32 members to
match Go's `map[string]any` projection, and converts string members with
`S::ToF`. Invalid strings remain present with value zero, matching the Go `SX`
getters. `GetMSB` accepts booleans.
`GetMIB` projects boolean values with integer or decimal-string keys; Go
`SX.GetMIB` accepts the same decimal-keyed boolean maps. `GetMSX`
returns a checked nested string-keyed map, with null converted to an empty map.
`GetAX` copies a nested array into a caller-owned packed `X::AnyArray`; null
clears it successfully, while a missing or incompatible value clears it and
returns false.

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

`S::JsonAsStrIntMap`, `JsonAsStrFloatMap`, and `JsonAsStrBoolMap` read typed
primitive-valued objects, with matching `JsonTo...` convenience wrappers.
They validate every value before constructing the result, decode escaped keys,
and use the same caller-owned arena for returned key slices. `JsonAsStrUIntMap`
reads unsigned integer tokens directly from the source to preserve the full
`u64` range; the generic JSON tree still represents integers above `i64` as
`f64`. `JsonTreeNumberTokens` exposes original number lexemes in source order,
so callers can access large integers and decimal spellings exactly. W2's typed
unsigned map binders enforce the destination width but cannot
recover unsigned integer tokens above `i64` from the request parser, so encode
larger identifiers as strings when binding through W2.
The strict integer-array reader rejects fractions, exponents, and values
outside `i64`; float arrays and typed float maps reject values that overflow
`f64`, while preserving finite subnormal values and negative zero like Go.
`JsonTreeAsFloat` returns false if a token cannot be represented as a finite
`f64`. For valid JSON with value-type or numeric-range errors, checked typed
arrays return zero-valued entries and false like Go; malformed syntax returns
an empty array. `JsonAsStrStrMap` keeps Go's partial fields on value-type errors,
but clears malformed-input results and rolls back bytes appended to caller-owned
storage.

`S::MsgpAsStrIntMap`, `MsgpAsStrUIntMap`, `MsgpAsStrFloatMap`, and
`MsgpAsStrBoolMap` decode strict string-keyed maps with those primitive values.
The matching `MsgpTo...` wrappers return an empty map on invalid input. Keys
are validated before they are copied into the caller-owned arena; the float
reader also accepts MessagePack integer values, with the usual `u64` to `f64`
precision limit.

`S::JsonTreeKind` distinguishes missing, null, boolean, integer, fractional or
exponent number, string, array, and object nodes. `JsonTreeCount` returns a
container's child count, `JsonTreeElement` indexes arrays, and `JsonTreeEach`
visits array elements or object values in source order. For object children,
`JsonTreeKey` returns the decoded key. These accessors expose mixed nested JSON
without constructing Go-style interface maps or copying parsed values; the
owning `JsonTree` must remain alive while its nodes or borrowed text are in use.
`JsonTreeToMsgp` encodes a parsed tree recursively, including nested maps,
arrays, nulls, booleans, strings, integers, and floating-point numbers. It keeps
object member order and string keys; integer JSON tokens become MessagePack
integers exactly through signed `i64` and unsigned `u64` ranges, even when the
generic tree node stores a value above `i64` as `f64`; fractional or exponent
tokens become Float64. Integer tokens outside those MessagePack ranges are
rejected. This provides a typed-tree path for dynamic JSON values without Go
reflection; explicit owned dynamic values are provided separately by
`X::AnyFromJson`.

`MsgpTreeToJson` serializes the bounded MessagePack tree in the reverse
direction. It preserves map entry order, writes unsigned integers without
precision loss, formats binary payloads as base64 JSON strings, and handles
nested arrays and maps. It supports string, binary, nil, signed, and unsigned
map keys and rejects other key types, extension values, non-finite floats, and
invalid UTF-8 text rather than producing invalid JSON.

`Z::FromString` and `Z::ParseFile` create template chains; `Z::ParseTemplate`
returns a rebuilt chain with replacement source, and `Z::Reload` returns the
latest chain and a success flag. The chain stores its filename, source, and
compiled spans in one resizable cache buffer, so auto-refresh can replace that
buffer in place while preserving the value-returning API and Goose's frozen
variable-size field rules. Marker keys trim with Go's Unicode whitespace set.
The marker scanner searches 32 bytes from the start of the key, so at most 31
key bytes are recognized; a terminal empty `#{}` marker stays literal, matching
Go's scan boundary. Through normal template rendering, `X::Any` matches Go for
booleans, raw top-level binary, binary values nested in JSON arrays/maps, UTC
timestamps, wide integers, float32 and non-finite floats, and the tested array
and map shapes (including equivalent typed Go slices/maps). Go's runtime also
preserves type metadata for typed nil collections, pointers, custom structs,
and `fmt.Stringer` values. For example, Go renders typed nil `[]any` and
`map[string]any` as `null`, typed nil `map[int64]any` as `{}`, and a nil
interface as an empty string. Goose `Any` has one `Null` tag, so `AnyNull`
matches the nil-interface result but cannot preserve those typed-nil
distinctions inside MessagePack-backed maps. Supporting them requires carrying
collection type metadata in the dynamic representation. Pointers, custom
structs, and `fmt.Stringer` values likewise need explicit adapters because
Goose has no Go-style runtime reflection. MessagePack timestamps carry only an
instant and nanoseconds, not Go's location name or monotonic reading.
In-memory chains reload as themselves. File-backed chains with auto-refresh
enabled compare the file mtime on every render and read/reparse only when it
changes. Go does this through `os.Stat`; Goose uses a small `Z/zmtime.c` sidecar
because its standard `os` API does not yet expose file timestamps. Parsed
literal/key spans are cached and reused across renders. `print_debug` reports
missing and unused parameter names through `L::Print`. The benchmark setup is
outside the timed loop, uses the same 32 markers, one-character values, and
65-byte output, and compares the same three modes shown in the table above.
Goose's JIT runner does not report allocations. These are local measurements,
not general performance guarantees.

`A::StringList` stores length-prefixed UTF-8 byte strings in one growable byte
buffer because Goose does not allow nested growable arrays. The Go APIs and
their behavior remain available in the original packages.

Coverage is intentionally recorded here as it grows. A package appearing in
the table means only the listed surface has been ported and tested, not that
every exported Go symbol in that package has a Goose equivalent.

`D/Pg` also provides `GenInsert`, `GenUpdateWhere`, and `GenUpdateId` query
builders over typed dictionaries. They sort field names so the SQL and returned
typed value array have deterministic matching order. `GenUpdateWhereStrings`
and `GenUpdateIdStrings` preserve Go's rule that an empty `unique_id` string is
omitted from updates. Table names, field names, and where clauses are inserted
as trusted SQL fragments; bound values remain outside the SQL text. The typed
API cannot combine unlike value types into Go's `[]any` parameter slice.

`Pg::QIntArr` and `Pg::QStrArr` collect the first column from each
row into owned typed storage, with overloads for parameterized queries. A NULL
cell keeps its row position as zero or an empty string and makes the validity
result false; an empty result set succeeds with an empty array. Driver errors
remain separately available in the returned error list.
`Pg::QTsv` writes a caller-supplied header verbatim, then appends each row as
PostgreSQL text values separated by tabs, including a trailing tab per row.
NULL cells become empty fields, and driver errors are returned alongside any
header or rows already collected. `Pg::QTsvChecked` is the Go-name alias with
SQL-only and `pg::Params` forms; it preserves partial output and the error list.
`Pg::QFirstStrArr` is the typed text projection of Go's `QFirstArray`; it
returns the first row in an owned `A::StringList`, with separate found, row
validity, and query-error results. NULL fields become empty strings and mark
the row invalid. Go now also exposes `QFirstStrArrChecked` on `RDBMS` and `Tx`
with the same `(values, found, valid, error)` contract; this reports row
presence separately from the empty array returned by `QFirstArrayChecked`.
Goose provides owned JSON trees for dynamic result shapes and also provides
`X::Any` projection variants for callers that want the shared tagged dynamic
value API. The matching Go dynamic helpers use the same PostgreSQL JSON
projection and decode into Go maps and slices; Go represents JSON numbers as
`json.Number` to preserve precision. Goose `AnyFromJsonExact` stores values in
the integer kinds when the JSON token fits signed or unsigned 64-bit range and
preserves decimal/exponent tokens and larger integers as `AnyKindJsonNumber`.
`AnyAsJsonNumber` returns that spelling exactly; `ToF` and the other numeric
conversions remain available. Goose exposes the Go `QArrayChecked`,
`QFirstArrayChecked`, `QFirstMapChecked`, `QMapArrayChecked`,
`QStrIdxArrMapChecked`, `QStrShiftArrMapChecked`, `QStrArrMapChecked`, and
`QStrMapMapChecked` names over caller-owned `X::Any` outputs, with and without
`pg::Params`. Its boolean and `pg::Error[]` report validity and query failures;
the output parameter keeps dynamic-value ownership explicit. Go's checked
projection variants return `(value, valid, error)`; its panic-based methods
remain. `Pg::QArrayTree` and
`Pg::QFirstArrayTree` return all rows or the first row as arrays in SELECT
column order. `Pg::QStrIdxArrMapTree` indexes full row arrays by a zero-based
result-column position. `Pg::QStrShiftArrMapTree` and its Go-name alias
`Pg::QStrArrMapTree` index by the first result column and return the remaining
values as arrays. The conversion preserves SELECT column order, nested JSON,
and SQL NULL. `Pg::QMapArrayTree`, `Pg::QFirstMapTree`, and
`Pg::QStrMapMapTree` cover the other Go dynamic query shapes. Their `Any`
counterparts include all-row, first-row, keyed-map, and key-indexed array
projections, parameterized forms, plus cached variants with default or explicit
TTL. `Pg::Query` is the typed callback path for custom row processing;
`Pg::QTsv` and its Go-name alias `Pg::QTsvChecked` are available for text
export.
`Pg::QJsonIntArr` reads a JSON array from the first column of the first row and
applies Go's `X.ToI` conversions to its scalar members. It returns copied
integer values, a validity flag, and driver errors; missing rows, NULL, and
malformed or non-array JSON return an empty result with `false`.
`Pg::QIntStr`, `Pg::QStrInt`, and `Pg::QStrStr` read two columns from the first
row, with parameterized overloads. They copy text values before the driver row
buffer expires and report `false` for missing rows, NULL values, or invalid
integer conversions.
`Pg::QIntCountMap` and `Pg::QStrCountMap` count repeated values from a single
column across all rows. They have SQL-only and parameterized overloads, return
explicit validity and query errors, and retain Go's zero-value count key when
a row is NULL or invalid. `QStrCountMap` writes copied keys into caller-owned
storage, which must outlive the returned map.
`Pg::QIntBoolMap` and `Pg::QStrBoolMap` build typed sets from a one-column
query with the same validity and storage rules.
`Pg::QIntIntMap`, `Pg::QIntStrMap`, `Pg::QStrStrMap`, and `Pg::QStrIntMap`
read two-column maps across all rows, with duplicate keys taking the last
value like Go. String keys or values are copied into caller-owned storage.
`Pg::QCount` counts rows from a query, while `Pg::QId`, `Pg::QExists`, and
`Pg::QUniq` provide typed ID/unique-ID lookups; values use bound parameters and
table names remain trusted SQL identifiers. `Pg::TableExists` and
`Pg::ViewExists` query the corresponding `information_schema` views using
bound names and return an explicit found flag plus driver errors.
`Pg::FixSerialSequence` resets a trusted `<table>_id_seq` to `MAX(id)+1` in a
transaction and returns driver errors instead of using Go's panic/log side
effects.
`Pg::DoForcedInsert` inserts a homogeneous typed dictionary and overwrites
`created_by` with the actor. `Pg::DoInsertStrings` checks `unique_id` first and
returns without inserting when the row already exists; a missing key still
attempts the insert. `Pg::DoUpdate` ports the typed update-by-ID path and
always overwrites `updated_by` with the actor; `Pg::DoUpdateStrings` also
resolves a missing ID through `unique_id`, then updates that field along with
the other supplied values. `Pg::DoUpsertById` updates an existing positive ID,
inserts a missing positive ID explicitly, or lets PostgreSQL allocate an ID
for a non-positive value. `Pg::DoUpsertStrings` selects by positive ID first,
then by the string map's `unique_id`, and inserts when neither identifies a
row. These methods return an ID/success result and PostgreSQL errors instead
of panicking; callers retain transaction ownership.

`Pg::DoForcedInsertAny`, `Pg::DoInsertAny`, `Pg::DoUpdateAny`, and
`Pg::DoUpsertAny` accept a string-keyed `X::Any` map, closing the mixed-value
`M.SX` CRUD gap. They bind supported null, boolean, signed/unsigned integer,
float, string, binary, array, and map values through `ParamAny`; nested arrays
and maps are JSON text and need JSON/JSONB column context. Insert operations
replace `created_by`, and updates replace `updated_by`, with the supplied
actor. Insert checks a string `unique_id`; update resolves a missing ID by
string `unique_id` and omits an empty `unique_id` assignment; upsert selects a
positive signed-range integer ID first and then `unique_id`. Missing positive
IDs are inserted explicitly, while an absent/non-positive ID uses the table
sequence. A null map is treated as empty. Non-string or duplicate keys,
invalid values, and unsupported MessagePack extensions fail before database
access; query and write errors are returned in `pg::Error[]`. The encoded
MessagePack map cannot retain whether a positive integer originated as Go's
`int64` or `uint64`, so upsert accepts values convertible to signed `i64` for
that key. All four methods return explicit success/error results and leave
transaction ownership to the caller. `Pg::DoDelete`, `Pg::DoRestore`, and
`Pg::DoWipeUnwipe` port the
transaction soft-delete helpers with bound values and explicit affected-row/
error results; the caller owns transaction boundaries, and
non-delete/restore actions issue no SQL.
`Pg::QBaseJSONById` and `Pg::QBaseJSONByUnique` return owned JSONB text with
the matching ID/unique ID and deletion flag; parse the text with
`S::JsonParseTree` for typed field access. `Pg::DoBaseJSONSave` upserts that
serialized payload and uses an explicit `has_unique_id` flag to preserve the
Go `sql.NullString.Valid` distinction. All query values remain bound, and
table names are trusted SQL identifiers.
`Pg::InitTrigger` installs the shared `timestamp_changer` PL/pgSQL audit
function in a transaction using the Go implementation's trigger logic.
`Pg::InitFunctions` installs the trigger plus the shared JSON, date, string,
distance, email, and numeric SQL helpers. The nine helpers execute as separate
prepared statements inside one transaction; `Pg::InitFunctionsStatements`
exposes them for inspection.
`Pg::CreateBaseTable` creates the standard JSONB record and audit-log tables,
ensures their indexes and update trigger, and rolls back on driver errors. An
empty users-table argument defaults to `users`; install the shared trigger
function first. `Pg::CreateBaseTableStatements` exposes the two table DDL
statements for inspection.
`Pg::RenameBaseTable` also performs the five related table, trigger, and
sequence renames transactionally; it rolls back when a DDL statement fails.
`Pg::RenameBaseTableStatements` exposes the matching SQL statement list for
inspection and deterministic tests.

`D/Pg` additionally exposes checked `Pg::Int64` and `Pg::Uint64` readers for
PostgreSQL text-format numeric columns, `Pg::ParamUint64` for exact decimal-text
binding, `Pg::ParamBytes` for binary values encoded with PostgreSQL's BYTEA hex
format, and `Pg::ParamAny` for appending supported `X::Any` values to a
`pg::Params` list. It maps null, booleans, signed and unsigned integers, floats,
strings, and binary values to the driver's text binds; arrays and maps are
serialized as JSON text and need a compatible JSON/JSONB placeholder context;
standard MessagePack timestamp extensions bind as UTC timestamp text preserving
nanoseconds; PostgreSQL timestamp columns store microsecond precision. Their
canonical instant representation does not retain a Go location, so binding to
`timestamp without time zone` uses UTC wall time.
Other extensions and invalid values are rejected without changing the
parameter list. Map keys follow `X::AnyToJson`'s conversion rules.
`Pg::DateUnix` reads ISO date text. `Pg::TextArray` decodes
one-dimensional text arrays into an owned packed value with nullable string
element accessors; `Pg::Int64Array` and `Pg::Uint64Array` validate and convert
every element, rejecting NULL, malformed values, and overflow. `Pg::Float64Array`
accepts PostgreSQL finite, `NaN`, and infinity spellings; `Pg::BoolArray`
accepts PostgreSQL's standard true/false spellings. Both reject NULL elements
and invalid values. Nested arrays and explicit dimension bounds are not
supported. The numeric readers report
`false` for `NULL`, malformed, or out-of-range values; the unsigned reader
also rejects negatives. `DateUnix` returns UTC midnight and supports four-digit
AD dates; use `Pg::Text` for other date representations. Bound values need a
compatible SQL type context. The local protocol-peer test covers signed and
unsigned limits, overflow, `NULL`, a maximum-`u64` round trip, leap-day parsing,
and malformed dates. Go now matches Goose's `PgNumeric` representation for
finite values using arbitrary-width coefficient text and decimal scale, with
explicit tags for `NaN` and signed infinities. Go's `NumericText` parser
matches Goose `Pg::NumericText`; Goose `Pg::QNumericChecked(adapter, sql[, params])`
reads the first column of the first row through the adapter, accepts `pg::Params`,
and can run inside a caller-owned transaction. Go `RDBMS.QNumericChecked` and
`Tx.QNumericChecked` expose the same exact-value/found/error contract without
converting the number to `float64`. Pooling has
two Gotro Goose paths: `Pg::Adapter` owns one blocking connection, and
`D/Pg/PgPool.goose` extends the `pg` namespace with a per-worker event-loop pool
for HTTP routes (see `D/Pg/README.md`). The pool's request `Ticket` lives in
event state; call `pg::query` at each event and return from the handler on
`pg::WAITS`. It supports one query per route, up to eight parameters, text rows,
64 KiB responses, and TLS 1.3 with verified IP hosts; the event loop does not
resolve DNS names. Go's `D/Pg/Pgx_adapter.go` separately wraps the
concurrency-safe `pgxpool.Pool` with `NewPool`, `WrapPool`, `Connect1`, and a
caller-provided `Reconnect` function. Goose exposes no matching synchronous
pool wrapper: its thread programs have private mutable state, while
`Pg::Adapter` owns one blocking connection and `PgPool.goose` owns a per-worker
event-loop pool with request tickets. Reopen a blocking Goose adapter by
calling `Pg::Connect` with its URL and timeout. The different ownership and
event models are a Goose runtime boundary; the supported paths are documented
in `D/Pg/README.md`. The Go PostgreSQL package provides
base-table creation, trigger/function setup, rename, and sequence-repair helpers;
Goose ports those operations. It has no PostgreSQL ORM source generator or
general schema migration engine to port. Goose has explicit ports for
`FieldModel`/`TableModel` metadata and the portable `QueryParams` SQL/search
path, using caller-owned `X::AnyArray`, `X::Any`, and `S::JsonTree` adapters.
The Go `Pg.Row` lifecycle now has an explicit Goose counterpart using owned
`X::Any` data/request/result maps and `Pg::Adapter`; Go request-model pointers,
callbacks, and global configuration remain caller-owned. `RowPermanentErase`
provides the explicit irreversible-delete operation, binding the row ID and
returning the affected count and adapter errors. The PostgreSQL integration
suite uses local protocol peers; it does not replace validation against a live
PostgreSQL server.
