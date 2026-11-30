#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../scripts/lfs/shared-package.sh"
prepare_package expat
target_environment cmake
cmake -G Ninja -S "$work/src" -B . -DCMAKE_SYSTEM_NAME=Linux -DCMAKE_SYSTEM_PROCESSOR=mmix \
    -DCMAKE_C_COMPILER="$CC" -DCMAKE_SYSROOT="$LLVM_PREFIX/sysroots/mmix-unknown-linux" \
    -DCMAKE_FIND_ROOT_PATH_MODE_LIBRARY=ONLY -DCMAKE_FIND_ROOT_PATH_MODE_INCLUDE=ONLY \
    -DCMAKE_FIND_ROOT_PATH_MODE_PACKAGE=ONLY "${TARGET_CMAKE_OPTIONS[@]}" \
    -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR=lib -DEXPAT_BUILD_TOOLS=OFF \
    -DEXPAT_BUILD_EXAMPLES=OFF -DEXPAT_BUILD_TESTS=OFF -DEXPAT_BUILD_DOCS=OFF

cmake --build . --parallel "${JOBS:-4}"
DESTDIR="$work/stage" cmake --install .
publish_package
