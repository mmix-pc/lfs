#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../paths.sh"

fail() {
    echo "initramfs: $*" >&2
    exit 1
}

# Hold the selected tree until the archive has finished reading its files.
[[ -d "$IMAGE_BUILD_DIR" ]] || { echo "Missing image build directory: $IMAGE_BUILD_DIR" >&2; exit 1; }
exec {lock}<"$IMAGE_BUILD_DIR"
flock --shared "$lock"
rootfs="$IMAGE_BUILD_DIR/rootfs"
[[ -d "$rootfs" ]] || fail "missing production tree: $rootfs"
rootfs=$(realpath -e -- "$rootfs")
[[ -n "$(find "$rootfs" -mindepth 1 -printf x -quit)" ]] || fail 'empty production tree'
# Resolve the metadata beside this exact generation while holding the tree lock.
generation=$(dirname -- "$rootfs")
devices="$generation/devices.tsv"
[[ -f "$devices" ]] || fail 'missing rootfs generation metadata; run make rootfs'

mkdir -p "$OUT_DIR/.image-locks"
exec {publication_lock}>"$OUT_DIR/.image-locks/$IMAGE"
flock --exclusive "$publication_lock"
[[ ! -L "$IMAGE_OUT_DIR" ]] || fail "image output must not be a symlink: $IMAGE_OUT_DIR"
[[ ! -e "$IMAGE_OUT_DIR" || -d "$IMAGE_OUT_DIR" ]] || fail "invalid image output: $IMAGE_OUT_DIR"

publication=$(mktemp -d "$OUT_DIR/.$IMAGE-publication.XXXXXX")
work=
cleanup() {
    [[ -z "$work" ]] || rm -rf -- "$work"
    rm -rf -- "$publication"
}
trap cleanup EXIT
chmod 0755 "$publication"
work=$(mktemp -d "$TMP_DIR/initramfs.XXXXXX")

# Snapshot only a successfully published kernel, excluding concurrent Kbuild writes.
[[ -d "$BUILD_DIR/lfs" ]] || fail 'missing kernel build; run make linux'
exec {kernel_lock}>"$BUILD_DIR/lfs/.linux-build.lock"
flock --shared "$kernel_lock"
kernel="$BUILD_DIR/lfs/linux/boot/vmlinux"
[[ -s "$kernel" ]] || fail 'missing published kernel; run make linux'
cp --reflink=auto -- "$kernel" "$publication/vmlinux"
chmod 0644 "$publication/vmlinux"
exec {kernel_lock}>&-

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

gzip -nc -- "$work/rootfs.cpio" > "$publication/rootfs.cpio.gz"
chmod 0644 "$publication/rootfs.cpio.gz"

# Exchange the complete pair; failures before this point preserve the old image.
if [[ -e "$IMAGE_OUT_DIR" ]]; then
    mv -T --exchange --no-copy -- "$publication" "$IMAGE_OUT_DIR"
else
    mv -T --no-copy -- "$publication" "$IMAGE_OUT_DIR"
fi
