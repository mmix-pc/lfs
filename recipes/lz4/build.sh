#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/shared-package.sh"

prepare_package lz4
target_environment
# Provide the shared dependency without building the command-line tools.
args=(-C "$work/src/lib" CC="$CC" AR="$AR" CFLAGS="$CFLAGS -fPIC" BUILD_STATIC=no PREFIX=/usr)
make "${args[@]}" -j "${JOBS:-4}" lib-release
make "${args[@]}" DESTDIR="$work/stage" install
publish_package
