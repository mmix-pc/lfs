#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/shared-package.sh"
prepare_package systemd
target_environment meson

# Snapshot the development files used by this configuration. Each input stage is immutable.
target="$work/stage"
mkdir -p "$target/usr"
for provider in util-linux-bootstrap libxcrypt expat acl attr openssl pcre2 gettext zlib bzip2 xz lz4 zstd kmod; do
    stage=$(realpath -e "$BUILD_DIR/packages/$provider/stage")
    cp -a "$stage/usr/include" "$stage/usr/lib" "$target/usr/"
done

host=$(realpath -e "$BUILD_DIR/packages/host-systemd-tools/stage")
printf '%s\n' "$host/usr/bin" > "$work/host-bin"
export PATH="$host/usr/bin:$PATH" PYTHONNOUSERSITE=1
export PYTHONDONTWRITEBYTECODE=1
unset PKG_CONFIG_LIBDIR PYTHONPATH

# Meson applies sys_root to target pkg-config queries. Clang uses the SDK's own libc sysroot.
python3 - "$LLVM_PREFIX/bin" "$target" > "$work/mmix.ini" <<'PY'
from pathlib import Path
from shutil import which
import sys

tools, root = map(Path, sys.argv[1:])
print("[binaries]")
for key, program in (("c", "clang"), ("ar", "llvm-ar"), ("strip", "llvm-strip")):
    print(f"{key} = {str(tools / program)!r}")
print(f"pkg-config = {which('pkg-config')!r}")
print("\n[host_machine]\nsystem = 'linux'\ncpu_family = 'mmix'\ncpu = 'mmix'\nendian = 'big'")
print(f"\n[properties]\nneeds_exe_wrapper = true\nsys_root = {str(root)!r}")
print(f"pkg_config_libdir = {str(root / 'usr/lib/pkgconfig')!r}")
print("\n[built-in options]")
print(f"c_args = {['-I' + str(root / 'usr/include')]!r}")
print(f"c_link_args = {['-L' + str(root / 'usr/lib'), '-Wl,-rpath-link,' + str(root / 'usr/lib')]!r}")
PY

meson setup "$work/obj" "$work/src" --cross-file "$work/mmix.ini" --wrap-mode=nofallback \
    "${TARGET_MESON_OPTIONS[@]}" \
    --prefix=/usr --libdir=lib -Dsplit-bin=true -Dgshadow=false \
    -Dlibc=llvm -Dauto_features=disabled -Dlibmount=enabled -Dblkid=enabled -Dlibcrypt=enabled \
    -Dacl=enabled -Dopenssl=enabled -Dpcre2=enabled -Dzlib=enabled -Dbzip2=enabled \
    -Dkmod=enabled -Dxz=enabled -Dlz4=enabled -Dzstd=enabled -Ddefault-compression=zstd \
    -Ddefault-dnssec=no -Dfirstboot=false -Dldconfig=false -Dmode=release \
    -Dhomed=disabled -Dsysupdate=disabled -Dukify=disabled -Dinstall-tests=false \
    -Drpmmacrosdir=no -Dpamconfdir=no -Ddev-kvm-mode=0660 -Dnobody-group=nogroup \
    -Ddocdir=/usr/share/doc/systemd-261.2 \
    -Dman=disabled -Dtests=false -Dbashcompletiondir=no -Dsysusers=false -Defi=false -Dtranslations=true

# shellcheck disable=SC2034 # publish_package reads the stage name.
package=systemd-prereqs
publish_package
