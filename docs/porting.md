# MMIX porting notes

The [LFS 13.1-systemd source inventory](../manifests/lfs-baseline.tsv) records the book's package and documentation archives and all published patches. Each patch row gives the version of the package it applies to. The URLs and MD5 values match the book's [package list](https://www.linuxfromscratch.org/lfs/view/13.1-systemd/chapter03/packages.html), [patch list](https://www.linuxfromscratch.org/lfs/view/13.1-systemd/chapter03/patches.html), [download list](https://www.linuxfromscratch.org/lfs/view/13.1-systemd/wget-list-systemd) and [checksums](https://www.linuxfromscratch.org/lfs/view/13.1-systemd/md5sums).

The fetch script uses the [selected package sources](../manifests/lfs-packages.tsv) and [host tool pins](../manifests/tools.tsv). For the MMIX cross-toolchain, Clang supplies the compiler role of GCC, LLVM tools and LLD supply the required Binutils roles, and LLVM libc supplies the target C library. The two Glibc patches apply to the upstream Glibc source. The pinned Linux fork supplies MMIX kernel support and its matching UAPI headers. The pinned QEMU fork provides the MMIX host emulator as an additional project input.

| Component | MMIX selection | Status |
| --- | --- | --- |
| Compiler and libc | MMIX LLVM with Clang, LLD, compiler-rt and LLVM libc | The LLVM fork’s build-linux-toolchain.py packages the relocatable SDK, including libc and its sysroot. An existing SDK can be selected with LLVM_PREFIX. |
| QEMU | MMIX system emulator | Built and installed offline from the pinned commit with the internal libfdt. The installed emulator reported version 11.1.50 and answered a QMP status query on the MMIX virt machine. |
| Linux | MMIX fork supplying both installed UAPI headers and the kernel | The SDK builder exports its own UAPI headers from this same checkout. Built the fork's userspace defconfig with the installed SDK. The kernel uses Clang with the MMIX Linux target and default driver configuration disabled to avoid the SDK's userspace pthread flags. Host build tools use the native compiler with ld.lld available on PATH. |
| Bash | GNU Bash 5.3 | Cross-built and staged as a static executable. Verified interactive use and external command execution on MMIX Linux under QEMU. |
| Coreutils | GNU Coreutils 9.11 | Static mkdir, cp and rm. The recipe applies the LFS i18n patch and regenerates the build system. ACL support is disabled. |
| Diffutils | GNU Diffutils 3.12 | Static cmp and diff. The recipe selects gnulib case-comparison replacements for the cross-locale probes. |
| Findutils | GNU Findutils 4.11.0 | Static find. Directory traversal and name matching verified on MMIX. |
| Grep | GNU Grep 3.12 | Static grep with basic, extended and fixed-string matching. Perl-compatible regex support is disabled. |
| Sed | GNU Sed 4.10 | Static sed. Stream substitution verified on MMIX. |

The [Bash recipe](../recipes/bash.sh) builds host tools in GNU C17 mode and uses the SDK libc's `clearerr` fallback. The [MMIX patches](../patches/bash/) select the SDK's POSIX process and terminal interfaces.

Coreutils regeneration requires the host Autoconf and Automake tools. The shell utilities use LLVM libc with translations disabled. They select gnulib’s zero-size malloc replacement because the SDK can return a null pointer for an empty regex node set. A guest run of gnulib's input-stream probe verified the SDK's `fflush` behavior. Coreutils and Findutils synchronize seekable standard input using public stdio calls. Their selected programs and Sed omit unused gnulib objects that require private libc internals. Coreutils implements the missing `utime` interface through `utimensat`.

The Git pins in the manifests identify local fork checkout revisions at project creation. Remote availability and correspondence to existing installed binaries have yet to be verified. Archive rows use the upstream LFS MD5 value for download integrity. Patch files maintained here belong under `patches/<package>/`.

Image assembly reads file payloads from `$(BUILD_DIR)/rootfs/`. The packager writes character devices from the layout directly into the archive using the kernel’s host tool `gen_init_cpio`. If the kernel build has not produced the tool yet, it is compiled from the configured Linux source. Package recipes install into private stages. The assembler copies the selected payloads and creates the directories and links declared in `manifests/rootfs-layout`. Replacing an existing staging tree uses GNU mv with atomic exchange support. Install reviewed static files from `rootfs-overlay/` individually. Use a separate staging tree and image for development fixtures.
