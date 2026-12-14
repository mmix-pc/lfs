#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"

package_begin dejagnu

prepare_package dejagnu
unset CFLAGS CXXFLAGS CPPFLAGS LDFLAGS LIBRARY_PATH CPATH C_INCLUDE_PATH CPLUS_INCLUDE_PATH
export CC=cc CXX=c++

# DejaGNU installs scripts and data; only its manual generator runs on the host.
makeinfo=$(realpath -e "$BUILD_DIR/packages/host-texinfo/stage/usr/bin/makeinfo")
cd "$work/obj"
"$work/src/configure" --prefix=/usr
"$makeinfo" --html --no-split -o doc/dejagnu.html "$work/src/doc/dejagnu.texi"
"$makeinfo" --plaintext -o doc/dejagnu.txt "$work/src/doc/dejagnu.texi"
make DESTDIR="$work/stage" install
install -d "$work/stage/usr/share/doc/dejagnu-1.6.3"
install -m 0644 doc/dejagnu.{html,txt} "$work/stage/usr/share/doc/dejagnu-1.6.3/"
publish_package runtest
