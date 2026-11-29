#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../scripts/lfs/shared-package.sh"
prepare_package shadow
target_environment

crypt=$(realpath -e "$BUILD_DIR/lfs/libxcrypt/stage")
export PKG_CONFIG_LIBDIR="$crypt/usr/lib/pkgconfig" PKG_CONFIG_SYSROOT_DIR="$crypt"
export CPPFLAGS="-I$crypt/usr/include" LDFLAGS="-L$crypt/usr/lib"
configure_shared --bindir=/usr/bin --sysconfdir=/etc --disable-logind --without-libpam --without-libbsd \
    --without-selinux --without-audit --disable-nls --disable-rpath

make -C lib -j "${JOBS:-4}" libshadow.la
make -C src -j "${JOBS:-4}" bin_PROGRAMS=login ubin_PROGRAMS=passwd \
    DESTDIR="$work/stage" install-binPROGRAMS install-ubinPROGRAMS
chmod 4755 "$work/stage/usr/bin/passwd"
publish_package login passwd
