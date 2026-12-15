# Shared by the public Makefile and the read-only dependency metadata query.
PACKAGE_TARGETS := $(sort $(patsubst recipes/%/build.sh,%,$(wildcard recipes/*/build.sh)))
PACKAGE_REBUILD_TARGETS := $(addsuffix -rebuild,$(PACKAGE_TARGETS))
PACKAGE_EXTRA_TARGETS :=
include $(wildcard recipes/*/package.mk)

$(foreach package,$(PACKAGE_TARGETS),$(eval $(package): $(PACKAGE_BUILD_DEPS_$(package)) $(PACKAGE_HOST_DEPS_$(package))))

# Aliases share the normal dependency graph and execute each package only once,
# including when both its normal and rebuild targets appear in one invocation.
$(foreach package,$(PACKAGE_TARGETS),$(eval $(package)-rebuild: $(package)))

.PHONY: .package-dependencies
.package-dependencies:
	@$(foreach package,$(PACKAGE_TARGETS),printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
	    '$(package)' '$(PACKAGE_BUILD_DEPS_$(package))' '$(PACKAGE_HOST_DEPS_$(package))' \
	    '$(PACKAGE_SYSROOT_REPLACES_$(package))' '$(PACKAGE_SYSROOT_$(package))' \
	    '$(PACKAGE_SYSROOT_SDK_OVERRIDES_$(package))' '$(PACKAGE_SYSROOT_EXTRA_$(package))';)
