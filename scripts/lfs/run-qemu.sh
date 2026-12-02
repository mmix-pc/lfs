#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../paths.sh"

exec "$QEMU_PREFIX/bin/qemu-system-mmix" \
    -machine virt,elf-startup=platform,graphics=off -bios none -m "${QEMU_MEMORY:-1G}" \
    -display none -chardev stdio,id=console,signal=off -serial chardev:console \
    -monitor none -kernel "$OUT_DIR/vmlinux" \
    -initrd "$IMAGE_OUT_DIR/rootfs.cpio.gz" -append 'console=ttyS0,115200 rdinit=/init'
