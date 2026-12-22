#!/usr/bin/env bash
set -euo pipefail

usage() {
  echo "Usage: $0 plan|apply|verify /tmp/gotro-postgres-tls-<exact-id>" >&2
  exit 2
}

[[ $# -eq 2 ]] || usage
mode=$1
directory=$2

if [[ $mode == verify ]]; then
  if [[ -e $directory || -L $directory ]]; then
    echo "Fixture still exists: $directory" >&2
    exit 1
  fi
  echo "Fixture absent: $directory"
  exit 0
fi

[[ $mode == plan || $mode == apply ]] || usage
prefix=/tmp/gotro-postgres-tls-
[[ $directory == "$prefix"* ]] || {
  echo 'Refusing a path outside the generated PostgreSQL TLS test fixture namespace.' >&2
  exit 1
}
suffix=${directory#"$prefix"}
[[ $suffix =~ ^[[:alnum:]]+$ ]] || {
  echo 'Refusing a fixture path that is not one exact generated directory.' >&2
  exit 1
}
[[ -d $directory && ! -L $directory ]] || {
  echo "Refusing a missing, non-directory, or symlink fixture: $directory" >&2
  exit 1
}

owner=$(stat -c '%u' -- "$directory")
mode_bits=$(stat -c '%a' -- "$directory")
current_uid=$(id -u)
[[ $owner == "$current_uid" && $mode_bits == 700 ]] || {
  echo "Refusing fixture with unexpected owner or mode: $directory" >&2
  exit 1
}

entries=$(find "$directory" -mindepth 1 -maxdepth 1 -printf '%f\n' | sort)
[[ $entries == $'server.key\nserver.pem' ]] || {
  echo "Refusing fixture with unexpected contents: $directory" >&2
  exit 1
}
key="$directory/server.key"
certificate="$directory/server.pem"
for file in "$key" "$certificate"; do
  [[ -f $file && ! -L $file ]] || {
    echo "Refusing a non-regular fixture file: $file" >&2
    exit 1
  }
  file_owner=$(stat -c '%u' -- "$file")
  [[ $file_owner == "$current_uid" ]] || {
    echo "Refusing a fixture file with a different owner: $file" >&2
    exit 1
  }
done
rg -q '^-----BEGIN (RSA )?PRIVATE KEY-----$' "$key" || {
  echo "Refusing a key file that is not a generated PEM private key: $key" >&2
  exit 1
}
rg -q '^-----BEGIN CERTIFICATE-----$' "$certificate" || {
  echo "Refusing a certificate file that is not a generated PEM certificate: $certificate" >&2
  exit 1
}

if pgrep -f 'D/Pg/PostgreSQL_integration\.goose|scripts/goose\.mjs test-postgres-integration' >/dev/null 2>&1; then
  echo 'Refusing cleanup while a PostgreSQL integration consumer is running.' >&2
  exit 1
else
  pgrep_status=$?
  [[ $pgrep_status -eq 1 ]] || {
    echo "Could not verify PostgreSQL integration consumers (pgrep status $pgrep_status)." >&2
    exit 1
  }
fi

key_bytes=$(stat -c '%s' -- "$key")
certificate_bytes=$(stat -c '%s' -- "$certificate")
printf 'Reviewed fixture: %s\n' "$directory"
printf 'Owner/mode: %s/%s\n' "$owner" "$mode_bits"
printf 'Selected files: %s (%s bytes), %s (%s bytes)\n' \
  "$key" "$key_bytes" "$certificate" "$certificate_bytes"
printf 'Total file bytes: %s\n' "$((key_bytes + certificate_bytes))"

if [[ $mode == apply ]]; then
  rm -- "$key" "$certificate"
  rmdir -- "$directory"
  printf 'Removed exact fixture: %s\n' "$directory"
fi
