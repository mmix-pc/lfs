# Native tic is built privately from the same source.
ROOTFS_RUNTIME_ncurses := bash

# usr/lib/terminfo points to the terminal database.
PACKAGE_SYSROOT_EXTRA_ncurses := usr/share/terminfo
