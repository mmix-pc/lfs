#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/shared-package.sh"

prepare_package zstd
target_environment cmake
cmake -G Ninja -S "$work/src/build/cmake" -B . \
    -DCMAKE_SYSTEM_NAME=Linux -DCMAKE_SYSTEM_PROCESSOR=mmix \
    -DCMAKE_C_COMPILER="$CC" -DCMAKE_CXX_COMPILER="$CXX" \
    -DCMAKE_SYSROOT="$LLVM_PREFIX/sysroots/mmix-unknown-linux" \
    -DCMAKE_FIND_ROOT_PATH_MODE_LIBRARY=ONLY -DCMAKE_FIND_ROOT_PATH_MODE_INCLUDE=ONLY \
    -DCMAKE_FIND_ROOT_PATH_MODE_PACKAGE=ONLY "${TARGET_CMAKE_OPTIONS[@]}" \
    -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR=lib \
    -DZSTD_BUILD_PROGRAMS=OFF -DZSTD_BUILD_TESTS=OFF \
    -DZSTD_BUILD_STATIC=OFF -DZSTD_BUILD_SHARED=ON
cmake --build . --parallel "${JOBS:-4}"
DESTDIR="$work/stage" cmake --install .
publish_package
