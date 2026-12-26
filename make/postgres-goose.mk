.PHONY: goose-vendor-postgres-pool-tls goose-verify-postgres-pool-tls goose-test-postgres-integration goose-test-postgres-pool
export TLS_SOURCE

# Vendor the reviewed goose-tls pin into Gotro's PostgreSQL pool package.
goose-vendor-postgres-pool-tls:
	node scripts/vendor_postgres_pool_tls.mjs plan
	node scripts/vendor_postgres_pool_tls.mjs apply

goose-verify-postgres-pool-tls:
	node scripts/vendor_postgres_pool_tls.mjs verify

goose-test-postgres-integration: goose-fetch
	node scripts/goose.mjs test-postgres-integration

# This integration builds its own server fixture and dependencies; keep it
# focused instead of fetching every unrelated Goose test in the repository.
goose-test-postgres-pool:
	node scripts/goose.mjs test-postgres-pool
