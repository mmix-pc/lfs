#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/shared-package.sh"

prepare_package gperf
target_environment
configure_shared --docdir=/usr/share/doc/gperf-3.3
make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
publish_package gperf
