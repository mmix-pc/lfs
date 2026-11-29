#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../scripts/lfs/shared-package.sh"
prepare_package libxcrypt
target_environment
configure_shared --disable-obsolete-api

make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
# Consumers use pkg-config and the linker name; libtool archives embed build paths.
rm -- "$work/stage/usr/lib/libcrypt.la"
publish_package
