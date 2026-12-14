#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"

package_begin procps

prepare_package procps
target_environment

target="$work/dependencies"
mkdir -p "$target/usr/include" "$target/usr/lib"
for provider in ncurses gettext systemd; do
    stage=$(realpath -e "$BUILD_DIR/packages/$provider/stage")
    cp -a "$stage/usr/include/." "$target/usr/include/"
    cp -a "$stage/usr/lib/." "$target/usr/lib/"
done

find "$target/usr/lib" -name '*.la' -delete
export CPPFLAGS="-I$target/usr/include"
export LDFLAGS="-L$target/usr/lib -Wl,-rpath-link,$target/usr/lib"
export PKG_CONFIG_LIBDIR="$target/usr/lib/pkgconfig" PKG_CONFIG_SYSROOT_DIR="$target"

# The SDK declares BSD diagnostics but does not export err/errx yet.
export ac_cv_header_err_h=no
"$work/src/configure" --build="$(sh "$(find "$work/src" -name config.guess -print -quit)")" \
    --host=mmix-unknown-linux --prefix=/usr --sysconfdir=/etc --disable-rpath \
    --with-libintl-prefix="$target/usr" --docdir=/usr/share/doc/procps-ng-4.0.7 \
    --disable-static --disable-kill --enable-watch8bit --with-systemd

make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install

publish_package ps
