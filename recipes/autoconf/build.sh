#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"

package_begin autoconf

# These packages install scripts and data; their generators run on the host.
command -v perl >/dev/null
command -v m4 >/dev/null
prepare_package autoconf
cd "$work/obj"
"$work/src/configure" --prefix=/usr --with-lispdir=/usr/share/emacs/site-lisp \
    PERL=/usr/bin/perl M4=/usr/bin/m4 CONFIG_SHELL=/bin/bash
make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
publish_package autoconf
