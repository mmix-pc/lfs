# shellcheck shell=bash

# The upstream driver locks beside its SDK. Mirror external read-only inputs.
native_sdk() {
    local selected snapshot candidate
    selected=$(realpath -e "$LLVM_PREFIX") || return
    if [[ $selected == "$WORK_DIR/install/"* ]]; then
        printf '%s\n' "$selected"
        return
    fi

    snapshot="$WORK_DIR/install/llvm-native-sdk"
    candidate=$(mktemp -d "$WORK_DIR/install/.llvm-native-sdk.XXXXXX") || return
    if ! cp -a --reflink=auto "$selected/." "$candidate/"; then
        find "$candidate" -type d -exec chmod u+w {} +
        rm -rf -- "$candidate"
        return 1
    fi
    find "$candidate" -type d -exec chmod u+w {} + || return
    if [[ -e $snapshot ]]; then
        if ! mv -T --exchange "$candidate" "$snapshot"; then
            rm -rf -- "$candidate"
            return 1
        fi
        rm -rf -- "$candidate"
    else
        mv -T "$candidate" "$snapshot" || return
    fi
    printf '%s\n' "$snapshot"
}
