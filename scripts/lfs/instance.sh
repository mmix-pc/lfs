#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../paths.sh"

fail() {
    echo "instance: $*" >&2
    exit 1
}

[[ $# == 1 ]] || fail 'expected create, run or remove'
[[ ${INSTANCE:-} =~ ^[a-zA-Z0-9][a-zA-Z0-9_-]*$ ]] || fail 'set an explicit valid INSTANCE name'
mkdir -p "$INSTANCE_DIR/.locks"
exec {instance_lock}>"$INSTANCE_DIR/.locks/$INSTANCE"
flock --exclusive --nonblock "$instance_lock" || fail "instance is busy: $INSTANCE"
instance="$INSTANCE_DIR/$INSTANCE"
[[ ! -L "$instance" ]] || fail 'instance directory must not be a symlink'
qemu_img="$QEMU_PREFIX/bin/qemu-img"

case "$1" in
    create)
        [[ ! -e "$instance" ]] || fail "instance already exists: $INSTANCE"
        mkdir -p "$OUT_DIR/.image-locks"
        exec {image_lock}>"$OUT_DIR/.image-locks/$IMAGE"
        flock --shared "$image_lock"
        boot_metadata=$(python3 "$project_root/scripts/lfs/boot_metadata.py" image "$IMAGE_OUT_DIR/boot.json")
        IFS=$'	' read -r mode disk_file root_device boot_method <<< "$boot_metadata"
        artifacts=(vmlinux "$disk_file")
        [[ $mode != grub ]] || artifacts+=(firmware.bin)
        for artifact in "${artifacts[@]}"; do
            [[ -f "$IMAGE_OUT_DIR/$artifact" && ! -L "$IMAGE_OUT_DIR/$artifact" ]] || \
                fail "missing disk image artifact: $artifact; build with IMAGE_FORMATS=ext4"
        done
        candidate=$(mktemp -d "$INSTANCE_DIR/.$INSTANCE-create.XXXXXX")
        trap 'rm -rf -- "$candidate"' EXIT
        cp --reflink=auto --sparse=always -- "$IMAGE_OUT_DIR/vmlinux" "$candidate/vmlinux"
        cp --reflink=auto --sparse=always -- "$IMAGE_OUT_DIR/$disk_file" "$candidate/base.raw"
        if [[ $mode == grub ]]; then
            cp --reflink=auto -- "$IMAGE_OUT_DIR/firmware.bin" "$candidate/firmware.bin"
            chmod 0444 "$candidate/firmware.bin"
        fi
        chmod 0444 "$candidate/vmlinux" "$candidate/base.raw"
        exec {image_lock}>&-
        (
            cd "$candidate"
            "$qemu_img" create -f qcow2 -F raw -b base.raw rootfs.qcow2
            "$qemu_img" check -f qcow2 rootfs.qcow2
        )
        python3 "$project_root/scripts/lfs/boot_metadata.py" create-instance \
            "$candidate" "$IMAGE" "$mode" "$root_device" "$boot_method"
        mv -T --no-copy -- "$candidate" "$instance"
        ;;
    run|remove)
        [[ -d "$instance" && -f "$instance/instance.json" && ! -L "$instance/instance.json" ]] || \
            fail 'missing managed instance'
        boot_metadata=$(python3 "$project_root/scripts/lfs/boot_metadata.py" instance "$instance/instance.json")
        IFS=$'	' read -r mode root_device _boot_method <<< "$boot_metadata"
        if [[ $1 == remove ]]; then
            rm -rf -- "$instance"
            exit
        fi
        artifacts=(vmlinux base.raw rootfs.qcow2)
        if [[ $mode == grub-ext4 && $BOOT_MODE == grub ]]; then
            artifacts+=(firmware.bin)
        fi
        for artifact in "${artifacts[@]}"; do
            [[ -f "$instance/$artifact" && ! -L "$instance/$artifact" ]] || fail "invalid instance artifact: $artifact"
        done
        python3 "$project_root/scripts/lfs/boot_metadata.py" verify-instance "$instance" "$BOOT_MODE"
        cd "$instance"
        "$qemu_img" info --output=json -f qcow2 rootfs.qcow2 | \
            python3 "$project_root/scripts/lfs/boot_metadata.py" verify-backing
        # Direct boot remains an explicit recovery path using the pinned kernel.
        common=(-m "${QEMU_MEMORY:-4G}" -smp "${QEMU_CPUS:-4}" -display none
            -chardev "stdio,id=console,signal=off" -serial chardev:console -monitor none
            -drive "if=none,id=root,file=rootfs.qcow2,format=qcow2"
            -device "virtio-blk-device,drive=root,bootindex=0")
        if [[ $mode == grub-ext4 && $BOOT_MODE == grub ]]; then
            exec "$QEMU_PREFIX/bin/qemu-system-mmix" "${common[@]}" \
                -machine virt,graphics=off -bios firmware.bin
        else
            exec "$QEMU_PREFIX/bin/qemu-system-mmix" "${common[@]}" \
                -machine virt,elf-startup=platform,graphics=off -bios none \
                -kernel vmlinux -append "console=ttyS0,115200 root=$root_device rw rootwait gpt"
        fi
        ;;
    *) fail 'expected create, run or remove' ;;
esac
