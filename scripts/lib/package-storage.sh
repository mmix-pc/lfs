# shellcheck shell=bash
# shellcheck disable=SC2154 # paths.sh and the recipe provide build paths and package.

# Functions consume BUILD_DIR, package/work and the lifecycle reader descriptor.
# Publication selects production content before atomically replacing its link.

# Call with the package's exclusive lock held. This is a completion marker,
# not an input cache: changes to source, configuration or dependencies are manual.
package_build_begin() {
    local name=$1 marker=$2 directory=$3 artifact complete=true
    shift 3
    package_build_marker=$marker
    [[ -f $marker && -d $directory ]] || complete=false
    for artifact; do
        [[ -e $artifact ]] || complete=false
    done
    if [[ ${PACKAGE_REBUILD:-} != "$name" && $complete == true ]]; then
        printf 'Skipping %s: already built (use make %s-rebuild to rebuild).\n' "$name" "$name"
        exit 0
    fi
    # A failed forced rebuild must not leave a reusable success marker.
    rm -f -- "$marker"
}

package_build_complete() {
    # Completion checks hold the same lock, so an empty marker needs no rename.
    : > "${package_build_marker:?Package build was not initialized}"
}

collect_retired_packages() (
    # Use a fresh descriptor: closing our reader must not unlock child readers.
    exec {collector}>"$BUILD_DIR/packages/.package-lifecycle.lock"
    flock --exclusive --nonblock "$collector" || return 0
    root=$(realpath -e -- "$BUILD_DIR/packages")
    for entry in "$root/.retired-packages/"*; do
        [[ -f "$entry" && ! -L "$entry" ]] || continue
        IFS= read -r -d '' retired < "$entry" || continue
        # The queue contains exact superseded paths, never directory patterns.
        [[ $retired == "$root/"* && $retired != "$root/".* ]] || continue
        parent=${retired%/*}
        if [[ $parent != "$root" ]]; then
            # Persistent package roots retire only their publication generations.
            [[ ${parent%/*} == "$root" && ${retired##*/} == generation.* ]] || continue
        fi
        if [[ ! -e "$retired" && ! -L "$retired" ]]; then
            rm -- "$entry"
            continue
        fi
        [[ -d "$retired" && ! -L "$retired" ]] || continue
        [[ $(realpath -e -- "$retired") == "$retired" ]] || continue
        referenced=false
        for publication in "$root/"* "$root/"*/stage; do
            [[ -L "$publication" ]] || continue
            target=$(realpath -m -- "$publication") || return 1
            if [[ "$target" == "$retired" || "$target" == "$retired/"* ]]; then
                referenced=true
                break
            fi
        done
        "$referenced" && continue
        # No directory links are followed; only directories need writable modes.
        find -P "$retired" -type d -exec chmod u+rwx {} + || return 1
        rm -rf -- "$retired" || return 1
        rm -- "$entry" || return 1
    done
)

retire_package_build() {
    local previous=$1 entry
    # Native helper paths and configured Systemd inputs may outlive a build.
    # Keep these explicitly rather than maintaining a general reference graph.
    case "$package" in
        host-*|systemd-prereqs) ;;
        *)
            if [[ -n "$previous" && "$previous" != "$(realpath -e -- "$work")" ]]; then
                if mkdir -p "$BUILD_DIR/packages/.retired-packages" &&
                    entry=$(mktemp "$BUILD_DIR/packages/.retired-packages/retired.XXXXXX"); then
                    printf '%s\0' "$previous" > "$entry" ||
                        echo 'package cleanup: could not queue the previous build' >&2
                else
                    echo 'package cleanup: could not queue the previous build' >&2
                fi
            fi
            ;;
    esac
    # Publication is the final recipe operation. Remaining child processes keep
    # their inherited shared lock, and busy readers defer queue processing.
    exec {package_reader}>&-
    if ! collect_retired_packages; then
        echo 'package cleanup deferred; the published package is unchanged' >&2
    fi
}

publish_package() {
    local program previous=
    if [[ -L "$BUILD_DIR/packages/$package" ]]; then
        previous=$(realpath -e -- "$BUILD_DIR/packages/$package") || previous=
    fi
    for program; do
        test -x "$work/stage/usr/bin/$program"
    done
    (cd "$work/stage" && find . -mindepth 1 -printf '%P\n' | LC_ALL=C sort) > "$work/inventory.txt"
    python3 "$project_root/scripts/tools/rootfs-content.py" prepare \
        --package "$package" --rules "$project_root/recipes/$package/rootfs.list" --work "$work"
    ln -s "${work##*/}" "$work/current"
    mv -Tf "$work/current" "$BUILD_DIR/packages/$package"
    package_build_complete
    retire_package_build "$previous"
}
