#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../paths.sh"

if [[ -n ${INSTANCE:-} ]]; then
    exec bash "$project_root/scripts/lfs/instance.sh" run
fi

# Keep the published kernel and archive together until QEMU exits.
mkdir -p "$OUT_DIR/.image-locks"
exec {publication_lock}>"$OUT_DIR/.image-locks/$IMAGE"
flock --shared "$publication_lock"
for artifact in vmlinux rootfs.cpio.gz; do
    [[ -s "$IMAGE_OUT_DIR/$artifact" ]] || {
        echo "Missing image artifact: $IMAGE_OUT_DIR/$artifact; run make image" >&2
        exit 1
    }
done

exec "$QEMU_PREFIX/bin/qemu-system-mmix" \
    -machine virt,elf-startup=platform,graphics=off -bios none -m "${QEMU_MEMORY:-4G}" \
    -display none -chardev stdio,id=console,signal=off -serial chardev:console \
    -monitor none -kernel "$IMAGE_OUT_DIR/vmlinux" \
    -initrd "$IMAGE_OUT_DIR/rootfs.cpio.gz" -append 'console=ttyS0,115200 rdinit=/init'
