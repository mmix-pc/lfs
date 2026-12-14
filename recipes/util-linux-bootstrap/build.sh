#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"
source "$(dirname "$0")/../../scripts/lib/autotools.sh"

package_begin util-linux-bootstrap
prepare_package util-linux
# Reuse the release gtk-doc files; documentation regeneration is disabled.
(cd "$work/src" && GTKDOCIZE=true autoreconf -fi)
target_environment

crypt=$(realpath -e "$BUILD_DIR/packages/libxcrypt/stage")
export CPPFLAGS="-I$crypt/usr/include" LDFLAGS="-L$crypt/usr/lib"

configure_autotools --bindir=/usr/bin --sbindir=/usr/sbin --libdir=/usr/lib \
    --disable-all-programs --enable-libmount --enable-libblkid --enable-libuuid \
    --enable-agetty --enable-mount --enable-nologin --enable-sulogin --disable-libmount-udev-support --without-systemd \
    --without-python --without-ncursesw --without-ncurses --without-econf \
    --disable-asciidoc --disable-nls --disable-makeinstall-chown --disable-makeinstall-setuid

make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
rm -- "$work/stage/usr/lib/"{libmount,libuuid,libblkid}.la
# shellcheck disable=SC2034 # publish_package reads the stage name.
package=util-linux-bootstrap
publish_package mount umount
