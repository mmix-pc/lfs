#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"

package_begin perl

prepare_package perl
cross=$(cached_archive perl perl-cross)
target_environment
tar -xf "$cross" --strip-components=1 -C "$work/src"
apply_package_patches perl "$work/src" perl-cross

# Compile/link probes see only the SDK and the selected target dependencies.
deps="$work/deps"
mkdir -p "$deps/usr"
for provider in gdbm libxcrypt zlib bzip2; do
    stage=$(realpath -e "$BUILD_DIR/packages/$provider/stage")
    cp -a "$stage/usr/include" "$stage/usr/lib" "$deps/usr/"
done

# Keep GDBM's NDBM header paired with libgdbm_compat.
export BUILD_ZLIB=False BUILD_BZIP2=0
export ZLIB_INCLUDE="$deps/usr/include" ZLIB_LIB="$deps/usr/lib"
export BZIP2_INCLUDE="$deps/usr/include" BZIP2_LIB="$deps/usr/lib"
cd "$work/src"

# Preserve the aliasing and signed-overflow semantics required by Perl.
./configure --target=mmix-unknown-linux --prefix=/usr \
    --sysroot="$LLVM_PREFIX/sysroots/mmix-unknown-linux" \
    --with-cc="$CC" --with-ar="$AR" \
    --with-ranlib="$RANLIB" --with-nm="$NM" \
    --with-readelf="$LLVM_PREFIX/bin/llvm-readelf" \
    --with-objdump="$LLVM_PREFIX/bin/llvm-objdump" \
    --host-cc=cc --host-ar=ar --host-ranlib=ranlib --host-objdump=objdump \
    -Dccflags="-D_GNU_SOURCE -fwrapv -fno-strict-aliasing -I$deps/usr/include" \
    -Dldflags="-L$deps/usr/lib -Wl,-rpath-link,$deps/usr/lib" \
    -Doptimize="$target_cflags" -Duseshrplib -Dusethreads \
    '-Dlibswanted=m crypt gdbm_compat gdbm dl' \
    -Dvendorprefix=/usr -Dprivlib=/usr/lib/perl5/5.44/core_perl \
    -Darchlib=/usr/lib/perl5/5.44/core_perl \
    -Dsitelib=/usr/lib/perl5/5.44/site_perl -Dsitearch=/usr/lib/perl5/5.44/site_perl \
    -Dvendorlib=/usr/lib/perl5/5.44/vendor_perl -Dvendorarch=/usr/lib/perl5/5.44/vendor_perl \
    -Dman1dir=/usr/share/man/man1 -Dman3dir=/usr/share/man/man3 \
    '-Dpager=/usr/bin/less -isR'
make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install

# Keep Config usable after the SDK/build directories move. The compiler itself
# remains an SDK input, not a guest package supplied by this recipe.
python3 - "$work/stage" "$LLVM_PREFIX" "$deps" <<'PYCONFIG'
from pathlib import Path
import sys

stage, sdk, deps = sys.argv[1:]
core = Path(stage) / "usr/lib/perl5/5.44/core_perl"
for relative in ("Config.pm", "Config_heavy.pl", "CORE/config.h"):
    path = core / relative
    text = path.read_text()
    sysroot = sdk + "/sysroots/mmix-unknown-linux"
    text = text.replace("--sysroot=" + sysroot, "")
    text = text.replace(sdk + "/bin/", "").replace(sysroot, "").replace(deps, "")
    path.chmod(path.stat().st_mode | 0o200)
    path.write_text(text)
PYCONFIG
ln -s perl "$work/stage/usr/bin/perl5.44.0"
publish_package perl
