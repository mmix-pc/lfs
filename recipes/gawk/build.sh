#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"
source "$(dirname "$0")/../../scripts/lib/autotools.sh"

package_begin gawk

prepare_package gawk
target_environment
gettext=$(realpath -e "$BUILD_DIR/packages/gettext/stage")
export CPPFLAGS="-I$gettext/usr/include" LDFLAGS="-L$gettext/usr/lib"
export ac_cv_have_decl_clearerr_unlocked=no gl_cv_func_fflush_stdin=yes
export ac_cv_func_malloc_0_nonnull=no

# Match the LFS profile by excluding the upstream extras directory.
sed -i 's/extras//' "$work/src/Makefile.in"
readline=$(realpath -e "$BUILD_DIR/packages/readline/stage")
ncurses=$(realpath -e "$BUILD_DIR/packages/ncurses/stage")
export CPPFLAGS="$CPPFLAGS -I$readline/usr/include -I$ncurses/usr/include"
export LDFLAGS="$LDFLAGS -L$readline/usr/lib -L$ncurses/usr/lib -Wl,-rpath-link,$ncurses/usr/lib"
mpfr=$(realpath -e "$BUILD_DIR/packages/mpfr/stage")
gmp=$(realpath -e "$BUILD_DIR/packages/gmp/stage")
export CPPFLAGS="$CPPFLAGS -I$mpfr/usr/include -I$gmp/usr/include"
export LDFLAGS="$LDFLAGS -L$mpfr/usr/lib -L$gmp/usr/lib -Wl,-rpath-link,$gmp/usr/lib"

configure_autotools --enable-mpfr --enable-nls --disable-rpath --with-libintl-prefix="$gettext/usr"
grep -q '^#define HAVE_MPFR 1' config.h
make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
ln -s gawk.1 "$work/stage/usr/share/man/man1/awk.1"
install -d "$work/stage/usr/share/doc/gawk-5.4.1"
install -m 0644 "$work/src/doc/awkforai.txt" "$work/src/doc/"*.{eps,pdf,jpg} \
    "$work/stage/usr/share/doc/gawk-5.4.1/"
publish_package gawk
