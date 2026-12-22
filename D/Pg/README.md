# PostgreSQL support in Goose

Go's exported PostgreSQL SQL-literal aliases `Z`, `ZZ`, `ZJ`, `ZI`, `ZLIKE`,
`ZJLIKE`, and `ZS` are available as Goose functions in `Pg`. `ZJ` delegates to
`S::ZJJ`, matching Go's double-quoted JSON helper, and `ZJLIKE` preserves double
quotes the way `S::ZJLIKE` does. These are legacy literal-formatting helpers,
not substitutes for parameterized queries.

`Pg::Adapter` is the blocking, single-connection interface. For asynchronous
Goose HTTP handlers, `D/Pg/PgPool.goose` is Gotro's local event-loop pool. It
preserves the `pg.pool` ticket/query API from `goose-postgres` v0.0.10 while
adding nonblocking TLS; the third-party checkout remains unchanged. Each HTTP
worker owns its pool. Keep one `pg::Ticket` in each request's state and call
`pg::query` for every event; it returns `pg::WAITS` while that exchange waits
and resumes it on `WAKE`.

Go's `D/Pg/Pgx_adapter.go` is a separate wrapper around `pgxpool.Pool`:
`NewPool`, `WrapPool`, and `Connect1` expose the Go driver's concurrency-safe
pool and its configuration/lifecycle. Goose has no signature-compatible
counterpart. Its thread programs do not share mutable memory, so a pool value
cannot be shared across workers with `pgxpool` semantics. `Pg::Adapter` is for
one blocking connection owned by its caller; `PgPool.goose` is an event-driven
pool owned by one HTTP worker, with per-request tickets and explicit wake,
timeout, and close events. Call `Pg::Connect` again with the caller's URL to
reopen a blocking adapter. Do not treat either Goose API as a drop-in wrapper
for Go's `NewPool`, `WrapPool`, `Connect1`, or `Reconnect` field.

Goose adapters disable query timing logs by default. Call
`Pg::SetDebug(adapter, true)` to log successful `Pg::Query` calls that take at
least 100 ms, matching Go's default `Pg.DEBUG`/`RDBMS.QAll` threshold for that
adapter. `Pg::DebugEnabled` reads the setting. Each caller-owned adapter keeps
its own setting, so this works without mutable module-global state.
For cache operations, Go exposes `cache.SetDebug(true)` and Goose exposes
`RamCache::SetDebug(cache, true)`. Both log successful writes, reads, misses,
observed expiry, and deletion events with keys but without cached values. The
setting is scoped to one cache and survives `ClearAll` until explicitly changed;
Goose also retains it across `Init`.

`Pg::ParamInt64Array`, `ParamInt32Array`, `ParamFloat64Array`,
`ParamFloat32Array`, `ParamBoolArray`, `ParamStringArray`, and `ParamBytesArray`
bind one-dimensional PostgreSQL arrays using text encodings compatible with
Go's `lib/pq` array parameters. Cast placeholders to the desired PostgreSQL
array type in SQL. Empty slices encode as `{}`; bind `pg::NULL` explicitly for
SQL NULL. Text values are quoted and escaped, and byte arrays use PostgreSQL's
hex bytea form.

Go `RDBMS.CQ*` and `CTQ*` query caches use the same bucket-and-key namespace as
Goose, with type-specific keys for collections and custom-TTL results. SQL text
is not part of the cache key, so a key must keep referring to the same query
within its bucket. The Go `CQIntChecked`, `CQFloatChecked`, `CQBoolChecked`, and
`CQStrChecked` methods return `(value, found, error)`; `CTQ*Checked` adds an
explicit TTL. Goose exposes the matching `CQ*Checked` and `CTQ*Checked` names
as aliases over its existing `CQ*`/`CTQ*` functions, returning
`(value, found, pg::Error[])`. Those checked methods cache successful no-row
results with `found=false`, avoid caching query errors, and bypass cache reads
and writes when the custom TTL is nonpositive. `DeleteCachedQuery(bucket, key)` removes that
bucket's entries, while the older `RamDel_ByQuery(key, query)` removes matching
entries across buckets. Goose's `Pg::DeleteCachedQueriesByKey(cache, key)`
matches that cross-bucket behavior, including the literal unscoped key, and
returns the number of removed entries. Go uses a process-wide cache with a
three-second default; Goose uses the caller-owned `RamCache::Cache` and its
configured TTL.

Go's `CQIntArrChecked`, `CQStrArrChecked`, `CQStrStrMapChecked`, and
`CQIntStrMapChecked` expose validity and query errors for typed collection
caches. `CTQ*Checked` variants accept an explicit TTL. Goose exposes the same
names and result shapes, returning `pg::Error[]`; its string-map methods take
caller-owned text storage. Both cache the collection and its validity after a
successful query, skip caching query errors, and bypass custom-TTL cache reads
and writes for nonpositive TTLs.

Go `RDBMS` and `Tx` both expose checked scalar readers `QStrChecked`,
`QIntChecked`, `QFloatChecked`, and `QBoolChecked`. They return
`(value, found, error)` with the same conversion rules as Goose's PostgreSQL
scalar helpers, and retain a valid first-row value when a later row read
returns an error; the legacy panic-based methods remain available. Goose also
exposes these exact `Pg::Q*Checked` names as aliases over its existing scalar
helpers, including the parameterized overloads.

`PgNumeric` and `NumericText` preserve PostgreSQL `NUMERIC` values without
converting them to floating point: finite values retain an arbitrary-width
decimal coefficient and scale, while `NaN` and signed infinities have explicit
kind tags. Go `RDBMS.QNumericChecked` and `Tx.QNumericChecked`, and Goose
`Pg::QNumericChecked(adapter, sql[, params])`, read the first column of the
first row without losing precision. The Goose helper accepts `pg::Params` and
can run inside a caller-owned transaction. Both report missing rows, SQL NULL,
and malformed numeric text as `found=false`, with query errors returned
separately.

Go `RDBMS` and `Tx` expose checked counterparts for Goose's `QIntArr`,
`QStrArr`, and `QJsonIntArr`: `QIntArrChecked`, `QStrArrChecked`, and
`QJsonIntArrChecked`. They return `(values, valid, error)`, preserve partial
results when a later row read fails, and leave the legacy Go methods intact.
The JSON reader returns exact signed 64-bit JSON integers and reports a valid
empty array separately from a missing row, SQL NULL, malformed JSON, or a
non-array value. Goose exposes the same `Pg::QIntArrChecked`,
`QStrArrChecked`, and `QJsonIntArrChecked` names as aliases, including
parameterized overloads.
`QFirstStrArrChecked` also matches Goose's typed `QFirstStrArr` projection on
both `RDBMS` and `Tx`, returning `(values, found, valid, error)` for the first
row in PostgreSQL text form. It keeps NULL positions as empty strings and
distinguishes no row from an empty row result, which the dynamic
`QFirstArrayChecked` does not report separately. Goose also exposes the exact
`Pg::QFirstStrArrChecked` alias with and without `pg::Params`.
Checked pair readers `QIntStrChecked`, `QStrIntChecked`, and `QStrStrChecked`
also match Goose's first-row validity and error results on both `RDBMS` and
`Tx`; the existing panic-based Go methods remain available. Goose exposes the
same exact `Pg::*Checked` names, with and without `pg::Params`.
Checked count/set readers `QIntCountMapChecked`, `QStrCountMapChecked`,
`QIntBoolMapChecked`, and `QStrBoolMapChecked` return partial maps, validity,
and query errors on both `RDBMS` and `Tx`.
Goose exposes the same exact `Pg::*Checked` names; its string-keyed variants
take caller-owned key storage so returned map keys remain valid.
Checked two-column map readers `QIntIntMapChecked`, `QIntStrMapChecked`,
`QStrIntMapChecked`, and `QStrStrMapChecked` also cover both `RDBMS` and `Tx`.
They return partial maps with validity and query errors, keep the last value
for duplicate keys, and preserve Goose's zero-value entries for invalid rows.
Goose exposes the same exact names with and without `pg::Params`; readers that
return string keys or values take caller-owned storage that must outlive them.
Checked and legacy direct string readers use PostgreSQL's text representation
for booleans (`t` and `f`), matching Goose instead of Go's generic `true` and
`false` strings. Legacy pair methods retain their signatures and now return
zeroed pairs for NULL or invalid rows like Goose.

The dynamic PostgreSQL projections `QArray`, `QFirstArray`, `QFirstMap`,
`QMapArray`, `QStrIdxArrMap`, `QStrShiftArrMap`, `QStrArrMap`, and
`QStrMapMap` now use the same `row_to_json`/`to_jsonb` projection as Goose's
JSON-tree helpers. Nested JSON and arrays, booleans, numbers, and SQL NULL stay
typed instead of being flattened to driver text. Go decodes JSON numbers as
`json.Number` to preserve large integer precision. Duplicate map keys keep the
last row in query order, matching Goose. This intentionally changes the
dynamic helper values that callers previously received as PostgreSQL text;
the public method signatures remain unchanged. `QTsv` remains a text export.
Go `RDBMS.QTsv` and `Tx.QTsv` emit PostgreSQL boolean text (`t`/`f`), empty
fields for SQL NULL, and a trailing tab after every field. Their checked
counterparts return partial header/row output with query, scan, iteration, or
close errors. Goose exposes the exact `Pg::QTsvChecked` name with and without
`pg::Params`, returning its growable byte output and `pg::Error[]`.

Goose also exposes owned `X::Any` variants: `QMapArrayAny`, `QArrayAny`,
`QFirstArrayAny`, `QFirstMapAny`, `QStrMapMapAny`, `QStrIdxArrMapAny`,
`QStrShiftArrMapAny`, and `QStrArrMapAny`, with parameterized overloads.
`CQMapArrayAny`, `CQFirstMapAny`, and `CQStrMapMapAny` provide caller-owned
cache variants; `CTQ*Any` adds a caller-selected TTL. Their Go-named checked
aliases are `CQMapArrayChecked`, `CQFirstMapChecked`, `CQStrMapMapChecked`,
`CTQMapArrayChecked`, `CTQFirstMapChecked`, and `CTQStrMapMapChecked`.
Go's `RDBMS` now exposes matching checked cached methods with Go dynamic-map
results and `(value, valid, error)` returns. Both implementations cache valid
results only; invalid projections and query errors are retried, and a
nonpositive custom TTL bypasses cache access.
Dynamic Any results retain
nested values, SQL NULL, and large-integer precision. `AnyFromJsonExact` stores
JSON integers in the signed or unsigned integer kinds when they fit, and keeps
decimal/exponent numbers and integers outside 64-bit range as
`AnyKindJsonNumber`; `AnyAsJsonNumber` reads those tokens without rounding.
Ordinary numeric conversions remain available through `ToI`, `ToU`, and `ToF`.
The same projection builders power the Go dynamic query helpers on both
`RDBMS` and `Tx`; cached Go helpers delegate to these projections too.

Checked variants `QArrayChecked`, `QFirstArrayChecked`, `QFirstMapChecked`,
`QMapArrayChecked`, `QStrIdxArrMapChecked`, `QStrShiftArrMapChecked`,
`QStrArrMapChecked`, and `QStrMapMapChecked` return `(value, valid, error)`.
They report database failures as errors and malformed or unexpected JSON
shapes as `valid=false` with no error. Goose exposes the same exact names over
caller-owned `X::Any` output, with and without `pg::Params`; its boolean and
`pg::Error[]` report validity and query failures.
`Tx` exposes the same checked projection shapes as `RDBMS`, including first-row
map/array, all-row array/map, and keyed map/array results. The original
panic-based methods remain available.

Go `RDBMS` and `Tx` also provide checked metadata queries corresponding to
Goose's `Pg::QCount`, `Pg::QId`, `Pg::QExists`, and `Pg::QUniq`:
`QCountChecked`, `QIdChecked`, `QExistsChecked`, and `QUniqChecked` return
`(value, found, error)`. The checked ID lookups bind IDs and unique IDs as
parameters; table names remain trusted SQL identifiers. Existing panic-based
methods keep their signatures and delegate to the checked implementations.
`QCountChecked` is available on `Tx` as well as `RDBMS`.
Goose exposes `Pg::QCountChecked`, `QIdChecked`, `QExistsChecked`, and
`QUniqChecked` as aliases over its matching found/error helpers.
The transaction API now also has the legacy `QBool(query, params...)` and
`QCount(query)` helpers, matching the existing `RDBMS` and Goose query APIs.

`Pg::DoForcedInsertAny`, `Pg::DoInsertAny`, `Pg::DoUpdateAny`, and
`Pg::DoUpsertAny` accept a string-keyed `X::Any` map, closing the mixed-value
`M.SX` CRUD gap. They bind supported null, boolean, signed/unsigned integer,
float, string, binary, array, map, and standard MessagePack timestamp values
through `ParamAny`. Timestamps bind as UTC text preserving nanoseconds;
PostgreSQL stores timestamp columns to microsecond precision. Nested arrays and
maps are JSON text and need JSON/JSONB column context. A MessagePack timestamp
stores an instant rather than Go's original location, so binding to
`timestamp without time zone` uses that instant's UTC wall time. Insert
operations replace `created_by`, and updates replace `updated_by`, with the
supplied actor. Insert checks a string `unique_id`; update resolves a missing ID by
string `unique_id` and omits an empty `unique_id` assignment; upsert selects a
positive signed-range integer ID first and then `unique_id`. Missing positive
IDs are inserted explicitly, while an absent/non-positive ID uses the table
sequence. A null map is treated as empty. Non-string or duplicate keys,
invalid values, and unsupported MessagePack extensions fail before database
access; query and write errors are returned in `pg::Error[]`. The encoded
MessagePack map cannot retain whether a positive integer originated as Go's
`int64` or `uint64`, so upsert accepts values convertible to signed `i64` for
that key. All four methods return explicit success/error results and leave
transaction ownership to the caller.

Goose's `Pg::Base` record replaces Go's reflection-mapped `Pg.Base` with
explicit `Pg::BaseInit`, `Pg::QBaseById`, and `Pg::QBaseByUnique` calls. These
loaders return separate `found` and `valid` flags plus database errors.
Nullable timestamps use Unix microseconds with a neighboring `...Valid` flag;
nullable IDs and `unique_id` use the same explicit validity pattern. `XData`
stores the JSON object as `X::Any`; use `BaseDataToMap`, `BaseMapToData`,
`BaseGet*`, and `BaseSetVal` for JSON payload access. `BaseGetMSX` and
`BaseGetArr` preserve Go's `Base.GetMSX` and `Base.GetArr` names; both return
owned `X::Any` containers. `BaseGetMap` and `BaseGetArray` remain aliases.
Then use `BaseSave`, `BaseDelete`, or `BaseRestore` for persistence. Table
names are trusted SQL identifiers, as with the other `Pg` table helpers.
`Pg::DoDelete2` and
`Pg::DoRestore2` provide the Go callback-policy variants: an empty callback
message allows the write, while a nonempty message is added to the supplied
Ajax map and blocks it.

Go `RDBMS` and `Tx` now also expose `QBaseChecked` and `QBaseUniqChecked`.
They return `(Base, found, valid, error)`, select the same 13 Base columns,
bind ID/unique-ID values, and distinguish a missing row from invalid row data.
Invalid or non-object JSON produces an empty `XData` map and `valid=false`;
query and scan failures are returned as errors. Nonpositive IDs and empty
unique IDs are valid missing lookups without a query. The legacy `QBase` and
`QBaseUniq` methods retain their signatures and panic on database/scan errors,
delegating through the checked transaction readers. Goose exposes the same
`Pg::QBaseChecked` and `Pg::QBaseUniqChecked` names with a caller-owned `Base`
output and its `(found, valid, pg::Error[])` result.

`Pg::JsonRow(adapter, table, id) { base => ... }` ports Go's
`RDBMS.JsonRow`. Its callback receives the loaded `Pg::Base` (also when the
lookup finds no row) and returns an empty string on success or an error message.
On success the response is the row's `XData` map, including callback changes,
with `unique_id` and `is_deleted` added. A callback error returns a W2 Ajax
error map. The function also returns `found`, `valid`, and `pg::Error[]`
separately so callers can distinguish a missing row, invalid row data, and an
adapter failure without turning database errors into response messages.

`Pg::Row` in `PostgreSQL_row.goose` provides the higher-level record lifecycle
with explicit inputs: caller-owned `X::Any` maps hold data, non-data columns,
posted fields, and Ajax results. Initialize through `RowInit` or `RowInitEmpty`,
use its `RowSet*`/`RowGet*` field helpers, then call `RowLoadById` or
`RowLoadByUnique`, `RowInsert`, `RowUpdate`, `RowUpsert`, `RowIndate`,
`RowDelete`, `RowRestore`, or `RowPermanentErase`. Database methods return
status and `pg::Error[]`; callers retain transaction and request ownership.
SQL nulls supplied in the initialized non-data map remain bound as SQL `NULL`
for row writes; `RowSetNonDataVal` continues to ignore null values like Go's
setter.
`RowSetIntlPhone` matches Go's trimmed `+xx xxxxxx` validation and reports
invalid nonempty input through the Ajax map without changing the stored value.
`RowSetUserEmails` takes an explicit office-mail suffix and trusted table name,
categorizes addresses, and uses bound values for uniqueness checks. Table and
non-data column names are trusted SQL identifiers. Go's `W.RequestModel`,
`W.Posts`, `W.Ajax`, callback logging and global office-mail configuration are
not implicitly ported. `RowPermanentErase` is an explicit irreversible delete
that returns the affected-row count and `pg::Error[]`; it does nothing for
nonpositive row IDs.

`Pg::FieldModel` and `Pg::TableModel` provide the portable part of Go's
PostgreSQL query metadata: typed SQL column expressions, SELECT and no-join
lists, table query composition, form/grid metadata, and field lookup. Goose
keeps the packed field list in a separate caller-owned `X::AnyArray` because
Goose does not allow one root array owner to be nested inside another record.
Add fields with `TableModelAppendField`; SELECT cache entries belong to the
`TableModel` instance and are invalidated by the append/set helpers. Form and
grid results are also returned through caller-owned `X::AnyArray` output
arguments. `Pg::QueryParams` ports the portable search path through
`QueryParamsInitDefault`, `QueryParamsPrepareSearch`, `QueryParamsCountSQL`,
`QueryParamsDataSQL`, and `QueryParamsSearch`. Pass filters as a string-keyed
`X::Any` map, order entries as a caller-owned `X::AnyArray` of strings, the
model plus its field array separately, and rows as a caller-owned
`S::JsonTree`. `QueryParamsSearch` prepares filters and ordering, executes the
count and page queries, corrects the offset, and returns the page as a JSON
array of row objects. `QueryParamsFromPostFields` adapts the owned map returned
by `W2Http::RequestPostFields` into term/offset/limit plus separate filter and
order values. `QueryParamsToMSX` and `QueryParamsToAjax` are Go-named aliases
over `QueryParamsToAnyMap`; each writes rows, count, offset, and limit to an
existing `X::Any` map, preserving unrelated entries and refreshing form/grid
metadata only for default queries. Goose takes the row array and model field
array separately because they cannot be nested in `QueryParams`.

```goose
import X from "../../X";
import Pg from ".";
import .PostgreSQL_model;

var model = Pg::TableModel { .. };
var fields: X::AnyArray = X::AnyArray { .. };
Pg::TableModelInit(model, "users", "", "");
var name = Pg::FieldModel { Key: "name", Type: "text", .. };
Pg::TableModelAppendField(model, fields, name);
let select_sql = Pg::TableModelSelect(model, fields);
```

```goose
var params = pg::Params { .. };
Pg::ParamInt64Array(params, ids);
let row_count, errors = Pg::Query(adapter, "SELECT unnest($1::bigint[])", params) { row =>
    // Read each returned bigint from row.
};
```

```goose
import http from "github.com/kaitk/goose-http@v0.5.16";
import pg from "github.com/kaitk/goose-postgres@v0.0.10";
import tls from "github.com/kaitk/goose-tls@v0.0.6";
import .PgPool;

struct RequestState {
    ticket: pg::Ticket = pg::Ticket { .. },
}

fn query_route(ev: http::Event, st: RequestState&, out: http::Reply, db: pg::Pool&) {
    var value: i64 = 0;
    let rows = pg::query(db, st.ticket, out, ev.kind, ev.data, 5000, "SELECT $1::bigint", 42) { row =>
        value = pg::int(row, 0);
    };
    if rows == pg::WAITS { return; }
    if rows == pg::FAILS {
        http::respond(out, 503, "text/plain", db.reason);
        return;
    }
    var body: u8[>..] = [];
    format(body, value);
    http::respond(out, 200, "text/plain", body);
}

thread_fn worker(cfg: http::Config, db_cfg: pg::Config) {
    var db = pg::pool(db_cfg, 4); // plaintext; size is per worker
    // For TLS, use:
    // var db = pg::pool_tls(db_cfg, 4, "require", "/etc/ssl/certs/postgres.pem");
    let err = http::serve(cfg, RequestState { .. }) { ev, st, out =>
        query_route(ev, st, out, db);
    };
    pg::close(db);
    http::report(err);
}
```

`pool_tls(cfg, size, mode, ca_path)` accepts `disable`, `prefer`, `allow`,
`require`, `verify-ca`, and `verify-full`. TLS verifies the certificate chain
and host using system roots, or a PEM CA bundle read from `ca_path`. `prefer`
tries TLS first and falls back to plaintext only when the server explicitly
answers `N` to PostgreSQL's SSLRequest. `allow` tries plaintext first and
retries with a fresh TLS connection if PostgreSQL startup fails. TLS handshake
or certificate failures never downgrade. The TLS modes use the original
`pg::Config` host as the verification name. When `pool` or `pool_tls`
constructs a worker pool, it resolves DNS names once before the worker enters
the HTTP event loop. Each later socket connection is nonblocking and tries
those resolved addresses in order. The worker keeps that address set for its
lifetime; restart the worker to pick up DNS changes. IP literals and Unix
socket paths keep their existing direct-connect behavior.
The blocking `Pg::Adapter` offers TLS 1.3 and TLS 1.2, allowing the server to
select TLS 1.2 when it has no TLS 1.3 support. The event-loop pool still uses
`goose-tls` and supports TLS 1.3 only. Compile probes show that `PgTls::feed`
can be called while an `http::Reply` is live, a `PgTls::Conn` can be stored in
the connection-slot array, and a pool-shaped value plus `PgTls::Config` can be
returned as separate values. A config cannot be stored in an ordinary pool
beside its resizable slot array, but a caller-owned root can hold copies of
both. The remaining integration blocker is a package-root name collision:
both `goose-tls` and `tlsgoose` expose `tls.goose`, and Goose requires the
imported package name to match that file, so a root cannot import both sources
under distinct aliases.
Keep the event-loop pool TLS 1.3-only until an additive dependency arrangement
can use `tlsgoose` without changing existing `goose-tls` imports.

The pool opens connections as requests need them, queues requests when all
slots are busy, and reconnects after idle peer closes. It supports one query
per route, up to eight parameters, text-format rows, and a 64 KiB response
buffer. Size it so `workers × pool size` stays within PostgreSQL's connection
budget, and close it after `http::serve` returns. The local protocol-peer test
covers queueing, reuse, reconnect, SSL refusal fallback, required-TLS refusal,
a trusted TLS query, hostname-verification failure, and clean shutdown:

```sh
make -s goose-test-postgres-pool
```
