#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../scripts/lfs/gnu-package.sh"
mkdir -p "$BUILD_DIR/lfs"
work=$(mktemp -d "$BUILD_DIR/lfs/boot-files.XXXXXX")
mkdir -p "$work/stage"/{etc,usr/lib/tmpfiles.d}

# shellcheck disable=SC2154 # paths.sh initializes project_root through gnu-package.sh.
for name in passwd group hostname shells; do
    install -m 0644 "$project_root/rootfs-overlay/etc/$name" "$work/stage/etc/$name"
done
install -m 0600 "$project_root/rootfs-overlay/etc/shadow" "$work/stage/etc/shadow"
install -m 0644 "$project_root/rootfs-overlay/usr/lib/os-release" "$work/stage/usr/lib/os-release"
install -m 0644 "$project_root/rootfs-overlay/usr/lib/tmpfiles.d/boot.conf" "$work/stage/usr/lib/tmpfiles.d/boot.conf"
# Empty machine-id requests initialization by PID 1 on the guest's first boot.
: > "$work/stage/etc/machine-id"
: > "$work/stage/etc/fstab"

sysroot="$LLVM_PREFIX/sysroots/mmix-unknown-linux"
install -m 0755 "$sysroot/lib/ld-llvm-mmix.so.1" "$work/stage/usr/lib/ld-llvm-mmix.so.1"
for library in libc.so.1 libc++abi.so.1 libunwind.so.1; do
    install -m 0755 "$(realpath -e "$sysroot/usr/lib/$library")" "$work/stage/usr/lib/$library"
done

# shellcheck disable=SC2034 # publish_package reads the stage name.
package=boot-files
publish_package
