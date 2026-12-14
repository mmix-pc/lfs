#!/usr/bin/env bash
set -euo pipefail

[[ $# == 3 ]] || { echo 'Expected rootfs, device metadata and output paths' >&2; exit 2; }
source "$(dirname "$0")/../lib/paths.sh"

workspace_begin
rootfs=$1
devices=$2
output=$3
work=$(mktemp -d "$TMP_DIR/initramfs.XXXXXX")
trap 'rm -rf -- "$work"' EXIT
fail() { echo "initramfs: $*" >&2; exit 1; }

generator="$work/gen_init_cpio"
bash "$project_root/recipes/linux/build-initramfs-tool.sh" "$generator"

cd "$rootfs"
declare -A emitted=()
# Put each device's parent directories before the device for kernel unpacking.
emit_parent() {
    local path=$1 mode
    [[ "$path" != . ]] || return 0
    if [[ -v "emitted[$path]" ]]; then
        [[ "${emitted[$path]}" == dir ]] || fail "device used as directory: $path"
        return
    fi
    emit_parent "$(dirname -- "$path")"
    [[ -d "$path" && ! -L "$path" ]] || fail "missing staged directory: $path"
    mode=$(stat -c %a -- "$path")
    printf 'dir %s %s 0 0\n' "$path" "$mode"
    emitted[$path]=dir
}

while read -r type path mode numbers extra; do
    [[ "$type" == char ]] || continue
    [[ "$path" =~ ^[a-zA-Z0-9._+/-]+$ && "/$path/" != *//* &&
        "/$path/" != */../* && "/$path/" != */./* ]] || fail "invalid device path: $path"
    [[ "$mode" =~ ^[0-7]{4}$ && "$numbers" =~ ^(0|[1-9][0-9]{0,3}):(0|[1-9][0-9]{0,6})$ &&
        -z "$extra" ]] || fail "invalid device metadata: $path"
    major=${numbers%:*}
    minor=${numbers#*:}
    (( major < 4096 && minor < 1048576 )) || fail "invalid device numbers: $numbers"
    emit_parent "$(dirname -- "$path")"
    [[ ! -v "emitted[$path]" ]] || fail "duplicate device: $path"
    if [[ -e "$path" || -L "$path" ]]; then
        expected=$(printf '%o:%x:%x' "$mode" "$major" "$minor")
        [[ ! -L "$path" && -c "$path" && "$(stat -c '%a:%t:%T' -- "$path")" == "$expected" ]] ||
            fail "staged entry conflicts with device: $path"
    fi
    printf 'nod %s %s 0 0 c %s %s\n' "$path" "$mode" "$major" "$minor"
    emitted[$path]=char
done < "$devices" > "$work/devices.list"

# Append staged entries to the same newc archive, preserving arbitrary filenames and hard links.
"$generator" -o "$work/rootfs.cpio" "$work/devices.list"
find . -print0 | LC_ALL=C sort -z | while IFS= read -r -d '' entry; do
    [[ -v "emitted[${entry#./}]" ]] || printf '%s\0' "$entry"
done | cpio --null -oA -H newc --force-local -F "$work/rootfs.cpio" --owner=0:0

gzip -nc -- "$work/rootfs.cpio" > "$output"
chmod 0644 "$output"
