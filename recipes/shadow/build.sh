#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"
source "$(dirname "$0")/../../scripts/lib/autotools.sh"

package_begin shadow
prepare_package shadow
(cd "$work/src" && autoreconf -fv)
target_environment

crypt=$(realpath -e "$BUILD_DIR/packages/libxcrypt/stage")
export PKG_CONFIG_LIBDIR="$crypt/usr/lib/pkgconfig" PKG_CONFIG_SYSROOT_DIR="$crypt"
for dependency in libxcrypt attr acl gettext; do
    stage=$(realpath -e "$BUILD_DIR/packages/$dependency/stage")
    CPPFLAGS="${CPPFLAGS:-} -I$stage/usr/include"
    LDFLAGS+=" -L$stage/usr/lib"
done
export CPPFLAGS LDFLAGS
configure_autotools --exec-prefix=/usr --bindir=/usr/bin --sbindir=/usr/sbin --libdir=/usr/lib \
    --libexecdir=/usr/libexec --sysconfdir=/etc --disable-logind \
    --without-libpam --without-libbsd --without-selinux --without-audit \
    --with-bcrypt --with-yescrypt --with-group-name-max-length=32 \
    --with-acl --enable-nls --disable-rpath \
    --with-libintl-prefix="$BUILD_DIR/packages/gettext/stage/usr"

make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
# Install the release's prebuilt manuals without regenerating DocBook sources.
make -C man DESTDIR="$work/stage" install
# These manuals belong to Man-pages in the LFS baseline.
find "$work/stage/usr/share/man" -type f \( -name getspnam.3 -o -name passwd.5 \) -delete
rm -- "$work/stage/usr/lib/libsubid.la"
publish_package login passwd chage chfn chsh gpasswd newgrp su newuidmap newgidmap
