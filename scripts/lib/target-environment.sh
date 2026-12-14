# shellcheck shell=bash
# shellcheck disable=SC2154 # The initialized package context supplies inputs.
# Requires package_begin and a prepared work directory. Sets compiler variables,
# private sysroot paths and build flags, then changes to work/obj.
source "$(dirname "${BASH_SOURCE[0]}")/target-build.sh"

target_environment() {
    target_build_options || return
    unset CPATH C_INCLUDE_PATH CPLUS_INCLUDE_PATH LIBRARY_PATH COMPILER_PATH
    unset CPPFLAGS CXXFLAGS PKG_CONFIG_PATH PKG_CONFIG_SYSROOT_DIR
    export CONFIG_SITE=/dev/null CC_FOR_BUILD=cc
    export CC="$LLVM_PREFIX/bin/clang" CXX="$LLVM_PREFIX/bin/clang++"
    export NM="$LLVM_PREFIX/bin/llvm-nm" AR="$LLVM_PREFIX/bin/llvm-ar"
    export RANLIB="$LLVM_PREFIX/bin/llvm-ranlib" STRIP="$LLVM_PREFIX/bin/llvm-strip"
    export LDFLAGS='' PKG_CONFIG_LIBDIR="$LLVM_PREFIX/sysroots/mmix-unknown-linux/usr/lib/pkgconfig"
    case "${1:-autoconf}" in
        autoconf) export CFLAGS="$target_cflags" CXXFLAGS="$target_cflags" ;;
        meson|cmake) unset CFLAGS CXXFLAGS ;;
        *) echo 'Unknown target build system' >&2; return 1 ;;
    esac
    python3 "$project_root/scripts/tools/package-sysroot.py" \
        --project "$project_root" --build "$BUILD_DIR" --work "$work" \
        --sdk "$LLVM_PREFIX" --package "$package_build_name" || return
    if [[ -d "$work/sysroot" ]]; then
        export CC="$work/native/bin/clang" CXX="$work/native/bin/clang++"
        export PATH="$work/native/bin:$work/native/usr/bin:$PATH"
        export PKG_CONFIG_SYSROOT_DIR="$work/sysroot"
        export PKG_CONFIG_LIBDIR="$work/sysroot/usr/lib/pkgconfig:$work/sysroot/usr/share/pkgconfig"
        export LDFLAGS="-Wl,-rpath-link,$work/sysroot/usr/lib -Wl,-rpath-link,$work/sysroot/lib"
    fi
    cd "$work/obj" || return 1
}
