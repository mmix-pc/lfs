#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"

package_begin systemd-man-pages

version=261.2
test "$(awk -F '\t' '$1 == "systemd" { print $3 }' "$project_root/recipes/systemd/sources.tsv")" = "$version"
prepare_package systemd-man-pages
mkdir -p "$work/stage/usr/share/man"
cp -a "$work/src/." "$work/stage/usr/share/man/"
test -f "$work/stage/usr/share/man/man1/systemctl.1"
publish_package
