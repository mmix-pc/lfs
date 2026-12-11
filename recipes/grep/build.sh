#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/shared-package.sh"

prepare_package grep
target_environment

# Follow the book: keep the compatibility commands without deprecation warnings.
sed -i 's/echo/#echo/' "$work/src/src/egrep.sh"
gettext=$(realpath -e "$BUILD_DIR/packages/gettext/stage")
pcre2=$(realpath -e "$BUILD_DIR/packages/pcre2/stage")
export CPPFLAGS="-I$gettext/usr/include -I$pcre2/usr/include"
export LDFLAGS="-L$gettext/usr/lib -L$pcre2/usr/lib"
export PCRE_CFLAGS="-I$pcre2/usr/include" PCRE_LIBS="-L$pcre2/usr/lib -lpcre2-8"
export ac_cv_have_decl_clearerr_unlocked=no gl_cv_func_fflush_stdin=yes
export ac_cv_func_malloc_0_nonnull=no
configure_shared --enable-perl-regexp --enable-nls --disable-rpath \
    --with-libintl-prefix="$gettext/usr"

for feature in HAVE_LIBPCRE ENABLE_NLS; do
    grep -qx "#define $feature 1" config.h || {
        echo "Grep requires $feature" >&2
        exit 1
    }
done

make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
publish_package grep egrep fgrep
