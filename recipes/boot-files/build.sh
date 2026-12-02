#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/gnu-package.sh"
mkdir -p "$BUILD_DIR/lfs"
work=$(mktemp -d "$BUILD_DIR/lfs/boot-files.XXXXXX")
mkdir -p "$work/stage"/{etc,usr/lib/tmpfiles.d}

# shellcheck disable=SC2154 # paths.sh initializes project_root through gnu-package.sh.
for name in passwd group hostname shells; do
    install -m 0644 "$project_root/rootfs-overlay/etc/$name" "$work/stage/etc/$name"
done
install -m 0600 "$project_root/rootfs-overlay/etc/shadow" "$work/stage/etc/shadow"

install -m 0644 "$project_root/rootfs-overlay/etc/login.defs" "$work/stage/etc/login.defs"
install -D -m 0644 "$project_root/rootfs-overlay/etc/default/useradd" "$work/stage/etc/default/useradd"

# Group passwords start locked; membership remains in sync with the group template.
python3 - "$work/stage/etc/group" "$work/stage/etc/gshadow" <<'PYGROUP'
from pathlib import Path
import sys

source, target = map(Path, sys.argv[1:])
rows = [line.split(":") for line in source.read_text().splitlines()]
if any(len(row) != 4 for row in rows):
    raise SystemExit("Invalid group template")
target.write_text("".join(f"{name}:!::{members}\n" for name, _, _, members in rows))
target.chmod(0o600)
PYGROUP
: > "$work/stage/etc/subuid"
: > "$work/stage/etc/subgid"
chmod 0644 "$work/stage/etc/subuid" "$work/stage/etc/subgid"

for account in root lfs; do
    case "$account" in
        root) hash_file=${ROOT_PASSWORD_HASH_FILE:-} ;;
        lfs) hash_file=${USER_PASSWORD_HASH_FILE:-} ;;
    esac
    [[ -n $hash_file ]] || continue
    python3 - "$account" "$hash_file" "$work/stage/etc/shadow" <<'PYHASH'
from pathlib import Path
import re
import sys
import time

account = sys.argv[1]
source, shadow = map(Path, sys.argv[2:])
value = source.read_text().removesuffix("\n")
sha512 = r"\$6\$(?:rounds=[0-9]+\$)?[./A-Za-z0-9]{1,16}\$[./A-Za-z0-9]{86}"
yescrypt = r"\$y\$[./A-Za-z0-9]{1,32}\$[./A-Za-z0-9]{1,86}\$[./A-Za-z0-9]{43}"
if not re.fullmatch(sha512, value) and not re.fullmatch(yescrypt, value):
    raise SystemExit("Expected one yescrypt or SHA-512 crypt hash for " + account)
rows = shadow.read_text().splitlines()
matches = [i for i, row in enumerate(rows) if row.split(":", 1)[0] == account]
if len(matches) != 1:
    raise SystemExit("Expected one " + account + " account in the shadow template")
fields = rows[matches[0]].split(":")
fields[1] = value
# Provisioning a password starts its age; zero would force an immediate change.
fields[2] = str(int(time.time()) // 86400)
rows[matches[0]] = ":".join(fields)
shadow.write_text("\n".join(rows) + "\n")
PYHASH
done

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
