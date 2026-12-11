texinfo: host-texinfo perl ncurses gettext libxcrypt

ROOTFS_RUNTIME_texinfo := perl ncurses gettext bash coreutils grep sed gawk

# Rebuild the Info menu from the manuals selected for the current image.
export ROOTFS_INFO_INDEX_TOOL = $(if $(filter texinfo,$(ROOTFS_PACKAGES)),$(BUILD_DIR)/packages/host-texinfo/stage/usr/bin/install-info)
