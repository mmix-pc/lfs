#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/shared-package.sh"
prepare_package libxcrypt
target_environment
configure_shared --enable-hashes=strong,glibc --disable-obsolete-api --disable-failure-tokens

make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
# Consumers use pkg-config and the linker name; libtool archives embed build paths.
rm -- "$work/stage/usr/lib/libcrypt.la"
publish_package
