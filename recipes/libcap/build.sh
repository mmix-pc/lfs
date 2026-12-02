#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/shared-package.sh"
prepare_package libcap

target_environment
cd "$work/src"
# Coreutils needs libcap; libpsx requires a separate MMIX signal-ABI port.
options=("CC=$CC" "AR=$AR" "RANLIB=$RANLIB" "OBJCOPY=$LLVM_PREFIX/bin/llvm-objcopy"
    BUILD_CC=cc "LD=$CC -shared" "COPTS=$target_cflags" prefix=/usr lib=lib
    PTHREADS=no GOLANG=no PAM_CAP=no RAISE_SETFCAP=no USE_GPERF=no
    CAPMAGICOBJ= PSXMAGICOBJ= MAGIC=)

make -j "${JOBS:-4}" "${options[@]}"
make "${options[@]}" DESTDIR="$work/stage" install
publish_package
