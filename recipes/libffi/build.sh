#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"
source "$(dirname "$0")/../../scripts/lib/autotools.sh"

package_begin libffi

prepare_package libffi
(cd "$work/src" && autoreconf -fi)
target_environment
configure_autotools --without-gcc-arch --disable-multi-os-directory --disable-exec-static-tramp
make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
rm -- "$work/stage/usr/lib/libffi.la"
publish_package
