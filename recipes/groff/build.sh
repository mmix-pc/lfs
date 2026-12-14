#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"

package_begin groff

prepare_package groff
target_environment
host=$(realpath -e "$BUILD_DIR/packages/host-groff/stage/usr/bin")
PAGE=A4 "$work/src/configure" --build="$(sh "$work/src/build-aux/config.guess")" \
    --host=mmix-unknown-linux --prefix=/usr --without-x
options=("GROFFBIN=$host/groff" "GROFF_BIN_PATH=$host" "PDFMOMBIN=env GROFF_COMMAND=$host/groff $host/pdfmom")
make -j1 "${options[@]}"
make "${options[@]}" DESTDIR="$work/stage" install
# Use the installed interpreter without depending on the runtime PATH.
sed -i '1s|^#!/usr/bin/env perl$|#!/usr/bin/perl|' \
    "$work/stage/usr/bin/"{glilypond,gperl,gpinyin}

# Keep the upstream documentation alias inside the relocatable rootfs.
ln -sfn ../examples/mom/mom-pdf.pdf "$work/stage/usr/share/doc/groff-1.24.1/pdf/mom-pdf.pdf"
publish_package groff troff grotty nroff grog tbl eqn pic
