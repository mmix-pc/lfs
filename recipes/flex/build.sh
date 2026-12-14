#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"
source "$(dirname "$0")/../../scripts/lib/autotools.sh"

package_begin flex

prepare_package flex
target_environment

gettext=$(realpath -e "$BUILD_DIR/packages/gettext/stage")
export CPPFLAGS="-I$gettext/usr/include" LDFLAGS="-L$gettext/usr/lib"
# Use release-generated scanner sources when cross-compiling.
configure_autotools --disable-bootstrap --docdir=/usr/share/doc/flex-2.6.4 --enable-nls \
    --disable-rpath --with-libintl-prefix="$gettext/usr"

make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
ln -s flex "$work/stage/usr/bin/lex"
ln -s flex.1 "$work/stage/usr/share/man/man1/lex.1"

publish_package flex lex
