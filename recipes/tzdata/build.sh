#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"

package_begin tzdata

package=tzdata
archive=$(cached_archive "$package")
mkdir -p "$BUILD_DIR/packages"
work=$(mktemp -d "$BUILD_DIR/packages/tzdata-build.XXXXXX")
mkdir -p "$work/src" "$work/stage/usr/share/zoneinfo"/{posix,right}
tar -xf "$archive" -C "$work/src"
cd "$work/src"
zoneinfo="$work/stage/usr/share/zoneinfo"
# TZif output is architecture independent; the native compiler is not installed.
zic --version > "$work/zic-version.txt"
for zone in etcetera southamerica northamerica europe africa antarctica asia australasia backward; do
    zic -L /dev/null -d "$zoneinfo" "$zone"
    zic -L /dev/null -d "$zoneinfo/posix" "$zone"
    zic -L leapseconds -d "$zoneinfo/right" "$zone"
done
install -m644 zone.tab zone1970.tab iso3166.tab "$zoneinfo/"
zic -d "$zoneinfo" -p America/New_York
publish_package
