# Redmi 10X 5G (atom): boot.img = LK-compatible header v2 image whose kernel
# field is a shim that starts the mainline kernel (see build-shim-boot.sh).

ATOM_SHIM_SCRIPT := $(DEVICE_PATH)/shim/build-shim-boot.sh
# Stock DTB that LK expects in boot.img. Copyright of the vendor, not in
# this repository: extract it from the phone with extract-lk-dtb.sh.
ATOM_LK_DTB := vendor/xiaomi/atom-lk/lk-stock.dtb
ifeq ($(wildcard $(ATOM_LK_DTB)),)
$(error $(ATOM_LK_DTB) is missing: run device/xiaomi/atom/extract-lk-dtb.sh with the phone connected)
endif
ATOM_FDTPUT := $(HOST_OUT_EXECUTABLES)/fdtput$(HOST_EXECUTABLE_SUFFIX)
ATOM_SHIM_CLANG := $(LLVM_PREBUILTS_BASE)/$(BUILD_OS)-x86/$(LLVM_PREBUILTS_VERSION)/bin/clang
ATOM_SHIM_OBJCOPY := $(LLVM_PREBUILTS_BASE)/$(BUILD_OS)-x86/$(LLVM_PREBUILTS_VERSION)/bin/llvm-objcopy

$(INSTALLED_BOOTIMAGE_TARGET): $(INSTALLED_KERNEL_TARGET) $(INSTALLED_DTBIMAGE_TARGET) \
        $(INSTALLED_RAMDISK_TARGET) $(ATOM_LK_DTB) $(ATOM_SHIM_SCRIPT) \
        $(MKBOOTIMG) $(ATOM_FDTPUT) $(MINIGZIP) $(AVBTOOL)
	$(call pretty,"Target boot image (atom shim): $@")
	$(hide) $(ATOM_SHIM_SCRIPT) \
	    --kernel $(INSTALLED_KERNEL_TARGET) \
	    --dtb $(INSTALLED_DTBIMAGE_TARGET) \
	    --ramdisk $(INSTALLED_RAMDISK_TARGET) \
	    --lk-dtb $(ATOM_LK_DTB) \
	    --cmdline "$(strip $(BOARD_KERNEL_CMDLINE))" \
	    --out $@ \
	    --tmp $(call intermediates-dir-for,PACKAGING,atom_shim_boot) \
	    --mkbootimg $(MKBOOTIMG) \
	    --fdtput $(ATOM_FDTPUT) \
	    --clang $(ATOM_SHIM_CLANG) \
	    --objcopy $(ATOM_SHIM_OBJCOPY) \
	    --gzip $(MINIGZIP)
	$(hide) $(call assert-max-image-size,$@,$(BOARD_BOOTIMAGE_PARTITION_SIZE))
	$(hide) $(AVBTOOL) add_hash_footer --image $@ \
	    --partition_size $(BOARD_BOOTIMAGE_PARTITION_SIZE) \
	    --partition_name boot $(INTERNAL_AVB_BOOT_SIGNING_ARGS) \
	    $(BOARD_AVB_BOOT_ADD_HASH_FOOTER_ARGS)

.PHONY: atom-shim-bootimage
atom-shim-bootimage: $(INSTALLED_BOOTIMAGE_TARGET)
