#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/shared-package.sh"

prepare_package xz
target_environment
# Build Liblzma for consumers without the command-line utilities.
configure_shared --disable-xz --disable-xzdec --disable-lzmadec --disable-lzmainfo \
    --disable-scripts --disable-doc --disable-nls
make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
rm -f "$work/stage/usr/lib/liblzma.la"
publish_package
