#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"
source "$(dirname "$0")/../../scripts/lib/autotools.sh"

package_begin mpfr

prepare_package mpfr
target_environment
export MAKEINFO="$BUILD_DIR/packages/host-texinfo/stage/usr/bin/makeinfo"
gmp=$(realpath -e "$BUILD_DIR/packages/gmp/stage")

# Use upstream portable limb arithmetic instead of GCC-specific MMIX assembly.
export CPPFLAGS="-DNO_ASM -I$gmp/usr/include" LDFLAGS="-L$gmp/usr/lib"
configure_autotools --with-gmp="$gmp/usr" --enable-thread-safe --docdir=/usr/share/doc/mpfr-4.2.2
make -j "${JOBS:-4}"
make html
make DESTDIR="$work/stage" install install-html
rm -- "$work/stage/usr/lib/libmpfr.la"
publish_package
