#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"

package_begin lz4

prepare_package lz4
target_environment

args=(-C "$work/src" CC="$CC" AR="$AR" CFLAGS="$CFLAGS -fPIC" BUILD_STATIC=no PREFIX=/usr)
make "${args[@]}" -j "${JOBS:-4}"
make "${args[@]}" DESTDIR="$work/stage" install
publish_package lz4 lz4c lz4cat unlz4
