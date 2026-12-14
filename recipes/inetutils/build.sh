#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"

package_begin inetutils

prepare_package inetutils
target_environment

target="$work/dependencies"
mkdir -p "$target/usr/include" "$target/usr/lib"
for provider in ncurses gettext; do
    stage=$(realpath -e "$BUILD_DIR/packages/$provider/stage")
    cp -a "$stage/usr/include/." "$target/usr/include/"
    cp -a "$stage/usr/lib/." "$target/usr/lib/"
done

find "$target/usr/lib" -name '*.la' -delete
export CPPFLAGS="-I$target/usr/include"
export LDFLAGS="-L$target/usr/lib -Wl,-rpath-link,$target/usr/lib"
export PKG_CONFIG_LIBDIR="$target/usr/lib/pkgconfig" PKG_CONFIG_SYSROOT_DIR="$target"

# Apply the LFS terminal capability fix and select its client-only profile.
sed -i 's/def HAVE_TERMCAP_TGETENT/ 1/' "$work/src/telnet/telnet.c"
export ac_cv_have_decl_clearerr_unlocked=no gl_cv_func_fflush_stdin=yes
export ac_cv_func_malloc_0_nonnull=no
# Cross configuration cannot inspect the target procfs.
export inetutils_cv_path_procnet_dev=/proc/net/dev
"$work/src/configure" --build="$(sh "$work/src/build-aux/config.guess")" \
    --host=mmix-unknown-linux --prefix=/usr --bindir=/usr/bin --localstatedir=/var \
    --disable-logger --disable-whois --disable-rcp --disable-rexec \
    --disable-rlogin --disable-rsh --disable-servers --disable-rpath \
    --with-libintl-prefix="$target/usr"

make -j "${JOBS:-4}"
# Ownership and setuid modes are applied by image assembly, not on the host.
make DESTDIR="$work/stage" SUIDMODE=-m0755 install
install -d "$work/stage/usr/sbin"
mv "$work/stage/usr/bin/ifconfig" "$work/stage/usr/sbin/ifconfig"
publish_package ftp hostname ping ping6 talk telnet tftp traceroute
