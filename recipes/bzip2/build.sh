#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/shared-package.sh"

prepare_package bzip2
target_environment

# Build the shared-library dependency with upstream's in-tree Makefile.
cd "$work/src"
make -f Makefile-libbz2_so libbz2.so.1.0.8 -j "${JOBS:-4}" CC="$CC" \
    CFLAGS="$CFLAGS -fPIC -D_FILE_OFFSET_BITS=64"
install -Dm644 bzlib.h "$work/stage/usr/include/bzlib.h"
install -Dm755 libbz2.so.1.0.8 "$work/stage/usr/lib/libbz2.so.1.0.8"
for name in libbz2.so libbz2.so.1 libbz2.so.1.0; do
    ln -s libbz2.so.1.0.8 "$work/stage/usr/lib/$name"
done
publish_package
