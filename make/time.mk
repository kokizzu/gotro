.PHONY: test-time-iso-parity test-time-zoneinfo-parity test-time-local-tz-parity

# Go oracle and Goose tests for ISO fractional formatting with IANA locations.
test-time-iso-parity:
	go test -count=1 ./T
	$(MAKE) -s goose-test-file TEST_FILE=T/Time_test.goose

# Compare Go and Goose LoadLocation against isolated directory and ZIP sources.
test-time-zoneinfo-parity:
	node scripts/goose.mjs test-time-zoneinfo-parity

# Compare Go and Goose time.LoadLocation("Local") in isolated TZ processes.
test-time-local-tz-parity:
	node scripts/goose.mjs test-time-local-tz-parity
