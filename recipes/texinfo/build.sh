#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"
source "$(dirname "$0")/../../scripts/lib/autotools.sh"

package_begin texinfo

prepare_package texinfo
target_environment

# The patch includes generated configure; do not require host Autotools.
touch -r "$work/src/tta/configure.ac" "$work/src/tta/m4/txi_perl_conf.m4"

# Native Perl executes generators; the installed target Config supplies XS ABI.
perl_stage=$(realpath -e "$BUILD_DIR/packages/perl/stage")
target="$work/dependencies"
mkdir -p "$target/usr/include" "$target/usr/lib"
for provider in ncurses gettext libxcrypt; do
    stage=$(realpath -e "$BUILD_DIR/packages/$provider/stage")
    cp -a "$stage/usr/include/." "$target/usr/include/"
    cp -a "$stage/usr/lib/." "$target/usr/lib/"
done
find "$target/usr/lib" -name '*.la' -delete
export PERL_CONFIG_FILE="$work/perl-config"
python3 - "$perl_stage" "$target" "$PERL_CONFIG_FILE" <<'PYCONFIG'
from pathlib import Path
import re
import sys

stage, deps, output = map(Path, sys.argv[1:])
configs = list(stage.glob('usr/lib/perl5/*/core_perl/Config_heavy.pl'))
if len(configs) != 1:
    raise SystemExit('Expected one target Perl configuration')
text = configs[0].read_text()
keys = ('cc', 'ccflags', 'cccdlflags', 'ldflags', 'optimize', 'ccdlflags',
        'libperl', 'perllibs', 'archlibexp', 'privlibexp')
lines = []
for key in keys:
    match = re.search(r"^" + key + r"='([^']*)'$", text, re.M)
    if not match:
        raise SystemExit('Missing target Perl setting: ' + key)
    value = match[1].replace('/usr/lib/perl5/', str(stage) + '/usr/lib/perl5/')
    value = value.replace('-I/usr/include', '-I' + str(deps) + '/usr/include')
    value = value.replace('-L/usr/lib', '-L' + str(deps) + '/usr/lib')
    value = value.replace('-rpath-link,/usr/lib', '-rpath-link,' + str(deps) + '/usr/lib')
    if key == 'ldflags':
        runtime_core = '/' + str(configs[0].parent.relative_to(stage)) + '/CORE'
        value += ' -Wl,-rpath,' + runtime_core
    lines.append(key + "='" + value + "';\n")
output.write_text(''.join(lines))
PYCONFIG

export CPPFLAGS="-I$target/usr/include"
export LDFLAGS="-L$target/usr/lib -Wl,-rpath-link,$target/usr/lib"
export PERL_EXT_CC="$CC" PERL_EXT_CFLAGS="$CFLAGS"
export PERL_EXT_LDFLAGS="$LDFLAGS"
export ac_cv_have_decl_clearerr_unlocked=no gl_cv_func_fflush_stdin=yes
export ac_cv_func_malloc_0_nonnull=no
configure_autotools --enable-perl-xs --disable-rpath --with-libintl-prefix="$target/usr"
# Build makedoc even when the native host has no terminal development library.
make -C tools -j "${JOBS:-4}"
make -C tools/info makedoc
make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
make DESTDIR="$work/stage" TEXMF=/usr/share/texmf install-tex
# Keep private Libtool metadata out of the installed runtime.
find "$work/stage/usr/lib" -name '*.la' -delete
publish_package info install-info makeinfo texi2any texindex
