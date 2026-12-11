PACKAGE_BUILD_DEPS_util-linux := util-linux-bootstrap systemd libxcrypt gettext ncurses readline zlib

ROOTFS_RUNTIME_util-linux := systemd libxcrypt gettext ncurses readline zlib

PACKAGE_SYSROOT_util-linux := yes
PACKAGE_SYSROOT_REPLACES_util-linux := util-linux-bootstrap
