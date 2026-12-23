#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
stage="${1:-}"

if [[ -z "$stage" ]]; then
	printf '%s\n' 'usage: w2-breeze-integration.sh generate|test|benchmark|generate-v2|test-v2|benchmark-v2'
	exit 2
fi

case "$stage" in
	generate|test|benchmark) module_dir="$repo_root/W2/breeze" ;;
	generate-v2|test-v2|benchmark-v2) module_dir="$repo_root/W2/breeze/v2" ;;
	*)
		printf 'unknown Breeze integration stage: %s\n' "$stage" >&2
		exit 2
		;;
esac

cd "$module_dir"
case "$stage" in
	generate)
		go run -mod=mod ./cmd/generate
		;;
	test)
		go test -mod=mod -count=1 ./...
		;;
	benchmark)
		go test -mod=mod -run '^$' -bench '^BenchmarkMatchedW2EchoRoute$' -benchtime=1s -count=5 -cpu=4 .
		;;
	generate-v2)
		go run -mod=readonly ./cmd/generate
		;;
	test-v2)
		go mod verify
		go test -mod=readonly -count=1 ./...
		;;
	benchmark-v2)
		go mod verify
		for sample in 1 2 3 4 5; do
			if (( sample % 2 )); then
				GOTRO_BREEZE_V2_FIRST=0 go test -mod=readonly -run '^$' -bench '^BenchmarkMatchedW2EchoRoute$' -benchtime=1s -count=1 -cpu=4 .
			else
				GOTRO_BREEZE_V2_FIRST=1 go test -mod=readonly -run '^$' -bench '^BenchmarkMatchedW2EchoRoute$' -benchtime=1s -count=1 -cpu=4 .
			fi
		done
		;;
	*)
		printf 'unknown Breeze integration stage: %s\n' "$stage" >&2
		exit 2
		;;
esac
