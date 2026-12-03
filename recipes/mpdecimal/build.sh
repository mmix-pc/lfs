#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/shared-package.sh"

prepare_package mpdecimal
target_environment
configure_shared --enable-cxx --docdir=/usr/share/doc/mpdecimal-4.0.1
make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
publish_package
