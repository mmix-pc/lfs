# shellcheck shell=bash
# Compose package operations without initializing the workspace on import.
source "$(dirname "${BASH_SOURCE[0]}")/paths.sh"
source "$(dirname "${BASH_SOURCE[0]}")/locks.sh"
source "$(dirname "${BASH_SOURCE[0]}")/package-sources.sh"
source "$(dirname "${BASH_SOURCE[0]}")/package-storage.sh"

# The explicit recipe identity owns locks and dependency metadata. Source and
# publication identities remain package-specific and may differ from this name.
package_begin() {
    if [[ -v package_build_name ]]; then
        echo 'Package build already initialized' >&2
        return 1
    fi
    workspace_begin || return
    package_lock package_writer "$1" || return
    package_build_begin "$1" "$BUILD_DIR/packages/$1/stage/../.built" \
        "$BUILD_DIR/packages/$1/stage" "$BUILD_DIR/packages/$1/rootfs" \
        "$BUILD_DIR/packages/$1/rootfs-manifest.tsv" \
        "$BUILD_DIR/packages/$1/rootfs-selection.json" || return
    if ! exec {package_reader}>"$BUILD_DIR/packages/.package-lifecycle.lock"; then
        release_build_lock package_writer
        return 1
    fi
    if ! flock --shared "$package_reader"; then
        release_build_lock package_reader
        release_build_lock package_writer
        return 1
    fi
    # Stage/source helpers populate these outputs; they are not local variables.
    declare -g package work project_root
    package_build_name=$1
}
