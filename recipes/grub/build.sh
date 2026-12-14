#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"

package_begin grub

prepare_package grub grub-bootstrap
mv "$work/src" "$work/bootstrap"
mkdir "$work/src"
python3 "$project_root/recipes/grub/prepare-source.py" "$project_root" \
    "$WORK_DIR/sources/grub" "$work/bootstrap" "$work/src"

# Bootloader policy is independent of Linux userspace and host compiler flags.
unset CFLAGS CXXFLAGS CPPFLAGS LDFLAGS CPATH C_INCLUDE_PATH CPLUS_INCLUDE_PATH
unset LIBRARY_PATH COMPILER_PATH CONFIG_SITE
export LC_ALL=C CC=cc CXX=c++
(cd "$work/src" && ./autogen.sh)
cd "$work/obj"
"$work/src/configure" --prefix=/usr --target=mmix-unknown-elf --with-platform=qemu_virt \
    --disable-werror --disable-nls --disable-grub-mkfont \
    --disable-device-mapper --disable-libzfs --disable-efiemu \
    TARGET_CC="$LLVM_PREFIX/bin/clang --no-default-config --target=mmix-unknown-elf -fuse-ld=lld" \
    TARGET_NM="$LLVM_PREFIX/bin/llvm-nm" TARGET_OBJCOPY="$LLVM_PREFIX/bin/llvm-objcopy" \
    TARGET_STRIP="$LLVM_PREFIX/bin/llvm-strip" TARGET_RANLIB="$LLVM_PREFIX/bin/llvm-ranlib" \
    TARGET_CFLAGS=-Os
make -j "${JOBS:-4}"

# The native utilities are build helpers, not programs for the target rootfs.
modules="$work/stage/usr/lib/grub/mmix-qemu_virt"
mkdir -p "$modules" "$work/stage/usr/share/doc/grub"
install -m 0644 grub-core/*.mod "$modules/"
for list in command crypto fdt fs moddep partmap parttool terminal video; do
    install -m 0644 "grub-core/$list.lst" "$modules/"
done
install -m 0644 grub-core/kernel.exec "$modules/core.elf"
install -m 0644 "$work/src/README.MMIX" "$work/src/COPYING" \
    "$work/src/grub-core/lib/mmix/LICENSE.llvm" "$work/stage/usr/share/doc/grub/"
install -m 0644 "$work/source-revision.txt" "$work/stage/usr/share/doc/grub/"
publish_package
