#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"
source "$(dirname "$0")/../../scripts/lib/autotools.sh"

package_begin mpc

prepare_package mpc
target_environment
export MAKEINFO="$BUILD_DIR/packages/host-texinfo/stage/usr/bin/makeinfo"

gmp=$(realpath -e "$BUILD_DIR/packages/gmp/stage")
mpfr=$(realpath -e "$BUILD_DIR/packages/mpfr/stage")
export CPPFLAGS="-I$gmp/usr/include -I$mpfr/usr/include"
export LDFLAGS="-L$gmp/usr/lib -L$mpfr/usr/lib -Wl,-rpath-link,$gmp/usr/lib"
configure_autotools --with-gmp="$gmp/usr" --with-mpfr="$mpfr/usr" \
    --docdir=/usr/share/doc/mpc-1.4.1
make -j "${JOBS:-4}"
make html
make DESTDIR="$work/stage" install install-html
rm "$work/stage/usr/lib/libmpc.la"
publish_package
