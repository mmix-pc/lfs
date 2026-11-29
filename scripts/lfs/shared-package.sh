# shellcheck shell=bash
source "$(dirname "${BASH_SOURCE[0]}")/gnu-package.sh"

target_environment() {
    unset CPATH C_INCLUDE_PATH CPLUS_INCLUDE_PATH LIBRARY_PATH COMPILER_PATH
    unset CPPFLAGS CXXFLAGS PKG_CONFIG_PATH PKG_CONFIG_SYSROOT_DIR
    export CONFIG_SITE=/dev/null CC_FOR_BUILD=cc
    export CC="$LLVM_PREFIX/bin/clang" CXX="$LLVM_PREFIX/bin/clang++"
    export NM="$LLVM_PREFIX/bin/llvm-nm" AR="$LLVM_PREFIX/bin/llvm-ar"
    export RANLIB="$LLVM_PREFIX/bin/llvm-ranlib" STRIP="$LLVM_PREFIX/bin/llvm-strip"
    export CFLAGS=-O2 LDFLAGS='' PKG_CONFIG_LIBDIR="$LLVM_PREFIX/sysroots/mmix-unknown-linux/usr/lib/pkgconfig"
    cd "$work/obj" || return 1
}

configure_shared() {
    local guess
    guess=$(find "$work/src" -name config.guess -print -quit)
    "$work/src/configure" --build="$(sh "$guess")" --host=mmix-unknown-linux \
        --prefix=/usr --disable-static "$@"
}
