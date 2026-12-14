#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"

package_begin system-devel

mkdir -p "$BUILD_DIR/packages"
work=$(mktemp -d "$BUILD_DIR/packages/system-devel.XXXXXX")
sysroot="$LLVM_PREFIX/sysroots/mmix-unknown-linux"
resource=$("$LLVM_PREFIX/bin/clang" -print-resource-dir)
version=${resource##*/}
mkdir -p "$work/stage/usr/include" "$work/stage/usr/lib/clang/$version/lib"

# Linux owns UAPI generation; select its exported headers, not an SDK snapshot.
cp -a "$sysroot/usr/include/." "$work/stage/usr/include/"
for directory in "$BUILD_DIR/packages/uapi/usr/include/"*; do
    name=${directory##*/}
    rm -rf -- "$work/stage/usr/include/$name"
    cp -a "$directory" "$work/stage/usr/include/"
done

# Runtime SONAMEs belong to system-runtime. This package owns link-time inputs.
for name in crt1.o Scrt1.o libc.a libc++.a libc++abi.a libc++experimental.a \
    libunwind.a libm.a libresolv.a libdl.so libresolv.so \
    libc.so libc++.so libc++abi.so libunwind.so libm.so \
    mmix-libc-profile mmix-shared-libc-profile mmix-shared-cxx-profile; do
    cp -a "$sysroot/usr/lib/$name" "$work/stage/usr/lib/"
done
cp -a "$resource/lib/mmix-unknown-linux" "$work/stage/usr/lib/clang/$version/lib/"

# shellcheck disable=SC2034 # publish_package consumes the publication identity.
package=system-devel
publish_package
