#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/shared-package.sh"

prepare_package python
patch -d "$work/src" -p1 < "$(cached_archive python python-openssl4)"
host_python=$(command -v python3.14)
"$host_python" -c 'import sys; assert sys.version_info[:2] == (3, 14)'
target_environment

target="$work/development"
mkdir -p "$target/usr"
for provider in libffi mpdecimal sqlite expat openssl zlib bzip2 xz zstd readline ncurses gdbm util-linux; do
    stage=$(realpath -e "$BUILD_DIR/lfs/$provider/stage")
    cp -a "$stage/usr/include" "$stage/usr/lib" "$target/usr/"
done

# NDBM is provided by LLVM libc; GDBM's header has a different datum ABI.
rm -f "$target/usr/include/ndbm.h"
export CPPFLAGS="-I$target/usr/include"
export LDFLAGS="-L$target/usr/lib -Wl,-rpath-link,$target/usr/lib"
export PKG_CONFIG_LIBDIR="$target/usr/lib/pkgconfig" PKG_CONFIG_SYSROOT_DIR="$target"
export LIBREADLINE_CFLAGS="-I$target/usr/include"
export LIBREADLINE_LIBS="-L$target/usr/lib -lreadline -lncursesw"
export ac_cv_file__dev_ptmx=yes ac_cv_file__dev_ptc=no
export PYTHONNOUSERSITE=1 PIP_CONFIG_FILE=/dev/null PIP_NO_INDEX=1
# Guest PGO is separate from the configured cross-package optimization policy.
"$work/src/configure" --build="$(sh "$work/src/config.guess")" --host=mmix-unknown-linux \
    --prefix=/usr --enable-ipv6 --enable-shared --with-system-expat --with-system-libmpdec \
    --without-static-libpython --disable-test-modules --with-build-python="$host_python" \
    --with-openssl="$target/usr" --with-openssl-rpath=no --with-ensurepip=no \
    --with-dbmliborder=ndbm:gdbm "OPT=$target_cflags"
make -j "${JOBS:-4}"
make -j "${JOBS:-4}" DESTDIR="$work/stage" install
# Use only the bundled wheel, isolated from host site-packages and pip config.
wheel=("$work/src/Lib/ensurepip/_bundled/"pip-*.whl)
PYTHONPATH="${wheel[0]}" "$host_python" -S -m pip --isolated install \
    --no-index --no-deps --ignore-installed --no-compile --no-cache-dir \
    --root-user-action=ignore --prefix=/usr \
    --root="$work/stage" --find-links="${wheel[0]%/*}" pip
# shellcheck disable=SC2154 # paths.sh initializes project_root.
"$host_python" "$project_root/recipes/python/finalize.py" "$work" "$LLVM_PREFIX" "$host_python"
publish_package python3 python3.14 pip3
