#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"
source "$(dirname "$0")/../../scripts/lib/autotools.sh"

package_begin gdbm

prepare_package gdbm
target_environment

# Keep Readline, Ncurses and Gettext isolated from host discovery and .la RPATHs.
deps="$work/dependencies"
mkdir -p "$deps/usr/include" "$deps/usr/lib"
for provider in readline ncurses gettext; do
    cp -a "$BUILD_DIR/packages/$provider/stage/usr/include/." "$deps/usr/include/"
    cp -a "$BUILD_DIR/packages/$provider/stage/usr/lib/." "$deps/usr/lib/"
done
find "$deps/usr/lib" -name '*.la' -delete
export CPPFLAGS="-I$deps/usr/include"
export LDFLAGS="-L$deps/usr/lib -Wl,-rpath-link,$deps/usr/lib"
configure_autotools --enable-libgdbm-compat --enable-nls --disable-rpath \
    --with-libintl-prefix="$deps/usr"
make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
rm -f "$work/stage/usr/lib/"*.la
publish_package gdbmtool gdbm_dump gdbm_load
