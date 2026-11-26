#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../scripts/lfs/gnu-package.sh"

prepare_package diffutils
# Select gnulib's replacements for the untestable ISO-8859-1 locale probes.
export gl_cv_func_strcasecmp_works=no gl_cv_func_strncasecmp_works=no
configure_package "$@"
make -C lib -j "${JOBS:-4}"
(cd src && generated_sources)
make -C src -j "${JOBS:-4}" bin_PROGRAMS='cmp diff' DESTDIR="$work/stage" install-binPROGRAMS

publish_package cmp diff
