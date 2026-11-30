# shellcheck shell=bash

# Translate the target package policy into each upstream build system's options.
target_build_options() {
    local optimization=${TARGET_OPTIMIZATION-2} debug=${TARGET_DEBUG-no} meson_debug

    case "$optimization" in
        0|1|2|3|s) ;;
        *) echo 'TARGET_OPTIMIZATION must be 0, 1, 2, 3 or s' >&2; return 1 ;;
    esac
    case "$debug" in
        yes) target_cflags="-O$optimization -g"; meson_debug=true ;;
        no) target_cflags="-O$optimization -g0"; meson_debug=false ;;
        *) echo 'TARGET_DEBUG must be yes or no' >&2; return 1 ;;
    esac

    # shellcheck disable=SC2034 # Consumed by Meson package recipes.
    TARGET_MESON_OPTIONS=(-Dbuildtype=custom "-Doptimization=$optimization" "-Ddebug=$meson_debug")
    # Ninja is single-config; an empty build type avoids implicit Release flags.
    # shellcheck disable=SC2034 # Consumed by CMake package recipes.
    TARGET_CMAKE_OPTIONS=(-DCMAKE_BUILD_TYPE= "-DCMAKE_C_FLAGS=$target_cflags"
        "-DCMAKE_CXX_FLAGS=$target_cflags")
}
