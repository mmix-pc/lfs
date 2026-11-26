rootfs: bash

rootfs: manifests/rootfs-layout scripts/lfs/assemble-rootfs.sh
	bash scripts/lfs/assemble-rootfs.sh
