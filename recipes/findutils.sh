#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../scripts/lfs/gnu-package.sh"

prepare_package findutils
configure_package "$@"
(cd gl/lib && generated_sources)
# shellcheck disable=SC2016 # GNU Make expands its object list.
make -C gl/lib -j "${JOBS:-4}" \
    'libgnulib_a_OBJECTS=$(filter-out %-freadahead.o %-fseterr.o %-getlocalename_l-unsafe.o,$(am_libgnulib_a_OBJECTS))' libgnulib.a
make -C lib -j "${JOBS:-4}" libfind.a
make -C find -j "${JOBS:-4}" DESTDIR="$work/stage" install-binPROGRAMS

publish_package find
