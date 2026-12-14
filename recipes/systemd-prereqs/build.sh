#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"

package_begin systemd-prereqs
prepare_package systemd
target_environment meson

printf '%s\n' "$work/native/bin:$work/native/usr/bin" > "$work/host-bin"
export PYTHONNOUSERSITE=1 PYTHONDONTWRITEBYTECODE=1
unset PYTHONPATH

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
