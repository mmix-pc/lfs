#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../paths.sh"

fail() {
    echo "image: $*" >&2
    exit 1
}

# Hold the selected tree until every requested format has consumed its files.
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
cleanup() {
    rm -rf -- "$publication"
}
trap cleanup EXIT
chmod 0755 "$publication"

# Snapshot only a successfully published kernel, excluding concurrent Kbuild writes.
[[ -d "$BUILD_DIR/packages" ]] || fail 'missing kernel build; run make linux'
exec {kernel_lock}>"$BUILD_DIR/packages/.linux-build.lock"
flock --shared "$kernel_lock"
kernel="$BUILD_DIR/packages/linux/boot/vmlinux"
[[ -s "$kernel" ]] || fail 'missing published kernel; run make linux'
cp --reflink=auto -- "$kernel" "$publication/vmlinux"
chmod 0644 "$publication/vmlinux"
exec {kernel_lock}>&-

[[ ${IMAGE_FORMATS:-initramfs} != *$'\n'* ]] || fail 'image formats must be on one line'
read -r -a formats <<< "${IMAGE_FORMATS-initramfs}"
[[ ${#formats[@]} -gt 0 ]] || fail 'select at least one image format'
declare -A selected=()
for format in "${formats[@]}"; do
    [[ ! -v "selected[$format]" ]] || fail "duplicate image format: $format"
    selected[$format]=1
    case "$format" in
        initramfs)
            bash "$project_root/scripts/lfs/make-initramfs.sh" \
                "$rootfs" "$devices" "$publication/rootfs.cpio.gz"
            ;;
        disk)
            python3 "$project_root/scripts/lfs/make-ext4.py" \
                "$rootfs" "$generation/manifest.tsv" "$publication/rootfs.ext4" \
                "${DISK_SIZE_MIB:-4096}"
            ;;
        *) fail "unknown image format: $format" ;;
    esac
done

# Exchange the complete artifact set; failures before this point preserve the old image.
if [[ -e "$IMAGE_OUT_DIR" ]]; then
    mv -T --exchange --no-copy -- "$publication" "$IMAGE_OUT_DIR"
else
    mv -T --no-copy -- "$publication" "$IMAGE_OUT_DIR"
fi
