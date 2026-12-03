#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lfs/gnu-package.sh"
prepare_package host-systemd-tools gperf gperf

# The template generator uses the upstream Python modules and their pure-Python backend.
python3 -m venv --without-pip "$work/stage/usr"
python="$work/stage/usr/bin/python3"
site=$("$python" -c 'import sysconfig; print(sysconfig.get_path("purelib"))')
for module in markupsafe jinja2; do
    archive=$(cached_archive host-systemd-tools "$module")
    mkdir "$work/$module"
    tar -xf "$archive" -C "$work/$module" --strip-components=1
    cp -R "$work/$module/src/$module" "$site/"
done

cd "$work/obj"
CC=cc CXX=c++ "$work/src/configure" --prefix=/usr
make -j "${JOBS:-4}"
make DESTDIR="$work/stage" install
PYTHONDONTWRITEBYTECODE=1 "$python" -I -c \
    'from jinja2 import Template; assert Template("{{ x|e }}").render(x="<") == "&lt;"'
package=host-systemd-tools
publish_package gperf
