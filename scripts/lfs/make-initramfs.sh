#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../paths.sh"

fail() {
    echo "initramfs: $*" >&2
    exit 1
}

# Hold the selected tree until the archive has finished reading its files.
[[ -d "$BUILD_DIR" ]] || { echo "Missing build directory: $BUILD_DIR" >&2; exit 1; }
exec {lock}<"$BUILD_DIR"
flock --shared "$lock"
rootfs="$BUILD_DIR/rootfs"
[[ -d "$rootfs" ]] || fail "missing production tree: $rootfs"
rootfs=$(realpath -e -- "$rootfs")
[[ -n "$(find "$rootfs" -mindepth 1 -printf x -quit)" ]] || fail 'empty production tree'
# Resolve the metadata beside this exact generation while holding the tree lock.
generation=$(dirname -- "$rootfs")
devices="$generation/devices.tsv"
[[ -f "$devices" ]] || fail 'missing rootfs generation metadata; run make rootfs'

mkdir -p "$OUT_DIR"
image=$(mktemp "$OUT_DIR/.rootfs.XXXXXX")
work=$(mktemp -d "$TMP_DIR/initramfs.XXXXXX") || { rm -f "$image"; exit 1; }
trap 'rm -rf -- "$work"; rm -f -- "$image"' EXIT

generator="$BUILD_DIR/lfs/linux/usr/gen_init_cpio"
if [[ ! -x "$generator" ]]; then
    generator="$work/gen_init_cpio"
    cc -O2 "$LINUX_SOURCE/usr/gen_init_cpio.c" -o "$generator"
fi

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

gzip -nc -- "$work/rootfs.cpio" > "$image"
mv -fT -- "$image" "$OUT_DIR/rootfs.cpio.gz"
