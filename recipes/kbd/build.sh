#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"
source "$(dirname "$0")/../../scripts/lib/autotools.sh"

package_begin kbd

prepare_package kbd
target_environment

target="$work/dependencies"
mkdir -p "$target/usr/include" "$target/usr/lib"
for provider in gettext zlib bzip2 xz zstd; do
    stage=$(realpath -e "$BUILD_DIR/packages/$provider/stage")
    cp -a "$stage/usr/include/." "$target/usr/include/"
    cp -a "$stage/usr/lib/." "$target/usr/lib/"
done

find "$target/usr/lib" -name '*.la' -delete
# Probe the same strerror_r interface that upstream uses when compiling tools.
export CPPFLAGS="-D_GNU_SOURCE -I$target/usr/include"
export LDFLAGS="-L$target/usr/lib -Wl,-rpath-link,$target/usr/lib"
export PKG_CONFIG_LIBDIR="$target/usr/lib/pkgconfig" PKG_CONFIG_SYSROOT_DIR="$target"

backspace=$(cached_archive kbd kbd-backspace)
patch -d "$work/src" -p1 < "$backspace"
# LFS excludes the obsolete, architecture-specific resizecons utility.
sed -i '/RESIZECONS_PROGS=/s/yes/no/' "$work/src/configure"
sed -i 's/resizecons.8 //' "$work/src/docs/man/man8/Makefile.in"
# Upstream test executables are separate from the target production installation.
configure_autotools --disable-vlock --disable-tests --disable-rpath \
    --with-libintl-prefix="$target/usr"

for feature in HAVE_ZLIB HAVE_BZIP2 HAVE_LZMA HAVE_ZSTD; do
    grep -qx "#define $feature 1" config.h || {
        echo "Kbd requires $feature" >&2
        exit 1
    }
done

make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
install -d "$work/stage/usr/share/doc/kbd-2.10.0"
cp -a "$work/src/docs/doc/." "$work/stage/usr/share/doc/kbd-2.10.0/"
publish_package loadkeys dumpkeys showkey kbd_mode setfont
