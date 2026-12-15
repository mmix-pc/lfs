.DEFAULT_GOAL := help

LOCAL_CONFIG ?= config/local.mk
ifeq ($(LOCAL_CONFIG),config/local.mk)
-include config/local.mk
else
# Escape spaces so include treats LOCAL_CONFIG as a single filename.
empty :=
space := $(empty) $(empty)
include $(subst $(space),\$(space),$(LOCAL_CONFIG))
endif

WORK_DIR ?= $(CURDIR)/work
BUILD_DIR ?= $(WORK_DIR)/build
OUT_DIR ?= $(WORK_DIR)/out
TMP_DIR ?= $(WORK_DIR)/tmp
DOWNLOADS_DIR ?= $(WORK_DIR)/downloads

LLVM_PREFIX ?= $(WORK_DIR)/host/llvm
QEMU_PREFIX ?= $(WORK_DIR)/host/qemu
QEMU_MEMORY ?= 4G
QEMU_CPUS ?= 4
IMAGE ?= standard
IMAGE_FORMATS ?= ext4
BOOT_MODE ?= grub
DISK_SIZE_MIB ?= 4096
INSTANCE_DIR ?= $(WORK_DIR)/instances
INSTANCE ?=
LINUX_SOURCE ?= $(WORK_DIR)/sources/linux
JOBS ?= 4
TARGET_OPTIMIZATION ?= 2
TARGET_DEBUG ?= no
USER_PASSWORD_HASH_FILE ?=
ROOT_PASSWORD_HASH_FILE ?=

export WORK_DIR BUILD_DIR OUT_DIR TMP_DIR DOWNLOADS_DIR
export LLVM_PREFIX QEMU_PREFIX LINUX_SOURCE JOBS ROOT_PASSWORD_HASH_FILE
export BOOT_MODE QEMU_MEMORY QEMU_CPUS IMAGE IMAGE_FORMATS DISK_SIZE_MIB INSTANCE_DIR INSTANCE
export TARGET_OPTIMIZATION TARGET_DEBUG USER_PASSWORD_HASH_FILE

PROJECT_TARGETS := help fetch tools rootfs rootfs-packages image run instance-create instance-remove
include scripts/make/package-deps.mk

TARGET_CONFLICTS := $(sort $(filter $(PROJECT_TARGETS),$(PACKAGE_TARGETS) $(PACKAGE_EXTRA_TARGETS)) $(filter $(PACKAGE_TARGETS),$(PACKAGE_EXTRA_TARGETS)))
TARGET_CONFLICTS += $(filter $(PROJECT_TARGETS) $(PACKAGE_TARGETS) $(PACKAGE_EXTRA_TARGETS),$(PACKAGE_REBUILD_TARGETS))
EXTRA_TARGET_DUPLICATES := $(foreach target,$(sort $(PACKAGE_EXTRA_TARGETS)),$(if $(word 2,$(filter $(target),$(PACKAGE_EXTRA_TARGETS))),$(target)))

ifneq ($(TARGET_CONFLICTS),)
$(error Package target names conflict: $(TARGET_CONFLICTS))
endif

ifneq ($(strip $(EXTRA_TARGET_DUPLICATES)),)
$(error Package extra targets declared more than once: $(strip $(EXTRA_TARGET_DUPLICATES)))
endif

PACKAGE_EXTRA_TARGETS := $(sort $(PACKAGE_EXTRA_TARGETS))
.PHONY: $(PROJECT_TARGETS) $(PACKAGE_TARGETS) $(PACKAGE_REBUILD_TARGETS) $(PACKAGE_EXTRA_TARGETS)

help:
	@printf 'Images: %s (selected: %s)\n' '$(IMAGE_NAMES)' '$(IMAGE)'
	@printf 'Project targets: %s\n' '$(PROJECT_TARGETS)'
	@printf 'Package targets: %s\n' '$(PACKAGE_TARGETS)'
	@printf 'Rebuild one package: make <package>-rebuild\n'
	@printf 'Package extra targets: %s\n' '$(PACKAGE_EXTRA_TARGETS)'

fetch:
	bash scripts/commands/fetch.sh

tools: host-llvm host-qemu

include images/images.mk

ifneq ($(PACKAGE_TARGETS),)
$(PACKAGE_TARGETS): %: recipes/%/build.sh
	PACKAGE_REBUILD="$(if $(filter $@-rebuild,$(MAKECMDGOALS)),$@)" bash "recipes/$@/build.sh"
endif
