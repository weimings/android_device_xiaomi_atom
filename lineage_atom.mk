# SPDX-License-Identifier: Apache-2.0
#
# Redmi 10X 5G (atom), mainline Linux + open-source vendor stack.

# Bring-up: adb without authorization and adb root in userdebug. Lineage
# common.mk otherwise sets ro.adb.secure=1 and ro.debuggable=0.
# Must be set before vendor/lineage/config is inherited.
WITH_ADB_INSECURE := true

$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit_only.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/full_base.mk)

# Device
$(call inherit-product, device/xiaomi/atom/device.mk)

# LineageOS
$(call inherit-product, vendor/lineage/config/common_full_phone.mk)

PRODUCT_NAME := lineage_atom
PRODUCT_DEVICE := atom
PRODUCT_BRAND := Redmi
PRODUCT_MODEL := Redmi 10X 5G
PRODUCT_MANUFACTURER := Xiaomi

PRODUCT_GMS_CLIENTID_BASE := android-xiaomi
