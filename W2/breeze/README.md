# W2 Breeze integration fixture

This nested Go module compiles W2-generated route files against Breeze v1.6.2
and Fiber v2.52.14, then exercises equivalent handlers over local HTTP. It is a
compatibility fixture, not a production app migration or a Breeze dependency
for Gotro's root module.

Run these commands from the Gotro repository root:

```sh
make -s generate-w2-breeze-integration
make -s test-w2-breeze-integration
make -s benchmark-w2-breeze
```

The acceptance test covers Fiber's default request methods, Breeze's matching
exact-method registrations, named route parameters, query/JSON/form precedence,
request and response cookies, error/status/header mapping, multipart uploads,
middleware, static files, and server shutdown. The generator fixture explicitly
marks only the in-memory Echo route as inline; all other Breeze routes use
`HandleBlocking`.

The Breeze and Fiber adapters in this directory are deliberately small test
implementations. A real application must implement its own request context,
tracing, parsing, response, cookie, error, and upload adapters. Keep the current
Fiber generator and server in place until an application has passed those
checks with its own middleware, static routing, and lifecycle.

Breeze v1.6.2 has no public `Breeze.Stop` method. The test stops its gnet engine
by the unique listen address, then shuts down the separately owned worker pool.
See the compatibility notes and local measurements in
[`W2/README.md`](../README.md#local-route-comparison).
