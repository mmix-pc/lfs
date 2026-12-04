#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/gnu-package.sh"

mkdir -p "$BUILD_DIR/lfs"
work=$(mktemp -d "$BUILD_DIR/lfs/development.XXXXXX")
mkdir "$work/stage"
package=development
publish_package
