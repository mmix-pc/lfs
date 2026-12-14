#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"
source "$(dirname "$0")/../../scripts/lib/autotools.sh"

package_begin readline

prepare_package readline
# Apply the pinned book's install, search-path and input handling fixes.
sed -i '/MV.*old/d' "$work/src/Makefile.in"
sed -i '/{OLDSUFF}/c:' "$work/src/support/shlib-install"
sed -i 's/-Wl,-rpath,[^ ]*//' "$work/src/support/shobj-conf"
sed -e '270a\
     else\
       chars_avail = 1;' \
    -e '288i\   result = -1;' -i "$work/src/input.c"
target_environment

ncurses=$(realpath -e "$BUILD_DIR/packages/ncurses/stage")
export CPPFLAGS="-I$ncurses/usr/include"
export LDFLAGS="-L$ncurses/usr/lib -Wl,-rpath-link,$ncurses/usr/lib"
configure_autotools --with-curses --docdir=/usr/share/doc/readline-8.3

make -j "${JOBS:-4}" SHLIB_LIBS=-lncursesw
make DESTDIR="$work/stage" SHLIB_LIBS=-lncursesw install
install -m644 "$work/src/doc/"*.{ps,pdf,html,dvi} "$work/stage/usr/share/doc/readline-8.3/"
test -f "$work/stage/usr/lib/libreadline.so.8"
test -f "$work/stage/usr/lib/libhistory.so.8"
publish_package
