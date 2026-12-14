#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"

package_begin dbus
prepare_package dbus
target_environment meson

# Use a private snapshot of target development inputs for pkg-config.
mkdir -p "$work/deps/usr"
for provider in expat systemd; do
    stage=$(realpath -e "$BUILD_DIR/packages/$provider/stage")
    cp -a "$stage/usr/include" "$stage/usr/lib" "$work/deps/usr/"
done

python3 - "$LLVM_PREFIX/bin" "$work/deps" > "$work/mmix.ini" <<'PY'
from pathlib import Path
from shutil import which
import sys

tools, root = map(Path, sys.argv[1:])
print("[binaries]")
for key, program in (("c", "clang"), ("cpp", "clang++"), ("ar", "llvm-ar"), ("strip", "llvm-strip")):
    print(f"{key} = {str(tools / program)!r}")
print(f"pkg-config = {which('pkg-config')!r}")
print("\n[host_machine]\nsystem = 'linux'\ncpu_family = 'mmix'\ncpu = 'mmix'\nendian = 'big'")
print(f"\n[properties]\nneeds_exe_wrapper = true\nsys_root = {str(root)!r}")
print(f"pkg_config_libdir = {str(root / 'usr/lib/pkgconfig')!r}")
PY

unset PKG_CONFIG_LIBDIR
meson setup "$work/obj" "$work/src" --cross-file "$work/mmix.ini" --wrap-mode=nofallback \
    "${TARGET_MESON_OPTIONS[@]}" \
    --prefix=/usr --libdir=lib --sysconfdir=/etc --localstatedir=/var \
    -Dauto_features=disabled -Dsystemd=enabled -Depoll=enabled -Dinotify=enabled \
    -Dsystemd_system_unitdir=/usr/lib/systemd/system \
    -Dsystemd_user_unitdir=/usr/lib/systemd/user -Druntime_dir=/run \
    -Dsession_socket_dir=/tmp -Dtraditional_activation=true -Ddbus_user=messagebus \
    -Dmodular_tests=disabled -Dinstalled_tests=false
meson compile -C "$work/obj" -j "${JOBS:-4}"
meson install -C "$work/obj" --no-rebuild --destdir "$work/stage"
publish_package dbus-daemon dbus-send dbus-monitor dbus-run-session dbus-test-tool \
    dbus-update-activation-environment dbus-uuidgen dbus-launch dbus-cleanup-sockets
