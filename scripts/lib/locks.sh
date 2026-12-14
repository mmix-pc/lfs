# shellcheck shell=bash

# Return an inherited descriptor in the caller's variable. Never unlink locks:
# another process may already be waiting on the same inode.
_acquire_build_lock() {
    local _lock_output=$1 _lock_path=$2 _lock_mode=$3 _lock_wait=$4 _lock_kind=$5
    local _lock_fd
    local -a _lock_options=()
    case "$_lock_mode" in
        shared|exclusive) _lock_options+=("--$_lock_mode") ;;
        *) echo "Invalid lock mode: $_lock_mode" >&2; return 1 ;;
    esac
    case "$_lock_wait" in
        wait) ;;
        nonblock) _lock_options+=(--nonblock) ;;
        *) echo "Invalid lock wait policy: $_lock_wait" >&2; return 1 ;;
    esac
    if [[ $_lock_kind == directory ]]; then
        [[ -d $_lock_path ]] || { echo "Missing lock directory: $_lock_path" >&2; return 1; }
        exec {_lock_fd}<"$_lock_path" || return
    else
        mkdir -p -- "${_lock_path%/*}" || return
        exec {_lock_fd}>>"$_lock_path" || return
    fi
    if ! flock "${_lock_options[@]}" "$_lock_fd"; then
        exec {_lock_fd}>&-
        echo "Cannot acquire $_lock_mode lock: $_lock_path" >&2
        return 1
    fi
    printf -v "$_lock_output" '%s' "$_lock_fd"
}

package_lock() {
    local _package_name=$2
    [[ $_package_name =~ ^[a-zA-Z0-9][a-zA-Z0-9_-]*$ ]] || {
        echo "Invalid package lock name: $_package_name" >&2
        return 1
    }
    _acquire_build_lock "$1" "${BUILD_DIR:?}/packages/.package-locks/$_package_name" \
        "${3:-exclusive}" "${4:-wait}" file
}

directory_lock() {
    _acquire_build_lock "$1" "$2" "${3:-exclusive}" "${4:-wait}" directory
}

release_build_lock() {
    local _release_fd=${!1}
    # Close only this descriptor; inherited child readers retain their locks.
    exec {_release_fd}>&-
    unset -v "$1"
}
