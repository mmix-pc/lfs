#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../scripts/lfs/gnu-package.sh"

prepare_package sed
configure_package "$@"
generated_sources

# sed has no reference to gnulib's private FILE error-bit setter on Linux.
# shellcheck disable=SC2016 # GNU Make expands its object list.
make -j "${JOBS:-4}" 'lib_libsed_a_OBJECTS=$(filter-out %-fseterr.o,$(am_lib_libsed_a_OBJECTS))' \
    DESTDIR="$work/stage" install-binPROGRAMS

publish_package sed
