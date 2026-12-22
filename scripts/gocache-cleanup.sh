#!/usr/bin/env bash
set -euo pipefail

usage() {
  echo "Usage: $0 info | plan MANIFEST | preview MANIFEST | apply MANIFEST | verify MANIFEST" >&2
  exit 2
}

[[ $# -ge 1 ]] || usage
mode=$1
shift

if [[ $mode == info ]]; then
  [[ $# -eq 0 ]] || usage
  cache=$(go env GOCACHE)
  version=$(go env GOVERSION)
  printf 'Go: %s\nGOCACHE: %s\n' "$version" "$cache"
  if [[ -d $cache ]]; then
    du -s -B1 -- "$cache"
  else
    echo 'Shared Go cache does not exist yet.'
  fi
  exit 0
fi

[[ $# -eq 1 ]] || usage
manifest=$1
exceptions="${manifest}.exceptions.tsv"
[[ $manifest == /* && $manifest != *$'\t'* && $manifest != *$'\n'* ]] || {
  echo 'Manifest path must be an absolute path without tabs or newlines.' >&2
  exit 2
}

cache_processes() {
  local name found=0 output
  for name in go compile asm link goose; do
    if output=$(pgrep -a -x "$name" 2>/dev/null); then
      printf '%s\n' "$output" >&2
      found=1
    fi
  done
  if (( found )); then
    echo 'Cleanup stopped: a Go/Goose tool process may be using a build cache.' >&2
    return 1
  fi
}

is_gotro_root() {
  [[ $1 == /tmp/gotro* && ${1#/tmp/} != */* ]]
}

bad_shards_for_root() {
  local root=$1 uid=$2
  find "$root" -regextype posix-extended -mindepth 2 -maxdepth 2 \
    ! \( -type f -uid "$uid" -regex '.*/[0-9a-f]{2}/[0-9a-f]{64}-[ad]' \) \
    -printf '%h\n'
}

allocated_bytes() {
  local output
  output=$(du -s -B1 -- "$1")
  printf '%s\n' "${output%%$'\t'*}"
}

exception_row() {
  local path=$1 reason=$2 bytes owner
  if [[ -e $path || -L $path ]]; then
    if bytes=$(allocated_bytes "$path" 2>/dev/null); then
      :
    else
      bytes=unknown
    fi
    owner=$(stat -c %u -- "$path" 2>/dev/null || echo unknown)
  else
    bytes=0
    owner=unknown
  fi
  [[ $path != *$'\t'* && $path != *$'\n'* ]] || {
    echo 'Unsupported tab/newline in scratch path; preserving it.' >&2
    return 1
  }
  printf '%s\t%s\t%s\t%s\n' "$bytes" "$owner" "$reason" "$path" >> "$exceptions_tmp"
}

check_cache_processes() {
  cache_processes
}

case $mode in
  info)
    usage
    ;;
  plan)
    [[ ! -e $manifest && ! -e $exceptions ]] || {
      echo "Refusing to overwrite an existing cleanup plan: $manifest" >&2
      exit 1
    }
    mkdir -p -- "${manifest%/*}"
    manifest_tmp="${manifest}.tmp.$$"
    exceptions_tmp="${exceptions}.tmp.$$"
    trap 'rm -f -- "$manifest_tmp" "$exceptions_tmp"' EXIT
    check_cache_processes
    printf '# gotro-gocache-cleanup-v1\n' > "$manifest_tmp"
    printf '# allocated_bytes\towner_uid\treason\tpreserved_path\n' > "$exceptions_tmp"
    uid=$(id -u)
    roots=0
    cache_roots=0
    selected_shards=0
    selected_bytes=0
    preserved=0

    shopt -s nullglob dotglob
    for root in /tmp/gotro*; do
      [[ -e $root || -L $root ]] || continue
      roots=$((roots + 1))
      if [[ ! -d $root || -L $root ]]; then
        exception_row "$root" 'top-level entry is not a regular Go cache directory'
        preserved=$((preserved + 1))
        continue
      fi
      if [[ ! -O $root ]]; then
        exception_row "$root" 'cache root is not owned by the current user'
        preserved=$((preserved + 1))
        continue
      fi
      trim="$root/trim.txt"
      if [[ ! -f $trim || -L $trim || ! -O $trim ]]; then
        exception_row "$root" 'no current-user Go cache trim marker; preserved whole root'
        preserved=$((preserved + 1))
        continue
      fi
      trim_value=$(<"$trim")
      if [[ ! $trim_value =~ ^[0-9]+$ ]]; then
        exception_row "$root" 'trim marker is not the Go cache timestamp format; preserved whole root'
        preserved=$((preserved + 1))
        continue
      fi

      cache_roots=$((cache_roots + 1))
      pure_root=1
      shards=()
      bad_output=$(bad_shards_for_root "$root" "$uid")
      declare -A bad_shards=()
      while IFS= read -r bad_shard; do
        [[ -n $bad_shard ]] && bad_shards["$bad_shard"]=1
      done <<< "$bad_output"
      children=("$root"/*)
      for child in "${children[@]}"; do
        [[ $child == "$trim" ]] && continue
        base=${child##*/}
        if [[ -d $child && ! -L $child && $base =~ ^[0-9a-f]{2}$ ]]; then
          if [[ -O $child && -z ${bad_shards[$child]+present} ]]; then
            shards+=("$child")
          else
            exception_row "$child" 'two-character shard contains non-cache, nested, symlinked, or foreign-owned entries; preserved'
            preserved=$((preserved + 1))
            pure_root=0
          fi
        else
          exception_row "$child" 'root entry is not a recognized Go cache shard; preserved'
          preserved=$((preserved + 1))
          pure_root=0
        fi
      done
      unset bad_shards

      if (( ${#shards[@]} > 0 )); then
        shard_sizes=$(du -s -B1 -- "${shards[@]}")
        while IFS=$'\t' read -r bytes shard; do
          [[ -n $shard && $bytes =~ ^[0-9]+$ ]] || continue
          printf 'D\t%s\t%s\t%s\n' "$bytes" "$uid" "$shard" >> "$manifest_tmp"
          selected_shards=$((selected_shards + 1))
          selected_bytes=$((selected_bytes + bytes))
        done <<< "$shard_sizes"
      fi
      bytes=$(allocated_bytes "$trim")
      printf 'F\t%s\t%s\t%s\n' "$bytes" "$uid" "$trim" >> "$manifest_tmp"
      selected_bytes=$((selected_bytes + bytes))
      if (( pure_root )); then
        printf 'R\t0\t%s\t%s\n' "$uid" "$root" >> "$manifest_tmp"
      fi
    done

    check_cache_processes
    mv -- "$manifest_tmp" "$manifest"
    mv -- "$exceptions_tmp" "$exceptions"
    trap - EXIT
    checksum=$(sha256sum -- "$manifest" | cut -d ' ' -f 1)
    printf 'Plan: %s\nExceptions: %s\n' "$manifest" "$exceptions"
    printf 'Roots scanned: %s; marked Go caches: %s; cache shards selected: %s\n' "$roots" "$cache_roots" "$selected_shards"
    printf 'Selected allocated bytes (including cache directory entries): %s\nPreserved exception paths: %s\nManifest SHA-256: %s\n' "$selected_bytes" "$preserved" "$checksum"
    ;;
  preview|apply|verify)
    [[ -f $manifest && ! -L $manifest ]] || {
      echo "Cleanup manifest is missing or not a regular file: $manifest" >&2
      exit 1
    }
    rows=0
    present=0
    absent=0
    expected_bytes=0
    current_uid=$(id -u)
    planned_shards=()
    declare -A planned_roots=()
    declare -A planned_shard_set=()
    while IFS=$'\t' read -r kind bytes owner path; do
      [[ -n $kind && $kind != \#* ]] || continue
      [[ $bytes =~ ^[0-9]+$ && $owner =~ ^[0-9]+$ && $path == /tmp/gotro* && $path != *$'\t'* && $path != *$'\n'* ]] || {
        echo 'Malformed or out-of-scope manifest row; refusing the cleanup.' >&2
        exit 1
      }
      rows=$((rows + 1))
      expected_bytes=$((expected_bytes + bytes))
      case $kind in
        D)
          is_gotro_root "${path%/*}" && [[ ${path##*/} =~ ^[0-9a-f]{2}$ ]] || { echo "Invalid cache shard path: $path" >&2; exit 1; }
          if [[ ! -e $path && ! -L $path ]]; then
            absent=$((absent + 1))
            continue
          fi
          [[ $owner == "$current_uid" && -d $path && ! -L $path && -O $path && -O "${path%/*}" ]] || { echo "Cache shard changed or ownership differed: $path" >&2; exit 1; }
          planned_shards+=("$path")
          planned_shard_set["$path"]=1
          planned_roots["${path%/*}"]=1
          ;;
        F)
          [[ ${path##*/} == trim.txt ]] && is_gotro_root "${path%/*}" || { echo "Invalid trim marker path: $path" >&2; exit 1; }
          if [[ ! -e $path && ! -L $path ]]; then
            absent=$((absent + 1))
            continue
          fi
          [[ $owner == "$current_uid" && -f $path && ! -L $path && -O $path && $(<"$path") =~ ^[0-9]+$ ]] || { echo "Trim marker changed or ownership differed: $path" >&2; exit 1; }
          ;;
        R)
          is_gotro_root "$path" || { echo "Invalid cache root path: $path" >&2; exit 1; }
          if [[ ! -e $path && ! -L $path ]]; then
            absent=$((absent + 1))
            continue
          fi
          [[ $owner == "$current_uid" && -d $path && ! -L $path && -O $path ]] || { echo "Cache root changed or ownership differed: $path" >&2; exit 1; }
          ;;
        *)
          echo "Unknown manifest entry type: $kind" >&2
          exit 1
          ;;
      esac
      present=$((present + 1))
    done < "$manifest"

    for root in "${!planned_roots[@]}"; do
      bad_output=$(bad_shards_for_root "$root" "$current_uid")
      while IFS= read -r bad_shard; do
        if [[ -n $bad_shard && -n ${planned_shard_set[$bad_shard]+present} ]]; then
          echo "A planned cache shard gained an unrecognized entry: $bad_shard" >&2
          exit 1
        fi
      done <<< "$bad_output"
    done

    if [[ $mode == preview ]]; then
      checksum=$(sha256sum -- "$manifest" | cut -d ' ' -f 1)
      printf 'Reviewed selection: %s\nRows: %s present, %s already absent; planned allocated bytes: %s\nManifest SHA-256: %s\n' "$manifest" "$present" "$absent" "$expected_bytes" "$checksum"
      printf 'Preserved exceptions: %s\n' "$exceptions"
      exit 0
    fi

    if [[ $mode == verify ]]; then
      remaining=0
      while IFS=$'\t' read -r kind bytes owner path; do
        [[ -n $kind && $kind != \#* ]] || continue
        if [[ ($kind == D || $kind == F) && (-e $path || -L $path) ]]; then
          printf 'Planned cache path still exists: %s\n' "$path" >&2
          remaining=$((remaining + 1))
        fi
      done < "$manifest"
      [[ -f $exceptions && ! -L $exceptions ]] || {
        echo "Preservation exception record is missing: $exceptions" >&2
        exit 1
      }
      preserved=0
      missing=0
      owner_changed=0
      size_changed=0
      while IFS=$'\t' read -r bytes owner reason path; do
        [[ -n $bytes && $bytes != \#* ]] || continue
        preserved=$((preserved + 1))
        if [[ ! -e $path && ! -L $path ]]; then
          printf 'Preserved exception path is missing: %s\n' "$path" >&2
          missing=$((missing + 1))
          continue
        fi
        if [[ $owner =~ ^[0-9]+$ ]]; then
          actual_owner=$(stat -c %u -- "$path")
          if [[ $actual_owner != "$owner" ]]; then
            printf 'Preserved exception owner changed: %s\n' "$path" >&2
            owner_changed=$((owner_changed + 1))
          fi
        fi
        if [[ $bytes =~ ^[0-9]+$ ]]; then
          actual_bytes=$(allocated_bytes "$path")
          if [[ $actual_bytes != "$bytes" ]]; then
            size_changed=$((size_changed + 1))
            printf 'Preserved exception size changed (%s -> %s allocated bytes): %s\n' "$bytes" "$actual_bytes" "$path" >&2
          fi
        fi
      done < "$exceptions"
      printf 'Planned cache paths remaining: %s; preserved exception paths present: %s; missing: %s; owner changes: %s; size changes: %s\n' "$remaining" "$preserved" "$missing" "$owner_changed" "$size_changed"
      (( remaining == 0 && missing == 0 && owner_changed == 0 )) || exit 1
      exit 0
    fi

    check_cache_processes
    printf 'Applying reviewed manifest: %s\n' "$manifest"
    declare -A shard_groups=()
    declare -A shard_group_counts=()
    declare -A shard_group_bytes=()
    markers=()
    marker_bytes=0
    roots_to_remove=()
    while IFS=$'\t' read -r kind bytes owner path; do
      [[ -n $kind && $kind != \#* ]] || continue
      case $kind in
        D)
          if [[ -e $path || -L $path ]]; then
            root=${path%/*}
            if [[ -z ${shard_group_counts["$root"]+present} ]]; then
              shard_groups["$root"]=''
              shard_group_counts["$root"]=0
              shard_group_bytes["$root"]=0
            fi
            shard_groups["$root"]+="$path"$'\n'
            shard_group_counts["$root"]=$(( ${shard_group_counts["$root"]} + 1 ))
            shard_group_bytes["$root"]=$(( ${shard_group_bytes["$root"]} + bytes ))
          fi
          ;;
        F)
          if [[ -e $path || -L $path ]]; then
            markers+=("$path")
            marker_bytes=$((marker_bytes + bytes))
          fi
          ;;
        R)
          roots_to_remove+=("$path")
          ;;
      esac
    done < "$manifest"

    removed=0
    removed_bytes=0
    for root in "${!shard_groups[@]}"; do
      shard_paths=()
      while IFS= read -r path; do
        [[ -n $path ]] && shard_paths+=("$path")
      done <<< "${shard_groups[$root]}"
      if (( ${#shard_paths[@]} > 0 )); then
        rm -r -- "${shard_paths[@]}"
        group_count=${shard_group_counts["$root"]}
        group_bytes=${shard_group_bytes["$root"]}
        removed=$((removed + group_count))
        removed_bytes=$((removed_bytes + group_bytes))
      fi
    done
    if (( ${#markers[@]} > 0 )); then
      rm -f -- "${markers[@]}"
      removed=$((removed + ${#markers[@]}))
      removed_bytes=$((removed_bytes + marker_bytes))
    fi
    for root in "${roots_to_remove[@]}"; do
      if [[ -d $root && ! -L $root ]]; then
        if rmdir -- "$root" 2>/dev/null; then
          removed=$((removed + 1))
        else
          printf 'Preserved cache root because it now contains an unplanned entry: %s\n' "$root" >&2
        fi
      fi
    done
    remaining=0
    while IFS=$'\t' read -r kind bytes owner path; do
      [[ -n $kind && $kind != \#* ]] || continue
      if [[ $kind == D || $kind == F ]]; then
        if [[ -e $path || -L $path ]]; then
          printf 'Planned cache path remains after apply: %s\n' "$path" >&2
          remaining=$((remaining + 1))
        fi
      elif [[ $kind == R && -d $path && ! -L $path ]]; then
        printf 'Preserved root with an unplanned entry: %s\n' "$path" >&2
      fi
    done < "$manifest"
    (( remaining == 0 )) || exit 1
    printf 'Removed planned entries: %s; recorded allocated bytes: %s\n' "$removed" "$removed_bytes"
    ;;
  *)
    usage
    ;;
esac
