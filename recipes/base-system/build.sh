#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/gnu-package.sh"

mkdir -p "$BUILD_DIR/lfs"
work=$(mktemp -d "$BUILD_DIR/lfs/base-system.XXXXXX")
mkdir "$work/stage"
package=base-system
publish_package
