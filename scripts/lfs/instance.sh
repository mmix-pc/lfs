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
        for artifact in vmlinux rootfs.ext4; do
            [[ -f "$IMAGE_OUT_DIR/$artifact" && ! -L "$IMAGE_OUT_DIR/$artifact" ]] || \
                fail "missing disk image artifact: $artifact; build with IMAGE_FORMATS=disk"
        done
        candidate=$(mktemp -d "$INSTANCE_DIR/.$INSTANCE-create.XXXXXX")
        trap 'rm -rf -- "$candidate"' EXIT
        cp --reflink=auto --sparse=always -- "$IMAGE_OUT_DIR/vmlinux" "$candidate/vmlinux"
        cp --reflink=auto --sparse=always -- "$IMAGE_OUT_DIR/rootfs.ext4" "$candidate/base.raw"
        chmod 0444 "$candidate/vmlinux" "$candidate/base.raw"
        exec {image_lock}>&-
        (
            cd "$candidate"
            "$qemu_img" create -f qcow2 -F raw -b base.raw rootfs.qcow2
            "$qemu_img" check -f qcow2 rootfs.qcow2
        )
        python3 - "$candidate" "$IMAGE" <<'PY'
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

(p / 'instance.json').write_text(json.dumps({
    'version': 1, 'boot_mode': 'direct-ext4', 'image': sys.argv[2],
    'kernel_sha256': digest('vmlinux'), 'base_sha256': digest('base.raw')
}, indent=2) + '\n')
PY
        mv -T --no-copy -- "$candidate" "$instance"
        ;;
    run|remove)
        [[ -d "$instance" && -f "$instance/instance.json" && ! -L "$instance/instance.json" ]] || \
            fail 'missing managed instance'
        python3 - "$instance/instance.json" <<'PY'
import json
import sys
with open(sys.argv[1]) as stream:
    m = json.load(stream)
if m.get('version') != 1 or m.get('boot_mode') != 'direct-ext4':
    raise SystemExit('Unsupported instance metadata')
PY
        if [[ $1 == remove ]]; then
            rm -rf -- "$instance"
            exit
        fi
        for artifact in vmlinux base.raw rootfs.qcow2; do
            [[ -f "$instance/$artifact" && ! -L "$instance/$artifact" ]] || fail "invalid instance artifact: $artifact"
        done
        python3 - "$instance" <<'PYVERIFY'
import hashlib
import json
import sys
from pathlib import Path
p = Path(sys.argv[1])
m = json.loads((p / 'instance.json').read_text())
for name, key in [('vmlinux', 'kernel_sha256'), ('base.raw', 'base_sha256')]:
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
        # Relative filenames avoid QEMU option delimiters in configured directory paths.
        exec "$QEMU_PREFIX/bin/qemu-system-mmix" \
            -machine virt,elf-startup=platform,graphics=off -bios none -m "${QEMU_MEMORY:-4G}" \
            -display none -chardev stdio,id=console,signal=off -serial chardev:console \
            -monitor none -kernel vmlinux \
            -drive if=none,id=root,file=rootfs.qcow2,format=qcow2 \
            -device virtio-blk-device,drive=root \
            -append 'console=ttyS0,115200 root=/dev/vda rw rootwait'
        ;;
    *) fail 'expected create, run or remove' ;;
esac
