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

# Account database editing modules are unused by login and need additional libc interfaces.
# shellcheck disable=SC2016 # GNU Make expands the object list.
make -C lib -j "${JOBS:-4}" \
    'libshadow_la_OBJECTS=$(filter-out %-chkname.lo %-commonio.lo %-prefix_flag.lo %-pwio.lo %-shadowio.lo,$(am_libshadow_la_OBJECTS))' libshadow.la
make -C src -j "${JOBS:-4}" bin_PROGRAMS=login DESTDIR="$work/stage" install-binPROGRAMS
publish_package login
