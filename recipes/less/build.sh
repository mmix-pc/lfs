#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"

package_begin less

prepare_package less
target_environment

ncurses=$(realpath -e "$BUILD_DIR/packages/ncurses/stage")
export CPPFLAGS="-I$ncurses/usr/include"
export LDFLAGS="-L$ncurses/usr/lib"
"$work/src/configure" --build="$(cc -dumpmachine)" \
    --host=mmix-unknown-linux --prefix=/usr --sysconfdir=/etc
make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
test -x "$work/stage/usr/libexec/lessecho"
publish_package less lesskey
