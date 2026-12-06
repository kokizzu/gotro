#!/usr/bin/env bash
set -euo pipefail

go test ./A ./B ./C ./F ./I ./W2
make goose-format-check
make goose-test
make goose-test-integration
