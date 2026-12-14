#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"

package_begin base-system

mkdir -p "$BUILD_DIR/packages"
work=$(mktemp -d "$BUILD_DIR/packages/base-system.XXXXXX")
mkdir "$work/stage"
# shellcheck disable=SC2034 # publish_package consumes the publication identity.
package=base-system
publish_package
