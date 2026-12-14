# Updating an instance kernel

A firmware-booted instance loads its kernel and GRUB menu from its writable
ext4 root. Updating that instance does not update its immutable base, another
instance, the published image or its external recovery kernel. Keep a working
kernel and its menu entry until the replacement has booted successfully.

The procedure below is for the standard image's single ext4 root and GRUB menu.
Run it as root inside the guest, during normal disk boot. It does not install
GRUB or change the ESP. Do not run two updates concurrently. Back up important
guest data before updating. A host-built MMIX kernel is sufficient; compilation
inside the guest is not required.

## Prepare and transfer a kernel bundle

Build the kernel and modules together with the same configuration and SDK.
Choose a distinct CONFIG_LOCALVERSION and disable CONFIG_LOCALVERSION_AUTO so
that `make kernelrelease` identifies the new kernel and module directory
unambiguously. Retain the built-in root-device, GPT, ext4 and console drivers
required by the current Linux recipe. Do not reuse a release whose modules are
already installed in the guest.

Using the kernel's private Kbuild output directory, run the equivalent of:

```sh
make -C "$kernel_source" O="$kernel_build" ARCH=mmix \
    LLVM="$LLVM_PREFIX/bin/" \
    CC="$LLVM_PREFIX/bin/clang --no-default-config --target=mmix-unknown-linux" \
    -j "$jobs" vmlinux modules
make -C "$kernel_source" O="$kernel_build" ARCH=mmix \
    LLVM="$LLVM_PREFIX/bin/" INSTALL_MOD_PATH="$bundle" \
    DEPMOD=true modules_install
install -m 0644 "$kernel_build/vmlinux" "$bundle/vmlinux"
install -m 0644 "$kernel_build/.config" "$bundle/config"
install -m 0644 "$kernel_build/include/config/kernel.release" "$bundle/kernel.release"
find "$bundle/lib/modules" -type l \( -name build -o -name source \) -delete
(cd "$bundle" && find . -type f ! -name SHA256SUMS -print0 |
    sort -z | xargs -0 sha256sum > SHA256SUMS)
```

Use a new, empty absolute `$bundle` directory. For a kernel built without module
support, omit `modules` and `modules_install`, but still include config and
kernel.release. Only use a trusted bundle; checksums detect transfer corruption,
not a malicious source. Transfer the complete directory into
`/root/kernel-update` inside the guest, using a configured network connection or
a separate data disk. Never write an active instance's filesystem from the host.

## Install and activate inside the guest

The following Bash transaction verifies the inputs, stages the kernel and
matching modules on their destination filesystems, and activates the new entry
only after those files are durable. It preserves the complete previous menu at
`/boot/grub/before-<kernel-sha256>.cfg` and leaves all its entries in the new menu.
It deliberately refuses to overwrite an existing kernel or module release.

```bash
set -euo pipefail
[[ $(id -u) == 0 ]]
exec 9>/run/kernel-update.lock
flock -n 9
bundle=/root/kernel-update
(cd "$bundle" && sha256sum -c SHA256SUMS)
release=$(cat "$bundle/kernel.release")
[[ $release =~ ^[a-zA-Z0-9][a-zA-Z0-9._+-]*$ ]]
header=$(od -An -tx1 -N20 "$bundle/vmlinux" | tr -d ' \n')
[[ $header == 7f454c460202* && ${header:32:8} == 00020050 ]]
read -r digest _ < <(sha256sum "$bundle/vmlinux")
[[ $digest =~ ^[a-f0-9]{64}$ ]]
kernel=/boot/vmlinux-$digest
menu=/boot/grub/grub.cfg
backup=/boot/grub/before-$digest.cfg
[[ -s $menu && ! -e $kernel && ! -e $backup ]]
root_arg=$(tr ' ' '\n' < /proc/cmdline | grep '^root=PARTUUID=')
[[ $root_arg =~ ^root=PARTUUID=[a-f0-9-]{36}$ ]]

kernel_tmp=$(mktemp /boot/.kernel-update.XXXXXX)
menu_tmp=$(mktemp /boot/grub/.kernel-update.XXXXXX)
module_tmp=
cleanup() {
    rm -f -- "$kernel_tmp" "$menu_tmp"
    [[ -z $module_tmp ]] || rm -rf -- "$module_tmp"
}
trap cleanup EXIT
install -m 0644 "$bundle/vmlinux" "$kernel_tmp"
[[ $(sha256sum "$kernel_tmp" | cut -d ' ' -f 1) == "$digest" ]]

if grep -q '=m$' "$bundle/config"; then
    [[ -d $bundle/lib/modules/$release && ! -e /lib/modules/$release ]]
    mkdir -p /lib/modules
    module_tmp=$(mktemp -d /lib/modules/.kernel-update.XXXXXX)
    mkdir -p "$module_tmp/lib/modules"
    cp -a "$bundle/lib/modules/$release" "$module_tmp/lib/modules/"
    while IFS= read -r -d '' module; do
        vermagic=$(modinfo -F vermagic "$module")
        [[ ${vermagic%% *} == "$release" ]]
    done < <(find "$module_tmp/lib/modules/$release" -type f -name '*.ko*' -print0)
    depmod -b "$module_tmp" "$release"
    sync -f "$module_tmp"
    mv -T "$module_tmp/lib/modules/$release" "/lib/modules/$release"
    sync -f /lib/modules
fi

install -m 0644 "$menu" "$backup"
sync -f "$backup"
mv -T "$kernel_tmp" "$kernel"
sync -f /boot
cat "$backup" > "$menu_tmp"
cat >> "$menu_tmp" <<MENU

menuentry 'MMIX Linux $release' --id 'kernel-$digest' {
    linux $kernel console=ttyS0,115200 $root_arg rw rootwait gpt
}
set default='kernel-$digest'
set timeout=10
MENU
chmod 0644 "$menu_tmp"
sync -f "$menu_tmp"
mv -fT "$menu_tmp" "$menu"
sync -f /boot/grub
printf 'Installed %s; previous menu: %s\n' "$release" "$backup"
```

Run these commands as a Bash script, not by pasting individual lines into a
shell with unrelated state. A failure before the final menu rename leaves the
old default active. An interruption after that rename leaves the complete new
kernel and modules available. A process interruption may leave temporary files
or an unselected new kernel/module directory; inspect and remove only those
identified leftovers before retrying. Do not delete the known-good version.
This ordering relies on ext4 and the storage device honoring sync operations;
it does not guarantee recovery from arbitrary hardware or filesystem corruption.

After installation, create a persistent marker, run `systemctl reboot`, log in,
and check `uname -r`, `/proc/cmdline` and the marker. Confirm the expected module
release with `modinfo -F vermagic <module>` and load a suitable module with
`modprobe` when modules are part of the configuration. The default image's
external vmlinux is not involved in this boot and must remain unchanged.

## Select the previous kernel or repair the menu

During the ten-second serial GRUB menu, press an arrow key to stop the timeout,
select the previous entry and press Enter. Ctrl-P also moves to the previous
entry on a serial terminal. Wait for the menu to finish redrawing after an error
before selecting an entry. If the new entry fails, press a key
to return to the menu when prompted. If the new kernel hangs, stop QEMU and
restart the same instance, then select the previous entry. An unclean stop may
require filesystem recovery; use a disposable instance for deliberate failures.

After booting the known-good entry, restore the recorded previous menu atomically:

```sh
# Set backup to the exact before-<sha256>.cfg printed by the installation.
temporary=$(mktemp /boot/grub/.restore.XXXXXX)
install -m 0644 "$backup" "$temporary"
sync -f "$temporary"
mv -fT "$temporary" /boot/grub/grub.cfg
sync -f /boot/grub
```

If the menu or the disk GRUB core cannot be used, stop the instance and run:

```sh
make run INSTANCE=dev BOOT_MODE=direct
```

This boots the creation-time recovery kernel against the same writable disk.
Log in and restore the menu as above, or repair the damaged files from trusted
inputs. Recovery does not alter the instance's recorded boot method. Shut down
cleanly, then run `make run INSTANCE=dev` to resume firmware disk boot. Keep the
old module directory if the recovery kernel needs it; the required root drivers
are built into the standard kernel. A damaged root filesystem may require
separate offline repair and is outside this kernel-update procedure.
