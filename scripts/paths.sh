# Shared by the executable build scripts. Resolve paths before any tool changes directory.
project_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$project_root" || return 1

BUILD_DIR=$(realpath -ms -- "${BUILD_DIR:-build}")
OUT_DIR=$(realpath -ms -- "${OUT_DIR:-out}")
TMP_DIR=$(realpath -ms -- "${TMP_DIR:-tmp}")
DOWNLOADS_DIR=$(realpath -ms -- "${DOWNLOADS_DIR:-downloads}")
LLVM_PREFIX=$(realpath -ms -- "${LLVM_PREFIX:-$BUILD_DIR/install/llvm}")
QEMU_PREFIX=$(realpath -ms -- "${QEMU_PREFIX:-$BUILD_DIR/install/qemu}")
LINUX_SOURCE=$(realpath -ms -- "${LINUX_SOURCE:-$BUILD_DIR/sources/linux}")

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

INSTANCE_DIR=$(realpath -ms -- "${INSTANCE_DIR:-$BUILD_DIR/instances}")
