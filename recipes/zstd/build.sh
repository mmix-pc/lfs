#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"

package_begin zstd

prepare_package zstd
target_environment cmake

zlib=$(realpath -e "$BUILD_DIR/packages/zlib/stage")
xz=$(realpath -e "$BUILD_DIR/packages/xz/stage")
lz4=$(realpath -e "$BUILD_DIR/packages/lz4/stage")
# A nonempty custom type prevents upstream from forcing Release optimization.
cmake -G Ninja -S "$work/src/build/cmake" -B . \
    -DCMAKE_SYSTEM_NAME=Linux -DCMAKE_SYSTEM_PROCESSOR=mmix \
    -DCMAKE_C_COMPILER="$CC" -DCMAKE_CXX_COMPILER="$CXX" \
    -DCMAKE_SYSROOT="$LLVM_PREFIX/sysroots/mmix-unknown-linux" \
    -DCMAKE_FIND_ROOT_PATH_MODE_LIBRARY=ONLY -DCMAKE_FIND_ROOT_PATH_MODE_INCLUDE=ONLY \
    -DCMAKE_FIND_ROOT_PATH_MODE_PACKAGE=ONLY "${TARGET_CMAKE_OPTIONS[@]}" \
    -DCMAKE_BUILD_TYPE=Custom -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR=lib \
    -DZLIB_INCLUDE_DIR="$zlib/usr/include" -DZLIB_LIBRARY="$zlib/usr/lib/libz.so" \
    -DLIBLZMA_INCLUDE_DIR="$xz/usr/include" -DLIBLZMA_LIBRARY="$xz/usr/lib/liblzma.so" \
    -DLIBLZ4_INCLUDE_DIR="$lz4/usr/include" -DLIBLZ4_LIBRARY="$lz4/usr/lib/liblz4.so" \
    -DZSTD_ZLIB_SUPPORT=ON -DZSTD_LZMA_SUPPORT=ON -DZSTD_LZ4_SUPPORT=ON \
    -DZSTD_MULTITHREAD_SUPPORT=ON -DZSTD_PROGRAMS_LINK_SHARED=ON \
    -DZSTD_BUILD_PROGRAMS=ON -DZSTD_BUILD_TESTS=OFF \
    -DZSTD_BUILD_STATIC=OFF -DZSTD_BUILD_SHARED=ON
cmake --build . --parallel "${JOBS:-4}"
DESTDIR="$work/stage" cmake --install .
publish_package zstd zstdcat unzstd zstdmt zstdgrep zstdless
