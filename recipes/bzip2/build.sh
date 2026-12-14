#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"

package_begin bzip2

prepare_package bzip2
target_environment

patch -d "$work/src" -p1 < "$(cached_archive bzip2 bzip2-docs)"
cd "$work/src"
# Keep installed aliases relative and use the standard manual directory.
# shellcheck disable=SC2016 # PREFIX is an upstream Make variable.
sed -i 's@\(ln -s -f \)$(PREFIX)/bin/@\1@; s@(PREFIX)/man@(PREFIX)/share/man@g' Makefile
args=(CC="$CC" AR="$AR" RANLIB="$RANLIB" CFLAGS="$CFLAGS -D_FILE_OFFSET_BITS=64")
make -f Makefile-libbz2_so -j "${JOBS:-4}" "${args[@]}" CFLAGS="$CFLAGS -fPIC -D_FILE_OFFSET_BITS=64"
make clean
# The default target executes target binaries; install builds only its prerequisites.
make -j "${JOBS:-4}" "${args[@]}" PREFIX="$work/stage/usr" install
install -m755 bzip2-shared "$work/stage/usr/bin/bzip2"
for name in bunzip2 bzcat; do
    ln -sf bzip2 "$work/stage/usr/bin/$name"
done
install -m755 libbz2.so.1.0.8 "$work/stage/usr/lib/libbz2.so.1.0.8"
for name in libbz2.so libbz2.so.1 libbz2.so.1.0; do
    ln -s libbz2.so.1.0.8 "$work/stage/usr/lib/$name"
done
rm "$work/stage/usr/lib/libbz2.a"
publish_package bzip2 bunzip2 bzcat bzip2recover bzcmp bzdiff bzegrep bzfgrep bzgrep bzless bzmore
