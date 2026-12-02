#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/shared-package.sh"
prepare_package attr

target_environment
configure_shared --sysconfdir=/etc --disable-nls

make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
rm -- "$work/stage/usr/lib/libattr.la"
publish_package getfattr setfattr
