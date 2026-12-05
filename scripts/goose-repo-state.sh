#!/usr/bin/env bash
set -euo pipefail

branch=$(git branch --show-current)
upstream=$(git rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null || true)
origin=$(git remote get-url origin)
default_ref=$(git symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null || true)

case "$origin" in
  https://github.com/*) remote="github.com/${origin#https://github.com/}" ;;
  git@github.com:*) remote="github.com/${origin#git@github.com:}" ;;
  ssh://git@github.com/*) remote="github.com/${origin#ssh://git@github.com/}" ;;
  *) remote="(non-GitHub remote; URL hidden)" ;;
esac

printf 'branch: %s\n' "$branch"
printf 'origin: %s\n' "$remote"
printf 'origin default: %s\n' "${default_ref:-unknown}"
printf 'tracked upstream: %s\n' "${upstream:-none}"
git status --short --branch
if [[ -n "$upstream" ]]; then
  printf 'ahead/behind (local/remote): '
  git rev-list --left-right --count "HEAD...$upstream"
  printf 'remote commits not in local branch:\n'
  git log --oneline "HEAD..$upstream"
  printf 'paths changed upstream:\n'
  git diff --name-status "HEAD..$upstream"
fi
