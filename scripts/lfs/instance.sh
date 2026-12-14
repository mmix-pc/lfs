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
        boot_metadata=$(python3 "$project_root/scripts/lfs/disk_layout.py" image "$IMAGE_OUT_DIR/boot.json")
        IFS=$'	' read -r mode disk_file root_device boot_method <<< "$boot_metadata"
        artifacts=(vmlinux "$disk_file")
        [[ $mode != grub ]] || artifacts+=(firmware.bin)
        [[ $boot_method != fw-cfg ]] || artifacts+=(grub.elf)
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
        if [[ $boot_method == fw-cfg ]]; then
            cp --reflink=auto -- "$IMAGE_OUT_DIR/grub.elf" "$candidate/grub.elf"
            chmod 0444 "$candidate/grub.elf"
        fi
        chmod 0444 "$candidate/vmlinux" "$candidate/base.raw"
        exec {image_lock}>&-
        (
            cd "$candidate"
            "$qemu_img" create -f qcow2 -F raw -b base.raw rootfs.qcow2
            "$qemu_img" check -f qcow2 rootfs.qcow2
        )
        python3 - "$candidate" "$IMAGE" "$mode" "$root_device" "$boot_method" <<'PY'
import hashlib
import json
import sys
from pathlib import Path
p = Path(sys.argv[1])

def digest(name):
    result = hashlib.sha256()
    with (p / name).open('rb') as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b''):
            result.update(chunk)
    return result.hexdigest()

metadata = {
    'version': 2, 'boot_mode': sys.argv[3] + '-ext4', 'image': sys.argv[2],
    'kernel_sha256': digest('vmlinux'), 'base_sha256': digest('base.raw')
}
if sys.argv[4].startswith('PARTUUID='):
    metadata.update(version=3, disk_layout='gpt-ext4', root_partuuid=sys.argv[4].removeprefix('PARTUUID='))
if sys.argv[5] == 'firmware-disk':
    metadata.update(version=4, boot_method='firmware-disk')
if sys.argv[3] == 'grub':
    metadata['firmware_sha256'] = digest('firmware.bin')
if sys.argv[5] == 'fw-cfg':
    metadata['grub_sha256'] = digest('grub.elf')
(p / 'instance.json').write_text(json.dumps(metadata, indent=2) + '\n')
PY
        mv -T --no-copy -- "$candidate" "$instance"
        ;;
    run|remove)
        [[ -d "$instance" && -f "$instance/instance.json" && ! -L "$instance/instance.json" ]] || \
            fail 'missing managed instance'
        boot_metadata=$(python3 "$project_root/scripts/lfs/disk_layout.py" instance "$instance/instance.json")
        IFS=$'	' read -r mode root_device boot_method <<< "$boot_metadata"
        if [[ $1 == remove ]]; then
            rm -rf -- "$instance"
            exit
        fi
        artifacts=(vmlinux base.raw rootfs.qcow2)
        if [[ $mode == grub-ext4 && $BOOT_MODE == grub ]]; then
            artifacts+=(firmware.bin)
            [[ $boot_method != fw-cfg ]] || artifacts+=(grub.elf)
        fi
        for artifact in "${artifacts[@]}"; do
            [[ -f "$instance/$artifact" && ! -L "$instance/$artifact" ]] || fail "invalid instance artifact: $artifact"
        done
        python3 - "$instance" "$BOOT_MODE" <<'PYVERIFY'
import hashlib
import json
import sys
from pathlib import Path
p = Path(sys.argv[1])
m = json.loads((p / 'instance.json').read_text())
artifacts = [('vmlinux', 'kernel_sha256'), ('base.raw', 'base_sha256')]
if m['boot_mode'] == 'grub-ext4' and sys.argv[2] == 'grub':
    artifacts.append(('firmware.bin', 'firmware_sha256'))
    if m.get('version') in (2, 3):
        artifacts.append(('grub.elf', 'grub_sha256'))
for name, key in artifacts:
    actual = hashlib.sha256()
    with (p / name).open('rb') as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b''):
            actual.update(chunk)
    if actual.hexdigest() != m.get(key):
        raise SystemExit(f'Instance snapshot changed: {name}')
PYVERIFY
        cd "$instance"
        "$qemu_img" info --output=json -f qcow2 rootfs.qcow2 | python3 -c '
import json
import sys
m = json.load(sys.stdin)
if m.get("backing-filename") != "base.raw" or m.get("backing-filename-format") != "raw":
    raise SystemExit("Unexpected instance backing file")
'
        # Direct boot remains an explicit recovery path using the pinned kernel.
        common=(-m "${QEMU_MEMORY:-4G}" -display none
            -chardev "stdio,id=console,signal=off" -serial chardev:console -monitor none
            -drive "if=none,id=root,file=rootfs.qcow2,format=qcow2"
            -device "virtio-blk-device,drive=root,bootindex=0")
        if [[ $mode == grub-ext4 && $BOOT_MODE == grub ]]; then
            boot_args=()
            [[ $boot_method != fw-cfg ]] || boot_args=(-fw_cfg "name=opt/mmix/kernel,file=grub.elf")
            exec "$QEMU_PREFIX/bin/qemu-system-mmix" "${common[@]}" \
                -machine virt,graphics=off -smp 1 -bios firmware.bin \
                "${boot_args[@]}"
        else
            exec "$QEMU_PREFIX/bin/qemu-system-mmix" "${common[@]}" \
                -machine virt,elf-startup=platform,graphics=off -bios none \
                -kernel vmlinux -append "console=ttyS0,115200 root=$root_device rw rootwait gpt"
        fi
        ;;
    *) fail 'expected create, run or remove' ;;
esac
