#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"

package_begin host-tcl

prepare_package host-tcl tcl tcl
unset CFLAGS CXXFLAGS CPPFLAGS LDFLAGS LIBRARY_PATH CPATH C_INCLUDE_PATH CPLUS_INCLUDE_PATH
export CC=cc CXX=c++ AR=ar RANLIB=ranlib
cd "$work/obj"
"$work/src/unix/configure" --prefix="$work/stage/usr"
make -j "${JOBS:-4}"
make install
ln -s tclsh8.6 "$work/stage/usr/bin/tclsh"
publish_package tclsh8.6
