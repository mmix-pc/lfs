#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/python-package.sh"

prepare_package host-meson meson meson
# Both installations use the same CPU definitions and source adaptations.
apply_package_patches meson "$work/src"
python_build_environment
build_python_wheel
python3.14 -m venv --without-pip "$work/stage/usr"
"$python" -m pip --isolated --python "$work/stage/usr/bin/python3" install \
    --no-index --no-cache-dir --no-deps "$work/wheels/"*.whl
publish_package meson
