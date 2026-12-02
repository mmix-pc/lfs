# Kbuild uses the configured SDK; source preparation does not build that SDK.
linux: $(wildcard recipes/linux/config/*.config)

PACKAGE_EXTRA_TARGETS += linux-headers

linux-headers: recipes/linux/headers.sh
	bash recipes/linux/headers.sh

# The QEMU boot artifact is separate from the rootfs runtime closure.
ROOTFS_RUNTIME_linux :=
