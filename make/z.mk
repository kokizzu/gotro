.PHONY: test-z-template-scalar-widths

# Keep Goose template scalar formatting aligned with Go's X.ToS conversions.
test-z-template-scalar-widths:
	go test -count=1 ./Z
	$(MAKE) -s goose-test-file TEST_FILE=Z/ZTemplate_test.goose
