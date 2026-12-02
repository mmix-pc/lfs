#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/shared-package.sh"
prepare_package acl

target_environment
attr=$(realpath -e "$BUILD_DIR/lfs/attr/stage")
export CPPFLAGS="-I$attr/usr/include" LDFLAGS="-L$attr/usr/lib"
export PKG_CONFIG_LIBDIR="$attr/usr/lib/pkgconfig" PKG_CONFIG_SYSROOT_DIR="$attr"
configure_shared --sysconfdir=/etc --disable-nls

make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
rm -- "$work/stage/usr/lib/libacl.la"
publish_package getfacl setfacl
