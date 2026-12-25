#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/paths.sh"
source "$(dirname "$0")/../../scripts/lib/locks.sh"
source "$(dirname "$0")/../../scripts/lib/package-storage.sh"

workspace_begin
mkdir -p "$BUILD_DIR/packages/host-qemu"
package_lock lock host-qemu
package_build_begin host-qemu "$BUILD_DIR/packages/host-qemu/.built" "$WORK_DIR/host/qemu" \
    "$WORK_DIR/host/qemu/bin/qemu-system-mmix" "$WORK_DIR/host/qemu/bin/qemu-img" \
    "$WORK_DIR/host/qemu/share/qemu/mmix-virt.bin"

# Pin the retained helper generation, preserving the venv interpreter path.
python_prefix=$(realpath -e "$BUILD_DIR/packages/host-python-build-tools/stage/usr")
python="$python_prefix/bin/python3"
[[ -x $python ]] || {
    echo 'Missing native Python build tools; run make host-python-build-tools.' >&2
    exit 1
}
unset PYTHONPATH PYTHONHOME _PYTHON_SYSCONFIGDATA_NAME _PYTHON_HOST_PLATFORM
export PYTHONNOUSERSITE=1 PIP_NO_INDEX=1 PIP_DISABLE_PIP_VERSION_CHECK=1
export PIP_CACHE_DIR="$TMP_DIR/pip-cache"
cd "$BUILD_DIR/packages/host-qemu"

"$WORK_DIR/sources/qemu/configure" --target-list=mmix-softmmu \
    --prefix="$WORK_DIR/host/qemu" --python="$python" --disable-download \
    --enable-gtk --enable-vte -Dfdt=internal

ninja -j "${JOBS:-4}"
ninja install
package_build_complete
