#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"

package_begin vim

prepare_package vim
target_environment

ncurses=$(realpath -e "$BUILD_DIR/packages/ncurses/stage")
gettext=$(realpath -e "$BUILD_DIR/packages/gettext/stage")
acl=$(realpath -e "$BUILD_DIR/packages/acl/stage")
attr=$(realpath -e "$BUILD_DIR/packages/attr/stage")
export CPPFLAGS="-I$ncurses/usr/include -I$gettext/usr/include -I$acl/usr/include -I$attr/usr/include"
export LDFLAGS="-L$ncurses/usr/lib -L$gettext/usr/lib -L$acl/usr/lib -L$attr/usr/lib -Wl,-rpath-link,$attr/usr/lib"

# Cross answers for Linux, LLVM libc and the selected Ncurses library.
export vim_cv_uname_output=Linux vim_cv_uname_m_output=mmix
export vim_cv_toupper_broken=no vim_cv_terminfo=yes vim_cv_tgetent=zero
export vim_cv_getcwd_broken=no vim_cv_stat_ignores_slash=no
export vim_cv_memmove_handles_overlap=yes

printf '\n#define SYS_VIMRC_FILE "/etc/vimrc"\n' >> "$work/src/src/feature.h"
cd "$work/src"
./configure --build="$(cc -dumpmachine)" --host=mmix-unknown-linux \
    --prefix=/usr --disable-gui --without-x --with-tlib=ncursesw
make -j "${JOBS:-4}"

# Preserve debug information when requested by the target build policy.
install_options=()
if [[ ${TARGET_DEBUG:-no} == yes ]]; then
    install_options+=(STRIP=:)
fi

# Upstream manual links can run before their pages under a parallel jobserver.
make -j1 "${install_options[@]}" DESTDIR="$work/stage" install

ln -s vim "$work/stage/usr/bin/vi"
while IFS= read -r -d '' manual; do
    ln -s vim.1 "$(dirname "$manual")/vi.1"
done < <(find "$work/stage/usr/share/man" -name vim.1 -print0)
mkdir -p "$work/stage/usr/share/doc" "$work/stage/etc"
ln -s ../vim/vim92/doc "$work/stage/usr/share/doc/vim-9.2.1025"
# project_root is initialized by the shared path helper.
# shellcheck disable=SC2154
install -m 0644 "$project_root/recipes/vim/vimrc" "$work/stage/etc/vimrc"

publish_package vim vi xxd vimtutor
