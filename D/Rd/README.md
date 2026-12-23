# Redis adapters

`D/Rd/Rd.goose` keeps the blocking `RedisSession` API for standalone and
Cluster use. `Rd::Product()` returns the same backend identifier (`Rd`) as Go's
`RedisSession.Product()`. A separate worker-local pool provides concurrent raw
RESP2 commands without changing the blocking API.

Both session APIs expose cleanup: Go `RedisSession.Close()` closes the Rueidis
client, and Goose `Rd::Close` closes its sockets and marks the session closed.
Goose also keeps `Rd::RedisClose` as a compatibility alias. Rueidis rejects
later calls with its closed-client error; Goose returns an explicit session
error.

Go's `TryRedisSession` and `NewRedisSession` have Goose counterparts with
caller-owned `RedisSession` storage. `Rd::TryRedisSession` and
`Rd::NewRedisSession` accept a combined `host:port` address and return
`http::Error`; Goose's `NewRedisSession` uses an explicit error result instead
of Go's panic on failed construction. An empty address selects
`127.0.0.1:6379` in both ports.

Goose `RedisGetInt` matches Go `RedisSession.GetInt`: missing, empty, or
malformed integer text returns zero without a conversion error. Redis transport
and protocol failures still return an error. Call `RedisGetStr` and `S::AsI`
when the caller needs to distinguish invalid text from zero.

Goose's ordinary session wrappers now match Go's unchecked return behavior:
operations such as `SetStr`/`Del` return no value; `GetStr` returns an empty
string, numeric readers return their Go defaults (`GetInt` and counters return
zero, while `Expiry` returns -1), `GetMSX` returns an empty map, and `Lrange`
returns an empty list on errors. `Lpush`/`Rpush` ignore errors. The wrappers
log errors where the Go helper does. This changes the return signatures of
Goose's earlier Go-named wrappers; callers that read an `http::Error` from them
should switch to the corresponding `*Checked` function or `Redis*` helper.
The checked variants (`DelChecked`, `ExpiryChecked`,
`FadeStrChecked`/`FadeIntChecked`/`FadeMSXChecked`,
`GetStrChecked`/`GetIntChecked`/`GetMSXChecked`, `IncChecked`/`DecChecked`,
`SetStrChecked`/`SetIntChecked`/`SetMSXChecked`/`SetMSSChecked`, and
`LpushChecked`/`RpushChecked`/`LrangeChecked` preserve direct Redis and
transport errors. Missing string keys still return an empty string; malformed
integer text still converts to zero. Unchecked `GetMSX` returns an empty map
for missing or invalid JSON, while `GetMSXChecked` rejects malformed JSON and
non-object roots. Use checked list methods when `WRONGTYPE` or connection
errors must not be silently converted to an empty result.

`RedisGetMSX`, `RedisSetMSX`, and `RedisFadeMSX` also have `X::Any` overloads
matching Go's dynamic `map[string]any` helpers. These overloads accept only
string-keyed map roots and return Goose's explicit Redis errors; `RedisGetMSX`
returns an empty map when the Redis key is missing. JSON numbers on reads become
Float64 at every nesting level, matching Go's `encoding/json` decode into
`map[string]any`.

## Event-loop pool

`D/Rd/RedisPool.goose` adds an independent, worker-local pool for standalone
RESP2 commands and Redis Cluster commands. Import the module beside
`Rd.goose`:

```goose
import A from "../../A";
import http from "github.com/kaitk/goose-http@v0.5.10";
import http.socket;
import json;
import M from "../../M";
import S from "../../S";
import X from "../../X";
import .RedisPool;
import Rd from "../Rd";
```

Create the pool once in each `thread_fn` worker, and keep a `RedisPoolTicket`
in each request's HTTP state:

```goose
var pool = Rd::RedisEventPool { .. };
assert(Rd::RedisPoolOpen(pool, host, port, password, database, 8, 128));
// At REQUEST, WAKE, TIMEOUT, or CLOSED:
let result = Rd::RedisPoolRequest(pool, state.ticket, ev, out, args, 5000);
if result.waiting { return; }
if result.error.code != 0 { /* map the error to the route response */ }
// result.reply is one complete raw RESP2 reply frame.
```

The pool authenticates and selects the configured standalone database once on
each new connection. It supports 1–128 connections and a bounded waiter queue
of 1–65,536 tickets. Command and reply frames are each limited to 64 KiB to
bound per-request memory. Use `RedisPoolReplyFrameEnd` to validate or locate
one RESP2 frame. Call `RedisPoolClose` after the worker's HTTP loop exits.
Hostname seeds are resolved once when each worker opens the pool. Cluster
topology hostnames are resolved during worker startup, and a hostname first
seen in a redirect is resolved when that node is added. Socket connects remain
nonblocking and try the resolved addresses in order after a connect failure;
IP literals keep the direct connect path. DNS lookup itself is synchronous.

For a Cluster worker, open the same pool type with topology discovery. The
single-key convenience call takes that key's argument index:

```goose
var pool = Rd::RedisEventPool { .. };
let error = Rd::RedisClusterPoolOpen(pool, seed_host, seed_port, password, 8, 128, 5000);
assert(error.code == 0);
// args = ["GET", effective_key]
let result = Rd::RedisClusterPoolRequest(pool, state.ticket, ev, out, args, 1, 5000);
if result.waiting { return; }
```

Use `RedisClusterPoolRequestKeys` when a command has no key arguments or has
multiple keys. Pass an empty index slice for keyless commands such as `PING`,
or every key argument index for a multi-key command:

```goose
var no_keys: i64[>..] = [];
let ping = Rd::RedisClusterPoolRequestKeys(pool, state.ticket, ev, out, ["PING"], no_keys, 5000);
// For MGET, pass indexes [1, 2] for args = ["MGET", key1, key2].
```

Multi-key requests are sent only when all indexed keys hash to the same slot;
otherwise the helper returns HTTP 400 before sending. Invalid indexes are also
rejected locally. Keyless commands go to the configured seed endpoint. The
caller still supplies key indexes explicitly; the pool does not infer Redis
command key specifications.

This lower-level API accepts raw command arguments and returns a raw response
frame. Callers apply key prefixes and decode command-specific values themselves.
For Cluster, `RedisClusterPoolOpen` uses the existing blocking topology
discovery once at worker startup, copies the slot map, and closes those
discovery sockets. `RedisClusterPoolRequest` is a single-key convenience call;
its argument must contain the effective key, including any application prefix.
`RedisClusterPoolRequestKeys` supports keyless commands routed to the seed and
multi-key commands whose explicit keys all hash to the same slot; it rejects
cross-slot keys before sending. MOVED updates the cached slot and retries up to
eight redirects; ASK sends `ASKING` before retrying only that command. Topology
is not periodically refreshed, and command key specifications are not
inferred. Cluster remains DB 0. The blocking `RedisSession` API remains
unchanged.

A command is never replayed after a transport failure once sending begins; a
timed-out or malformed connection is closed and a later request opens a new
connection. Queue saturation returns 503, socket/request timeout returns 504,
and malformed protocol or transport failures return 502.

Run the parser and isolated event-loop pool checks with:

```sh
make goose-test-file TEST_FILE=D/Rd/Redis_pool_test.goose
make goose-test-redis-pool
make goose-test-redis-cluster-pool
```
