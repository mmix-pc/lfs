#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"
source "$(dirname "$0")/../../scripts/lib/autotools.sh"

package_begin ncurses

prepare_package ncurses
# Compile the pinned native tic for target terminfo installation.
mkdir "$work/host"
(
    cd "$work/host"
    unset CFLAGS CXXFLAGS CPPFLAGS LDFLAGS
    export CC=cc CXX=c++ AR=ar RANLIB=ranlib
    "$work/src/configure" --without-shared --without-debug --without-cxx \
        --without-cxx-binding --without-ada --without-tests
    make -j "${JOBS:-4}" -C include
    make -j "${JOBS:-4}" -C progs tic
)

target_environment
# Expose the XSI wide-character declarations used by Ncurses.
export CPPFLAGS=-D_XOPEN_SOURCE=700
configure_autotools --mandir=/usr/share/man --with-shared --without-debug \
    --without-normal --with-cxx-shared --enable-widec --enable-pc-files \
    --with-pkg-config-libdir=/usr/lib/pkgconfig --without-ada \
    --with-build-cc=cc --disable-stripping
make -j "${JOBS:-4}"
make DESTDIR="$work/stage" TIC_PATH="$work/host/progs/tic" install
sed -i 's/^#if.*XOPEN.*$/#if 1/' "$work/stage/usr/include/curses.h"
for library in ncurses form panel menu; do
    ln -s "lib${library}w.so" "$work/stage/usr/lib/lib${library}.so"
    ln -s "${library}w.pc" "$work/stage/usr/lib/pkgconfig/${library}.pc"
done
ln -s libncursesw.so "$work/stage/usr/lib/libcurses.so"
mkdir -p "$work/stage/usr/share/doc"
cp -a "$work/src/doc" "$work/stage/usr/share/doc/ncurses-6.6"
test -f "$work/stage/usr/lib/libncurses++w.so"
publish_package captoinfo clear infocmp infotocap ncursesw6-config reset tabs tic toe tput tset
