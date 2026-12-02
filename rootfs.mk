rootfs: bash boot-files coreutils dbus diffutils expat findutils grep m4 pcre2 perl sed shadow systemd util-linux

rootfs: manifests/rootfs-layout scripts/lfs/assemble-rootfs.sh scripts/lfs/check-rootfs-elf.py
	bash scripts/lfs/assemble-rootfs.sh
