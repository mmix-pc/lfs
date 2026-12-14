#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"

package_begin host-python-build-tools

unset PYTHONPATH PYTHONHOME _PYTHON_SYSCONFIGDATA_NAME _PYTHON_HOST_PLATFORM
export PYTHONNOUSERSITE=1

prepare_package host-python-build-tools setuptools setuptools
python3.14 -m venv --without-pip "$work/stage/usr"
python="$work/stage/usr/bin/python3"
archive=$(cached_archive python)
python3 - "$archive" "$work" <<'PYTHON'
import pathlib, sys, tarfile
with tarfile.open(sys.argv[1]) as archive:
    member = next(m for m in archive if '/ensurepip/_bundled/pip-' in m.name and m.name.endswith('.whl'))
    pathlib.Path(sys.argv[2], pathlib.Path(member.name).name).write_bytes(archive.extractfile(member).read())
PYTHON
for wheel in "$work"/pip-*.whl; do
    PYTHONPATH="$wheel" "$python" -m pip --isolated install --no-index --no-cache-dir --no-deps "$wheel"
done

mkdir "$work/wheels"
(cd "$work/src" && "$python" -c 'from setuptools.build_meta import build_wheel; import sys; build_wheel(sys.argv[1])' "$work/wheels")
archive=$(cached_archive flit-core)
mkdir "$work/flit"
tar -xf "$archive" --strip-components=1 -C "$work/flit"
(cd "$work/flit" && "$python" -c 'from flit_core.buildapi import build_wheel; import sys; build_wheel(sys.argv[1])' "$work/wheels")
"$python" -m pip --isolated install --no-index --no-cache-dir --no-deps "$work/wheels/"*.whl

for name in packaging wheel; do
    archive=$(cached_archive "$name")
    mkdir "$work/$name"
    tar -xf "$archive" --strip-components=1 -C "$work/$name"
    (cd "$work/$name" && "$python" -c 'from flit_core.buildapi import build_wheel; import sys; build_wheel(sys.argv[1])' "$work/wheels")
done
"$python" -m pip --isolated install --no-index --no-cache-dir --no-deps "$work/wheels/"*.whl
publish_package
