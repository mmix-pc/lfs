#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../paths.sh"

fail() {
    echo "rootfs: $*" >&2
    exit 1
}

check_executable() {
    local elf
    elf=$(LC_ALL=C "$LLVM_PREFIX/bin/llvm-readobj" --file-headers --program-headers "$1")
    [[ "$elf" == *'Machine: EM_MMIX '* && "$elf" == *'DataEncoding: BigEndian '* &&
        "$elf" == *'Class: 64-bit '* && "$elf" == *'Type: Executable '* && "$elf" == *'Type: PT_LOAD '* &&
        "$elf" != *'Type: PT_INTERP '* && "$elf" != *'Type: PT_DYNAMIC '* ]] ||
        fail "expected a static MMIX executable: $1"
}

mkdir -p "$BUILD_DIR"
exec {lock}<"$BUILD_DIR"
flock --exclusive "$lock"

rootfs="$BUILD_DIR/rootfs"
[[ ! -L "$rootfs" && ( ! -e "$rootfs" || -d "$rootfs" ) ]] || fail "expected a directory at $rootfs"
work=$(mktemp -d "$(realpath -e -- "$BUILD_DIR")/.rootfs.XXXXXX")

cleanup() {
    # A previous tree may contain read-only directories with children.
    find "$work" -type d -exec chmod u+rwx -- {} \;
    rm -rf -- "$work"
}

trap '[[ ! -d "$work" ]] || cleanup' EXIT
declare -A entries=()
links=()
while read -r type path mode input extra; do
    [[ -n "$type" && "$type" != '#'* ]] || continue
    [[ -n "$path" && -z "$extra" && "$mode" =~ ^[0-7]{4}$ ]] || fail "invalid entry: $type $path"
    [[ ! -v "entries[$path]" ]] || fail "duplicate destination: $path"
    if [[ "$path" != . ]]; then
        [[ "$path" =~ ^[a-zA-Z0-9._+/-]+$ && "/$path/" != *//* &&
            "/$path/" != */../* && "/$path/" != */./* ]] || fail "invalid guest path: $path"
        parent=$(dirname -- "$path")
        [[ "${entries[$parent]:-}" == dir ]] || fail "missing directory: $parent"
    fi
    entries[$path]=$type
    dest="$work/$path"

    case "$type" in
        dir)
            [[ -z "$input" ]] || fail "unexpected directory input: $input"
            if [[ "$path" != . ]]; then
                mkdir -- "$dest"
            fi
            chmod "$mode" "$dest"
            ;;
        file)
            source_file="$BUILD_DIR/$input"
            [[ -f "$source_file" && ! -L "$source_file" ]] || fail "missing regular file: $source_file"
            install -m "$mode" -T -- "$source_file" "$dest"
            if [[ -x "$dest" ]]; then
                check_executable "$dest"
            fi
            ;;
        char)
            # The packager emits this device directly into the archive.
            [[ "$input" =~ ^[0-9]+:[0-9]+$ ]] || fail "invalid device numbers: $input"
            ;;
        link)
            [[ "$mode" == 0777 && -n "$input" && "$input" != /* ]] || fail "invalid link: $path"
            ln -sT -- "$input" "$dest"
            links+=("$dest")
            ;;
        *) fail "unknown entry type: $type" ;;
    esac
done < "$project_root/manifests/rootfs-layout"

for link in "${links[@]}"; do
    resolved=$(realpath -e -- "$link") || fail "unresolved link: $link"
    [[ "$resolved" == "$work" || "$resolved" == "$work/"* ]] || fail "link escapes guest root: $link"
done

[[ -x "$work/bin/sh" && "$work/bin/sh" -ef "$work/usr/bin/bash" ]] || fail "unresolved shell: /bin/sh"

if [[ -d "$rootfs" ]]; then
    mv -T --exchange --no-copy -- "$work" "$rootfs"
else
    mv -T -- "$work" "$rootfs"
fi
