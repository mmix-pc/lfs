#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/shared-package.sh"

prepare_package gmp

target_environment
export MAKEINFO="$BUILD_DIR/packages/host-texinfo/stage/usr/bin/makeinfo"

# Use the portable limb implementation with MMIX Clang.
configure_shared --disable-assembly --enable-cxx --docdir=/usr/share/doc/gmp-6.3.0

make -j "${JOBS:-4}"
make html
make DESTDIR="$work/stage" install install-html
rm -- "$work/stage/usr/lib/"{libgmp,libgmpxx}.la
publish_package
