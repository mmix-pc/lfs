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

BUILD_DIR ?= $(CURDIR)/build
OUT_DIR ?= $(CURDIR)/out
TMP_DIR ?= $(CURDIR)/tmp
DOWNLOADS_DIR ?= $(CURDIR)/downloads

LLVM_PREFIX ?= $(BUILD_DIR)/install/llvm
QEMU_PREFIX ?= $(BUILD_DIR)/install/qemu
QEMU_MEMORY ?= 1G
LINUX_SOURCE ?= $(BUILD_DIR)/sources/linux
JOBS ?= 4
TARGET_OPTIMIZATION ?= 2
TARGET_DEBUG ?= no
USER_PASSWORD_HASH_FILE ?=
ROOT_PASSWORD_HASH_FILE ?=

export BUILD_DIR OUT_DIR TMP_DIR DOWNLOADS_DIR
export LLVM_PREFIX QEMU_PREFIX LINUX_SOURCE JOBS ROOT_PASSWORD_HASH_FILE
export QEMU_MEMORY
export TARGET_OPTIMIZATION TARGET_DEBUG USER_PASSWORD_HASH_FILE

PROJECT_TARGETS := help fetch tools llvm qemu linux-headers kernel rootfs rootfs-packages image run
PACKAGE_TARGETS := $(sort $(patsubst recipes/%/build.sh,%,$(wildcard recipes/*/build.sh)))
TARGET_CONFLICTS := $(filter $(PROJECT_TARGETS),$(PACKAGE_TARGETS))

ifneq ($(TARGET_CONFLICTS),)
$(error Package recipes use reserved project target names: $(TARGET_CONFLICTS))
endif

.PHONY: $(PROJECT_TARGETS) $(PACKAGE_TARGETS)

help:
	@printf 'Project targets: %s\n' '$(PROJECT_TARGETS)'
	@printf 'Package targets: %s\n' '$(PACKAGE_TARGETS)'

fetch:
	bash scripts/fetch.sh

tools: llvm qemu

llvm:
	bash scripts/tools/build-llvm.sh

qemu:
	bash scripts/tools/build-qemu.sh

linux-headers:
	bash scripts/lfs/linux.sh headers

kernel:
	bash scripts/lfs/linux.sh kernel

include $(wildcard recipes/*/package.mk)
include rootfs.mk

image: rootfs
	bash scripts/lfs/make-initramfs.sh

run:
	bash scripts/lfs/run-qemu.sh

ifneq ($(PACKAGE_TARGETS),)
$(PACKAGE_TARGETS): %: recipes/%/build.sh
	bash "recipes/$@/build.sh"
endif
