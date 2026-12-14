"""Prepare private, image-owned GRUB boot content for rootfs assembly."""

import hashlib
from pathlib import Path
import shutil
import sys

import _bootstrap
from mmix_lfs.disk_layout import image_uuid

kernel, template, output = map(Path, sys.argv[1:4])
image = sys.argv[4]
core = Path(sys.argv[5])
config = template.read_text()
if '@KERNEL@' not in config or '@ROOT@' not in config:
    raise SystemExit('GRUB image template must contain @KERNEL@ and @ROOT@')
if not kernel.is_file() or not kernel.stat().st_size:
    raise SystemExit(f'Missing published image kernel: {kernel}')

boot = output / 'stage/boot'
(boot / 'grub').mkdir(parents=True)
# The caller holds the kernel publication lock until this snapshot is complete.
snapshot = boot / 'vmlinux'
shutil.copyfile(kernel, snapshot)
snapshot.chmod(0o644)
name = 'vmlinux-' + hashlib.sha256(snapshot.read_bytes()).hexdigest()
snapshot.rename(boot / name)
snapshot.symlink_to(name)
shutil.copyfile(core, boot / 'grub/core.elf')
(boot / 'grub/core.elf').chmod(0o644)
(boot / 'grub/mmix-qemu_virt').symlink_to('../../usr/lib/grub/mmix-qemu_virt')
config = config.replace('@KERNEL@', '/boot/' + name)
config = config.replace('@ROOT@', 'PARTUUID=' + image_uuid(image, 'root'))
(boot / 'grub/grub.cfg').write_text(config)
(boot / 'grub/grub.cfg').chmod(0o644)
(output / 'rootfs.list').write_text('tree boot\n')
