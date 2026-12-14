# shellcheck shell=bash
# shellcheck disable=SC2034 # Callers consume the resolved paths.

# Relative overrides retain their project-relative interpretation.
_workspace_path() {
    case "$1" in
        /*) realpath -ms -- "$1" ;;
        *) realpath -ms -- "$project_root/$1" ;;
    esac
}

# Resolve configuration before changing directory. Call initialization immediately
# after sourcing the library, while relative BASH_SOURCE paths remain valid.
resolve_paths() {
    project_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd) || return

    WORK_DIR=$(_workspace_path "${WORK_DIR:-$project_root/work}") || return
    BUILD_DIR=$(_workspace_path "${BUILD_DIR:-$WORK_DIR/build}") || return
    OUT_DIR=$(_workspace_path "${OUT_DIR:-$WORK_DIR/out}") || return
    TMP_DIR=$(_workspace_path "${TMP_DIR:-$WORK_DIR/tmp}") || return
    DOWNLOADS_DIR=$(_workspace_path "${DOWNLOADS_DIR:-$WORK_DIR/downloads}") || return
    LLVM_PREFIX=$(_workspace_path "${LLVM_PREFIX:-$WORK_DIR/host/llvm}") || return
    QEMU_PREFIX=$(_workspace_path "${QEMU_PREFIX:-$WORK_DIR/host/qemu}") || return
    LINUX_SOURCE=$(_workspace_path "${LINUX_SOURCE:-$WORK_DIR/sources/linux}") || return

    INSTANCE_DIR=$(_workspace_path "${INSTANCE_DIR:-$WORK_DIR/instances}") || return
}

# Initialize host workspace state; no image settings are required for package work.
workspace_begin() {
    resolve_paths || return
    cd "$project_root" || return
    mkdir -p "$TMP_DIR" || return
    export TMPDIR="$TMP_DIR"
}

# Image and instance workflows additionally validate their image/boot selection.
image_begin() {
    workspace_begin || return
    # Keep each image's generations and archives separate from shared package builds.
    IMAGE=${IMAGE:-standard}
    if [[ ! "$IMAGE" =~ ^[a-zA-Z0-9][a-zA-Z0-9_-]*$ ]]; then
        echo "Invalid image name: $IMAGE" >&2
        return 1
    fi
    IMAGE_BUILD_DIR="$BUILD_DIR/images/$IMAGE"
    IMAGE_OUT_DIR="$OUT_DIR/$IMAGE"

    BOOT_MODE=${BOOT_MODE:-grub}
    case "$BOOT_MODE" in
        grub|direct) ;;
        *) echo "Invalid BOOT_MODE: $BOOT_MODE (expected grub or direct)" >&2; return 1 ;;
    esac
}
