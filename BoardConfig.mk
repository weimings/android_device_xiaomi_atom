# SPDX-License-Identifier: Apache-2.0
#
# Redmi 10X 5G (atom): MediaTek MT6875 (MT6873 family), mainline Linux.

DEVICE_PATH := device/xiaomi/atom

# Architecture: 4x Cortex-A76 + 4x Cortex-A55, 64-bit only userspace
TARGET_ARCH := arm64
TARGET_ARCH_VARIANT := armv8-2a-dotprod
TARGET_CPU_ABI := arm64-v8a
TARGET_CPU_VARIANT := cortex-a76
TARGET_CPU_VARIANT_RUNTIME := cortex-a76

TARGET_BOOTLOADER_BOARD_NAME := atom
TARGET_NO_BOOTLOADER := true
TARGET_BOARD_PLATFORM := mt6873

# Kernel: mainline 7.3 with atom patches, built inline
TARGET_KERNEL_SOURCE := kernel/xiaomi/atom
TARGET_KERNEL_CONFIG := atom_debian_defconfig atom_android.config atom_mtkdrm.config
TARGET_KERNEL_NO_GCC := true
BOARD_KERNEL_IMAGE_NAME := Image
BOARD_INCLUDE_DTB_IN_BOOTIMG := true
TARGET_DTB_LIST_WILDCARD := mediatek/mt6873-xiaomi-atom-android

# Out-of-tree modules: MT6873 connsys (BTIF, WMT, Wi-Fi). connsys/
# extract-sources.sh assembles them from the driver repositories in
# kernel/xiaomi/atom-modules into kernel/xiaomi/atom-modules/connsys before
# the kernel build; connsys/Makefile (copied to connsys/atom) builds them.
TARGET_KERNEL_EXT_MODULE_ROOT := kernel/xiaomi/atom-modules/connsys
TARGET_KERNEL_EXT_MODULES := atom

# Kernel command line. It is written into the mainline DTB by the shim
# (LK replaces the command line it hands to the kernel, see shim/).
# androidboot.wificountrycode=CN: the framework's default Wi-Fi country
# (stock is the China model; there is no modem to detect it). The Wi-Fi HAL
# passes it to cfg80211. Without a country gen4m marks every 5 GHz channel
# as radar and a 5 GHz hotspot cannot start.
BOARD_KERNEL_CMDLINE := \
    console=tty0 loglevel=7 printk.devkmsg=on \
    clk_ignore_unused pd_ignore_unused \
    androidboot.hardware=atom \
    androidboot.boot_devices=11270000.ufs \
    androidboot.selinux=permissive \
    androidboot.init_fatal_reboot_target=recovery \
    panic=5 rtc_mt6397.lk_fallback_timeout=600 \
    firmware_class.path=/vendor/firmware simpledrm.clean_dumb=1 \
    androidboot.wificountrycode=CN

# Boot image. LK requires a header v2 image with the stock DTB; the kernel
# field holds a small shim that starts the mainline kernel (see shim/).
BOARD_BOOT_HEADER_VERSION := 2
BOARD_KERNEL_PAGESIZE := 2048
BOARD_BOOTIMAGE_PARTITION_SIZE := 67108864
BOARD_CUSTOM_BOOTIMG_MK := $(DEVICE_PATH)/shim/shim-bootimg.mk
BOARD_USES_RECOVERY_AS_BOOT :=
TARGET_NO_RECOVERY := true

# Partitions
BOARD_FLASH_BLOCK_SIZE := 4096
BOARD_USES_METADATA_PARTITION := true
TARGET_USERIMAGES_USE_EXT4 := true
TARGET_COPY_OUT_VENDOR := vendor
TARGET_COPY_OUT_PRODUCT := product
TARGET_COPY_OUT_SYSTEM_EXT := system_ext
BOARD_VENDORIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_PRODUCTIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_SYSTEM_EXTIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_USERDATAIMAGE_FILE_SYSTEM_TYPE := ext4

# Non-A/B (single slot, like stock). Android 17 defaults AB_OTA_UPDATER to true.
AB_OTA_UPDATER := false

# Dynamic partitions: same super layout as stock (lpdump of the stock super.img)
BOARD_SUPER_PARTITION_SIZE := 9126805504
BOARD_SUPER_PARTITION_GROUPS := main
BOARD_MAIN_SIZE := 9124708352
BOARD_MAIN_PARTITION_LIST := system system_ext product vendor
BOARD_BUILD_SUPER_IMAGE_BY_DEFAULT := true

# AVB: images signed with the AOSP test key; LK is unlocked (orange state)
BOARD_AVB_ENABLE := true
BOARD_AVB_MAKE_VBMETA_IMAGE_ARGS += --flags 3

# Recovery / fstab
TARGET_RECOVERY_FSTAB := $(DEVICE_PATH)/rootdir/etc/fstab.atom

# SELinux: permissive during bring-up (androidboot.selinux=permissive)
BOARD_VENDOR_SEPOLICY_DIRS += $(DEVICE_PATH)/sepolicy/vendor

# Wi-Fi: MediaTek gen4m (cfg80211/nl80211), AOSP Wi-Fi HAL with
# libwifi-hal-atom (wifi/hal). One STA plus one AP (hotspot on ap0) or one
# P2P interface.
WIFI_HAL_INTERFACE_COMBINATIONS := {{{STA}, 1}, {{AP}, 1}}, {{{STA}, 1}, {{P2P}, 1}}
BOARD_WPA_SUPPLICANT_DRIVER := NL80211
BOARD_HOSTAPD_DRIVER := NL80211
WPA_SUPPLICANT_VERSION := VER_0_8_X
WIFI_HIDL_UNIFIED_SUPPLICANT_SERVICE_RC_ENTRY := true

# VINTF
DEVICE_MANIFEST_FILE += $(DEVICE_PATH)/configs/manifest.xml
PRODUCT_ENFORCE_VINTF_MANIFEST := true

include vendor/lineage/config/BoardConfigLineage.mk

# 闭源文件 (extract-files.py 生成)
include vendor/xiaomi/atom/BoardConfigVendor.mk
