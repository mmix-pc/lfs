#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"

package_begin sqlite

prepare_package sqlite
target_environment
readline=$(realpath -e "$BUILD_DIR/packages/readline/stage")
ncurses=$(realpath -e "$BUILD_DIR/packages/ncurses/stage")
zlib=$(realpath -e "$BUILD_DIR/packages/zlib/stage")
export CPPFLAGS="-DSQLITE_ENABLE_COLUMN_METADATA=1 -DSQLITE_ENABLE_UNLOCK_NOTIFY=1
    -DSQLITE_ENABLE_DBSTAT_VTAB=1 -DSQLITE_SECURE_DELETE=1 -I$zlib/usr/include"
export LDFLAGS="-L$zlib/usr/lib -Wl,-rpath-link,$ncurses/usr/lib"
"$work/src/configure" --host=mmix-unknown-linux --prefix=/usr --disable-static \
    --enable-fts4 --enable-fts5 --enable-readline \
    --with-readline-cflags="-I$readline/usr/include -I$ncurses/usr/include" \
    --with-readline-ldflags="-L$readline/usr/lib -L$ncurses/usr/lib -lreadline -lncursesw"
make -j "${JOBS:-4}" LDFLAGS.rpath=
make DESTDIR="$work/stage" LDFLAGS.rpath= install
publish_package sqlite3
