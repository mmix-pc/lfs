#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"

package_begin zlib

prepare_package zlib
target_environment

# The configure probe has no Zlib symbols for LLD's version-script checks.
export LDSHARED="$CC -shared -Wl,-soname,libz.so.1"
"$work/src/configure" --prefix=/usr --libdir=/usr/lib --shared
make -j "${JOBS:-4}" LDSHARED="$LDSHARED -Wl,--version-script,$work/src/zlib.map"
make DESTDIR="$work/stage" install
rm -f "$work/stage/usr/lib/libz.a"
test -f "$work/stage/usr/lib/libz.so.1"
publish_package
