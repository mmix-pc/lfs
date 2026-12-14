#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"

package_begin system-runtime
mkdir -p "$BUILD_DIR/packages"
work=$(mktemp -d "$BUILD_DIR/packages/system-runtime.XXXXXX")
mkdir -p "$work/stage/usr/lib"

sysroot="$LLVM_PREFIX/sysroots/mmix-unknown-linux"
install -m 0755 "$sysroot/lib/ld-llvm-mmix.so.1" "$work/stage/usr/lib/ld-llvm-mmix.so.1"
for library in libc.so.1 libc++.so.1 libc++abi.so.1 libunwind.so.1; do
    install -m 0755 "$(realpath -e "$sysroot/usr/lib/$library")" "$work/stage/usr/lib/$library"
done

# shellcheck disable=SC2034 # publish_package reads the stage name.
package=system-runtime
publish_package
