# MMIX porting notes

Use [LFS 13.1-systemd](https://www.linuxfromscratch.org/lfs/view/13.1-systemd/) as the package baseline. Track each package's upstream version, source, local changes and observed build result when adding its recipe. The initial manifest covers Linux and Bash. The complete LFS inventory is pending.

| Component | MMIX selection | Status |
| --- | --- | --- |
| Compiler and libc | MMIX LLVM with Clang, LLD, compiler-rt and LLVM libc | The LLVM fork’s build-linux-toolchain.py packages the relocatable SDK, including libc and its sysroot. An existing SDK can be selected with LLVM_PREFIX. |
| QEMU | MMIX system emulator | Built and installed offline from the pinned commit with the internal libfdt. The installed emulator reported version 11.1.50 and answered a QMP status query on the MMIX virt machine. |
| Linux | MMIX fork supplying both installed UAPI headers and the kernel | The SDK builder exports its own UAPI headers from this same checkout. Built the fork's userspace defconfig with the installed SDK. The kernel uses Clang with the MMIX Linux target and default driver configuration disabled to avoid the SDK's userspace pthread flags. Host build tools use the native compiler with ld.lld available on PATH. |
| Bash | GNU Bash 5.3 | Clean cross-build and staged installation verified. The installed static MMIX executable is `/usr/bin/bash`. Guest execution remains to be verified. |

The Bash recipe uses native GNU C17 build generators and MMIX Clang for target objects. The native compiler's default C23 mode rejects a fallback typedef for bool in the build tools. Bash selects BSD wait and tty code when the SDK omits _POSIX_VERSION. The patches under patches/bash/ select the detected waitpid, tcgetpgrp and termios interfaces. The SDK declares clearerr_unlocked, but its static libc supplies clearerr. The recipe selects Bash's existing fallback after the unlocked symbol failed to link.

The static shell uses the SDK allocator and retains job control. Readline, translated messages and process substitution are disabled for the initial configuration. The cache answers describe the initial guest device layout and the eight-bit shift used by the SDK to decode a child exit status.

The Git pins in the manifests identify local fork checkout revisions at project creation. Remote availability and correspondence to existing installed binaries have yet to be verified. Archive rows use the upstream LFS MD5 value for download integrity. Patch files maintained here belong under `patches/<package>/`.

Image assembly consumes `$(BUILD_DIR)/rootfs/` only. Package recipes are responsible for populating that tree. Install reviewed static files from `rootfs-overlay/` individually. Use a separate staging tree and image for development fixtures.
