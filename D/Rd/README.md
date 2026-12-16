# Redis adapters

`D/Rd/Rd.goose` keeps the blocking `RedisSession` API for standalone and
Cluster use. Its Cluster router remains sequential and retains its existing
per-endpoint socket cache.

## Standalone event-loop pool

`D/Rd/RedisPool.goose` adds an independent, worker-local pool for concurrent
standalone RESP2 commands. Import the module beside `Rd.goose`:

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

The pool authenticates and selects the configured database once on each new
connection. It supports 1–128 connections and a bounded waiter queue of 1–65,536
tickets. Command and reply frames are each limited to 64 KiB to bound per
request memory. Use `RedisPoolReplyFrameEnd` to validate or locate one RESP2
frame. Call `RedisPoolClose` after the worker's HTTP loop exits.

This lower-level API accepts raw command arguments and returns a raw response
frame. Callers apply key prefixes and decode command-specific values themselves.
It is standalone-only: Cluster topology discovery and `MOVED`/`ASK` routing stay
on the existing synchronous `RedisSession`. A command is never replayed after
send begins; a timed-out or malformed connection is closed and a later request
opens another connection. Queue saturation returns 503, socket/request timeout
returns 504, and malformed protocol or transport failures return 502.

Run the parser and isolated event-loop pool checks with:

```sh
make goose-test-file TEST_FILE=D/Rd/Redis_pool_test.goose
make goose-test-redis-pool
```
