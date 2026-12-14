#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"
source "$(dirname "$0")/../../scripts/lib/autotools.sh"

package_begin xz

prepare_package xz
target_environment

# Libtool must not turn a staged .la dependency into an installed RPATH.
gettext="$work/gettext"
mkdir -p "$gettext/usr"
cp -a "$BUILD_DIR/packages/gettext/stage/usr/include" "$gettext/usr/"
cp -a "$BUILD_DIR/packages/gettext/stage/usr/lib" "$gettext/usr/"
find "$gettext" -name '*.la' -delete
export CPPFLAGS="-I$gettext/usr/include"
export LDFLAGS="-L$gettext/usr/lib"
configure_autotools --docdir=/usr/share/doc/xz-5.8.3 --enable-nls \
    --disable-rpath --with-libintl-prefix="$gettext/usr"
make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
rm -f "$work/stage/usr/lib/liblzma.la"
publish_package xz xzdec lzmadec lzmainfo xzcat unxz lzma unlzma lzcat \
    xzcmp xzdiff xzegrep xzfgrep xzgrep xzless xzmore \
    lzcmp lzdiff lzegrep lzfgrep lzgrep lzless lzmore
