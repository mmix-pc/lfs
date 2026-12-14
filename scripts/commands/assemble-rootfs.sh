#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../lib/paths.sh"
source "$(dirname "$0")/../lib/locks.sh"

image_begin

mkdir -p "$BUILD_DIR/packages" "$IMAGE_BUILD_DIR"
exec {package_reader}>"$BUILD_DIR/packages/.package-lifecycle.lock"
flock --shared "$package_reader"
exec {lock}<"$IMAGE_BUILD_DIR"
flock --exclusive "$lock"

# A generation publishes the tree and its manifest/device metadata together.
work=$(mktemp -d "$IMAGE_BUILD_DIR/.rootfs-generation.XXXXXX")
trap '[[ ! -d "$work" ]] || { chmod -R u+rwX "$work"; rm -rf -- "$work"; }' EXIT
read -r -a packages <<< "${ROOTFS_PACKAGES:?Select packages through make rootfs}"
options=()
if [[ -n "${ROOTFS_INFO_INDEX_TOOL:-}" ]]; then
    options+=(--info-index-tool "$ROOTFS_INFO_INDEX_TOOL")
fi
if [[ $BOOT_MODE == grub ]]; then
    package_lock kernel_lock linux shared
    python3 "$project_root/scripts/tools/prepare-image-boot.py" \
        "${IMAGE_KERNEL:-$BUILD_DIR/packages/linux/boot/vmlinux}" \
        "${IMAGE_GRUB_CONFIG:-$project_root/images/$IMAGE/grub.cfg.in}" "$work/boot-input" "$IMAGE" \
        "$BUILD_DIR/packages/grub/stage/usr/lib/grub/mmix-qemu_virt/core.elf"
    release_build_lock kernel_lock
    options+=(--image-content "$work/boot-input")
fi
python3 "$project_root/scripts/tools/rootfs-content.py" assemble \
    --build "$BUILD_DIR" \
    --recipes "$project_root/recipes" --output "$work" "${options[@]}" "${packages[@]}"

# Only the selected production tree and its metadata survive publication.
rm -rf -- "$work/boot-input"
rootfs="$work/tree"
[[ -x "$rootfs/bin/sh" && "$rootfs/bin/sh" -ef "$rootfs/usr/bin/bash" ]] || {
    echo 'rootfs: unresolved shell: /bin/sh' >&2; exit 1;
}
[[ -x "$rootfs/init" && "$rootfs/init" -ef "$rootfs/usr/lib/systemd/systemd" ]] || {
    echo 'rootfs: unresolved systemd init' >&2; exit 1;
}
python3 "$project_root/scripts/tools/check-rootfs-elf.py" "$rootfs" "$LLVM_PREFIX/bin/llvm-readelf"

ln -s "${work##*/}/tree" "$work/current"
if [[ -e "$IMAGE_BUILD_DIR/rootfs" || -L "$IMAGE_BUILD_DIR/rootfs" ]]; then
    # Also supports the first migration from a directory to a generation link.
    mv -T --exchange --no-copy -- "$work/current" "$IMAGE_BUILD_DIR/rootfs"
    trap - EXIT
    if [[ -L "$work/current" ]]; then
        rm -- "$work/current"
    else
        chmod -R u+rwX "$work/current"
        rm -rf -- "$work/current"
    fi
else
    mv -T -- "$work/current" "$IMAGE_BUILD_DIR/rootfs"
fi
trap - EXIT

# Publication succeeded. The exclusive lock excludes archive readers while old
# generations are removed; only direct, non-symlink directories are eligible.
for generation in "$IMAGE_BUILD_DIR"/.rootfs-generation.*; do
    [[ -d "$generation" && ! -L "$generation" ]] || continue
    [[ "$generation" -ef "$work" ]] && continue
    chmod -R u+rwX "$generation"
    rm -rf -- "$generation"
done
