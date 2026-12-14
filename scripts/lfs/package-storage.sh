# shellcheck shell=bash
# shellcheck disable=SC2154 # paths.sh and the recipe provide build paths and package.

mkdir -p "$BUILD_DIR/packages/.package-locks"
package_build_name=$(basename "$(dirname "$0")")
exec {package_writer}>"$BUILD_DIR/packages/.package-locks/$package_build_name"
flock --exclusive "$package_writer"
exec {package_reader}>"$BUILD_DIR/packages/.package-lifecycle.lock"
flock --shared "$package_reader"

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
