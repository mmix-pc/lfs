#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"

package_begin bc

prepare_package bc
target_environment

readline=$(realpath -e "$BUILD_DIR/packages/readline/stage")
ncurses=$(realpath -e "$BUILD_DIR/packages/ncurses/stage")
# SIGWINCH is an extension to the POSIX.1-2008 namespace selected upstream.
export CPPFLAGS="-D_DEFAULT_SOURCE -I$readline/usr/include -I$ncurses/usr/include"
export LDFLAGS="-L$readline/usr/lib -L$ncurses/usr/lib -Wl,-rpath-link,$ncurses/usr/lib"
export HOSTCC=cc HOSTCFLAGS='-std=c99 -O2'
export CFLAGS="-std=c99 $CFLAGS"
"$work/src/configure" --prefix=/usr --disable-generated-tests \
    --enable-readline --install-all-locales --disable-strip
make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
publish_package bc dc
