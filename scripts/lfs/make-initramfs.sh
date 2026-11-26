#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../paths.sh"
rootfs="$BUILD_DIR/rootfs"
if [[ ! -d "$rootfs" || -z "$(find "$rootfs" -mindepth 1 -printf x -quit)" ]]; then
    echo "Stage production files in $rootfs first." >&2
    exit 1
fi

mkdir -p "$OUT_DIR"
image=$(mktemp "$OUT_DIR/.rootfs.XXXXXX")
trap 'rm -f "$image"' EXIT

(cd "$rootfs" && find . -print0 | LC_ALL=C sort -z | cpio --null -o -H newc --owner=0:0) | gzip -n > "$image"
mv "$image" "$OUT_DIR/rootfs.cpio.gz"
