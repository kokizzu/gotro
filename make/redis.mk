.PHONY: test-redis-any-map-parity test-redis-get-int-parity test-redis-session-close test-redis-session-error-parity goose-test-redis goose-test-redis-cluster goose-test-redis-cluster-pool goose-test-redis-pool

# Shared mixed-value JSON fixture for Go M.SX and Goose Redis X::Any maps.
test-redis-any-map-parity:
	go test -count=1 ./M -run '^TestSXRedisAnyMapJSONFixture$$'
	$(MAKE) -s goose-test-redis

# Shared Go and Goose RedisSession.GetInt conversion behavior.
test-redis-get-int-parity:
	go test -count=1 ./D/Rd -run '^TestBasic_Operation$$'
	$(MAKE) -s goose-test-redis

# Go RedisSession.Close plus Goose's close/reconnect integration coverage.
test-redis-session-close:
	go test -count=1 D/Rd/ReDiS_session.go D/Rd/ReDiS_session_close_test.go
	$(MAKE) -s goose-test-redis

# Go-compatible unchecked Redis wrappers plus explicit checked error paths.
test-redis-session-error-parity:
	go test -count=1 ./D/Rd
	$(MAKE) -s goose-test-redis

goose-test-redis: goose-fetch
	node scripts/goose.mjs test-redis

goose-test-redis-cluster: goose-fetch
	node scripts/goose.mjs test-redis-cluster

goose-test-redis-cluster-pool: goose-fetch
	node scripts/goose.mjs test-redis-cluster-pool

# RESP2 parser cases and isolated standalone event-loop pool integration.
goose-test-redis-pool: goose-fetch
	node scripts/goose.mjs test-file D/Rd/Redis_pool_test.goose
	node scripts/goose.mjs test-redis-pool
