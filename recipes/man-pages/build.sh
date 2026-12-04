#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/gnu-package.sh"

prepare_package man-pages
cd "$work/src"
# Libxcrypt owns these interfaces and their manuals.
rm -- man3/crypt*
make -R GIT=false prefix=/usr DESTDIR="$work/stage" install
publish_package
