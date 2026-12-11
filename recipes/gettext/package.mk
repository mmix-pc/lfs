# Native build tools are supplied by the host.
ROOTFS_RUNTIME_gettext := bash coreutils grep sed perl autoconf automake libtool tar xz findutils diffutils python

# GNU gettext supplies the full header used with libintl.
PACKAGE_SYSROOT_SDK_OVERRIDES_gettext := usr/include/libintl.h
