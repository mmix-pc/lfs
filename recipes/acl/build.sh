#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"
source "$(dirname "$0")/../../scripts/lib/autotools.sh"

package_begin acl

prepare_package acl

target_environment

# Exclude Libtool archives so dependency paths cannot become installed RPATHs.
deps="$work/dependencies"
mkdir -p "$deps/usr/include" "$deps/usr/lib"
for provider in attr gettext; do
    cp -a "$BUILD_DIR/packages/$provider/stage/usr/include/." "$deps/usr/include/"
    cp -a "$BUILD_DIR/packages/$provider/stage/usr/lib/." "$deps/usr/lib/"
done
find "$deps/usr/lib" -name '*.la' -delete
export CPPFLAGS="-I$deps/usr/include" LDFLAGS="-L$deps/usr/lib"
export PKG_CONFIG_LIBDIR="$deps/usr/lib/pkgconfig" PKG_CONFIG_SYSROOT_DIR="$deps"
configure_autotools --sysconfdir=/etc --docdir=/usr/share/doc/acl-2.4.0 \
    --enable-nls --disable-rpath --with-libintl-prefix="$deps/usr"

make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
rm -- "$work/stage/usr/lib/libacl.la"
publish_package chacl getfacl setfacl
