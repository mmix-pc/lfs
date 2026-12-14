#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"
source "$(dirname "$0")/../../scripts/lib/autotools.sh"

package_begin grep

prepare_package grep
target_environment

# Follow the book: keep the compatibility commands without deprecation warnings.
sed -i 's/echo/#echo/' "$work/src/src/egrep.sh"
export ac_cv_have_decl_clearerr_unlocked=no gl_cv_func_fflush_stdin=yes
export ac_cv_func_malloc_0_nonnull=no
configure_autotools --enable-perl-regexp --enable-nls --disable-rpath \
    --without-libintl-prefix

for feature in HAVE_LIBPCRE ENABLE_NLS; do
    grep -qx "#define $feature 1" config.h || {
        echo "Grep requires $feature" >&2
        exit 1
    }
done

make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
publish_package grep egrep fgrep
