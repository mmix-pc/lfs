#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"
source "$(dirname "$0")/../../scripts/lib/autotools.sh"

package_begin libtool

prepare_package libtool
target_environment
export LD="$LLVM_PREFIX/bin/ld.lld"

configure_autotools --enable-cxx-stdlib

make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
rm -f "$work/stage/usr/lib/libltdl.a" "$work/stage/usr/lib/libltdl.la"
# shellcheck disable=SC2154 # paths.sh initializes project_root.
python3 "$project_root/recipes/libtool/configure-installed.py" \
    "$work/stage/usr/bin/libtool" "$LLVM_PREFIX"
# Installed scripts use the image's fixed interpreter paths.
sed -i '1s|^#! /usr/bin/env sh$|#!/bin/sh|' "$work/stage/usr/bin/libtoolize"

publish_package libtool libtoolize
