
# Tarantool Adapter and ORM Generator

This package provides automatic schema migration by field ordinal. It creates
spaces and indexes, updates the configured format, and fills fields whose type
changed or was appended with the configured default values. Field order is
significant. This package can also generate ORM code.

## Goose schema migration support

The Goose `Tt` client exposes `TarantoolUpsertTable` and
`TarantoolMigrateTables` for statically declared fields, plus
`TarantoolCheckTable` and `TarantoolCheckTables`. It creates spaces with
`if_not_exists`, reads and sets `box.space.<name>:format`, and appends new
columns by first making them nullable, assigning the Go adapter's type
defaults with one SQL `UPDATE`, then applying the final non-nullable format.
It also creates auto-increment sequences, primary ID indexes, unique indexes,
compound unique indexes, RTREE spatial indexes, and ordinary indexes with
`if_not_exists`. Table lists are ordered slices and operations return the first
`http::Error`.

`TarantoolQuerySQL` and `TarantoolQuerySQLWithBinds` visit SQL rows through
the bounded MessagePack tree. The callback can read array columns or named
fields with `TarantoolResponseColumn`, `TarantoolResponseRowField`, and the
typed `S::MsgpTreeAs*` accessors. Row values and strings borrow the response
buffer and are only valid during the callback.

`TarantoolPipeline` sends a slice of `TarantoolPipelineRequest` frames in one
write and matches replies by their sync IDs, including out-of-order replies.
Use one caller for a client during the call, and do not make nested requests
from the callback; response bytes are valid only until it returns. The total
request frames are capped at 64 MiB, and each response payload keeps the same
64 MiB limit as single requests. The pipeline drains all server replies before
returning the first server error, but disconnects on transport or protocol
errors and does not retry a possibly partially executed batch. This reduces
round trips for independent requests. `Tt/TtPool.goose` separately provides
`TarantoolPoolOpen`, `TarantoolPoolRequest`, and `TarantoolPoolClose` for
concurrent event-driven handlers. Open one pool inside each Goose HTTP worker;
store a `TarantoolPoolTicket` in each request's state and call
`TarantoolPoolRequest` on `REQUEST` and every later event. A ticket owns one
connection while it is active, and requests beyond the configured pool size
wait in a bounded FIFO queue. Connections perform greeting and optional
CHAP-SHA1 authentication once per socket, then reuse the socket and verify each
response sync ID. Each ticket uses a fixed 65,664-byte work buffer. Request
bodies are limited to 65,522 bytes and MessagePack response frames to 65,536
bytes. The returned response body borrows the ticket buffer and remains valid
until that ticket is reset on a later `REQUEST` event. Pool size is capped at
128 and queued tickets at 65,536. Non-literal hostnames, including
`localhost`, are resolved once when the worker opens its pool; each connection
tries the returned addresses with nonblocking connects. Restart the worker to
refresh DNS results. Transport, timeout, and response-sync failures drop the
affected socket; the pool never replays a request. Use `TarantoolPipeline` for
one caller's batched requests
and the pool for overlapping service requests; do not share a worker's pool
between Goose threads. The ticket buffer is per live HTTP connection, so set
`http::Config.max_conns` to the number of concurrent clients the service needs.

`TarantoolKeyInt64` and `TarantoolKeyUInt64` encode one-part primary-key arrays
for `TarantoolSelect` without narrowing values to a platform-sized integer.
They reuse caller-owned byte buffers.

`TarantoolCallAny` accepts one valid `X::Any` array for the dynamic argument
list used by Go's `CallRequest.Args`. It encodes the array and sends
`IPROTO_CALL`; `TarantoolCall` remains available for callers that already have
one complete MessagePack argument array. `TarantoolCallAnyBody` exposes the
same checked encoding without opening a connection. Empty arrays are valid;
invalid values and non-array roots are rejected.

`TarantoolResponseColumnMetadata` decodes one SQL column descriptor into the
same name, type, collation, nullability, autoincrement, and span fields exposed
by Go's Tarantool driver. Its string fields borrow the response tree. For
an empty descriptor, unknown key, or value with the wrong type, it returns
`false`, matching Go's metadata decoder. For statements that return
`IPROTO_SQL_INFO`, `TarantoolSQLAffectedCount` and
`TarantoolSQLAutoincrementIDs` expose the affected-row count and generated IDs;
the returned ID list owns its values.

`TarantoolExecuteWithMaps`, `TarantoolExecWithMaps`, and
`TarantoolQuerySQLWithMaps` accept an ordered slice of explicit bind maps,
matching Go's variadic `MSX` wire shape. Bind values cover null, bool, signed
and unsigned integers, Float32/Float64, strings, binary bytes, and typed nested
arrays and maps. `TarantoolBindTimestamp` matches Go `time.Time`'s MessagePack
timestamp extension, and `TarantoolBindMessagePackValue` accepts one complete,
validated raw value for caller-defined extensions. Array/map constructors write
to caller-owned backing buffers; keep those buffers alive through query
serialization. Duplicate keys, unknown tags, and invalid JSON text are
rejected. `TarantoolBindJsonText` encodes nested JSON objects, arrays, and
scalar values as MessagePack, with the same depth limit as
`S::JsonTreeToMsgp`. `TarantoolBindAny` explicitly serializes one valid
`X::Any` value, including nested arrays, maps, binary values, and supported
MessagePack extensions; it copies the encoded value into caller-owned backing,
which must remain alive through bind serialization and the request.

When a field type changes, Goose follows Go's migration policy: it temporarily
allows nulls for changed fields, overwrites their values with the type default,
then restores the final format. Appended fields receive the same default fill.
Shorter field lists update the declared format. Backfills use 20,000-ID ranges
when an unchanged integer `id` column is available. Two or more ranges use up
to eight workers, each with its own Tarantool connection; both the job and
progress queues are bounded at 1,000 entries. One range, long connection or
query settings, and tables without a usable `id` use the sequential path. Since
Goose workers require compiled programs, applications using the parallel
backfill must be built with a C compiler; `goose run` uses an in-process JIT
that does not support worker threads. `TarantoolUpsertTable` creates indexes
with `if_not_exists`; use the explicit reconciliation API below when the
previous index definitions are available. `TarantoolCheckTable(s)` verifies
field names and types, not indexes. `TarantoolMigrateTablesWithHooks` offers a
phase callback with the phase, space name, and live client before reformatting,
and before unique1/2/3, compound-unique, and spatial index stages. As in Go, these phases
run even when the corresponding index is not configured; the existing
migration functions use no-op callbacks. The Go adapter's
`PreReformatMigrationHook`, `PreUnique1MigrationHook`,
`PreUnique2MigrationHook`, `PreUnique3MigrationHook`,
`PreUniquesMigrationHook`, and `PreSpatialMigrationHook` fields run in that
same order. `make test-tarantool-migration-hooks` and
`make goose-test-tarantool-migration` exercise the Go and Goose paths. The
`make test-tarantool-index-reconcile` covers Go validation and apply behavior
against a disposable Tarantool database. The compiled protocol-peer
integration verifies worker connections, ranged backfill SQL, hook order,
sequence and index calls, and schema checks; it does not replace a live
Tarantool server check.

Both Go and Goose expose `TarantoolReconcileIndexes` as an explicit index-only
migration. Go calls `TarantoolReconcileIndexes(adapter, tableName, previous,
desired)`; Goose calls `Tt::TarantoolReconcileIndexes(client, space, previous,
desired)`. Each alters changed definitions, creates newly declared indexes,
and removes only secondary indexes listed by `previous` but absent from
`desired`. They require identical field order/types and storage engine, and
reject duplicate or non-Lua index names before sending requests. Neither drops
or changes the primary index: Tarantool documents that dropping a primary index
deletes every tuple, so primary-index changes require a manual migration. A
missing previously declared secondary index is already removed and is treated
as success. Index operations run one at a time and are not a transaction; if a
later operation fails, earlier successful index changes remain applied. Store
the desired properties as the next migration baseline after success.
`TarantoolUpsertTable` keeps its existing create-if-missing behavior and does
not infer previous index state.

Go's `Adapter.DropTable` and `Adapter.TruncateTable` have explicit Goose
counterparts `Tt::TarantoolDropTable(client, space)` and
`Tt::TarantoolTruncateTable(client, space)`. They issue the same Tarantool
space methods, return protocol errors, and reject space names that are not Lua
identifiers before constructing a call.

Go additionally provides `GenerateOrm`, which writes Go model structs, query
and mutation helpers, generated Go tests, and optional GraphQL files from Go
table definitions. This is a Go project source generator rather than a
Tarantool runtime API; its package names and generated files are specific to
the Go caller. Goose callers use the statically typed Tarantool protocol and
schema migration APIs directly, so copying that generator would emit unusable
Go files instead of a Goose client feature.

## Dependencies

```
go install github.com/fatih/gomodifytags@latest
go install github.com/kokizzu/replacer@latest
```

## Generated ORM Example

![image](https://user-images.githubusercontent.com/1061610/131272783-0b2e0dc6-072b-47e1-854f-1f5291725255.png)
![image](https://user-images.githubusercontent.com/1061610/131272846-928a5630-4714-4092-8384-540c98772596.png)

## How to create a connection

```go
import "github.com/kokizzu/gotro/L"

func ConnectTarantool() *tarantool.Connection {
	return Tt.Connect1(`host`, `3301`, `user`, `pass`)
}

// then use it like this:
tt := &Tt.Adapter{Connection: ConnectTarantool(), Reconnect: ConnectTarantool}
```

## Usage

1. create a `model/` directory inside project
2. create a `m[Domain]` directory inside project, for example if the domain is authentication, you might want to create `mAuth`
3. create a `[domain]_tables.go` something like this:

```go
package mAuth

import "github.com/kokizzu/gotro/D/Tt"

const (
	TableUserss Tt.TableName = `users`
	Id                       = `id`
	Email                    = `email`
	Password                 = `password`
	CreatedBy                = `createdBy`
	CreatedAt                = `createdAt`
	UpdatedBy                = `updatedBy`
	UpdatedAt                = `updatedAt`
	DeletedBy                = `deletedBy`
	DeletedAt                = `deletedAt`
	IsDeleted                = `isDeleted`
	RestoredBy               = `restoredBy`
	RestoredAt               = `restoredAt`
	PasswordSetAt            = `passwordSetAt`
	SecretCode               = `secretCode`
	SecretCodeAt             = `secretCodeAt`
	VerificationSentAt       = `verificationSentAt`
	VerifiedAt               = `verifiedAt`
	LastLoginAt              = `lastLoginAt`
)

const (
	TableSessions Tt.TableName = `sessions`
	SessionToken               = `sessionToken`
	UserId                     = `userId`
	ExpiredAt                  = `expiredAt`
)

var TarantoolTables = map[Tt.TableName]*Tt.TableProp{
	// can only adding fields on back, and must IsNullable: true
	// primary key must be first field and set to Unique: fieldName
	TableUserss: {
		Fields: []Tt.Field{
			{Id, Tt.Unsigned},
			{Email, Tt.String},
			{Password, Tt.String},
			{CreatedAt, Tt.Integer},
			{CreatedBy, Tt.Unsigned},
			{UpdatedAt, Tt.Integer},
			{UpdatedBy, Tt.Unsigned},
			{DeletedAt, Tt.Integer},
			{DeletedBy, Tt.Unsigned},
			{IsDeleted, Tt.Boolean},
			{RestoredAt, Tt.Integer},
			{RestoredBy, Tt.Unsigned},
			{PasswordSetAt, Tt.Integer},
			{SecretCode, Tt.String},
			{SecretCodeAt, Tt.Integer},
			{VerificationSentAt, Tt.Integer},
			{VerifiedAt, Tt.Integer},
			{LastLoginAt, Tt.Integer},
		},
		AutoIncrementId: true,
		Unique2: Email,
		Indexes: []string{IsDeleted, SecretCode},
	},
	TableSessions: {
		Fields: []Tt.Field{
			{SessionToken, Tt.String},
			{UserId, Tt.Unsigned},
			{ExpiredAt, Tt.Integer},
		},
		Unique1: SessionToken,
	},
}

func GenerateORM() {
	Tt.GenerateOrm(TarantoolTables)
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


5. run the test to generate new ORM, that would generate `rq[Domain]/rq[Domain]__ORM.GEN.go` and `wc[Domain]/wc[Domain]__ORM.GEN.go` file, you might want to create a helper script for that:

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
	Taran     *Tt.Adapter
}

func NewDomain() *Domain {
	d := &Domain{
		Taran: &Tt.Adapter{conf.ConnectTarantool(), conf.ConnectTarantool},
	}
	return d
}
```


7. last step is just call generated method to manipulate or query, something like this:

```go

func (d *Domain) BusinessLogic1(in *BusinessLogic1_In) (out BusinessLogic1_Out) {
	
	// do something else
	
	user := wcAuth.NewUserMutator(d.Taran)
	user.Email = in.Email
	if !user.FindById() {
		user.Id = id64.UID()
		user.CreatedAt = in.UnixNow()
		if !user.DoInsert() {
			out.SetError(500, `failed to insert user record, db down?`)
			return
		}
	}
	user.SetUpdatedAt(in.UnixNow())
	// do other manipulation
	// use .Set* if you have to call DoUpdateBy*()
	if !user.DoUpdateById() {
		out.SetError(500, `failed to insert user record, db down?`)
		return		
	}
	
}

// or if you only need to read
func (d *Domain) mustLogin(token string, userAgent string, out *ResponseCommon) *conf.Session {
	sess := &conf.Session{}
	if token == `` {
		out.SetError(400, `missing session token`)
		return nil
	}
	if !sess.Decrypt(token, userAgent) {
		out.SetError(400, `invalid session token`) // if got this, possibly wrong userAgent-sessionToken pair
		return nil
	}
	if sess.ExpiredAt <= fastime.UnixNow() {
		out.SetError(400, `token expired`)
		return nil
	}

	session := rqAuth.NewSessions(d.Taran)
	session.SessionToken = token
	if !session.FindBySessionToken() {
		out.SetError(400, `session missing from database, wrong env?`)
		return nil
	}
	if session.ExpiredAt <= fastime.UnixNow() {
		out.SetError(403, `session expired or logged out`)
		return nil
	}
	return sess
}
```

8. If you need to create an extension method for the ORM, just add a new file on `rq[Domain]/anything.go`, with a new struct method from generated ORM, something like this:
```go
package rqAuth

import (
	"myProject/conf"
	
	"github.com/kokizzu/gotro/I"
	"github.com/kokizzu/gotro/L"
	"github.com/kokizzu/gotro/X"
	"golang.org/x/crypto/bcrypt"
)

func (s *Users) FindOffsetLimit(offset, limit uint32) (res []*Users) {
	query := `
SELECT ` + s.SqlSelectAllFields() + `
FROM ` + s.SqlTableName() + `
ORDER BY ` + s.SqlId() + `
LIMIT ` + X.ToS(limit) + `
OFFSET ` + X.ToS(offset) // note: for string, use S.Z or S.XSS to prevent SQL injection
	if conf.DEBUG_MODE {
		L.Print(query)
	}
	s.Adapter.QuerySql(query, func(row []any) {
		obj := &Users{}
		obj.FromArray(row)
		obj.CensorFields()
		res = append(res, obj)
	})
	return
}

func (s *Users) CheckPassword(currentPassword string) bool {
	hash := []byte(s.Password)
	pass := []byte(currentPassword)
	err := bcrypt.CompareHashAndPassword(hash, pass)

	return !L.IsError(err, `bcrypt.CompareHashAndPassword`)
}

// call before outputting to client
func (s *Users) CensorFields() {
	s.Password = ``
	s.SecretCode = ``
}
```

or in `wc[Domain]/anything.go` if you need to manipulate things

```go

func (p *UsersMutator) SetEncryptPassword(password string) bool {
	pass, err := bcrypt.GenerateFromPassword([]byte(password), 0)
	p.SetPassword(string(pass))
	return !L.IsError(err, `bcrypt.GenerateFromPassword`)
}
```


9. to initialize automatic migration, just create `model/run_migration.go`

```go
func RunMigration() {
	L.Print(`run migration..`)
	tt := &Tt.Adapter{Connection: ConnectTarantool(), Reconnect: ConnectTarantool}
	tt.MigrateTables(mAuth.ClickhouseTables)
	// add other tarantool tables to be migrated here
}
```

then call it on `main`

```go
func main() {
	model.RunMigration()
}
```

## Goose wire client

`D/Tt/Tt.goose` provides a synchronous Tarantool IProto client over
`goose-http` sockets. It encodes SQL and tuple DML requests as MessagePack and
returns response bodies without converting them into Go-style `any` values.
Use `TarantoolResponseTree` to build the bounded `S::MsgpTree`, then
`TarantoolResponseRows`, `TarantoolResponseRow`, and
`TarantoolResponseColumn` for array-encoded tuples. For map-encoded tuples,
use `TarantoolResponseRowField` with a string key; read the resulting node with
`S::MsgpTreeAsString`, `AsInt`, `AsUInt`, `AsFloat`, `AsBool`, or `AsBytes`.
`S::MsgpTreeEncodedValue` exposes an exact borrowed MessagePack span for any
node, and `X::AnyFromMsgpTree` converts one node into an owned dynamic value,
including nested arrays/maps, Float32 values, and extensions. The tree borrows
the response body, so keep that byte buffer alive while reading nodes or
creating an `Any`; the returned `Any` owns its variable-size payload and remains
valid afterward. Tree decoding is bounded to 64 nested levels and one million
nodes. Earlier `TarantoolSQLResponse*` names remain available as aliases. The
client remains one blocking connection without Go's connection pool,
concurrent multiplexing, or arbitrary interface-value conversion. It retries
an explicit Tarantool `0x4001` (“using closed connection”) response up to three
request attempts by default, matching Go's `RetryDo`. Use
`TarantoolRequestWithAttempts` or `TarantoolExecuteWithAttempts` to choose a
positive total attempt count for one request. Socket errors after request bytes
are sent are not replayed because execution may be ambiguous.
