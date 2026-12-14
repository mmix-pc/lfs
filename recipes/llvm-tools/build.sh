#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/gnu-package.sh"
source "$(dirname "$0")/sdk.sh"

mkdir -p "$BUILD_DIR/packages"
exec {lock}>"$BUILD_DIR/packages/.llvm-tools.lock"
flock --exclusive "$lock"
source_dir="$WORK_DIR/sources/llvm"
# shellcheck disable=SC2154 # paths.sh initializes project_root.
revision=$(awk -F '\t' '$1 == "llvm" { print $7 }' "$project_root/recipes/host-llvm/sources.tsv")
if [[ ! $revision =~ ^[0-9a-f]{40}$ || $(git -C "$source_dir" rev-parse HEAD) != "$revision" ||
      -n $(git -C "$source_dir" status --porcelain --untracked-files=no) ]]; then
    echo 'LLVM checkout must match the clean pinned revision; run make fetch.' >&2
    exit 1
fi

package_dir="$BUILD_DIR/packages/llvm-tools"
# Old publication symlinks must not redirect persistent incremental state.
if [[ -L $package_dir ]]; then
    echo 'Legacy llvm-tools publication: preserve it separately before rebuilding.' >&2
    exit 1
fi
mkdir -p "$package_dir"
if [[ -e $package_dir/stage && ! -L $package_dir/stage ]]; then
    echo 'Legacy llvm-tools stage: preserve it separately before rebuilding.' >&2
    exit 1
fi
native_work="$package_dir/build"
provider="$package_dir/provider"
mode=full
if [[ -f $native_work/state/build.json ]]; then
    mode=incremental
fi
jobs=${JOBS:-4}
[[ $jobs =~ ^[1-9][0-9]*$ ]] || { echo 'JOBS must be a positive integer' >&2; exit 1; }
if (( jobs > 4 )); then
    jobs=4
fi
sdk=$(native_sdk "$package_dir")
args=(--sdk "$sdk" --build-dir "$native_work"
    --prefix "$provider" --mode "$mode" --jobs "$jobs")
if [[ -e $provider ]]; then
    args+=(--replace-managed --discard-previous)
fi
# LLVM uses its upstream build policy independently of target package flags.
python3 "$source_dir/llvm/utils/mmix/build-linux-native-tools.py" "${args[@]}"

work=$(mktemp -d "$package_dir/generation.XXXXXX")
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
mkdir -p "$work/clang-input/etc/clang"
cp -a "$provider/etc/clang/." "$work/clang-input/etc/clang/"
for resource in "$provider/usr/lib/clang/"*; do
    mkdir "$work/clang-input/usr/lib/clang/${resource##*/}"
    cp -a "$resource/include" "$work/clang-input/usr/lib/clang/${resource##*/}/"
done
install -Dm0644 "$source_dir/clang/LICENSE.TXT" "$work/clang-input/usr/share/doc/clang/LICENSE.TXT"
cp "$provider/usr/share/mmix/linux-native-tools.json" "$work/native-tools.json"
printf '%s\n' "$revision" > "$work/source-revision"

package=llvm-tools
# Keep incremental state stable while publishing the complete selected stage.
for program in ld.lld llvm-ar llvm-mc; do
    test -x "$work/stage/usr/bin/$program"
done
(cd "$work/stage" && find . -mindepth 1 -printf '%P\n' | LC_ALL=C sort) > "$work/inventory.txt"
python3 "$project_root/scripts/lfs/rootfs-content.py" prepare \
    --package "$package" --rules "$project_root/recipes/$package/rootfs.list" --work "$work"
previous=
if [[ -L $package_dir/stage ]]; then
    previous=$(dirname "$(realpath -e "$package_dir/stage")")
fi
for content in rootfs rootfs-manifest.tsv rootfs-selection.json inventory.txt \
    clang-input native-tools.json source-revision; do
    if [[ ! -L $package_dir/$content ]]; then
        ln -s "stage/../$content" "$package_dir/$content"
    fi
done
ln -s "${work##*/}/stage" "$work/publication"
mv -Tf "$work/publication" "$package_dir/stage"
retire_package_build "$previous"
