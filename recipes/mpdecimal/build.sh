#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"
source "$(dirname "$0")/../../scripts/lib/autotools.sh"

package_begin mpdecimal

prepare_package mpdecimal
target_environment
configure_autotools --enable-cxx --docdir=/usr/share/doc/mpdecimal-4.0.1
make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
publish_package
