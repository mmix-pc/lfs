#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/paths.sh"
mkdir -p "$BUILD_DIR/packages"
exec {lock}>"$BUILD_DIR/packages/.linux-headers.lock"
flock --exclusive "$lock"

# Export UAPI headers without building a kernel or requiring the target SDK.
make -C "$LINUX_SOURCE" ARCH=mmix O="$BUILD_DIR/packages/linux-headers" \
    INSTALL_HDR_PATH="$BUILD_DIR/packages/uapi/usr" headers_install
