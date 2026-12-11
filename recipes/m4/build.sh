#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/shared-package.sh"

command -v m4 >/dev/null || { echo 'M4 requires a native m4 on PATH' >&2; exit 1; }
prepare_package m4
target_environment
gettext=$(realpath -e "$BUILD_DIR/packages/gettext/stage")
export CPPFLAGS="-I$gettext/usr/include" LDFLAGS="-L$gettext/usr/lib"
export ac_cv_have_decl_clearerr_unlocked=no gl_cv_func_fflush_stdin=yes
export ac_cv_func_malloc_0_nonnull=no
configure_shared --with-syscmd-shell=/bin/sh --enable-nls --disable-rpath --with-libintl-prefix="$gettext/usr"

# closein uses public stdio, leaving freadahead without consumers.
# shellcheck disable=SC2016 # GNU Make expands the object list.
objects='libm4_a_OBJECTS=$(filter-out %-freadahead.o,$(am_libm4_a_OBJECTS))'
make -j "${JOBS:-4}" "$objects"
make "$objects" DESTDIR="$work/stage" install
publish_package m4
