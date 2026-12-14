#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"
source "$(dirname "$0")/../../scripts/lib/autotools.sh"

package_begin diffutils

prepare_package diffutils
target_environment
gettext=$(realpath -e "$BUILD_DIR/packages/gettext/stage")
export CPPFLAGS="-I$gettext/usr/include" LDFLAGS="-L$gettext/usr/lib"
# Select gnulib replacements for untestable ISO-8859-1 locale probes.
export gl_cv_func_strcasecmp_works=no gl_cv_func_strncasecmp_works=no
export ac_cv_have_decl_clearerr_unlocked=no gl_cv_func_fflush_stdin=yes
export ac_cv_func_malloc_0_nonnull=no gl_cv_func_calloc_0_nonnull=no
# Gnulib requires nonnull zero-sized arrays; route through its realloc wrapper.
export ac_cv_func_reallocarray=no
configure_autotools --enable-nls --disable-rpath --with-libintl-prefix="$gettext/usr" "$@"

make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
publish_package cmp diff diff3 sdiff
