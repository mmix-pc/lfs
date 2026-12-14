#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"

package_begin systemd

configured=$(realpath -e "$BUILD_DIR/packages/systemd-prereqs")
# Use the native tools selected when Meson configured this tree.
IFS= read -r host_bin < "$configured/host-bin"
export PATH="$host_bin:$PATH"

directory_lock lock "$configured"
ninja -C "$configured/obj" -j "${JOBS:-4}" \
    systemd systemctl systemd-executor systemd-journald udevadm systemd-tmpfiles

# Build and install the enabled profile with upstream's install rules and symlinks.
meson compile -C "$configured/obj" -j "${JOBS:-4}"
work=$(mktemp -d "$BUILD_DIR/packages/systemd-install.XXXXXX")
mkdir "$work/stage"
meson install -C "$configured/obj" --no-rebuild --destdir "$work/stage"
test -x "$work/stage/usr/lib/systemd/systemd"
test -x "$work/stage/usr/lib/systemd/systemd-executor"
test -x "$work/stage/usr/lib/systemd/systemd-logind"
# shellcheck disable=SC2034 # publish_package consumes the publication identity.
package=systemd
publish_package systemctl
