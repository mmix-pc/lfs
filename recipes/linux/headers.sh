#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/paths.sh"
source "$(dirname "$0")/../../scripts/lib/locks.sh"

workspace_begin
mkdir -p "$BUILD_DIR/packages"
package_lock lock linux-headers

# Export UAPI headers without building a kernel or requiring the target SDK.
make -C "$LINUX_SOURCE" ARCH=mmix O="$BUILD_DIR/packages/linux-headers" \
    INSTALL_HDR_PATH="$BUILD_DIR/packages/uapi/usr" headers_install
