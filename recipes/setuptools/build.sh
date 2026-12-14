#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/python-package.sh"

package_begin setuptools

prepare_package setuptools
python_build_environment
build_python_wheel
install_python_wheel

publish_package
