#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/paths.sh"
source "$(dirname "$0")/../../scripts/lib/locks.sh"
source "$(dirname "$0")/../../scripts/lib/package-storage.sh"

workspace_begin
prefix="$WORK_DIR/host/llvm"

if [[ $LLVM_PREFIX != "$prefix" ]]; then
    if [[ ! -x $LLVM_PREFIX/bin/clang || ! -x $LLVM_PREFIX/bin/ld.lld ||
          ! -f $LLVM_PREFIX/sysroots/mmix-unknown-linux/usr/lib/libc.a ]]; then
        echo "Incomplete MMIX Linux toolchain at $LLVM_PREFIX" >&2
        exit 1
    fi
    printf 'Using external MMIX Linux toolchain at %s\n' "$LLVM_PREFIX"
    exit 0
fi

builder="$WORK_DIR/sources/llvm/llvm/utils/mmix/build-linux-toolchain.py"
work="$BUILD_DIR/packages/host-llvm"
managed="$WORK_DIR/host/llvm-managed"
mkdir -p "$BUILD_DIR/packages" "$WORK_DIR/host"
package_lock lock host-llvm exclusive nonblock
package_build_begin host-llvm "$work/.built" "$prefix" \
    "$prefix/bin/clang" "$prefix/bin/ld.lld" \
    "$prefix/sysroots/mmix-unknown-linux/usr/lib/libc.a"

mode=full
if [[ -f $work/state/build.json ]]; then
    mode=incremental
fi
jobs=${JOBS:-4}
[[ $jobs =~ ^[1-9][0-9]*$ ]] || { echo 'JOBS must be a positive integer' >&2; exit 1; }
if (( jobs > 4 )); then
    echo 'The upstream SDK builder supports at most four workers; using four.'
    jobs=4
fi
args=(--linux-source "$LINUX_SOURCE" --build-dir "$work" --prefix "$managed"
    --mode "$mode" --jobs "$jobs")
if [[ -e $managed ]]; then
    args+=(--replace-managed --discard-previous)
fi
printf 'Building MMIX Linux SDK in %s mode using %s\n' "$mode" "$work"
python3 "$builder" "${args[@]}"

# Publish the default path only after upstream validation and installation pass.
if [[ -L $prefix && $(readlink "$prefix") == llvm-managed ]]; then
    package_build_complete
    exit 0
fi
publication=$(mktemp -d "$WORK_DIR/host/.llvm-link.XXXXXX")
ln -s llvm-managed "$publication/llvm"
if [[ -d $prefix && ! -L $prefix ]]; then
    mv -T --exchange "$publication/llvm" "$prefix"
    printf 'Previous SDK retained at %s\n' "$publication/llvm"
else
    mv -Tf "$publication/llvm" "$prefix"
    rmdir "$publication"
fi
package_build_complete
