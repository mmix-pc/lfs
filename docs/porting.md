# MMIX porting notes

Use [LFS 13.1-systemd](https://www.linuxfromscratch.org/lfs/view/13.1-systemd/) as the package baseline. Track each package's upstream version, source, local changes and observed build result when adding its recipe. The initial manifest covers Linux and Bash. The complete LFS inventory is pending.

| Component | MMIX selection | Status |
| --- | --- | --- |
| Compiler and libc | MMIX LLVM with Clang, LLD, compiler-rt and LLVM libc | The LLVM fork’s build-linux-toolchain.py packages the relocatable SDK, including libc and its sysroot. An existing SDK can be selected with LLVM_PREFIX. |
| QEMU | MMIX system emulator | Built and installed offline from the pinned commit with the internal libfdt. The installed emulator reported version 11.1.50 and answered a QMP status query on the MMIX virt machine. |
| Linux | MMIX fork supplying both installed UAPI headers and the kernel | The SDK builder exports its own UAPI headers from this same checkout. Built the fork's userspace defconfig with the installed SDK. The kernel uses Clang with the MMIX Linux target and default driver configuration disabled to avoid the SDK's userspace pthread flags. Host build tools use the native compiler with ld.lld available on PATH. |
| Bash | GNU Bash 5.3 | Cross-built and staged as a static executable. Verified interactive use and external command execution on MMIX Linux under QEMU. |

The [Bash recipe](../recipes/bash.sh) builds host tools in GNU C17 mode and uses the SDK libc's `clearerr` fallback. The [MMIX patches](../patches/bash/) select the SDK's POSIX process and terminal interfaces.

The Git pins in the manifests identify local fork checkout revisions at project creation. Remote availability and correspondence to existing installed binaries have yet to be verified. Archive rows use the upstream LFS MD5 value for download integrity. Patch files maintained here belong under `patches/<package>/`.

Image assembly reads file payloads from `$(BUILD_DIR)/rootfs/`. The packager writes character devices from the layout directly into the archive using the kernel’s host tool `gen_init_cpio`. If the kernel build has not produced the tool yet, it is compiled from the configured Linux source. Package recipes install into private stages. The assembler copies the selected payloads and creates the directories and links declared in `manifests/rootfs-layout`. Replacing an existing staging tree uses GNU mv with atomic exchange support. Install reviewed static files from `rootfs-overlay/` individually. Use a separate staging tree and image for development fixtures.
