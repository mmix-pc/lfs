#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"

package_begin python

prepare_package python
patch -d "$work/src" -p1 < "$(cached_archive python python-openssl4)"
host_python=$(command -v python3.14)
"$host_python" -c 'import sys; assert sys.version_info[:2] == (3, 14)'
target_environment

export ac_cv_file__dev_ptmx=yes ac_cv_file__dev_ptc=no
export PYTHONNOUSERSITE=1 PIP_CONFIG_FILE=/dev/null PIP_NO_INDEX=1
# Guest PGO is separate from the configured cross-package optimization policy.
"$work/src/configure" --build="$(sh "$work/src/config.guess")" --host=mmix-unknown-linux \
    --prefix=/usr --enable-ipv6 --enable-shared --with-system-expat --with-system-libmpdec \
    --without-static-libpython --disable-test-modules --with-build-python="$host_python" \
    --with-openssl-rpath=no --with-ensurepip=no \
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
