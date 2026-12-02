#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/shared-package.sh"

prepare_package gdbm
target_environment
readline=$(realpath -e "$BUILD_DIR/lfs/readline/stage")
ncurses=$(realpath -e "$BUILD_DIR/lfs/ncurses/stage")
export CPPFLAGS="-I$readline/usr/include -I$ncurses/usr/include"
export LDFLAGS="-L$readline/usr/lib -L$ncurses/usr/lib -Wl,-rpath-link,$ncurses/usr/lib"
configure_shared --enable-libgdbm-compat
make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
rm -f "$work/stage/usr/lib/"*.la
publish_package gdbmtool gdbm_dump gdbm_load
