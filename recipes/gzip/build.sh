#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"

package_begin gzip

prepare_package gzip
target_environment

export ac_cv_have_decl_clearerr_unlocked=no gl_cv_func_fflush_stdin=yes
export ac_cv_func_malloc_0_nonnull=no
"$work/src/configure" --build="$(sh "$work/src/build-aux/config.guess")" \
    --host=mmix-unknown-linux --prefix=/usr
make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
publish_package gzip gunzip gzexe uncompress zcat zcmp zdiff zegrep zfgrep \
    zforce zgrep zless zmore znew
