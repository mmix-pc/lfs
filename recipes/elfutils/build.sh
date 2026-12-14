#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"

package_begin elfutils

prepare_package elfutils
target_environment

target="$work/dependencies"
mkdir -p "$target/usr/include" "$target/usr/lib"
for provider in zlib zstd; do
    stage=$(realpath -e "$BUILD_DIR/packages/$provider/stage")
    cp -a "$stage/usr/include/." "$target/usr/include/"
    cp -a "$stage/usr/lib/." "$target/usr/lib/"
done

find "$target/usr/lib" -name '*.la' -delete
export CPPFLAGS="-I$target/usr/include"
export LDFLAGS="-L$target/usr/lib -Wl,-rpath-link,$target/usr/lib"
export PKG_CONFIG_LIBDIR="$target/usr/lib/pkgconfig" PKG_CONFIG_SYSROOT_DIR="$target"

"$work/src/configure" --build="$(sh "$work/src/config/config.guess")" \
    --host=mmix-unknown-linux --prefix=/usr \
    --disable-debuginfod --enable-libdebuginfod=dummy \
    --disable-demangler --without-bzlib --without-lzma --with-zlib --with-zstd
make -C lib -j "${JOBS:-4}"
make -C libelf -j "${JOBS:-4}"
make -C libelf DESTDIR="$work/stage" install
install -Dm644 config/libelf.pc "$work/stage/usr/lib/pkgconfig/libelf.pc"
rm -- "$work/stage/usr/lib/libelf.a"

publish_package
