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

[[ ${IMAGE_FORMATS:-ext4} != *$'\n'* ]] || fail 'image formats must be on one line'
read -r -a formats <<< "${IMAGE_FORMATS-ext4}"
[[ ${#formats[@]} -gt 0 ]] || fail 'select at least one image format'
if [[ $BOOT_MODE == grub ]]; then
    [[ " ${formats[*]} " == *' ext4 '* ]] || fail 'GRUB boot requires the ext4 image format'
    for artifact in boot/vmlinux boot/grub/grub.cfg boot/grub/core.elf; do
        [[ -s "$rootfs/$artifact" ]] || fail "missing GRUB boot content: $artifact; rebuild the image rootfs with GRUB selected"
    done
    cp --reflink=auto -- "$rootfs/boot/vmlinux" "$publication/vmlinux"
    cp --reflink=auto -- "$rootfs/boot/grub/core.elf" "$publication/grub.elf"
    firmware="$QEMU_PREFIX/share/qemu/mmix-virt.bin"
    [[ -s "$firmware" ]] || fail "missing MMIX firmware: $firmware; run make qemu"
    cp --reflink=auto -- "$firmware" "$publication/firmware.bin"
else
    # Snapshot only the published kernel, excluding concurrent Kbuild writes.
    [[ -d "$BUILD_DIR/packages" ]] || fail 'missing kernel build; run make linux'
    exec {kernel_lock}>"$BUILD_DIR/packages/.linux-build.lock"
    flock --shared "$kernel_lock"
    kernel="${IMAGE_KERNEL:-$BUILD_DIR/packages/linux/boot/vmlinux}"
    [[ -s "$kernel" ]] || fail 'missing published kernel; run make linux'
    cp --reflink=auto -- "$kernel" "$publication/vmlinux"
    exec {kernel_lock}>&-
fi
chmod 0644 "$publication/"*
python3 "$project_root/scripts/lfs/boot_metadata.py" metadata "$IMAGE" "$BOOT_MODE" > "$publication/boot.json"
chmod 0644 "$publication/boot.json"

declare -A selected=()
for format in "${formats[@]}"; do
    [[ ! -v "selected[$format]" ]] || fail "duplicate image format: $format"
    selected[$format]=1
    case "$format" in
        initramfs)
            bash "$project_root/scripts/lfs/make-initramfs.sh" \
                "$rootfs" "$devices" "$publication/rootfs.cpio.gz"
            ;;
        ext4)
            disk_size=${DISK_SIZE_MIB:-4096}
            if [[ ! $disk_size =~ ^[1-9][0-9]{0,6}$ ]]; then
                fail 'DISK_SIZE_MIB must be a positive integer'
            fi
            filesystem_size=$(python3 "$project_root/scripts/lfs/disk_layout.py" \
                filesystem-size "$disk_size" "$BOOT_MODE")
            boot_args=()
            [[ $BOOT_MODE != grub ]] || boot_args+=("$publication/grub.elf")
            python3 "$project_root/scripts/lfs/make-ext4.py" \
                "$rootfs" "$generation/manifest.tsv" "$publication/rootfs.ext4" \
                "$filesystem_size"
            python3 "$project_root/scripts/lfs/make-gpt.py" \
                "$publication/rootfs.ext4" "$publication/disk.img" "$IMAGE" "$disk_size" "${boot_args[@]}"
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
