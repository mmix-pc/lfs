#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/shared-package.sh"
prepare_package openssl

target_environment
export CPPFLAGS=-D_GNU_SOURCE
# MMIX shared objects use normal symbol lookup rather than -Bsymbolic.
export LDFLAGS=-Wl,-Bno-symbolic
# The generic 64-bit target avoids assembly for other architectures.
perl "$work/src/Configure" linux-generic64 --prefix=/usr --openssldir=/etc/ssl \
    --libdir=lib shared no-asm no-tests

make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install_sw install_ssldirs
publish_package openssl
