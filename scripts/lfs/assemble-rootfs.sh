#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../paths.sh"

mkdir -p "$IMAGE_BUILD_DIR"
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
python3 "$project_root/scripts/lfs/rootfs-content.py" assemble \
    --build "$BUILD_DIR" \
    --recipes "$project_root/recipes" --output "$work" "${options[@]}" "${packages[@]}"

rootfs="$work/tree"
[[ -x "$rootfs/bin/sh" && "$rootfs/bin/sh" -ef "$rootfs/usr/bin/bash" ]] || {
    echo 'rootfs: unresolved shell: /bin/sh' >&2; exit 1;
}
[[ -x "$rootfs/init" && "$rootfs/init" -ef "$rootfs/usr/lib/systemd/systemd" ]] || {
    echo 'rootfs: unresolved systemd init' >&2; exit 1;
}
python3 "$project_root/scripts/lfs/check-rootfs-elf.py" "$rootfs" "$LLVM_PREFIX/bin/llvm-readelf"

ln -s "${work##*/}/tree" "$work/current"
if [[ -e "$IMAGE_BUILD_DIR/rootfs" || -L "$IMAGE_BUILD_DIR/rootfs" ]]; then
    # Also supports the first migration from a directory to a generation link.
    mv -T --exchange --no-copy -- "$work/current" "$IMAGE_BUILD_DIR/rootfs"
    trap - EXIT
    if [[ -L "$work/current" ]]; then
        rm -- "$work/current"
    else
        mv -T -- "$work/current" "$work/previous-rootfs"
    fi
else
    mv -T -- "$work/current" "$IMAGE_BUILD_DIR/rootfs"
fi
# Previous generations are retained just like private package build directories.
trap - EXIT
