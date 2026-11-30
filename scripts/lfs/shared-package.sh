# shellcheck shell=bash
source "$(dirname "${BASH_SOURCE[0]}")/gnu-package.sh"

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
    cd "$work/obj" || return 1
}

configure_shared() {
    local guess
    guess=$(find "$work/src" -name config.guess -print -quit)
    "$work/src/configure" --build="$(sh "$guess")" --host=mmix-unknown-linux \
        --prefix=/usr --disable-static "$@"
}
