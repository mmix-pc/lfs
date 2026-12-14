#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../paths.sh"

if [[ -n ${INSTANCE:-} ]]; then
    exec bash "$project_root/scripts/lfs/instance.sh" run
fi

# Hold the complete published boot artifact set until QEMU exits.
mkdir -p "$OUT_DIR/.image-locks"
exec {publication_lock}>"$OUT_DIR/.image-locks/$IMAGE"
flock --shared "$publication_lock"
if [[ $BOOT_MODE == grub ]]; then
    metadata=$(python3 "$project_root/scripts/lfs/disk_layout.py" image "$IMAGE_OUT_DIR/boot.json")
    IFS=$'\t' read -r image_mode disk_file _root_device boot_method <<< "$metadata"
    [[ $image_mode == grub ]] || { echo 'Image was not built for GRUB' >&2; exit 1; }
    artifacts=(firmware.bin "$disk_file")
    boot_args=()
    if [[ $boot_method == fw-cfg ]]; then
        artifacts+=(grub.elf)
        boot_args=(-fw_cfg "name=opt/mmix/kernel,file=grub.elf")
    fi
else
    artifacts=(vmlinux rootfs.cpio.gz)
fi
for artifact in "${artifacts[@]}"; do
    [[ -s "$IMAGE_OUT_DIR/$artifact" ]] || {
        echo "Missing image artifact: $IMAGE_OUT_DIR/$artifact; run make image" >&2
        exit 1
    }
done

# Relative filenames also support configured paths containing QEMU delimiters.
cd "$IMAGE_OUT_DIR"
common=(-m "${QEMU_MEMORY:-4G}" -display none
    -chardev "stdio,id=console,signal=off" -serial chardev:console -monitor none)
if [[ $BOOT_MODE == grub ]]; then
    exec "$QEMU_PREFIX/bin/qemu-system-mmix" "${common[@]}" \
        -machine virt,graphics=off -smp 1 -bios firmware.bin \
        "${boot_args[@]}" \
        -drive "if=none,id=root,file=$disk_file,format=raw,snapshot=on" \
        -device virtio-blk-device,drive=root,bootindex=0
else
    exec "$QEMU_PREFIX/bin/qemu-system-mmix" "${common[@]}" \
        -machine virt,elf-startup=platform,graphics=off -bios none \
        -kernel vmlinux -initrd rootfs.cpio.gz -append 'console=ttyS0,115200 rdinit=/init'
fi
