#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"

package_begin host-systemd-tools
prepare_package host-systemd-tools gperf gperf

# The template generator uses the upstream Python modules and their pure-Python backend.
python3 -m venv --without-pip "$work/stage/usr"
python="$work/stage/usr/bin/python3"
site=$("$python" -c 'import sysconfig; print(sysconfig.get_path("purelib"))')
for module in markupsafe jinja2; do
    archive=$(cached_archive "$module")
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
# shellcheck disable=SC2034 # publish_package consumes the publication identity.
package=host-systemd-tools
publish_package gperf
