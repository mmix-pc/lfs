#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"
source "$(dirname "$0")/../../scripts/lib/autotools.sh"

package_begin tar

prepare_package tar
patch -d "$work/src" -p1 < "$(cached_archive tar tar-acl)"
target_environment
export MAKEINFO="$BUILD_DIR/packages/host-texinfo/stage/usr/bin/makeinfo"

deps="$work/dependencies"
mkdir -p "$deps/usr/include" "$deps/usr/lib"
for provider in acl attr gettext; do
    cp -a "$BUILD_DIR/packages/$provider/stage/usr/include/." "$deps/usr/include/"
    cp -a "$BUILD_DIR/packages/$provider/stage/usr/lib/." "$deps/usr/lib/"
done
find "$deps/usr/lib" -name '*.la' -delete
export CPPFLAGS="-I$deps/usr/include" LDFLAGS="-L$deps/usr/lib"
export ac_cv_have_decl_clearerr_unlocked=no gl_cv_func_fflush_stdin=yes
export ac_cv_func_malloc_0_nonnull=no FORCE_UNSAFE_CONFIGURE=1
configure_autotools --enable-acl --enable-xattr --enable-nls --disable-rpath \
    --with-libintl-prefix="$deps/usr" --docdir=/usr/share/doc/tar-1.35

make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
make -C doc DESTDIR="$work/stage" install-html docdir=/usr/share/doc/tar-1.35

publish_package tar
