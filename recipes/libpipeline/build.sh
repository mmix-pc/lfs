#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"
source "$(dirname "$0")/../../scripts/lib/autotools.sh"

package_begin libpipeline

prepare_package libpipeline
target_environment

# Empty pipelines allocate zero-length PID/status arrays. Use Gnulib
# allocation wrappers for the SDK's nullable zero-size results.
export ac_cv_func_malloc_0_nonnull=no ac_cv_func_calloc_0_nonnull=no
export ac_cv_func_realloc_0_nonnull=no

# No package-specific configure arguments are needed.
# shellcheck disable=SC2119
configure_autotools

make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
rm "$work/stage/usr/lib/libpipeline.la"

publish_package
