#!/usr/bin/env bash
set -euo pipefail

[[ $# == 1 ]] || { echo 'Expected a private output path for gen_init_cpio' >&2; exit 2; }
source "$(dirname "$0")/../../scripts/lib/paths.sh"

workspace_begin

# The packager owns this temporary executable; no kernel build is required.
cc -O2 "$LINUX_SOURCE/usr/gen_init_cpio.c" -o "$1"
