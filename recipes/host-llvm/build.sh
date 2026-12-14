#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/paths.sh"
prefix="$WORK_DIR/install/llvm"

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
work="$BUILD_DIR/tools/llvm-sdk"
managed="$WORK_DIR/install/llvm-managed"
mkdir -p "$BUILD_DIR/tools" "$WORK_DIR/install"
exec {lock}>"$BUILD_DIR/tools/.llvm-update.lock"
flock --exclusive --nonblock "$lock" || {
    echo "Another SDK update is using $BUILD_DIR" >&2
    exit 1
}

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
    exit 0
fi
publication=$(mktemp -d "$WORK_DIR/install/.llvm-link.XXXXXX")
ln -s llvm-managed "$publication/llvm"
if [[ -d $prefix && ! -L $prefix ]]; then
    mv -T --exchange "$publication/llvm" "$prefix"
    printf 'Previous SDK retained at %s\n' "$publication/llvm"
else
    mv -Tf "$publication/llvm" "$prefix"
    rmdir "$publication"
fi
