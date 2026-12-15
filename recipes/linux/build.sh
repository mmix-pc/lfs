#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/paths.sh"
source "$(dirname "$0")/../../scripts/lib/locks.sh"
source "$(dirname "$0")/../../scripts/lib/package-storage.sh"

workspace_begin
src=$LINUX_SOURCE
prefix=$LLVM_PREFIX
object_dir="$BUILD_DIR/packages/linux"
mkdir -p "$BUILD_DIR/packages"
package_lock lock linux
package_build_begin linux "$object_dir/.built" "$object_dir/boot" "$object_dir/boot/vmlinux"

# Host compiler drivers locate ld.lld through PATH during an LLVM build.
export PATH="$PATH:$prefix/bin"
args=(-C "$src" ARCH=mmix O="$object_dir" LLVM="$prefix/bin/"
    CC="$prefix/bin/clang --no-default-config --target=mmix-unknown-linux"
    HOSTCC=cc HOSTCXX=c++ CROSS_COMPILE=mmix-unknown-linux-)
fragments=("$project_root"/recipes/linux/config/*.config)
work=$(mktemp -d "$TMP_DIR/kernel-config.XXXXXX")
publication=
cleanup() {
    rm -rf -- "$work"
    [[ -z "$publication" ]] || rm -f -- "$publication"
}
trap cleanup EXIT
for fragment in "${fragments[@]}"; do
    [[ -f "$fragment" ]] || { echo "Missing kernel configuration: $fragment" >&2; exit 1; }
done

make "${args[@]}" mmix_virt_defconfig
# merge_config.sh splits filenames internally; use private relative paths.
cp "$object_dir/.config" "$work/base.config"
merged_fragments=()
for i in "${!fragments[@]}"; do
    cp "${fragments[$i]}" "$work/fragment-$i.config"
    merged_fragments+=("fragment-$i.config")
done
(
    cd "$work"
    KCONFIG_CONFIG=merged.config bash "$src/scripts/kconfig/merge_config.sh" \
        -m base.config "${merged_fragments[@]}"
)
cp "$work/merged.config" "$object_dir/.config"
make "${args[@]}" olddefconfig

python3 - "$object_dir/.config" "${fragments[@]}" <<'PYCONFIG'
from pathlib import Path
import re
import sys


def read_config(path):
    values = {}
    for line in Path(path).read_text().splitlines():
        setting = re.fullmatch(r"(CONFIG_\w+)=(.*)", line)
        disabled = re.fullmatch(r"# (CONFIG_\w+) is not set", line)
        if setting:
            values[setting[1]] = setting[2]
        elif disabled:
            values[disabled[1]] = "n"
    return values


actual = read_config(sys.argv[1])
requested = {}
for fragment in sys.argv[2:]:
    requested.update(read_config(fragment))
errors = [f"{key}: requested {value}, got {actual.get(key, 'unset')}"
          for key, value in requested.items() if actual.get(key) != value]
if errors:
    raise SystemExit("Kernel configuration requirements not met:\n" + "\n".join(errors))
PYCONFIG

make "${args[@]}" -j "${JOBS:-4}" vmlinux

# Publish the boot artifact only after the build and ELF identity check pass.
python3 - "$object_dir/vmlinux" <<'PYELF'
from pathlib import Path
import sys

with Path(sys.argv[1]).open("rb") as stream:
    header = stream.read(24)
if (len(header) != 24 or header[:6] != b"\x7fELF\x02\x02"
        or int.from_bytes(header[16:18], "big") != 2
        or int.from_bytes(header[18:20], "big") != 80):
    raise SystemExit("Expected an MMIX ELF64 big-endian executable kernel")
PYELF

mkdir -p "$object_dir/boot"
publication=$(mktemp "$object_dir/boot/.vmlinux.XXXXXX")
install -m 0644 "$object_dir/vmlinux" "$publication"
mv -fT -- "$publication" "$object_dir/boot/vmlinux"
publication=
package_build_complete
