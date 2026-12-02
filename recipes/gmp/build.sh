#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/shared-package.sh"
prepare_package gmp

target_environment
# Use the portable limb implementation with MMIX Clang.
configure_shared --disable-assembly --enable-cxx

make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
rm -- "$work/stage/usr/lib/"{libgmp,libgmpxx}.la
publish_package
