#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"

package_begin openssl

prepare_package openssl

target_environment
zlib=$(realpath -e "$BUILD_DIR/packages/zlib/stage")
export CPPFLAGS=-D_GNU_SOURCE
export HASHBANGPERL=/usr/bin/perl
# MMIX shared objects use normal symbol lookup rather than -Bsymbolic.
export LDFLAGS=-Wl,-Bno-symbolic
# The generic 64-bit target avoids assembly for other architectures.
perl "$work/src/Configure" linux-generic64 --prefix=/usr --openssldir=/etc/ssl \
    --libdir=lib --with-zlib-include="$zlib/usr/include" \
    shared zlib-dynamic no-asm no-tests

make -j "${JOBS:-4}" all build_docs
make DESTDIR="$work/stage" INSTALL_LIBS= MANSUFFIX=ssl install
mv "$work/stage/usr/share/doc/openssl" "$work/stage/usr/share/doc/openssl-4.0.1"
cp -a "$work/src/doc/." "$work/stage/usr/share/doc/openssl-4.0.1/"
# Upstream ships one POD source with executable permissions.
find "$work/stage/usr/share/doc/openssl-4.0.1" -type f -name '*.pod' -exec chmod 644 {} +
publish_package openssl
