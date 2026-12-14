#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"

package_begin bash

prepare_package bash
target_environment

# Isolate target headers and libraries from host dependency discovery.
target="$work/dependencies"
mkdir -p "$target/usr/include" "$target/usr/lib"
for provider in readline ncurses gettext; do
    stage=$(realpath -e "$BUILD_DIR/packages/$provider/stage")
    cp -a "$stage/usr/include/." "$target/usr/include/"
    cp -a "$stage/usr/lib/." "$target/usr/lib/"
done
find "$target/usr/lib" -name '*.la' -delete
export CPPFLAGS="-I$target/usr/include"
export LDFLAGS="-L$target/usr/lib -Wl,-rpath-link,$target/usr/lib"
export PKG_CONFIG_LIBDIR="$target/usr/lib/pkgconfig" PKG_CONFIG_SYSROOT_DIR="$target"
export CFLAGS_FOR_BUILD='-O2 -std=gnu17' LDFLAGS_FOR_BUILD=
# Linux exposes process descriptors through procfs; wait status uses bits 8-15.
export bash_cv_dev_fd=whacky bash_cv_dev_stdin=absent bash_cv_wexitstatus_offset=8
export ac_cv_have_decl_clearerr_unlocked=no

"$work/src/configure" --build="$(sh "$work/src/support/config.guess")" \
    --host=mmix-unknown-linux --prefix=/usr --docdir=/usr/share/doc/bash-5.3 \
    --without-bash-malloc --with-installed-readline --enable-readline \
    --enable-nls --enable-process-substitution --disable-rpath \
    --with-libintl-prefix="$target/usr"

for feature in READLINE JOB_CONTROL PROCESS_SUBSTITUTION ENABLE_NLS HAVE_DEV_FD; do
    grep -qx "#define $feature 1" config.h || {
        echo "Bash requires $feature" >&2
        exit 1
    }
done

make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
publish_package bash bashbug
