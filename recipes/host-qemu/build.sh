#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/paths.sh"
source "$(dirname "$0")/../../scripts/lib/locks.sh"
source "$(dirname "$0")/../../scripts/lib/package-storage.sh"

workspace_begin
mkdir -p "$BUILD_DIR/packages/host-qemu"
package_lock lock host-qemu
package_build_begin host-qemu "$BUILD_DIR/packages/host-qemu/.built" "$WORK_DIR/host/qemu" \
    "$WORK_DIR/host/qemu/bin/qemu-system-mmix" "$WORK_DIR/host/qemu/bin/qemu-img" \
    "$WORK_DIR/host/qemu/share/qemu/mmix-virt.bin"
cd "$BUILD_DIR/packages/host-qemu"

"$WORK_DIR/sources/qemu/configure" --target-list=mmix-softmmu \
    --prefix="$WORK_DIR/host/qemu" --disable-download -Dfdt=internal

ninja -j "${JOBS:-4}"
ninja install
package_build_complete
