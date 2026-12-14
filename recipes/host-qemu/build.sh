#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/paths.sh"
mkdir -p "$BUILD_DIR/packages/host-qemu"
exec {lock}>"$BUILD_DIR/packages/.host-qemu.lock"
flock --exclusive "$lock"
cd "$BUILD_DIR/packages/host-qemu"

"$WORK_DIR/sources/qemu/configure" --target-list=mmix-softmmu \
    --prefix="$WORK_DIR/host/qemu" --disable-download -Dfdt=internal

ninja -j "${JOBS:-4}"
ninja install
