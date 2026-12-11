# shellcheck shell=bash
# shellcheck disable=SC2034 # Callers consume the resolved paths.
# Shared by the executable build scripts. Resolve paths before any tool changes directory.
project_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$project_root" || return 1

WORK_DIR=$(realpath -ms -- "${WORK_DIR:-$project_root/work}")
BUILD_DIR=$(realpath -ms -- "${BUILD_DIR:-$WORK_DIR/build}")
OUT_DIR=$(realpath -ms -- "${OUT_DIR:-$WORK_DIR/out}")
TMP_DIR=$(realpath -ms -- "${TMP_DIR:-$WORK_DIR/tmp}")
DOWNLOADS_DIR=$(realpath -ms -- "${DOWNLOADS_DIR:-$WORK_DIR/downloads}")
LLVM_PREFIX=$(realpath -ms -- "${LLVM_PREFIX:-$WORK_DIR/install/llvm}")
QEMU_PREFIX=$(realpath -ms -- "${QEMU_PREFIX:-$WORK_DIR/install/qemu}")
LINUX_SOURCE=$(realpath -ms -- "${LINUX_SOURCE:-$WORK_DIR/sources/linux}")

mkdir -p "$TMP_DIR"
export TMPDIR="$TMP_DIR"

# Keep each image's generations and archives separate from shared package builds.
IMAGE=${IMAGE:-standard}
if [[ ! "$IMAGE" =~ ^[a-zA-Z0-9][a-zA-Z0-9_-]*$ ]]; then
    echo "Invalid image name: $IMAGE" >&2
    return 1
fi
IMAGE_BUILD_DIR="$BUILD_DIR/images/$IMAGE"
IMAGE_OUT_DIR="$OUT_DIR/$IMAGE"

INSTANCE_DIR=$(realpath -ms -- "${INSTANCE_DIR:-$WORK_DIR/instances}")

BOOT_MODE=${BOOT_MODE:-grub}
case "$BOOT_MODE" in
    grub|direct) ;;
    *) echo "Invalid BOOT_MODE: $BOOT_MODE (expected grub or direct)" >&2; return 1 ;;
esac
