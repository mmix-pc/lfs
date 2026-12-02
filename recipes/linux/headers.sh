#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/paths.sh"
mkdir -p "$BUILD_DIR/lfs"
exec {lock}>"$BUILD_DIR/lfs/.linux-headers.lock"
flock --exclusive "$lock"

# Export UAPI headers without building a kernel or requiring the target SDK.
make -C "$LINUX_SOURCE" ARCH=mmix O="$BUILD_DIR/lfs/linux-headers" \
    INSTALL_HDR_PATH="$BUILD_DIR/lfs/uapi/usr" headers_install
