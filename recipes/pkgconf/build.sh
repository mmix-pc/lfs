#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"

package_begin pkgconf

prepare_package pkgconf
target_environment meson
cat > "$work/cross.ini" <<CROSS
[binaries]
c = '$LLVM_PREFIX/bin/clang'
ar = '$LLVM_PREFIX/bin/llvm-ar'
strip = '$LLVM_PREFIX/bin/llvm-strip'
[host_machine]
system = 'linux'
cpu_family = 'mmix'
cpu = 'mmix'
endian = 'big'
[properties]
needs_exe_wrapper = true
CROSS
meson setup "$work/obj" "$work/src" --cross-file "$work/cross.ini" \
    --prefix=/usr --libdir=lib --wrap-mode=nodownload "${TARGET_MESON_OPTIONS[@]}"
meson compile -C "$work/obj" -j "${JOBS:-4}"
meson install -C "$work/obj" --no-rebuild --destdir "$work/stage"
ln -s pkgconf "$work/stage/usr/bin/pkg-config"
ln -s pkgconf.1 "$work/stage/usr/share/man/man1/pkg-config.1"
mv "$work/stage/usr/share/doc/pkgconf" "$work/stage/usr/share/doc/pkgconf-3.0.5"
publish_package pkgconf bomtool
