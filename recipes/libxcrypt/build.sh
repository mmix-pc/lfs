#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"
source "$(dirname "$0")/../../scripts/lib/autotools.sh"

package_begin libxcrypt
prepare_package libxcrypt
target_environment
configure_autotools --enable-hashes=strong,glibc --disable-obsolete-api --disable-failure-tokens

make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
# Consumers use pkg-config and the linker name; libtool archives embed build paths.
rm -- "$work/stage/usr/lib/libcrypt.la"
publish_package
