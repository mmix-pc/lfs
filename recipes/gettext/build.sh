#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/shared-package.sh"
prepare_package gettext

target_environment
# LLVM libc may return NULL for zero-size allocations.
export ac_cv_func_malloc_0_nonnull=no
configure_shared --disable-java --without-emacs

make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
publish_package gettext msgfmt
