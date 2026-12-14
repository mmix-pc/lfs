#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/paths.sh"
source "$(dirname "$0")/../../scripts/lib/locks.sh"

workspace_begin
mkdir -p "$BUILD_DIR/packages/host-qemu"
package_lock lock host-qemu
cd "$BUILD_DIR/packages/host-qemu"

"$WORK_DIR/sources/qemu/configure" --target-list=mmix-softmmu \
    --prefix="$WORK_DIR/host/qemu" --disable-download -Dfdt=internal

ninja -j "${JOBS:-4}"
ninja install
