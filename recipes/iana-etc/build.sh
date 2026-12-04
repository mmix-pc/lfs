#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/gnu-package.sh"

prepare_package iana-etc
install -d "$work/stage/etc"
install -m644 "$work/src/services" "$work/src/protocols" "$work/stage/etc/"
publish_package
