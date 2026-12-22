# Go build-cache inventory and exact-manifest cleanup.
.PHONY: cache-info cache-cleanup-check cache-cleanup-plan cache-cleanup-preview cache-cleanup-apply cache-cleanup-verify

cache-info:
	bash ./scripts/gocache-cleanup.sh info

cache-cleanup-check:
	bash -n ./scripts/gocache-cleanup.sh

cache-cleanup-plan:
	@test -n "$(MANIFEST)" || { echo 'Set MANIFEST to a private durable path.' >&2; exit 2; }
	bash ./scripts/gocache-cleanup.sh plan "$(MANIFEST)"

cache-cleanup-preview:
	@test -n "$(MANIFEST)" || { echo 'Set MANIFEST to the reviewed plan path.' >&2; exit 2; }
	bash ./scripts/gocache-cleanup.sh preview "$(MANIFEST)"

cache-cleanup-apply:
	@test -n "$(MANIFEST)" || { echo 'Set MANIFEST to the reviewed plan path.' >&2; exit 2; }
	bash ./scripts/gocache-cleanup.sh apply "$(MANIFEST)"

cache-cleanup-verify:
	@test -n "$(MANIFEST)" || { echo 'Set MANIFEST to the applied plan path.' >&2; exit 2; }
	bash ./scripts/gocache-cleanup.sh verify "$(MANIFEST)"
