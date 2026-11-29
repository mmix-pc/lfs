#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../paths.sh"
src=$LINUX_SOURCE
prefix=$LLVM_PREFIX

case "${1:-}" in
    headers)
        make -C "$src" ARCH=mmix O="$BUILD_DIR/lfs/linux-headers" \
            INSTALL_HDR_PATH="$BUILD_DIR/lfs/uapi/usr" headers_install
        ;;

    kernel)
        # Host compiler drivers locate ld.lld through PATH during an LLVM build.
        export PATH="$PATH:$prefix/bin"
        args=(-C "$src" ARCH=mmix O="$BUILD_DIR/lfs/linux" LLVM="$prefix/bin/"
            CC="$prefix/bin/clang --no-default-config --target=mmix-unknown-linux"
            HOSTCC=cc HOSTCXX=c++ CROSS_COMPILE=mmix-unknown-linux-)
        fragments=("$project_root"/config/linux/*.config)
        work=$(mktemp -d "$TMP_DIR/kernel-config.XXXXXX")
        trap 'rm -rf -- "$work"' EXIT
        for fragment in "${fragments[@]}"; do
            [[ -f "$fragment" ]] || { echo "Missing kernel configuration: $fragment" >&2; exit 1; }
        done

        make "${args[@]}" mmix_virt_defconfig
        # merge_config.sh splits filenames internally; use private relative paths.
        cp "$BUILD_DIR/lfs/linux/.config" "$work/base.config"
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
        cp "$work/merged.config" "$BUILD_DIR/lfs/linux/.config"
        make "${args[@]}" olddefconfig

        python3 - "$BUILD_DIR/lfs/linux/.config" "${fragments[@]}" <<'PYCONFIG'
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

        install -D -m 0644 "$BUILD_DIR/lfs/linux/vmlinux" "$OUT_DIR/vmlinux"
        ;;

    *) echo 'Expected headers or kernel' >&2; exit 2 ;;
esac
