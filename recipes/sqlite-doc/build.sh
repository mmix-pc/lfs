#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/gnu-package.sh"

version=3530400
test "$(awk -F '\t' '$1 == "sqlite" { print $3 }' "$project_root/recipes/sqlite/sources.tsv")" = "$version"
archive=$(cached_archive sqlite-doc)
package=sqlite-doc
mkdir -p "$BUILD_DIR/packages"
work=$(mktemp -d "$BUILD_DIR/packages/sqlite-doc-build.XXXXXX")
mkdir -p "$work/src" "$work/stage/usr/share/doc"
python3 -m zipfile -e "$archive" "$work/src"
cp -a "$work/src/sqlite-doc-$version" "$work/stage/usr/share/doc/sqlite-3.53.4"
test -f "$work/stage/usr/share/doc/sqlite-3.53.4/lang.html"
publish_package
