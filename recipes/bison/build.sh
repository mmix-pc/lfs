#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"

package_begin bison

prepare_package bison
target_environment

gettext=$(realpath -e "$BUILD_DIR/packages/gettext/stage")
export CPPFLAGS="-I$gettext/usr/include" LDFLAGS="-L$gettext/usr/lib"
export ac_cv_have_decl_clearerr_unlocked=no gl_cv_func_fflush_stdin=yes
"$work/src/configure" --build="$(sh "$work/src/build-aux/config.guess")" \
    --host=mmix-unknown-linux --prefix=/usr --docdir=/usr/share/doc/bison-3.8.2 --enable-nls \
    --disable-rpath --with-libintl-prefix="$gettext/usr"

make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install

publish_package bison yacc
