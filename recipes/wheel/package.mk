PACKAGE_BUILD_DEPS_wheel := python
PACKAGE_HOST_DEPS_wheel := host-python-build-tools

# The legacy bdist_wheel entry point delegates to Setuptools.
ROOTFS_RUNTIME_wheel := python packaging setuptools
