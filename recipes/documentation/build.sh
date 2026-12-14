#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"

package_begin documentation

mkdir -p "$BUILD_DIR/packages"
work=$(mktemp -d "$BUILD_DIR/packages/documentation.XXXXXX")
mkdir "$work/stage"
# shellcheck disable=SC2034 # publish_package consumes the publication identity.
package=documentation
publish_package
