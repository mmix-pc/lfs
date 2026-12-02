#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/gnu-package.sh"

configured=$(realpath -e "$BUILD_DIR/lfs/systemd-prereqs")
# Use the native tools selected when Meson configured this tree.
IFS= read -r host_bin < "$configured/host-bin"
export PATH="$host_bin:$PATH"

exec {lock}<"$configured"
flock --exclusive "$lock"
ninja -C "$configured/obj" -j "${JOBS:-4}" \
    systemd systemctl systemd-executor systemd-journald udevadm systemd-tmpfiles

# Build and install the enabled profile with upstream's install rules and symlinks.
meson compile -C "$configured/obj" -j "${JOBS:-4}"
work=$(mktemp -d "$BUILD_DIR/lfs/systemd-install.XXXXXX")
mkdir "$work/stage"
meson install -C "$configured/obj" --no-rebuild --destdir "$work/stage"
manuals=$(cached_archive systemd systemd-man-pages)
mkdir -p "$work/stage/usr/share/man"
tar -xf "$manuals" --strip-components=1 -C "$work/stage/usr/share/man"
test -x "$work/stage/usr/lib/systemd/systemd"
test -x "$work/stage/usr/lib/systemd/systemd-executor"
package=systemd
publish_package systemctl
