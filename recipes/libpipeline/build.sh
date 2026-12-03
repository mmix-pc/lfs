#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/shared-package.sh"

prepare_package libpipeline
target_environment

# No package-specific configure arguments are needed.
# shellcheck disable=SC2119
configure_shared

make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
rm "$work/stage/usr/lib/libpipeline.la"

publish_package
