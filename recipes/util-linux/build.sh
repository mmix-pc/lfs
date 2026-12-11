#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/shared-package.sh"

prepare_package util-linux
# Reuse the release gtk-doc files; documentation regeneration is disabled.
(cd "$work/src" && GTKDOCIZE=true autoreconf -fi)
target_environment

# Snapshot target dependencies so pkg-config cannot select host libraries.
target="$work/dependencies"
mkdir -p "$target/usr/include" "$target/usr/lib"
for provider in util-linux-bootstrap libxcrypt gettext ncurses readline zlib systemd; do
    stage=$(realpath -e "$BUILD_DIR/packages/$provider/stage")
    cp -a "$stage/usr/include/." "$target/usr/include/"
    cp -a "$stage/usr/lib/." "$target/usr/lib/"
done
# Libtool archives otherwise inject private dependency paths into installed RPATHs.
find "$target/usr/lib" -name '*.la' -delete
export CPPFLAGS="-I$target/usr/include"
export LDFLAGS="-L$target/usr/lib -Wl,-rpath-link,$target/usr/lib"
export PKG_CONFIG_LIBDIR="$target/usr/lib/pkgconfig" PKG_CONFIG_SYSROOT_DIR="$target"

configure_shared --bindir=/usr/bin --sbindir=/usr/sbin --libdir=/usr/lib \
    --runstatedir=/run --docdir=/usr/share/doc/util-linux-2.42.2 \
    --disable-chfn-chsh --disable-login --disable-su --disable-setpriv \
    --disable-runuser --disable-pylibmount --disable-liblastlog2 --without-python \
    --enable-nologin --with-systemd --enable-libmount-udev-support \
    --with-systemdsystemunitdir=/usr/lib/systemd/system \
    --with-tmpfilesdir=/usr/lib/tmpfiles.d --with-sysusersdir=/usr/lib/sysusers.d \
    --with-ncursesw --without-ncurses --with-readline --with-libz \
    --without-econf --without-audit --without-selinux --without-cap-ng \
    --without-cryptsetup --without-utempter --without-slang \
    --disable-asciidoc --enable-nls --disable-rpath \
    --with-libintl-prefix="$target/usr" \
    --disable-makeinstall-chown --disable-makeinstall-setuid \
    ADJTIME_PATH=/var/lib/hwclock/adjtime

make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
find "$work/stage/usr/lib" -maxdepth 1 -name '*.la' -delete
publish_package mount umount findmnt lsblk script scriptreplay more
