#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"

package_begin network-tools

mkdir -p "$BUILD_DIR/packages"
work=$(mktemp -d "$BUILD_DIR/packages/network-tools.XXXXXX")
mkdir "$work/stage"
# shellcheck disable=SC2034 # publish_package consumes the publication identity.
package=network-tools
publish_package
