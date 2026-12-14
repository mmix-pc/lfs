# shellcheck shell=bash
# Requires initialized project_root, DOWNLOADS_DIR and BUILD_DIR.
# cached_archive prints a verified cache path; unpack/prepare set package and work.
source "$(dirname "${BASH_SOURCE[0]}")/patches.sh"

cached_archive() {
    local owner=$1 name=${2:-$1} fields url algorithm checksum archive checksum_tool
    fields=$(python3 "$project_root/scripts/tools/sources.py" archive "$owner" "$name") || return
    IFS=$'\t' read -r url algorithm checksum <<< "$fields"
    case "$algorithm" in
        md5) checksum_tool=md5sum ;;
        sha256) checksum_tool=sha256sum ;;
        *) echo "Unsupported archive checksum: $algorithm" >&2; return 1 ;;
    esac
    archive="$DOWNLOADS_DIR/archives/$checksum/${url##*/}"
    printf '%s  %s\n' "$checksum" "$archive" | "$checksum_tool" -c - >&2 || return 1
    printf '%s\n' "$archive"
}

# An optional source owner lets native helpers share a target package's pin.
unpack_package() {
    package=$1
    local archive
    archive=$(cached_archive "${3:-$package}" "${2:-$package}") || return
    mkdir -p "$BUILD_DIR/packages" || return
    work=$(mktemp -d "$BUILD_DIR/packages/$package-build.XXXXXX") || return
    echo "Building $package in $work"
    mkdir "$work"/{src,obj,stage} || return
    tar -xf "$archive" --strip-components=1 -C "$work/src"
}

# Apply local patches after extraction. Recipes with upstream patches can call
# unpack_package, apply those patches, then apply_package_patches explicitly.
prepare_package() {
    unpack_package "$@" || return
    apply_package_patches "$package" "$work/src"
}
