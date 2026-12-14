#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"

package_begin tcl-doc

version=8.6.18
test "$(awk -F '\t' '$1 == "tcl" { print $3 }' "$project_root/recipes/tcl/sources.tsv")" = "$version"
prepare_package tcl-doc
mkdir -p "$work/stage/usr/share/doc/tcl-$version"
cp -a "$work/src/html/." "$work/stage/usr/share/doc/tcl-$version/"
test -f "$work/stage/usr/share/doc/tcl-$version/TclCmd/contents.htm"
publish_package
