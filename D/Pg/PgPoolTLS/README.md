# PostgreSQL pool TLS backend

This is Gotro's locally maintained copy of `github.com/kaitk/goose-tls` v0.0.6,
source commit `b7cc745a3f2eb782c18698a082a1526526cc19fb`. The copy is kept at a
local module path so the PostgreSQL pool can use it beside Gotro's blocking
PostgreSQL TLS adapter without colliding on Goose's flat `tls` package root.

Upstream `tls::client` and `tls::client_trusting` were TLS 1.3-only. This copy
allows TLS 1.2 and TLS 1.3 for client contexts, keeps TLS 1.3 cipher suites
explicit, and restricts TLS 1.2 to forward-secret AEAD suites. Server behavior
remains as pinned upstream. The pool still owns socket I/O and calls the TLS
engine through its existing nonblocking feed, handshake, drain, and read/write
steps.

In a fresh checkout without `D/Pg/PgPoolTLS`, the source can be copied with
`make goose-vendor-postgres-pool-tls TLS_SOURCE=/path/to/goose-tls`. That target
checks the upstream remote and code pin before copying the source and refuses
to overwrite an existing local module. `make goose-verify-postgres-pool-tls
TLS_SOURCE=/path/to/goose-tls` checks the preserved upstream files, license
texts, and local TLS 1.2 change. Upstream MIT and Apache-2.0 license
texts are included unchanged from upstream main commit
`22117e62e8efa1a53d8e6ba362aeb1e209c740d5`.

No Goose compiler changes are required.
