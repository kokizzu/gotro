
# Clickhouse Adapter and ORM Generator

## Go connection pools

`Ch.NewPool` builds a caller-owned `database/sql` pool from ClickHouse driver
options and an explicit `PoolConfig` (`MaxOpenConns`, `MaxIdleConns`, and
`ConnMaxLifetime`). It returns without pinging the server; call `PingContext`
when the application needs a readiness check, and close the returned adapter
when its owner shuts down. `Ch.WrapPool` adapts an existing `*sql.DB` without
replacing it. The compatibility helper `Ch.Connect1` retains its existing
defaults of 5 idle connections, 10 open connections, and a one-hour lifetime,
and still pings before returning.

## Goose lane pools

The Goose HTTP and native protocol pools use `goose-http` lane threads so
blocking ClickHouse socket work does not stall an HTTP event loop. Open each
pool before `http::run`, size its lane count and bounded queue for the service,
and stop it after the server loop exits. Each lane owns and reuses its own
connection. A failed request is reported without replaying the SQL; the worker
drops that connection and reconnects for later work, since a failed write may
already have reached ClickHouse.

`ClickHouseHTTPPoolOpen` supports asynchronous route handlers through
`ClickHouseHTTPPoolQuery`: call it for the initial `REQUEST` and again for the
same request state on `WAKE`, `TIMEOUT`, or `CLOSED`. Consume a completed
response body while handling `WAKE`. The query limit is 8 KiB and the response
limit is 1 MiB. Configure the server worker's `mail_size` to at least
`ClickHouseHTTPPoolMaxReplyBytes`, and enable `mail_slots` and `max_waiting`.
`ClickHouseHTTPPoolResponseError` maps non-2xx HTTP responses and ClickHouse
SQL exceptions returned with HTTP 200 to `http::Error`.

`ClickHouseNativePoolOpen` similarly creates a bounded set of native protocol
connections. `ClickHouseNativePoolExec` is the asynchronous event-loop helper
for statements that return no rows; `ClickHouseNativePoolSend` is available
when the caller manages mailbox replies directly. The pool supports the
existing native TLS and compression modes. Result-bearing queries continue to
use the existing typed `ClickHouseNativeQuery` API; the execution pool does not
flatten or change those results. Both pools cap query text at 8 KiB and expose
connection count and queue capacity as caller-selected settings.

## Goose schema SQL builders

`Ch::ClickHouseCreateTableSQL`, `Ch::ClickHouseUpsertTableSQL`, and
`Ch::ClickHouseMaterializedViewSQL` build the same table and materialized-view
statements as the Go helpers. The upsert builder applies the Go defaults
`ReplacingMergeTree` and `CODEC(LZ4HC)`. `ClickHouseTypeConst` maps the Go
`DataType` names to their `Ch.*` constant spellings. Schema names, types,
engines, codecs, and partition/order expressions are trusted configuration,
as in the Go implementation. `ClickHouseCreateTable` executes only the create
statement, matching Go `Adapter.CreateTable`; `ClickHouseUpsertTable` executes
the create, reads `system.columns` as JSON, and applies the Go adapter's ordinal
rename, type-change, and append-column plan. `ClickHouseMigrateTables` and
`ClickHouseCheckTables` take an explicit ordered slice of table migrations;
`ClickHouseCreateMaterializedView` executes the matching view builder. These
operations return `http::Error`, including ClickHouse exception codes sent in
an HTTP 200 response. Migration continues through the full ALTER plan and
remaining table list, then returns the first error. Unlike Go's map-based
`MigrateTables`, Goose takes an ordered slice and makes that failure visible
to the caller. The local HTTP peer integration verifies this continuation and
the request sequence; a live ClickHouse server check is still pending.

## Go ORM generator boundary

Go's `GenerateOrm` emits Go model structs, `database/sql` CRUD helpers,
ClickHouse-specific tests, and package paths inferred from its Go caller. It is
not a ClickHouse runtime operation, and those generated Go files cannot be
consumed by a Goose project. Goose callers use the typed runtime migration,
native query, and insert APIs directly. A second generator would need a
project-specific Goose model and output contract, so the Go source generator is
not copied as part of the driver port.

## Goose native query support

The Goose native TCP client currently provides `ClickHouseNativeExec` for
statements with no result rows and `ClickHouseNativeQuery` for bounded result
sets. Query results expose signed and unsigned integers, `Bool`, `UUID` as
canonical lowercase text, `String`,
`Date` and `Date32` as `YYYY-MM-DD` text, UTC `DateTime` as
`YYYY-MM-DD HH:mm:ss`, UTC `DateTime64` with its declared fractional scale,
the raw IEEE bit patterns of `Float32` and `Float64`, and exact `Decimal32`,
`Decimal64`, `Decimal128`, `Decimal256`, and `Decimal(precision, scale)` values
up to 76 digits. Coefficients up to 64 bits are returned as signed integers;
wider coefficients are returned as exact decimal text, with scale. Decimal
values are not converted through floating point. `ClickHouseNativeResultUInt64`
and `ClickHouseNativeResultInt64` still expose the underlying unsigned/signed
day offsets when callers need them. The `DateTimeText` and `DateTime64Text`
accessors load the column's IANA timezone and apply its DST rules; unqualified
types use the timezone from the server Hello. The `DateTimeUTCText` variants
remain strict UTC accessors, and fixed-offset variants remain available when
the caller already has an offset. For repeated rows, load a reusable
`T::Location` once with `ClickHouseNativeResultLoadTimezone` and use the
`DateTimeAtLocationText` / `DateTime64AtLocationText` variants. Raw epoch and
tick values remain available through the integer accessors. A result is limited to
10 million cells and 64 MiB of stored text. Unsupported column types, custom
column serialization, and non-empty Totals/Extremes blocks return an error and
close the connection so unread bytes cannot be mistaken for the next response.

`ClickHouseNativeResultJson` returns supported `Array`, `Map`, and `Tuple`
columns as compact JSON. Unnamed tuples become JSON arrays; named tuples become
JSON objects. Tuple fields may use supported scalar types, including nullable
fields, supported scalar arrays, arrays of tuples with supported scalar,
scalar-array, or Map members (including nested array layers), recursively nested
Tuples up to the 64-level type-depth bound, and Maps whose values are supported
scalars, scalar arrays, or Tuples with supported scalar or scalar-array fields.
Array elements and Map values may be signed or unsigned integers,
booleans, `Float32`, `Float64`, `UUID`, `String`, `FixedString`, `IPv4`, or
`IPv6`; IP values are emitted as quoted address strings. `Date` and `Date32`
array elements and map values are also supported and emitted as ISO date strings. `DateTime`
and `DateTime64` array elements and map values use ISO date-time text with the
declared fractional scale. Their declared IANA timezone is applied; unqualified
types use the server Hello timezone. Each array, map, or tuple reader loads a
timezone once and reuses it for that field's values.
Nullable array elements and map values are
emitted as JSON `null`. Map keys (`K`) may be `String`,
`FixedString`, UUID, or signed/unsigned integers from 8 through 64 bits; integer
keys are emitted as JSON object strings and UUID keys use canonical lowercase
text. Non-finite floats are rejected because JSON has no NaN or
infinity values. Decimal array elements and map values are emitted as exact
decimal JSON numbers with their declared scale. Nested arrays through 128
dimensions are supported when the innermost elements use a supported scalar
type or supported tuple, including arrays used as map values. Inside
`Array(Map(...))` columns, Map values may use supported scalar types, arrays
of supported scalar types, arrays of Tuples with supported scalar or
scalar-array fields, or Tuples whose fields use supported scalar,
scalar-array, or Map types, including nullable values and nested Maps inside
those Tuple fields. Nested Map values whose terminal values are supported
scalars or scalar arrays are also supported through the 64-level type-depth
bound. Tuple arrays used as Map values accept scalar and scalar-array fields,
and Map fields with supported scalar or scalar-array values. Nested Tuple
fields recurse through the 64-level type-depth bound when their leaves are
supported scalars, scalar arrays, or Maps with supported scalar or scalar-array
values. Array-of-Tuple leaves inside recursively nested Tuple fields are
supported when their Tuple members are supported scalars or scalar arrays.
Nested Map chains inside those recursively nested Tuple fields are decoded
iteratively when their terminal leaves are supported scalars or scalar arrays,
within the same 64-level overall type-depth bound.
Inside
`Array(Tuple(...))`, Map members support scalar and scalar-array values,
including nullable values and nested Maps. Map members can also hold nullable
Tuples whose fields use supported scalars, scalar arrays, or Maps with supported
scalar/scalar-array values, including nested Maps. Recursively nested Tuple
members can reach the 64-level type-depth bound when their leaves are supported
scalars, scalar arrays, or Maps with supported scalar or scalar-array values.
Nested Map chains in those recursive Tuple fields use the iterative Map reader
when their terminal leaves are supported scalars or scalar arrays. Array-of-Tuple
fields use a bounded recursive decoder and may contain nested
`Array(Tuple(...))` members through the 64-level overall type-depth limit. A
five-level columnar fixture is verified against clickhouse-go. Tuple and Map
members inside these arrays still need the supported leaf shapes described
above.
Arrays deeper than
128 dimensions are not supported yet. Map values may be nested Maps or Tuples
with supported fields, or arrays of supported tuples. Tuple-field Map chains
are decoded iteratively through the 64-level overall type-depth bound when the
leaves are supported scalars or scalar arrays. Tuple-valued Map entries are
rendered as JSON arrays or objects like top-level tuple values; their Map fields
support the same depth bound.

Native query options support strings, signed and unsigned integer parameters
from 8 through 64 bits, `Bool`, `Float32`, `Float64`, UTC
`DateTime`/`DateTime64`, and exact-text `Decimal` scalars, arrays, and map
values. Decimal
parameters preserve supplied fractional digits; the query placeholder provides
Decimal precision and scale. Other arrays support signed and unsigned
integers from 8 through 64 bits, `Bool`, `Float32`, `Float64`, `String`, and UTC
`DateTime`/`DateTime64`. Maps support `String`, signed and unsigned integers
from 8 through 64 bits, `Bool`, `Float32`, `Float64`, `Date`, `Date32`,
`UUID`, and UTC `DateTime`/`DateTime64` scalar values. Separate typed
constructors support `Map(String, Array(UInt64))` and
`Map(String, Array(String))`; both use non-null array values. UUID map entries
take exactly 16 canonical/network-order bytes and serialize as `toUUID('...')`;
nullable scalar entries use the SQL `NULL` literal. Date maps validate
`YYYY-MM-DD` text against ClickHouse's `Date` and
`Date32` ranges. Supported scalar map value types can be nullable: set the
entry's `is_null` flag and use a `Map(String, Nullable(T))` placeholder. Map
values use ClickHouse expressions matching clickhouse-go's native field-dump
convention. `ClickHouseNativeParameterAny` also accepts explicit `X::Any` values
for scalar, binary-byte-array, recursively nested array, and map values. Its
MessagePack backing buffer is caller-owned and must remain alive and unchanged
through the query call. It accepts string, integer, unsigned-integer, boolean,
and floating-point map keys; null, binary, array, map, and extension keys are
rejected. MessagePack extensions, containers above the native result-cell
limit, and values nested beyond the 64-level bound are rejected. This covers
the recursively representable subset without Go reflection; arbitrary Go
values remain outside Goose's explicit `X::Any` representation.

Native inserts accept columnar signed and unsigned integers from 8 through 64
bits, `Float32`, `Float64`, `Date`, `Date32`, `DateTime`, `DateTime64`, `UUID`,
`IPv4`, `IPv6`, `FixedString(N)`, `Decimal(P, S)`, `Array(Int32)`,
`Array(UInt32)`, `Array(Int64)`, `Array(String)`, `Array(UInt64)`,
`Array(Int8)`, `Array(UInt8)`, `Array(Int16)`, `Array(UInt16)`, `Array(Bool)`,
`Array(Float32)`, `Array(Float64)`, `Array(Date)`, `Array(Date32)`,
`Array(DateTime)`, `Array(DateTime64(scale))`, `Bool`, and `String` through
the corresponding
`ClickHouseNativeInsert*Column` constructors. Date values are unsigned or signed
day counts since the Unix epoch;
DateTime values are UInt32 Unix seconds; DateTime64 values are signed Unix ticks
at the constructor's declared scale from 0 through 9. UUID values are 16 bytes
in canonical/network order, IPv4 values are big-endian numeric addresses, and
IPv6 values are 16 network-order bytes.
FixedString values are zero-padded to their declared width; longer input values
and zero-width columns are rejected.
Decimal input accepts exact decimal text (including exponent notation), rescales
it to the declared scale, truncates excess fractional digits toward zero like
clickhouse-go, and rejects values outside the declared precision or signed
native width. Decimal text is limited to 4096 bytes; exponent notation uses
the same signed 32-bit exponent range as clickhouse-go.
Integer arrays from 8 through 64 bits accept ragged rows, including empty
arrays, and use cumulative 64-bit offsets followed by contiguous
little-endian integer values.
`Array(String)` uses cumulative element offsets followed by length-prefixed
string values; an empty string remains distinct from an empty array.
`Array(UUID)` accepts ragged rows of 16-byte UUIDs, including empty rows, and
uses cumulative 64-bit offsets followed by ClickHouse's little-endian UUID
halves.
`Array(Bool)` accepts ragged rows, including empty arrays, and uses cumulative
64-bit offsets followed by one byte per boolean value.
`Array(Float32)` and `Array(Float64)` use cumulative 64-bit offsets followed by
IEEE little-endian values. Date and DateTime arrays use the same epoch units as
their scalar constructors; DateTime64 arrays require a scale from 0 through 9.
All four date/time array forms support ragged rows, including empty arrays, and
use cumulative 64-bit offsets followed by little-endian element values.
`ClickHouseNativeInsert` sends a batch using the native ClientQuery and
ClientData sequence, checks the server's zero-row sample schema against the
provided column names and types, sends the row block and terminator, then reads
through EndOfStream or a server exception. `ClickHouseNativeInsertWithOptions`
also accepts the same settings and parameters as native queries. All columns
must have the same row count; a batch is limited to 1 million rows, 100,000
columns, 10 million cells, and a 16 MiB serialized block.

Other map value types, TLS protocol support beyond verified TLS 1.3, and
reflection-backed ORM behavior have not been ported yet. Goose worker threads
have isolated memory and no locks or atomics; use the lane pools above when
multiple concurrent HTTP requests need worker-owned ClickHouse sessions.
Native LZ4/LZ4HC response block decompression is available through
`ClickHouseNativeConnectLZ4` and `ClickHouseNativeConnectTLSLZ4`; ZSTD
compression and decompression are available through the ZSTD connection
functions below. The default connection functions leave compression disabled.
Compressed query and insert requests send empty ClientData blocks in checksummed
codec frames; compressed insert batches use the same frame format for their row
block. Native compressed frames are limited to a 16 MiB declared frame size and
16 MiB decompressed payload.
`ClickHouseNativeConnectZSTD` and `ClickHouseNativeConnectTLSZSTD` enable
checksummed ClickHouse ZSTD frames. The system ZSTD runtime library is loaded
only when that codec is used; native LZ4 and uncompressed clients do not require
it. The same 16 MiB frame and decompressed-payload limits apply.
`ClickHouseNativeResultDateTimeText` and `ClickHouseNativeResultDateTime64Text`
load IANA timezone data through `T::LoadLocation` and apply historical and
daylight-saving offsets. JSON readers for arrays, maps, and tuple fields also
load the relevant location once per field and reuse it while decoding values.
The offset variants still accept a fixed caller-supplied offset and do not load
IANA timezone rules.
Nullable wrappers around supported scalar result columns are implemented. The
integration test uses a local native-protocol peer; a live ClickHouse server
verification is still pending.

This package provides automatic migration (only when adding more columns on the last position, not for changing reordering or changing order key's data type). This package also can be used to generate ORM           

## Dependencies

```
go install github.com/fatih/gomodifytags@latest
go install github.com/kokizzu/replacer@latest
```

## Generated ORM example

![image](https://user-images.githubusercontent.com/1061610/131272641-2fe22b60-0f8a-47ad-b8f9-49e571946648.png)


## How to create a connection

```go
import (
	"database/sql"
	"fmt"

	_ "github.com/ClickHouse/clickhouse-go/v2"
)

func ConnectClickhouse() *sql.DB {
	connStr := fmt.Sprintf("tcp://%s:%s?debug=true",
		CLICKHOUSE_HOST,
		CLICKHOUSE_PORT,
	)
	click, err := sql.Open(`clickhouse`, connStr)
	L.PanicIf(err, `sql.Open `+connStr)
	return click
}

// then use it like this:
ch := &Ch.Adapter{DB: conf.ConnectClickhouse(), Reconnect: conf.ConnectClickhouse}
```

## Usage

1. create a `model/` directory inside your project
2. create a `model/m[Domain]` directory, for example if the business domain is authentication, you might want to create `mAuth`
3. create a `[domain]_tables.go` something like this:

```go
package mAuth

import "github.com/kokizzu/gotro/D/Ch"

// table userlogs
const (
	TableUserLogs Ch.TableName = `userLogs`
	CreatedAt                  = `createdAt`
	RequestId                  = `requestId`
	Error                      = `error`
	ActorId                    = `actorId`
	IpAddr4                    = `ipAddr4`
	IpAddr6                    = `ipAddr6`
	UserAgent                  = `userAgent`
)

var ClickhouseTables = map[Ch.TableName]*Ch.TableProp{
	TableUserLogs: {
		Fields: []Ch.Field{
			{CreatedAt, Ch.DateTime},
			{RequestId, Ch.UInt64},
			{ActorId, Ch.UInt64},
			{Error, Ch.String},
			{IpAddr4, Ch.IPv4},
			{IpAddr6, Ch.IPv6},
			{UserAgent, Ch.String},
			// add more columns here
		},
		Orders: []string{ActorId, RequestId},
	},
}

func GenerateORM() {
	Ch.GenerateOrm(ClickhouseTables) 
}
```

4. create a `[domain]_generator_test.go` something like this:
```go
package mAuth

import (
	"testing"
)

//go:generate go test -run=XXX -bench=Benchmark_GenerateOrm

func Benchmark_GenerateOrm(b *testing.B) {
	GenerateORM()
	b.SkipNow()
}
```

5. run the test to generate new ORM, that would generate `sa[Domain]/sa[Domain]__ORM.GEN.go` file, you might want to create a helper script for that:

```bash
#!/usr/bin/env bash

cd ./model
  cat *.go | grep '//go:generate ' | cut -d ' ' -f 2- | bash -x > /tmp/1.log
  
for i in ./m*; do
  if [[ ! -d "$i" ]] ; then continue ; fi
  echo $i
  pushd .
  cd "$i"
  
  # generate ORM
  go test -bench=.
  
  for j in ./*; do 
    echo $j
    if [[ ! -d "$j" ]] ; then continue ; fi
        
    pushd .
    cd "$j" 
    echo `pwd` 
    cat *.go | grep '//go:generate ' | cut -d ' ' -f 2- | bash -x >> /tmp/1.log    
    popd 
    
  done
  
  popd
  
done
```

6. in your web server engine/domain logic (one that initializes dependencies), create methods to help initialize the buffer, something like this:

```go
type Domain struct {
	Click     *Ch.Adapter
	chBuffers map[Ch.TableName]*chBuffer.TimedBuffer
	waitGroup *sync.WaitGroup
	// add more dependency initialization here
}

func (d *Domain) InitClickhouseBuffer(preparators map[Ch.TableName]chBuffer.Preparator) {
	for tableName, preparator := range preparators {
		chb := chBuffer.NewTimedBuffer(d.Click.DB, 30000, 1*time.Second, preparator)
		chb.IgnoreInterrupt = true
		d.chBuffers[tableName] = chb
		d.waitGroup.Add(1)
	}
}

func (d *Domain) WaitInterrupt() {
	interrupt := make(chan os.Signal, 1) // we need to reserve to buffer size 1, so the notifier are not blocked
	//signal.Notify(interrupt, os.Interrupt, syscall.SIGKILL)
	signal.Notify(interrupt, os.Interrupt, syscall.SIGTERM)
	signal.Notify(interrupt, os.Interrupt, syscall.SIGHUP)
	signal.Notify(interrupt, os.Interrupt, syscall.SIGINT)
	signal.Notify(interrupt, os.Interrupt, syscall.SIGQUIT)

	<-interrupt
	L.Print(`caught signal`, interrupt)
}

func (d *Domain) handleTermSignal() {
	d.WaitInterrupt()
	for tableName := range d.chBuffers {
		go func(tableName Ch.TableName) {
			chb := d.chBuffers[tableName]
			chb.Close()
			<-chb.WaitFinalFlush
			L.Print(`done waiting: ` + tableName)
			d.waitGroup.Done()
		}(tableName)
	}
	d.waitGroup.Wait()
	os.Exit(0)
}

func (d *Domain) Statistics(row AnalyticsRow) {
	tableName := row.TableName()
	res := d.chBuffers[tableName]
	if res != nil {
		res.Insert(row.SqlInsertParam())
		return
	}
	panic(`did you forgot to register InitClickhouseBuffer preparators for ` + string(tableName))
}


func NewDomain() *Domain {
	d := &Domain{
		Click: &Ch.Adapter{conf.ConnectClickhouse(), conf.ConnectClickhouse},
	}
	d.waitGroup = &sync.WaitGroup{}
	d.chBuffers = map[Ch.TableName]*chBuffer.TimedBuffer{}
	d.InitClickhouseBuffer(saAuth.Preparators)

	go d.handleTermSignal()
	// add more preparators if there's new clickhouse tables on model
	return d
}
```

7. last step is just call `Domain.Statistics` method to insert a new log, something like this:

```go

func (d *Domain) BusinessLogic1(in *BusinessLogic1_In) (out BusinessLogic1_Out) {
	
	// do something else
	
	d.Statistics(saAuth.UserLogs{
		CreatedAt: in.Now(),
		RequestId: ctx.RequestId,
		Error ctx.Error,
		ActorId: session.UserId,
		IpAddr4: ctx.RemoteAddr4,
		IpAddr6: ctx.RemoteAddr6,
		UserAgent: session.UserAgent,
	})
	
}
```

8. If you need to create an extension method for the ORM, just add a new file on `sa[Domain]/anything.go`, with a new struct method from generated ORM, something like this:
```go
package saAuth

import (
	"github.com/kokizzu/gotro/I"
	"github.com/kokizzu/gotro/L"
	"github.com/kokizzu/gotro/X"
)

type TopUser struct {
	UserId uint64
	Count int64
	Rank int64
}

func (m *UserLogs) FindTop1k(daySpan int, offset int64) (res []TopUser) {
	query := `
SELECT ` + m.SqlActorId() + `
	, COUNT(1) 
FROM ` + m.SqlTableName() + ` 
WHERE ` + m.SqlCreatedAt() + ` >= subtractDays(now(),` + I.ToStr(daySpan) + `) 
GROUP BY ` + m.SqlActorId() + ` 
ORDER BY COUNT(1) DESC
	,  MAX(` + m.SqlCreatedAt() + `)
LIMIT 1000
OFFSET ` + X.ToS(offset) + `
` // note: for string, use S.Z or S.XSS to prevent SQL injection
	rows, err := m.Adapter.Query(query)
	if L.IsError(err, `failed query: `+query) {
		return
	}
	defer rows.Close()
	rankNo := int64(1)
	for rows.Next() {
		row := TopUser{Rank: rankNo}
		err := rows.Scan(&row.UserId, &row.Count)
		if L.IsError(err, `rows.Scan`) {
			return
		}
		rankNo++
		res = append(res, row)
	}
	return
}

```

9. to initialize automatic migration, just create `model/run_migration.go`

```
func RunMigration() {
	L.Print(`run migration..`)
	ch := &Ch.Adapter{DB: ConnectClickhouse(), Reconnect: ConnectClickhouse}
	ch.MigrateTables(mAuth.ClickhouseTables)
	// add other clickhouse tables to be migrated here
}
```

then call it on `main`

```
func main() {
	model.RunMigration()
}
```
