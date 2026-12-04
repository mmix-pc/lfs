#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/shared-package.sh"

prepare_package tcl
target_environment

host=$(realpath -e "$BUILD_DIR/lfs/host-tcl/stage/usr/bin/tclsh8.6")
zlib=$(realpath -e "$BUILD_DIR/lfs/zlib/stage")
export CPPFLAGS="-I$zlib/usr/include"
export LDFLAGS="-L$zlib/usr/lib"
export ac_cv_path_tclsh="$host"
"$work/src/unix/configure" --build="$(cc -dumpmachine)" \
    --host=mmix-unknown-linux --prefix=/usr --mandir=/usr/share/man --disable-rpath
# Override defaults in Tcl and recursive TEA extension builds alike.
make_options=(CFLAGS_DEFAULT= LDFLAGS_DEFAULT= CFLAGS_OPTIMIZE= CFLAGS_DEBUG= LDFLAGS_OPTIMIZE=)
make -j "${JOBS:-4}" "${make_options[@]}"
make INSTALL_ROOT="$work/stage" "${make_options[@]}" install install-private-headers
chmod 0644 "$work/stage/usr/lib/libtclstub8.6.a" "$work/stage/usr/lib/libtcl8.6.so"
ln -s tclsh8.6 "$work/stage/usr/bin/tclsh"
mv "$work/stage/usr/share/man/man3/Thread.3" "$work/stage/usr/share/man/man3/Tcl_Thread.3"

docs=$(cached_archive tcl tcl-doc)
mkdir "$work/docs"
tar -xf "$docs" --strip-components=1 -C "$work/docs"
mkdir -p "$work/stage/usr/share/doc/tcl-8.6.18"
cp -R "$work/docs/html/." "$work/stage/usr/share/doc/tcl-8.6.18/"
# Installed extension metadata must describe the guest, not private build paths.
python3 - "$work" "$LLVM_PREFIX" "$zlib" <<'PYCONFIG'
from pathlib import Path
import sys
work, sdk, zlib = map(Path, sys.argv[1:])
replacements = []
for source in (work / "src/pkgs").iterdir():
    replacements.extend([
        (str(work / "obj/pkgs" / source.name), "/usr/lib/" + source.name),
        (str(source / "library"), "/usr/lib/tcl8.6"),
        (str(source / "generic"), "/usr/include"),
        (str(source), "/usr/include"),
    ])
replacements.extend([(str(work / "obj"), "/usr/lib"),
                     (str(work / "src"), "/usr/include"),
                     (str(sdk / "bin"), "/usr/bin"), (str(zlib), "")])
for config in (work / "stage/usr/lib").rglob("*Config.sh"):
    content = config.read_text()
    for old, new in replacements:
        content = content.replace(old, new)
    config.write_text(content)
PYCONFIG

publish_package tclsh8.6
