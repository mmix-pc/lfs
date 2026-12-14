# MMIX GRUB

The source pin follows `mmix/grub-2.14` in
https://github.com/mmix-pc/grub.git. Builds use the exact commit recorded in
`sources.tsv`, never a moving branch tip. The unchanged upstream LFS baseline
retains GRUB 2.14 for provenance.

Run `make fetch` to populate the Git cache and `$(WORK_DIR)/sources/grub`, then
`make grub`. The build requires native Autoconf, Automake, Gettext (autopoint),
Bison, Flex, Python, Make and a C/C++ compiler, plus the selected MMIX SDK.
It performs no downloads. The checksum-verified 2.14 release supplies missing
Git bootstrap inputs; Git content takes precedence and `autogen.sh` regenerates
the build files in a private source directory. No submodules or bootstrap
network fetches are used.

The bootloader is freestanding and uses upstream-style `-Os`, independently of
Linux userspace `TARGET_OPTIMIZATION` and `TARGET_DEBUG`. `LLVM_PREFIX` selects
its compiler. Native GRUB utilities are built as upstream build helpers but
are not installed into target staging.

`$(BUILD_DIR)/packages/grub/stage/usr/lib/grub/mmix-qemu_virt/` contains:

- `core.elf`, the firmware-loadable MMIX GRUB core;
- MMIX `.mod` modules and generated module/command/filesystem lists.

Source revision and license documentation are installed under
`/usr/share/doc/grub`. The standard image selects this package. Image assembly
snapshots its selected kernel into `/boot`, renders `/boot/grub/grub.cfg` from
`images/standard/grub.cfg.in`, and links the installed module directory.
The package supplies reusable GRUB binaries; kernel and menu policy belong to
the selected image recipe.

Image publication snapshots the core and QEMU firmware alongside the disk.
The firmware loads `grub.elf` through `fw_cfg`; GRUB loads the Linux kernel
and command line from disk. The core includes GPT parsing before module loading
and selects `(hd0,gpt1)` for the single-partition image, falling back to `(hd0)`
for legacy whole-device filesystems. This does not implement firmware disk boot.
New instances pin these boot artifacts and use an independent writable overlay.
`BOOT_MODE=direct` selects recovery with
the creation-time external kernel. No PC boot sector or UEFI installation is
performed. The current port supports one CPU, at least 512 MiB RAM, modern
virtio-mmio and disk-root Linux without an initrd. MMIX `grub-install` and
`grub-mkimage` backends are not implemented.
