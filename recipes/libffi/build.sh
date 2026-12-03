#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/shared-package.sh"

prepare_package libffi
(cd "$work/src" && autoreconf -fi)
target_environment
configure_shared --without-gcc-arch --disable-multi-os-directory --disable-exec-static-tramp
make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
rm -- "$work/stage/usr/lib/libffi.la"
publish_package
