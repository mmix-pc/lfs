#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"
source "$(dirname "$0")/../../scripts/lib/autotools.sh"

package_begin man-db

prepare_package man-db
target_environment

host=$(realpath -e "$BUILD_DIR/packages/host-groff/stage/usr/bin")
export PATH="$host:$PATH"

target="$work/dependencies"
mkdir -p "$target/usr/include" "$target/usr/lib"
for provider in libpipeline gdbm gettext; do
    stage=$(realpath -e "$BUILD_DIR/packages/$provider/stage")
    cp -a "$stage/usr/include/." "$target/usr/include/"
    cp -a "$stage/usr/lib/." "$target/usr/lib/"
done
find "$target/usr/lib" -name '*.la' -delete
export CPPFLAGS="-I$target/usr/include"
export LDFLAGS="-L$target/usr/lib -Wl,-rpath-link,$target/usr/lib"
export PKG_CONFIG_LIBDIR="$target/usr/lib/pkgconfig" PKG_CONFIG_SYSROOT_DIR="$target"
export ac_cv_have_decl_clearerr_unlocked=no gl_cv_func_fflush_stdin=yes
# The SDK returns NULL for zero-sized allocation requests.
export ac_cv_func_malloc_0_nonnull=no ac_cv_func_calloc_0_nonnull=no
export ac_cv_func_realloc_0_nonnull=no
configure_autotools --docdir=/usr/share/doc/man-db-2.13.1 --sysconfdir=/etc \
    --with-systemdsystemunitdir=/usr/lib/systemd/system \
    --with-systemdtmpfilesdir=/usr/lib/tmpfiles.d \
    --disable-setuid --enable-cache-owner=bin --with-browser=/usr/bin/lynx \
    --with-vgrind=/usr/bin/vgrind --with-grap=/usr/bin/grap \
    --disable-rpath --with-libintl-prefix="$target/usr"

make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
# Private Libtool metadata is not needed by target applications.
find "$work/stage/usr/lib" -name '*.la' -delete
publish_package man mandb apropos whatis catman
