#!/usr/bin/env bash
set -euo pipefail

branch=$(git branch --show-current)
origin=$(git remote get-url origin)
default_ref=$(git symbolic-ref --short refs/remotes/origin/HEAD)

if [[ "$branch" != "master" ]]; then
  echo "Refusing to fetch for publication from non-primary branch: $branch" >&2
  exit 1
fi
if [[ "$default_ref" != "origin/master" ]]; then
  echo "Refusing to fetch: origin default is $default_ref, expected origin/master" >&2
  exit 1
fi
case "$origin" in
  https://github.com/kokizzu/gotro.git|https://github.com/kokizzu/gotro|git@github.com:kokizzu/gotro.git|git@github.com:kokizzu/gotro|ssh://git@github.com/kokizzu/gotro.git|ssh://git@github.com/kokizzu/gotro) ;;
  *) echo "Refusing to fetch unexpected upstream repository identity" >&2; exit 1 ;;
esac

git fetch --no-tags origin master
