#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"
source "$(dirname "$0")/../../scripts/lib/autotools.sh"

package_begin sed

export MAKEINFO="$BUILD_DIR/packages/host-texinfo/stage/usr/bin/makeinfo"
command -v "$MAKEINFO" >/dev/null || { echo 'Sed requires host Texinfo (MAKEINFO)' >&2; exit 1; }

prepare_package sed
target_environment
gettext=$(realpath -e "$BUILD_DIR/packages/gettext/stage")
export CPPFLAGS="-I$gettext/usr/include" LDFLAGS="-L$gettext/usr/lib"
export ac_cv_have_decl_clearerr_unlocked=no gl_cv_func_fflush_stdin=yes
export ac_cv_func_malloc_0_nonnull=no
configure_autotools --enable-nls --disable-rpath --with-libintl-prefix="$gettext/usr"

for feature in ENABLE_NLS HAVE___FSETERR; do
    grep -qx "#define $feature 1" config.h || {
        echo "Sed requires $feature" >&2
        exit 1
    }
done

make -j "${JOBS:-4}"
make html
make DESTDIR="$work/stage" install
install -Dm644 doc/sed.html "$work/stage/usr/share/doc/sed-4.10/sed.html"
publish_package sed
