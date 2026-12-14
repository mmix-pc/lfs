#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"
source "$(dirname "$0")/../../scripts/lib/autotools.sh"

package_begin pcre2

prepare_package pcre2
target_environment

target="$work/dependencies"
mkdir -p "$target/usr/include" "$target/usr/lib"
for provider in zlib bzip2 readline ncurses; do
    stage=$(realpath -e "$BUILD_DIR/packages/$provider/stage")
    cp -a "$stage/usr/include/." "$target/usr/include/"
    cp -a "$stage/usr/lib/." "$target/usr/lib/"
done
find "$target/usr/lib" -name '*.la' -delete
export CPPFLAGS="-I$target/usr/include"
export LDFLAGS="-L$target/usr/lib -Wl,-rpath-link,$target/usr/lib"
export PKG_CONFIG_LIBDIR="$target/usr/lib/pkgconfig" PKG_CONFIG_SYSROOT_DIR="$target"

# Upstream's architecture probe disables JIT on unsupported targets such as MMIX.
configure_autotools --docdir=/usr/share/doc/pcre2-10.47 --enable-unicode \
    --enable-jit=auto --enable-pcre2-16 --enable-pcre2-32 \
    --enable-pcre2grep-libz --enable-pcre2grep-libbz2 --enable-pcre2test-libreadline

for feature in SUPPORT_PCRE2_8 SUPPORT_PCRE2_16 SUPPORT_PCRE2_32 SUPPORT_UNICODE \
    SUPPORT_LIBZ SUPPORT_LIBBZ2 SUPPORT_LIBREADLINE; do
    grep -q "^#define $feature " src/config.h || {
        echo "Pcre2 requires $feature" >&2
        exit 1
    }
done

make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
publish_package pcre2grep pcre2test pcre2-config
