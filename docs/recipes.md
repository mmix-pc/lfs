# Package builds and rootfs selection

Each package lives in `recipes/<name>/`. GNU Make discovers its `build.sh`
and reads its `package.mk`; adding a package does not require editing the
root Makefile. Source pins remain in `manifests/` and adaptations in
`recipes/<name>/patches/`.

## Build and runtime dependencies

`build.sh` installs the complete upstream result into a private `stage/`.
Recipes use the shared package helpers and finish with `publish_package`, which
creates the production selection before publishing the build directory.
Build outputs, generators and tests must not be installed from `scratch/`.

`package.mk` declares ordinary Make prerequisites for compilation and a separate
`ROOTFS_RUNTIME_<name>` list for image dependencies. For example:

```make
perl: gdbm libxcrypt zlib bzip2

ROOTFS_RUNTIME_perl := gdbm libxcrypt zlib bzip2
```

The lists need not match: GDBM builds its tools with Readline, but its selected
shared library does not require those tools. Host helpers and bootstrap packages
have no production selection and are not runtime dependencies.

`manifests/rootfs-packages` names the explicitly selected image packages, one
per line. Blank lines and `#` comments are allowed. Make expands their runtime
closure, including cycles, independently of the build graph. `make rootfs-packages`
prints the resulting list. Declare script, service and dynamically loaded module
dependencies explicitly; the ELF audit checks library closure but cannot discover
all runtime dependencies.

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

Packages without `rootfs.list` export no production payload. Selecting one for
an image is an error. SDK libraries, accounts and boot integration belong to
`boot-files`; system-level directories, layout links and the console device
belong to `manifests/rootfs-base`. Package-owned empty directories belong to the
package's rules. Files from `rootfs-overlay/` are explicitly staged by their
owning build recipe.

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
to build-time link resolution.

Each successful assembly creates `$(BUILD_DIR)/.rootfs-generation.*/` containing
`tree/`, `manifest.tsv` and `devices.tsv`. An atomic exchange publishes
`$(BUILD_DIR)/rootfs` as a link to that tree. The first migration preserves an
existing directory as `previous-rootfs` inside the new generation. Older
package and rootfs generations are retained for local inspection.

The image packager holds the build lock and reads only that production tree
and the device metadata beside it. Source rules are not reread during packaging;
metadata and payload always come from the same generation. Development fixtures
must use a separate build directory and generation, never the production tree.
