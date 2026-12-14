#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"
source "$(dirname "$0")/../../scripts/lib/autotools.sh"

package_begin gettext

prepare_package gettext

target_environment
# LLVM libc may return NULL for zero-size allocations.
export ac_cv_func_malloc_0_nonnull=no
configure_autotools --disable-java --without-emacs --docdir=/usr/share/doc/gettext-1.0

make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
find "$work/stage/usr/lib" -name '*.la' -delete
# Avoid resolving the packaged Python helper through the caller's PATH.
sed -i '1s|^#! /usr/bin/env python3$|#!/usr/bin/python3|' "$work/stage/usr/bin/spit"

publish_package autopoint envsubst gettext gettextize msgattrib msgcat msgcmp msgcomm \
    msgconv msgen msgexec msgfilter msgfmt msggrep msginit msgmerge msgunfmt msguniq \
    ngettext recode-sr-latin xgettext
