# Exact-path cleanup for stale Goose integration fixtures and test builds.
.PHONY: goose-test-fixture-cleanup-check goose-test-fixture-cleanup-plan goose-test-fixture-cleanup-apply goose-test-fixture-cleanup-verify
.PHONY: goose-test-build-cleanup-check goose-test-build-cleanup-plan goose-test-build-cleanup-apply goose-test-build-cleanup-verify

goose-test-fixture-cleanup-check:
	bash -n ./scripts/cleanup-goose-pg-test-fixture.sh

goose-test-fixture-cleanup-plan:
	@test -n "$(DIR)" || { echo 'Set DIR to one exact generated fixture directory.' >&2; exit 2; }
	bash ./scripts/cleanup-goose-pg-test-fixture.sh plan "$(DIR)"

goose-test-fixture-cleanup-apply:
	@test -n "$(DIR)" || { echo 'Set DIR to the reviewed fixture directory.' >&2; exit 2; }
	bash ./scripts/cleanup-goose-pg-test-fixture.sh apply "$(DIR)"

goose-test-fixture-cleanup-verify:
	@test -n "$(DIR)" || { echo 'Set DIR to the applied fixture directory.' >&2; exit 2; }
	bash ./scripts/cleanup-goose-pg-test-fixture.sh verify "$(DIR)"

goose-test-build-cleanup-check:
	bash -n ./scripts/cleanup-goose-test-build.sh

goose-test-build-cleanup-plan:
	@test -n "$(DIR)" || { echo 'Set DIR to one exact generated test build directory.' >&2; exit 2; }
	bash ./scripts/cleanup-goose-test-build.sh plan "$(DIR)"

goose-test-build-cleanup-apply:
	@test -n "$(DIR)" || { echo 'Set DIR to the reviewed generated test build directory.' >&2; exit 2; }
	bash ./scripts/cleanup-goose-test-build.sh apply "$(DIR)"

goose-test-build-cleanup-verify:
	@test -n "$(DIR)" || { echo 'Set DIR to the applied generated test build directory.' >&2; exit 2; }
	bash ./scripts/cleanup-goose-test-build.sh verify "$(DIR)"
