#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"
source "$(dirname "$0")/../../scripts/lib/autotools.sh"

package_begin findutils

prepare_package findutils
target_environment
gettext=$(realpath -e "$BUILD_DIR/packages/gettext/stage")
export CPPFLAGS="-I$gettext/usr/include" LDFLAGS="-L$gettext/usr/lib"
export ac_cv_have_decl_clearerr_unlocked=no gl_cv_func_fflush_stdin=yes
export ac_cv_func_malloc_0_nonnull=no
configure_autotools --localstatedir=/var/lib/locate --enable-nls --disable-rpath \
    --with-libintl-prefix="$gettext/usr" "$@"

# closein uses public stdio, leaving freadahead without consumers.
# shellcheck disable=SC2016
objects='libgnulib_a_OBJECTS=$(filter-out %-freadahead.o,$(am_libgnulib_a_OBJECTS))'
make -j "${JOBS:-4}" "$objects"
make "$objects" DESTDIR="$work/stage" install
publish_package find xargs locate updatedb
