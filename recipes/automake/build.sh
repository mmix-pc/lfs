#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"

package_begin automake

# These packages install scripts and data; their generators run on the host.
command -v perl >/dev/null
command -v m4 >/dev/null
prepare_package automake
cd "$work/obj"
"$work/src/configure" --prefix=/usr PERL=/usr/bin/perl --docdir=/usr/share/doc/automake-1.18.1
make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
publish_package automake
