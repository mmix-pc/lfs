#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"
source "$(dirname "$0")/../../scripts/lib/autotools.sh"

package_begin coreutils

export MAKEINFO="$BUILD_DIR/packages/host-texinfo/stage/usr/bin/makeinfo"

unpack_package coreutils
i18n=$(cached_archive coreutils coreutils-i18n)
patch -d "$work/src" -p1 < "$i18n"
apply_package_patches coreutils "$work/src"
(cd "$work/src" && autoreconf -fv && automake -af)
target_environment

for dependency in attr acl gmp libcap openssl gettext; do
    stage=$(realpath -e "$BUILD_DIR/packages/$dependency/stage")
    CPPFLAGS="${CPPFLAGS:-} -I$stage/usr/include"
    LDFLAGS+=" -L$stage/usr/lib"
done
export CPPFLAGS LDFLAGS
export ac_cv_have_decl_clearerr_unlocked=no gl_cv_func_fflush_stdin=yes
export ac_cv_func_malloc_0_nonnull=no
configure_autotools --enable-acl --with-openssl --enable-nls --disable-rpath \
    --with-libgmp-prefix="$BUILD_DIR/packages/gmp/stage/usr" \
    --with-libintl-prefix="$BUILD_DIR/packages/gettext/stage/usr"

# Do not silently replace the selected dependency profile with reduced fallbacks.
for feature in ENABLE_NLS HAVE_CAP HAVE_LIBGMP HAVE___FSETERR USE_ACL USE_XATTR \
    HAVE_OPENSSL_SHA256; do
    grep -qx "#define $feature 1" lib/config.h || {
        echo "Coreutils requires $feature" >&2
        exit 1
    }
done

# closein uses public stdio, so its former freadahead helper has no consumers.
# shellcheck disable=SC2016 # GNU Make expands its object list.
objects='lib_libcoreutils_a_OBJECTS=$(filter-out %-freadahead.o,$(am_lib_libcoreutils_a_OBJECTS))'
make -j "${JOBS:-4}" "$objects"
make "$objects" DESTDIR="$work/stage" install

publish_package cat cp id ls stat stdbuf
