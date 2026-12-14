#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"
source "$(dirname "$0")/../../scripts/lib/autotools.sh"

package_begin gperf

prepare_package gperf
target_environment
configure_autotools --docdir=/usr/share/doc/gperf-3.3
make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
publish_package gperf
