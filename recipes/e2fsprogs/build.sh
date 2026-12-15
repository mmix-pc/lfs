#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"

package_begin e2fsprogs

prepare_package e2fsprogs
target_environment

target="$work/dependencies"
mkdir -p "$target/usr/include" "$target/usr/lib"
for provider in util-linux gettext; do
    stage=$(realpath -e "$BUILD_DIR/packages/$provider/stage")
    cp -a "$stage/usr/include/." "$target/usr/include/"
    cp -a "$stage/usr/lib/." "$target/usr/lib/"
done

find "$target/usr/lib" -name '*.la' -delete
export CPPFLAGS="-I$target/usr/include"
export LDFLAGS="-L$target/usr/lib -Wl,-rpath-link,$target/usr/lib"
export PKG_CONFIG_LIBDIR="$target/usr/lib/pkgconfig" PKG_CONFIG_SYSROOT_DIR="$target"

export MAKEINFO="$BUILD_DIR/packages/host-texinfo/stage/usr/bin/makeinfo"
"$work/src/configure" --build="$(sh "$work/src/config/config.guess")" \
    --host=mmix-unknown-linux --prefix=/usr --sysconfdir=/etc \
    --enable-elf-shlibs --disable-libblkid --disable-libuuid --disable-uuidd --disable-fsck \
    --with-systemd-unit-dir=/usr/lib/systemd/system --with-udev-rules-dir=/usr/lib/udev/rules.d \
    --without-crond-dir

make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
rm -f -- "$work/stage/usr/lib/"{libcom_err,libe2p,libext2fs,libss}.a
gzip -d "$work/stage/usr/share/info/libext2fs.info.gz"
"$MAKEINFO" -o "$work/stage/usr/share/info/com_err.info" "$work/src/lib/et/com_err.texinfo"

publish_package
