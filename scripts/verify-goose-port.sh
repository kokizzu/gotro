#!/usr/bin/env bash
set -euo pipefail

go test ./A ./B ./C ./F ./I
make goose-format-check
make goose-test
