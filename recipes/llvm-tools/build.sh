#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/gnu-package.sh"
source "$(dirname "$0")/sdk.sh"

mkdir -p "$BUILD_DIR/lfs" "$BUILD_DIR/tools" "$BUILD_DIR/install"
exec {lock}>"$BUILD_DIR/lfs/.llvm-native.lock"
flock --exclusive "$lock"
source_dir="$BUILD_DIR/sources/llvm"
# shellcheck disable=SC2154 # paths.sh initializes project_root.
revision=$(awk -F '\t' '$1 == "llvm" { print $4 }' "$project_root/manifests/tools.tsv")
if [[ ! $revision =~ ^[0-9a-f]{40}$ || $(git -C "$source_dir" rev-parse HEAD) != "$revision" ||
      -n $(git -C "$source_dir" status --porcelain --untracked-files=no) ]]; then
    echo 'LLVM checkout must match the clean pinned revision; run make fetch.' >&2
    exit 1
fi

native_work="$BUILD_DIR/tools/llvm-native"
provider="$BUILD_DIR/install/llvm-native"
mode=full
if [[ -f $native_work/state/build.json ]]; then
    mode=incremental
fi
jobs=${JOBS:-4}
[[ $jobs =~ ^[1-9][0-9]*$ ]] || { echo 'JOBS must be a positive integer' >&2; exit 1; }
if (( jobs > 4 )); then
    jobs=4
fi
sdk=$(native_sdk)
args=(--sdk "$sdk" --build-dir "$native_work"
    --prefix "$provider" --mode "$mode" --jobs "$jobs")
if [[ -e $provider ]]; then
    args+=(--replace-managed --discard-previous)
fi
# LLVM uses its upstream build policy independently of target package flags.
python3 "$source_dir/llvm/utils/mmix/build-linux-native-tools.py" "${args[@]}"

work=$(mktemp -d "$BUILD_DIR/lfs/llvm-tools-build.XXXXXX")
mkdir -p "$work/stage/usr/bin" "$work/clang-input/usr/bin" "$work/clang-input/usr/lib/clang"
for program in llvm-ar llvm-ranlib llvm-nm llvm-objcopy llvm-strip llvm-objdump \
    llvm-readobj llvm-readelf llvm-size llvm-strings llvm-cxxfilt llvm-symbolizer \
    llvm-addr2line llvm-mc ld.lld; do
    input="$provider/usr/bin/$program"
    target=$(readlink "$input" || true)
    if [[ -L $input && $target != */* && -f $work/stage/usr/bin/$target ]]; then
        cp -a "$input" "$work/stage/usr/bin/"
    else
        cp -L --preserve=mode,timestamps "$input" "$work/stage/usr/bin/"
    fi
done
for alias in ar ranlib nm objcopy strip objdump readelf size strings addr2line; do
    ln -s "llvm-$alias" "$work/stage/usr/bin/$alias"
done
ln -s llvm-cxxfilt "$work/stage/usr/bin/c++filt"
ln -s ld.lld "$work/stage/usr/bin/ld"
install -Dm0644 "$source_dir/llvm/LICENSE.TXT" "$work/stage/usr/share/doc/llvm-tools/LICENSE.TXT"

# Snapshot Clang inputs with this generation, independently of later publication.
cp -L --preserve=mode,timestamps "$provider/usr/bin/clang" "$work/clang-input/usr/bin/"
ln -s clang "$work/clang-input/usr/bin/clang++"
cp -a "$provider/usr/bin/mmix-unknown-linux.cfg" \
    "$provider/usr/bin/mmix-unknown-linux-unknown.cfg" "$work/clang-input/usr/bin/"
for resource in "$provider/usr/lib/clang/"*; do
    mkdir "$work/clang-input/usr/lib/clang/${resource##*/}"
    cp -a "$resource/include" "$work/clang-input/usr/lib/clang/${resource##*/}/"
done
install -Dm0644 "$source_dir/clang/LICENSE.TXT" "$work/clang-input/usr/share/doc/clang/LICENSE.TXT"
cp "$provider/usr/share/mmix/linux-native-tools.json" "$work/native-tools.json"
printf '%s\n' "$revision" > "$work/source-revision"

package=llvm-tools
publish_package ld.lld llvm-ar llvm-mc
