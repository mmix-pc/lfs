#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/../../scripts/lib/package.sh"
source "$(dirname "$0")/../../scripts/lib/target-environment.sh"
source "$(dirname "$0")/../../scripts/lib/python-package.sh"

package_begin markupsafe

prepare_package markupsafe
target_environment
python_build_environment
mkdir "$work/sysconfig"
python3 - "$BUILD_DIR/packages/python/stage" "$work/sysconfig" <<'PYTHON'
from pathlib import Path
import pprint
import runpy
import sys
stage, destination = map(Path, sys.argv[1:])
name = "_sysconfigdata__linux_.py"
variables = runpy.run_path(str(stage / "usr/lib/python3.14" / name))["build_time_vars"]
# Resolve development metadata inside the target stage, never the host /usr.
for key in ("INCLUDEPY", "CONFINCLUDEPY", "LIBDIR", "LIBPL"):
    variables[key] = str(stage / variables[key].lstrip("/"))
(destination / name).write_text("build_time_vars = " + pprint.pformat(variables) + "\n")
PYTHON
export PYTHONPATH="$work/sysconfig" _PYTHON_SYSCONFIGDATA_NAME=_sysconfigdata__linux_
export _PYTHON_HOST_PLATFORM=linux-mmix CIBUILDWHEEL=1
printf -v CPPFLAGS -- '-I%q' "$BUILD_DIR/packages/python/stage/usr/include/python3.14"
export CPPFLAGS
printf -v CC '%q' "$LLVM_PREFIX/bin/clang"
export CC LDSHARED="$CC -shared"
build_python_wheel
unset PYTHONPATH _PYTHON_SYSCONFIGDATA_NAME _PYTHON_HOST_PLATFORM
"$python" -m pip --isolated install --no-index --no-cache-dir --no-deps \
    --no-compile --platform linux_mmix --only-binary=:all: \
    --target "$work/stage/usr/lib/python3.14/site-packages" "$work/wheels/"*.whl
"$python" "$project_root/scripts/tools/finalize-python-package.py" "$work/stage"
test -f "$work/stage/usr/lib/python3.14/site-packages/markupsafe/_speedups.cpython-314.so"

publish_package
