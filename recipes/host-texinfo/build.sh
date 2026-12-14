#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"

package_begin host-texinfo

prepare_package host-texinfo texinfo texinfo

# This private native installation supplies makeinfo for target documentation.
unset CFLAGS CXXFLAGS CPPFLAGS LDFLAGS LIBRARY_PATH CPATH C_INCLUDE_PATH CPLUS_INCLUDE_PATH
export CC=cc CXX=c++ AR=ar RANLIB=ranlib
cd "$work/obj"
"$work/src/configure" --prefix="$work/stage/usr" --disable-nls --disable-perl-xs
make -j "${JOBS:-4}"
make install
publish_package makeinfo
