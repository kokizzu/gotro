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
  "F/Float_test.go"
  "Makefile"
  "goose/README.md"
  "goose/A/A.goose"
  "goose/B/B.goose"
  "goose/C/C.goose"
  "goose/D/D.goose"
  "goose/F/F.goose"
  "goose/I/I.goose"
  "goose/L/L.goose"
  "goose/M/M.goose"
  "goose/S/S.goose"
  "goose/T/T.goose"
  "goose/X/X.goose"
  "goose/Z/Z.goose"
  "goose/tests/array_test.goose"
  "goose/tests/base63_test.goose"
  "goose/tests/conversion_test.goose"
  "goose/tests/database_test.goose"
  "goose/tests/core_test.goose"
  "goose/tests/file_test.goose"
  "goose/tests/map_test.goose"
  "goose/tests/smoke_test.goose"
  "goose/tests/string_test.goose"
  "goose/tests/template_test.goose"
  "goose/tests/time_test.goose"
  "scripts/goose.mjs"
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
    git add -- "${allowed_paths[@]}"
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
    [[ -n "$message" ]] || { echo 'Usage: make goose-publish action=commit msg="commit message"' >&2; exit 1; }
    staged="$(git diff --cached --name-only)"
    [[ -n "$staged" ]] || { echo "Refusing to commit: nothing is staged." >&2; exit 1; }
    while IFS= read -r path; do
      found=0
      for allowed in "${allowed_paths[@]}"; do
        [[ "$path" == "$allowed" ]] && found=1
      done
      ((found)) || { echo "Refusing to commit unrelated staged path: $path" >&2; exit 1; }
    done <<< "$staged"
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
