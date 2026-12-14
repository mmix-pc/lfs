#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"

package_begin clang

package_lock lock llvm-tools shared
provider=$(dirname "$(realpath -e "$BUILD_DIR/packages/llvm-tools/stage")")
work=$(mktemp -d "$BUILD_DIR/packages/clang-build.XXXXXX")
mkdir -p "$work/stage/etc/clang"

# LLVM tools own the shared incremental build and snapshot matching Clang inputs.
cp -a "$provider/clang-input/." "$work/stage/"
ln -s clang "$work/stage/usr/bin/cc"
ln -s clang++ "$work/stage/usr/bin/c++"
cp "$provider/source-revision" "$work/source-revision"

# shellcheck disable=SC2034 # publish_package consumes the publication identity.
package=clang
publish_package clang clang++ cc c++
