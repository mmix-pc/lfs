# shellcheck shell=bash
# shellcheck disable=SC2154 # The initialized package context supplies inputs.
# Requires package_begin and prepared work/src and work/stage directories.
# python_build_environment selects the native interpreter and creates work/wheels;
# build/install consume that interpreter and publish only into work/stage.

python_build_environment() {
    python="$BUILD_DIR/packages/host-python-build-tools/stage/usr/bin/python3"
    test -x "$python"
    # Never resolve build dependencies or consult a user pip configuration.
    export PYTHONNOUSERSITE=1 PIP_NO_INDEX=1 PIP_DISABLE_PIP_VERSION_CHECK=1
    unset PYTHONPATH PYTHONHOME _PYTHON_SYSCONFIGDATA_NAME _PYTHON_HOST_PLATFORM
    mkdir "$work/wheels"
}

build_python_wheel() {
    (cd "$work/src" && "$python" -m pip --isolated --verbose wheel --no-index \
        --no-cache-dir --no-deps --no-build-isolation -w "$work/wheels" .)
}

install_python_wheel() {
    "$python" -m pip --isolated install --no-index --no-cache-dir --no-deps \
        --ignore-installed --no-compile --root "$work/stage" --prefix /usr "$work/wheels/"*.whl
    "$python" "$project_root/scripts/tools/finalize-python-package.py" "$work/stage"
}
