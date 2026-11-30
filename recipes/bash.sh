#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../scripts/paths.sh"
source "$project_root/scripts/lfs/target-build.sh"
target_build_options
IFS=$'\t' read -r url checksum < <(awk -F '\t' '$1 == "bash" && $2 == "archive" {print $3 "\t" $4}' manifests/lfs-packages.tsv)
archive="$DOWNLOADS_DIR/archives/$checksum/${url##*/}"
printf '%s  %s\n' "$checksum" "$archive" | md5sum -c -

# Publish a complete package tree only after a successful install.
mkdir -p "$BUILD_DIR/lfs"
work=$(mktemp -d "$BUILD_DIR/lfs/bash-build.XXXXXX")
printf 'Building Bash in %s\n' "$work"
mkdir "$work/src" "$work/obj" "$work/stage"
tar -xf "$archive" --strip-components=1 -C "$work/src"
source "$project_root/scripts/lfs/patches.sh"
apply_package_patches bash "$work/src"

cd "$work/obj"
unset CPATH C_INCLUDE_PATH CPLUS_INCLUDE_PATH LIBRARY_PATH COMPILER_PATH
export CONFIG_SITE=/dev/null
export CC="$LLVM_PREFIX/bin/clang --target=mmix-unknown-linux" CC_FOR_BUILD=cc
export CFLAGS="$target_cflags" CXXFLAGS="$target_cflags"
export CFLAGS_FOR_BUILD='-O2 -std=gnu17' LDFLAGS_FOR_BUILD=
export AR="$LLVM_PREFIX/bin/llvm-ar" RANLIB="$LLVM_PREFIX/bin/llvm-ranlib"
export NM="$LLVM_PREFIX/bin/llvm-nm" STRIP="$LLVM_PREFIX/bin/llvm-strip"
export LDFLAGS=-static
export bash_cv_dev_fd=absent bash_cv_dev_stdin=absent bash_cv_wexitstatus_offset=8
export ac_cv_have_decl_clearerr_unlocked=no

"$work/src/configure" --build="$(sh "$work/src/support/config.guess")" \
    --host=mmix-unknown-linux --prefix=/usr --enable-static-link \
    --without-bash-malloc --disable-readline --disable-nls --disable-process-substitution
make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
test -x "$work/stage/usr/bin/bash"
(cd "$work/stage" && find . -mindepth 1 -printf '%P\n' | LC_ALL=C sort) > "$work/inventory.txt"

ln -s "${work##*/}" "$work/current"
mv -Tf "$work/current" "$BUILD_DIR/lfs/bash"
