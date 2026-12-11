"""Prepare private, image-owned GRUB boot content for rootfs assembly."""

import hashlib
from pathlib import Path
import shutil
import sys

kernel, template, output = map(Path, sys.argv[1:])
config = template.read_text()
if '@KERNEL@' not in config:
    raise SystemExit('GRUB image template must contain @KERNEL@')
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
(boot / 'grub/mmix-qemu_virt').symlink_to('../../usr/lib/grub/mmix-qemu_virt')
(boot / 'grub/grub.cfg').write_text(config.replace('@KERNEL@', '/boot/' + name))
(boot / 'grub/grub.cfg').chmod(0o644)
(output / 'rootfs.list').write_text('tree boot\n')
