#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/python-package.sh"

prepare_package setuptools
python_build_environment
build_python_wheel
install_python_wheel

publish_package
