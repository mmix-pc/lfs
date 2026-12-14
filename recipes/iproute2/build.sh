#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"

package_begin iproute2

prepare_package iproute2
target_environment

target="$work/dependencies"
mkdir -p "$target/usr/include" "$target/usr/lib"
for provider in elfutils libcap zlib zstd; do
    stage=$(realpath -e "$BUILD_DIR/packages/$provider/stage")
    cp -a "$stage/usr/include/." "$target/usr/include/"
    cp -a "$stage/usr/lib/." "$target/usr/lib/"
done

find "$target/usr/lib" -name '*.la' -delete
export CPPFLAGS="-I$target/usr/include"
export LDFLAGS="-L$target/usr/lib -Wl,-rpath-link,$target/usr/lib"
export PKG_CONFIG_LIBDIR="$target/usr/lib/pkgconfig" PKG_CONFIG_SYSROOT_DIR="$target"

cd "$work/src"
# LFS omits the Berkeley DB-dependent ARP daemon.
sed -i /ARPD/d Makefile
rm -- man/man8/arpd.8
export HOSTCC=cc LIBBPF_FORCE=off
./configure --prefix=/usr --libdir=/usr/lib
# Do not silently drop the baseline ELF and capability features.
grep -q -- '-DHAVE_ELF' config.mk
grep -q -- '-DHAVE_LIBCAP' config.mk
options=("CC=$CC" "HOSTCC=$HOSTCC" "AR=$AR" "CCOPTS=$target_cflags -pipe"
    NETNS_RUN_DIR=/run/netns SBINDIR=/usr/sbin)
make -j "${JOBS:-4}" "${options[@]}"
make "${options[@]}" DESTDIR="$work/stage" install
# Use the fixed guest interpreter rather than a PATH-dependent env lookup.
sed -i '1c\#!/usr/bin/python3' "$work/stage/usr/sbin/routel"
install -Dm644 COPYING README* ip/README.readpassphrase -t "$work/stage/usr/share/doc/iproute2-7.1.0"
publish_package
