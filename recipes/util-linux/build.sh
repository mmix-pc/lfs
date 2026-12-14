#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"
source "$(dirname "$0")/../../scripts/lib/autotools.sh"

package_begin util-linux

prepare_package util-linux
# Reuse the release gtk-doc files; documentation regeneration is disabled.
(cd "$work/src" && GTKDOCIZE=true autoreconf -fi)
target_environment

configure_autotools --bindir=/usr/bin --sbindir=/usr/sbin --libdir=/usr/lib \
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
    --without-libintl-prefix \
    --disable-makeinstall-chown --disable-makeinstall-setuid \
    ADJTIME_PATH=/var/lib/hwclock/adjtime

make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
find "$work/stage/usr/lib" -maxdepth 1 -name '*.la' -delete
publish_package mount umount findmnt lsblk script scriptreplay more
