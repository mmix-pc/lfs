IMAGE_NAMES := $(sort $(patsubst images/%/image.mk,%,$(wildcard images/*/image.mk)))

# Package-only commands do not consume or validate image configuration.
ifneq ($(filter rootfs rootfs-packages image run instance-create instance-remove,$(MAKECMDGOALS)),)
ifneq ($(words $(IMAGE)),1)
$(error Select exactly one IMAGE)
endif
ifneq ($(filter $(IMAGE_NAMES),$(IMAGE)),$(IMAGE))
$(error Unknown IMAGE: $(IMAGE); available: $(IMAGE_NAMES))
endif

include images/$(IMAGE)/image.mk
ifeq ($(wildcard $(IMAGE_PACKAGES)),)
$(error Missing image package list: $(IMAGE_PACKAGES))
endif

# Runtime closure is separate from the prerequisites used to compile packages.
ROOTFS_SELECTED := $(shell sed -e 's/\#.*//' $(IMAGE_PACKAGES))
rootfs-runtime = $(sort $(foreach package,$(1),$(ROOTFS_RUNTIME_$(package))))
rootfs-closure = $(if $(filter-out $(1),$(call rootfs-runtime,$(1))),$(call rootfs-closure,$(sort $(1) $(call rootfs-runtime,$(1)))),$(sort $(1)))
ROOTFS_PACKAGES := $(call rootfs-closure,$(ROOTFS_SELECTED))

ifneq ($(filter-out $(PACKAGE_TARGETS),$(ROOTFS_PACKAGES)),)
$(error Unknown rootfs packages: $(filter-out $(PACKAGE_TARGETS),$(ROOTFS_PACKAGES)))
endif
ifeq ($(strip $(ROOTFS_PACKAGES)),)
$(error No rootfs packages selected)
endif

ROOTFS_RULES := $(addsuffix /rootfs.list,$(addprefix recipes/,$(ROOTFS_PACKAGES)))
ifneq ($(filter-out $(wildcard $(ROOTFS_RULES)),$(ROOTFS_RULES)),)
$(error Selected packages have no production rules: $(filter-out $(wildcard $(ROOTFS_RULES)),$(ROOTFS_RULES)))
endif

# Boot content is generated within each image, independently of package stages.
IMAGE_KERNEL ?= $(BUILD_DIR)/packages/linux/boot/vmlinux
export ROOTFS_PACKAGES IMAGE_KERNEL IMAGE_GRUB_CONFIG

ifeq ($(BOOT_MODE),grub)
rootfs: linux $(IMAGE_GRUB_CONFIG) scripts/tools/prepare-image-boot.py
endif

rootfs-packages:
	@printf '%s\n' $(ROOTFS_PACKAGES)

rootfs: $(ROOTFS_PACKAGES) $(ROOTFS_RULES)
rootfs: images/$(IMAGE)/image.mk $(IMAGE_PACKAGES) scripts/commands/assemble-rootfs.sh scripts/tools/rootfs-content.py scripts/tools/check-rootfs-elf.py
	bash scripts/commands/assemble-rootfs.sh

image: rootfs linux
	bash scripts/commands/make-image.sh

run:
	bash scripts/commands/run-qemu.sh

instance-create:
	bash scripts/commands/instance.sh create

instance-remove:
	bash scripts/commands/instance.sh remove

endif
