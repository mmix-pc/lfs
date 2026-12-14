#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"

package_begin man-pages

prepare_package man-pages
cd "$work/src"
# Libxcrypt owns these interfaces and their manuals.
rm -- man3/crypt*
make -R GIT=false prefix=/usr DESTDIR="$work/stage" install
publish_package
