#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
stage="${1:-}"

if [[ -z "$stage" ]]; then
	printf '%s\n' 'usage: w2-breeze-integration.sh generate|test|benchmark'
	exit 2
fi

cd "$repo_root/W2/breeze"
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
	*)
		printf 'unknown Breeze integration stage: %s\n' "$stage" >&2
		exit 2
		;;
esac
