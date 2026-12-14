# MMIX porting notes

The [LFS 13.1-systemd source inventory](../manifests/lfs-baseline.tsv) records the book's package and documentation archives and all published patches. Each patch row gives the version of the package it applies to. The URLs and MD5 values match the book's [package list](https://www.linuxfromscratch.org/lfs/view/13.1-systemd/chapter03/packages.html), [patch list](https://www.linuxfromscratch.org/lfs/view/13.1-systemd/chapter03/patches.html), [download list](https://www.linuxfromscratch.org/lfs/view/13.1-systemd/wget-list-systemd) and [checksums](https://www.linuxfromscratch.org/lfs/view/13.1-systemd/md5sums).

The [replacement map](../manifests/lfs-replacements.tsv) assigns the Binutils, GCC and Glibc roles to LLVM tools, Clang and LLVM runtimes. The original GNU source archives remain in the unchanged upstream baseline; they are not built. [Scope exclusions](../manifests/lfs-exclusions.tsv) cover Glibc-specific patches. Replacement coverage is assessed by supported functionality rather than GNU-specific API or command-line compatibility.

The fetch script uses the [package-local source manifests](../recipes/) including [host LLVM](../recipes/host-llvm/sources.tsv) and [host QEMU](../recipes/host-qemu/sources.tsv). For the MMIX cross-toolchain, Clang supplies the compiler role of GCC, LLVM tools and LLD supply the required Binutils roles, and LLVM libc supplies the target C library. The two Glibc patches apply to the upstream Glibc source. The pinned Linux fork supplies MMIX kernel support and its matching UAPI headers. The pinned QEMU fork provides the MMIX host emulator as an additional project input.

The default boot path uses the QEMU MMIX firmware to load a GRUB ELF core from the disk ESP. GRUB reads the kernel and command line from the GPT ext4 root partition over virtio-mmio/virtio-blk; Systemd starts through /sbin/init. Image assembly snapshots its selected kernel and renders its own GRUB menu under /boot; the standard template lives in images/standard/grub.cfg.in. GRUB and the recovery kernel are snapshotted per publication and instance; firmware is supplied by the selected QEMU installation. Direct kernel boot remains an explicit recovery mode; existing direct-boot instances keep their recorded boot mode.

GRUB is built from the pinned MMIX Git fork on mmix/grub-2.14 with verified 2.14 release bootstrap inputs. Native build tools are excluded from production staging. The port runs GRUB on CPU 0 and releases secondary CPUs to Linux with their firmware register stacks and the final device tree. Disk-root boots with one, two and four CPUs have been verified. It requires at least 512 MiB RAM and boots Linux without an initrd; it does not implement grub-install or grub-mkimage platform backends.

The MMIX GRUB core includes the GPT partition parser and initializes it before
loading filesystem modules. It uses the firmware bootpath to select a disk and
locates a unique /boot/grub/grub.cfg without assuming a partition number.
Legacy fw_cfg handoffs require one disk; verified whole-device filesystems
remain supported. Image-owned boot content
uses a PARTUUID root argument; Linux GPT support is built in. GPT startup to the
systemd login prompt, probe-based reboot/persistence/recovery and legacy
whole-device boot have passed local validation. The pinned firmware also supports
loading /MMIX/GRUB/CORE.ELF from a FAT32 ESP. Disk-only startup to the systemd
login prompt and probe-based reboot/poweroff have passed local validation.
GRUB disk images include a FAT32 ESP containing the matching core. Public
launchers boot images and instances through the selected QEMU installation's
default firmware and disk discovery. Direct kernel recovery remains explicit.
Firmware and GRUB can recover from a damaged primary GPT using a valid backup.
The standard GRUB configuration adds the Linux gpt parameter to enable the
independent kernel recovery path. Damaged-primary startup, reboot and poweroff
have passed probe validation; none of these stages repairs the partition table.

| Component | MMIX selection | Status |
| --- | --- | --- |
| Compiler and libc | MMIX LLVM with Clang, LLD, compiler-rt and LLVM libc | The LLVM fork’s build-linux-toolchain.py packages the relocatable SDK, including libc and its sysroot. The recipe keeps upstream build state under BUILD_DIR/packages/host-llvm, initializes it with full mode, and uses incremental mode for subsequent builds. Upstream validates and atomically replaces the managed installation, then discards that transaction's previous SDK; historical backups are not swept. An explicit external LLVM_PREFIX remains read-only. Legacy build directories require one full initialization of the new state format. |
| QEMU | MMIX system emulator | Built and installed offline from the pinned commit with the internal libfdt. The installed emulator reported version 11.1.50 and answered a QMP status query on the MMIX virt machine. |
| Linux | MMIX fork supplying both installed UAPI headers and the kernel | The SDK builder exports its own UAPI headers from this same checkout. The kernel recipe starts with the fork’s mmix_virt_defconfig, merges recipes/linux/config/*.config in filename order, and runs olddefconfig. It rejects requested settings that do not survive dependency resolution. Local fragments provide cgroup resource controls, pressure statistics and ext4 ACL/security attributes for selected userspace consumers. The kernel uses Clang with the MMIX Linux target and default driver configuration disabled to avoid the SDK's userspace pthread flags. Host build tools use the native compiler with ld.lld available on PATH. |
| Bash | GNU Bash 5.3 | Dynamically links installed Readline, Ncurses and Gettext. Readline, job control, process substitution, NLS and loadable builtins are enabled; bashbug, catalogs and documentation are selected in the rootfs. |
| Coreutils | GNU Coreutils 9.11 | All 102 book programs, translations and manuals are built with ACL, xattr, GMP, Libcap and OpenSSL support. The recipe applies the LFS i18n patch. stdbuf preloading and buffering modes pass with the updated LLVM libc. |
| Diffutils | GNU Diffutils 3.12 | Builds cmp, diff, diff3 and sdiff, with Gettext catalogs and upstream manuals. Gnulib replacements handle cross-locale probes and zero-size allocation semantics. |
| Findutils | GNU Findutils 4.11.0 | Builds find, xargs, locate, updatedb and frcode, with catalogs and manuals. The locate database resides in /var/lib/locate. |
| Grep | GNU Grep 3.12 | Shared PCRE2 and Gettext enable Perl-compatible expressions and NLS. Installs grep, egrep and fgrep with catalogs and manuals; the compatibility wrappers follow the book's warning removal. |
| Sed | GNU Sed 4.10 | Shared Gettext enables NLS. Uses the SDK's __fseterr through Gnulib detection and installs catalogs, man/Info and HTML documentation. |
| M4 | GNU M4 1.4.21 | Builds the macro processor with shared Gettext, catalogs and man/Info documentation. Gnulib uses public stdio and getlocalename_l interfaces; the unused freadahead object is omitted. Subcommands use the guest /bin/sh. Native M4 remains a separate host build prerequisite. |
| Autoconf and Automake | GNU Autoconf 2.73 and Automake 1.18.1 | Native Perl and M4 generate the installed scripts and macro data; guest interpreter and tool paths use /usr/bin. Host generators remain separate from the target packages. |
| Gawk | GNU Gawk 5.4.1 | Enables shared Gettext, Readline and MPFR/GMP, with all twelve upstream extension modules. The LFS profile omits extras and includes the awk aliases and upstream documentation. |
| MPFR | MPFR 4.2.2 | Uses shared GMP and thread-safe arithmetic. Upstream NO_ASM selects portable limb operations because its GCC-specific MMIX inline assembly constraints are not supported by Clang. |
| MPC | MPC 1.4.1 | Links the selected GMP and MPFR stages. The native Texinfo helper generates the mathematical libraries' HTML manuals; target checks cover directed rounding and complex arithmetic. |
| Pkgconf | Pkgconf 3.0.5 | Uses a Meson MMIX cross file with target optimization settings and downloads disabled. Installs pkgconf, bomtool, spdxtool, pccritic and shared libpkgconf; pkg-config compatibility aliases follow LFS. Development headers and .pc files remain in the stage. |
| Make | GNU Make 4.4.1 | A local LLVM-libc/Linux compatibility guard enables Make's POSIX paths without defining _POSIX_VERSION globally. Archive support uses the SDK's ar.h. Installs Make with Gettext catalogs and manuals. |
| Ninja | Ninja 1.13.2 | Uses upstream CMake for cross compilation, with test downloads disabled. Includes the LFS NINJAJOBS adjustment and selects the existing sysinfo load-average implementation for LLVM libc. Guest checks cover builds, no-op rebuilds, failure propagation and job overrides. |
| Gperf | Gperf 3.3 | The target recipe installs the generator and documentation. The native systemd helper shares its source pin but keeps a separate build and stage. Guest-generated lookup code passed compiled lookup checks. Both target C++ tools use the SDK libc++ runtime. |
| Libffi | Libffi 3.8.0 | A local MMIX GNU ABI backend supports calls and closures, including natural structures, variadic arguments and floating complex values. Register/stack transitions and C++ unwinding pass guest checks. Packed layouts, vector/int128 extensions and Go closures are not advertised. |
| mpdecimal | mpdecimal 4.0.1 | Builds shared C and C++ libraries using portable 64-bit arithmetic with compiler-provided uint128 operations. Guest callers verify exact decimal addition through both APIs. |
| Sqlite | Sqlite 3.53.4 | Uses upstream Autosetup with target Readline/Ncurses and Zlib. Enables the LFS FTS4/FTS5, column metadata, unlock notification, dbstat and secure-delete profile without build-directory RPATHs. Guest checks cover in-memory tables and full-text search. |
| Python | Python 3.14.7 | Cross-builds shared libpython and extensions with matching native generators and staged libraries; bundled pip installs offline. Adapts opaque LLVM libc pthread handles and select declarations, applies the LFS OpenSSL 4 patch, and pairs GDBM headers with its native and NDBM-compatible libraries. Exposes signal.siginterrupt through sigaction without requiring the legacy libc interface. Guest imports, threading, ctypes and library checks pass. |
| Flit-core | Flit-core 4.0.2 | Builds and installs its wheel offline, using separate native and target Python environments. Guest backend wheel creation passes. |
| Packaging | Packaging 26.3 | Installs the complete pure-Python wheel with target bytecode and metadata. Guest version, requirement and wheel-name parsing pass. |
| Setuptools | Setuptools 84.0.0 | Installs its offline-built wheel and bundled resources, including filenames containing spaces. Guest wheel and source-distribution builds pass. |
| Wheel | Wheel 0.48.0 | Installs the guest CLI and modules with Packaging and Setuptools runtime dependencies. Guest unpack/repack checks pass. |
| Python Documentation | Python 3.14.7 | Installs the pinned HTML archive under /usr/share/doc/python-3.14.7/html, with a version check against the interpreter pin. |
| Sqlite Documentation | Sqlite 3.53.4 | Installs the pinned reference archive under /usr/share/doc/sqlite-3.53.4, matching the library version. |
| Systemd Man Pages | Systemd 261.2 | Owns the external manual archive and the selected Systemd profile's manuals independently of the executable package. |
| Tcl Documentation | Tcl 8.6.18 | Owns the pinned HTML documentation under /usr/share/doc/tcl-8.6.18; Tcl continues to provide its manpages. |
| MarkupSafe | MarkupSafe 3.0.3 | Cross-builds the C speedups extension with staged Python headers and target sysconfig. Compiler failures are fatal instead of silently selecting the pure-Python fallback. Guest extension and escaping checks pass; native systemd generators retain their separate pure-Python copy. |
| Jinja2 | Jinja2 3.1.6 | Builds offline with the baseline Flit-core backend and uses target MarkupSafe for escaping. Guest rendering and autoescape checks pass; native systemd generators retain a separate installation. |
| Meson | Meson 1.12.0 | Installs the guest command, Python modules, manual and policy data. A separate host-meson recipe provides the pinned native tool. Both installations recognize MMIX as a 64-bit CPU family; guest setup, build, test and rebuild checks pass with Python's sigaction-backed signal.siginterrupt adaptation. |
| Patch | GNU Patch 2.8 | Builds against the SDK's utime interface and installs the patch program and manual. MMIX checks cover application, reversal, backups, rejection and timestamps. |
| E2fsprogs | E2fsprogs 1.47.4 | Uses Util-linux UUID/blkid and installs shared filesystem libraries, utilities and documentation. Adaptations handle opaque pthread identifiers, optional allocator and sync interfaces, and nonnegative uname success values. LVM-based e2scrub requires LVM2, which is outside the baseline; its units are installed but not enabled. Guest filesystem creation, file I/O and consistency checks pass. |
| Elfutils | Elfutils 0.195 | Builds only the LFS libelf selection with Zlib and Zstd, omitting dependencies used solely by Elfutils commands. Uses the SDK public ELF types; a guest GElf caller reads MMIX ELF headers successfully. |
| Kmod | Kmod 34.2 | Builds Libkmod and all module tools with Zlib, Xz, Zstd and OpenSSL. Uses Linux module syscalls directly and supplies missing ELF machine constants. Systemd enables Libkmod and installs its module-loading units. Manpages remain disabled as in LFS. Guest module metadata and module-loader checks pass. |
| Iana-Etc | Iana-Etc 20260805 | Installs the pinned services and protocols registries without target compilation. Guest service and protocol lookups pass. |
| Time Zone Data | Tzdata 2026c | Uses native zic to install TZif data; LLVM libc resolves named zones from the resulting database. |
| Procps | Procps 4.0.7 | Uses Ncurses, Gettext and Systemd, with upstream kill disabled as in LFS. Corrects the IPv6 predicate argument and selects upstream BSD diagnostic fallbacks. Uses SDK fopencookie support; guest process queries and sysctl reads/writes pass. |
| Psmisc | Psmisc 23.7 | Builds all tools, including a MMIX peekfd backend using Linux syscall-info tracing. Adapts the symlink traversal limit and removes reliance on the private __progname symbol. Guest process-tree, syscall tracing and thread-following checks pass. |
| IPRoute2 | IPRoute2 7.1.0 | Retains ELF/Libcap support and the LFS exclusion of arpd. Adapts IPv6 predicates, stack copies and legacy string searches. Embeds ISC-licensed OpenBSD readpassphrase from Libbsd 0.12.2 without library dependencies. Uses getaddrinfo and per-address filter bytecode; uses atomic signal-aware input waiting. Uses a fixed Python interpreter for routel. Selected by standard; guest input, interruption, resolver and route checks pass. |
| Inetutils | Inetutils 2.8 | Uses the LFS client-only profile and terminal capability fix; sets the target procfs path explicitly. Keeps the ICMP mask field 32-bit to preserve packet layout and correct IPv4 RTT on MMIX. The full client profile is selected by standard; hostname and IPv4/IPv6 loopback checks pass. |
| Kbd | Kbd 2.10.0 | Applies the LFS backspace patch and excludes vlock and resizecons. Selects strerror_r by its probed return type and retains all four compression backends. Installs console tools, keymaps, fonts, translations and documentation. Guest loading, editing and restoring a virtual-console keymap pass; upstream test executables are not built. |
| Groff | Groff 1.24.1 | Uses a private native Groff for documentation, serial builds and A4 paper. Linux POSIX paths and direct standard-library includes accommodate LLVM libc; installed documentation links remain relative. Guest ASCII/table and PostScript rendering pass. |
| Man-pages | Man-pages 6.18 | Installs the upstream manual collection and shell helpers. Crypt manuals remain owned by Libxcrypt, following LFS; guest read(2) rendering passes. |
| Man-DB | Man-DB 2.13.1 | Links Libpipeline, GDBM and Gettext, uses native Groff for build documentation, and follows the LFS non-setuid profile with the locked bin cache-owner account. Its own converter handles output recoding. Guest indexing, lookup and display pass. |
| Texinfo | Texinfo 7.3 | Native Perl runs generators while target Perl configuration supplies the XS ABI. MMIX extensions link Libperl explicitly with its target search path; native makedoc is built independently of host terminal support. Image assembly regenerates the Info menu from selected manuals. Required-XS Info/HTML generation and Info reading pass. |
| Bc | Bc 7.0.3 | Uses native strgen and gencat while target bc/dc link Readline and Ncurses. Enables the default extension namespace for SIGWINCH and retains both calculators, manuals and message catalogs. Guest arithmetic and catalog checks pass. |
| Vim | Vim 9.2.1025 | Builds the terminal editor with Ncurses, Gettext and ACL support. Cross installation uses distributed help tags and runs serially to preserve manual aliases; Linux/libc terminal probes supply configure answers. Retains runtime data, xxd, vimtutor, the vi alias and LFS vimrc; ancillary script examples remain readable data. Guest batch editing and saving pass. |
| Tcl | Tcl 8.6.18 | Uses private native Tcl for generators and links target Zlib. Size-checked handle copies accommodate LLVM libc's opaque pthread_t; the notifier joins through Tcl's wrapper. Includes bundled extensions and development files, with installed configuration paths rewritten for the guest; Tcl Documentation owns the HTML manuals. Guest extension, thread and database checks pass. |
| Expect | Expect 5.45.4 | Applies the LFS C compatibility patch before the local cross-configure series. Declaration probes compile or link without target execution; Linux signal semantics are checked separately. Native Tcl generates installed helper scripts. Guest PTY interaction and child-status checks pass. |
| DejaGNU | DejaGNU 1.6.3 | Installs the complete test framework and uses native Texinfo for HTML/text manuals. Runtime dependencies include Tcl, Expect, driver shell utilities and Man-DB for the help command. Guest runtest and help rendering pass. |

The [Bash recipe](../recipes/bash/build.sh) builds host tools in GNU C17 mode, uses the SDK libc's `clearerr` fallback and selects procfs descriptor paths for process substitution. The [MMIX patches](../recipes/bash/patches/) select POSIX process and terminal interfaces, guard an unavailable optional getconf limit and propagate installation failures. QEMU forwards terminal control characters to the guest for job control. Message catalogs are installed; translated diagnostics require LLVM-libc-compatible regional locale data, which is not yet included in production. Translation lookup was verified with separate test locale data.

Coreutils regeneration requires host Autoconf and Automake and uses the project's
native Texinfo helper. Its shared build uses explicit target GMP and Gettext
prefixes and disables build-directory RPATHs. LLVM libc supplies `__fseterr`;
Gnulib's zero-size malloc replacement handles its allocator behavior. Coreutils
and Findutils synchronize seekable input through public stdio calls. Coreutils
omits only the now-unused freadahead object, implements utime through utimensat,
uses portable MMIX multiplication and selects the public getlocalename_l API.
Diffutils and Findutils also use the public getlocalename_l API and target Gettext. Findutils retains the public-stdio adaptation and omits its unused freadahead object. Grep's Gnulib test helpers use the same public locale interface. Its translations require regional locale data, which is not yet included in production. Sed uses the same Gnulib locale adaptation and the project's native Texinfo helper for its HTML manual. MMIX guest checks cover diff3/sdiff merge results and exit statuses, find -exec, xargs argument boundaries and failures, and an updatedb/locate round trip.

Coreutils guest checks passed file operations, non-root ownership restrictions,
ACL/xattr preservation on tmpfs, checksum vectors, large-integer arithmetic and
stream error handling. The kernel enables TMPFS_XATTR and TMPFS_POSIX_ACL for
these features. The production layout includes the commands, manuals, catalogs,
libstdbuf and their runtime libraries. LLVM 6a6edfb330c0 provides the preload and
zero-size buffer behavior required by stdbuf. Pipe-based checks passed unbuffered,
line-buffered and explicitly sized full-buffered stdout/stderr, plus stdin
read-ahead checks.

### Native development providers

`system-devel` supplies SDK development files and Linux-exported UAPI headers.
`llvm-tools` and `clang` build MMIX executables from the SDK's pinned LLVM source,
using the upstream incremental native-tools driver and its independent Release
policy, host TableGen generators and real link probes.
The native driver uses `/` as its sysroot and preserves the SDK's `-pthread`
default. The virtual `development` package groups these providers.

The production selections pass architecture and library checks. Native C/C++,
threads, exceptions, static/shared/PIE linking, archives and integrated assembly
pass guest checks with the upstream mutex initialization fix. No local libc or
single-thread workaround is included. Autoconf, Meson and a native Bzip2 rebuild
pass acceptance. The standard image includes `development` and passes systemd
boot and authenticated login with 4 GiB RAM. Target CMake is deferred.

### Coreutils build dependencies

Attr 2.6.0, Acl 2.4.0, GMP 6.3.0, Libcap 2.78, OpenSSL 4.0.1 and
Gettext 1.0 have separate recipes and private installation stages. The Coreutils recipe declares and uses these target stages.

| Package | MMIX adaptation |
| --- | --- |
| Attr and Acl | Install the complete tools, manuals and Gettext catalogs. Acl aligns its internal object prefix to pointer alignment for correct handle conversion under the MMIX bit-field ABI. |
| GMP | Portable arithmetic replaces GCC MMIX assembly; the public header recognizes LLVM libc's stdio declarations. C++ support and both shared libraries are included; a pinned native Texinfo helper generates HTML documentation. |
| Libcap | The host generates capability tables. The shared library omits its optional executable entry. Installs capability tools and their manuals; static library installation is disabled. Guest checks cover process capabilities, bounding-set changes and file capability round trips. Libpsx uses LLVM libc’s versioned thread-sync backend, limited to managed threads and documented capability operations, with no raw-signal fallback. Go/CGo, unmanaged threads and arbitrary syscall broadcast are unsupported; inconsistent partial changes terminate with status 127. Dynamic consumers must load libpsx before libcap. Thread linkage uses -pthread. PAM and Go remain disabled; generic libpsx manuals are replaced by an installed backend-specific scope note. |
| OpenSSL | The generic 64-bit target uses no assembly. RSA blinding uses gettid for opaque LLVM-libc thread handles; shared linking overrides unsupported -Bsymbolic. Installs the command, shared libraries, provider modules, SSL configuration and versioned documentation, with dynamic Zlib support. Manuals use the ssl suffix; static libraries are not installed. The optional tsget helper requires WWW::Curl::Easy outside the LFS baseline. |
| Gettext | Bundled Gnulib uses LLVM libc's getlocalename_l, delegates seeking to public stdio and implements utime through utimensat. Java and Emacs integration are disabled. The SDK supplies __fseterr; the build selects Gnulib’s zero-size malloc replacement. |

Private MMIX guest checks passed stream error-state handling, GMP multiplication,
ACL parsing and validation, capability queries, Attr policy selection, SHA-256
and concurrent RSA signing and verification. Gettext passed C-locale API checks
and a msgfmt/msgunfmt catalog round-trip. The Coreutils guest checks additionally verify filesystem ACL and
extended-attribute preservation on tmpfs; other filesystems remain unverified.

### systemd platform requirements

Upstream systemd 261.2 provides Meson profiles for glibc and musl. The MMIX patch adds an LLVM libc profile with dedicated src/include/llvm and src/libc/llvm directories selected by Meson. The systemd native architecture and uname tables recognize MMIX. The port uses public stdio and directory stream types from the SDK. The pinned MMIX SDK provides epoll, signalfd, timerfd, eventfd and the libc file-handle interfaces used by systemd.

The current SDK exports getcontext, makecontext, swapcontext and setcontext. Earlier SDK guest probes passed a simple swapcontext round trip but failed the systemd fiber bootstrap at its first siglongjmp between register stacks. That runtime result must be rechecked against the updated SDK; exported symbols and successful compilation alone do not establish fiber correctness.

The MMIX virt defconfig enables CGROUPS, NET and UNIX. The project’s recipes/linux/config/rootfs.config additionally enables BPF_SYSCALL and CGROUP_BPF for systemd’s cgroup IP filtering. The default kernel mounted cgroup v2 and created Unix sockets in the guest. Static and PIE probes delivered a signal and consumed a timer expiration through the public epoll APIs. The kernel also provides the register-stack context UAPI required by the optional libc implementation.

A target PIE executed under QEMU using /lib/ld-llvm-mmix.so.1 and called a separately linked shared object. Its SDK dependencies included libc.so.1, libc++abi.so.1 and libunwind.so.1. The production assembler validates MMIX ELF headers, the interpreter and direct shared library dependencies throughout the staged tree before publishing it.

### systemd build dependencies

With the SDK and source cache ready, run `make systemd-prereqs` to build the dependencies and configure systemd. Each package records its installed paths in `$(BUILD_DIR)/packages/<package>/inventory.txt`. The configured Meson tree is at `$(BUILD_DIR)/packages/systemd-prereqs/obj`.

| Provider | Installed output and MMIX adaptation |
| --- | --- |
| Gperf 3.3, Jinja2 3.1.6, MarkupSafe 3.0.3 | Gperf runs on the build host. The recipe installs the Python modules in a private native venv and uses MarkupSafe's pure-Python implementation. The systemd template rule uses the interpreter selected by Meson. Its address-family generator accepts numeric constants from the SDK. |
| Util-linux 2.42.2 | A separate bootstrap stage supplies libmount, libblkid and libuuid without systemd; the full recipe enables systemd/udev, Ncurses, Readline, Zlib and Gettext. Package fixes cover direct includes, terminal constants, cachestat type detection, libc-provided PTY functions and shared-library dependencies. The production layout selects the MMIX book commands and all five shared libraries. Nologin remains owned by Util-linux and login/passwd by Shadow; uuidd uses a locked service account. |
| Ncurses 6.6 | Installs the wide-character C/C++ libraries, compatibility links, tools, complete terminal database and documentation. The C++ compiler probe omits host include paths when cross-compiling. A native tic from the same source installs target terminfo; host stripping is disabled. |
| Readline 8.3 | Uses detected termios interfaces rather than a POSIX-version declaration to select its terminal driver. Applies the book's input-handling and installation fixes, and links shared libraries to Ncurses without a private RPATH. |
| Zlib 1.3.2 | Adapts shared-library detection for LLD while preserving upstream symbol versioning. The static library is omitted. |
| Bzip2 1.0.8 | Installs the shared library, full command set and the book's documentation patch. The install target builds the utilities without executing target tests on the host; installed command aliases are relative. |
| Xz 5.8.3 | Installs the threaded tools, compatibility commands, translations and documentation. A private Gettext development tree omits Libtool archives to avoid embedding staging paths in installed executables. |
| Lz4 1.10.0 and Zstd 1.5.7 | Install shared libraries, command suites and manuals. Zstd enables threading and Zlib/Xz/Lz4 formats; a custom CMake build type preserves the selected target optimization policy. Static libraries remain excluded. |
| Gzip 1.14 and Less 704 | Install the upstream commands and manuals. Less links target Ncurses and uses the SDK's POSIX regular expressions; its private helpers remain under /usr/libexec. Compression shell helpers declare their text-tool and pager dependencies. |
| Pcre2 10.47 | Builds the Unicode-enabled 8/16/32-bit and POSIX shared libraries, pcre2grep and pcre2test, with Zlib, Bzip2 and Readline support. Upstream's JIT probe disables JIT because SLJIT has no MMIX backend. The version scripts omit unavailable _init/_fini symbols while preserving API symbol versions. Pattern, compressed-input, Unicode and POSIX API checks pass on MMIX. |
| Libxcrypt 4.5.2 and Shadow 4.20.2 | Libxcrypt follows the book's strong,glibc algorithm selection, disables obsolete APIs and returns NULL on failure. Shadow login links to libcrypt.so.2 and uses local password authentication with PAM disabled. The recipe builds the enabled account-management programs and libsubid, with ACL and Gettext support. Nologin remains supplied by Util-linux. LLVM libc performs individual shadow lookups without holding an enumeration stream open. |
| Expat 2.8.3 | The CMake build installs shared libexpat, xmlwf, development files and the upstream man/HTML documentation. XML parsing and a target library consumer pass on MMIX. |
| D-Bus 1.16.2 | Installs the command suite and session configuration, with private-session activation and the systemd-managed system bus. The session socket directory is fixed to /tmp, independent of host TMPDIR. The privileged traditional system-bus launch helper is not selected. Generated man/HTML documentation requires host DocBook XSL stylesheets. |

Shadow's database and vipw backups use utimensat in place of utime. Its headers supply a default shadow database path, name validation uses bounded buffers, and pwunconv uses Shadow's selected database name. Libsubid and its test helpers link Gettext explicitly. The recipe installs prebuilt manuals, reserves getspnam(3) and passwd(5) for Man-pages, and honors the /usr executable prefix. Bcrypt and Yescrypt support are enabled alongside SHA-512. Password-cost arguments use long consistently to preserve their values on big-endian MMIX. The rootfs preserves upstream setuid modes and uses the LFS YESCRYPT account policy with a 600-second login timeout for MMIX emulation, locked group passwords and empty subordinate-ID databases. Local root and user password injection remains optional; default account identities are unchanged. Isolated guest checks cover user/group lifecycle, home ownership, password changes and locking, and subordinate-ID allocation without modifying the default accounts. Production serial login, non-root password changes and reauthentication also passed.

The host supplies Python 3 with venv, native C and C++ compilers, GNU Make, CMake, Meson, Ninja, pkg-config, Autoconf, Automake, Libtool and Gettext utilities. Target compilation uses the SDK's headers, runtime and loader. Meson resolves target dependencies through the shared private sysroot; native Gperf and Python modules use the separate host-tool view. Gettext explicitly replaces the SDK libintl.h, and consumers of full Util-linux exclude its bootstrap development files. The reduced configuration disables automatic optional features. The packaged Meson recognizes MMIX as a 64-bit CPU family. The compiler's size probe reports an eight-byte long, and the libraries and executables are big-endian ELF64 for MMIX.

A private QEMU guest parsed mount information with libmount, decoded a block-device tag with libblkid, round-tripped a UUID, parsed XML with Expat and checked a SHA512-crypt vector. The staged mount, umount, agetty and login executables loaded with the SDK interpreter. The complete Util-linux profile passed disposable filesystem/swap and PTY checks, followed by authenticated serial login under systemd.

### systemd manager build

`make systemd` configures the pinned source, builds the enabled upstream profile and installs it into a private package stage. The manager, executor, client, journald, udev and tmpfiles build successfully with LLVM 7126940ca866. This SDK provides the CPU-set helpers and pthread_setname_np previously missing at link time.

The LLVM profile supplies printf, gshadow and gnu/libc-version compatibility headers and reuses systemd's existing printf parser. The version query returns an empty string, and getsgnam_r returns EOPNOTSUPP. Meson disables gshadow handling and GNU NSS modules for this profile. Allocator reporting uses conservative fallbacks, while malloc_usable_size comes from the SDK. Password hashing uses the external Libxcrypt compatibility path. Direct header includes make the required declarations explicit. The updated SDK also passes the independent offset-type, device-macro and floating-point pow compilation checks.

The configured Systemd build enables ACLs, OpenSSL, PCRE2, translations and Xz/Lz4/Zstd/Zlib/Bzip2 compression, with Zstd as the default. Its crypto sources include endian.h directly. The separate pinned upstream manual archive supplies documentation for selected tools and units. Meson builds all enabled outputs, while the rootfs explicitly selects the boot services and management tools it can support.

The production layout places the manager and executor in `/usr/lib/systemd/`, with `/init` pointing directly to the manager. The default target is multi-user.target, with serial-getty@ttyS0.service invoking `/usr/sbin/agetty` and Shadow login. The PAM-disabled configuration omits systemd-user-sessions. The selected profile includes journald, logind, udev, tmpfiles, sysctl, random-seed handling, machine identity, login accounting and D-Bus. Logind is packaged with its activation files, service links and management tools so root can use systemctl poweroff; PAM session registration remains disabled. It installs explicit enablement links rather than the full upstream preset set. Generators, network management and disk discovery are deferred; both initramfs and direct ext4 root boot use an empty fstab.

D-Bus 1.16.2 links against target Expat and libsystemd. Its system service uses socket and systemd activation; the traditional setuid launch helper is excluded from the production image. Private session buses support traditional activation. Its test utility includes sys/select.h directly for LLVM libc. Target test programs and development files are omitted from the rootfs. Util-linux additionally supplies nologin and sulogin; sulogin uses Libxcrypt.

Boot account and configuration templates live under `recipes/base-files/files/`. The base-files recipe installs the system's account and configuration defaults. The system-runtime recipe separately packages the configured SDK's loader, libc, libc++, libc++abi and libunwind. Root and service accounts are locked by default, with no embedded password. A local ROOT_PASSWORD_HASH_FILE Make setting can name a private file containing one yescrypt or legacy SHA-512 crypt hash to provision root; no value keeps the account locked. Provisioning records the current UTC day as the password change date while preserving the aging policy. Invalid hash input is rejected before publishing the package stage. Keep that input outside tracked files. Local authentication credentials must be supplied before login acceptance. The image contains an empty machine-id for guest initialization and a procfs mtab link. Runtime and udev directories are provided by PID 1 and the selected tmpfiles configuration.

The LLVM loader resolves dependency paths before reusing an already loaded file identity. The LLVM libc profile therefore gives libsystemd-core its own private-library RUNPATH. The ELF audit follows this lookup order and checks libraries intended for dlopen as well. Missing loaders or libraries and host ELF payloads are rejected. Systemd's user-name validation also accepts an indeterminate sysconf(_SC_LOGIN_NAME_MAX) result without aborting, while retaining its filename and utmp length limits.

The boot overlay supplies 30-minute service-start, device and udev-event timeouts, with matching watchdog overrides for journald and udevd. Service stop timeouts retain their upstream values. Root passwords can be provisioned privately, and /bin/passwd is installed for password updates.

### Perl

Perl 5.44.0 uses pinned Perl-cross 1.6.5 for cross configuration and separate
native generators. The target enables threads, shared libperl and the LFS
core/site/vendor paths. Compression modules use the selected Zlib and Bzip2;
GDBM_File uses libgdbm, while NDBM_File uses GDBM's ndbm.h and
libgdbm_compat. The default SDK disables its optional NDBM implementation.
Libxcrypt supplies crypt. Berkeley DB is not selected.

Perl-cross link probes honor private dependency library paths. The recipe keeps
Perl's aliasing and signed-overflow compiler requirements, generates Errno from
the target sysroot, and implements Perl's timestamp operation with futimens and
utimensat. Installed Config metadata contains guest paths rather than SDK or
build paths. The image selects the interpreter, modules, utilities and manuals;
CORE headers and native generators remain outside it. MMIX guest checks cover
threads, compression, database persistence, timestamps, hashing and utilities.
GDBM supplies libgdbm and the NDBM-compatible libgdbm_compat with matching headers, plus its tools, manuals and translations. The tools use target Readline/Ncurses and Gettext without staging-directory RPATHs; database persistence and dump/load round trips are verified on MMIX.

### Pipeline, library and localization tools

Libpipeline installs its shared library and manuals. Gnulib allocation wrappers accommodate nullable zero-size allocations, including the empty pipelines used by Man-DB.
Libtool installs its scripts, macros, libltdl and documentation. Its C++ standard
library option leaves startup objects and runtime libraries to the compiler driver;
installed tool names and library search paths refer to the target environment,
not the build SDK. Native compiler recipes are grouped separately under
`development`, which supplies the native toolchain in the standard image.

Gettext installs its tools, helper programs, shared libraries, macros, archive data,
catalogs and documentation. Autopoint uses target Tar and Xz. The glibc-only
preloadable libintl replacement is not applicable to LLVM libc; regular libintl
supplies translation lookup. Regional locale data remains a separate requirement
for translated messages. The optional `spit` helper requires Python Requests
outside the LFS baseline.

Tar applies the LFS ACL patch and explicitly links external libintl. It enables
ACLs, extended attributes and translations; the native Texinfo helper generates
its HTML manual. Compression filters use the corresponding target tools.
MMIX checks cover pipeline execution, Libtool-built C/C++ libraries through
libltdl, translation/plural lookup, Autopoint, and Tar metadata/compression
round trips.

### Sources and image assembly

The Linux and LLVM pins were verified against the MMIX forks’ default branches. The QEMU pin records the fork revision selected at project creation. LFS archive rows use the upstream MD5 value for download integrity. The additional Perl-cross build helper uses its pinned release SHA-256; archive fetch and cache checks use the algorithm declared in each package source manifest. Patch files maintained here belong under `recipes/<package>/patches/`. Each directory declares application order in its `series` file, with one patch filename per line. Blank lines and lines beginning with # are ignored. The build validates missing files, duplicates and unlisted patches before applying the series.

Package recipes publish a complete stage and a separate production selection.
The [package rules](recipes.md) describe per-package ownership, runtime dependencies
and conflict checks. `recipes/base-files/rootfs.list` defines the system skeleton, and
`images/standard/packages.list` selects the image packages. Assembly publishes the
production tree and its manifest/device metadata as one generation. The packager
reads that generation under the build lock and emits device nodes using the
kernel's host `gen_init_cpio` tool, built by the Linux recipe's helper in a
private packaging directory independently of the kernel build. Private development fixtures use separate
staging trees and images.

### Parser generators and file identification

Bison installs its parser generator, yacc wrapper, liby.a, skeletons and manuals,
with target M4 and Gettext catalogs. A guest-generated parser passed compilation
and execution checks.

Flex uses the upstream cross-build bootstrap option and a declaration fix for
its allocator replacements; it installs the scanner generators, FlexLexer.h
and shared libfl, with target M4 and Gettext catalogs. A guest-generated scanner
passed compilation, libfl linking and tokenization checks.

File uses a private native build of the same version to compile magic.mgc.
The target libmagic supports Zlib, Bzip2, Xz and Zstd. Guest checks identified
an archived/extracted MMIX ELF and its MIME type.

All three packages are selected by the standard image.
