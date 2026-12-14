#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"

package_begin psmisc

prepare_package psmisc
# The patch includes generated Autotools files; do not regenerate with host versions.
touch "$work/src/aclocal.m4" "$work/src/configure" "$work/src/config.h.in"
find "$work/src" -name Makefile.in -exec touch {} +
target_environment

target="$work/dependencies"
mkdir -p "$target/usr/include" "$target/usr/lib"
for provider in ncurses gettext; do
    stage=$(realpath -e "$BUILD_DIR/packages/$provider/stage")
    cp -a "$stage/usr/include/." "$target/usr/include/"
    cp -a "$stage/usr/lib/." "$target/usr/lib/"
done

find "$target/usr/lib" -name '*.la' -delete
export CPPFLAGS="-I$target/usr/include"
export LDFLAGS="-L$target/usr/lib -Wl,-rpath-link,$target/usr/lib"
export PKG_CONFIG_LIBDIR="$target/usr/lib/pkgconfig" PKG_CONFIG_SYSROOT_DIR="$target"

"$work/src/configure" --build="$(sh "$(find "$work/src" -name config.guess -print -quit)")" \
    --host=mmix-unknown-linux --prefix=/usr --disable-rpath \
    --with-libintl-prefix="$target/usr"

make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install

publish_package fuser killall peekfd prtstat pslog pstree pstree.x11
