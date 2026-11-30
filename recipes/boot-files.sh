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

if [[ -n ${ROOT_PASSWORD_HASH_FILE:-} ]]; then
    python3 - "$ROOT_PASSWORD_HASH_FILE" "$work/stage/etc/shadow" <<'PYHASH'
from pathlib import Path
import re
import sys
import time

source, shadow = map(Path, sys.argv[1:])
value = source.read_text().removesuffix("\n")
if not re.fullmatch(r"\$6\$(?:rounds=[0-9]+\$)?[./A-Za-z0-9]{1,16}\$[./A-Za-z0-9]{86}", value):
    raise SystemExit("Expected one SHA-512 crypt hash in ROOT_PASSWORD_HASH_FILE")
rows = shadow.read_text().splitlines()
roots = [i for i, row in enumerate(rows) if row.startswith("root:")]
if len(roots) != 1:
    raise SystemExit("Expected one root account in the shadow template")
fields = rows[roots[0]].split(":")
fields[1] = value
# Provisioning a password starts its age; zero would force an immediate change.
fields[2] = str(int(time.time()) // 86400)
rows[roots[0]] = ":".join(fields)
shadow.write_text("\n".join(rows) + "\n")
PYHASH
fi

install -m 0644 "$project_root/rootfs-overlay/usr/lib/os-release" "$work/stage/usr/lib/os-release"
install -m 0644 "$project_root/rootfs-overlay/usr/lib/tmpfiles.d/boot.conf" "$work/stage/usr/lib/tmpfiles.d/boot.conf"

for path in usr/lib/systemd/system.conf.d/50-mmix-timeouts.conf \
    usr/lib/udev/udev.conf.d/50-mmix-timeouts.conf \
    usr/lib/systemd/system/systemd-sysctl.service.d/50-mmix-timeouts.conf \
    usr/lib/systemd/system/systemd-journal-flush.service.d/50-mmix-timeouts.conf \
    usr/lib/systemd/system/systemd-machine-id-commit.service.d/50-mmix-timeouts.conf \
    usr/lib/systemd/system/systemd-random-seed.service.d/50-mmix-timeouts.conf \
    usr/lib/systemd/system/systemd-journald.service.d/50-mmix-timeouts.conf \
    usr/lib/systemd/system/systemd-udevd.service.d/50-mmix-timeouts.conf; do
    install -D -m 0644 "$project_root/rootfs-overlay/$path" "$work/stage/$path"
done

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
