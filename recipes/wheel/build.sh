#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/python-package.sh"

prepare_package wheel
python_build_environment
build_python_wheel
install_python_wheel

publish_package wheel
