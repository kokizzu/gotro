#!/usr/bin/env bash

set -euo pipefail

action="${1:-}"
message="${2:-}"
shift || true
shift || true

repo_root="$(git rev-parse --show-toplevel)"
cd "$repo_root"

verify_primary() {
  local branch origin upstream default_branch
  branch="$(git branch --show-current)"
  origin="$(git remote get-url origin)"
  upstream="$(git rev-parse --abbrev-ref --symbolic-full-name '@{u}')"
  default_branch="$(git symbolic-ref --short refs/remotes/origin/HEAD)"

  [[ "$branch" == "master" ]] || { echo "Refusing: current branch is $branch, expected verified primary master." >&2; exit 1; }
  [[ "$origin" == "https://github.com/kokizzu/gotro.git" || "$origin" == "git@github.com:kokizzu/gotro.git" ]] || {
    echo "Refusing: origin is not github.com/kokizzu/gotro.git." >&2
    exit 1
  }
  [[ "$upstream" == "origin/master" && "$default_branch" == "origin/master" ]] || {
    echo "Refusing: branch tracking/default branch is not origin/master." >&2
    exit 1
  }
}

allowed_paths=(
  "README.md"
  "D/README.md"
  "F/Float_test.go"
  "Makefile"
  "GOOSE.md"
  "A/A.goose"
  "A/Array_test.goose"
  "B/B.goose"
  "B/Bool_test.goose"
  "C/C.goose"
  "C/Char_test.goose"
  "D/D.goose"
  "D/Database_test.goose"
  "D/Dummy/Dummy.goose"
  "D/Dummy/Dummy_test.goose"
  "D/RamCache/RamCache.goose"
  "D/RamCache/RamCache_test.goose"
  "D/Ch/README.md"
  "D/Ch/Ch.goose"
  "D/Ch/ClickHouse_test.goose"
  "D/Ch/ClickHouse_migration.integration.goose"
  "D/Ch/ClickHouse_http_pool.integration.goose"
  "D/Ch/Native/Native.goose"
  "D/Ch/Native/Native_integration.goose"
  "D/Ch/Native/Native_pool.integration.goose"
  "D/Ch/Native/Native_test.goose"
  "D/Ch/Native/Compression/NativeCompression.goose"
  "D/Ch/Native/Compression/NativeCompression.build"
  "D/Ch/Native/Compression/ffi/zstd.c"
  "D/Rd/Rd.goose"
  "D/Rd/Redis_test.goose"
  "D/Rd/Redis_integration.goose"
  "D/Rd/Redis_cluster_integration.goose"
  "D/Pg/Pg.goose"
  "D/Pg/README.md"
  "D/Pg/Session/PgSession.goose"
  "D/Pg/PostgreSQL_integration.goose"
  "D/Pg/PostgreSQL_pool_test.goose"
  "D/Pg/PostgreSQL_pool_server.integration.goose"
  "D/Pg/PostgreSQL_test.goose"
  "D/Tt/Tt.goose"
  "D/Tt/README.md"
  "D/Tt/Tarantool_test.goose"
  "D/Tt/Tarantool_reconnect.integration.goose"
  "D/Tt/Tarantool_migration.integration.goose"
  "F/F.goose"
  "F/Float_test.goose"
  "I/I.goose"
  "I/Integer_test.goose"
  "L/L.goose"
  "L/File_test.goose"
  "L/log/LLog.goose"
  "L/log_test.goose"
  "L/Process/LProcess.goose"
  "L/Process_test.goose"
  "M/M.goose"
  "M/Map_test.goose"
  "M/StructMapperCollections_test.goose"
  "M/Struct_codegen.go"
  "M/Struct_codegen_test.go"
  "M/StructMapper_test.goose"
  "S/S.goose"
  "S/CB63_test.goose"
  "S/String_test.goose"
  "T/T.goose"
  "T/Time_test.goose"
  "W2/W2.goose"
  "W2/W2_test.goose"
  "W2/GooseInputBinding_test.goose"
  "W2/README.md"
  "W2/codegen.go"
  "W2/codegen_test.go"
  "W2/goose_graphql.go"
  "W2/goose_graphql_test.go"
  "W2/goose_source.go"
  "X/X.goose"
  "X/Any_test.go"
  "X/Conversion_test.goose"
  "Z/Z.goose"
  "Z/ZTemplate_bench_test.go"
  "Z/ZTemplate_benchmark.goose"
  "Z/z_template_benchmark_32.html"
  "Z/ZTemplate_test.goose"
  "smoke_test.goose"
  "goose/tests/core_test.goose"
  "scripts/goose.mjs"
  "scripts/generate_goose_unicode_case.go"
  "scripts/verify-goose-port.sh"
  "scripts/goose-repo-state.sh"
  "scripts/goose-fetch-primary.sh"
  "scripts/goose-publish.sh"
)

case "$action" in
  stage)
    verify_primary
    if ! git diff --cached --quiet; then
      echo "Refusing to stage: the index already contains changes." >&2
      exit 1
    fi
    stage_paths=()
    for allowed in "${allowed_paths[@]}"; do
      if [[ -e "$allowed" || -L "$allowed" ]] || git ls-files --error-unmatch -- "$allowed" >/dev/null 2>&1; then
        stage_paths+=("$allowed")
      fi
    done
    ((${#stage_paths[@]})) || { echo "Refusing to stage: no allowed paths exist." >&2; exit 1; }
    git add -- "${stage_paths[@]}"
    git diff --cached --check
    git status --short
    git diff --cached --stat
    ;;
  review)
    git diff --cached --check
    if (( $# )); then git diff --cached -- "$@"; else git diff --cached --; fi
    ;;
  commit)
    verify_primary
    staged="$(git diff --cached --name-only)"
    [[ -n "$staged" ]] || { echo "Refusing to commit: nothing is staged." >&2; exit 1; }
    while IFS= read -r path; do
      found=0
      for allowed in "${allowed_paths[@]}"; do
        [[ "$path" == "$allowed" ]] && found=1
      done
      ((found)) || { echo "Refusing to commit unrelated staged path: $path" >&2; exit 1; }
    done <<< "$staged"
    if [[ -z "$message" ]]; then
      package=""
      while IFS= read -r path; do
        if [[ "$path" =~ ^([A-Z][A-Z0-9]*)/.*\.goose$ ]]; then
          if [[ -n "$package" && "$package" != "${BASH_REMATCH[1]}" ]]; then
            package="multiple packages"
            break
          fi
          package="${BASH_REMATCH[1]}"
        fi
      done <<< "$staged"
      symbols=()
      while IFS= read -r line; do
        if [[ "$line" =~ ^\+fn[[:space:]]+([A-Za-z0-9_]+) ]]; then
          symbol="${BASH_REMATCH[1]}"
          found_symbol=0
          for existing in "${symbols[@]}"; do
            [[ "$existing" == "$symbol" ]] && found_symbol=1
          done
          ((found_symbol)) || symbols+=("$symbol")
        fi
      done < <(git diff --cached --unified=0 -- '*.goose')
      if ((${#symbols[@]})); then
        shown="${symbols[0]}"
        extra=0
        for ((i = 1; i < ${#symbols[@]}; i++)); do
          if ((i < 2)); then shown+=", ${symbols[i]}"; else ((extra += 1)); fi
        done
        message="Add Goose ${package:-port} APIs: ${shown}"
        ((extra)) && message+=" (+${extra})"
      else
        tree="$(git write-tree)"
        message="Update Goose ${package:-port} (${tree:0:7})"
      fi
      echo "Generated commit message: ${message}"
    fi
    git diff --cached --check
    git commit -m "$message"
    ;;
  check)
    bash -n "$0"
    echo "Goose publish script syntax: ok"
    ;;
  push)
    verify_primary
    git push origin master
    ;;
  *)
    echo "Usage: make goose-publish action=stage|review|commit|push [msg=\"commit message\"]" >&2
    exit 2
    ;;
esac
