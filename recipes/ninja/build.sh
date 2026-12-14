#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"

package_begin ninja

prepare_package ninja
target_environment cmake
cmake -G Ninja -S "$work/src" -B "$work/obj" \
    -DCMAKE_SYSTEM_NAME=Linux -DCMAKE_SYSTEM_PROCESSOR=mmix \
    -DCMAKE_CXX_COMPILER="$CXX" -DCMAKE_SYSROOT="$LLVM_PREFIX/sysroots/mmix-unknown-linux" \
    -DCMAKE_FIND_ROOT_PATH_MODE_LIBRARY=ONLY -DCMAKE_FIND_ROOT_PATH_MODE_INCLUDE=ONLY \
    -DCMAKE_FIND_ROOT_PATH_MODE_PACKAGE=ONLY -DCMAKE_INSTALL_PREFIX=/usr \
    -DBUILD_TESTING=OFF -DFETCHCONTENT_FULLY_DISCONNECTED=ON "${TARGET_CMAKE_OPTIONS[@]}"
cmake --build "$work/obj" --parallel "${JOBS:-4}"
DESTDIR="$work/stage" cmake --install "$work/obj"
install -D -m 0644 "$work/src/misc/bash-completion" \
    "$work/stage/usr/share/bash-completion/completions/ninja"
install -D -m 0644 "$work/src/misc/zsh-completion" \
    "$work/stage/usr/share/zsh/site-functions/_ninja"
publish_package ninja
