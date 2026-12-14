# shellcheck shell=bash
# shellcheck disable=SC2154 # The initialized package context supplies inputs.
# Requires target_environment, work/src and the current directory work/obj.
# Configure the existing shared-library profile without changing its options.

configure_autotools() {
    local guess
    guess=$(find "$work/src" -name config.guess -print -quit)
    "$work/src/configure" --build="$(sh "$guess")" --host=mmix-unknown-linux \
        --prefix=/usr --disable-static "$@"
}
