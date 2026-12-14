#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"

package_begin host-groff

prepare_package host-groff groff groff
unset CFLAGS CXXFLAGS CPPFLAGS LDFLAGS LIBRARY_PATH CPATH C_INCLUDE_PATH CPLUS_INCLUDE_PATH
export CC=cc CXX=c++ AR=ar RANLIB=ranlib
cd "$work/obj"
PAGE=A4 "$work/src/configure" --prefix="$work/stage/usr" --without-x
# The book requires serial Groff builds.
make -j1
make install
publish_package groff troff grotty
