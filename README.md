# MMIX Linux From Scratch

This project provides recipes for building a Linux From Scratch (LFS) root filesystem for MMIX. It uses Clang and LLVM libc to build the target userspace and runs the MMIX Linux kernel under QEMU. Package [recipes](recipes/) pin their sources; [manifests](manifests/) retain the LFS baseline and replacement/exclusion records. The [porting notes](docs/porting.md) record the LFS baseline, MMIX adaptations and build status.

## Configuration

Run GNU Make from the project root on a Linux host with a native C/C++ build environment. The default workspace is `work/`. It contains `build/` for intermediate files, `sources/` for private Git checkouts, `host/` for host tools and cross SDKs, `out/` for published images, `downloads/` for cached inputs, `tmp/` for temporary files and `instances/` for writable guests.

To change paths or use existing tools, copy the [configuration example](config/local.mk.example) to `config/local.mk`. For a read-only checkout, keep the configuration outside the repository, set `WORK_DIR` to a writable directory and pass `LOCAL_CONFIG=/path/to/local.mk` to Make. Set `WORK_DIR` through Make or the local configuration to relocate the workspace. `BUILD_DIR`, `OUT_DIR`, `TMP_DIR`, `DOWNLOADS_DIR` and `INSTANCE_DIR` remain independently overridable; builds can share `DOWNLOADS_DIR`. Source and installation directories derive from `WORK_DIR`; use `LINUX_SOURCE`, `LLVM_PREFIX` and `QEMU_PREFIX` to select external inputs.

`LLVM_PREFIX` selects the MMIX SDK for target packages. `TARGET_OPTIMIZATION` accepts `0`, `1`, `2`, `3` or `s` (default `3`), and `TARGET_DEBUG` accepts `yes` or `no` (default `no`). Set them in the local configuration or as Make arguments, for example `make image TARGET_OPTIMIZATION=2 TARGET_DEBUG=yes`. Rebuild affected packages after changing these settings. The SDK, kernel, bootloader, host tools and target LLVM tools retain their own build settings.

The default ordinary user is `lfs` (UID/GID 1000), with `/home/lfs` and `/bin/bash`. Both root and lfs passwords are locked by default. Set `ROOT_PASSWORD_HASH_FILE` or `USER_PASSWORD_HASH_FILE` to a private file containing one yescrypt or legacy SHA-512 crypt hash to enable password login for that account. Use a writable instance for persistent account and home-directory changes.

## Build and run

Run `make help` to list project commands and available package targets. Make discovers packages from the [recipes directory](recipes/). Use `make <package>` with a name from that list. `make rootfs-packages` lists the selected image packages and their runtime dependencies. See [package organization](docs/recipes.md) for recipe and installation rules.

To prepare the tools and kernel from pinned sources, run these commands in order.

```sh
make fetch
make tools
make linux
```

`make tools` builds the host packages `host-llvm` and `host-qemu`; each can also be built separately. These tools run on the host and are not included in the target rootfs.

The fetch step requires network access to populate a fresh cache. Package targets can then use the cached sources and the MMIX toolchain.

Package targets skip completed builds. Use `make <package>-rebuild` to rerun one
package; its dependencies are checked normally. Changes to sources, patches,
SDKs, configuration or dependencies do not automatically invalidate completed
builds: explicitly rebuild each affected package before regenerating an image.

Images are defined under [images/](images/). `IMAGE` defaults to `standard`; select another recipe with `make image IMAGE=<name>` or in `config/local.mk`. The same selection applies to `rootfs`, `rootfs-packages` and `run`.

Run `make image` to build the selected packages and publish the GPT disk, ext4 filesystem image and recovery kernel together in `$(OUT_DIR)/$(IMAGE)/`. The standard image includes its kernel and GRUB configuration under `/boot`. Use `make rootfs` when you only need the staged tree in `$(BUILD_DIR)/images/$(IMAGE)/rootfs/`.

Run `make run` to boot from disk through the selected QEMU installation's default MMIX firmware and GRUB. GRUB reads the kernel and command line from the disk; Systemd runs as PID 1. Writes during this disposable run are discarded when QEMU exits. The default is four virtual CPUs (`QEMU_CPUS=4`); GRUB requires at least 512 MiB RAM. GPT disk packaging requires host E2fsprogs (`mke2fs`, `debugfs`, `e2fsck`), Util-linux (`sfdisk`), Dosfstools (`mkfs.fat`, `fsck.fat`) and Mtools (`mmd`, `mcopy`), without root privileges; `DISK_SIZE_MIB` defaults to 4096.

For persistent guest writes, create an independent instance:

```sh
make instance-create INSTANCE=dev
make run INSTANCE=dev
```

Direct kernel boot remains available for recovery. Build both formats with `make image IMAGE_FORMATS="ext4 initramfs"`, then use `make run BOOT_MODE=direct` for initramfs boot, or `make run INSTANCE=dev BOOT_MODE=direct` to boot the instance disk with its original external kernel.

Instances live under `INSTANCE_DIR` (default `$(WORK_DIR)/instances`). Their
GRUB core, recovery kernel and base disk are pinned at creation; guest writes persist in a qcow2
layer. Rebuilding an image does not update existing instances. Run
`systemctl poweroff` as root in the guest to shut down and exit QEMU.
`make instance-remove INSTANCE=dev`
explicitly deletes a stopped instance and all its data. See [disk images and
instances](docs/recipes.md#disk-images-and-instances) for format selection and
lifecycle details.
