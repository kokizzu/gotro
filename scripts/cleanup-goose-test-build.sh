#!/usr/bin/env bash
set -euo pipefail

usage() {
  echo "Usage: $0 plan|apply|verify /tmp/gotro-redis-cluster-pool-<exact-id>" >&2
  exit 2
}

[[ $# -eq 2 ]] || usage
mode=$1
directory=$2

if [[ $mode == verify ]]; then
  if [[ -e $directory || -L $directory ]]; then
    echo "Test build still exists: $directory" >&2
    exit 1
  fi
  echo "Test build absent: $directory"
  exit 0
fi

[[ $mode == plan || $mode == apply ]] || usage
prefix=/tmp/gotro-redis-cluster-pool-
[[ $directory == "$prefix"* ]] || {
  echo 'Refusing a path outside the generated Redis Cluster pool test build namespace.' >&2
  exit 1
}
suffix=${directory#"$prefix"}
[[ $suffix =~ ^[[:alnum:]]+$ ]] || {
  echo 'Refusing a test build path that is not one exact generated directory.' >&2
  exit 1
}
[[ -d $directory && ! -L $directory ]] || {
  echo "Refusing a missing, non-directory, or symlink test build: $directory" >&2
  exit 1
}

owner=$(stat -c '%u' -- "$directory")
mode_bits=$(stat -c '%a' -- "$directory")
current_uid=$(id -u)
[[ $owner == "$current_uid" && $mode_bits == 700 ]] || {
  echo "Refusing test build with unexpected owner or mode: $directory" >&2
  exit 1
}

entries=$(find "$directory" -mindepth 1 -maxdepth 1 -printf '%f\n' | sort)
[[ $entries == $'liburing.so\nprogram' ]] || {
  echo "Refusing test build with unexpected contents: $directory" >&2
  exit 1
}
program="$directory/program"
library_link="$directory/liburing.so"
[[ -f $program && ! -L $program && -L $library_link ]] || {
  echo "Refusing test build with unexpected file types: $directory" >&2
  exit 1
}
for file in "$program" "$library_link"; do
  file_owner=$(stat -c '%u' -- "$file")
  [[ $file_owner == "$current_uid" ]] || {
    echo "Refusing a test build entry with a different owner: $file" >&2
    exit 1
  }
done

if pgrep -f -- "^${program}( |$)" >/dev/null 2>&1; then
  echo "Refusing cleanup while a Redis Cluster pool test consumer is running: $program" >&2
  exit 1
else
  pgrep_status=$?
  [[ $pgrep_status -eq 1 ]] || {
    echo "Could not verify Redis Cluster pool test consumers (pgrep status $pgrep_status)." >&2
    exit 1
  }
fi

program_bytes=$(stat -c '%s' -- "$program")
library_link_bytes=$(stat -c '%s' -- "$library_link")
printf 'Reviewed test build: %s\n' "$directory"
printf 'Owner/mode: %s/%s\n' "$owner" "$mode_bits"
printf 'Selected entries: %s (%s bytes), %s (%s bytes)\n' \
  "$program" "$program_bytes" "$library_link" "$library_link_bytes"
printf 'Total entry bytes: %s\n' "$((program_bytes + library_link_bytes))"

if [[ $mode == apply ]]; then
  rm -- "$program" "$library_link"
  rmdir -- "$directory"
  printf 'Removed exact test build: %s\n' "$directory"
fi
