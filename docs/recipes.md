# Package builds and rootfs selection

Each package lives in `recipes/<name>/`. GNU Make discovers its `build.sh`
and reads its `package.mk`; adding a package does not require editing the
root Makefile. Source pins live in `recipes/<name>/sources.tsv` and adaptations
in `recipes/<name>/patches/`. The upstream LFS baseline and replacement/exclusion records remain
in `manifests/`. Host-executed tools use the `host-` prefix, including
`host-llvm` (the cross SDK) and `host-qemu`. Their build targets use the same
names as their recipe directories. They do not provide production rootfs content.

## Build implementation layout

`scripts/commands/` contains the workflows called by GNU Make: source fetching,
rootfs assembly, image publication, QEMU launch and instance management.
`scripts/lib/` contains sourced Bash helpers; `scripts/lib/python/mmix_lfs/`
contains importable Python modules. `scripts/tools/` contains internal commands
called by workflows and recipes, and `scripts/make/` contains shared Make rules.
Package-specific helpers remain in `recipes/<name>/` and image definitions in
`images/<name>/`.

Python tools that use shared modules import `_bootstrap` from their own directory
before importing `mmix_lfs`. This locates the project library relative to the
tool, without installing it or exporting `PYTHONPATH` to package builds. Boot
metadata and disk-layout commands have thin entry points in `scripts/tools/`;
their reusable modules contain no command dispatch. Loading Bash libraries only
defines helpers; it does not change cwd or exported settings, create directories
or acquire locks.

Recipes load `scripts/lib/package.sh` and call `package_begin <recipe-name>`
before using workspace paths or preparing sources. This resolves the workspace,
changes to the project root and acquires the package and lifecycle reader locks.
The recipe identity selects dependency metadata and locks; the source owner and
published package name can differ. A second `package_begin` in the same shell
is an error. It exits successfully when a completed publication can be reused.
Standalone host/kernel recipes use `workspace_begin` and their
explicit package lock; image/instance workflows use `image_begin`, which also
validates image and boot settings. Call initialization before changing directory
so relative library paths remain valid. Relative directory overrides are resolved
against the project root. Package-only Make commands do not load image settings.

| Library | Contract |
| --- | --- |
| `paths.sh` | `resolve_paths` sets path variables; `workspace_begin` also creates temporary storage, exports TMPDIR and changes cwd; `image_begin` adds image validation and paths. |
| `package.sh` | Composes neutral helpers; `package_begin` checks completion under the package lock and initializes build/lifecycle state when work is needed. |
| `package-sources.sh` | `cached_archive` verifies and prints a cache path; `unpack_package` sets `package` and `work` and extracts sources; `prepare_package` also applies local patches. |
| `package-storage.sh` | `publish_package` consumes `package` and `work/stage`, creates production metadata and publishes atomically; retirement protects active readers. |
| `patches.sh` | Validates and applies the selected local patch series to a supplied source directory. |
| `locks.sh` | Acquires named package or existing-directory locks and releases descriptors. |
| `target-build.sh` | Translates TARGET_OPTIMIZATION/TARGET_DEBUG into flags and Meson/CMake options. |
| `target-environment.sh` | Requires initialized package identity and `work`; prepares the declared private sysroot, exports target tool settings and changes to `work/obj`. |
| `autotools.sh` | `configure_autotools` runs the existing shared-library Autoconf profile after target environment setup. |
| `python-package.sh` | Selects the native wheel builder into `python`, creates `work/wheels`, and builds/installs offline into `work/stage`. |

Recipes load target and build-system helpers only when used. Native helpers,
SDK, kernel and target LLVM builds retain their own build policies. Upstream
patches specific to a package are applied in that recipe: Coreutils calls
`unpack_package`, applies its upstream i18n patch, then applies its local series.

## Workspace layout

`WORK_DIR` defaults to `$(CURDIR)/work`. Make and direct script invocations use
these same defaults:

| Location | Contents |
| --- | --- |
| `WORK_DIR/downloads` | Shared archives, Git caches and per-entry locks |
| `WORK_DIR/sources` | Private LLVM, Linux and QEMU Git checkouts |
| `WORK_DIR/build/packages/<package>` | Host and target package builds, stages and metadata |
| `WORK_DIR/build/images/<image>` | Production rootfs generations |
| `WORK_DIR/host` | Installed host tools and cross SDKs |
| `WORK_DIR/out/<image>` | Published kernel and image formats |
| `WORK_DIR/instances/<instance>` | Persistent guest snapshots and writable disks |
| `WORK_DIR/tmp` | Temporary host files |

`BUILD_DIR`, `OUT_DIR`, `DOWNLOADS_DIR`, `INSTANCE_DIR` and `TMP_DIR` override their
respective locations. The `packages` and `images` subdirectories follow
BUILD_DIR. Git checkouts and tool installations always derive from WORK_DIR;
there are no SOURCES_DIR or INSTALL_DIR settings. External inputs remain
selectable with LLVM_PREFIX, QEMU_PREFIX and LINUX_SOURCE.

Each package retains its own extracted source, objects, installation stage and
metadata, with the existing publication and retirement rules. Only Git checkouts
live in the top-level sources directory. Installed tools are separate from
package stages and final guest artifacts. Deleting WORK_DIR also deletes any
cache and instances kept there; it is not an ordinary build-clean operation.

Existing top-level build, downloads, tmp and out directories are not moved,
rewritten or adopted automatically. They remain ignored for an explicit later
migration. Configured build trees can contain absolute paths, so moving them is
not sufficient to preserve incremental builds. Migration must handle those trees
separately from relocatable installations, cached inputs and published images.

The former `WORK_DIR/install` and `BUILD_DIR/tools` locations are not migrated
or removed automatically. Initialize new build directories after this layout
change: LLVM state, CMake and Meson caches record absolute paths. Old installed
SDKs or QEMU remain selectable through explicit LLVM_PREFIX or QEMU_PREFIX.
A legacy llvm-tools publication symlink must be preserved elsewhere before
rebuilding into its new persistent package directory.

## Sources

A package's `sources.tsv` is the authoritative input for its source archives,
upstream patches, separate documentation and dedicated build helpers. The tab-
separated header is `name`, `kind`, `version`, `url`, `algorithm`, `digest`,
`revision`. Use `-` for an inapplicable field; do not leave fields empty.

Downloaded-file entries (including upstream patches) use `kind=archive`,
an explicit version, `algorithm=md5` or
`algorithm=sha256`, its lowercase hexadecimal digest, and `revision=-`.
Git entries use `kind=git`, a full 40-character pinned commit in `revision`,
and `algorithm=-` / `digest=-`. Their version may be `-` when no release is
selected. Git branches are not substituted for pinned commits. URLs identify
the upstream HTTP(S) resource without query strings or fragments.

Source names are unique across all package manifests.
An independent dependency owns its own pin. A helper used only by a recipe
belongs to that recipe: Perl owns Perl-cross, and Systemd owns its separate
manual archive. Native helpers reuse the target package pins for Gperf, Jinja2,
MarkupSafe and Meson. Host Python build backends have their own helper manifest.
Shared build variants such as util-linux-bootstrap reuse the original
package's manifest rather than duplicating source pins.

`prepare_package NAME` reads the archive named NAME from that package's manifest.
Optional second and third arguments select the source name and owning package,
as in `prepare_package host-systemd-tools gperf gperf`. Additional inputs are read explicitly
with `cached_archive OWNER SOURCE`, for example `cached_archive perl perl-cross`.
Lookups do not fall back to another package or the upstream baseline.

`make fetch` validates every manifest before updating caches or working trees,
then discovers all `recipes/*/sources.tsv` automatically. The shared archive
cache remains keyed by digest and filename; Git caches remain keyed by upstream
URL, with pinned refs and per-entry locks. No cache migration is needed.
`python3 scripts/tools/sources.py list` provides a validated, normalized view without fetching.

Linux uses the normal `make linux` package target and declares the independent
`make linux-headers` target in its `package.mk`. It publishes a boot artifact
rather than rootfs files, as described below. The host SDK and QEMU use the
same source manifest format in `recipes/host-llvm/` and `recipes/host-qemu/`.
Their source names remain `llvm` and `qemu`, preserving the private checkout
paths under `WORK_DIR/sources`. Host SDK state lives in
`BUILD_DIR/packages/host-llvm`, and QEMU builds in
`BUILD_DIR/packages/host-qemu`. Their installations are `WORK_DIR/host/llvm`
(a link to the managed SDK) and `WORK_DIR/host/qemu`. `make tools`
aggregates `make host-llvm` and `make host-qemu`. Target package builds consume
the configured SDK; they do not implicitly rebuild it through a Make dependency.
The LFS baseline, replacement map and exclusion list are reference records, not build-input
fallbacks; differences such as MMIX Git forks and extra helpers are explicit.

The QEMU build requires host development files for GTK 3 and VTE.
Use `pkg-config --modversion gtk+-3.0 vte-2.91` to check both dependencies.
The default launcher still uses the serial console on standard input and output.

QEMU declares `host-python-build-tools` as a native dependency and explicitly
uses its Python interpreter. Upstream creates its own build venv, inheriting
Setuptools and Wheel from that retained helper generation. Its bundled
wheels supply the remaining required Python tooling with downloads disabled;
the recipe does not require a manually prepared Python environment. Pip caches
stay under `TMP_DIR`.

The target `llvm-tools` and `clang` recipes share the LLVM pin in
`recipes/host-llvm/sources.tsv` with the host SDK. The upstream
`build-linux-native-tools.py` owns the persistent build in
`BUILD_DIR/packages/llvm-tools/build` and publishes its target installation to
`BUILD_DIR/packages/llvm-tools/provider`. Subsequent invocations use incremental
mode and discard the replaced provider installation. The package selects its
production stage into a separate generation under `llvm-tools/`; an atomic
`stage` link publishes that generation. Production metadata and matching Clang
inputs refer through the same link, while consumers pin the selected generation.
Superseded generations are retired through the shared package reader lock;
`build/`, `provider/` and `sdk/` remain stable across publications.
LLVM uses upstream Release/assertion settings independently of
`TARGET_OPTIMIZATION` and `TARGET_DEBUG`. Neither recipe rebuilds or modifies the
selected SDK. SDKs outside `WORK_DIR/host` are copied to the private
`BUILD_DIR/packages/llvm-tools/sdk` before invoking the upstream driver, which
requires a lock beside its SDK. This keeps external inputs read-only.

`llvm-tools` stages the selected binary utilities and snapshots matching Clang
inputs under its exclusive package lock. `clang` reads those inputs under a
shared `llvm-tools` package lock and publishes them into its own
stage. These snapshots remain independent of later upstream publications. The
upstream installation and its ownership manifest are build inputs, not a rootfs.

`system-runtime` owns runtime SONAMEs and the loader. `system-devel` owns headers,
startup objects, static libraries, linker names and compiler-rt inputs. Linux
continues to generate UAPI through `linux-headers`; the development recipe uses
that export in preference to the SDK's UAPI snapshot. Clang owns its builtin
resource headers. The virtual `development` package groups the compiler,
linker/tools, development files and existing build utilities.

## Build and runtime dependencies

### Completed builds and explicit rebuilds

Every discovered recipe automatically has `<package>` and `<package>-rebuild`
targets. The normal target checks its declared dependencies, then skips the
recipe when its `.built` marker, stage directory and publication metadata exist.
`make e2fsprogs-rebuild` runs that recipe again while checking its dependencies
normally. Normal and rebuild goals for the same package share one Make node,
including parallel invocations; neither force state nor a second execution is
propagated to dependencies. Select additional `-rebuild` goals explicitly when
dependent packages also need rebuilding. Auxiliary commands such as
`linux-headers` are not package recipes and do not acquire automatic rebuild
aliases or completion markers.

There is no input fingerprint or timestamp-based invalidation. Source pins,
patches, recipe scripts, SDKs, build configuration (including local password
hashes), selection rules and dependency changes require explicit rebuilds of
affected packages. For example, `make base-files-rebuild image` refreshes local
account settings and then packages the image. Checks detect missing publication
directories and metadata, not edits or deletion of individual staged files.
Existing outputs without markers are built once before they can be skipped.

The marker lives beside `stage/` in the published generation, outside target
filesystem content. SDK, QEMU and Linux keep theirs in their persistent package
build directory and check their installed tools or published kernel as well.
External LLVM SDKs remain read-only inputs and are validated on each invocation.
`-rebuild` reruns the recipe; it does not delete upstream incremental build state.

`package_build_begin` checks and invalidates the marker under the exclusive
package lock; `package_build_complete` writes it only after successful publication.
The common `publish_package` does this automatically. Special SDK, kernel and
LLVM-tool publication paths call the same functions explicitly. A failed rebuild
leaves no reusable success marker, so a subsequent normal invocation retries.
Generation-based recipes retain their previous publication until a new one is
successfully published. Concurrent normal invocations wait
and reuse the completed result; the SDK retains its existing nonblocking lock.
Direct `bash recipes/<package>/build.sh` calls perform the same completion check.

### Dependency declarations

`build.sh` follows the package's upstream build system. Recipes producing rootfs
content install the complete upstream result into a private `stage/`, use the
shared package helpers and finish with `publish_package`, which creates the
production selection before publishing the build directory.
Build outputs, generators and tests must not be installed from `scratch/`.

The common package helper holds a per-package build lock and a shared lock on
`BUILD_DIR/packages/.package-lifecycle.lock` while reading dependencies. Rootfs
assembly takes the same shared lock. Different packages can build concurrently.
One-off readers of package stages must also hold that shared lock.

Package locks use `scripts/lib/locks.sh` and live under
`BUILD_DIR/packages/.package-locks/<package>`. The common package helper acquires
the recipe's exclusive lock through `package_begin`, including when `build.sh`
runs directly. Recipes using only `paths.sh` acquire their lock explicitly with
`package_lock descriptor name [shared|exclusive] [wait|nonblock]`. Defaults are
exclusive access and waiting; the host SDK recipe fails immediately if busy.
Linux and `linux-headers` use separate locks for their separate output trees.
Image kernel readers use the same `linux` lock in shared mode.

Use `directory_lock descriptor path` for an existing shared build directory,
as Systemd does for its pinned configured tree. `release_build_lock descriptor`
closes an early-release descriptor; otherwise process exit releases it.
Descriptors are inherited by children. Lock files remain in place after use;
unlinking a lock could let two processes lock different inodes for one resource.
Upstream SDK locks remain upstream-owned and separate from package locks.

Acquire the recipe's own package lock before its lifecycle reader lock, then
any additional resource lock. Cross-package locks follow the dependency
direction (currently Clang to LLVM tools); a provider must not lock its consumers.
Do not acquire the same package lock twice or upgrade a shared lock in place.
Cleanup's lifecycle-exclusive attempt remains nonblocking. Download, image,
instance and lifecycle locks retain their separate scopes. Stop old build and
image-reader processes before adopting a changed lock namespace.

After successful publication, `publish_package` queues only the exact directory
replaced by the package link. It closes its shared-lock descriptor and attempts
exclusive access without waiting; remaining readers or child processes defer
cleanup until a later successful publication. Cleanup removes queued directories
that are no longer current publications. Errors leave the published package
intact and the queue available for retry.

Failed build directories are retained. Native `host-*` helper generations and
`systemd-prereqs` generations are explicitly retained because configured builds
can keep their paths. Persistent Linux/UAPI and LLVM build directories are not
handled by this queue. There is no supervisor, build-state registry, reference
graph or public cleanup target. Legacy directories are not discovered by a
pattern scan; historical cleanup remains a separate audited operation.

`package.mk` declares target build inputs, native build helpers and runtime
dependencies separately. Shared Make rules turn both build lists into
prerequisites. For example:

```make
PACKAGE_BUILD_DEPS_perl := gdbm libxcrypt zlib bzip2

ROOTFS_RUNTIME_perl := gdbm libxcrypt zlib bzip2
```

The lists need not match: GDBM builds its tools with Readline, but its selected
shared library does not require those tools. Host helpers and bootstrap packages
have no production selection and are not runtime dependencies.

### Private dependency views

Recipes enable the common dependency environment with
`PACKAGE_SYSROOT_<name> := yes` and call `target_environment` from
`scripts/lib/target-environment.sh`. Grep, Python, Util-linux and Systemd's
configuration recipe use this interface. Other recipes retain their existing
build flags while they are migrated.

Each opted-in build owns `sysroot/` and `native/` beside `src/`, `obj/` and
`stage/`. The target view copies the selected SDK and the transitive
`PACKAGE_BUILD_DEPS_<name>` closure. It exports dependency headers, libraries,
pkg-config and CMake metadata; libtool `.la` files are excluded because they can
embed paths to other builds. `PACKAGE_SYSROOT_EXTRA_<name>` adds relative stage
paths when needed. Dependency binaries are never added to the host PATH.
Runtime dependencies do not participate in this traversal.

`PACKAGE_HOST_DEPS_<name>` selects native helper stages, including their native
helper dependencies, into a separate view. Only that view's executable directories
are added to PATH. Existing system build tools remain host prerequisites.
Dependency stages and the SDK are read-only inputs; snapshots are made while
holding the existing package reader lock. There is no shared writable sysroot.

The common environment supplies compiler wrappers with an explicit target
sysroot, isolated pkg-config paths, and link-time dependency search paths.
The wrappers bypass Clang's default SDK sysroot configuration. Generated
`mmix.ini` and `mmix.cmake` files support Meson and CMake; use
`target_environment meson` or `target_environment cmake` and pass the appropriate file to the build
system. CMake searches target headers, libraries and packages in the sysroot,
and searches programs on the host. Optimization remains governed by
`target-build.sh`.

Different providers may share identical files. Conflicting files fail with their
path and provider names. Exceptional replacements must be declared:
`PACKAGE_SYSROOT_SDK_OVERRIDES_gettext := usr/include/libintl.h` selects GNU
Gettext's header over the SDK header, while
`PACKAGE_SYSROOT_REPLACES_util-linux := util-linux-bootstrap` omits the bootstrap
provider when both occur in a consumer's closure. This does not remove Make
prerequisites or modify either input stage. Absolute target symlinks become
relative links inside the view; references outside it are rejected. Links to
runtime configuration outside the development selection may remain unresolved.

`dependency-inputs.json` records the selected SDK, resolved stages, dependency
lists and file providers. A failed assembly remains in its private build directory
for inspection and is never published. Only the consumer's own `stage/` is
eligible for production selection; dependency views do not enter the rootfs.
Installed development metadata must translate private compiler and sysroot paths
to their guest equivalents, as Python's finalizer does.

Python wheel recipes use `host-python-build-tools`, a private Python 3.14 venv
with pinned Setuptools and Flit-core, bootstrapped from Python's bundled pip.
Builds disable dependency resolution and network access through pip. Target
extensions use staged Python headers and sysconfig with the selected SDK;
entry points and bytecode paths are relocated to `/usr`. `host-meson` provides
a separate native Meson installation using the same source pin as the guest
package. Existing native system dependencies remain documented separately.

`images/$(IMAGE)/packages.list` names the explicitly selected image packages, one
per line. Blank lines and `#` comments are allowed. Make expands their runtime
closure, including cycles, independently of the build graph. `make rootfs-packages`
prints the resulting list. Declare script, service and dynamically loaded module
dependencies explicitly; the ELF audit checks library closure but cannot discover
all runtime dependencies.

Package-specific auxiliary commands are registered in `package.mk` with
`PACKAGE_EXTRA_TARGETS += <target>`, alongside their rules. The root Makefile
includes them in help and `.PHONY` automatically. Extra target names must be
unique across packages and cannot overlap project commands or main package
targets. Adding an auxiliary command does not require editing the root Makefile.

## Patches

Local patches belong to `recipes/<name>/patches/`. Its `series` file determines
application order; blank lines and lines starting with `#` are ignored. The
shared helper validates missing, duplicate and unlisted patches before applying
the series. `prepare_package` applies the package's series automatically.

A build helper's patches live in a named subdirectory of its consuming package.
For example, Perl overlays the pinned Perl-cross source and then calls:

```bash
apply_package_patches perl "$work/src" perl-cross
```

This selects `recipes/perl/patches/perl-cross/series` independently of Perl's own
series. An explicitly named component must exist. Subdirectories are not applied
recursively. A package without a patch directory needs no empty series file.
Downloaded upstream patches remain pinned in the source manifest and stored in
the shared download cache; they are not copied into the recipe directory.

## Kernel and boot artifacts

The Linux recipe uses read-only `LINUX_SOURCE`, the selected SDK and Kbuild's
separate output directory. `make linux` merges `recipes/linux/config/*.config`, checks
the resolved configuration, builds the MMIX kernel and atomically publishes
`$(BUILD_DIR)/packages/linux/boot/vmlinux`. This validated kernel is the shared
input for image packaging. Its internal object directory remains
`$(BUILD_DIR)/packages/linux` for incremental builds. Concurrent kernel builds in the
same workspace are serialized. There is no `kernel` alias.

Kernel compilation keeps its own flags and configuration; userspace optimization
and libc options do not apply. The recipe does not invoke the SDK build. The SDK
builder can consume Linux source without requiring a compiled kernel, avoiding
a build dependency cycle.

`make linux-headers` only exports UAPI headers into `$(BUILD_DIR)/packages/uapi/usr`,
using a separate Kbuild output directory and lock. It requires no target SDK or
kernel build and does not replace the SDK builder's own header export.

The Linux package has no `rootfs.list` and is not selected by the rootfs runtime
closure. In GRUB mode, image assembly snapshots `IMAGE_KERNEL` under the
kernel publication lock into `/boot/vmlinux-<sha256>`, with a `vmlinux` link.
`IMAGE_KERNEL` defaults to the shared published Linux kernel; an image recipe
can select another kernel input. Its `IMAGE_GRUB_CONFIG` template uses
`@KERNEL@` for that snapshot's guest path. The standard template is
`images/standard/grub.cfg.in`. The GRUB module directory is linked from
`/boot/grub` to `/usr/lib/grub`. These files belong to the image, not a package.
Direct boot consumes the external `vmlinux`; GRUB boot reads the disk copy.
Optional initramfs packaging calls `recipes/linux/build-initramfs-tool.sh` to compile the kernel's host
`gen_init_cpio` utility into its private temporary directory; it neither reads
mutable Kbuild outputs nor triggers a kernel build. It snapshots the validated
kernel under the kernel build lock for direct boot; GRUB publication snapshots
the kernel from the selected production tree. Image assembly in GRUB mode depends
on Linux; each image owns its kernel snapshot and menu. Rebuilding the kernel alone does not
change any previously published image.

## Production rules

`rootfs.list` selects only from this package's `stage/`. Paths are relative to
the guest root and file sources are relative to the package stage. Rules are
whitespace-delimited; blank lines and lines starting with `#` are ignored.

| Rule | Meaning |
| --- | --- |
| `file PATH MODE [SOURCE]` | Copy a regular staged file; source defaults to PATH. |
| `link PATH 0777 TARGET` | Create a relative guest symlink. |
| `dir PATH MODE` | Declare a directory, including an empty or specially permissioned one. |
| `char PATH MODE MAJOR:MINOR` | Declare device metadata for initramfs generation. |
| `tree PATH` | Select an installed directory tree without traversing symlinks. |
| `exclude PATH` | Exclude that path and its descendants from tree selection. |
| `mode PATH MODE` | Override a selected file or directory's mode. |

Modes use four octal digits. Trees normalize directories to 0755, executable
files to 0755 and other regular files to 0644; links retain their relative
targets. Explicit mode overrides are required for setuid and private files.
Use narrow trees such as `usr/bin`, `usr/share/locale` or a package module
directory, rather than selecting the entire stage. New upstream files in these
trees become production outputs and must be reviewed during package upgrades.

Exclusions apply to trees regardless of line order. Explicit entries may
reinclude individual files, for example a shared library inside an excluded
header directory. Conflicting explicit and tree declarations are rejected;
use `mode` for permission changes. Ordinary parent directories are inferred.
Source traversal through symlinks and `..` paths is rejected.

Packages without `rootfs.list` export no rootfs payload. Selecting one for
an image is an error. System runtime libraries belong to `system-runtime`;
accounts, boot integration, system-level directories, layout links and console
device metadata belong to `base-files`. Package-owned empty directories belong
to the package's rules. Project-owned system configuration templates live in
`recipes/base-files/files/` and are explicitly installed into the `base-files`
stage. This package owns the system's default account and boot policies,
including configuration consumed by other packages.

## Generated outputs and assembly

A published package build contains:

```text
stage/                    complete upstream installation
rootfs/                   selected production files
rootfs-manifest.tsv       expanded paths, modes, ownership, sources and hashes
rootfs-selection.json     digest of the selection rules
```

Generated manifests use a TSV header and JSON-encoded cells to preserve field
values unambiguously. Changing a package's rules requires rebuilding its
selection through the package recipe; assembly rejects stale selections.
Published package outputs are treated as immutable.

Assembly validates declarations across all selected packages before copying
files. Shared directories may merge; explicit modes must agree. Duplicate files
or links are errors even when their contents match. A directory cannot be replaced
by a link or file, and installation paths cannot traverse layout links such as
`bin -> usr/bin`. Packages should install to canonical paths such as `usr/bin`.
Links are checked after all packages have been combined, followed by the shell,
init and ELF dependency checks. The procfs `etc/mtab` link is the explicit exception
to build-time link resolution. Development `.o` files must be non-executable MMIX
relocatable objects under `usr/lib`. Static archives there must be self-contained;
every object member is checked for MMIX identity, and thin archives are rejected.

Shared image rules live in `images/images.mk`, included by the top-level
Makefile. They provide recipe discovery, runtime dependency expansion, validation
and the `rootfs`, `rootfs-packages`, `image` and `run` targets.

Image recipes live under `images/<name>/`. Their `image.mk` declares
`IMAGE_PACKAGES` (the package list), using a project-relative path. The selected
packages provide the entire filesystem layout; assembly injects no separate
base rules. `IMAGE` defaults to `standard`. Adding a recipe requires
no changes to the top-level Makefile. Package builds are shared; variants with
different account or service policies need separate configuration packages or
isolated package builds, rather than overwriting another package's files.

Image package lists can combine functional virtual packages and individual
packages. A functional group has an empty stage and `rootfs.list`; its
`ROOTFS_RUNTIME_<name>` declares the included packages. It owns no files and
introduces no source downloads. Package-specific build and runtime dependencies
remain in the actual package recipes.

| Group | Selection purpose |
| --- | --- |
| `base-system` | Base files, runtime, shell, text/file utilities, login, Systemd, D-Bus, archives and time zones |
| `system-admin` | Filesystem, process, capability, module and console administration |
| `network-tools` | IPRoute2 and Inetutils |
| `development` | Native Clang/LLVM, system development files and basic build tools |
| `build-tools` | Extended build systems, generators, scripting languages and Python packaging tools |
| `documentation` | Manual/Info readers, formatting tools and separate documentation packages |

`standard` combines these groups with Bc, MPC and Vim. A variant can select a
subset of groups and add individual packages in its own `packages.list`. Shared
libraries normally enter through consumer runtime dependencies. Groups may
overlap; dependency expansion deduplicates package names. Use
`make rootfs-packages IMAGE=<name>` to inspect the complete selection.

Groups are additive selectors, not exclusion boundaries: runtime dependencies
can pull in packages from other groups. For example, the full Gettext package
requires build tools. Removing `documentation` also does not remove manuals
owned by other packages, and groups do not change Systemd's internal service
selection. Those changes require separate package content/profile work. The
empty group recipes themselves have no compilation prerequisites; image assembly
builds their expanded package closure.

Each successful assembly creates a `.rootfs-generation.*/` directory under
`$(BUILD_DIR)/images/$(IMAGE)/`, containing `tree/`, `manifest.tsv` and
`devices.tsv`. An atomic exchange publishes `rootfs` beside these generations
as a link to the selected tree. After publication succeeds, older generation
directories for that image are removed under the exclusive build lock. Only the
current generation is retained; a failed assembly preserves the previous tree.
Legacy outputs in `$(BUILD_DIR)/rootfs` are not migrated or modified.

For the rootfs archive, the packager holds the selected image's build lock and
reads only its production tree and the device metadata beside it. Source rules are not reread during packaging;
metadata and payload always come from the same generation. Development fixtures
must use a separate build directory and generation, never the production tree.

Each `$(OUT_DIR)/$(IMAGE)/` directory owns a complete kernel and image set.
`IMAGE_FORMATS` selects `initramfs` (`rootfs.cpio.gz`), `ext4` (`rootfs.ext4` and GPT `disk.img`),
or both; the default is `ext4`. GRUB mode requires an ext4 image. Image assembly
snapshots its selected kernel into a content-addressed `/boot` filename and
renders its GRUB menu in the same private generation. Generated entries are
recorded as `@image` in the rootfs manifest and pass the same collision, link
and ELF checks as package content. Packaging copies that exact kernel (using
reflink when available), reads the GRUB core from the locked production tree,
generates all requested formats privately on the output filesystem, then atomically exchanges the complete directory. A failed build
preserves the previous set; the replaced directory is removed after success.
The kernel is a regular file, not a link to mutable shared build output.

Publication and disposable `make run` coordinate through a per-image lock under
`$(OUT_DIR)/.image-locks/`. The launcher holds a shared lock until QEMU exits,
so replacing that image waits for active runs. Different images have separate
locks and outputs. The launcher reads its artifacts from the selected image
directory. Legacy `$(OUT_DIR)/vmlinux` is neither used nor updated; existing
archive-only image directories acquire their kernel on the next `make image`.

The `tzdata` data recipe requires a native `zic` on the build host. It records
that tool's version and produces the architecture-independent TZif database,
including the normal, `posix` and `right` trees. It does not install the host
compiler into the target system.

## Disk images and instances

`make image IMAGE_FORMATS="initramfs ext4"` produces both formats from one
production rootfs generation and kernel snapshot. Each publication replaces the
complete output set: requesting only `ext4` removes an older initramfs output,
and requesting only `initramfs` with `BOOT_MODE=direct` removes an older disk output. Request both to
retain both. Failed packaging preserves the previous complete set.

`rootfs.ext4` remains a standalone filesystem image. `disk.img` wraps that
filesystem in GPT with a protective MBR and primary and backup tables. GRUB
images place a 64 MiB FAT32 EFI System Partition (ESP) at 1 MiB as partition 1,
followed by the ext4 root filesystem at 65 MiB as partition 2. Both use QEMU's
`raw` format; launchers attach `disk.img`, not the standalone filesystem. `DISK_SIZE_MIB`
sets the total disk capacity (default 4096, minimum 130 for GRUB). The root
filesystem is 66 MiB smaller, reserving 64 MiB for the ESP and two MiB for
alignment and GPT metadata. Direct-boot ext4 images omit the ESP and retain the
66 MiB minimum and two MiB overhead.
Host E2fsprogs (`mke2fs`, `debugfs`, `e2fsck`), Util-linux (`sfdisk`), Dosfstools
(`mkfs.fat`, `fsck.fat`), Mtools (`mmd`, `mcopy`) and `dd` populate and verify
these artifacts without mounting or privileged operations. A filesystem that cannot
contain the payload fails publication. Production modes, links and device metadata
are applied; UID/GID are normalized to 0:0, as for the initramfs. Guest tmpfiles
rules establish runtime directories and the lfs user's home ownership. An empty
machine-id is initialized separately by each instance. The ext4 lost+found
directory is filesystem-generated content. The initial empty fstab is valid for
the kernel-mounted read/write root and Systemd's API filesystem mounts.

Disk, root-partition and ESP GUIDs are deterministic UUIDs derived from IMAGE and
remain stable across publications of that image. An instance preserves its
snapshot's GUIDs across restarts. Do not attach multiple copies of the same image
to one guest: their PARTUUID identities would be ambiguous. The kernel includes
GPT support. The standard GRUB menu adds `gpt` so Linux can discover the root
partition from a valid backup when the primary GPT is damaged; this does not
repair the disk. GRUB includes GPT and ext4 support in its core, maps the
firmware bootpath to its disk, and requires a unique /boot/grub/grub.cfg on that
disk. It does not depend on partition order. Legacy fw_cfg handoffs without
bootpath require exactly one disk.

Image assembly also installs a regular `/boot/grub/core.elf` from the selected
GRUB package. Packaging reads this file directly from the locked production
tree and copies it into the ESP at `/MMIX/GRUB/CORE.ELF`; no standalone
`grub.elf` is published. It checks the FAT filesystem and
reads the installed file back to verify its contents. The pinned MMIX firmware
can load this file directly from disk; the ESP is a native MMIX firmware boot
partition and does not imply UEFI support. Kernel images, GRUB modules and the
menu remain on ext4. The ESP is not automatically mounted inside the guest.
Launchers select the root disk with bootindex=0 and supply no external GRUB,
kernel, initramfs or kernel command line for firmware disk boot. The ESP is
assembled privately and published atomically with the rest of the image;
packaging never installs boot records onto a host disk.

`make instance-create INSTANCE=dev IMAGE=standard` snapshots the published
recovery kernel and raw disk into `$(INSTANCE_DIR)/dev/`, creates
`rootfs.qcow2` with a relative `base.raw` backing filename, and records artifact
hashes, the root partition UUID, `gpt-ext4` disk layout, `grub-ext4` boot mode
and `firmware-disk` boot method in version 4 `instance.json`. The GRUB core is
inside the disk; new disk-boot instances do not copy an external grub.elf.

Firmware belongs to the QEMU installation selected by `QEMU_PREFIX`. GRUB
launches omit `-bios`, allowing QEMU to find its default `mmix-virt.bin`.
Image publication and instance creation do not copy or hash firmware. Updating
that QEMU installation can therefore change the firmware used by existing
images and instances. Any previously copied `firmware.bin` or recorded firmware
hash is unused and is not automatically removed. Direct recovery boot retains
`-bios none`.

Image `boot.json` version 3 explicitly records the boot method and ESP identity.
Only version 3 image metadata and version 4 instance metadata are accepted.
Direct-boot GPT instances also use version 4, with `boot_method=direct`.
Older or missing image metadata requires rebuilding the image; older instances
must be recreated after preserving any guest data. Existing publications and
instances are never automatically migrated or deleted. Explicit direct boot
remains available for recovery with current metadata. A failed firmware disk
boot never falls back to an external core or kernel.

The snapshots are read-only regular files copied with reflink when supported.
Creation is atomic, refuses an existing instance and does not implicitly build an image. Build cleanup must
not delete INSTANCE_DIR. It defaults to `$(WORK_DIR)/instances`, outside BUILD_DIR.
Set INSTANCE_DIR outside WORK_DIR when guest data must outlive that workspace.

`make run INSTANCE=dev` validates the snapshots and backing file, locks that
instance exclusively, and starts its captured boot chain. GRUB reads
`/boot/grub/grub.cfg` and the selected kernel from the instance disk, with
`root=PARTUUID=<uuid> rw rootwait gpt` and no initramfs. Required block, filesystem and
devtmpfs drivers are built into the kernel; `/sbin/init` selects Systemd. IMAGE
is used at creation, not to refresh artifacts on later runs. With no INSTANCE,
`make run` boots the published disk with QEMU's disposable snapshot layer;
writes are discarded at exit and the publication is not modified. Different instances can run independently;
create/run/remove on a busy instance fail immediately. Locks live outside the
removable directories under `INSTANCE_DIR/.locks/`.

Guest writes, including password and configuration changes, belong to the qcow2
layer. Never modify base.raw, rebase it onto a newly published image, or copy only
the overlay. A stopped instance can be moved as a complete directory; select its
new INSTANCE_DIR and INSTANCE to run it. `make instance-remove INSTANCE=dev`
requires an explicit valid name and deletes only that stopped managed instance.
There is no automatic upgrade or data migration; create a new instance to test
new builds. Removing an instance is irreversible.

From a root session, use `systemctl poweroff` to stop services, close the
filesystems and exit QEMU automatically. Use `systemctl reboot` to restart the
guest within the same QEMU process, retaining the instance's disk contents.
The image includes logind and its D-Bus activation files; the MMIX kernel uses
the virt machine's power controller for reset and shutdown. The instance lock
remains held across reboots and is released when QEMU exits. Existing instances
retain their creation-time recovery kernel and base; a rebuilt image does not
update an existing instance.
`make run INSTANCE=dev BOOT_MODE=direct` bypasses GRUB and uses the pinned
external kernel for recovery. Without INSTANCE, direct mode requires the
published initramfs. Guest edits to GRUB configuration or installed
kernels remain confined to that instance's overlay; image rebuilds do not
replace them. For guest kernel installation, atomic menu activation, serial
rollback and direct-kernel recovery, see [Updating an instance kernel](kernel-updates.md).
The workflow retains a known-good entry and matching modules; it does not
provide automatic whole-system upgrades. The current GRUB port requires at
least 512 MiB RAM.

QEMU launch resources are configurable with `QEMU_MEMORY` (default `4G`) and
`QEMU_CPUS` (default `4`) through Make arguments or `config/local.mk`. For example,
`make run INSTANCE=dev QEMU_CPUS=2` requests two virtual CPUs. These settings
apply to image and instance launches, including explicit direct recovery boot;
they do not change the image or instance snapshots. The guest kernel's
`CONFIG_NR_CPUS` must accommodate the requested CPU count. GRUB executes on
CPU 0 and hands all CPUs to Linux. Firmware-to-GRUB-to-Linux boot has been
validated with one, two and four CPUs. Existing instances retain their captured
GRUB; instances created before SMP support require `QEMU_CPUS=1` until their
boot artifacts are updated or the instances are recreated.
