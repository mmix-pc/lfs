#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/shared-package.sh"
prepare_package libcap

target_environment
cd "$work/src"
# Follow LFS by keeping static archives out of the installation.
sed -i '/install -m.*STA/d' libcap/Makefile
# LLVM libc owns thread membership and process-wide operation synchronization.
options=("CC=$CC" "AR=$AR" "RANLIB=$RANLIB" "OBJCOPY=$LLVM_PREFIX/bin/llvm-objcopy"
    BUILD_CC=cc "LD=$CC -shared" "COPTS=$target_cflags" prefix=/usr lib=lib
    PTHREADS=yes LLVM_LIBC_THREAD_SYNC=yes GOLANG=no PAM_CAP=no RAISE_SETFCAP=no USE_GPERF=no
    PSXLINKFLAGS=-pthread CAPMAGICOBJ= PSXMAGICOBJ= MAGIC=)

make -j "${JOBS:-4}" "${options[@]}"
make "${options[@]}" DESTDIR="$work/stage" install
# shellcheck disable=SC2154 # paths.sh initializes project_root through gnu-package.sh.
install -D -m 0644 "$project_root/recipes/libcap/files/llvm-thread-sync.txt" \
    "$work/stage/usr/share/doc/libcap-2.78/llvm-thread-sync.txt"
publish_package
