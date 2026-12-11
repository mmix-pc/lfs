IMAGE_NAMES := $(sort $(patsubst images/%/image.mk,%,$(wildcard images/*/image.mk)))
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

export ROOTFS_PACKAGES

rootfs-packages:
	@printf '%s\n' $(ROOTFS_PACKAGES)

rootfs: $(ROOTFS_PACKAGES) $(ROOTFS_RULES)
rootfs: images/$(IMAGE)/image.mk $(IMAGE_PACKAGES) scripts/lfs/assemble-rootfs.sh scripts/lfs/rootfs-content.py scripts/lfs/check-rootfs-elf.py
	bash scripts/lfs/assemble-rootfs.sh

image: rootfs
	bash scripts/lfs/make-image.sh

run:
	bash scripts/lfs/run-qemu.sh

instance-create:
	bash scripts/lfs/instance.sh create

instance-remove:
	bash scripts/lfs/instance.sh remove
