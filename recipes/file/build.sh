#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"
source "$(dirname "$0")/../../scripts/lib/autotools.sh"

package_begin file

prepare_package file
mkdir "$work/native"
(
    cd "$work/native"
    "$work/src/configure" --disable-shared --disable-zlib --disable-bzlib \
        --disable-xzlib --disable-zstdlib --disable-lzlib --disable-libseccomp
    make -j "${JOBS:-4}" -C src
)

target_environment
target="$work/dependencies"
mkdir -p "$target/usr/include" "$target/usr/lib"
for provider in zlib bzip2 xz zstd; do
    stage=$(realpath -e "$BUILD_DIR/packages/$provider/stage")
    cp -a "$stage/usr/include/." "$target/usr/include/"
    cp -a "$stage/usr/lib/." "$target/usr/lib/"
done
find "$target/usr/lib" -name '*.la' -delete
export CPPFLAGS="-I$target/usr/include"
export LDFLAGS="-L$target/usr/lib -Wl,-rpath-link,$target/usr/lib"
export PKG_CONFIG_LIBDIR="$target/usr/lib/pkgconfig" PKG_CONFIG_SYSROOT_DIR="$target"

configure_autotools --enable-static --enable-zlib --enable-bzlib --enable-xzlib --enable-zstdlib \
    --disable-lzlib --disable-libseccomp
make -j "${JOBS:-4}" FILE_COMPILE="$work/native/src/file"
make DESTDIR="$work/stage" FILE_COMPILE="$work/native/src/file" install

publish_package file
