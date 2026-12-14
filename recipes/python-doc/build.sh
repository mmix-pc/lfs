#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"

package_begin python-doc

version=3.14.7
test "$(awk -F '\t' '$1 == "python" { print $3 }' "$project_root/recipes/python/sources.tsv")" = "$version"
prepare_package python-doc
mkdir -p "$work/stage/usr/share/doc/python-$version"
cp -a "$work/src" "$work/stage/usr/share/doc/python-$version/html"
test -f "$work/stage/usr/share/doc/python-$version/html/py-modindex.html"
publish_package
