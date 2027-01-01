.PHONY: test-w2-cookie-limit test-w2-cookiejar-psl test-w2-diagnostics-parity test-w2-context-upload-parity
.PHONY: test-w2-goose-input-bindings
.PHONY: test-w2-breeze-codegen
.PHONY: generate-w2-idna-nfc-tables
.PHONY: test-w2-breeze-fiber-compat
.PHONY: generate-w2-breeze-integration test-w2-breeze-integration benchmark-w2-breeze
.PHONY: generate-w2-breeze-v2-integration test-w2-breeze-v2-integration benchmark-w2-breeze-v2

# Build the opt-in Breeze/Fiber fixture without adding Breeze to the root module.
generate-w2-breeze-integration:
	bash scripts/w2-breeze-integration.sh generate

# Exercise generated Breeze and Fiber routes over local HTTP, including adapter parity and shutdown.
test-w2-breeze-integration:
	bash scripts/w2-breeze-integration.sh test

# Measure the same generated echo endpoint through each local HTTP server.
benchmark-w2-breeze:
	bash scripts/w2-breeze-integration.sh benchmark

# Keep the Go 1.27 Breeze v2 fixture isolated from the root Go 1.26 module and the v1 fixture.
generate-w2-breeze-v2-integration:
	bash scripts/w2-breeze-integration.sh generate-v2

test-w2-breeze-v2-integration: generate-w2-breeze-v2-integration
	bash scripts/w2-breeze-integration.sh test-v2

# Five matched repetitions alternate framework order to reduce warm-up/order bias.
benchmark-w2-breeze-v2: generate-w2-breeze-v2-integration
	bash scripts/w2-breeze-integration.sh benchmark-v2

# Focused checks for the additive Breeze emitter, method coverage, and route compatibility gate.
test-w2-breeze-codegen:
	go test -count=1 ./W2 -run '^(TestGenerateBreezeRoutes(UsesConfiguredMethodsAndBlockingHandlers|DefaultsToFiberMethodsAndRejectsUnsupportedRoutes|RejectsDuplicateMethods|AllowsOnlyNamedInlineRoutes)|TestGenerateBreezeV2Routes(UsesErrorHandlersAndVersionedImport|DefaultsToBlockingAndRejectsUnsupportedRoutes|RejectsUnknownInlineRoute)|TestBreezeWriterDoesNotChangeFiberOutput)$$'

# Existing Fiber codegen characterization. This can surface unrelated older W2 test drift.
test-w2-breeze-fiber-compat:
	go test -count=1 ./W2 -run '^TestGenerateFiberCliApiDocsAndGraphql$$'

# Exercise generated Go/Goose request binder source and its runtime fixture.
test-w2-goose-input-bindings:
	go test -count=1 ./W2 -run '^TestGooseInputBindings'
	$(MAKE) -s goose-test-file TEST_FILE=W2/GooseInputBinding_test.goose

# Runtime contract tests for the generated W2 JavaScript REST client.
test-w2-js-client:
	node W2/internal/example1/svelte/api-client.test.mjs
	cd W2/internal/example1/svelte && ./node_modules/.bin/tsc --noEmit --strict --target ES2022 --module ESNext --moduleResolution bundler --lib ES2022,DOM api-client.typecheck.ts

# Go oracle and Goose descriptor tests for the generated JavaScript client and TypeScript declarations.
test-w2-api-client-codegen:
	node scripts/w2_api_client_codegen_verify.mjs run

# GraphQL schema generation, handler parsing, authorization, validation, and execution tests.
test-w2-graphql:
	go test -mod=mod ./W2 -run '^Test(NewGraphqlHTTPHandler|GraphqlHTTPHandler|GraphqlHTTPHandlerDiagnosticCompatibility|WriteUrlAndGraphqlHelpers|GenerateFiberCliApiDocsAndGraphql|GooseInputBindingsUseAnyForRecursiveModelGraph)'
	$(MAKE) -s goose-test-file TEST_FILE=W2/GraphqlLexer_test.goose

# Match Go's net/http cookie count GODEBUG override in ParseCookie, request cookies, and both response-cookie adapters.
test-w2-cookie-limit:
	go test -count=1 ./W2 -run '^TestW2NetHTTPCookieGODEBUGLimitParity$$'
	GODEBUG=httpcookiemaxnum=1 $(MAKE) -s goose-test-file TEST_FILE=W2/CookieLimit_test.goose
	GODEBUG=httpcookiemaxnum=2 $(MAKE) -s goose-test-file TEST_FILE=W2/CookieLimit_test.goose
	GODEBUG=httpcookiemaxnum=0 $(MAKE) -s goose-test-file TEST_FILE=W2/CookieLimit_test.goose
	GODEBUG=httpcookiemaxnum=-1 $(MAKE) -s goose-test-file TEST_FILE=W2/CookieLimit_test.goose
	GODEBUG=httpcookiemaxnum=invalid $(MAKE) -s goose-test-file TEST_FILE=W2/CookieLimit_test.goose
	GODEBUG=httpcookiemaxnum=1,httpcookiemaxnum=0 $(MAKE) -s goose-test-file TEST_FILE=W2/CookieLimit_test.goose

# Compare configurable Goose cookie-jar PSL rules against Go's custom PSL jar.
test-w2-cookiejar-psl:
	go test -count=1 ./W2 -run '^TestW2CustomCookieJarPublicSuffixPolicy$$'
	$(MAKE) -s goose-test-file TEST_FILE=W2/RequestParity_test.goose

# Shared Go/Goose request, binding, outbound request-head/body/trailer/auth/cookie/HTTP/HTTPS/proxy and net/http parity checks, including a guard that every net/http fixture is referenced by both suites, request-host byte allowlist and rejection coverage, server method/host/header validation and oversized-header 431 behavior, byte ranges, 84 buffered ServeContent cases and opt-in error-header preservation, Cookie.String serialization, ServeMux patterns, route conflicts, path-cleaning redirects and 405/Allow handling, the owned CookieJar store, redirects, Expect-Continue, informational responses, TLS/IDNA, timeouts, sniffing, framing, trace, and shared standard-library fixtures.
test-w2-parity: test-w2-cookie-limit
	go test -count=1 ./W2 -run '^TestW2(RequestMetadata|RequestContextCookie|NetHTTPRequestCookieLimit|GotroRequestHeadersParity|CustomCookieJarPublicSuffixPolicy|Shared.*|GooseNetHTTPFixtureCoverage)$$'
	$(MAKE) -s goose-test-file TEST_FILE=W2/RequestParity_test.goose
	$(MAKE) -s goose-test-file TEST_FILE=W2/RequestParseForm_test.goose
	$(MAKE) -s goose-test-file TEST_FILE=W2/RequestHost_test.goose

# Focused Go/Goose parity for fasthttp's named request-cookie accessor.
test-w2-request-context-parity:
	go test -count=1 ./W2 -run '^TestW2RequestContextCookieParity$$'
	$(MAKE) -s goose-test-file TEST_FILE=W2/RequestContext_test.goose

# Shared Go/Goose acceptance cases for W.Ajax's web response accumulator.
test-w2-ajax-parity:
	go test -count=1 ./W -run '^TestAjaxSharedParityFixture$$'
	$(MAKE) -s goose-test-file TEST_FILE=W2/Ajax_test.goose

# Shared Go/Goose acceptance cases for W.Posts Args, form-field, JSON, and formatting semantics.
test-w2-posts-parity:
	go test -count=1 ./W -run '^TestPosts(Bool|Json|Fields|Format)SharedParityFixture$$'
	$(MAKE) -s goose-test-file TEST_FILE=W2/Posts_test.goose

# Shared Go/Goose behavior for mutable fasthttp.Args-style request collections.
test-w2-args-parity:
	go test -count=1 ./W -run '^(TestArgs(Mutation|Request|Sort|WriteTo)SharedParity|TestQueryTypedSharedParityFixture|TestQueryParamsTypedAccessorsSharedParity)$$'
	$(MAKE) -s goose-test-file TEST_FILE=W2/Args_test.goose

# Shared Go/Goose coverage for W.RequestModel's constructors and scalar behavior.
test-w2-request-model-parity:
	go test -count=1 ./W -run '^TestRequestModelSharedParityFixture$$'
	$(MAKE) -s goose-test-file TEST_FILE=W2/RequestModel_test.goose

# Shared Go/Goose acceptance cases for W.QueryParams' fasthttp decoding behavior.
test-w2-query-parity:
	go test -count=1 ./W -run '^TestQuery(Params|Typed)SharedParityFixture$$'
	$(MAKE) -s goose-test-file TEST_FILE=W2/QueryParams_test.goose

# Go/Goose parity for Go-compatible float32 route constraint syntax and range.
test-w2-float32-constraint-parity:
	go test -count=1 ./W2 -run '^TestFiberFloat32ConstraintSyntaxParityFixture$$'
	$(MAKE) -s goose-test-file TEST_FILE=W2/W2_test.goose

# Go/Goose parity for Go time.Parse layouts in Fiber datetime constraints.
test-w2-datetime-constraint-parity:
	go test -count=1 ./W2 -run '^TestFiberDateTimeConstraintParityFixture$$'
	$(MAKE) -s goose-test-file TEST_FILE=W2/W2_test.goose

# Fiber-backed Go oracle and Goose checks for route constraint argument semantics.
test-w2-route-constraint-parity:
	cd W2/internal/example1 && go test -count=1 -run '^TestFiberRouteConstraint' .
	$(MAKE) -s goose-test-file TEST_FILE=W2/FiberRouteConstraint_test.goose

# Goose SMTP/MIME parity with the synchronous W mail helpers, using a local STARTTLS peer.
test-w2-mail:
	go test -count=1 ./W -run '^TestMailerSend(Sync(BCCLocalFixture|AttachBCCMissingFileLocalFixture)|RawCRAMMD5LocalFixture)$$'
	$(MAKE) -s goose-test-file TEST_FILE=W2/mail/Mail_test.goose
	node scripts/goose.mjs test-w2-mail

# Caller-owned Goose session lifecycle checked against W's session contract.
test-w2-session:
	go test -count=1 ./W -run '^TestSessionCoverage$$'
	$(MAKE) -s goose-test-file TEST_FILE=W2/Session_test.goose

# Go/Goose parity for W session and request diagnostic string formatting.
test-w2-diagnostics-parity:
	go test -count=1 ./W -run '^TestRequestDiagnosticsParity$$'
	$(MAKE) -s goose-test-file TEST_FILE=W2/RequestDiagnostics_test.goose

# Match Go W.Context.UploadedFile's filename, extension, and detected MIME result.
test-w2-context-upload-parity:
	go test -count=1 ./W -run '^TestContextUploadedFileSniffsContent$$'
	$(MAKE) -s goose-test-file TEST_FILE=W2/W2_test.goose

# Shared fixture for W's default lookup tables, path settings, and HTML templates.
test-w2-legacy-globals-parity:
	go test -count=1 ./W -run '^TestLegacyGlobalsSharedParityFixture$$'
	$(MAKE) -s goose-test-file TEST_FILE=W2/W2_test.goose

# Full supported Go/Goose net/http parity plus local client and server integrations.
test-w2-net-http:
	$(MAKE) -s test-w2-parity
	$(MAKE) -s test-w2-http-client-redirect
	$(MAKE) -s test-w2-http-client-socks5
	$(MAKE) -s goose-test-w2-http

# Regenerate Goose NFC and Go-compatible IDNA lookup tables from Unicode 15.0 data.
generate-w2-idna-nfc-tables:
	GOPROXY=off go run ./scripts/generate_goose_idna_nfc

# Exercise Gotro's buffered Goose HTTP client against an isolated local peer.
test-w2-http-client-redirect: goose-fetch
	go test -count=1 ./W2 -run '^TestW2NetHTTPClientIDNA(IgnoredCodepoints|CanonicalNormalization|UTS46CompatibilityMapping|LookupErrorFallback)$$'
	node scripts/goose.mjs test-w2-http-client

# Live Goose W2 SOCKS5 HTTP and HTTPS proxy integration.
test-w2-http-client-socks5: goose-fetch
	node scripts/goose.mjs test-w2-http-client-socks5

# Test command dispatch and exercise the generated Fiber routes over HTTP from Node.
test-w2-example-api-client:
	cd W2/internal/example1 && go test -count=1 -run '^(TestDispatchApplication|TestGeneratedApiClientAgainstExampleFiberServer)$$' .
