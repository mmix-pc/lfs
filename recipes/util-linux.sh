#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../scripts/lfs/shared-package.sh"
prepare_package util-linux
target_environment

crypt=$(realpath -e "$BUILD_DIR/lfs/libxcrypt/stage")
export CPPFLAGS="-I$crypt/usr/include" LDFLAGS="-L$crypt/usr/lib"

# The SDK lacks struct ifconf and the libc fanotify interface. Use upstream fallbacks.
export ac_cv_header_net_if_h=no ac_cv_type_struct_fanotify_event_info_header=no
configure_shared --bindir=/usr/bin --sbindir=/usr/sbin --libdir=/usr/lib \
    --disable-all-programs --enable-libmount --enable-libblkid --enable-libuuid \
    --enable-agetty --enable-mount --enable-nologin --enable-sulogin --disable-libmount-udev-support --without-systemd \
    --without-python --without-ncursesw --without-ncurses --without-econf \
    --disable-asciidoc --disable-nls --disable-makeinstall-chown --disable-makeinstall-setuid

make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
rm -- "$work/stage/usr/lib/"{libmount,libuuid,libblkid}.la
publish_package mount umount
