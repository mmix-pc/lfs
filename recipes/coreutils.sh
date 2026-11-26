#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../scripts/lfs/gnu-package.sh"

prepare_package coreutils
(cd "$work/src" && autoreconf -fv && automake -af)
configure_package --disable-acl --without-openssl
generated_sources

# These unused gnulib modules require libc-private stream or locale internals.
# shellcheck disable=SC2016 # GNU Make expands its object list.
make -j "${JOBS:-4}" \
    'lib_libcoreutils_a_OBJECTS=$(filter-out %-freadahead.o %-fseterr.o %-getlocalename_l-unsafe.o,$(am_lib_libcoreutils_a_OBJECTS))' \
    bin_PROGRAMS='src/mkdir src/cp src/rm' DESTDIR="$work/stage" install-binPROGRAMS

publish_package mkdir cp rm
