#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../scripts/lfs/gnu-package.sh"

prepare_package grep
configure_package --disable-perl-regexp
make -C lib -j "${JOBS:-4}"
(cd src && generated_sources)
make -C src -j "${JOBS:-4}" DESTDIR="$work/stage" install-binPROGRAMS

publish_package grep
