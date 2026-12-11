#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/gnu-package.sh"

mkdir -p "$BUILD_DIR/packages"
exec {lock}>"$BUILD_DIR/packages/.llvm-native.lock"
flock --exclusive "$lock"
provider=$(realpath -e "$BUILD_DIR/packages/llvm-tools")
work=$(mktemp -d "$BUILD_DIR/packages/clang-build.XXXXXX")
mkdir -p "$work/stage/etc/clang"

# LLVM tools own the shared incremental build and snapshot matching Clang inputs.
cp -a "$provider/clang-input/." "$work/stage/"
ln -s clang "$work/stage/usr/bin/cc"
ln -s clang++ "$work/stage/usr/bin/c++"
cp "$provider/source-revision" "$work/source-revision"

package=clang
publish_package clang clang++ cc c++
