#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"

package_begin make

prepare_package make
target_environment
gettext=$(realpath -e "$BUILD_DIR/packages/gettext/stage")
export CPPFLAGS="-I$gettext/usr/include" LDFLAGS="-L$gettext/usr/lib"
export ac_cv_have_decl_clearerr_unlocked=no gl_cv_func_fflush_stdin=yes
export ac_cv_func_malloc_0_nonnull=no
guess=$(find "$work/src" -name config.guess -print -quit)
"$work/src/configure" --build="$(sh "$guess")" --host=mmix-unknown-linux --prefix=/usr --enable-nls --disable-rpath --with-libintl-prefix="$gettext/usr" --without-guile
make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
publish_package make
