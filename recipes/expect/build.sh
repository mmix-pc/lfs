#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"

package_begin expect

# The official patch is applied before the package-local configure adaptation.
prepare_package expect
patch -d "$work/src" -p1 < "$(cached_archive expect expect-gcc15)"
apply_package_patches expect "$work/src" cross
target_environment

host=$(realpath -e "$BUILD_DIR/packages/host-tcl/stage/usr/bin/tclsh8.6")
tcl=$(realpath -e "$BUILD_DIR/packages/tcl/stage")
mkdir "$work/tcl-config"
sed "s|/usr/lib|$tcl/usr/lib|g; s|/usr/include|$tcl/usr/include|g" \
    "$tcl/usr/lib/tclConfig.sh" > "$work/tcl-config/tclConfig.sh"
export ac_cv_func_setpgrp_void=yes
export CPPFLAGS="-I$tcl/usr/include"
export LDFLAGS="-L$tcl/usr/lib"
"$work/src/configure" --build="$(cc -dumpmachine)" \
    --host=mmix-unknown-linux --prefix=/usr --mandir=/usr/share/man \
    --with-tcl="$work/tcl-config" --with-tclinclude="$tcl/usr/include" \
    --enable-shared --disable-rpath
make_options=("TCLSH=$host" CFLAGS_DEFAULT= LDFLAGS_DEFAULT= CFLAGS_OPTIMIZE= CFLAGS_DEBUG=)
make -j "${JOBS:-4}" "${make_options[@]}"
make DESTDIR="$work/stage" "${make_options[@]}" install
ln -s expect5.45.4/libexpect5.45.4.so "$work/stage/usr/lib/libexpect5.45.4.so"
publish_package expect
